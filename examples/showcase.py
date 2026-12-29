# PyWire example: chip showcase — all 4 silhouettes rendered as holograms.
# Each hologram matches its variant's real geometry:
#   v1 CYAN CORE    — standard chip (45x45, z: -3..6.2, 4012 tris)
#   v2 AMBER VAULT  — low, wide vault (45x45, z: -3..3.55, 1868 tris)
#   v3 GOLD EDGE    — thin plaque (45x45, z: -3..2.85, 1440 tris)
#   v4 SILVER WHITE — tall tower (45x45, z: -3..8.2, 1968 tris)
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Chip showcase loaded")

def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase

    # v1 — standard chip (45x45 footprint, moderate height, cyan)
    ctx.holo(1, "cube", (-38, 0, 35), (16, 16, 10), (30, 210, 240, 225), (0, math.sin(phase * 1.8) * 18, 0))

    # v2 — low, wide vault (45x45 footprint, flat, amber)
    ctx.holo(2, "cube", (-13, 0, 32), (24, 24, 6), (255, 175, 80, 230), (0, math.sin(phase * 2.6) * 22, 0))

    # v3 — thin plaque (45x45 footprint, lowest, teal/gold)
    ctx.holo(3, "cube", (13, 0, 34), (22, 22, 4), (230, 220, 110, 225), (0, math.sin(phase * 3.4) * 25, 0))

    # v4 — tall tower (45x45 footprint, tallest, silver/white)
    ctx.holo(4, "cube", (38, 0, 38), (14, 14, 22), (235, 245, 255, 235), (0, math.sin(phase * 4.2) * 28, 0))

    # tint the chip under the showcase
    pulse = (math.sin(phase * 3.0) + 1.0) * 0.5
    ctx.color(40 + int(180 * pulse), 200, 240)
    ctx.text(f"SHOWCASE  |  #{ctx.tick}")
