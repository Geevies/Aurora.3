"""Record original food sprite references without exporting any image files."""

import argparse
from pathlib import Path


def prepare(source):
    target = source / "code/modules/autowiki/pages/food_recipes.dm"
    text = target.read_text(encoding="utf-8")
    anchor = "\t\tvar/obj/cooking_obj = cooking_results[1]"
    marker = '\t\trecipe_data["sprite_file"]'
    if text.count(anchor) != 1 or "getFlatIcon(" in text or "upload_icon(" in text:
        raise ValueError("Expected the historical food generator with its sprite export calls removed.")
    if marker in text:
        return
    fields = (
        '\t\trecipe_data["sprite_file"] = escape_value("[cooking_obj.icon]")',
        '\t\trecipe_data["sprite_state"] = escape_value(cooking_obj.icon_state)',
        '\t\trecipe_data["base_sprite_file"] = escape_value("[initial(recipe_result.icon)]")',
        '\t\trecipe_data["base_sprite_state"] = escape_value(initial(recipe_result.icon_state))',
    )
    target.write_text(text.replace(anchor, "\n".join((anchor, *fields))), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("historical_source", type=Path)
    prepare(parser.parse_args().historical_source)
