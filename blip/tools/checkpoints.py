"""Places checkpoint flags in every level and writes tools/checkpoints.json for gen_levels.py.

The solver's fastest route is walked from the start; a flag goes on safe ground right after the
route has passed hazards (or after a long stretch), never next to spikes, saws, lava, moving or
crumbling platforms. Every flag is then checked: the level must still be finishable when Blip
respawns there with all moving objects reset. Flags that fail the check are dropped.
Usage: python3 tools/checkpoints.py [world-level ...]"""
import json
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import gen_levels  # noqa: E402
import solver as S  # noqa: E402

T = S.T
OUT = os.path.join(os.path.dirname(__file__), "checkpoints.json")
HAZ = "^v<>L"


def route(L, budget):
    W = S.World(L)
    p = S.new_player(W)
    for wp in list(getattr(L, "waypoints", [])) + [None]:
        p, _ = S.search(W, p, wp, budget, S.WEIGHT, S.COARSE, has_time(W))
        if p is None:
            return W, None
    out = []
    while p is not None:
        out.append(p)
        p = p.par
    out.reverse()
    return W, out


def has_time(W):
    return bool(W.saws and any(s[0] != "static" for s in W.saws)) or bool(W.plats) or W.rlava is not None


def near_hazard_tiles(W, cx, cy, rx=1, ry=1):
    for y in range(cy - ry, cy + ry + 1):
        for x in range(cx - rx, cx + rx + 1):
            if W.cell(x, y) in HAZ:
                return True
    return False


def saw_clear(W, x, y, margin):
    for s in W.saws:
        for k in range(0, 240):
            sx, sy = W.saw_pos(s, k * 0.05)
            if (sx - x) ** 2 + (sy - y) ** 2 < (s[2] + margin) ** 2:
                return False
    return True


def safe_spot(W, cx, cy):
    """Blip stands in cell (cx, cy) on the cell below."""
    below = W.cell(cx, cy + 1)
    if below not in "#X=-":
        return False
    if W.block(W.cell(cx, cy)) or W.block(W.cell(cx, cy - 1)):
        return False
    # solid ground under both neighbours too, so the flag is not on a ledge tip
    if W.cell(cx - 1, cy + 1) not in "#X=-" and W.cell(cx + 1, cy + 1) not in "#X=-":
        return False
    if near_hazard_tiles(W, cx, cy, 1, 1):
        return False
    for (sx, sy) in W.springs:
        if abs(sx - (cx + 0.5) * T) < 1.6 * T and abs(sy - (cy + 0.5) * T) < 1.6 * T:
            return False
    if W.L.g[cy + 1][cx] == "x" if 0 <= cy + 1 < W.h and 0 <= cx < W.w else False:
        return False
    if not saw_clear(W, (cx + 0.5) * T, (cy + 0.5) * T, 110.0):
        return False
    if W.rlava is not None:
        # lava restarts from its start line when Blip respawns; keep well above it
        if (cy + 1) * T > W.rlava["y"] * T - 3 * T:
            return False
    gx, gy = int((W.goal[0] + 30) // T), int((W.goal[1] + 34) // T)
    if abs(gx - cx) + abs(gy - cy) < 5:
        return False
    return True


def danger_near(W, p):
    cx, cy = int(p.x // T), int(p.y // T)
    if near_hazard_tiles(W, cx, cy, 2, 2):
        return True
    for s in W.saws:
        sx, sy = W.saw_pos(s, p.t)
        if (sx - p.x) ** 2 + (sy - p.y) ** 2 < (s[2] + 2.2 * T) ** 2:
            return True
    if W.rlava is not None:
        return True
    if not p.on_floor and p.vy > 0 and p.y > (W.h - 2) * T:
        return True
    return False


def solvable_from(L, cx, cy, budget):
    W = S.World(L)
    p = S.new_player(W)
    p.x, p.y = (cx + 0.5) * T, (cy + 1) * T - S.HH
    p.par = None
    # waypoints after the flag only (those the route has not reached yet are kept)
    wps = list(getattr(L, "waypoints", []))
    rest = []
    for i, wp in enumerate(wps):
        if wp[0] > cx or i == len(wps) - 1:
            rest = wps[i:]
            break
    th = has_time(W)
    for wp in rest + [None]:
        p, _ = S.search(W, p, wp, budget, S.WEIGHT, S.COARSE, th)
        if p is None:
            return None
    return p.t


def place(L, budget=40.0, check_budget=25.0):
    W, path = route(L, budget)
    if path is None:
        return None, None
    total = path[-1].t
    picks = []
    last_t = 0.0
    last_cell = (int(path[0].x // T), int(path[0].y // T))
    danger = 0
    for i, p in enumerate(path):
        if danger_near(W, p):
            danger += 1
        if p.plat >= 0:
            continue
        # the fast route often jumps straight through; use the floor right under it
        cx, cy = int(p.x // T), None
        for y in range(int(p.y // T), int(p.y // T) + 4):
            if W.block(W.cell(cx, y)):
                break
            if W.cell(cx, y + 1) in "#X=-":
                cy = y
                break
        if cy is None:
            continue
        if p.t - last_t < 1.3 or total - p.t < 0.8:
            continue
        if abs(cx - last_cell[0]) + abs(cy - last_cell[1]) < 4:
            continue
        if danger < 4 and p.t - last_t < 4.0:
            continue
        if not safe_spot(W, cx, cy):
            continue
        picks.append((cx, cy, round(p.t, 2)))
        last_t, last_cell, danger = p.t, (cx, cy), 0
    if not picks:
        # every level gets at least one flag: the safe spot closest to the middle of the route
        best = None
        for p in path:
            if p.plat >= 0 or not (0.3 * total <= p.t <= 0.8 * total):
                continue
            cx = int(p.x // T)
            for y in range(int(p.y // T), int(p.y // T) + 6):
                if W.block(W.cell(cx, y)):
                    break
                if W.cell(cx, y + 1) in "#X=-":
                    if safe_spot(W, cx, y):
                        d = abs(p.t - 0.5 * total)
                        if best is None or d < best[0]:
                            best = (d, cx, y, p.t)
                    break
        if best is None:
            # no floor under the route (wall climbs): any safe standing cell near the route
            for p in path:
                if not (0.25 * total <= p.t <= 0.85 * total):
                    continue
                px, py = int(p.x // T), int(p.y // T)
                for dx in range(-3, 4):
                    for dy in range(-3, 4):
                        cx, cy = px + dx, py + dy
                        if 0 <= cx < W.w and 0 <= cy < W.h - 1 and safe_spot(W, cx, cy):
                            d = abs(p.t - 0.5 * total) + 0.05 * (abs(dx) + abs(dy))
                            if best is None or d < best[0]:
                                best = (d, cx, cy, p.t)
        if best is not None:
            picks.append((best[1], best[2], round(best[3], 2)))
    ok = []
    for cx, cy, t in picks:
        st = solvable_from(L, cx, cy, check_budget)
        if st is None:
            print("    drop flag", (cx, cy), "not finishable from there", flush=True)
            continue
        ok.append([cx, cy])
    return ok, total


# Levels whose route only crosses moving or crumbling ground: flags placed by hand (still checked;
# 3-3 and 3-6 time out in the solver, their flags sit on static ledges the route must cross).
MANUAL = {"1-6": [[10, 12], [11, 3]], "2-4": [[2, 8]], "2-6": [[10, 8]], "3-3": [[19, 4]], "3-6": [[11, 10]], "4-6": [[22, 4]]}


def save(tag, cps):
    """Merge one level into the JSON file (several runs may write at once)."""
    import fcntl
    with open(OUT + ".lock", "w") as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        data = {}
        if os.path.exists(OUT):
            with open(OUT) as f:
                data = json.load(f)
        data[tag] = cps
        with open(OUT, "w") as f:
            json.dump(data, f, indent=1, sort_keys=True)


def main():
    budget = 40.0
    want = []
    for a in sys.argv[1:]:
        if a.startswith("budget="):
            budget = float(a[7:])
        else:
            want.append(a)
    for wi, Wm in enumerate(gen_levels.WORLDS):
        if Wm["mod"] is None:
            continue
        for li, L in enumerate(Wm["mod"].levels()):
            tag = "%d-%d" % (wi + 1, li + 1)
            if want and tag not in want:
                continue
            if getattr(L, "boss", None):
                continue
            t0 = time.time()
            if tag in MANUAL:
                cps, total = [], 0.0
                for cx, cy in MANUAL[tag]:
                    st = solvable_from(L, cx, cy, budget)
                    if st is None:
                        print("    drop hand flag", (cx, cy), flush=True)
                    else:
                        cps.append([cx, cy])
                        total = st
            else:
                cps, total = place(L, budget, max(25.0, budget * 0.6))
            if cps is None:
                print("%s %-20s NOT SOLVED, no flags" % (tag, L.name), flush=True)
                save(tag, [])
            else:
                print("%s %-20s route %.2fs  flags %s  (%.0fs)" % (tag, L.name, total, cps, time.time() - t0), flush=True)
                save(tag, cps)


if __name__ == "__main__":
    main()
