"""Add the historical Aurora Auto-Wiki data to a built static Pages snapshot."""

import argparse
import hashlib
import json
import re
from collections import defaultdict
from html import escape
from pathlib import Path

import mwparserfromhell

from fetch_sprites import asset_key


GUNS = "Template:Autowiki/Content/GunData"
RECIPES = "Template:Autowiki/Content/FoodRecipeData"
SITE_STYLESHEET = re.compile(r'(<link rel="stylesheet" href="(?:\.\./)?assets/site\.css)(?:\?v=[a-f0-9]+)?(">)')
NAV = re.compile(r'<nav aria-label="Primary">.*?</nav>')
GUN_CATEGORIES = (
    ("sidearms", "Sidearms"),
    ("automatics", "Automatic firearms"),
    ("rifles", "Rifles & precision guns"),
    ("shotguns", "Shotguns"),
    ("heavy-ballistic", "Heavy ballistic weapons"),
    ("lasers", "Lasers & energy rifles"),
    ("utility-energy", "Stun & utility energy guns"),
    ("other-energy", "Other energy weapons"),
    ("mining", "Kinetic accelerators & mining tools"),
    ("launchers", "Launchers"),
    ("props", "Props & training"),
    ("other-guns", "Other guns"),
)
FOOD_GROUPS = (
    ("breads", "Bread & dough", {"breads"}),
    ("burgers", "Burgers & sandwiches", {"burger"}),
    ("baked", "Baked dishes & pizza", {"baked", "pizza"}),
    ("meat", "Meat & grilled dishes", {"meat", "grill"}),
    ("seafood", "Fish & seafood", {"fish"}),
    ("fried", "Fried dishes", {"fryer"}),
    ("soups", "Soups & stews", {"soup"}),
    ("pasta", "Noodles & pasta", {"noodles"}),
    ("eggs", "Egg dishes", {"eggs"}),
    ("sweets", "Pastries, sweets & confectionery", {"pastries", "confections"}),
    ("mixed", "Mixed dishes", {"mix"}),
    ("human", "Human cuisine", {"human", "mexican"}),
    ("tajara", "Tajara cuisine", {"tajara"}),
    ("unathi", "Unathi cuisine", {"unathi"}),
    ("skrell", "Skrell cuisine", {"skrell"}),
    ("vaurca", "Vaurca cuisine", {"vaurca"}),
    ("dionae", "Dionae cuisine", {"dionae"}),
    ("preparations", "Ingredients & preparations", {"ingredients", "processed"}),
    ("other-recipes", "Other recipes", set()),
)
STYLE = """#autowiki-filter { margin: 1.25rem 0; }
#autowiki-filter label { display: block; font-weight: 650; }
#autowiki-filter input {
  width: min(100%, 30rem);
  padding: .5rem .7rem;
  border: 1px solid var(--edge);
  border-radius: .35rem;
  background: var(--surface);
  color: inherit;
  font: inherit;
}
#autowiki-status { color: var(--muted); margin: .25rem 0; }
.autowiki-categories { display: flex; flex-wrap: wrap; gap: .5rem; }
.autowiki-categories a {
  padding: .35rem .6rem;
  border: 1px solid var(--edge);
  border-radius: .45rem;
  background: var(--surface);
  color: var(--muted);
  text-decoration: none;
}
.autowiki-categories a:hover, .autowiki-categories a[aria-current] {
  border-color: var(--aurora);
  color: var(--aurora);
}
.autowiki-categories a span { margin-left: .35rem; font-size: .76rem; }
.autowiki-category { margin-top: 1.3rem; }
.autowiki-guns, .autowiki-recipes {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 20rem), 1fr));
  align-items: start;
  gap: 1rem;
}
.autowiki-guns { align-items: stretch; }
.autowiki-guns > .autowiki-card { display: flex; flex-direction: column; }
.autowiki-card {
  min-width: 0;
  border: 1px solid var(--edge);
  border-radius: .65rem;
  background: var(--surface);
  padding: .95rem;
}
.autowiki-card-header { display: flex; align-items: center; gap: .7rem; }
.autowiki-card-header h3 { margin: 0; overflow-wrap: anywhere; }
.autowiki-sprite {
  display: inline-grid;
  place-items: center;
  flex: none;
  width: 3.75rem;
  height: 3.75rem;
  padding: .35rem;
  border: 1px solid var(--edge);
  border-radius: .4rem;
  background: var(--background);
}
.autowiki-sprite img {
  max-width: 100%;
  max-height: 100%;
  width: 100%;
  height: 100%;
  object-fit: contain;
  image-rendering: pixelated;
}
.autowiki-sprite-sheet[hidden] { display: inline-grid !important; }
.autowiki-atlas-frame {
  position: relative;
  overflow: hidden;
  width: min(100%, var(--cell-size));
  aspect-ratio: var(--cell-ratio);
}
.autowiki-atlas-frame img {
  position: absolute;
  left: var(--sheet-left);
  top: var(--sheet-top);
  width: var(--sheet-width);
  height: var(--sheet-height);
  max-width: none;
  max-height: none;
  object-fit: fill;
}
.autowiki-card-description { color: var(--muted); margin: .65rem 0; font-size: .9rem; }
.autowiki-ammo-profiles { margin-top: auto; }
.autowiki-ammo-profile { margin-top: .75rem; }
.autowiki-ammo-profile + .autowiki-ammo-profile { border-top: 1px solid var(--edge); padding-top: .75rem; }
.autowiki-stat-label { overflow-wrap: anywhere; margin: 0 0 .35rem; color: var(--muted); font-size: .82rem; }
.autowiki-stat-label strong { color: var(--text); }
.autowiki-stats { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: .45rem; margin: 0; }
.autowiki-stats div { min-height: 3.25rem; background: var(--background); border-radius: .35rem; padding: .35rem .55rem; }
.autowiki-stats dt { color: var(--muted); font-size: .75rem; }
.autowiki-stats dd { margin: 0; color: var(--aurora); font-weight: 700; font-variant-numeric: tabular-nums; overflow-wrap: anywhere; }
.autowiki-card details { margin-top: .45rem; border-top: 1px solid var(--edge); padding-top: .45rem; }
.autowiki-card summary { cursor: pointer; color: var(--aurora); font-size: .86rem; }
.autowiki-card details ul { margin: .45rem 0 0; padding-left: 1.15rem; font-size: .85rem; }
.autowiki-card details li { margin: .25rem 0; }
.autowiki-recipe-facts { margin: .8rem 0 0; }
.autowiki-recipe-facts dt { color: var(--muted); font-size: .78rem; font-weight: 650; }
.autowiki-recipe-facts dd { margin: .15rem 0 .65rem; font-size: .9rem; }
.autowiki-recipe-facts ul { margin: 0; padding-left: 1.15rem; }
.autowiki-recipe-warning { margin: .65rem 0 0; color: var(--muted); font-size: .8rem; }
"""


def field(template, key):
    if not template.has(key):
        return ""
    markup = str(template.get(key).value).replace("{{!}}", "|")
    return mwparserfromhell.parse(markup).strip_code().strip()


def templates(markup, name):
    return mwparserfromhell.parse(markup).filter_templates(
        matches=lambda template: template.name.matches(name), recursive=False
    )


def magazine_capacities(gun):
    capacities = defaultdict(list)
    if not gun.has("ammo_types"):
        return capacities
    for magazine in templates(gun.get("ammo_types").value, "Autowiki/AmmoMagazine"):
        name = field(magazine, "name")
        capacity = field(magazine, "capacity")
        if capacity and capacity not in capacities[name]:
            capacities[name].append(capacity)
    return capacities


def sprite(entry, sprites):
    if not entry.has("icon"):
        return ""
    key = asset_key(f'Autowiki-{entry.get("icon").value.strip()}.png')
    record = sprites.get(key)
    if not record:
        return ""
    file = record["file"]
    if not re.fullmatch(r"[a-f0-9]{64}\.png", file):
        raise ValueError(f"Invalid sprite filename: {file}")
    return f'<span class="autowiki-sprite"><img src="assets/autowiki-sprites/{file}" alt="" loading="lazy" decoding="async"></span>'


def frame_class(record):
    area = ",".join(map(str, record["rect"]))
    digest = hashlib.sha256(f'{record["file"]}:{area}'.encode()).hexdigest()
    return f"autowiki-cell-{digest[:16]}"


def sheet_sprite(record):
    file = record["file"]
    if not re.fullmatch(r"[a-f0-9]{64}\.png", file):
        raise ValueError(f"Invalid sprite sheet filename: {file}")
    return (
        '<span class="autowiki-sprite autowiki-sprite-sheet" hidden>'
        f'<span class="autowiki-atlas-frame {frame_class(record)}">'
        f'<img src="assets/autowiki-sprites/{file}" alt="" loading="lazy" decoding="async"></span></span>'
    )


def sheet_css(records):
    rules = {}
    for record in records.values():
        x, y, sheet_width, sheet_height, width, height = record["rect"]
        if not (width > 0 and height > 0 and 0 <= x <= sheet_width - width and 0 <= y <= sheet_height - height):
            raise ValueError(f"Invalid sprite sheet coordinates for {record['file']}")
        token = frame_class(record)
        rules[token] = (
            f".{token} {{ --cell-ratio: {width}/{height}; --cell-size: {3 * min(1, width / height):.6f}rem; "
            f"--sheet-left: {-100 * x / width:.6f}%; --sheet-top: {-100 * y / height:.6f}%; "
            f"--sheet-width: {100 * sheet_width / width:.6f}%; --sheet-height: {100 * sheet_height / height:.6f}%; }}"
        )
    return "\n".join(rules.values()) + "\n" if rules else ""


def projectile_profiles(gun):
    if not gun.has("projectile_stats"):
        return []
    profiles = []
    for projectile in templates(gun.get("projectile_stats").value, "Autowiki/ProjectileStats"):
        details = {key: field(projectile, key) for key in ("loadout", "name", "damage", "damage_type", "ap")}
        if details not in profiles:
            profiles.append(details)
    return profiles


def stat_values(profile):
    damage = profile["damage"] or "—"
    if damage not in {"Variable", "—"} and profile["damage_type"]:
        damage += f' {profile["damage_type"]}'
    return escape(damage), escape(profile["ap"] + "%" if profile["ap"] else "—")


def ammo_profile(profile, capacities):
    label = profile["loadout"]
    magazine = label.removeprefix("Magazine: ") if label.startswith("Magazine: ") else ""
    heading = magazine or label.removeprefix("Casing: ")
    projectile = profile["name"]
    suffix = f" · {escape(projectile)}" if projectile else ""
    damage, ap = stat_values(profile)
    counts = capacities.get(magazine)
    ammo = "—"
    if counts:
        count = " or ".join(sorted(counts, key=lambda value: (not value.isdecimal(), int(value) if value.isdecimal() else value)))
        unit = "round" if count == "1" else "rounds"
        ammo = f"{count} {unit}"
    return (
        '<section class="autowiki-ammo-profile">'
        f'<p class="autowiki-stat-label"><strong>{escape(heading)}</strong>{suffix}</p>'
        f'<dl class="autowiki-stats"><div><dt>Damage</dt><dd>{damage}</dd></div>'
        f'<div><dt><abbr title="Armor penetration">AP</abbr></dt><dd>{ap}</dd></div>'
        f'<div><dt>Ammo</dt><dd>{escape(ammo)}</dd></div></dl></section>'
    )


def gun_ammo_profiles(gun, profiles):
    capacities = magazine_capacities(gun)
    comparable = ("name", "damage", "damage_type", "ap")
    alternatives = {tuple(p[field] for field in comparable) for p in profiles if p["loadout"] != "Default load"}
    options = [
        p for p in profiles
        if p["loadout"] != "Default load" or tuple(p[field] for field in comparable) not in alternatives
    ]
    represented = {p["loadout"].removeprefix("Magazine: ") for p in options if p["loadout"].startswith("Magazine: ")}
    options.extend(
        {"loadout": f"Magazine: {name}", "name": "", "damage": "", "damage_type": "", "ap": ""}
        for name in capacities if name not in represented
    )
    if not options:
        options = [{"loadout": "Values unavailable for this gun", "name": "", "damage": "", "damage_type": "", "ap": ""}]
    return "".join(ammo_profile(option, capacities) for option in options)


def gun_card(gun, sprites):
    name = field(gun, "name")
    icon = sprite(gun, sprites)
    description = escape(field(gun, "desc"))
    profiles = projectile_profiles(gun)
    return (
        f'<article class="autowiki-card" data-autowiki-entry{(" data-projectile-stats" if any(profile["ap"] for profile in profiles) else "")}>'
        f'<header class="autowiki-card-header">{icon}<h3>{escape(name)}</h3></header>'
        f'<p class="autowiki-card-description">{description}</p>'
        f'<div class="autowiki-ammo-profiles">{gun_ammo_profiles(gun, profiles)}</div></article>'
    )


def gun_category(gun):
    path = field(gun, "source_type").removeprefix("/obj/item/gun/").split("/")
    root, family = (path + [""])[:2]
    if root == "bang" or family in {"lasertag", "practice"}:
        return "props"
    if root == "launcher":
        return "launchers"
    if root == "custom_ka" or family in {"plasmacutter", "kinetic_accelerator", "mining"}:
        return "mining"
    if root == "energy":
        if family in {"laser", "lasercannon", "rifle", "sniperrifle", "pulse", "repeater", "mountedplasma"}:
            return "lasers"
        if family in {"taser", "stunrevolver", "temperature", "freeze", "floragun", "gravity_gun", "net"}:
            return "utility-energy"
        return "other-energy"
    if root == "projectile":
        if family in {"pistol", "revolver", "colt", "deagle", "gyropistol", "improvised_handgun",
                      "peac", "silenced", "xanupistol", "dartgun", "tanto"}:
            return "sidearms"
        if family == "automatic":
            return "automatics"
        if family == "shotgun":
            return "shotguns"
        if family in {"cannon", "gauss", "nuke", "plasma", "recoilless_rifle"}:
            return "heavy-ballistic"
        if family:
            return "rifles"
    return "other-guns"


def recipe_list(value):
    if not value:
        return "—"
    items = re.split(r", (?=\d+(?:\.\d+)?[xu] )", value)
    return "<ul>" + "".join(f"<li>{escape(item)}</li>" for item in items) + "</ul>"


def recipe_card(recipe, sprites, sheets, unverified):
    name = field(recipe, "name")
    icon = sprite(recipe, sprites)
    if not icon and (record := sheets.get(field(recipe, "source_type"))):
        icon = sheet_sprite(record)
    ingredients = recipe_list(field(recipe, "ingredients"))
    appliances = escape(field(recipe, "appliances") or "—")
    reagents = recipe_list(field(recipe, "result_reagents"))
    warning = ""
    if name.casefold() in unverified:
        warning = '<p class="autowiki-recipe-warning">Result reagents unverified due to a reagent-mixing error in the generator.</p>'
    return (
        '<article class="autowiki-card autowiki-recipe" data-autowiki-entry>'
        f'<header class="autowiki-card-header">{icon}<h3>{escape(name)}</h3></header>'
        f'<dl class="autowiki-recipe-facts"><dt>Ingredients</dt><dd>{ingredients}</dd>'
        f'<dt>Appliances</dt><dd>{appliances}</dd></dl>'
        f'<details><summary>Result reagents</summary>{reagents}</details>{warning}</article>'
    )


def recipe_category(recipe, sources):
    group = sources.get(field(recipe, "source_type"))
    return next((key for key, _, groups in FOOD_GROUPS if group in groups), "other-recipes")


def catalog(entries, categories, group_of, card_for, kind, label):
    grouped = defaultdict(list)
    for entry in sorted(entries, key=lambda entry: field(entry, "name").casefold()):
        grouped[group_of(entry)].append(entry)
    links = []
    sections = []
    for key, name in categories:
        group = grouped[key]
        if not group:
            continue
        links.append(f'<a href="#{key}">{escape(name)} <span>{len(group)}</span></a>')
        cards = "\n".join(card_for(entry) for entry in group)
        sections.append(
            f'<section class="autowiki-category" id="{key}" data-autowiki-category>'
            f'<h2>{escape(name)} ({len(group)})</h2><div class="autowiki-{kind}">{cards}</div></section>'
        )
    return f"""<div data-autowiki-catalog>
  <nav class="autowiki-categories" aria-label="{label} categories">{"".join(links)}</nav>
  <div id="autowiki-filter" hidden>
    <label for="autowiki-query">Find {label.lower()}</label>
    <input id="autowiki-query" type="search" autocomplete="off">
    <p id="autowiki-status" role="status"></p>
  </div>
  <div class="wiki-content">{"".join(sections)}</div>
</div>"""


def choices(sprites):
    items = (
        ("guns", "guns", "Guns", "Compare damage, armor penetration, and ammunition.", "autowiki-laser carbine.png"),
        ("recipes", "food", "Food recipes", "Browse dishes by category and see what to cook with.", "autowiki-cuban fish sandwich.png"),
    )
    cards = []
    for anchor, route, title, description, sprite_key in items:
        record = sprites.get(sprite_key)
        image = f'<img src="assets/autowiki-sprites/{record["file"]}" alt="">' if record else ""
        cards.append(
            f'<a class="autowiki-choice" id="{anchor}" href="auto-wiki-{route}.html">'
            f'{image}<h2>{title}</h2><p>{description}</p><span>Browse {title.lower()} →</span></a>'
        )
    return f'<nav class="autowiki-choices" aria-label="Choose an Auto-Wiki catalog">{"".join(cards)}</nav>'


def add_tab(html, prefix):
    def update(match):
        nav = match.group()
        if ">Auto-Wiki</a>" in nav:
            return nav
        if ">Lore</a>" not in nav:
            raise ValueError("The primary navigation has no Lore tab.")
        return nav.replace(">Lore</a>", f'>Lore</a><a href="{prefix}auto-wiki.html">Auto-Wiki</a>', 1)

    return NAV.sub(update, html, count=1)


def render(site, edits, revision, date, recipe_sources, unverified=()):
    updates = [json.loads(line) for line in edits.read_text(encoding="utf-8-sig").splitlines() if line.strip()]
    content = {entry["title"]: entry["text"] for entry in updates}
    if len(updates) != 2 or content.keys() != {GUNS, RECIPES}:
        raise ValueError("Expected exactly the historical gun and food recipe templates.")
    guns = templates(content[GUNS], "Autowiki/Gun")
    manifest = site / "assets/autowiki-sprites/sources.json"
    sprites = json.loads(manifest.read_text(encoding="utf-8")) if manifest.is_file() else {}
    sheet_manifest = site / "assets/autowiki-sprites/food-sheets.json"
    sheets = json.loads(sheet_manifest.read_text(encoding="utf-8"))["recipes"] if sheet_manifest.is_file() else {}
    styles = STYLE + sheet_css(sheets)
    style_version = hashlib.sha256(styles.encode()).hexdigest()[:12]
    sprite_credit = (
        '<p>Existing sprites from the Aurora wiki. <a href="assets/autowiki-sprites/sources.json">Sprite sources</a></p>'
        if sprites else ""
    )
    if sheets:
        sprite_credit += '<p><a href="assets/autowiki-sprites/food-sheets.json">Original food sprite sheets</a></p>'
    recipes = templates(content[RECIPES], "Autowiki/FoodRecipe")
    if not guns or not recipes or any(not field(entry, "name") for entry in guns + recipes):
        raise ValueError("The Auto-Wiki output contains an empty section or an unnamed entry.")
    source = f"https://github.com/Geevies/Aurora.3/tree/{revision}"
    site_style_version = hashlib.sha256((site / "assets/site.css").read_bytes()).hexdigest()[:12]
    site_style_link = rf"\g<1>?v={site_style_version}\2"
    directory = site / "articles.html"
    header = directory.read_text(encoding="utf-8").split('<main id="main"', 1)[0]
    header = SITE_STYLESHEET.sub(site_style_link, header)
    header = add_tab(header, "").replace('<a href="auto-wiki.html">', '<a href="auto-wiki.html" aria-current="page">')
    pages = (
        ("auto-wiki.html", "Auto-Wiki", "", choices(sprites)),
        ("auto-wiki-guns.html", "Guns", "Damage and armor penetration per projectile, with ammo counts for compatible magazines.",
         catalog(guns, GUN_CATEGORIES, gun_category, lambda entry: gun_card(entry, sprites), "guns", "Guns")),
        ("auto-wiki-food.html", "Food recipes", "Ingredients, appliances, and result reagents.",
         catalog(recipes, [(key, label) for key, label, _ in FOOD_GROUPS], lambda entry: recipe_category(entry, recipe_sources),
                 lambda entry: recipe_card(entry, sprites, sheets, unverified), "recipes", "Recipes")),
    )
    for path, title, subtitle, content in pages:
        output = site / path
        links = (
            '<link rel="stylesheet" href="assets/autowiki-selector.css">'
            if path == "auto-wiki.html" else
            f'<link rel="stylesheet" data-autowiki-styles href="assets/autowiki.css?v={style_version}">\n'
            '<script type="module" src="assets/autowiki-catalog.js"></script>'
        )
        page_header = header.replace("<title>All articles", f"<title>{title}", 1).replace("</head>", f"{links}\n</head>", 1)
        back = "" if path == "auto-wiki.html" else '  <p class="breadcrumb"><a href="auto-wiki.html">Auto-Wiki</a></p>\n'
        intro = f"\n    <p>{subtitle}</p>" if subtitle else ""
        body = f"""<main id="main" class="frame article-page" tabindex="-1">
{back}  <div class="article-heading">
    <h1>{title}</h1>{intro}
  </div>
  {content}
</main>
<footer><div class="frame footer-inner">
  <p><a href="index.html">Aurora Information Uplink</a> · <a href="articles.html">All wiki articles</a></p>
  <div><p><a href="{source}">Auto-Wiki source at {revision[:10]}</a> · <time datetime="{date}">{date}</time></p>
  {sprite_credit}</div>
</div></footer>
</body>
</html>
"""
        output.write_text(page_header + body, encoding="utf-8", newline="\n")
    outputs = {site / page[0] for page in pages}
    for page in site.rglob("*.html"):
        if page in outputs:
            continue
        original = page.read_text(encoding="utf-8")
        updated = add_tab(original, "" if page.parent == site else "../")
        updated = SITE_STYLESHEET.sub(site_style_link, updated)
        if updated != original:
            page.write_text(updated, encoding="utf-8", newline="\n")
    for asset in ("autowiki-selector.css", "autowiki-catalog.js"):
        (site / "assets" / asset).write_bytes(Path(__file__).with_name(asset).read_bytes())
    (site / "assets/autowiki.css").write_text(styles, encoding="utf-8", newline="\n")
    print(f"Rendered {len(guns)} guns and {len(recipes)} food recipes.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("site", type=Path)
    parser.add_argument("edits", type=Path)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--date", required=True)
    parser.add_argument("--recipe-sources", type=Path, required=True)
    parser.add_argument("--unverified-result", action="append", default=[], help="flag a recipe result reported in the run log")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-f0-9]{40}", args.revision) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
        parser.error("Expected a full Git commit ID and a source date in YYYY-MM-DD format.")
    sources = json.loads(args.recipe_sources.read_text(encoding="utf-8"))
    render(args.site, args.edits, args.revision, args.date, sources, {name.casefold() for name in args.unverified_result})
