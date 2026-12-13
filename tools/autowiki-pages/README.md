# Auto-Wiki publishing

The historical `autowiki` branch writes gun and recipe template records to `data/autowiki_edits.txt`. Compile it with the BYOND version pinned in that branch's `dependencies.sh`, using the branch's `CBT` and `AUTOWIKI` defines. Use a local source copy with the gun and recipe icon export calls removed. The Pages renderer needs only the JSON lines produced by the DreamDaemon run.

From the deployment checkout, use the following commands with the full source commit and its date.

```sh
python -m pip install -r tools/autowiki-pages/requirements.txt
python tools/autowiki-pages/render.py docs path/to/data/autowiki_edits.txt --revision 8236b85ff7bdb0a2ea0653534609089ebf0ad882 --date 2024-09-14 --unverified-result "cuban fish sandwich" --unverified-result "neaera stew"
```

The renderer adds the Auto-Wiki navigation link to the existing static site and writes a filterable page. Commit the generated Pages output to the deployment branch.
