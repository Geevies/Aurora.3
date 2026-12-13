"""Copy existing Auto-Wiki PNG files byte for byte from the Aurora wiki."""

import argparse
import hashlib
import json
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from urllib.parse import urlsplit

import mwparserfromhell


SOURCE_ALIASES = {"lortl.png": "autowiki-lortl.png"}


def asset_key(name):
    return name.replace("_", " ").casefold()


def requested_assets(edits):
    names = set()
    for line in edits.read_text(encoding="utf-8-sig").splitlines():
        if not line.strip():
            continue
        for entry in mwparserfromhell.parse(json.loads(line)["text"]).filter_templates(recursive=False):
            if entry.has("icon"):
                icon = entry.get("icon").value.strip()
                names.add(asset_key(f"Autowiki-{icon}.png"))
    return names


def fetch(item):
    key, url = item
    result = subprocess.run(
        ["curl", "--silent", "--show-error", "--fail", "--max-time", "10", "--max-filesize", "524288",
         "--proto", "=https", url],
        capture_output=True,
    )
    data = result.stdout
    if result.returncode or not data.startswith(b"\x89PNG\r\n\x1a\n"):
        return key, url, None
    return key, url, data


def copy_sprites(edits, image_index, out):
    names = requested_assets(edits)
    urls = {}
    for line in image_index.read_text(encoding="utf-8").splitlines():
        fields = line.split("\t")
        if len(fields) < 2:
            continue
        name, url = fields[:2]
        key = asset_key(name)
        requested = SOURCE_ALIASES.get(key, key)
        address = urlsplit(url)
        if requested not in names or address.scheme != "https" or address.netloc != "wiki.aurorastation.org" or not address.path.startswith("/images/"):
            continue
        if requested == key:
            urls[requested] = url
        else:
            urls.setdefault(requested, url)
    out.mkdir(parents=True, exist_ok=True)
    manifest = {}
    with ThreadPoolExecutor(max_workers=4) as pool:
        for key, url, data in pool.map(fetch, urls.items()):
            if data is None:
                continue
            file = f"{hashlib.sha256(data).hexdigest()}.png"
            (out / file).write_bytes(data)
            manifest[key] = {"file": file, "source": url}
    (out / "sources.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2, sort_keys=True) + "\n", encoding="utf-8", newline="\n"
    )
    print(f"Copied {len(manifest)} of {len(urls)} matching existing sprites byte for byte.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edits", type=Path)
    parser.add_argument("image_index", type=Path)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    copy_sprites(args.edits, args.image_index, args.out)
