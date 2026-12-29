# Contributing to PyWire Core 2.0

This file documents the actual workflows used in this repository. Only the steps that are verified in-repo are described here — no invented tooling.

## How to add a new chip variant

1. **Generate .smd/.qc/.phy** — edit `model_source/build_variants_v2.py`:
   - Add a new variant block in `build_variant_mesh(kind)` (e.g. `if kind == "v5": ...`). All variants share the **45 x 45 footprint** (world units 2.25 x 2.25) but have genuinely different silhouettes.
   - Update the `collision_z1` map with a new height (`{"v1": 6.2, "v2": 3.65, "v3": 2.95, "v4": 8.3, "v5": <z>}[kind]`) so the collision box matches the silhouette.
   - The script writes `.smd`, `.smd` (phys), `.qc` automatically with `$cdmaterials "models/pywire/vN/"`. Do **not** hand-edit the .qc after generation — regenerate instead.

2. **Compile** with studiomdl.exe:

   ```
   "C:\Program Files (x86)\Steam\steamapps\common\GarrysMod\garrysmod\bin\win64\studiomdl.exe" <qc-path>
   ```

   studioCMDDL writes `.mdl`, `.phy`, `.vvd`, `.dx80.vtx`, `.dx90.vtx` to the **base game** folder (`garrysmod\models\pywire\`), not the addon. Copy the four `.mdl`, `.phy`, `.vvd`, `.dx80.vtx`, `.dx90.vtx` files into `addon/models/pywire/python_chip_vN.*`. Delete the base-game duplicate after copy.

3. **Add per-variant materials** — create `addon/materials/models/pywire/vN/` with 9 `.vmt` files (amber, bezel, board, ceramic, chassis, cyan, glass, gold, white). Each `.vmt` is chmod+qtextured to match the variant's accent color.

4. **Register in autorun.lua** — add a new entry to `PYWIRE.VARIANTS` in `addon/lua/autorun/pywire.lua`:

   ```lua
   v5 = { model = "models/pywire/python_chip_v5.mdl", title = "VARIANT NAME", desc = "Short description." },
   ```

   And extend `resource.AddFile` in the same file so the client resolves the materials.

5. **Verify** — run both verification scripts:

   ```
   python work/verify_addon.py
   python work/verify_structure.py
   ```

   Both must exit zero and report `ADDON STRUCTURE VERIFIED.`

6. **Commit and push** — see "How to commit" below.

## How to add a new example

1. Write the Python file. It must parse as CPython 3 and pass the bridge AST validator (no `__import__`, no classes, no lambdas, no private names like `_`). Reference files live in `examples/*.py`.

2. Wire it inline in `addon/lua/autorun/pywire.lua` inside `PYWIRE.EXAMPLES`. Use the same pattern as the existing entries:

   ```lua
   { name = "Example name", code = [=[
   import math

   def on_start(ctx):
       ctx.egp_clear()
       print("Example loaded")

   def on_tick(ctx):
       ctx.text("hello")
   ]=] },
   ```

   Inline code is what the in-game picker actually executes; the `.py` file in `examples/` is the standalone reference.

3. **Verify** the example:

   ```
   python work/verify_addon.py
   python -c "import pywire_bridge; open('examples/<file>.py').read()"  # smoke check
   ```

   The bridge must return `{"ok": True}` on `pywire_bridge.execute({"source": <code>, "first": True})`.

4. **Verify** `work/verify_structure.py` reports the new EXAMPLES entries count.

5. Commit and push.

## How to verify changes

- `python work/verify_addon.py` — checks Lua file order, variant models, README structure, example parseability.
- `python work/verify_structure.py` — checks `.mdl` files, materials, `resource.AddFile` registration, Q-menu card count.
- Both must pass before commit. They are designed to be idempotent.
- The bridge (`PyWire_2.0/bridge/pywire_bridge.py`) provides `pywire_bridge.execute({"source": <code>, "first": True})` — return value is `{"ok": True/False, "commands": {...}, "logs": [...], "error": ...}`. Use it for smoke-testing new example files.

## How to commit and push

1. Stage only the files you changed — never `git add -A`.
2. Use a concise English message following the existing style (`Add <feature> example (verified via bridge)`).
3. `git commit -m "<message>"`.
4. `git push origin master`.
5. Confirm with `git ls-remote origin master` — the hash must match the commit you pushed.

## Code style

- **Python 3.10+** (bundled runtime is Python 3.12). AST validator forbids `__import__`, classes, lambdas, and private names (`_`).
- **Lua** follows the existing 2-space indent style in `addon/lua/`.
- **File names** follow `snake_case.py`.
- **Examples** must be self-contained single files; the picker executes the inline code, not the `.py`.

## What is NOT in this repository

- Game assets (`.mdl`/`.vmt` binaries) — generated and compiled but kept in-repo.
- A real Workshop model — explicitly not used, by design.
