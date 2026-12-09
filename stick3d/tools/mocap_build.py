"""Builds the game's motion clips from CMU motion capture takes.

Each clip is cut from a take, turned to face +x, made to run in place (or keep its travel),
retargeted onto the game's stick body (bone directions from the actor, bone lengths from the
rig), dropped onto the floor, resampled to 60 fps and written to assets/mocap/:

    clips.bin   float32, frames x 22 joints x xyz, all clips one after another
    clips.json  per clip: offset (in frames), frames, fps, loop, hit (s), and a few marks

Joint positions are in rig units (body height ~1.8) in the rig's local space:
x forward, y up, z towards the actor's right side (the camera side when facing right).

Source: CMU Graphics Lab Motion Capture Database, mocap.cs.cmu.edu (free for commercial use).
BVH conversions by B. Hahne / cgspeed, via github.com/una-dinosauria/cmu-mocap.

    python3 mocap_build.py BVH_DIR            build every clip
    python3 mocap_build.py BVH_DIR probe TAKE [start end]   print effector reach over time
    python3 mocap_build.py BVH_DIR sheet OUT.png [names]    draw the built clips
"""
import json
import os
import sys

import numpy as np

import bvh
import ninja_keys

FPS = 60.0
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "mocap")

I = bvh.IDX
# the game's body: (parent, child, length). Order matters: parents first.
RIG = [
    ("hips", "spine", 0.20), ("spine", "chest", 0.22), ("chest", "neck", 0.08), ("neck", "head", 0.07),
    ("head", "head_top", 0.26),
    ("chest", "l_shoulder", 0.17), ("l_shoulder", "l_elbow", 0.29), ("l_elbow", "l_wrist", 0.25), ("l_wrist", "l_hand", 0.07),
    ("chest", "r_shoulder", 0.17), ("r_shoulder", "r_elbow", 0.29), ("r_elbow", "r_wrist", 0.25), ("r_wrist", "r_hand", 0.07),
    ("hips", "l_hip", 0.11), ("l_hip", "l_knee", 0.44), ("l_knee", "l_ankle", 0.44), ("l_ankle", "l_toe", 0.14),
    ("hips", "r_hip", 0.11), ("r_hip", "r_knee", 0.44), ("r_knee", "r_ankle", 0.44), ("r_ankle", "r_toe", 0.14),
]
LEG = 0.88
ANKLE_H = 0.07  # the ankle joint sits this high above the sole
TOE_H = 0.025

# name: take, start s, end s, options
#   root: lock (run in place) | keep (keep travel from the first frame) | air (hips pinned, for flips)
#   loop: wraps; mirror: swap left and right; reverse: play backwards; face: start | avg
#   hit: effector whose forward reach peaks at the strike (time is written to the json)
CLIPS = {
    # --- the hero (orthodox: left foot forward, the right side - nearest the camera - at the back)
    "stance": ("135_04", 1.95, 2.55, dict(loop=True)),
    "ready": ("135_11", 9.45, 10.55, dict(loop=True)),
    "guard_box": ("13_17", 6.40, 8.00, dict(loop=True)),
    "run": ("16_35", 0.52, 1.20, dict(loop=True)),
    "walk": ("16_15", 1.0, 2.2, dict(loop=True)),
    "jump": ("118_01", 2.70, 4.70, dict(root="keep")),
    "flip_back": ("87_03", 1.05, 1.60, dict(root="air")),
    "flip_front": ("87_03", 1.05, 1.60, dict(root="air", reverse=True)),
    "spin_kick": ("88_06", 0.25, 1.15, dict(root="air", hit=("r_ankle", "l_ankle"))),
    "jab": ("13_17", 2.75, 3.30, dict(hit=("l_wrist",))),
    "cross": ("13_17", 3.05, 3.65, dict(hit=("r_wrist",))),
    "straight": ("144_20", 1.95, 2.50, dict(hit=("r_wrist",))),
    "round_kick": ("135_07", 0.45, 1.85, dict(hit=("r_ankle",))),
    "front_kick": ("135_04", 2.55, 3.55, dict(hit=("r_ankle",))),
    "lunge_punch": ("135_09", 2.10, 3.30, dict(hit=("r_wrist",))),
    "air_kick": ("90_05", 2.20, 2.95, dict(root="air", mirror=True, hit=("r_ankle",))),
    "knockdown": ("90_18", 0.55, 1.75, dict(root="keep")),
    "fall_face": ("90_16", 2.35, 4.20, dict(root="keep")),
    "getup_back": ("140_08", 2.50, 5.60, dict(root="keep")),
    "getup_face": ("140_01", 1.60, 5.40, dict(root="keep")),
    # --- foes
    "box_jab": ("13_17", 1.75, 2.45, dict(hit=("r_wrist",))),
    "box_hook": ("13_17", 5.00, 5.80, dict(hit=("r_wrist",))),
    "sword_idle": ("02_07", 1.0, 2.0, dict(loop=True)),
    # --- the blade: actor bodies, the sword arm keyed by hand (see ARM KEYS below)
    "guard_blade": ("13_17", 6.40, 8.00, dict(loop=True, arms=("guard",))),
    "run_blade": ("16_35", 0.52, 1.20, dict(loop=True, arms=("trail_r", "trail_l"))),
    "slash_a": ("144_20", 1.95, 2.50, dict(arms=("slash_a",), hit=("r_wrist",))),
    "slash_b": ("13_17", 3.05, 3.65, dict(arms=("slash_b",), hit=("r_wrist",))),
}

# Hand paths for the sword arm, relative to the shoulder (x forward, y up, z the actor's right),
# as (time s, (x, y, z)) keys through a Catmull-Rom curve; the elbow is solved by two-bone IK
# and swings towards the pole. A single key holds the hand still.
GUARD = (0.30, -0.16, 0.02)
ARM_KEYS = {
    # a low guard: blade forward and down, ready to cut
    "guard": dict(side="r", pole=(-0.3, -1.0, 0.5), keys=[(0.0, GUARD)]),
    # running with the arms trailing low behind
    "trail_r": dict(side="r", pole=(0.4, -1.0, 0.4), keys=[(0.0, (-0.36, -0.34, 0.10))]),
    "trail_l": dict(side="l", pole=(0.4, -1.0, -0.4), keys=[(0.0, (-0.34, -0.36, -0.10))]),
    # high behind the head, down through the target, low across the body
    "slash_a": dict(side="r", pole=(-0.4, -0.6, 0.8), keys=[
        (0.0, GUARD), (0.05, (-0.10, 0.40, 0.12)), (0.15, (0.30, 0.38, 0.02)), (0.217, (0.52, 0.02, -0.06)),
        (0.30, (0.36, -0.34, -0.16)), (0.42, (0.16, -0.42, -0.18)), (0.55, GUARD)]),
    # from low behind the hip, rising through the target to high in front
    "slash_b": dict(side="r", pole=(-0.4, -0.9, 0.6), keys=[
        (0.0, GUARD), (0.04, (-0.16, -0.32, 0.16)), (0.12, (0.30, -0.32, 0.06)), (0.183, (0.52, 0.06, -0.04)),
        (0.26, (0.30, 0.42, -0.08)), (0.40, (0.10, 0.46, 0.0)), (0.60, GUARD)]),
}
UPPER_ARM, FOREARM, HAND = 0.29, 0.25, 0.07


def _curve(keys, t):
    ts = [k[0] for k in keys]
    ps = [np.array(k[1], float) for k in keys]
    if len(keys) == 1 or t <= ts[0]:
        return ps[0]
    if t >= ts[-1]:
        return ps[-1]
    i = max(j for j in range(len(ts) - 1) if ts[j] <= t)
    u = (t - ts[i]) / (ts[i + 1] - ts[i])
    p0 = ps[max(i - 1, 0)]
    p1, p2 = ps[i], ps[i + 1]
    p3 = ps[min(i + 2, len(ps) - 1)]
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u +
                  (-p0 + 3 * p1 - 3 * p2 + p3) * u * u * u)


def key_arm(R, spec):
    """Put the hand of one arm on a keyed path, solving the elbow (rig units, after retarget)."""
    sd = spec["side"]
    sh, el, wr, ha = I[sd + "_shoulder"], I[sd + "_elbow"], I[sd + "_wrist"], I[sd + "_hand"]
    pole = np.array(spec["pole"], float)
    for f in range(len(R)):
        S = R[f, sh]
        off = _curve(spec["keys"], f / FPS)
        d = np.linalg.norm(off)
        reach = UPPER_ARM + FOREARM - 1e-3
        if d > reach:
            off = off * (reach / d)
            d = reach
        u = off / max(d, 1e-6)
        ca = np.clip((UPPER_ARM ** 2 + d * d - FOREARM ** 2) / (2 * UPPER_ARM * max(d, 1e-6)), -1.0, 1.0)
        n = pole - np.dot(pole, u) * u
        n /= max(np.linalg.norm(n), 1e-6)
        E = S + u * UPPER_ARM * ca + n * UPPER_ARM * np.sqrt(1.0 - ca * ca)
        W = S + off
        R[f, el] = E
        R[f, wr] = W
        R[f, ha] = W + (W - E) / max(np.linalg.norm(W - E), 1e-6) * HAND
    return R


def facing(p):
    h = p[I["l_hip"]] - p[I["r_hip"]]
    f = np.array([-h[2], h[0]])
    n = np.linalg.norm(f)
    return f / n if n > 1e-6 else np.array([1.0, 0.0])


def turn_to_x(P, fwd):
    """Rotate about Y so that fwd (x,z) becomes +x."""
    c, s = fwd[0], fwd[1]
    x = P[..., 0] * c + P[..., 2] * s
    z = -P[..., 0] * s + P[..., 2] * c
    return np.stack([x, P[..., 1], z], -1)


def retarget(P, scale):
    """Rebuild every frame on the rig's bone lengths, keeping the actor's bone directions."""
    out = np.zeros_like(P)
    out[:, I["hips"]] = P[:, I["hips"]] * scale
    for a, b, ln in RIG:
        d = P[:, I[b]] - P[:, I[a]]
        n = np.linalg.norm(d, axis=1, keepdims=True)
        out[:, I[b]] = out[:, I[a]] + d / np.maximum(n, 1e-6) * ln
    return out


def mirror(P):
    Q = P.copy()
    Q[..., 2] *= -1.0
    for n in bvh.NAMES:
        if n.startswith("l_"):
            r = "r_" + n[2:]
            Q[:, I[n]], Q[:, I[r]] = P[:, I[r]] * [1, 1, -1], P[:, I[n]] * [1, 1, -1]
    return Q


_cache = {}


def take(src, bdir):
    if src not in _cache:
        b = bvh.BVH(os.path.join(bdir, src + ".bvh"))
        _cache[src] = (b.positions(1), 1.0 / b.dt)
    return _cache[src]


def build(name, spec, bdir):
    src, a, b, o = spec
    P, fps = take(src, bdir)
    i0, i1 = int(round(a * fps)), int(round(b * fps))
    i1 = min(i1, len(P) - 1)
    # resample to 60 fps
    t = np.arange(0.0, (i1 - i0) / fps + 1e-9, 1.0 / FPS)
    fi = i0 + t * fps
    lo = np.floor(fi).astype(int)
    hi = np.minimum(lo + 1, len(P) - 1)
    w = (fi - lo)[:, None, None]
    C = P[lo] * (1.0 - w) + P[hi] * w
    # facing
    if o.get("face", "avg") == "avg":
        f = np.mean([facing(c) for c in C], 0)
        f /= np.linalg.norm(f)
    else:
        f = facing(C[0])
    C = turn_to_x(C, f)
    # leg length -> scale
    leg = (np.linalg.norm(C[:, I["r_hip"]] - C[:, I["r_knee"]], axis=1) +
           np.linalg.norm(C[:, I["r_knee"]] - C[:, I["r_ankle"]], axis=1)).mean()
    scale = LEG / leg
    root = o.get("root", "lock")
    hips = C[:, I["hips"]].copy()
    if root == "keep":
        C = C - np.array([hips[0, 0], 0.0, hips[0, 2]])
    else:
        C = C - np.stack([hips[:, 0], np.zeros(len(C)), hips[:, 2]], 1)[:, None, :]
    if o.get("mirror"):
        C = mirror(C)
    if o.get("loop"):
        # spread the seam error over the clip, relative to the hips
        rel = C - C[:, I["hips"]][:, None, :]
        err = rel[0] - rel[-1]
        k = np.linspace(0.0, 1.0, len(C))[:, None, None]
        rel = rel + err[None] * k
        hy = C[:, I["hips"], 1]
        hy = hy + (hy[0] - hy[-1]) * k[:, 0, 0]
        C = rel + np.stack([C[:, I["hips"], 0], hy, C[:, I["hips"], 2]], 1)[:, None, :]
        C = C[:-1]  # the last frame equals the first
    R = retarget(C, scale)
    # floor
    sole = np.minimum(R[:, [I["l_ankle"], I["r_ankle"]], 1].min(1) - ANKLE_H,
                      R[:, [I["l_toe"], I["r_toe"]], 1].min(1) - TOE_H)
    if root == "air":
        # pin the hips at the take's mean height above the floor (the body turns about them)
        h0 = R[:, I["hips"], 1].mean() - np.percentile(sole, 10)
        R[:, :, 1] += (h0 - R[:, I["hips"], 1])[:, None]
    else:
        R[:, :, 1] -= np.percentile(sole, 5 if root == "keep" else 15)
    for a in o.get("arms", ()):
        R = key_arm(R, ARM_KEYS[a])
    if o.get("reverse"):
        R = R[::-1].copy()
    info = {"frames": len(R), "fps": FPS, "loop": bool(o.get("loop", False)), "src": src}
    eff = o.get("hit")
    if eff:
        reach = np.max([R[:, I[e], 0] - R[:, I["hips"], 0] for e in eff], 0)
        info["hit"] = round(float(np.argmax(reach)) / FPS, 3)
        info["reach"] = round(float(reach.max()), 3)
    info["hips_y"] = round(float(R[0, I["hips"], 1]), 3)
    return R.astype(np.float32), info


def build_all(bdir):
    os.makedirs(OUT, exist_ok=True)
    blob = []
    index = {"joints": bvh.NAMES, "rig": [[a, b, ln] for a, b, ln in RIG], "clips": {}}
    off = 0
    for name, spec in CLIPS.items():
        if not os.path.exists(os.path.join(bdir, spec[0] + ".bvh")):
            print("skip (no take)", name, spec[0])
            continue
        R, info = build(name, spec, bdir)
        info["offset"] = off
        off += len(R)
        blob.append(R.reshape(-1))
        index["clips"][name] = info
        print("%-12s %4d frames  %s" % (name, len(R), {k: v for k, v in info.items() if k not in ("frames", "offset", "fps")}))
    for name, (R, info) in ninja_keys.build_all().items():
        info["offset"] = off
        off += len(R)
        blob.append(R.reshape(-1))
        index["clips"][name] = info
        print("%-12s %4d frames  %s" % (name, len(R), {k: v for k, v in info.items() if k not in ("frames", "offset", "fps")}))
    data = np.concatenate(blob).astype("<f4")
    data.tofile(os.path.join(OUT, "clips.bin"))
    with open(os.path.join(OUT, "clips.json"), "w") as f:
        json.dump(index, f, indent=1)
    print("wrote", off, "frames,", data.nbytes // 1024, "KiB")


def probe(bdir, src, a=0.0, b=None):
    P, fps = take(src, bdir)
    i1 = len(P) if b is None else int(b * fps)
    f = facing(P[int(a * fps)])
    C = turn_to_x(P, f)
    leg = np.linalg.norm(C[:, I["r_hip"]] - C[:, I["r_knee"]], axis=1).mean() * 2
    print(" t     rwri  lwri  rank  lank  rankY lankY hipsY  (forward reach from hips, in legs)")
    for i in range(int(a * fps), i1, int(fps * 0.05)):
        c = C[i]
        h = c[I["hips"]]
        r = lambda j: (c[I[j], 0] - h[0]) / leg
        y = lambda j: (c[I[j], 1] - c[:, 1].min()) / leg
        print("%5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f %5.2f" % (i / fps, r("r_wrist"), r("l_wrist"), r("r_ankle"), r("l_ankle"), y("r_ankle"), y("l_ankle"), y("hips")))


def sheet(bdir, out, names=None):
    from PIL import Image, ImageDraw
    names = names or list(CLIPS.keys())
    rows = []
    keyed = ninja_keys.build_all() if any(n.startswith("n_") for n in names) else {}
    for n in names:
        R, info = keyed[n] if n in keyed else build(n, CLIPS[n], bdir)
        step = max(1, len(R) // 14)
        rows.append((n, info, R[::step][:16]))
    W, H = 100, 120
    img = Image.new("RGB", (16 * W + 90, len(rows) * H), (245, 240, 230))
    d = ImageDraw.Draw(img)
    for r, (n, info, F) in enumerate(rows):
        d.text((4, r * H + 4), n, fill=(0, 0, 0))
        if "hit" in info:
            d.text((4, r * H + 18), "hit %.2f" % info["hit"], fill=(160, 0, 0))
        for k, q in enumerate(F):
            ox, oy, s = 90 + k * W + W * 0.5, r * H + H - 10, 52.0
            d.line([(ox - 40, oy), (ox + 40, oy)], fill=(180, 170, 150))
            for a, b, _ in RIG:
                pa, pb = q[I[a]], q[I[b]]
                col = (230, 60, 50) if (a.startswith("l_") or b.startswith("l_")) else (30, 30, 30)
                d.line([(ox + pa[0] * s, oy - pa[1] * s), (ox + pb[0] * s, oy - pb[1] * s)], fill=col, width=2)
            if n.startswith("n_"):
                w, h = q[I["r_wrist"]], q[I["r_hand"]]
                dv = (h - w) / max(np.linalg.norm(h - w), 1e-6)
                tip = h + dv * 0.95
                d.line([(ox + h[0] * s, oy - h[1] * s), (ox + tip[0] * s, oy - tip[1] * s)], fill=(60, 110, 220), width=2)
            hd = (q[I["head"]] + q[I["head_top"]]) * 0.5
            d.ellipse([ox + hd[0] * s - 7, oy - hd[1] * s - 7, ox + hd[0] * s + 7, oy - hd[1] * s + 7], outline=(0, 0, 0), width=2)
    img.save(out)


if __name__ == "__main__":
    bdir = sys.argv[1]
    cmd = sys.argv[2] if len(sys.argv) > 2 else "build"
    if cmd == "probe":
        probe(bdir, sys.argv[3], *(float(v) for v in sys.argv[4:6]))
    elif cmd == "sheet":
        sheet(bdir, sys.argv[3], sys.argv[4:] or None)
    else:
        build_all(bdir)
