"""PyWire Core 2.0 — smoke tests for the 12 examples in examples/.

Run via `pytest tests/` (requires pytest, e.g. via `pip install pytest`).
For local verification without pytest, use `python tests/run_smoke.py`.
"""
import ast
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
BRIDGE = REPO.parent / "PyWire_2.0" / "bridge"
sys.path.insert(0, str(BRIDGE))

import pywire_bridge  # noqa: E402

EXAMPLES = [
    "core_showcase.py",
    "counter.py",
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


def example_path(name):
    return REPO / "examples" / name


@pytest.mark.parametrize("name", EXAMPLES)
def test_example_parses(name):
    """Every example must parse as valid CPython."""
    src = example_path(name).read_text(encoding="utf-8")
    ast.parse(src)


@pytest.mark.parametrize("name", EXAMPLES)
def test_example_bridge_execute(name):
    """Every example must execute via the bridge with ok=True."""
    src = example_path(name).read_text(encoding="utf-8")
    out = pywire_bridge.execute({"source": src, "first": True})
    assert out.get("ok") is True, f"{name}: error={out.get('error')} logs={out.get('logs')}"
