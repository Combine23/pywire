# PyWire example: variant picker — select one of 4 chip variants via wire port A.
# Selected variant glows full opacity; other variants are dimmed for context.
import math

# (variant name, holo color RGB, silhouette scale, z-height)
VARIANTS = [
    ("CYAN CORE",    (30,  210, 240), (16, 16, 10), 6.2),
    ("AMBER VAULT",  (255, 175,  70), (24, 24,  6), 3.55),
    ("GOLD EDGE",    (230, 220, 100), (22, 22,  4), 2.85),
    ("SILVER WHITE", (235, 245, 255), (14, 14, 22), 8.2),
]

def on_start(ctx):
    ctx.wire_ports([], ["Selection", "Variant"])
    ctx.state["selection"] = 0
    ctx.state["last_a"] = 0.0
    ctx.egp_clear()
    print("Variant picker loaded")

def on_tick(ctx):
    a = ctx.input("A")
    # cycle selection when A crosses from low-or-zero to positive
    if a > 0.5 and ctx.state.get("last_a", 0.0) <= 0.5:
        ctx.state["selection"] = (ctx.state["selection"] + 1) % 4
    ctx.state["last_a"] = a

    sel = ctx.state["selection"]
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase

    # render 4 holograms — selected is brighter and bigger, others dimmed
    for i, (name, rgb, scale, z_height) in enumerate(VARIANTS):
        is_sel = (i == sel)
        alpha = 235 if is_sel else 90
        s_x, s_y, s_z_default = scale
        s_z = 16 if is_sel else s_z_default
        pos = (-27 + i * 18, 0, 32)
        ctx.holo(i + 1, "cube", pos, (s_x, s_y, s_z), (rgb[0], rgb[1], rgb[2], alpha), (0, math.sin(phase * 2.0) * 20, 0))

    name = VARIANTS[sel][0]
    rgb = VARIANTS[sel][1]
    pulse = (math.sin(phase * 3.0) + 1.0) * 0.5
    ctx.color(rgb[0], rgb[1], rgb[2])
    ctx.text(f"PICK  {sel + 1}/4  |  {name}  |  #{ctx.tick}")
    ctx.output("Selection", sel + 1)
    ctx.output("Variant", sel)
