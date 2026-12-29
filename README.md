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

```
1. Clone or copy this repo
2. Run INSTALL.bat (or install.ps1) — it finds Garry's Mod and copies `addon/` into `GarrysMod/garrysmod/addons/pywire`
3. Run START_BRIDGE.bat — starts the local CPython runtime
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

13 Python files in `examples/`, 15 wired into the editor picker (`addon/lua/autorun/pywire.lua`) — 9 inline + 6 appended via `table.insert`:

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

## Requirements

- Garry's Mod
- Python 3.10+ (bundled: Python 3.12)
- Singleplayer, or multiplayer with server opt-in and superadmin only (per `P.Allowed`)

## Honest limitations

- Python tab is only in the `Q` menu (not HUD / menus).
- Chip limit: 24 per player (`pywire_chips` limit).
- Python code is bounded by AST validator (no `__import__` except `math`, no classes, no lambdas).
- In-game chip rendering and the 2.25 x 2.25 footprint have been verified at the file / .smd / .mdl / structure / git level, not visually in a running session.
