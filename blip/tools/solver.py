"""Checks that levels can be finished: a faithful port of player.gd movement plus a search over
held inputs. Moving objects are handled by simulating them on the same clock (saws, platforms,
rising lava, cannons are approximated: fireballs ignored). Prints the fastest time found.
Usage: python3 tools/solver.py [world-level ...]"""
import heapq
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import gen_levels  # noqa: E402

T = 64.0
HW, HH = 15.0, 22.0
RUN = 610.0
ACC_GROUND, DEC_GROUND = 6900.0, 7600.0
ACC_AIR, DEC_AIR = 4300.0, 1500.0
ACC_ICE, DEC_ICE = 1100.0, 260.0
GRAV, FALL_MULT, CUT_MULT, APEX_MULT = 3200.0, 1.25, 2.5, 0.55
JUMP_V, MAX_FALL = 1080.0, 1150.0
WALL_SLIDE = 230.0
WALL_JUMP_X, WALL_JUMP_Y, WALL_LOCK = 600.0, 1000.0, 0.14
CLIMB_X, CLIMB_Y, CLIMB_LOCK = 260.0, 1020.0, 0.05
COYOTE, BUFFER, WALL_COYOTE, WALL_STICK = 0.1, 0.13, 0.1, 0.09
CORNER, LEDGE = 18, 14.0
DT = 1.0 / 120.0
SPRING = 1560.0


def move_toward(a, b, d):
    if abs(b - a) <= d:
        return b
    return a + d if b > a else a - d


def pingpong(v, l):
    if l <= 0:
        return 0.0
    v = math.fmod(v, 2 * l)
    if v < 0:
        v += 2 * l
    return v if v <= l else 2 * l - v


class World:
    def __init__(self, L):
        self.L = L
        self.w, self.h = L.w, L.h
        self.g = L.g
        self.springs = [((x + 0.5) * T, (y + 0.5) * T) for x, y in L.find("o")]
        self.saws = []
        for x, y in L.find("*"):
            self.saws.append(("static", ((x + 0.5) * T, (y + 0.5) * T), 21.0))
        for x, y in L.find("O"):
            self.saws.append(("static", ((x + 0.5) * T, (y + 0.5) * T), 50.0))
        self.plats = []
        self.rlava = None
        self.cannons = []
        for e in L.ents:
            if e["t"] == "saw":
                r = 50.0 if e.get("r", 1) >= 2 else 21.0
                if "orbit" in e:
                    self.saws.append(("orbit", e, r))
                else:
                    pts = [((p[0] + 0.5) * T, (p[1] + 0.5) * T) for p in e["path"]]
                    if e.get("loop"):
                        pts.append(pts[0])
                    self.saws.append(("path", (pts, e), r))
            elif e["t"] == "plat":
                pts = [(p[0] * T, p[1] * T) for p in e["path"]]
                self.plats.append((pts, e))
            elif e["t"] == "rlava":
                self.rlava = e
            elif e["t"] == "cannon":
                self.cannons.append(((e["x"] + 0.5) * T, (e["y"] + 0.5) * T))
        gx, gy = L.find("G")[0]
        self.goal = ((gx + 0.5) * T - 30, (gy + 0.5) * T - 34, 60, 68)
        px, py = L.find("P")[0]
        self.spawn = ((px + 0.5) * T, (py + 1) * T - HH)

    def cell(self, x, y):
        if x < 0 or x >= self.w or y >= self.h:
            return "#" if y < self.h else "."
        if y < 0:
            return "."
        return self.g[y][x]

    def block(self, c):
        return c in "#X=x"

    def solids_in(self, rx, ry, rw, rh):
        out = []
        x0, x1 = int(math.floor(rx / T)), int(math.floor((rx + rw - 0.001) / T))
        y0, y1 = int(math.floor(ry / T)), int(math.floor((ry + rh - 0.001) / T))
        for cy in range(y0, y1 + 1):
            for cx in range(x0, x1 + 1):
                c = self.cell(cx, cy)
                if self.block(c):
                    out.append((cx * T, cy * T, T, T, c == "="))
        for (cx, cy) in self.cannons:
            if rx < cx + 32 and rx + rw > cx - 32 and ry < cy + 32 and ry + rh > cy - 32:
                out.append((cx - 32, cy - 32, 64, 64, False))
        return out

    def plat_pos(self, i, t):
        pts, e = self.plats[i]
        speed = e.get("speed", 2.0) * T
        ln = sum(math.dist(pts[k], pts[k - 1]) for k in range(1, len(pts)))
        d = pingpong(e.get("phase", 0.0) * ln + t * speed, ln)
        for k in range(1, len(pts)):
            seg = math.dist(pts[k], pts[k - 1])
            if d <= seg or k == len(pts) - 1:
                f = max(0.0, min(1.0, d / max(seg, 0.001)))
                return (pts[k - 1][0] + (pts[k][0] - pts[k - 1][0]) * f, pts[k - 1][1] + (pts[k][1] - pts[k - 1][1]) * f)
            d -= seg
        return pts[0]

    def saw_pos(self, s, t):
        kind, d, r = s
        if kind == "static":
            return d
        if kind == "orbit":
            e = d
            a = e.get("phase", 0.0) * math.tau + t * e.get("aspeed", 1.6)
            return ((e["cx"] + 0.5) * T + math.cos(a) * e["orbit"] * T, (e["cy"] + 0.5) * T + math.sin(a) * e["orbit"] * T)
        pts, e = d
        speed = e.get("speed", 3.0) * T
        ln = sum(math.dist(pts[k], pts[k - 1]) for k in range(1, len(pts)))
        dd = e.get("phase", 0.0) * ln + t * speed
        dd = math.fmod(dd, ln) if e.get("loop") else pingpong(dd, ln)
        for k in range(1, len(pts)):
            seg = math.dist(pts[k], pts[k - 1])
            if dd <= seg or k == len(pts) - 1:
                f = max(0.0, min(1.0, dd / max(seg, 0.001)))
                return (pts[k - 1][0] + (pts[k][0] - pts[k - 1][0]) * f, pts[k - 1][1] + (pts[k][1] - pts[k - 1][1]) * f)
            dd -= seg
        return pts[0]

    def hazard(self, rx, ry, rw, rh, t, timer_t):
        x0, x1 = int(math.floor(rx / T)), int(math.floor((rx + rw - 0.001) / T))
        y0, y1 = int(math.floor(ry / T)), int(math.floor((ry + rh - 0.001) / T))
        for cy in range(y0, y1 + 1):
            for cx in range(x0, x1 + 1):
                c = self.cell(cx, cy)
                ox, oy = cx * T, cy * T
                hb = None
                if c == "^":
                    hb = (ox + 10, oy + 40, 44, 24)
                elif c == "v":
                    hb = (ox + 10, oy, 44, 24)
                elif c == ">":
                    hb = (ox, oy + 10, 24, 44)
                elif c == "<":
                    hb = (ox + 40, oy + 10, 24, 44)
                elif c == "L":
                    top = self.cell(cx, cy - 1) != "L"
                    hb = (ox, oy + (22 if top else 0), 64, 42 if top else 64)
                if hb and rx < hb[0] + hb[2] and rx + rw > hb[0] and ry < hb[1] + hb[3] and ry + rh > hb[1]:
                    return True
        for s in self.saws:
            sx, sy = self.saw_pos(s, t)
            px = min(max(sx, rx), rx + rw)
            py = min(max(sy, ry), ry + rh)
            if (px - sx) ** 2 + (py - sy) ** 2 < s[2] ** 2:
                return True
        if self.rlava is not None:
            e = self.rlava
            delay = e.get("delay", 1.2)
            surf = e["y"] * T
            if timer_t > delay:
                surf = max(e["y"] * T - (timer_t - delay) * e.get("speed", 0.8) * T, e.get("stop", -100) * T)
            if ry + rh > surf + 14:
                return True
        return False


class P:
    __slots__ = ("x", "y", "vx", "vy", "facing", "on_floor", "on_ice", "plat", "wall_dir", "coyote", "buffer",
                 "wall_coyote", "last_wall", "wall_lock", "wall_stick", "jumping", "boost", "held", "t", "dead",
                 "won", "fall_peak", "par")

    def copy(self):
        n = P()
        for k in P.__slots__:
            setattr(n, k, getattr(self, k))
        return n


def new_player(W):
    p = P()
    p.x, p.y = W.spawn
    p.vx = p.vy = 0.0
    p.facing = 1.0
    p.on_floor = False
    p.on_ice = False
    p.plat = -1
    p.wall_dir = 0
    p.coyote = p.buffer = p.wall_coyote = p.wall_lock = 0.0
    p.wall_stick = 0.0
    p.last_wall = 0
    p.jumping = p.boost = False
    p.held = False
    p.t = 0.0
    p.dead = p.won = False
    p.fall_peak = 0.0
    p.par = None
    return p


def free_at(W, x, y):
    return not W.solids_in(x - HW, y - HH, HW * 2, HH * 2)


def move_x(W, p, dx):
    if dx == 0:
        return
    old = p.x
    p.x += dx
    hits = W.solids_in(p.x - HW, p.y - HH, HW * 2, HH * 2)
    if not hits:
        return
    if not p.on_floor and p.vy > -200.0:
        top = min(h[1] for h in hits)
        clip = p.y + HH - top
        if 0 < clip <= LEDGE and free_at(W, p.x, top - HH - 0.01):
            p.y = top - HH - 0.01
            return
    if dx > 0:
        m = min(h[0] for h in hits)
        p.x = min(old, m - HW)
    else:
        m = max(h[0] + h[2] for h in hits)
        p.x = max(old, m + HW)
    if p.vx != 0 and (p.vx > 0) == (dx > 0):
        p.vx = 0.0


def oneway_hit(W, p, old_bottom, plats_now, plats_prev):
    bottom = p.y + HH
    rx0, rx1 = p.x - HW, p.x + HW
    y0 = int(math.floor((old_bottom - 0.5) / T))
    y1 = int(math.floor(bottom / T))
    x0, x1 = int(math.floor(rx0 / T)), int(math.floor((rx1 - 0.001) / T))
    for cy in range(max(y0, 0), y1 + 1):
        top = cy * T
        if old_bottom <= top + 0.5 and bottom >= top:
            for cx in range(x0, x1 + 1):
                if W.cell(cx, cy) == "-":
                    return top, -1
    for i, (pos, prev) in enumerate(zip(plats_now, plats_prev)):
        wpx = W.plats[i][1].get("w", 3) * T
        if rx1 > pos[0] and rx0 < pos[0] + wpx:
            ptop = pos[1]
            if old_bottom <= max(ptop, prev[1]) + 1.0 and bottom >= ptop:
                return ptop, i
    return None


def move_y(W, p, dy, physics, plats_now, plats_prev):
    if dy == 0:
        return
    old_bottom = p.y + HH
    p.y += dy
    hits = W.solids_in(p.x - HW, p.y - HH, HW * 2, HH * 2)
    if physics:
        p.on_floor = False
        p.on_ice = False
        p.plat = -1
    if hits:
        if dy > 0:
            top = min(h[1] for h in hits)
            p.y = top - HH
            if physics:
                p.vy = 0.0
                p.on_floor = True
                for h in hits:
                    if abs(h[1] - top) < 0.5 and h[4]:
                        p.on_ice = True
            return
        if physics and p.vy < 0:
            for s in range(1, CORNER + 1):
                for sg in (-1.0, 1.0):
                    if free_at(W, p.x + sg * s, p.y):
                        p.x += sg * s
                        return
        bot = max(h[1] + h[3] for h in hits)
        p.y = bot + HH
        if physics:
            p.vy = 30.0
            p.jumping = False
        return
    if dy > 0:
        ow = oneway_hit(W, p, old_bottom, plats_now, plats_prev)
        if ow is not None:
            p.y = ow[0] - HH
            if physics:
                p.vy = 0.0
                p.on_floor = True
                p.plat = ow[1]


def update_wall(W, p):
    p.wall_dir = 0
    if p.on_floor:
        return
    rx, ry = p.x - HW, p.y - HH
    left = bool(W.solids_in(rx - 2, ry + 6, 2, HH * 2 - 14))
    right = bool(W.solids_in(rx + HW * 2, ry + 6, 2, HH * 2 - 14))
    if right and not left:
        p.wall_dir = 1
    elif left and not right:
        p.wall_dir = -1


def step(W, p, ax, held, timer_t):
    """One 120 Hz tick of player.gd tick(). ax: -1/0/1, held: jump button state."""
    pressed = held and not p.held
    p.held = held
    if pressed:
        p.buffer = BUFFER
    else:
        p.buffer = max(0.0, p.buffer - DT)
    t_prev, t_now = p.t, p.t + DT
    plats_prev = [W.plat_pos(i, t_prev) for i in range(len(W.plats))]
    plats_now = [W.plat_pos(i, t_now) for i in range(len(W.plats))]
    if p.plat >= 0 and p.on_floor:
        d = (plats_now[p.plat][0] - plats_prev[p.plat][0], plats_now[p.plat][1] - plats_prev[p.plat][1])
        move_x(W, p, d[0])
        move_y(W, p, d[1], False, plats_now, plats_prev)
    target = ax * RUN
    if p.on_floor:
        if p.on_ice:
            acc = ACC_ICE if ax != 0 else DEC_ICE
        else:
            acc = ACC_GROUND if ax != 0 else DEC_GROUND
            if ax != 0 and (1 if p.vx > 0 else -1 if p.vx < 0 else 0) != ax and abs(p.vx) > 60:
                acc *= 1.6
    else:
        acc = ACC_AIR if ax != 0 else DEC_AIR
        if p.wall_lock > 0 and ax != 0 and (1 if p.vx > 0 else -1 if p.vx < 0 else 0) != ax:
            acc *= 0.25
    if not p.on_floor and p.wall_dir != 0 and ax == -p.wall_dir and p.vy > 0:
        if p.wall_stick > 0:
            p.wall_stick -= DT
            target = 0.0
            acc = 0.0
    elif p.wall_dir != 0:
        p.wall_stick = WALL_STICK
    p.vx = move_toward(p.vx, target, acc * DT)
    p.wall_lock = max(0.0, p.wall_lock - DT)
    g = GRAV
    if p.vy > 0:
        g *= FALL_MULT
    elif not p.boost and (not held or not p.jumping):
        g *= CUT_MULT
    if abs(p.vy) < 110 and held and p.jumping:
        g *= APEX_MULT
    p.vy += g * DT
    max_fall = MAX_FALL
    if p.wall_dir != 0 and not p.on_floor and p.vy > 0 and ax != -p.wall_dir:
        if ax == p.wall_dir or ax == 0:
            max_fall = WALL_SLIDE if ax == p.wall_dir else WALL_SLIDE * 1.6
    p.vy = min(p.vy, max_fall)
    if p.vy >= 0:
        p.boost = False
        p.jumping = False
    p.coyote = COYOTE if p.on_floor else max(0.0, p.coyote - DT)
    if p.wall_dir != 0 and not p.on_floor:
        p.wall_coyote = WALL_COYOTE
        p.last_wall = p.wall_dir
    else:
        p.wall_coyote = max(0.0, p.wall_coyote - DT)
    if p.buffer > 0:
        if p.on_floor or p.coyote > 0:
            p.vy = -JUMP_V
            if p.plat >= 0 and p.on_floor:
                d = (plats_now[p.plat][0] - plats_prev[p.plat][0], plats_now[p.plat][1] - plats_prev[p.plat][1])
                p.vx += d[0] * 60.0
                if d[1] < 0:
                    p.vy += d[1] * 60.0
            p.jumping = True
            p.buffer = 0.0
            p.coyote = 0.0
            p.on_floor = False
            p.plat = -1
        elif p.wall_coyote > 0:
            wcx = int((p.x + p.last_wall * (HW + 2.0)) // T)
            climb = ax == p.last_wall and 0 <= wcx < W.w
            p.vx = -p.last_wall * (CLIMB_X if climb else WALL_JUMP_X)
            p.vy = -(CLIMB_Y if climb else WALL_JUMP_Y)
            p.jumping = True
            p.buffer = 0.0
            p.wall_coyote = 0.0
            p.wall_lock = CLIMB_LOCK if climb else WALL_LOCK
            p.facing = -p.last_wall
    move_x(W, p, p.vx * DT)
    move_y(W, p, p.vy * DT, True, plats_now, plats_prev)
    update_wall(W, p)
    # springs
    if p.vy >= -100.0:
        for (sx, sy) in W.springs:
            rx, ry = p.x - HW, p.y - HH
            if rx < sx + 26 and rx + 2 * HW > sx - 26 and ry < sy + 32 and ry + 2 * HH > sy + 2 and ry + 2 * HH < sy + 20:
                p.vy = -SPRING
                p.boost = True
                p.jumping = False
                p.on_floor = False
                p.coyote = 0.0
                break
    if abs(p.vx) > 20:
        p.facing = 1.0 if p.vx > 0 else -1.0
    if ax != 0 and p.on_floor:
        p.facing = float(ax)
    if p.wall_dir != 0 and not p.on_floor and p.vy > 0:
        p.facing = -float(p.wall_dir)
    p.t = t_now
    rx, ry = p.x - HW + 3, p.y - HH + 3
    if W.hazard(rx, ry, 2 * HW - 6, 2 * HH - 6, p.t, timer_t) or p.y > W.h * T + 120:
        p.dead = True
        return
    gx, gy, gw, gh = W.goal
    if p.x - HW < gx + gw and p.x + HW > gx and p.y - HH < gy + gh and p.y + HH > gy:
        p.won = True


ACTIONS = [(ax, j) for ax in (-1, 0, 1) for j in (False, True)]
MACRO = 6  # ticks per decision (0.05 s)


def key(p, c=6):
    return (int(p.x // c), int(p.y // c), int(p.vx // 90), int(p.vy // 120), p.on_floor, p.held, p.wall_dir,
            p.jumping, int(p.t * TQ))


def search(W, start, target, budget, weight, coarse, has_time):
    """Best-first search from start to target cell (cx, cy); target None = the goal gem.
    Returns the reaching state or None."""
    from collections import deque
    if target is None:
        gc = (int((W.goal[0] + 30) // T), int((W.goal[1] + 34) // T))
    else:
        gc = target
    dist = {gc: 0}
    dq = deque([gc])
    while dq:
        c = dq.popleft()
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + d[0], c[1] + d[1])
            if n in dist or not (0 <= n[0] < W.w and -2 <= n[1] < W.h):
                continue
            if W.block(W.cell(n[0], n[1])):
                continue
            dist[n] = dist[c] + 1
            dq.append(n)

    def h(p):
        return dist.get((int(p.x // T), int(p.y // T)), 99) * T / RUN

    def reached(q):
        if target is None:
            return q.won
        return q.on_floor and abs(int(q.x // T) - gc[0]) <= 1 and int(q.y // T) == gc[1]

    seen = set()
    cnt = 0
    t0 = time.time()
    heap = [(h(start), 0, cnt, start)]
    best = [99.0, None]
    while heap and time.time() - t0 < budget:
        f, g, _, p = heapq.heappop(heap)
        for a in ACTIONS:
            q = p.copy()
            q.par = p
            for _ in range(MACRO):
                step(W, q, a[0], a[1], q.t)
                if q.dead or q.won:
                    break
            if q.dead:
                continue
            if reached(q):
                return q, cnt
            k = key(q, coarse) if has_time else key(q, coarse)[:-1]
            if k in seen:
                continue
            seen.add(k)
            hq = h(q)
            if hq < best[0]:
                best[0] = hq
                best[1] = (round(q.x / T, 1), round(q.y / T, 1), round(q.t, 2))
            cnt += 1
            heapq.heappush(heap, (q.t + hq * weight, q.t, cnt, q))
    print("   stuck towards", target, "furthest:", best[1], "dist", round(best[0] * RUN / T))
    return None, cnt


def solve(L, budget=40.0, weight=1.6, coarse=6):
    W = World(L)
    p = new_player(W)
    has_time = bool(W.saws and any(s[0] != "static" for s in W.saws)) or bool(W.plats) or W.rlava is not None
    total = 0
    for wp in list(getattr(L, "waypoints", [])) + [None]:
        p, n = search(W, p, wp, budget, weight, coarse, has_time)
        total += n
        if p is None:
            return None, None, total
        if wp is not None:
            print("   reached", wp, "at %.2fs" % p.t)
    return p.t, [], total


BUDGET, WEIGHT, COARSE = 40.0, 1.6, 6
TQ = 4


def main():
    global BUDGET, WEIGHT, COARSE, TQ
    want = [a for a in sys.argv[1:] if "=" not in a]
    for a in sys.argv[1:]:
        if a.startswith("budget="):
            BUDGET = float(a[7:])
        elif a.startswith("weight="):
            WEIGHT = float(a[7:])
        elif a.startswith("tq="):
            TQ = float(a[3:])
        elif a.startswith("coarse="):
            COARSE = int(a[7:])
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
            tm, path, n = solve(L, BUDGET, WEIGHT, COARSE)
            dt = time.time() - t0
            if tm is None:
                print("%s %-20s NOT SOLVED (%d states, %.0fs)" % (tag, L.name, n, dt), flush=True)
            else:
                print("%s %-20s solved %.2fs  par %.1f  (%d states, %.0fs)" % (tag, L.name, tm, L.par, n, dt), flush=True)


if __name__ == "__main__":
    main()
