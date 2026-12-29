# PYTHON CORE / visual showcase
import math

def on_start(ctx):
    ctx.wire_ports(["Speed"], ["Pulse", "Height"])
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("PYTHON CORE 2.0 / ONLINE")

def on_tick(ctx):
    speed = max(0.8, abs(ctx.input("Speed")))
    t = ctx.state.get("phase", 0) + ctx.dt * speed
    ctx.state["phase"] = t
    pulse = (math.sin(t) + 1) / 2
    ctx.output("Pulse", pulse * 100)
    ctx.output("Height", ctx.position[2])
    ctx.output("A", pulse * 100)
    ctx.text(f"CORE ONLINE | {ctx.tick}")

    # A non-solid, animated 3D holo array.
    ctx.holo(1, "sphere", (0, 0, 38), 1.4,
             (70, 215, 255, 210))
    for i in range(6):
        a = t + i * math.tau / 6
        pos = (math.cos(a)*30, math.sin(a)*30, 38 + math.sin(a*2)*7)
        ctx.holo(i+2, "cube", pos, (0.38,0.38,0.38),
                 (255, 184, 64, 225), (a*30, a*50, 0))

    # EGP objects; preview in Studio or link an EGP / Python Display.
    ctx.egp_box(1, 256, 256, 512, 512, (12, 23, 38))
    ctx.egp_text(2, "PYTHON / CORE 2.0", 25, 30, 30, (92, 226, 245))
    ctx.egp_line(3, 25, 78, 487, 78, (66, 158, 195), 2)
    ctx.egp_text(4, f"TICK  {ctx.tick}", 25, 110, 24)
    ctx.egp_text(5, f"PULSE  {pulse*100:.1f}%", 25, 158, 25, (255, 186, 73))
    ctx.egp_box(6, 256, 224, 450, 28, (33, 49, 65))
    ctx.egp_box(7, 31 + 225*pulse, 224, 450*pulse, 28, (45, 213, 189))
    ctx.egp_circle(8, 256+math.cos(t)*90, 355+math.sin(t)*65, 34, 34, (255, 186, 73))
    ctx.egp_circle(9, 256, 355, 48, 48, (62, 209, 242))
