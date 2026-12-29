# Chess vs bot (4 physical buttons: A next move, B previous, C confirm, D reset)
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
