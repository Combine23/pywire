import re, sys
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent / "addon"
issues = []

models = sorted((BASE / "models" / "pywire").glob("*"))
print("models/pywire:", len(models), "files")
for v in ["v1", "v2", "v3", "v4"]:
    mdl = BASE / "models" / "pywire" / f"python_chip_{v}.mdl"
    for ext in [".vvd", ".phy", ".dx80.vtx", ".dx90.vtx"]:
        d = BASE / "models" / "pywire" / f"python_chip_{v}{ext}"
        if not d.exists():
            issues.append(f"missing {v}{ext}")
    if not mdl.exists():
        issues.append(f"missing {v}.mdl")
    else:
        new_text = mdl.read_bytes().decode("latin1")
        if f"models\\pywire\\{v}\\" not in new_text:
            issues.append(f"{v}: mdl path not patched correctly")
for v in ["v1", "v2", "v3", "v4"]:
    folder = BASE / "materials" / "models" / "pywire" / v
    vmt = list(folder.glob("*.vmt")) if folder.exists() else []
    names = sorted(p.stem for p in vmt)
    if len(vmt) != 9:
        issues.append(f"{v}: expected 9 vmt, found {len(vmt)}")
    else:
        print(f"  {v}: 9 materials OK ({names[0]} ...)")

src = (BASE / "lua" / "autorun" / "pywire.lua").read_text(encoding="utf-8")
inline = src.count('name = "')
legacy = src.count('name="')
print(f"EXAMPLES entries: {inline + legacy} ({inline} inline + {legacy} legacy)")
print("resource.AddFile variant models:", "v1" in src and "v2" in src and "v3" in src and "v4" in src)
print("resource.AddFile variant materials:", "materials/pywire/" in src and "variant..\"/" in src)

cl_spawnmenu = (BASE / "lua" / "pywire" / "cl_spawnmenu.lua").read_text(encoding="utf-8")
n_cards = cl_spawnmenu.count("card(")
print("cl_spawnmenu card() call sites:", n_cards)
if "pywire_spawn_variant" not in cl_spawnmenu:
    issues.append("client does not send pywire_spawn_variant")
sv = (BASE / "lua" / "pywire" / "sv_engine.lua").read_text(encoding="utf-8")
if "pywire_spawn_variant" not in sv:
    issues.append("server does not handle pywire_spawn_variant")
if "variant" not in sv:
    issues.append("SpawnChip does not accept variant")
init = (BASE / "lua" / "entities" / "pywire_chip" / "init.lua").read_text(encoding="utf-8")
if "pendingChipVariant" not in init:
    issues.append("init.lua does not read pendingChipVariant")

print()
if issues:
    print("ISSUES:")
    for i in issues:
        print(" -", i)
    sys.exit(1)
print("ADDON STRUCTURE VERIFIED.")
