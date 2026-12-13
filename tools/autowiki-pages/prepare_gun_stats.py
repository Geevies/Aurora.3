"""Attach the damage and armor penetration exporter to a text-only Auto-Wiki build."""

import argparse
import re
from pathlib import Path


def prepare(source, dme):
    root = source.resolve()
    project = (root / dme).resolve()
    if project.parent != root or project.suffix != ".dme":
        raise ValueError("The DME must be directly inside the isolated source directory.")
    gun = root / "code/modules/autowiki/pages/guns.dm"
    text = gun.read_text(encoding="utf-8")
    recipes = gun.with_name("food_recipes.dm").read_text(encoding="utf-8")
    if any("getFlatIcon(" in contents or "upload_icon(" in contents for contents in (text, recipes)):
        raise ValueError("Use the text-only historical source with its icon export calls removed.")
    hook = '\t\tgun_data["icon"] = filename'
    extension = '\t\tgun_data["projectile_stats"] = describe_projectiles(generating_gun)'
    if text.count(hook) != 1:
        raise ValueError("The historical gun generator layout has changed.")
    include = r'#include "code\modules\autowiki\pages\gun_stats.dm"'
    data = project.read_bytes()
    anchor = rb'(#include "code\\modules\\projectiles\\ammunition.dm")([\r]?\n)'
    if include.encode() not in data:
        data, count = re.subn(anchor, lambda match: match[0] + include.encode() + match[2], data)
        if count != 1:
            raise ValueError("The DME ammo include must occur exactly once.")
    if extension not in text:
        gun.write_text(text.replace(hook, hook + "\n" + extension), encoding="utf-8", newline="\n")
    gun.with_name("gun_stats.dm").write_bytes(Path(__file__).with_name("gun_stats.dm").read_bytes())
    project.write_bytes(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("dme")
    args = parser.parse_args()
    prepare(args.source, args.dme)
