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
- **Chess bot example** (`examples/chess.py`) — chess 3x3 vs minimax bot (alpha-beta, depth 2 / node budget 40). Human = white, bot = black. EGP board + 4 physical buttons (A/B cycle move, C confirm, D reset). Legal moves, check/checkmate, stalemate, en passant, promotion, 50-move rule. Verified via bridge (full game flow: START → human move → bot replies → turn returns to white).
- **README.md** — installation, usage, architecture, current example list, honest limitations.

### Notable limitations (honest)

- **No castling** in the chess example — it was cut to fit the bridge's 4000-AST-node / 150k-instruction limits. Regular pawn/king/queen/rook/bishop/knight moves, en passant and promotion work, but castling rights are not implemented (kings and rooks still move normally, just without the castle move).
- **No repetition/threefold-repetition draw** in the chess example — only mate/stalemate/50-move-rule are detected.
- **Shallow search** — due to the per-execution instruction budget, the bot searches only one half-ply (depth 2) with a hard node budget of 40, not a full 4-5-ply strong engine. See `examples/chess.py` header.
- **In-clip studio UI** — the in-game EXAMPLES picker loads `examples/chess.py` as an inline block (same code, verified via ast.parse + bridge).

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
