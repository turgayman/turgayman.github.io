"""Contact sheets of BVH takes, drawn as stick figures from the side, for picking clip ranges."""
import sys
import numpy as np
from PIL import Image, ImageDraw
import bvh

def facing(p):
    """Forward direction (x,z) of a frame: perpendicular to the hip line, on the ground."""
    h = p[bvh.IDX["l_hip"]] - p[bvh.IDX["r_hip"]]
    f = np.array([-h[2], h[0]])  # the actor's left hip, turned a quarter to the front
    n = np.linalg.norm(f)
    return f / n if n > 1e-6 else np.array([1.0, 0.0])


def side(p, fwd):
    """Project to 2D: x along fwd, y up (depth discarded)."""
    root = p[0]
    rel = p - root
    x = rel[:, 0] * fwd[0] + rel[:, 2] * fwd[1]
    z = -rel[:, 0] * fwd[1] + rel[:, 2] * fwd[0]
    return np.stack([x, p[:, 1], z], 1)


def draw(d, q, ox, oy, s, floor):
    for a, b in bvh.BONES:
        pa, pb = q[bvh.IDX[a]], q[bvh.IDX[b]]
        left = a.startswith("l_") or b.startswith("l_")
        col = (230, 60, 50) if left else (30, 30, 30)
        d.line([(ox + pa[0] * s, oy - (pa[1] - floor) * s), (ox + pb[0] * s, oy - (pb[1] - floor) * s)], fill=col, width=2)
    hd = q[bvh.IDX["head"]]
    d.ellipse([ox + hd[0] * s - 5, oy - (hd[1] - floor) * s - 9, ox + hd[0] * s + 5, oy - (hd[1] - floor) * s + 1], outline=(0, 0, 0), width=2)


def sheet(path, out, every=0.25, cols=16, start=0.0, end=None, fixed_fwd=True):
    b = bvh.BVH(path)
    fps = 1.0 / b.dt
    p = b.positions(1)
    floor = np.percentile(p[:, :, 1].min(1), 5)
    i0 = int(start * fps)
    i1 = len(p) if end is None else min(len(p), int(end * fps))
    idx = list(range(i0, i1, max(1, int(every * fps))))
    W, H = 110, 130
    rows = (len(idx) + cols - 1) // cols
    img = Image.new("RGB", (cols * W, rows * H), (245, 240, 230))
    d = ImageDraw.Draw(img)
    fwd0 = facing(p[max(i0, 1)])
    for k, i in enumerate(idx):
        fwd = fwd0 if fixed_fwd else facing(p[i])
        q = side(p[i], fwd)
        ox = (k % cols) * W + W * 0.5
        oy = (k // cols) * H + H - 12
        d.line([(ox - 40, oy), (ox + 40, oy)], fill=(180, 170, 150))
        draw(d, q, ox, oy, 62.0, floor)
        rootx = (p[i, 0, 0] - p[i0, 0, 0]) * fwd0[0] + (p[i, 0, 2] - p[i0, 0, 2]) * fwd0[1]
        d.text(((k % cols) * W + 3, (k // cols) * H + 2), "%.2f" % (i / fps), fill=(0, 0, 160))
        d.text(((k % cols) * W + 60, (k // cols) * H + 2), "%+.1f" % rootx, fill=(120, 120, 120))
    img.save(out)


if __name__ == "__main__":
    a = sys.argv
    sheet(a[1], a[2], float(a[3]) if len(a) > 3 else 0.25, 16, float(a[4]) if len(a) > 4 else 0.0,
          float(a[5]) if len(a) > 5 else None, (a[6] != "free") if len(a) > 6 else True)
