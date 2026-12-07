"""Lays gold coins along the solver's route through every level (tools/coins.json, read by
gen_levels.py). Coins follow the jump arcs of the fast route, so they also show a good line.
Usage: python3 tools/coins.py [world-level ...] [budget=SECONDS]"""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import gen_levels  # noqa: E402
import solver as S  # noqa: E402
import checkpoints as CP  # noqa: E402

T = S.T
OUT = os.path.join(os.path.dirname(__file__), "coins.json")
STEP = 84.0  # px of route between coins
MAX_COINS = 45


def touches_bad(W, x, y):
    r = 20
    for cy in range(int((y - r) // T), int((y + r) // T) + 1):
        for cx in range(int((x - r) // T), int((x + r) // T) + 1):
            c = W.cell(cx, cy)
            if W.block(c) or c in "^v<>L":
                return True
    for s in W.saws:
        for k in range(0, 200):
            sx, sy = W.saw_pos(s, k * 0.06)
            if (sx - x) ** 2 + (sy - y) ** 2 < (s[2] + 34) ** 2:
                return True
    for (sx, sy) in W.springs:
        if abs(sx - x) < 40 and abs(sy - y) < 48:
            return True
    return False


def lay(L, budget):
    W, path = CP.route(L, budget)
    if path is None:
        return None
    gx, gy = W.goal[0] + 30, W.goal[1] + 34
    out = []
    dist = 0.0
    px, py = path[0].x, path[0].y
    for p in path[1:]:
        dist += ((p.x - px) ** 2 + (p.y - py) ** 2) ** 0.5
        px, py = p.x, p.y
        if dist < STEP:
            continue
        x, y = p.x, p.y - 6.0
        if (x - W.spawn[0]) ** 2 + (y - W.spawn[1]) ** 2 < (1.6 * T) ** 2:
            continue
        if (x - gx) ** 2 + (y - gy) ** 2 < (1.4 * T) ** 2:
            continue
        if touches_bad(W, x, y):
            continue
        if any((x - a * T) ** 2 + (y - b * T) ** 2 < (0.9 * STEP) ** 2 for a, b in out):
            continue
        out.append([round(x / T, 2), round(y / T, 2)])
        dist = 0.0
    if len(out) > MAX_COINS:
        k = len(out) / MAX_COINS
        out = [out[int(i * k)] for i in range(MAX_COINS)]
    return out


def save(tag, coins):
    import fcntl
    with open(OUT + ".lock", "w") as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        data = {}
        if os.path.exists(OUT):
            with open(OUT) as f:
                data = json.load(f)
        data[tag] = coins
        with open(OUT, "w") as f:
            json.dump(data, f, indent=0, sort_keys=True)


def main():
    budget = 40.0
    want = []
    for a in sys.argv[1:]:
        if a.startswith("budget="):
            budget = float(a[7:])
        else:
            want.append(a)
    for wi, Wm in enumerate(gen_levels.WORLDS):
        for li, L in enumerate(Wm["mod"].levels()):
            tag = "%d-%d" % (wi + 1, li + 1)
            if want and tag not in want:
                continue
            if getattr(L, "boss", None):
                continue
            t0 = time.time()
            c = lay(L, budget)
            if c is None:
                print("%s %-20s NOT SOLVED, no coins" % (tag, L.name), flush=True)
                continue
            print("%s %-20s %d coins (%.0fs)" % (tag, L.name, len(c), time.time() - t0), flush=True)
            save(tag, c)


if __name__ == "__main__":
    main()
