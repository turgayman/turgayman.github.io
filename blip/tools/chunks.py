"""Level pieces for the generated modes (Günün Bölümü, Sonsuz Koşu). Every piece is 14 rows high,
starts and ends on two columns of floor at row 10, and is checked with the solver from several
start times (moving things are at a different spot each time the player arrives). Coins are laid
along the solver's route. Writes scripts/chunks.gd.
Usage: python3 tools/chunks.py [jobs=8] [budget=40]"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(__file__))
from lvl import Level  # noqa: E402

H = 14
FLOOR = 10
PHASES = [0.0, 0.31, 0.62]


def C(w):
    """An empty piece with floor under the entry and exit columns."""
    L = Level("piece", w, H, 0)
    L.ground(0, 1, FLOOR).ground(w - 2, w - 1, FLOOR)
    return L


def pieces():
    out = []  # (tier, Level)

    # --- tier 1: gentle
    L = C(8)
    out.append((1, L))  # plain gap (columns 2-5)
    L = C(10).ground(0, 9, FLOOR).fill(3, 9, 4, 9).fill(5, 8, 6, 9)
    out.append((1, L))  # steps
    L = C(10).ground(0, 9, FLOOR).row(4, 5, 9, "^")
    out.append((1, L))  # spikes
    L = C(10).row(3, 6, 8, "-")
    out.append((1, L))  # cloud over a wide gap
    L = C(9).ground(0, 8, FLOOR).put(4, 9, "*")
    out.append((1, L))  # a blade to hop
    L = C(10).row(2, 7, FLOOR, "x")
    out.append((1, L))  # crumbling bridge
    L = C(10).ground(0, 9, FLOOR).fill(5, 6, 6, 9).put(2, 9, "o")
    out.append((1, L))  # spring over a wall
    L = C(12).ground(4, 7, 9)
    out.append((1, L))  # two gaps around an island

    # --- tier 2: some timing
    L = C(11).ground(0, 10, FLOOR).fill(4, 8, 6, 9).orbit(5, 4, 1.6, 1.6)
    out.append((2, L))  # blade circling over a block
    L = C(12).ground(0, 11, FLOOR).saw([(3, 9), (8, 9)], 2.5)
    out.append((2, L))  # rolling blade
    L = C(11).put(3, 9, "x").put(5, 8, "x").put(7, 9, "x")
    out.append((2, L))  # crumbling stepping stones
    L = C(12).ground(0, 11, FLOOR).fill(4, 9, 4, 9).put(4, 8, "^").fill(8, 9, 8, 9).put(8, 8, "^")
    out.append((2, L))  # spiked posts
    L = C(12).plat([(2, 10), (7, 10)], 3, 2.0)
    out.append((2, L))  # ferry
    L = C(12).fill(2, 10, 2, 13).put(2, 9, "o").row(3, 9, 13, "^")
    out.append((2, L))  # spring over a spike pit
    L = C(14).fill(2, 10, 8, 13, "=")
    out.append((2, L))  # ice run into a gap
    L = C(12).ground(0, 11, FLOOR).row(3, 8, 4, "#").row(3, 8, 5, "v").row(5, 6, 9, "^")
    out.append((2, L))  # low ceiling of thorns

    # --- tier 3: busy
    L = C(14).ground(0, 13, FLOOR).saw([(3, 9), (6, 9)], 3.0).orbit(10, 5, 1.6, -1.7)
    out.append((3, L))  # blade gauntlet
    L = C(12).row(2, 9, FLOOR, "x").row(2, 9, 13, "^").saw([(3, 6), (8, 6)], 2.5)
    out.append((3, L))  # crumbling bridge under a blade
    L = C(14).fill(4, 10, 4, 13).put(4, 9, "o").row(7, 9, 5, "-")
    out.append((3, L))  # spring across a pit
    L = C(12).ground(0, 11, FLOOR).fill(4, 6, 7, 9)
    out.append((3, L))  # wall to climb
    L = C(14).ground(5, 7, FLOOR).ground(11, 11, FLOOR).orbit(4, 7, 1.4, 1.8).orbit(9, 7, 1.4, -1.8)
    out.append((3, L))  # islands between blades
    L = C(12).plat([(3, 10), (3, 5)], 3, 2.0).row(7, 9, 5, "-")
    out.append((3, L))  # lift up, drop down
    return out


def check_edges(L):
    for x in [0, 1, L.w - 2, L.w - 1]:
        for y in range(H):
            want = "#" if y >= FLOOR else "."
            if L.g[y][x] != want:
                return "edge column %d row %d is %r" % (x, y, L.g[y][x])
    return None


def test_level(piece, phase):
    """The piece between two short floors, with a start and a crystal."""
    L = Level("test", piece.w + 4, H, 0)
    L.ground(0, 1, FLOOR).ground(piece.w + 2, piece.w + 3, FLOOR)
    for y in range(H):
        for x in range(piece.w):
            L.g[y][x + 2] = piece.g[y][x]
    for e in piece.ents:
        d = json.loads(json.dumps(e))
        if "path" in d:
            d["path"] = [[p[0] + 2, p[1]] for p in d["path"]]
        if "cx" in d:
            d["cx"] += 2
        if "x" in d:
            d["x"] += 2
        if "phase" in d or d["t"] in ("saw", "plat"):
            d["phase"] = (d.get("phase", 0.0) + phase) % 1.0
        L.ents.append(d)
    L.put(1, FLOOR - 1, "P").put(piece.w + 3, FLOOR - 1, "G")
    return L


def job(args):
    i, phase, budget = args
    import solver as S
    import coins as CO
    tier, piece = pieces()[i]
    L = test_level(piece, phase)
    tm, _, _ = S.solve(L, budget)
    cs = None
    if tm is not None and phase == 0.0:
        cs = CO.lay(L, budget)
    return i, phase, tm, cs


def main():
    jobs, budget = 8, 40.0
    for a in sys.argv[1:]:
        if a.startswith("jobs="):
            jobs = int(a[5:])
        elif a.startswith("budget="):
            budget = float(a[7:])
    ps = pieces()
    for i, (tier, L) in enumerate(ps):
        err = check_edges(L)
        if err:
            print("piece", i, err)
            sys.exit(1)
    todo = [(i, ph, budget) for i in range(len(ps)) for ph in PHASES]
    res = {}
    with ProcessPoolExecutor(jobs) as ex:
        for i, ph, tm, cs in ex.map(job, todo):
            r = res.setdefault(i, {"times": [], "coins": []})
            r["times"].append(tm)
            if cs is not None:
                r["coins"] = [[round(c[0] - 2, 2), c[1]] for c in cs]
            print("piece %2d phase %.2f: %s" % (i, ph, "%.2fs" % tm if tm is not None else "NOT SOLVED"), flush=True)
    ok = []
    for i, (tier, L) in enumerate(ps):
        ts = res[i]["times"]
        if any(t is None for t in ts):
            print("!! piece", i, "dropped")
            continue
        ok.append({"tier": tier, "w": L.w, "map": L.rows(), "ents": L.ents, "coins": res[i]["coins"],
                   "time": round(max(ts), 2)})
    import gen_levels as G
    lines = ['extends RefCounted', '## Generated by tools/chunks.py - level pieces for the daily level and the endless run.',
             '', 'const PIECES := [']
    for p in ok:
        lines.append('\t' + G.gd_value(p) + ',')
    lines.append(']')
    path = os.path.join(os.path.dirname(__file__), "..", "scripts", "chunks.gd")
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote chunks.gd with %d of %d pieces" % (len(ok), len(ps)))


if __name__ == "__main__":
    main()
