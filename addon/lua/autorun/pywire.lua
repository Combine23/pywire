PYWIRE = PYWIRE or {}
PYWIRE.VERSION = 2
PYWIRE.CLASS = "pywire_chip"
PYWIRE.MAX_SOURCE = 24000
PYWIRE.PORTS = {"A", "B", "C", "D"}
PYWIRE.VARIANTS = {
    v1 = { model = "models/pywire/python_chip_v1.mdl", title = "CYAN CORE", desc = "Dark chassis with cyan accents.", accent = Color(75,218,232) },
    v2 = { model = "models/pywire/python_chip_v2.mdl", title = "AMBER VAULT", desc = "Bronze chassis with amber glow.", accent = Color(245,166,35) },
    v3 = { model = "models/pywire/python_chip_v3.mdl", title = "GOLD EDGE", desc = "Gold chassis with teal accent.", accent = Color(255,225,77) },
    v4 = { model = "models/pywire/python_chip_v4.mdl", title = "SILVER WHITE", desc = "Light silver body with cyan glow.", accent = Color(232,236,244) },
}
PYWIRE.DEFAULT_CODE = [=[# PyWire / Python 3
# A controls the pulse speed; B is doubled.
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    print("PyWire online")

def on_tick(ctx):
    speed = max(0.5, abs(ctx.input("A")))
    phase = ctx.state.get("phase", 0.0) + ctx.dt * speed
    ctx.state["phase"] = phase
    pulse = (math.sin(phase) + 1.0) * 0.5
    ctx.output("A", pulse * 100)
    ctx.output("B", ctx.input("B") * 2)
    ctx.color(35, int(90 + 165 * pulse), 255)
    ctx.text(f"Pulse: {pulse:.2f}")
]=]

PYWIRE.EXAMPLES = {
    { name = "Pulse generator", code = PYWIRE.DEFAULT_CODE },
    { name = "Persistent counter", code = [=[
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
]=] },
    { name = "Wire logic controller", code = [=[
def on_tick(ctx):
    a = ctx.input("A")
    b = ctx.input("B")
    enabled = ctx.input("C") > 0
    result = (a + b) if enabled else 0
    ctx.output("A", result)
    ctx.output("B", 1 if result > 10 else 0)
    ctx.output("C", min(100, max(0, result)))
    ctx.output("D", a - b)
    ctx.text(f"A+B: {result:.1f}")
    ctx.color(60, 230, 130) if enabled else ctx.color(230, 70, 75)
]=] },
    { name = "Physics - hop (own chip)", code = [=[
# Unfreeze the chip with the physgun.
# Wire A > 0 to gently push the chip upward.
def on_tick(ctx):
    if ctx.input("A") > 0:
        ctx.force(0, 0, 800)
        ctx.color(255, 160, 70)
        ctx.text("THRUST")
    else:
        ctx.color(45, 180, 240)
        ctx.text("READY")
]=] },
    { name = "Position sensor", code = [=[
def on_tick(ctx):
    x, y, z = ctx.position
    ctx.output("A", x)
    ctx.output("B", y)
    ctx.output("C", z)
    ctx.output("D", ctx.velocity[2])
    ctx.text(f"Z: {z:.1f}")
]=] },
    { name = "Notification banner (pulse)", code = [=[
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Notification banner example loaded")

def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase
    pulse = (math.sin(phase * 4.0) + 1.0) * 0.5
    ctx.holo(1, "cube", (0.0, 0.0, 50.0), (56.0, 6.0, 6.0), (20, 95, 120, 235), (0.0, 0.0, 0.0))
    ctx.holo(2, "cube", (0.0, 0.0, 46.0), (54.0, 3.0, 3.0), (40 + int(200 * pulse), 200, 240, 210), (0.0, 0.0, 0.0))
    ctx.color(40 + int(200 * pulse), 200, 240)
    ctx.text(f"NOTIFY  |  #{ctx.tick}")
]=] },
    { name = "Chip showcase (4 silhouettes)", code = [=[
import math

def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Chip showcase loaded")

def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase
    ctx.holo(1, "cube", (-38, 0, 35), (16, 16, 10), (30, 210, 240, 225), (0, math.sin(phase * 1.8) * 18, 0))
    ctx.holo(2, "cube", (-13, 0, 32), (24, 24, 6), (255, 175, 80, 230), (0, math.sin(phase * 2.6) * 22, 0))
    ctx.holo(3, "cube", (13, 0, 34), (22, 22, 4), (230, 220, 110, 225), (0, math.sin(phase * 3.4) * 25, 0))
    ctx.holo(4, "cube", (38, 0, 38), (14, 14, 22), (235, 245, 255, 235), (0, math.sin(phase * 4.2) * 28, 0))
    pulse = (math.sin(phase * 3.0) + 1.0) * 0.5
    ctx.color(40 + int(180 * pulse), 200, 240)
    ctx.text(f"SHOWCASE  |  #{ctx.tick}")
]=] },
    { name = "Variant picker (selection)", code = [=[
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
    if a > 0.5 and ctx.state.get("last_a", 0.0) <= 0.5:
        ctx.state["selection"] = (ctx.state["selection"] + 1) % 4
    ctx.state["last_a"] = a

    sel = ctx.state["selection"]
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase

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
]=] },
    { name = "Composition (showcase + select)", code = [=[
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
    if b > 0.5 and ctx.state.get("last_b", 0.0) <= 0.5:
        ctx.state["mode"] = (ctx.state["mode"] + 1) % 2
    ctx.state["last_b"] = b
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
]=] },
}

local pulse=PYWIRE.DEFAULT_CODE
PYWIRE.DEFAULT_CODE=[=[# PYTHON CORE / visual showcase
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
]=]
table.insert(PYWIRE.EXAMPLES,1,{name="Core 2.0 / Holograms + EGP",code=PYWIRE.DEFAULT_CODE})
table.insert(PYWIRE.EXAMPLES,{name="Custom Wire ports",code=[=[
def on_start(ctx):
    ctx.wire_ports(["Speed","Enable"], ["Result","Active"])
    print("Custom ports ready")

def on_input(ctx):
    print("Changed:", ctx.changed_inputs)

def on_tick(ctx):
    active = ctx.input("Enable") > 0
    ctx.output("Result", ctx.input("Speed") * 10 if active else 0)
    ctx.output("Active", 1 if active else 0)
]=]})
table.insert(PYWIRE.EXAMPLES,{name="Managed prop / Entity control",code=[=[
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
]=]})
table.insert(PYWIRE.EXAMPLES,{name="Linked prop / Wire target",code=[=[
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
]=]})
table.insert(PYWIRE.EXAMPLES,{name="EGP dashboard",code=[=[
def on_tick(ctx):
    v = min(100, max(0, ctx.input("A")))
    ctx.egp_box(1,256,256,512,512,(9,18,30))
    ctx.egp_text(2,"PYWIRE // TELEMETRY",24,25,29,(65,217,238))
    ctx.egp_text(3,f"INPUT A: {v:.2f}",24,110,34)
    ctx.egp_box(4,256,230,460,46,(38,54,78))
    ctx.egp_box(5,26+2.3*v,230,4.6*v,46,(62,222,160))
    ctx.egp_text(6,"512 x 512 / LIVE",24,450,21,(130,160,185))
]=]})

table.insert(PYWIRE.EXAMPLES,2,{name="Rubik's cube 3x3 (holos)",code=[=[
import math

FACES = [
    ("up",    "z",  1, (242, 238, 231)),   # white
    ("down",  "z", -1, (255, 207,  63)),   # yellow
    ("front", "y",  1, ( 46, 208, 114)),   # green
    ("back",  "y", -1, (245, 138,  43)),   # orange
    ("right", "x",  1, (215,  49,  62)),   # red
    ("left",  "x", -1, ( 47, 122, 224)),   # blue
]

CENTER = (0.0, 0.0, 56.0)
U = 11.0
STICKER = 9.9
THICK = 1.5
HALF = 1.5 * U

def rotz(x, y, theta):
    c, s = math.cos(theta), math.sin(theta)
    return x * c - y * s, x * s + y * c

def on_start(ctx):
    ctx.state["phase"] = 0.0
    ctx.egp_clear()
    print("Rubik's cube 3x3 example loaded")
    ctx.text("RUBIK / 3x3")

def on_tick(ctx):
    phase = ctx.state.get("phase", 0.0) + ctx.dt
    ctx.state["phase"] = phase
    theta = phase * 0.35
    deg = math.degrees(theta)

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
                else:
                    p = (sign * HALF, i * U, j * U)
                    scale = (THICK, STICKER, STICKER)
                x, y = rotz(p[0], p[1], theta)
                pos = (CENTER[0] + x, CENTER[1] + y, CENTER[2] + p[2])
                ctx.holo(idx, "cube", pos, scale, (r, g, b, 255), (0, deg, 0))
                idx += 1

    ctx.color(80, 210, 255)
    ctx.text(f"RUBIK 3x3  |  #{ctx.tick}")
]=]})

table.insert(PYWIRE.EXAMPLES,{name="Chess (bot, 3x3)",code=[=[# Chess vs bot (4 physical buttons: A next move, B previous, C confirm, D reset)
# Human = white, bot (black) replies automatically. Board: flat list of 64 chars.
# row 0 = rank 8, row 7 = rank 1. col 0 = file a. Uppercase = white.

START_FEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR"
VALUES = {"p": 100, "n": 320, "b": 330, "r": 500, "q": 900, "k": 0}
MATE = 99999
INF = 1000000000
DEPTH = 2
BUDGET = 40
CELL = 48
BX = 64
BY = 68
KNIGHT = [(-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1)]
DIAG = [(-1,-1),(-1,1),(1,-1),(1,1)]
ORTH = [(-1,0),(1,0),(0,-1),(0,1)]
ALL = [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]


def mkmove(src, dst, promo=None, dbl=False, ep=False):
    return {"src": src, "dst": dst, "promo": promo, "dbl": dbl, "ep": ep}


def board_from_fen(fen):
    board = [""] * 64
    row = 0
    for rank_str in fen.split(" ")[0].split("/"):
        col = 0
        for ch in rank_str:
            if ch.isdigit():
                col += int(ch)
            else:
                board[row*8 + col] = ch
                col += 1
        row += 1
    return board


def find_king(board, turn):
    target = "K" if turn == "w" else "k"
    for idx in range(64):
        if board[idx] == target:
            return idx
    return -1


def is_attacked(board, sq, attacker):
    r, c = sq // 8, sq % 8
    if attacker == "w":
        for dc in (-1, 1):
            nr, nc = r + 1, c + dc
            if 0 <= nr < 8 and 0 <= nc < 8 and board[nr*8 + nc] == "P":
                return True
    else:
        for dc in (-1, 1):
            nr, nc = r - 1, c + dc
            if 0 <= nr < 8 and 0 <= nc < 8 and board[nr*8 + nc] == "p":
                return True
    for dr, dc in KNIGHT:
        nr, nc = r + dr, c + dc
        if 0 <= nr < 8 and 0 <= nc < 8:
            p = board[nr*8 + nc]
            if (attacker == "w" and p == "N") or (attacker == "b" and p == "n"):
                return True
    for dr, dc in ALL:
        nr, nc = r + dr, c + dc
        if 0 <= nr < 8 and 0 <= nc < 8:
            p = board[nr*8 + nc]
            if (attacker == "w" and p == "K") or (attacker == "b" and p == "k"):
                return True
    for dr, dc in ALL:
        nr, nc = r + dr, c + dc
        while 0 <= nr < 8 and 0 <= nc < 8:
            p = board[nr*8 + nc]
            if p != "":
                is_diag = dr != 0 and dc != 0
                is_queen = (attacker == "w" and p == "Q") or (attacker == "b" and p == "q")
                is_diag_piece = (attacker == "w" and p == "B") or (attacker == "b" and p == "b")
                is_orth_piece = (attacker == "w" and p == "R") or (attacker == "b" and p == "r")
                if is_queen or (is_diag_piece and is_diag) or (is_orth_piece and not is_diag):
                    return True
                break
            nr += dr
            nc += dc
    return False


def in_check(board, turn):
    k = find_king(board, turn)
    if k < 0:
        return False
    return is_attacked(board, k, "b" if turn == "w" else "w")


def apply_board(board, m):
    nb = board[:]
    src, dst = m["src"], m["dst"]
    piece = nb[src]
    nb[src] = ""
    if m["ep"]:
        nb[(src // 8) * 8 + (dst % 8)] = ""
    if m["promo"]:
        piece = m["promo"].upper() if "A" <= piece <= "Z" else m["promo"].lower()
    nb[dst] = piece
    return nb


def apply_move(board, m, castling, halfmove):
    nb = apply_board(board, m)
    piece = board[m["src"]]
    captured = ""
    if m["ep"]:
        captured = board[(m["src"] // 8) * 8 + (m["dst"] % 8)]
    else:
        captured = board[m["dst"]]
    if m["dbl"]:
        mid_row = (m["src"] // 8 + m["dst"] // 8) // 2
        new_ep = mid_row*8 + m["src"] % 8
    else:
        new_ep = -1
    nc = dict(castling)
    if piece.lower() == "p" or captured != "":
        new_half = 0
    else:
        new_half = halfmove + 1
    return nb, nc, new_ep, new_half


def legal_moves(board, turn, castling, ep_sq):
    is_white = turn == "w"
    moves = []
    for idx in range(64):
        piece = board[idx]
        if piece == "":
            continue
        if ("A" <= piece <= "Z") != is_white:
            continue
        r, c = idx // 8, idx % 8
        low = piece.lower()
        if low == "p":
            step = -1 if is_white else 1
            nr = r + step
            start_row = 6 if is_white else 1
            end_row = 0 if is_white else 7
            if 0 <= nr < 8:
                dst = nr*8 + c
                if board[dst] == "":
                    m = mkmove(idx, dst)
                    if nr == end_row:
                        m["promo"] = "q"
                    moves.append(m)
                    r2 = r + 2*step
                    if r == start_row and 0 <= r2 < 8 and board[r2*8 + c] == "":
                        moves.append(mkmove(idx, r2*8 + c, dbl=True))
                for dc in (-1, 1):
                    nc = c + dc
                    if 0 <= nc < 8:
                        dst2 = nr*8 + nc
                        target = board[dst2]
                        if target != "" and ("A" <= target <= "Z") != is_white:
                            m = mkmove(idx, dst2)
                            if nr == end_row:
                                m["promo"] = "q"
                            moves.append(m)
                        elif target == "" and ep_sq == dst2:
                            cap = board[r*8 + nc]
                            if cap != "" and cap.lower() == "p" and ((is_white and cap == "p") or (not is_white and cap == "P")):
                                moves.append(mkmove(idx, dst2, ep=True))
        elif low == "n":
            for dr, dc in KNIGHT:
                nr, nc = r + dr, c + dc
                if 0 <= nr < 8 and 0 <= nc < 8:
                    target = board[nr*8 + nc]
                    if target == "" or ("A" <= target <= "Z") != is_white:
                        moves.append(mkmove(idx, nr*8 + nc))
        elif low == "k":
            for dr, dc in ALL:
                nr, nc = r + dr, c + dc
                if 0 <= nr < 8 and 0 <= nc < 8:
                    target = board[nr*8 + nc]
                    if target == "" or ("A" <= target <= "Z") != is_white:
                        moves.append(mkmove(idx, nr*8 + nc))
        else:
            dirs = DIAG if low == "b" else (ORTH if low == "r" else ALL)
            for dr, dc in dirs:
                nr, nc = r + dr, c + dc
                while 0 <= nr < 8 and 0 <= nc < 8:
                    dst = nr*8 + nc
                    target = board[dst]
                    if target == "":
                        moves.append(mkmove(idx, dst))
                    else:
                        if ("A" <= target <= "Z") != is_white:
                            moves.append(mkmove(idx, dst))
                        break
                    nr += dr
                    nc += dc
    legal = []
    for m in moves:
        nb = apply_board(board, m)
        if not in_check(nb, turn):
            legal.append(m)
    return legal


def evaluate(board):
    score = 0
    for idx in range(64):
        piece = board[idx]
        if piece == "":
            continue
        low = piece.lower()
        v = VALUES.get(low, 0)
        if "A" <= piece <= "Z":
            score += v
        else:
            score -= v
    return score


def minimax(board, castling, ep_sq, halfmove, turn, depth, alpha, beta, budget):
    if depth <= 0 or halfmove >= 100:
        return evaluate(board)
    if budget["left"] <= 0:
        return evaluate(board)
    moves = legal_moves(board, turn, castling, ep_sq)
    if not moves:
        if in_check(board, turn):
            if turn == "w":
                return -MATE
            else:
                return MATE
        return 0
    budget["left"] -= 1
    if turn == "w":
        best = -INF
        for m in moves:
            nb, nc, ne, nh = apply_move(board, m, castling, halfmove)
            sc = minimax(nb, nc, ne, nh, "b", depth - 1, alpha, beta, budget)
            if sc > best:
                best = sc
            if sc > alpha:
                alpha = sc
            if beta <= alpha:
                break
        return best
    else:
        best = INF
        for m in moves:
            nb, nc, ne, nh = apply_move(board, m, castling, halfmove)
            sc = minimax(nb, nc, ne, nh, "w", depth - 1, alpha, beta, budget)
            if sc < best:
                best = sc
            if sc < beta:
                beta = sc
            if beta <= alpha:
                break
        return best


def reset_game(ctx):
    ctx.state["board"] = board_from_fen(START_FEN)
    ctx.state["turn"] = "w"
    ctx.state["castling"] = {"wK": True, "wQ": True, "bK": True, "bQ": True}
    ctx.state["ep_sq"] = -1
    ctx.state["halfmove"] = 0
    ctx.state["sel"] = 0
    ctx.state["game_over"] = False
    ctx.state["outcome"] = ""
    ctx.state["status_detail"] = ""
    ctx.state["bot"] = {"active": False, "remaining": [], "best_move": None, "best_score": None, "nodes": 0, "depth": DEPTH}
    ctx.state["last_a"] = 0.0
    ctx.state["last_b"] = 0.0
    ctx.state["last_c"] = 0.0
    ctx.state["last_d"] = 0.0


def game_over_check(ctx, board, turn_after, halfmove):
    if halfmove >= 100:
        ctx.state["game_over"] = True
        ctx.state["outcome"] = "DRAW"
        ctx.state["status_detail"] = "50-move rule"
        return
    moves = legal_moves(board, turn_after, ctx.state["castling"], ctx.state["ep_sq"])
    if not moves:
        ctx.state["game_over"] = True
        if in_check(board, turn_after):
            if turn_after == "b":
                ctx.state["outcome"] = "WHITE WINS"
            else:
                ctx.state["outcome"] = "BLACK WINS"
            ctx.state["status_detail"] = "checkmate"
        else:
            ctx.state["outcome"] = "DRAW"
            ctx.state["status_detail"] = "stalemate"


def confirm_human_move(ctx, moves, sel):
    m = moves[sel]
    nb, nc, ne, nh = apply_move(ctx.state["board"], m, ctx.state["castling"], ctx.state["halfmove"])
    ctx.state["board"] = nb
    ctx.state["castling"] = nc
    ctx.state["ep_sq"] = ne
    ctx.state["halfmove"] = nh
    ctx.state["sel"] = 0
    game_over_check(ctx, nb, "b", nh)
    if ctx.state["game_over"]:
        return
    ctx.state["bot"] = {"active": True, "remaining": legal_moves(nb, "b", nc, ne), "best_move": None, "best_score": None, "nodes": 0, "depth": DEPTH}
    ctx.state["turn"] = "b"


def process_bot_tick(ctx, bot):
    remaining = bot["remaining"]
    if not remaining:
        best_move = bot["best_move"]
        if best_move:
            nb, nc, ne, nh = apply_move(ctx.state["board"], best_move, ctx.state["castling"], ctx.state["halfmove"])
            ctx.state["board"] = nb
            ctx.state["castling"] = nc
            ctx.state["ep_sq"] = ne
            ctx.state["halfmove"] = nh
            ctx.state["turn"] = "w"
            ctx.state["sel"] = 0
            game_over_check(ctx, nb, "w", nh)
        bot["active"] = False
        ctx.state["bot"] = bot
        return
    m = remaining.pop(0)
    bot["remaining"] = remaining
    bot["nodes"] += 1
    nb, nc, ne, nh = apply_move(ctx.state["board"], m, ctx.state["castling"], ctx.state["halfmove"])
    budget = {"left": BUDGET}
    sc = minimax(nb, nc, ne, nh, "w", bot["depth"] - 1, -INF, INF, budget)
    if bot["best_move"] is None or sc < bot["best_score"]:
        bot["best_move"] = m
        bot["best_score"] = sc
    ctx.state["bot"] = bot


def render(ctx):
    ctx.egp_clear()
    ctx.egp_box(1, 256, 256, 512, 512, (16, 22, 34))
    board = ctx.state.get("board", [])
    pid = 2
    for idx in range(64):
        piece = board[idx]
        if piece == "":
            continue
        r, c = idx // 8, idx % 8
        is_white = "A" <= piece <= "Z"
        color = (238, 238, 248) if is_white else (245, 162, 60)
        ctx.egp_text(pid, piece, BX + c * CELL + 12, BY + r * CELL + 8, 24, color)
        pid += 1
    status = ""
    bot = ctx.state.get("bot", {})
    if ctx.state.get("game_over"):
        status = ctx.state.get("outcome", "GAME OVER") + " / " + ctx.state.get("status_detail", "")
    elif bot.get("active"):
        status = "BLACK THINKING (" + str(len(bot.get("remaining", []))) + " left)"
    elif ctx.state.get("turn") == "w":
        status = "WHITE TO PLAY"
    ctx.egp_text(51, "CHESS BOT", 24, 12, 20, (96, 225, 245))
    ctx.egp_text(52, status, 24, 478, 16, (245, 235, 190))


def on_start(ctx):
    reset_game(ctx)
    ctx.egp_clear()
    ctx.text("CHESS READY")
    ctx.color(45, 180, 240)


def on_tick(ctx):
    a = ctx.input("A")
    b = ctx.input("B")
    c = ctx.input("C")
    d = ctx.input("D")
    pressed_a = a > 0.5 and ctx.state.get("last_a", 0.0) <= 0.5
    pressed_b = b > 0.5 and ctx.state.get("last_b", 0.0) <= 0.5
    pressed_c = c > 0.5 and ctx.state.get("last_c", 0.0) <= 0.5
    pressed_d = d > 0.5 and ctx.state.get("last_d", 0.0) <= 0.5
    ctx.state["last_a"] = a
    ctx.state["last_b"] = b
    ctx.state["last_c"] = c
    ctx.state["last_d"] = d
    if pressed_d:
        reset_game(ctx)
        render(ctx)
        return
    bot = ctx.state.get("bot", {})
    if bot.get("active"):
        process_bot_tick(ctx, bot)
        render(ctx)
        return
    if ctx.state.get("game_over"):
        render(ctx)
        return
    board = ctx.state["board"]
    turn = ctx.state["turn"]
    castling = ctx.state["castling"]
    ep_sq = ctx.state["ep_sq"]
    moves = legal_moves(board, turn, castling, ep_sq)
    ctx.state["moves_cache"] = moves
    if not moves:
        game_over_check(ctx, board, turn, 0)
        render(ctx)
        return
    sel = ctx.state.get("sel", 0)
    if sel >= len(moves):
        sel = 0
    if pressed_a:
        sel = (sel + 1) % len(moves)
    if pressed_b:
        sel = (sel - 1) % len(moves)
    ctx.state["sel"] = sel
    if pressed_c:
        confirm_human_move(ctx, moves, sel)
        render(ctx)
        return
    ctx.text("CHESS  |  " + str(len(moves)) + " LEGAL")
    ctx.color(70, 190, 230)
    render(ctx)
]=]})
if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("pywire/cl_editor.lua")
    AddCSLuaFile("pywire/cl_visual.lua")
    AddCSLuaFile("pywire/cl_studio_html.lua")
    AddCSLuaFile("pywire/cl_studio.lua")
    AddCSLuaFile("pywire/cl_spawnmenu.lua")
    for _,name in ipairs({"python_chip","python_chip_v1","python_chip_v2","python_chip_v3","python_chip_v4","python_display"}) do
        for _,ext in ipairs({".mdl",".vvd",".phy",".dx90.vtx",".dx80.vtx"}) do resource.AddFile("models/pywire/"..name..ext) end
    end
    for _,name in ipairs({"chassis","bezel","board","ceramic","gold","cyan","amber","glass","white"}) do
        resource.AddFile("materials/models/pywire/"..name..".vmt")
    end
    for _,variant in ipairs({"v1","v2","v3","v4"}) do
        for _,name in ipairs({"chassis","bezel","board","ceramic","gold","cyan","amber","glass","white"}) do
            resource.AddFile("materials/models/pywire/"..variant.."/"..name..".vmt")
        end
    end
    include("pywire/sv_visual.lua")
    include("pywire/sv_engine.lua")
else
    include("pywire/cl_editor.lua")
    include("pywire/cl_visual.lua")
    include("pywire/cl_studio_html.lua")
    include("pywire/cl_studio.lua")
    include("pywire/cl_spawnmenu.lua")
end
