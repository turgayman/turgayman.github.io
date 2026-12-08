"""Tiny level-building DSL. A Level is a char grid plus entity list; levels are written as code
(fills and puts) so coordinates are exact. gen_levels.py turns them into scripts/levels.gd."""


class Level:
    def __init__(self, name, w, h, par):
        self.name = name
        self.w = w
        self.h = h
        self.par = par
        self.g = [["." for _ in range(w)] for _ in range(h)]
        self.ents = []
        self.boss = None

    def fill(self, x0, y0, x1, y1, ch="#"):
        for y in range(min(y0, y1), max(y0, y1) + 1):
            for x in range(min(x0, x1), max(x0, x1) + 1):
                if 0 <= x < self.w and 0 <= y < self.h:
                    self.g[y][x] = ch
        return self

    def put(self, x, y, ch):
        self.g[y][x] = ch
        return self

    def ground(self, x0, x1, top, ch="#"):
        """Solid from row `top` down to the bottom."""
        return self.fill(x0, top, x1, self.h - 1, ch)

    def row(self, x0, x1, y, ch):
        return self.fill(x0, y, x1, y, ch)

    def col(self, x, y0, y1, ch="#"):
        return self.fill(x, y0, x, y1, ch)

    def saw(self, path, speed=3.0, big=False, loop=False, phase=0.0):
        self.ents.append({"t": "saw", "path": [list(p) for p in path], "speed": speed, "r": 2 if big else 1,
                          "loop": loop, "phase": phase})
        return self

    def orbit(self, cx, cy, radius, aspeed=1.6, phase=0.0, big=False):
        self.ents.append({"t": "saw", "cx": cx, "cy": cy, "orbit": radius, "aspeed": aspeed, "phase": phase,
                          "r": 2 if big else 1})
        return self

    def plat(self, path, w=3, speed=2.0, phase=0.0):
        """Moving one-way platform; path points are the platform's top-left corner in tiles."""
        self.ents.append({"t": "plat", "path": [list(p) for p in path], "w": w, "speed": speed, "phase": phase})
        return self

    def cannon(self, x, y, d, period=1.8, offset=0.0, speed=4.8):
        self.ents.append({"t": "cannon", "x": x, "y": y, "dir": d, "period": period, "offset": offset, "speed": speed})
        return self

    def rlava(self, y, speed=0.8, delay=1.2, stop=-100):
        self.ents.append({"t": "rlava", "y": y, "speed": speed, "delay": delay, "stop": stop})
        return self

    def rows(self):
        return ["".join(r) for r in self.g]

    def wp(self, *cells):
        """Solver hints only: cells (x, y) to stand on, in order, on the way to the goal."""
        self.waypoints = list(getattr(self, "waypoints", [])) + [tuple(c) for c in cells]
        return self

    def find(self, ch):
        out = []
        for y, r in enumerate(self.g):
            for x, c in enumerate(r):
                if c == ch:
                    out.append((x, y))
        return out


def boss_arena(name, kind, par=45.0):
    """A boss fight: a walled room 22x14, floor at row 10, two one-way ledges, Blip on the left and
    the boss ("B") on the right. There is no G: the crystal appears when the boss is beaten."""
    L = Level(name, 22, 14, par)
    L.boss = kind
    L.ground(0, 21, 10)
    L.col(0, 0, 9).col(21, 0, 9).row(0, 21, 0, "#")
    L.row(3, 5, 6, "-").row(16, 18, 6, "-")
    L.put(3, 9, "P").put(16, 9, "B")
    return L


def monster_arena(name, kind, layout="duo", par=40.0):
    """Arena for a Monster Builder boss (see scripts/boss_defs.gd): low ledges Blip can reach with a
    plain jump; "sky" adds a high middle ledge for the flyers, "trio" a middle one."""
    L = Level(name, 22, 14, par)
    L.boss = kind
    L.ground(0, 21, 10)
    L.col(0, 0, 9).col(21, 0, 9).row(0, 21, 0, "#")
    if layout == "sky":
        L.row(2, 4, 8, "-").row(17, 19, 8, "-").row(8, 13, 6, "-")
    elif layout == "trio":
        L.row(2, 4, 8, "-").row(17, 19, 8, "-").row(9, 12, 7, "-")
    else:
        L.row(2, 3, 8, "-").row(18, 19, 8, "-")
    L.put(3, 9, "P").put(16, 9, "B")
    return L
