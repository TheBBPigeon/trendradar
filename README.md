# TopicRadar · data branch

This orphan branch contains **prebuilt static data only**, used as the
Cloudflare Pages origin for the TopicRadar iOS App. It has no application code
and no credentials.

- Data source: BiliBili-Analyzer `result` branch / Bilibili public popular API
  (8 daily snapshots, 2026-12-19 to 2026-12-26).
- Latest snapshot: `2026-12-26T18:53:14+08:00`
- Version: `20261226T185314`
- Entry point: [`manifest.json`](manifest.json)
- Bundle: [`v/20261226T185314/seed_bundle.json`](v/20261226T185314/seed_bundle.json)

## Cloudflare Pages settings

- Production branch: `data`
- Framework preset: None
- Build command: leave blank
- Build output directory: `/` (the repository root; files are already built)

The App's remote base URL is the Pages origin, e.g.
`https://<project>.pages.dev`; it fetches `/manifest.json` and then the
versioned bundle path from that manifest.

`_headers` sets `manifest.json` to no-cache and versioned files to immutable
cache. When updating, run `python3 scripts/export_dev_remote.py` on `main`,
then replace this branch's root with the generated `dist/` files.

Generated at `2026-12-27T15:36:11+08:00`. Do not put the app source, tokens or original
private data here.
