
def on_start(ctx):
    ctx.wire_ports(["Speed","Enable"], ["Result","Active"])
    print("Custom ports ready")

def on_input(ctx):
    print("Changed:", ctx.changed_inputs)

def on_tick(ctx):
    active = ctx.input("Enable") > 0
    ctx.output("Result", ctx.input("Speed") * 10 if active else 0)
    ctx.output("Active", 1 if active else 0)
