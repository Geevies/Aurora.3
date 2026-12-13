"""Add historical gun and recipe type IDs to the text-only Auto-Wiki export."""

import argparse
import json
import re
from pathlib import Path


def prepare(root, index):
    pages = root / "code/modules/autowiki/pages"
    hooks = {
        "guns.dm": ('\t\tgun_data["icon"] = filename', '\t\tgun_data["source_type"] = "[typepath]"'),
        "food_recipes.dm": ('\t\trecipe_data["icon"] = filename', '\t\trecipe_data["source_type"] = "[recipe_path]"'),
    }
    for name, (anchor, line) in hooks.items():
        path = pages / name
        text = path.read_text(encoding="utf-8")
        if text.count(anchor) != 1 or "upload_icon(" in text or "getFlatIcon(" in text:
            raise ValueError(f"Expected the text-only Auto-Wiki source in {path}")
        if line not in text:
            path.write_text(text.replace(anchor, anchor + "\n" + line), encoding="utf-8", newline="\n")
    sources = {}
    recipes = root / "code/modules/cooking/recipes"
    for path in sorted(recipes.rglob("recipes_*.dm")):
        for match in re.finditer(r"^(/singleton/recipe/[^\s(]+)[ \t]*(?://[^\n]*)?$",
                                 path.read_text(encoding="utf-8"), re.MULTILINE):
            name = match[1]
            if "/proc/" not in name:
                sources.setdefault(name, path.stem.removeprefix("recipes_"))
    index.write_text(json.dumps(sources, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("historical_source", type=Path)
    parser.add_argument("recipe_index", type=Path)
    args = parser.parse_args()
    prepare(args.historical_source, args.recipe_index)
