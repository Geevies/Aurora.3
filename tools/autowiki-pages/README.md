# Auto-Wiki publishing

The historical `autowiki` branch writes gun and recipe template records to `data/autowiki_edits.txt`. Compile it with the BYOND version pinned in that branch's `dependencies.sh`, using the branch's `CBT` and `AUTOWIKI` defines. Use a local source copy with the gun and recipe icon export calls removed. The Pages renderer needs only the JSON lines produced by the DreamDaemon run.

Before compiling the text-only source, add the gun stat exporter with `python tools/autowiki-pages/prepare_gun_stats.py path/to/historical/source autowiki-export.dme`. Damage and AP come from the historical projectile definitions. Ammo and fire modes have separate rows where the source gives them different projectiles.

Run `python tools/autowiki-pages/prepare_categories.py path/to/historical/source path/to/recipe-sources.json` before compiling as well. This adds type IDs to the text export and builds the recipe category index from the source files.

From the deployment checkout, use the following commands with the full source commit and its date.

```sh
python -m pip install -r tools/autowiki-pages/requirements.txt
python tools/autowiki-pages/fetch_sprites.py path/to/data/autowiki_edits.txt path/to/images.tsv docs/assets/autowiki-sprites
python tools/autowiki-pages/render.py docs path/to/data/autowiki_edits.txt --revision 8236b85ff7bdb0a2ea0653534609089ebf0ad882 --date 2024-09-14 --recipe-sources path/to/recipe-sources.json --unverified-result "cuban fish sandwich" --unverified-result "neaera stew"
```

The sprite step is optional when rebuilding and takes the tab-separated image manifest from the September 2025 Aurora wiki archive. It copies existing PNG files as-is and records each original URL. The renderer writes the selector and separate categorized gun and food catalogs. The standalone wiki fetches the two catalog pages from this deployment.
