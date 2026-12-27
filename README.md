# TopicRadar · data branch

This orphan branch contains **prebuilt static data only**, used as the static
data origin for the TopicRadar iOS App. It has no application code and no
credentials.

- Data source: BiliBili-Analyzer `result` branch / Bilibili public popular API
  (9 daily snapshots, 2026-12-19 to 2026-12-27).
- Latest snapshot: `2026-12-27T19:00:56+08:00`
- Version: `4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18`
- Manifest schema: 2
- Bundle bytes: `3717824`
- Bundle SHA-256: `4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18`
- Entry point: [`manifest.json`](manifest.json)
- Bundle: [`v/4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18/seed_bundle.json`](v/4e890fcb0980efd0c60ef15346c26068e288a357b5238d6204262ed23a219d18/seed_bundle.json)

## Cloudflare Pages settings

- Production branch: `data`
- Framework preset: None
- Build command: leave blank
- Build output directory: `/` (the repository root; files are already built)

The App's remote base URL is `https://tjutrendradar.space`. It fetches
`/manifest.json` and then the versioned bundle path from that manifest.

`_headers` sets `manifest.json` to no-cache and versioned files to immutable
cache. It also sets no-sniff, frame and CSP baseline headers. The version is
the SHA-256 of the bundle, so changed content always gets a new immutable URL.
The App requires manifest schema 2 and verifies the SHA-256 and byte count
before accepting a bundle.
When updating, run `python3 scripts/export_dev_remote.py` on `main`,
then replace this branch's root with the generated `dist/` files.

Generated at `2026-12-27T19:49:16+08:00`. Do not put the app source, tokens or original
private data here.
