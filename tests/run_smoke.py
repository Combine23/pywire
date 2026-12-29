"""PyWire Core 2.0 — standalone smoke test runner (no pytest required).

Usage:  python tests/run_smoke.py
Exit codes: 0 = all examples pass, 1 = at least one failure.
"""
import ast
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
BRIDGE = REPO.parent / "PyWire_2.0" / "bridge"
sys.path.insert(0, str(BRIDGE))

import pywire_bridge  # noqa: E402

EXAMPLES = [
    "chess.py",
    "core_showcase.py",
    "counter.py",
    "composition.py",
    "custom_wire_ports.py",
    "egp_dashboard.py",
    "linked_target.py",
    "managed_prop.py",
    "notification.py",
    "pulse.py",
    "rubiks_cube.py",
    "selection.py",
    "showcase.py",
    "wire_logic.py",
]


def main():
    failures = []
    for name in EXAMPLES:
        path = REPO / "examples" / name
        if not path.exists():
            failures.append(f"{name}: missing file")
            print(f"FAIL  {name}: missing file")
            continue
        src = path.read_text(encoding="utf-8")
        try:
            ast.parse(src)
        except Exception as e:
            failures.append(f"{name}: ast.parse error: {e}")
            print(f"FAIL  {name}: ast.parse error: {e}")
            continue
        try:
            out = pywire_bridge.execute({"source": src, "first": True})
        except Exception as e:
            failures.append(f"{name}: bridge exception: {e}")
            print(f"FAIL  {name}: bridge exception: {e}")
            continue
        if out.get("ok") is True:
            print(f"PASS  {name}: ok=True, commands={sorted(out.get('commands', {}).keys())}")
        else:
            failures.append(f"{name}: error={out.get('error')}")
            print(f"FAIL  {name}: error={out.get('error')}")
    print()
    if failures:
        print(f"SMOKE TESTS FAILED: {len(failures)} failure(s)")
        for f in failures:
            print(" -", f)
        return 1
    print(f"SMOKE TESTS PASSED: {len(EXAMPLES)}/{len(EXAMPLES)} examples OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
