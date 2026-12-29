# PyWire example: pulse generator
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    print("PyWire online")

def on_tick(ctx):
    speed = max(0.5, abs(ctx.input("A")))
    phase = ctx.state.get("phase", 0.0) + ctx.dt * speed
    ctx.state["phase"] = phase
    pulse = (math.sin(phase) + 1.0) * 0.5
    ctx.output("A", pulse * 100)
    ctx.output("B", ctx.input("B") * 2)
    ctx.color(35, int(90 + 165 * pulse), 255)
    ctx.text(f"Pulse: {pulse:.2f}")
