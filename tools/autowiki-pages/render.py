"""Add the historical Aurora Auto-Wiki data to a built static Pages snapshot."""

import argparse
import json
import re
from html import escape
from pathlib import Path

import mwparserfromhell

from fetch_sprites import asset_key


GUNS = "Template:Autowiki/Content/GunData"
RECIPES = "Template:Autowiki/Content/FoodRecipeData"
NAV = re.compile(r'<nav aria-label="Primary">.*?</nav>')
SCRIPT = """const filter = document.querySelector("#autowiki-filter");
const rows = [...document.querySelectorAll("[data-autowiki-entry]")];
const entries = rows.map((row) => [row, row.textContent.toLocaleLowerCase()]);
const status = document.querySelector("#autowiki-status");
filter.hidden = false;
filter.addEventListener("input", () => {
  const terms = filter.querySelector("input").value.toLocaleLowerCase().trim().split(/\\s+/);
  let visible = 0;
  for (const [row, text] of entries) {
    row.hidden = !terms.every((term) => text.includes(term));
    if (!row.hidden) visible++;
  }
  status.textContent = `${visible} of ${rows.length} entries`;
});
"""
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
.autowiki-guns, .autowiki-recipes {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(min(100%, 20rem), 1fr));
  align-items: start;
  gap: 1rem;
}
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
.autowiki-card-description { color: var(--muted); margin: .65rem 0; font-size: .9rem; }
.autowiki-stat-label { overflow-wrap: anywhere; margin: .75rem 0 .35rem; color: var(--muted); font-size: .78rem; }
.autowiki-stats { display: grid; grid-template-columns: 1fr 1fr; gap: .45rem; margin: 0 0 .75rem; }
.autowiki-stats div { background: var(--background); border-radius: .35rem; padding: .35rem .55rem; }
.autowiki-stats dt { color: var(--muted); font-size: .75rem; }
.autowiki-stats dd { margin: 0; color: var(--aurora); font-weight: 700; font-variant-numeric: tabular-nums; }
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


def magazine_list(gun):
    if not gun.has("ammo_types"):
        return ""
    entries = []
    for magazine in templates(gun.get("ammo_types").value, "Autowiki/AmmoMagazine"):
        name = field(magazine, "name")
        capacity = field(magazine, "capacity")
        details = f"{name} ({capacity})" if capacity else name
        entries.append(f"<li>{escape(details)}</li>")
    return f'<details><summary>Compatible magazines</summary><ul>{"".join(entries)}</ul></details>' if entries else ""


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


def gun_card(gun, sprites):
    name = field(gun, "name")
    icon = sprite(gun, sprites)
    description = escape(field(gun, "desc"))
    profiles = projectile_profiles(gun)
    details = ""
    status = "Values unavailable for this gun"
    damage, ap = "—", "—"
    if profiles:
        lead = next((profile for profile in profiles if profile["loadout"].startswith("Default")), profiles[0])
        damage, ap = stat_values(lead)
        status = lead["loadout"]
        if lead["name"]:
            status += f' · {lead["name"]}'
        items = []
        for profile in profiles:
            profile_damage, profile_ap = stat_values(profile)
            items.append(
                f'<li><strong>{escape(profile["loadout"])}</strong> · {escape(profile["name"])}'
                f'<br>{profile_damage} damage · {profile_ap} AP</li>'
            )
        details = f'<details><summary>Loadouts ({len(profiles)})</summary><ul>{"".join(items)}</ul></details>'
    return (
        f'<article class="autowiki-card" data-autowiki-entry{(" data-projectile-stats" if any(profile["ap"] for profile in profiles) else "")}>'
        f'<header class="autowiki-card-header">{icon}<h3>{escape(name)}</h3></header>'
        f'<p class="autowiki-card-description">{description}</p>'
        f'<p class="autowiki-stat-label">{escape(status)}</p><dl class="autowiki-stats">'
        f'<div><dt>Damage</dt><dd>{damage}</dd></div>'
        f'<div><dt><abbr title="Armor penetration">AP</abbr></dt><dd>{ap}</dd></div></dl>'
        f'{details}{magazine_list(gun)}</article>'
    )


def gun_section(guns, sprites):
    cards = "\n".join(gun_card(gun, sprites) for gun in sorted(guns, key=lambda gun: field(gun, "name").casefold()))
    return (
        f'<h2 id="guns">Guns ({len(guns)})</h2>'
        '<p>Base values per projectile. Ammo and fire modes can change damage and armor penetration. '
        'Open <strong>Loadouts</strong> to compare the available values.</p>'
        f'<div class="autowiki-guns">{cards}</div>'
    )


def recipe_list(value):
    if not value:
        return "—"
    items = re.split(r", (?=\d+(?:\.\d+)?[xu] )", value)
    return "<ul>" + "".join(f"<li>{escape(item)}</li>" for item in items) + "</ul>"


def recipe_card(recipe, sprites, unverified):
    name = field(recipe, "name")
    icon = sprite(recipe, sprites)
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


def recipe_section(recipes, sprites, unverified):
    cards = "\n".join(
        recipe_card(recipe, sprites, unverified)
        for recipe in sorted(recipes, key=lambda recipe: field(recipe, "name").casefold())
    )
    return f'<h2 id="recipes">Food recipes ({len(recipes)})</h2><div class="autowiki-recipes">{cards}</div>'


def add_tab(html, prefix):
    def update(match):
        nav = match.group()
        if ">Auto-Wiki</a>" in nav:
            return nav
        if ">Lore</a>" not in nav:
            raise ValueError("The primary navigation has no Lore tab.")
        return nav.replace(">Lore</a>", f'>Lore</a><a href="{prefix}auto-wiki.html">Auto-Wiki</a>', 1)

    return NAV.sub(update, html, count=1)


def render(site, edits, revision, date, unverified=()):
    updates = [json.loads(line) for line in edits.read_text(encoding="utf-8-sig").splitlines() if line.strip()]
    content = {entry["title"]: entry["text"] for entry in updates}
    if len(updates) != 2 or content.keys() != {GUNS, RECIPES}:
        raise ValueError("Expected exactly the historical gun and food recipe templates.")
    guns = templates(content[GUNS], "Autowiki/Gun")
    manifest = site / "assets/autowiki-sprites/sources.json"
    sprites = json.loads(manifest.read_text(encoding="utf-8")) if manifest.is_file() else {}
    sprite_credit = (
        '<p>Existing sprites from the Aurora wiki. <a href="assets/autowiki-sprites/sources.json">Sprite sources</a></p>'
        if sprites else ""
    )
    recipes = templates(content[RECIPES], "Autowiki/FoodRecipe")
    if not guns or not recipes or any(not field(entry, "name") for entry in guns + recipes):
        raise ValueError("The Auto-Wiki output contains an empty section or an unnamed entry.")
    source = f"https://github.com/Geevies/Aurora.3/tree/{revision}"
    output = site / "auto-wiki.html"
    directory = site / "articles.html"
    header = directory.read_text(encoding="utf-8").split('<main id="main"', 1)[0]
    header = add_tab(header, "").replace('<a href="auto-wiki.html">', '<a href="auto-wiki.html" aria-current="page">')
    header = header.replace("<title>All articles", "<title>Auto-Wiki", 1)
    header = header.replace(
        "</head>", '  <link rel="stylesheet" href="assets/autowiki.css">\n'
        '  <script type="module" src="assets/autowiki.js"></script>\n</head>', 1
    )
    body = f"""<main id="main" class="frame article-page" tabindex="-1">
  <div class="article-heading">
    <h1>Auto-Wiki</h1>
    <p>In-game gun and food recipe data generated from the historical <a href="{source}">autowiki branch</a> as of <time datetime="{date}">{date}</time>.</p>
  </div>
  <nav aria-label="Auto-Wiki sections"><a href="#guns">Guns</a> · <a href="#recipes">Food recipes</a></nav>
  <div id="autowiki-filter" hidden>
    <label for="autowiki-query">Filter guns and recipes</label>
    <input id="autowiki-query" type="search" autocomplete="off">
    <p id="autowiki-status" role="status">{len(guns) + len(recipes)} entries</p>
  </div>
  <section class="wiki-content">
    {gun_section(guns, sprites)}
    {recipe_section(recipes, sprites, unverified)}
  </section>
</main>
<footer><div class="frame footer-inner">
  <p><a href="index.html">Aurora Information Uplink</a> · <a href="articles.html">All wiki articles</a></p>
  <div><p><a href="{source}">Auto-Wiki generator and game data at {revision[:10]}</a></p>
  {sprite_credit}</div>
</div></footer>
</body>
</html>
"""
    for page in site.rglob("*.html"):
        if page == output:
            continue
        original = page.read_text(encoding="utf-8")
        updated = add_tab(original, "" if page.parent == site else "../")
        if updated != original:
            page.write_text(updated, encoding="utf-8", newline="\n")
    output.write_text(header + body, encoding="utf-8", newline="\n")
    (site / "assets/autowiki.js").write_text(SCRIPT, encoding="utf-8", newline="\n")
    (site / "assets/autowiki.css").write_text(STYLE, encoding="utf-8", newline="\n")
    print(f"Rendered {len(guns)} guns and {len(recipes)} food recipes.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("site", type=Path)
    parser.add_argument("edits", type=Path)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--date", required=True)
    parser.add_argument("--unverified-result", action="append", default=[], help="flag a recipe result reported in the run log")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-f0-9]{40}", args.revision) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", args.date):
        parser.error("Expected a full Git commit ID and a source date in YYYY-MM-DD format.")
    render(args.site, args.edits, args.revision, args.date, {name.casefold() for name in args.unverified_result})
