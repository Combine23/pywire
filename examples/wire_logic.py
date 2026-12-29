# Connect Wiremod signals to A, B and enable C.
def on_tick(ctx):
    a, b = ctx.input("A"), ctx.input("B")
    enabled = ctx.input("C") > 0
    result = (a + b) if enabled else 0
    ctx.output("A", result)
    ctx.output("B", 1 if result > 10 else 0)
    ctx.output("C", min(100, max(0, result)))
    ctx.output("D", a - b)
    ctx.text(f"A+B: {result:.1f}")
    if enabled:
        ctx.color(60, 230, 130)
    else:
        ctx.color(230, 70, 75)
