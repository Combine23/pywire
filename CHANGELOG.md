# Changelog

All notable changes to **PyWire Core 2.0** are documented in this file.

Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Core 2.0] — 2026-12-29

### Added

- **4 distinct chip silhouettes** (v1-v4) — `build_variants_v2.py` generates per-variant .smd/.qc/.phy/.mdl files:
  - v1 CYAN CORE — standard chip (45x45, z=6.2) — 4012 triangles
  - v2 AMBER VAULT — low, wide vault (45x45, z=3.55) — 1868 triangles
  - v3 GOLD EDGE — thin plaque (45x45, z=2.85) — 1440 triangles
  - v4 SILVER WHITE — tall tower (45x45, z=8.2) — 1968 triangles
- **Per-variant materials** — 9 .vmt per variant (amber, bezel, board, ceramic, chassis, cyan, glass, gold, white), each QC pointing at `models/pywire/vN/`.
- **Per-variant collision boxes** — `collision_z1` heights 6.2 / 3.55 / 2.85 / 8.2 (one per variant).
- **Showcase example** (`examples/showcase.py`) — 4 holograms, one per silhouette, with distinct colors and animation rhythms. Verified via bridge.
- **Variant picker (selection) example** (`examples/selection.py`) — 4 silhouettes, A port cycles the selection, output ports `Selection` / `Variant`. Verified via bridge.
- **Notification banner example** (`examples/notification.py`) — pulsing banner above EGP. Verified via bridge.
- **README.md** — installation, usage, architecture, current example list, honest limitations.

### Changed

- **Chip footprint** — grew through 0.25 → 1.5 → 2.25 world units (SetModelScale `2.25/45`). Overlay (3D2D), spawn offset and sizes scale accordingly.
- **Spontaneous .vtx for dx80/dx90** — README now reflects `.dx80.vtx` / `.dx90.vtx` (not plain `.vtx`).

### Removed

- **Stale `.vtx` base-game files** — previously-stale plain `.vtx` files in `models/pywire/` were removed (only `.dx80.vtx` / `.dx90.vtx` remain).
- **Base-game `models/pywire/` duplicate** — heavy duplicate of addon-shipped models in the installed base game.
- **`patch_new_mdl.py`** — helper left over from the binary-patching approach (no longer needed since `.qc` files carry the correct material paths).

### Fixed

- **Stale-метрика в verify_structure.py** — now counts inline `name = "` and legacy `name="` example entries (was only legacy).

## [Core 2.0] — initial

- PyWire Core 2.0 — Python runtime for Garry's Mod: chip spawning with 4 chassis variants, Q-menu Python tab (configurable cards), editor with EXAMPLES picker, bundled CPython 3.12 runtime.
