# PyWire example: composition — showcase + selection toggle combined.
# Mode 0 (showcase): all 4 silhouettes glow in sequence.
# Mode 1 (select): A cycles the selection; selected glows full, others dimmed.
import math

# (variant name, holo color RGB, silhouette scale)
VARIANTS = [
    ("CYAN CORE",    (30,  210, 240), (16, 16, 10)),
    ("AMBER VAULT",  (255, 175,  70), (24, 24,  6)),
    ("GOLD EDGE",    (230, 220, 100), (22, 22,  4)),
    ("SILVER WHITE", (235, 245, 255), (14, 14, 22)),
]

def on_start(ctx):
    ctx.wire_ports([], ["Mode", "Selection", "Variant"])
    ctx.state["selection"] = 0
    ctx.state["mode"] = 0
    ctx.state["last_a"] = 0.0
    ctx.state["last_b"] = 0.0
    ctx.egp_clear()
    print("Composition loaded")

def on_tick(ctx):
    a = ctx.input("A")
    b = ctx.input("B")

    # B toggles mode (showcase <-> select)
    if b > 0.5 and ctx.state.get("last_b", 0.0) <= 0.5:
        ctx.state["mode"] = (ctx.state["mode"] + 1) % 2
    ctx.state["last_b"] = b

    # A cycles selection in select mode
    if ctx.state["mode"] == 1 and a > 0.5 and ctx.state.get("last_a", 0.0) <= 0.5:
        ctx.state["selection"] = (ctx.state["selection"] + 1) % 4
    ctx.state["last_a"] = a

    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase

    mode = ctx.state["mode"]
    sel = ctx.state["selection"]

    for i, (name, rgb, scale) in enumerate(VARIANTS):
        is_sel = (mode == 1 and i == sel)
        s_x, s_y, s_z_default = scale
        if mode == 0:
            alpha = 225
            s_z = s_z_default
        else:
            alpha = 235 if is_sel else 90
            s_z = 16 if is_sel else s_z_default
        pos = (-27 + i * 18, 0, 32)
        ctx.holo(i + 1, "cube", pos, (s_x, s_y, s_z), (rgb[0], rgb[1], rgb[2], alpha), (0, math.sin(phase * 2.0) * 20, 0))

    sel_name = VARIANTS[sel][0]
    sel_rgb = VARIANTS[sel][1]
    ctx.color(sel_rgb[0], sel_rgb[1], sel_rgb[2])
    if mode == 0:
        ctx.text(f"SHOWCASE  |  #{ctx.tick}")
    else:
        ctx.text(f"SELECT  {sel + 1}/4  |  {sel_name}  |  #{ctx.tick}")

    ctx.output("Mode", mode)
    ctx.output("Selection", sel + 1 if mode == 1 else 0)
    ctx.output("Variant", sel if mode == 1 else 0)
