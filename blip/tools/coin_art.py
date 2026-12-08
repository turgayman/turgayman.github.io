"""Renders the gold coin art (CC0, made here): a round coin with a raised rim, an embossed star,
metal shading and a reeded edge. Writes the face, the spin frames and the HUD icon.
Usage: python3 tools/coin_art.py"""
import math
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "coin")
TILES = os.path.join(HERE, "..", "assets", "tiles")
S = 512  # work size, downsampled 4x
INK = np.array([0.16, 0.16, 0.23])


def star_mask(x, y, r_out, r_in, rot=-math.pi / 2):
    """Signed-ish distance to a 5 point star (positive inside), in pixels."""
    a = np.arctan2(y, x) - rot
    rr = np.hypot(x, y)
    seg = math.pi / 5
    k = np.mod(a, 2 * seg) - seg
    # radius of the star outline at this angle: interpolate between tip and notch
    t = np.abs(k) / seg
    edge = r_out * (1 - t) + r_in * t
    edge = edge / (1.0 + 0.12 * t * (1 - t))
    return edge - rr


def face(gold=True):
    """Height field and colour of the coin face, size S x S, coin radius R."""
    R = S * 0.5 - 18
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    x = xx - S / 2 + 0.5
    y = yy - S / 2 + 0.5
    r = np.hypot(x, y)
    inside = r <= R
    # heights: outer bevel -> rim plateau -> step down -> field -> embossed star
    h = np.zeros_like(r)
    rim_in = R * 0.8
    bevel = np.clip((R - r) / (R * 0.07), 0, 1)
    h += 0.6 * np.sin(bevel * math.pi / 2)
    step = np.clip((r - rim_in) / (R * 0.035), 0, 1)
    h = np.where(r < rim_in + R * 0.035, 0.6 * step + 0.22 * (1 - step), h)
    sd = star_mask(x, y, R * 0.6, R * 0.34)
    emb = np.clip(sd / (R * 0.06), 0, 1)
    h += 0.42 * np.sin(emb * math.pi / 2) * (r < rim_in)
    # a fine ring of dots on the rim
    ang = np.arctan2(y, x)
    dots = np.cos(ang * 36) > 0.55
    ring = (np.abs(r - R * 0.885) < R * 0.022) & dots
    h += 0.08 * ring
    # normals from the height field
    gy, gx = np.gradient(h * R * 0.16)
    n = np.dstack([-gx, -gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    L = np.array([-0.45, -0.6, 0.66]); L /= np.linalg.norm(L)
    V = np.array([0, 0, 1.0])
    Hh = (L + V); Hh /= np.linalg.norm(Hh)
    ndl = np.clip((n * L).sum(2), 0, 1)
    ndh = np.clip((n * Hh).sum(2), 0, 1)
    if gold:
        base = np.array([1.0, 0.74, 0.16]); dark = np.array([0.72, 0.38, 0.04]); hi = np.array([1.0, 0.97, 0.78])
    else:
        base = np.array([0.82, 0.85, 0.9]); dark = np.array([0.45, 0.48, 0.56]); hi = np.array([1, 1, 1.0])
    # metal: environment from the normal (bright from the top, warm darker below)
    env = np.clip(0.5 - n[..., 1] * 0.5, 0, 1)[..., None]
    col = dark + (base - dark) * np.clip(0.25 + 0.85 * ndl[..., None] * (0.55 + 0.45 * env), 0, 1.25)
    col += hi * (ndh ** 40)[..., None] * 0.9
    col += hi * (ndh ** 8)[..., None] * 0.18
    # the field is a touch darker so the star reads
    field = (r < rim_in) & (emb < 0.5)
    col = np.where(field[..., None], col * 0.8, col)
    col = np.clip(col, 0, 1)
    # a diagonal shine sweep
    sweep = np.exp(-((x + y + R * 0.3) / (R * 0.18)) ** 2) * 0.22
    col = np.clip(col + sweep[..., None] * hi, 0, 1)
    alpha = inside.astype(np.float64)
    return col, alpha, R


def outline(rgba, px):
    """Adds the game's dark outline around the opaque shape."""
    a = rgba[..., 3]
    im = Image.fromarray((a * 255).astype(np.uint8))
    grown = np.asarray(im.filter(ImageFilter.MaxFilter(px * 2 + 1))).astype(np.float64) / 255
    out = np.zeros_like(rgba)
    out[..., :3] = INK
    out[..., 3] = grown
    # composite rgba over the ink
    fa = rgba[..., 3:4]
    res = out.copy()
    res[..., :3] = rgba[..., :3] * fa + out[..., :3] * (1 - fa)
    res[..., 3] = np.maximum(grown, rgba[..., 3])
    return res


def to_img(arr, size):
    im = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA")
    return im.resize((size, size), Image.LANCZOS)


def spin_frame(col, alpha, R, ang, gold=True):
    """The coin turned around its vertical axis by ang: squashed face plus the reeded edge."""
    c = math.cos(ang)
    sx = max(abs(c), 0.001)
    thick = R * 0.16 * abs(math.sin(ang))
    canvas = np.zeros((S, S, 4))
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    x = xx - S / 2 + 0.5
    y = yy - S / 2 + 0.5
    side = 1.0 if math.sin(ang) > 0 else -1.0
    # edge: a band between the face ellipse and its copy shifted by thick
    if thick > 0.5:
        e_in = ((x + side * thick * 0.5) / (R * sx)) ** 2 + (y / R) ** 2 <= 1
        e_in2 = ((x - side * thick * 0.5) / (R * sx)) ** 2 + (y / R) ** 2 <= 1
        between = (np.abs(x) <= R * sx + thick) & (np.abs(y) <= R)
        # the swept shape: for every row, from the left ellipse to the right one
        span = R * sx * np.sqrt(np.clip(1 - (y / R) ** 2, 0, 1))
        band = (x >= -span - thick * 0.5) & (x <= span + thick * 0.5) & between
        edge = band & ~(e_in if side < 0 else e_in2) | (band & (e_in ^ e_in2))
        edge = band
        shade = 0.55 + 0.45 * (1 - np.abs(y) / R)
        reed = 0.85 + 0.15 * (np.cos(y / R * 60) > 0)
        base = np.array([0.95, 0.62, 0.1]) if gold else np.array([0.7, 0.72, 0.78])
        ecol = base[None, None, :] * (shade * reed)[..., None]
        canvas[edge, :3] = ecol[edge]
        canvas[edge, 3] = 1
        cx = -side * thick * 0.5
    else:
        cx = 0.0
    # face, squashed horizontally and placed at cx
    src_x = (x - cx) / sx + S / 2 - 0.5
    src_y = yy
    xi = np.clip(np.round(src_x).astype(int), 0, S - 1)
    yi = np.clip(src_y.astype(int), 0, S - 1)
    valid = (src_x >= 0) & (src_x <= S - 1)
    fa = alpha[yi, xi] * valid
    fc = col[yi, xi]
    # the face darkens a little as it turns away
    fc = fc * (0.75 + 0.25 * sx)
    m = fa > 0.5
    canvas[m, :3] = fc[m]
    canvas[m, 3] = 1
    return canvas


def main():
    os.makedirs(OUT, exist_ok=True)
    for gold, name in [(True, "gold"), (False, "silver")]:
        col, alpha, R = face(gold)
        rgba = np.dstack([col, alpha])
        big = outline(rgba, 16)
        to_img(big, 128).save(os.path.join(OUT, "coin_%s.png" % name))
        if gold:
            to_img(big, 64).save(os.path.join(TILES, "coin_gold.png"))
            to_img(big, 64).save(os.path.join(TILES, "hud_coin.png"))
            n = 12
            for i in range(n):
                ang = 2 * math.pi * i / n
                fr = outline(spin_frame(col, alpha, R, ang, gold), 16)
                to_img(fr, 96).save(os.path.join(OUT, "spin_%02d.png" % i))
            side = outline(spin_frame(col, alpha, R, math.pi * 0.5 - 0.02, gold), 16)
            to_img(side, 64).save(os.path.join(TILES, "coin_gold_side.png"))
    print("coin art written")


if __name__ == "__main__":
    main()
