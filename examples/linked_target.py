
def on_tick(ctx):
    target = ctx.entity("target")
    if target["valid"]:
        pos = target["position"]
        ctx.output("A", pos[0])
        ctx.output("B", pos[1])
        ctx.output("C", pos[2])
        ctx.ent_color("target", (70,210,255))
        ctx.text(f"TARGET #{target['id']}")
    else:
        ctx.text("LINK A PROP WITH TOOL")
