const filter = document.querySelector("#autowiki-filter");
const rows = [...document.querySelectorAll("[data-autowiki-entry]")];
const entries = rows.map((row) => [row, row.textContent.toLocaleLowerCase()]);
const status = document.querySelector("#autowiki-status");
filter.hidden = false;
filter.addEventListener("input", () => {
  const terms = filter.querySelector("input").value.toLocaleLowerCase().trim().split(/\s+/);
  let visible = 0;
  for (const [row, text] of entries) {
    row.hidden = !terms.every((term) => text.includes(term));
    if (!row.hidden) visible++;
  }
  status.textContent = `${visible} of ${rows.length} entries`;
});
