"""Copy original Aurora PNG-backed DMI sheets and record food card viewports."""

import argparse
import hashlib
import json
import re
import struct
import zlib
from functools import lru_cache
from pathlib import Path, PurePosixPath
from urllib.parse import quote

import mwparserfromhell

from fetch_sprites import asset_key


PNG = b"\x89PNG\r\n\x1a\n"


def description(data):
    for start, length in chunks(data):
        chunk = data[start:start + length]
        if data[start - 4:start] == b"tEXt" and chunk.startswith(b"Description\0"):
            return chunk.partition(b"\0")[2].decode("utf-8")
        if data[start - 4:start] == b"zTXt" and chunk.startswith(b"Description\0\0"):
            return zlib.decompress(chunk[13:]).decode("utf-8")
    raise ValueError("Missing DMI state information")


def chunks(data):
    if not data.startswith(PNG):
        raise ValueError("Expected a PNG-backed DMI")
    offset = len(PNG)
    while offset + 12 <= len(data):
        length, = struct.unpack_from(">I", data, offset)
        start = offset + 8
        if start + length + 4 > len(data):
            raise ValueError("Truncated PNG chunk")
        yield start, length
        offset = start + length + 4


@lru_cache
def read_sheet(path):
    data = path.read_bytes()
    metadata = description(data)
    sheet_width, sheet_height = struct.unpack_from(">II", data, 16)
    width = int(re.search(r"^\s*width\s*=\s*(\d+)", metadata, re.M)[1])
    height = int(re.search(r"^\s*height\s*=\s*(\d+)", metadata, re.M)[1])
    if not width or not height or sheet_width % width or sheet_height % height:
        raise ValueError(f"Invalid DMI frame grid in {path}")
    columns = sheet_width // width
    first_frame = 0
    states = {}
    for match in re.finditer(r'^state\s*=\s*"((?:[^"\\]|\\.)*)"([^#]*?)(?=^state\s*=|^#|\Z)', metadata, re.M):
        name, info = match.groups()
        name = name.replace(r'\"', '"').replace(r"\\", "\\")
        dirs = re.search(r"^\s*dirs\s*=\s*(\d+)", info, re.M)
        frames = re.search(r"^\s*frames\s*=\s*(\d+)", info, re.M)
        moving = re.search(r"^\s*movement\s*=\s*1\s*$", info, re.M)
        x, y = first_frame % columns * width, first_frame // columns * height
        if y < sheet_height and (name not in states or not moving):
            states[name] = (x, y)
        first_frame += (int(dirs[1]) if dirs else 1) * (int(frames[1]) if frames else 1)
    return data, (sheet_width, sheet_height, width, height), states


def parameter(entry, key):
    return str(entry.get(key).value).strip().replace("{{!}}", "|") if entry.has(key) else ""


def find_frame(entry, source):
    for file_key, state_key in (("sprite_file", "sprite_state"), ("base_sprite_file", "base_sprite_state")):
        reference = PurePosixPath(parameter(entry, file_key).replace("\\", "/"))
        state = parameter(entry, state_key)
        if not reference.parts or reference.parts[0] != "icons" or reference.suffix.lower() != ".dmi":
            continue
        path = (source / reference).resolve()
        if not path.is_relative_to(source / "icons") or not path.is_file():
            continue
        try:
            data, dimensions, states = read_sheet(path)
        except (ValueError, IndexError, TypeError, UnicodeError):
            continue
        if state in states:
            return reference, state, data, dimensions, states[state]
    return None


def reuse(edits, source, output, revision):
    source = source.resolve()
    published = json.loads((output / "sources.json").read_text(encoding="utf-8"))
    updates = [json.loads(line) for line in edits.read_text(encoding="utf-8-sig").splitlines() if line.strip()]
    food = next(update["text"] for update in updates if update["title"].endswith("/FoodRecipeData"))
    entries = mwparserfromhell.parse(food).filter_templates(recursive=False)
    records = {}
    sheets = {}
    unmatched = []
    for entry in entries:
        if asset_key(f'Autowiki-{parameter(entry, "icon")}.png') in published:
            continue
        frame = find_frame(entry, source)
        if frame is None:
            unmatched.append(parameter(entry, "name"))
            continue
        reference, state, data, dimensions, position = frame
        digest = hashlib.sha256(data).hexdigest()
        file = f"{digest}.png"
        if file not in sheets:
            (output / file).write_bytes(data)
            sheets[file] = f"https://github.com/Geevies/Aurora.3/blob/{revision}/{quote(reference.as_posix())}"
        recipe = parameter(entry, "source_type")
        records[recipe] = dict(file=file, state=state, rect=[*position, *dimensions])
    (output / "food-sheets.json").write_text(
        json.dumps({"sheets": sheets, "recipes": records}, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
        encoding="utf-8", newline="\n",
    )
    print(f"Reused existing frames for {len(records)} recipes from {len(sheets)} original sheets.")
    print(f"Recipes with unresolved art: {len(unmatched)}")
    if unmatched:
        print(", ".join(unmatched[:25]))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("metadata_export", type=Path)
    parser.add_argument("historical_source", type=Path)
    parser.add_argument("sprite_directory", type=Path)
    parser.add_argument("--revision", required=True)
    args = parser.parse_args()
    if not re.fullmatch("[a-f0-9]{40}", args.revision):
        parser.error("Expected the full historical Git commit ID")
    reuse(args.metadata_export, args.historical_source, args.sprite_directory, args.revision)
