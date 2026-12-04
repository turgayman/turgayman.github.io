"""Renders level previews with the real tiles (same auto-tiling as terrain.gd) for checking."""
import math
import sys
from PIL import Image, ImageDraw

A = "/home/user/turgayman.github.io/blip/assets/"
_cache = {}


def tex(k):
    if k not in _cache:
        _cache[k] = Image.open(A + k + ".png").convert("RGBA").resize((64, 64)) if not k.startswith("bg/") else Image.open(A + k + ".png").convert("RGBA")
    return _cache[k]


SOLIDS = {"#": 1, "X": 2, "=": 3}


def piece(g, x, y, ch, w, h):
    def same(xx, yy):
        if xx < 0 or xx >= w:
            return True
        if yy >= h:
            return True
        if yy < 0:
            return False
        return g[yy][xx] == ch
    u, d, l, r = same(x, y - 1), same(x, y + 1), same(x - 1, y), same(x + 1, y)
    if not u and not d:
        if l and r:
            return "horizontal_middle"
        if r:
            return "horizontal_left"
        if l:
            return "horizontal_right"
        return "block"
    if not l and not r:
        if d and not u:
            return "vertical_top"
        if u and d:
            return "vertical_middle"
        return "vertical_bottom"
    row = "center"
    if not u:
        row = "top"
    elif not d:
        row = "bottom"
    col = ""
    if not l:
        col = "left"
    elif not r:
        col = "right"
    if row == "center":
        return col if col else "center"
    return row + ("_" + col if col else "")


def tile_name(terr, pc):
    if pc.startswith("horizontal") or pc.startswith("vertical"):
        return f"tiles/terrain_{terr}_{pc}"
    if pc == "block":
        return f"tiles/terrain_{terr}_block"
    return f"tiles/terrain_{terr}_block_{pc}"


def render(L, world, path, scale=0.5):
    w, h = L.w, L.h
    g = L.g
    im = Image.new("RGBA", (w * 64, h * 64), (195, 227, 255, 255))
    terr = world["terrain"]
    for y in range(h):
        for x in range(w):
            c = g[y][x]
            p = (x * 64, y * 64)
            if c == "#":
                im.alpha_composite(tex(tile_name(terr, piece(g, x, y, c, w, h))), p)
            elif c == "=":
                t = tex(tile_name("snow", piece(g, x, y, c, w, h)))
                im.alpha_composite(t, p)
                ImageDraw.Draw(im).rectangle([p[0], p[1], p[0] + 63, p[1] + 63], outline=(80, 200, 255, 255), width=3)
            elif c == "X":
                im.alpha_composite(tex("tiles/block_strong_empty"), p)
            elif c == "-":
                l2 = x > 0 and g[y][x - 1] == "-"
                r2 = x < w - 1 and g[y][x + 1] == "-"
                n = "_middle" if (l2 and r2) else ("_left" if r2 else ("_right" if l2 else ""))
                im.alpha_composite(tex(f"tiles/terrain_{terr}_cloud{n}"), p)
            elif c in "^v><":
                t = tex("tiles/spikes")
                t = {"^": t, "v": t.rotate(180), ">": t.rotate(-90), "<": t.rotate(90)}[c]
                im.alpha_composite(t, p)
            elif c == "L":
                top = y == 0 or g[y - 1][x] != "L"
                im.alpha_composite(tex("tiles/lava_top" if top else "tiles/lava"), p)
            elif c == "x":
                im.alpha_composite(tex("tiles/block_planks"), p)
            elif c == "o":
                im.alpha_composite(tex("tiles/spring"), p)
            elif c == "s":
                im.alpha_composite(tex("tiles/star"), p)
            elif c == "G":
                im.alpha_composite(tex("tiles/" + world["gem"]), p)
            elif c == "P":
                ch = Image.open(A + "chars/character_green_idle.png").convert("RGBA").resize((72, 72))
                im.alpha_composite(ch, (p[0] - 4, p[1] - 8))
            elif c == "*":
                im.alpha_composite(tex("enemies/saw_a"), p)
            elif c == "O":
                s = Image.open(A + "enemies/saw_a.png").convert("RGBA").resize((124, 124))
                im.alpha_composite(s, (p[0] - 30, p[1] - 30))
            elif c == "i":
                d = ImageDraw.Draw(im)
                d.polygon([(p[0] + 12, p[1]), (p[0] + 52, p[1]), (p[0] + 32, p[1] + 62)], fill=(200, 235, 255, 255), outline=(40, 50, 70, 255))
    d = ImageDraw.Draw(im)
    for e in L.ents:
        if e["t"] == "saw":
            r = 54 if e.get("r", 1) >= 2 else 25
            if "orbit" in e:
                cx, cy = (e["cx"] + 0.5) * 64, (e["cy"] + 0.5) * 64
                R = e["orbit"] * 64
                d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=(200, 30, 30, 255), width=3)
                d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=(60, 60, 70, 255))
                a = e.get("phase", 0) * 2 * math.pi
                sx, sy = cx + math.cos(a) * R, cy + math.sin(a) * R
                d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(160, 160, 170, 255), outline=(40, 40, 50, 255), width=3)
            else:
                pts = [((p[0] + 0.5) * 64, (p[1] + 0.5) * 64) for p in e["path"]]
                if e.get("loop"):
                    pts.append(pts[0])
                d.line(pts, fill=(200, 30, 30, 255), width=4)
                sx, sy = pts[0]
                d.ellipse([sx - r, sy - r, sx + r, sy + r], fill=(160, 160, 170, 255), outline=(40, 40, 50, 255), width=3)
        elif e["t"] == "plat":
            pts = [(p[0] * 64, p[1] * 64) for p in e["path"]]
            d.line(pts, fill=(30, 120, 200, 255), width=4)
            x0, y0 = pts[0]
            d.rectangle([x0, y0, x0 + e["w"] * 64, y0 + 20], fill=(255, 255, 255, 255), outline=(30, 30, 40, 255), width=3)
        elif e["t"] == "cannon":
            p = (e["x"] * 64, e["y"] * 64)
            im.alpha_composite(tex("tiles/block_strong_danger"), p)
            cx, cy = p[0] + 32, p[1] + 32
            dv = {"l": (-1, 0), "r": (1, 0), "u": (0, -1), "d": (0, 1)}[e["dir"]]
            d.line([cx, cy, cx + dv[0] * 60, cy + dv[1] * 60], fill=(255, 120, 0, 255), width=6)
        elif e["t"] == "rlava":
            y = e["y"] * 64
            d.line([0, y, w * 64, y], fill=(255, 80, 0, 255), width=6)
            if e.get("stop", -100) > -50:
                ys = e["stop"] * 64
                d.line([0, ys, w * 64, ys], fill=(255, 160, 0, 255), width=2)
    # grid labels
    for x in range(0, w, 5):
        d.text((x * 64 + 2, 2), str(x), fill=(0, 0, 0, 255))
    for y in range(0, h):
        d.text((2, y * 64 + 2), str(y), fill=(0, 0, 0, 255))
    im = im.resize((int(w * 64 * scale), int(h * 64 * scale)))
    im.save(path)
    return im


if __name__ == "__main__":
    pass
