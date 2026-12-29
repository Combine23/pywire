
def on_tick(ctx):
    v = min(100, max(0, ctx.input("A")))
    ctx.egp_box(1,256,256,512,512,(9,18,30))
    ctx.egp_text(2,"PYWIRE // TELEMETRY",24,25,29,(65,217,238))
    ctx.egp_text(3,f"INPUT A: {v:.2f}",24,110,34)
    ctx.egp_box(4,256,230,460,46,(38,54,78))
    ctx.egp_box(5,26+2.3*v,230,4.6*v,46,(62,222,160))
    ctx.egp_text(6,"512 x 512 / LIVE",24,450,21,(130,160,185))
