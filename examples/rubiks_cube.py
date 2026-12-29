# PyWire example: Rubik's cube 3x3 — rendered as a rotating holographic set.
# The cube floats above the chip and slowly rotates about its own vertical axis.
# No external entities are spawned, so it works in a sandboxed session.
import math

# Standard Rubik's cube face colors (white/yellow, green/orange, blue/red)
FACES = [
    ("up",    "z",  1, (242, 238, 231)),   # white
    ("down",  "z", -1, (255, 207,  63)),   # yellow
    ("front", "y",  1, ( 46, 208, 114)),   # green
    ("back",  "y", -1, (245, 138,  43)),   # orange
    ("right", "x",  1, (215,  49,  62)),   # red
    ("left",  "x", -1, ( 47, 122, 224)),   # blue
]

CENTER = (0.0, 0.0, 56.0)   # cube center, relative to the chip
U = 11.0                     # unit pitch (3 units + 2 gaps = 32 units across)
STICKER = 9.9
THICK = 1.5
HALF = 1.5 * U               # 16.5 — distance from center to face surface


def rotz(x, y, theta):
    c, s = math.cos(theta), math.sin(theta)
    return x * c - y * s, x * s + y * c


def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Rubik's Cube 3x3 example loaded")
    ctx.text("RUBIK / 3x3")


def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase
    theta = phase * 0.35
    deg = math.degrees(theta)

    # Solid dark core of the cube.
    ctx.holo(1, "cube", CENTER, (30, 30, 30), (20, 22, 28, 235), (0, deg, 0))

    idx = 2
    for key, axis, sign, color in FACES:
        r, g, b = color
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                if axis == "z":
                    p = (i * U, j * U, sign * HALF)
                    scale = (STICKER, STICKER, THICK)
                elif axis == "y":
                    p = (i * U, sign * HALF, j * U)
                    scale = (STICKER, THICK, STICKER)
                else:  # axis == "x"
                    p = (sign * HALF, i * U, j * U)
                    scale = (THICK, STICKER, STICKER)
                # Rotate the sticker around the cube center (z axis).
                x, y = rotz(p[0], p[1], theta)
                pos = (CENTER[0] + x, CENTER[1] + y, CENTER[2] + p[2])
                ctx.holo(idx, "cube", pos, scale, (r, g, b, 255), (0, deg, 0))
                idx += 1

    ctx.color(80, 210, 255)
    ctx.text(f"RUBIK 3x3  |  #{ctx.tick}")
