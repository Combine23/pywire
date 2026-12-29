# PyWire Core 2.0

**Python runtime for Garry's Mod** — spawn a chip, run Python code on it, draw holograms and EGP-screens from that code.

PyWire 2.0 turns Garry's Mod into an interactive Python lab: the Python code runs in a local CPython worker (`pywire_bridge.py`), and the in-game chip renders the result as holograms, 2D EGP panels and wire-ports.

## Chips

4 chassis variants — four distinct geometries, four color sets:

| Variant | Chassis | Accent |
|---------|---------|--------|
| **CYAN CORE** (v1) | standard chip (45x45, 6.2 z) | cyan glow |
| **AMBER VAULT** (v2) | low, wide vault (45x45, 3.55 z) | amber glow |
| **GOLD EDGE** (v3) | thin plaque (45x45, 2.85 z) | teal glow |
| **SILVER WHITE** (v4) | tall tower (45x45, 8.2 z) | cyan glow |

All four variants share the same 45 x 45 footprint (2.25 x 2.25 world units at `SetModelScale(2.25/45)`) but have genuinely different silhouettes — different heights, board placement and tower fins — and different physics collision heights.

![Four chip silhouettes](docs/silhouettes.svg)

Each chip is a **2.25 x 2.25 world-unit square** (45 x 45 .smd units at `SetModelScale(2.25/45)`). Spawns at the cursor with a physics body (`SOLID_VPHYSICS`, mass 15).

## Installation

### Windows
```
1. Clone or copy this repo
2. Run INSTALL.bat (or install.ps1) — it finds Garry's Mod and copies `addon/` into `GarrysMod/garrysmod/addons/pywire`
3. Run START_BRIDGE.bat — starts the local CPython runtime
4. Launch Garry's Mod
```

### macOS / Linux
```
1. Clone or copy this repo
2. Run `./run_install.sh` (or `bash install.sh`) — it finds Garry's Mod and copies `addon/` into `<garrysmod>/addons/pywire`
3. Start the bridge (see `PyWire_2.0/bridge/` — the Windows START_BRIDGE.bat has no Unix equivalent yet)
4. Launch Garry's Mod
```

A portable CPython runtime (Python 3.12) ships inside `PyWire_2.0/runtime/`. If it cannot start, install Python 3.10+ from <https://www.python.org/downloads/> and point `PYWIRE_PYTHON` at it.

## Usage

1. Open `Q` menu -> **Python** tab (last tab in the row, next to "Утилиты")
2. Pick a chip variant -> **SPAWN** (one click) -> chip appears at the cursor
3. Press **E** on the chip -> **editor** (embedded Lua/Python)
4. Load an **example** (e.g. "Rubik's cube 3x3") -> wait for `Run`
5. Delete a chip: pick its row in ACTIVE PYTHON CHIPS -> **DELETE SELECTED CHIP**
6. Link a chip to a prop / EGP / Display: **R** on the chip, then **R** on the target

## Examples

14 Python files in `examples/`, 16 wired into the editor picker (`addon/lua/autorun/pywire.lua`) — 9 inline + 7 appended via `table.insert`:

**How they are wired.** The `examples/*.py` files in this repository are standalone reference files. They are **not** loaded from disk by the game — the in-game picker executes the `code = [=[...]=]` inline block embedded in `addon/lua/autorun/pywire.lua` (for in-game single-file simplicity). The `.py` files are used by the pytest suite (`tests/`) and for bridge smoke-testing. To add an example: write the `.py` (verify via bridge) and mirror the same code inline in `autorun.lua` — see `CONTRIBUTING.md`.

| Example | What it does |
|---------|--------------|
| Pulse generator | continuous pulse from built-in A port |
| Persistent counter | increments on each positive A input |
| Wire logic controller | pulse-outs on wire-edge |
| Physics - hop (own chip) | physics hop on wire-edge |
| Position sensor | reports world-position via wire |
| Notification banner (pulse) | pulser banner above EGP |
| Chip showcase (4 silhouettes) | 4 holograms, one per silhouette — for visual check |
| Variant picker (selection) | 4 silhouettes, A port cycles selection, output Selection/Variant |
| Composition (showcase + select) | B toggles showcase/select mode, A cycles selection in select mode, outputs Mode/Selection/Variant |
| Core 2.0 / Holograms + EGP | holograms + 2D EGP panel + 4 wire ports |
| Rubik's cube 3x3 | rotating holographic 3x3 cube |
| Custom Wire ports | custom A/B/C/D ports with logging |
| Managed prop / Entity control | spawn and control entities (target/freeze/force) |
| Linked prop / Wire target | attach a prop to the chip via wire |
| EGP dashboard | 512x512 EGP dashboard |
| Chess (bot, 3x3) | human = white vs minimax black bot; EGP board + 4 buttons (A/B cycle, C confirm, D reset) |

## Architecture

![PyWire Core 2.0 architecture](docs/architecture.svg)

```
addon/
  lua/autorun/pywire.lua          — EXAMPLES, VARIANTS, entity registration
  lua/entities/pywire_chip/       — init.lua (scale + physics), cl_init.lua (3D2D overlay), shared.lua
  lua/entities/pywire_display/    — standalone EGP-emitter
  lua/entities/pywire_holo/       — standalone hologram
  lua/pywire/cl_editor.lua        — embedded editor + EXAMPLES picker
  lua/pywire/cl_spawnmenu.lua     — Q-menu Python tab (4 cards + display + QUICK START + chips list)
  lua/pywire/cl_studio.lua        — Studio UI
  lua/pywire/cl_visual.lua        — rendering holograms/EGP on the chip
  lua/pywire/sv_engine.lua        — server: spawn, actions, delete chip, bridge handshake
  lua/pywire/sv_pylang.lua        — restricted Python-AST interpreter (no Lua codegen)
  lua/pywire/sv_visual.lua        — removal / drawing of objects on the chip
  models/pywire/                   — 6 .mdl (chip + v1-v4 + display) + .phy/.vvd/.dx80.vtx/.dx90.vtx
  materials/models/pywire/         — 9 base vmt + 4 variants x 9
```

**Python side** (local machine, not in-game): `PyWire_2.0/bridge/pywire_bridge.py` — a bounded CPython worker (AST validator, 150k instruction budget, subprocess for foreign calls). The game talks to it through `data/pywire_bridge/{inbox,outbox,heartbeat.json}`.

## Gallery

### Architecture
![PyWire Core 2.0 architecture](docs/architecture.svg)

### Four chip silhouettes
![Four chip silhouettes](docs/silhouettes.svg)

> **How to add screenshots**: capture a screenshot inside Garry's Mod (e.g., the Q-menu tab, the chip, or a running example). Save it as `.png` into `docs/` (e.g., `docs/screenshot-qmenu.png`), then add it to a gallery subsection with standard Markdown image syntax:
>
> ```markdown
> ![Screenshot: Q-menu](docs/screenshot-qmenu.png)
> ```
>
> The gallery section accepts any `.png`/`.jpg`/`.svg` in `docs/`. The two SVG illustrations above are generated programmatically and committed to the repo; real in-game screenshots require running the game and adding them manually.

## FAQ

**Why does the picker execute inline code, not the `.py` files in `examples/`?**
The in-game picker runs single self-contained programs (Lua-embedded). The `.py` files in `examples/` are standalone reference files — used by the pytest suite (`tests/`) and for bridge smoke-testing. To add a new example: write the `.py`, verify via bridge, then mirror the code inline in `autorun.lua` — see `CONTRIBUTING.md`.

**Why do all 4 variants have the same 45 x 45 footprint?**
All variants use the uniform `SetModelScale(2.25/45)` in `init.lua`. Keeping the footprint consistent means the same physics body size and spawn offset work in-game regardless of silhouette. Heights, board placement and tower fins differ — so the silhouettes read visually distinct.

**Why is there no Workshop model?**
Per the project brief: the model is hand-crafted (4 distinct silhouettes generated via `build_variants_v2.py`), not imported from Workshop. The four silhouettes are generated from a single build script, not from a Workshop download.

**Why is the chip limit 24 per player?**
Hardcoded in `cl_spawnmenu.lua` (`pywire_chips` limit, `MAX_CHIPS_PER_PLAYER`). Multiplayer is multi-player with server opt-in and superadmin only.

**How do I verify changes without opening the game?**
- `python scripts/verify_addon.py` — brace/bracket balance + EXAMPLES parseability
- `python scripts/verify_structure.py` — .mdl files, materials, resource.AddFile registration
- `python tests/run_smoke.py` — AST parse + bridge execute for every example
- `python -m pytest tests/` — when pytest is available (CI runs this)

**Why does `python -m pytest tests/` skip bridge tests in CI?**
The bridge (`PyWire_2.0/bridge/`) lives outside this repo (it's the local CPython worker). In CI only the repo is checked out, so `pywire_bridge` is unavailable and `test_example_bridge_execute` tests skip gracefully. `test_example_parses` always runs.

## Requirements

- Garry's Mod
- Python 3.10+ (bundled: Python 3.12)
- Singleplayer, or multiplayer with server opt-in and superadmin only (per `P.Allowed`)

## Honest limitations

- Python tab is only in the `Q` menu (not HUD / menus).
- Chip limit: 24 per player (`pywire_chips` limit).
- Python code is bounded by AST validator (no `__import__` except `math`, no classes, no lambdas).
- In-game chip rendering and the 2.25 x 2.25 footprint have been verified at the file / .smd / .mdl / structure / git level, not visually in a running session.
