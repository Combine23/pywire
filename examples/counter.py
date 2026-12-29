# PyWire example: state persists between ticks
def on_start(ctx):
    ctx.state["count"] = 0
    print("Counter started")

def on_tick(ctx):
    ctx.state["count"] += 1
    count = ctx.state["count"]
    ctx.output("A", count)
    ctx.text(f"Counter: {count}")
    if count % 10 == 0:
        print("Count", count)
