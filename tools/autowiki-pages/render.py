"""Add the historical Aurora Auto-Wiki data to a built static Pages snapshot."""

import argparse
import json
import re
from html import escape
from pathlib import Path

import mwparserfromhell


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
  border-radius: .35rem;
}
#autowiki-status { color: var(--muted); margin: .25rem 0; }
.wiki-content td { vertical-align: top; }
.wiki-content td ul { margin: 0; padding-left: 1.25rem; }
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
    return f'<ul>{"".join(entries)}</ul>' if entries else ""


def table(title, anchor, headings, entries):
    header = "".join(f'<th scope="col">{name}</th>' for name in headings)
    body = []
    for name, *details in entries:
        cells = "".join(f"<td>{value or '—'}</td>" for value in details)
        body.append(f'<tr data-autowiki-entry><th scope="row">{escape(name)}</th>{cells}</tr>')
    return (
        f'<h2 id="{anchor}">{title} ({len(entries)})</h2>'
        f'<div class="table-scroll" role="region" aria-labelledby="{anchor}" tabindex="0">'
        f'<table aria-labelledby="{anchor}"><thead><tr>{header}</tr></thead>'
        f'<tbody>{"".join(body)}</tbody></table></div>'
    )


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
    guns = [
        (field(gun, "name"), escape(field(gun, "desc")), magazine_list(gun))
        for gun in templates(content[GUNS], "Autowiki/Gun")
    ]
    recipes = []
    for recipe in templates(content[RECIPES], "Autowiki/FoodRecipe"):
        name = field(recipe, "name")
        result = escape(field(recipe, "result_reagents"))
        if name.casefold() in unverified:
            result = (result + "<br>" if result else "") + "<small>Unverified. The generator logged a reagent-mixing error.</small>"
        recipes.append((name, escape(field(recipe, "ingredients")), escape(field(recipe, "appliances")), result))
    if not guns or not recipes or any(not row[0] for row in guns + recipes):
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
    {table("Guns", "guns", ["Name", "In-game description", "Compatible magazines"], guns)}
    {table("Food recipes", "recipes", ["Recipe", "Ingredients", "Appliances", "Result reagents"], recipes)}
  </section>
</main>
<footer><div class="frame footer-inner">
  <p><a href="index.html">Aurora Information Uplink</a> · <a href="articles.html">All wiki articles</a></p>
  <p><a href="{source}">Auto-Wiki generator and game data at {revision[:10]}</a></p>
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
