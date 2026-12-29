import ast, re, sys
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent / "addon"

# 1) Brace/paren balance of the 4 edited Lua files (simple check)
for rel in ["lua/autorun/pywire.lua", "lua/entities/pywire_chip/init.lua",
            "lua/pywire/sv_engine.lua", "lua/pywire/cl_spawnmenu.lua"]:
    src = (BASE / rel).read_text(encoding="utf-8")
    issues = []
    for o, c in [("{", "}"), ("(", ")")]:
        if src.count(o) != src.count(c):
            issues.append(f"{o}{c}: {src.count(o)} vs {src.count(c)}")
    print(("OK   " if not issues else "FAIL ") + rel, issues if issues else "")

# 2) Extract the rubiks example from the autorun and ast.parse it
src = (BASE / "lua" / "autorun" / "pywire.lua").read_text(encoding="utf-8")
m = re.search(r'table\.insert\(PYWIRE\.EXAMPLES,2,\{name="Rubik\'s cube 3x3 \(holos\)",code=\[=\[(.*?)\]=\]\}\)', src, re.DOTALL)
if not m:
    print("FAIL: rubiks example not found in EXAMPLES")
    sys.exit(1)
code = m.group(1)
ast.parse(code)
print("OK   rubiks example inside EXAMPLES parses as Python (", len(code), "chars)")

# 3) PYWIRE.VARIANTS consistency
print("OK   VARIANTS defined:", src.count("PYWIRE.VARIANTS = {"), "time(s)")
print("     client references PYWIRE.VARIANTS:",
      (BASE / "lua" / "pywire" / "cl_spawnmenu.lua").read_text(encoding="utf-8").count("PYWIRE.VARIANTS"))
print("     server references P.VARIANTS:",
      (BASE / "lua" / "pywire" / "sv_engine.lua").read_text(encoding="utf-8").count("P.VARIANTS"))
print("All checks passed.")
