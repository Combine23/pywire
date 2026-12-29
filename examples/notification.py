# PyWire example: pulsing notification banner rendered as holograms.
# Inspired by the Starfall-chips NotificationLib idea (notifications + animations).
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Notification banner example loaded")

def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase
    pulse = (math.sin(phase * 4.0) + 1.0) * 0.5
    # banner bar + a thin pulsing underline
    ctx.holo(1, "cube", (0.0, 0.0, 50.0), (56.0, 6.0, 6.0), (20, 95, 120, 235), (0.0, 0.0, 0.0))
    ctx.holo(2, "cube", (0.0, 0.0, 46.0), (54.0, 3.0, 3.0), (40 + int(200 * pulse), 200, 240, 210), (0.0, 0.0, 0.0))
    ctx.color(40 + int(200 * pulse), 200, 240)
    ctx.text(f"NOTIFY  |  #{ctx.tick}")
