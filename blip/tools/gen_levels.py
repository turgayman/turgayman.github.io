"""Builds scripts/levels.gd from the world modules, validates every level and writes previews.
Usage: python3 tools/gen_levels.py [preview_dir]"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import world1  # noqa: E402

try:
    import world2  # noqa: E402
except ImportError:
    world2 = None
try:
    import world3  # noqa: E402
except ImportError:
    world3 = None
try:
    import world4  # noqa: E402
except ImportError:
    world4 = None

WORLDS = [
    {"name": "YEŞİL VADİ", "story": "Gemi düştü! İlk kristaller vadiye saçıldı", "terrain": "grass", "bg": "trees",
     "ground": "grass", "tint": (1, 1, 1), "music": "w1", "gem": "gem_blue", "gem_color": (0.35, 0.7, 1.0),
     "color": (0.33, 0.82, 0.55), "deco": ["grass", "bush", "rock", "mushroom_red", "grass"], "mod": world1},
    {"name": "ALTIN ÇÖL", "story": "Kum her an çökebilir, testereler raylarda", "terrain": "sand", "bg": "desert",
     "ground": "sand", "tint": (1, 0.97, 0.92), "music": "w2", "gem": "gem_yellow", "gem_color": (1.0, 0.8, 0.2),
     "color": (1.0, 0.8, 0.26), "deco": ["cactus", "rock", "grass", "cactus"], "mod": world2},
    {"name": "BUZUL TEPELERİ", "story": "Buz kaygan, sarkıtlar tehlikeli", "terrain": "snow", "bg": "hills",
     "ground": "cloud", "tint": (0.86, 0.94, 1.0), "music": "w3", "gem": "gem_green", "gem_color": (0.35, 0.9, 0.5),
     "color": (0.55, 0.82, 1.0), "deco": ["snow", "rock", "snow"], "mod": world3},
    {"name": "MANTAR MAĞARASI", "story": "Lav yükseliyor, son kristaller burada", "terrain": "purple", "bg": "mushrooms",
     "ground": "dirt", "tint": (0.82, 0.7, 0.92), "music": "w4", "gem": "gem_red", "gem_color": (1.0, 0.35, 0.35),
     "color": (0.75, 0.55, 0.95), "deco": ["mushroom_brown", "mushroom_red", "rock", "grass_purple"], "mod": world4},
]


def validate(L, tag):
    errs = []
    if len(L.find("P")) != 1:
        errs.append("needs exactly one P")
    if getattr(L, "boss", None):
        if L.find("G") or len(L.find("B")) != 1:
            errs.append("boss level needs one B and no G")
    elif len(L.find("G")) != 1:
        errs.append("needs exactly one G")
    if len(L.find("s")) > 1:
        errs.append("more than one star")
    if L.find("P"):
        x, y = L.find("P")[0]
        if y + 1 >= L.h or L.g[y + 1][x] not in "#X=-x":
            errs.append("P has no floor")
    for e in L.ents:
        for p in e.get("path", []):
            if not (0 <= p[0] <= L.w and -3 <= p[1] <= L.h):
                errs.append("path point out of level %s" % (p,))
    for err in errs:
        print("  !!", tag, err)
    return not errs


def gd_value(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, str):
        return json.dumps(v, ensure_ascii=False)
    if isinstance(v, (list, tuple)):
        return "[" + ", ".join(gd_value(x) for x in v) + "]"
    if isinstance(v, dict):
        return "{" + ", ".join("%s: %s" % (json.dumps(k), gd_value(x)) for k, x in v.items()) + "}"
    raise TypeError(v)


def color(c):
    return "Color(%s, %s, %s)" % tuple(repr(float(x)) for x in c)


# Monster bosses after levels 3, 6 and 9 of every world; the world's own guardian stays last.
# Names and ids must match scripts/boss_defs.gd.
CAMPAIGN = [
    [("gormak", "Gormak", "duo"), ("vexra", "Vexra", "duo"), ("trogan", "Trogan", "duo"), "Zehir Kütlesi"],
    [("skarrah", "Skarrah", "duo"), ("azgar", "Azgar", "sky"), ("khazrak", "Khazrak", "trio"), "Kum Yutan"],
    [("buzdis", "Buzdiş", "duo"), ("kryon", "Kryon", "sky"), ("valgrim", "Valgrim", "duo"), "Buz İğnesi"],
    [("groth", "Groth", "duo"), ("skorn", "Skorn", "trio"), ("vulkarr", "Vulkarr", "duo"), "Magma Lordu"],
]


def with_bosses(wi, levels):
    """[(level, key_for_cps_and_coins)] with the monster bosses slotted in after every third level."""
    from lvl import monster_arena
    out = []
    normal = [L for L in levels if not getattr(L, "boss", None)]
    guardian = [L for L in levels if getattr(L, "boss", None)]
    for i, L in enumerate(normal):
        out.append((L, "%d-%d" % (wi + 1, i + 1)))
        if i % 3 == 2 and i // 3 < 3:
            bid, bname, layout = CAMPAIGN[wi][i // 3]
            out.append((monster_arena(bname, bid, layout), None))
    for g in guardian:
        g.name = CAMPAIGN[wi][3]
        out.append((g, None))
    return out


def load_checkpoints():
    """Flags from tools/checkpoints.py (run it after changing a level)."""
    path = os.path.join(os.path.dirname(__file__), "checkpoints.json")
    if not os.path.exists(path):
        return {}
    with open(path) as f:
        return json.load(f)


def load_coins():
    """Coins from tools/coins.py."""
    path = os.path.join(os.path.dirname(__file__), "coins.json")
    if not os.path.exists(path):
        return {}
    with open(path) as f:
        return json.load(f)


def main():
    prev = sys.argv[1] if len(sys.argv) > 1 else None
    cps = load_checkpoints()
    coins = load_coins()
    if prev:
        import preview
        os.makedirs(prev, exist_ok=True)
    out = ['extends RefCounted', '## Generated by tools/gen_levels.py - edit the world*.py files instead.', '', 'const WORLDS := [']
    ok = True
    for wi, W in enumerate(WORLDS):
        if W["mod"] is None:
            continue
        levels = with_bosses(wi, W["mod"].levels())
        out.append('\t{')
        for k in ["name", "story", "terrain", "bg", "ground", "music", "gem"]:
            out.append('\t\t"%s": %s,' % (k, gd_value(W[k])))
        for k in ["tint", "gem_color", "color"]:
            out.append('\t\t"%s": %s,' % (k, color(W[k])))
        out.append('\t\t"deco": %s,' % gd_value(W["deco"]))
        out.append('\t\t"levels": [')
        for li, (L, key) in enumerate(levels):
            tag = "%d-%d %s" % (wi + 1, li + 1, L.name)
            ok = validate(L, tag) and ok
            out.append('\t\t\t{')
            out.append('\t\t\t\t"name": %s,' % gd_value(L.name))
            out.append('\t\t\t\t"par": %s,' % repr(float(L.par)))
            out.append('\t\t\t\t"map": [')
            for r in L.rows():
                out.append('\t\t\t\t\t%s,' % gd_value(r))
            out.append('\t\t\t\t],')
            out.append('\t\t\t\t"ents": %s,' % gd_value(L.ents))
            if getattr(L, "boss", None):
                out.append('\t\t\t\t"boss": %s,' % gd_value(L.boss))
            out.append('\t\t\t\t"cps": %s,' % gd_value(cps.get(key, []) if key else []))
            out.append('\t\t\t\t"coins": %s,' % gd_value(coins.get(key, []) if key else []))
            out.append('\t\t\t},')
            if prev:
                meta = dict(W)
                preview.render(L, meta, os.path.join(prev, "%d-%d.png" % (wi + 1, li + 1)))
        out.append('\t\t],')
        out.append('\t},')
    out.append(']')
    path = os.path.join(os.path.dirname(__file__), "..", "scripts", "levels.gd")
    with open(path, "w") as f:
        f.write("\n".join(out) + "\n")
    print("wrote levels.gd", "OK" if ok else "WITH ERRORS")


if __name__ == "__main__":
    main()
