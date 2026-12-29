
import math

def on_start(ctx):
    ctx.ent_spawn("rotor", "crate", (60, 0, 45), frozen=True)
    ctx.state["angle"] = 0

def on_tick(ctx):
    a = ctx.state["angle"] + ctx.dt * 45
    ctx.state["angle"] = a
    ctx.ent_angles("rotor", (0,a,0))
    ctx.ent_color("rotor", (60,210,240))
    if ctx.entity("rotor")["valid"]:
        print("Rotor entity:", ctx.entity("rotor")["id"])
