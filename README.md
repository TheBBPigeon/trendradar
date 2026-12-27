# TopicRadar · data branch

This orphan branch contains **prebuilt static data only**, used as the static
data origin for the TopicRadar iOS App. It has no application code and no
credentials.

- Data source: BiliBili-Analyzer `result` branch / Bilibili public popular API
  (8 daily snapshots, 2026-12-19 to 2026-12-26).
- Latest snapshot: `2026-12-26T18:53:14+08:00`
- Version: `7c140119dfad1c9ba9ad89041a180751e6c768d9744a1968fd2f3be2fb340def`
- Manifest schema: 2
- Bundle bytes: `3291727`
- Bundle SHA-256: `7c140119dfad1c9ba9ad89041a180751e6c768d9744a1968fd2f3be2fb340def`
- Entry point: [`manifest.json`](manifest.json)
- Bundle: [`v/7c140119dfad1c9ba9ad89041a180751e6c768d9744a1968fd2f3be2fb340def/seed_bundle.json`](v/7c140119dfad1c9ba9ad89041a180751e6c768d9744a1968fd2f3be2fb340def/seed_bundle.json)

## Cloudflare Pages settings

- Production branch: `data`
- Framework preset: None
- Build command: leave blank
- Build output directory: `/` (the repository root; files are already built)

The App's remote base URL is the Pages origin, e.g.
`https://<project>.pages.dev`; it fetches `/manifest.json` and then the
versioned bundle path from that manifest.

`_headers` sets `manifest.json` to no-cache and versioned files to immutable
cache. It also sets no-sniff, frame and CSP baseline headers. The version is
the SHA-256 of the bundle, so changed content always gets a new immutable URL.
The App requires manifest schema 2 and verifies the SHA-256 and byte count
before accepting a bundle.
When updating, run `python3 scripts/export_dev_remote.py` on `main`,
then replace this branch's root with the generated `dist/` files.

Generated at `2026-12-27T18:58:59+08:00`. Do not put the app source, tokens or original
private data here.
