"""Hand-keyed animation for the hero: a low, quick, sword-first ninja.

Motion capture gives real people; the hero wants poses drawn like a side-scroller's: a deep
crouch, the blade held back, the body thrown into every cut. Each clip here is a few key
poses, eased through a Catmull-Rom curve and posed on the game's stick body (the same 22
joints, bone lengths and space as the mocap clips: x forward, y up, z the body's right side,
which faces the camera).

A pose is a dict of named numbers (angles in degrees), all optional:
    hx, hy        hips position (rig units; standing straight puts the hips near 0.97)
    lean, chest   spine tilt forward from upright, and the chest's extra tilt
    head          head tilt from the chest's line (negative looks up)
    roll          the whole body turned about the hips (forward somersault is positive)
    yaw           the whole body turned about the vertical (a spin)
    twist         shoulders turned about the spine (positive brings the sword shoulder forward)
    rh / lh       hand targets (x, y, z) from the shoulder, in the chest's frame (IK, elbow
                  towards rpole / lpole)
    rb            the sword's angle in the side view (0 forward, 90 up, 180 back), rbz its tilt
                  towards the camera
    lf / rf       ankle targets (x, y, z) on the ground frame (y = 0 is the sole), IK with the
                  knee forward; or lt/lk, rt/rk: thigh angle from straight down (forward +)
                  and knee bend
    ltoe / rtoe   foot angle from flat (toe down is negative)
"""
import math

import numpy as np

FPS = 60.0
J = ['hips', 'spine', 'chest', 'neck', 'head', 'head_top', 'l_shoulder', 'l_elbow', 'l_wrist', 'l_hand',
     'r_shoulder', 'r_elbow', 'r_wrist', 'r_hand', 'l_hip', 'l_knee', 'l_ankle', 'l_toe', 'r_hip', 'r_knee',
     'r_ankle', 'r_toe']
I = {n: i for i, n in enumerate(J)}
UA, FA, HAND = 0.29, 0.25, 0.07
TH, SH, FOOT = 0.44, 0.44, 0.14
ANKLE_H = 0.07

BASE = dict(hx=0.0, hy=0.64, lean=30.0, chest=8.0, head=-30.0, roll=0.0, yaw=0.0, twist=-12.0,
            rh=(-0.20, -0.44, 0.10), rb=168.0, rbz=0.0, lh=(0.32, -0.10, -0.04),
            lf=(0.38, ANKLE_H, -0.14), rf=(-0.36, ANKLE_H, 0.14), ltoe=0.0, rtoe=-10.0,
            rpole=(-0.3, -0.5, 1.0), lpole=(-0.3, -0.6, -1.0))


def _rz(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    # turns +y towards +x for a positive angle (a forward tilt)
    return np.array([[c, s, 0.0], [-s, c, 0.0], [0.0, 0.0, 1.0]])


def _ry(deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c]])


def _ik(a, target, l1, l2, pole):
    d = target - a
    n = np.linalg.norm(d)
    reach = l1 + l2 - 1e-3
    if n > reach:
        d *= reach / n
        n = reach
    n = max(n, 1e-4)
    u = d / n
    ca = np.clip((l1 * l1 + n * n - l2 * l2) / (2 * l1 * n), -1.0, 1.0)
    p = np.asarray(pole, float)
    p = p - np.dot(p, u) * u
    pn = np.linalg.norm(p)
    p = p / pn if pn > 1e-6 else np.array([0.0, 0.0, 1.0])
    mid = a + u * l1 * ca + p * l1 * math.sqrt(1.0 - ca * ca)
    return mid, a + d


def pose(q):
    """Joint positions (22 x 3) of one pose."""
    P = np.zeros((22, 3))
    H = np.array([q['hx'], q['hy'], 0.0])
    body = _ry(q['yaw']) @ _rz(q['roll'])
    tor = _rz(q['lean'])
    up = np.array([0.0, 1.0, 0.0])
    P[I['hips']] = H
    P[I['spine']] = H + body @ tor @ up * 0.20
    ch = body @ _rz(q['lean'] + q['chest'])
    P[I['chest']] = P[I['spine']] + ch @ up * 0.22
    P[I['neck']] = P[I['chest']] + ch @ up * 0.08
    P[I['head']] = P[I['neck']] + ch @ up * 0.07
    hd = body @ _rz(q['lean'] + q['chest'] + q['head'])
    P[I['head_top']] = P[I['head']] + hd @ up * 0.26
    tw = ch @ _ry(-q['twist'])
    for side, sz in (('r', 1.0), ('l', -1.0)):
        sh = P[I['chest']] + tw @ np.array([0.0, -0.03, 0.17 * sz])
        tgt = sh + tw @ np.asarray(q[side + 'h'], float)
        el, wr = _ik(sh, tgt, UA, FA, tw @ np.asarray(q[side + 'pole'], float))
        if side == 'r':
            b = math.radians(q['rb'])
            bz = math.radians(q['rbz'])
            hdir = body @ np.array([math.cos(b) * math.cos(bz), math.sin(b) * math.cos(bz), math.sin(bz)])
        else:
            hdir = (wr - el) / max(np.linalg.norm(wr - el), 1e-6)
        P[I[side + '_shoulder']] = sh
        P[I[side + '_elbow']] = el
        P[I[side + '_wrist']] = wr
        P[I[side + '_hand']] = wr + hdir * HAND
    for side, sz in (('r', 1.0), ('l', -1.0)):
        hip = H + body @ np.array([0.0, -0.02, 0.11 * sz])
        if (side + 't') in q:
            t = q[side + 't']
            k = q[side + 'k']
            th = body @ np.array([math.sin(math.radians(t)), -math.cos(math.radians(t)), 0.0])
            kn = hip + th * TH
            sa = t - k
            shv = body @ np.array([math.sin(math.radians(sa)), -math.cos(math.radians(sa)), 0.0])
            an = kn + shv * SH
            toe_a = sa + 90.0 + q[side + 'toe']
        else:
            f = np.asarray(q[side + 'f'], float)
            kn, an = _ik(hip, f, TH, SH, body @ np.array([1.0, 0.0, 0.25 * sz]))
            toe_a = 90.0 + q[side + 'toe'] + q['roll']
        P[I[side + '_hip']] = hip
        P[I[side + '_knee']] = kn
        P[I[side + '_ankle']] = an
        td = body @ np.array([math.sin(math.radians(toe_a)), -math.cos(math.radians(toe_a)), 0.0]) \
            if (side + 't') in q else np.array([math.sin(math.radians(toe_a)), -math.cos(math.radians(toe_a)), 0.0])
        P[I[side + '_toe']] = an + td * FOOT
    return P


def _val(v):
    return np.asarray(v, float) if isinstance(v, (tuple, list, np.ndarray)) else float(v)


def _cr(p0, p1, p2, p3, u):
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u +
                  (-p0 + 3 * p1 - 3 * p2 + p3) * u * u * u)


def keyed(keys, length, loop=False):
    """keys: [(t, pose)], filled forward from BASE; returns frames x 22 x 3."""
    full = []
    cur = dict(BASE)
    for t, k in keys:
        cur = dict(cur)
        # leg angles and targets are exclusive: an angle given drops the target and back
        for s in 'lr':
            if (s + 't') in k:
                cur.pop(s + 'f', None)
            if (s + 'f') in k:
                cur.pop(s + 't', None)
                cur.pop(s + 'k', None)
        cur.update(k)
        full.append((t, cur))
    names = set()
    for _, q in full:
        names |= set(q.keys())
    n = int(round(length * FPS)) + (0 if loop else 1)
    out = np.zeros((n, 22, 3))
    ts = [t for t, _ in full]
    for f in range(n):
        t = f / FPS
        q = {}
        if loop:
            tt = t % length
            ext = [(ts[-1] - length, full[-1][1])] + full + [(ts[0] + length, full[0][1]), (ts[1 % len(ts)] + length, full[1 % len(full)][1])]
        else:
            tt = t
            ext = [full[0]] + full + [full[-1], full[-1]]
            ext = [(ts[0] - 1.0, full[0][1])] + full + [(ts[-1] + 1.0, full[-1][1]), (ts[-1] + 2.0, full[-1][1])]
        i = 1
        while i < len(ext) - 2 and ext[i + 1][0] <= tt:
            i += 1
        t1, t2 = ext[i][0], ext[i + 1][0]
        u = 0.0 if t2 <= t1 else min(max((tt - t1) / (t2 - t1), 0.0), 1.0)
        a, b, c, d = ext[i - 1][1], ext[i][1], ext[i + 1][1], ext[i + 2][1]
        for nm in names:
            if nm in b and nm in c:
                p0 = _val(a.get(nm, b[nm]))
                p3 = _val(d.get(nm, c[nm]))
                q[nm] = _cr(p0, _val(b[nm]), _val(c[nm]), p3, u)
            elif nm in (c if u > 0.5 else b):
                q[nm] = _val((c if u > 0.5 else b)[nm])
        out[f] = pose(q)
    return out


# ---------------------------------------------------------------- cycles

def run_cycle(length, lean=44.0, stride=1.0, hy=0.86, bob=0.045, arms_back=True):
    """A full running cycle (left foot down at t=0), legs from phase curves."""
    n = int(round(length * FPS))
    out = np.zeros((n, 22, 3))
    for f in range(n):
        ph = f / n * 2 * math.pi
        q = dict(BASE)
        q.pop('lf')
        q.pop('rf')
        q.update(hx=0.0, hy=hy - bob * math.cos(2 * ph), lean=lean + 3 * math.cos(2 * ph), chest=4.0,
                 head=-lean * 0.8, twist=-6.0 * math.sin(ph))
        for s, off in (('l', 0.0), ('r', math.pi)):
            p = ph + off
            swing = max(0.0, math.cos(p))
            stance = max(0.0, -math.cos(p))
            q[s + 't'] = 12.0 + 52.0 * stride * math.sin(p) + 8.0 * swing
            q[s + 'k'] = 14.0 + 110.0 * stride * swing ** 1.4 + 38.0 * stance ** 2
            q[s + 'toe'] = -35.0 * swing + 10.0 * stance
        sw = math.sin(ph)
        if arms_back:
            q['rh'] = (-0.40 + 0.04 * sw, -0.26 + 0.03 * math.cos(2 * ph), 0.12)
            q['lh'] = (-0.38 - 0.04 * sw, -0.30 + 0.03 * math.cos(2 * ph), -0.12)
            q['rb'] = 186.0 + 4.0 * sw
        else:
            q['rh'] = (-0.05 - 0.22 * sw, -0.40, 0.10)
            q['lh'] = (0.02 + 0.22 * sw, -0.36, -0.10)
            q['rb'] = 200.0 - 10 * sw
        q['rpole'] = (-0.2, -0.3, 1.0)
        q['lpole'] = (-0.2, -0.3, -1.0)
        out[f] = pose(q)
    return out


def _ground(R, mode):
    """Drop the clip onto the floor: 'frame' every frame, 'clip' by the clip's low point."""
    sole = np.minimum(R[:, [I['l_ankle'], I['r_ankle']], 1].min(1) - ANKLE_H,
                      R[:, [I['l_toe'], I['r_toe']], 1].min(1) - 0.025)
    if mode == 'frame':
        R[:, :, 1] -= sole[:, None]
    elif mode == 'clip':
        R[:, :, 1] -= np.percentile(sole, 8)
    return R


# ---------------------------------------------------------------- the clips

def _idle():
    k = [
        (0.0, dict()),
        (0.8, dict(hy=0.62, lean=33.0, chest=10.0, head=-33.0, rh=(-0.21, -0.46, 0.10), rb=164.0,
                   lh=(0.33, -0.13, -0.04))),
    ]
    return keyed(k, 1.6, loop=True), dict(loop=True, ground='frame')


def _guard_fwd():
    # the same stance, the blade brought forward low (after a cut, in the duel's face-off)
    return keyed([(0.0, dict(rh=(0.30, -0.25, 0.02), rb=-25.0, twist=10.0))], 0.5, loop=True), dict(loop=True, ground='frame')


def _land():
    k = [
        (0.0, dict(hy=0.58, lean=38.0, chest=10.0, head=-30.0, rh=(-0.32, -0.36, 0.14), rb=180.0,
                   lh=(0.18, -0.42, -0.10), lf=(0.34, ANKLE_H, -0.14), rf=(-0.34, ANKLE_H, 0.14))),
        (0.12, dict(hy=0.62)),
        (0.32, dict(BASE)),
    ]
    return keyed(k, 0.32), dict(ground='frame')


def _dash():
    k = [(0.0, dict(hy=0.66, lean=58.0, chest=6.0, head=-48.0, twist=-15.0, rh=(-0.46, -0.10, 0.12), rb=182.0,
                    lh=(-0.42, -0.16, -0.12), lt=55.0, lk=70.0, rt=-40.0, rk=30.0, ltoe=-10.0, rtoe=-40.0))]
    return keyed(k, 0.3, loop=True), dict(loop=True, ground='none')


def _air():
    # 0 = rising fast, 0.5 = the top, 1 = falling fast (the game drives it by vertical speed)
    rise = dict(hy=0.92, lean=14.0, chest=4.0, head=-16.0, twist=-10.0, rh=(-0.36, -0.30, 0.12), rb=196.0,
                lh=(-0.30, -0.34, -0.12), lt=68.0, lk=105.0, rt=-22.0, rk=62.0, ltoe=-20.0, rtoe=-45.0)
    top = dict(hy=0.95, lean=20.0, head=-22.0, rh=(-0.30, -0.22, 0.14), rb=176.0, lh=(0.10, -0.10, -0.10),
               lt=62.0, lk=118.0, rt=40.0, rk=112.0, ltoe=-25.0, rtoe=-25.0)
    fall = dict(hy=0.98, lean=8.0, chest=0.0, head=-14.0, rh=(-0.20, 0.06, 0.16), rb=150.0, lh=(0.18, 0.04, -0.14),
                lt=24.0, lk=42.0, rt=-8.0, rk=55.0, ltoe=-15.0, rtoe=-30.0)
    return keyed([(0.0, rise), (0.5, top), (1.0, fall)], 1.0), dict(ground='none')


def _flip(back=False):
    tuck = dict(hy=0.95, lean=30.0, chest=10.0, head=-5.0, rh=(-0.10, -0.30, 0.14), rb=200.0,
                lh=(0.18, -0.30, -0.12), lt=100.0, lk=135.0, rt=92.0, rk=140.0, ltoe=-30.0, rtoe=-30.0)
    sgn = -1.0 if back else 1.0
    k = [
        (0.0, dict(tuck, roll=0.0, lt=60.0, lk=90.0, rt=20.0, rk=70.0)),
        (0.12, dict(tuck, roll=sgn * 90.0)),
        (0.26, dict(tuck, roll=sgn * 210.0)),
        (0.38, dict(tuck, roll=sgn * 315.0, lt=50.0, lk=70.0, rt=20.0, rk=60.0)),
        (0.5, dict(tuck, roll=sgn * 360.0, lean=10.0, lt=24.0, lk=40.0, rt=-6.0, rk=50.0)),
    ]
    return keyed(k, 0.5), dict(ground='none')


def _slash1():
    # the opening cut: blade drawn back over the shoulder, thrown flat through the target
    k = [
        (0.0, dict()),
        (0.08, dict(hx=-0.04, hy=0.72, lean=18.0, twist=-40.0, rh=(-0.28, 0.08, 0.20), rb=140.0, rbz=10.0,
                    lh=(0.36, -0.05, -0.06))),
        (0.16, dict(hx=0.14, hy=0.58, lean=42.0, chest=6.0, head=-44.0, twist=34.0, rh=(0.52, 0.04, -0.02), rb=4.0,
                    rbz=-15.0, lh=(-0.30, -0.30, -0.10), lf=(0.66, ANKLE_H, -0.14), rf=(-0.36, ANKLE_H, 0.14),
                    rtoe=-30.0)),
        (0.24, dict(hx=0.16, lean=46.0, twist=48.0, rh=(0.34, -0.10, -0.30), rb=-28.0, rbz=-45.0)),
        (0.40, dict(hx=0.08, lean=38.0, twist=30.0, rh=(0.26, -0.26, -0.10), rb=-30.0, rbz=-10.0)),
        (0.62, dict(BASE)),
    ]
    return keyed(k, 0.62), dict(ground='frame', hit=0.16)


def _slash2():
    # the answer: from low across the body up through the chin
    k = [
        (0.0, dict(hx=0.10, hy=0.68, lean=28.0, twist=40.0, rh=(0.30, -0.24, -0.22), rb=-30.0, rbz=-30.0,
                   lh=(-0.2, -0.36, -0.1), lf=(0.50, ANKLE_H, -0.13), rf=(-0.26, ANKLE_H, 0.13))),
        (0.07, dict(hy=0.64, lean=32.0, twist=20.0, rh=(0.22, -0.46, -0.10), rb=-70.0, rbz=0.0)),
        (0.14, dict(hx=0.14, hy=0.80, lean=10.0, chest=-4.0, head=-10.0, twist=-10.0, rh=(0.42, 0.22, 0.04), rb=62.0,
                    lh=(-0.30, -0.30, -0.12), lf=(0.48, ANKLE_H, -0.13), rf=(-0.36, ANKLE_H + 0.06, 0.13), rtoe=-35.0)),
        (0.24, dict(hy=0.82, lean=4.0, twist=-20.0, rh=(0.12, 0.46, 0.06), rb=110.0)),
        (0.42, dict(hy=0.76, lean=16.0, twist=-15.0, rh=(-0.10, 0.30, 0.12), rb=150.0, rtoe=0.0,
                    rf=(-0.30, ANKLE_H, 0.13))),
        (0.62, dict(BASE)),
    ]
    return keyed(k, 0.62), dict(ground='frame', hit=0.14)


def _slash3():
    # the finisher: a short leap, the blade high over the head, brought down into a deep crouch
    k = [
        (0.0, dict(hy=0.80, lean=6.0, twist=-15.0, rh=(-0.10, 0.30, 0.12), rb=140.0)),
        (0.10, dict(hy=0.98, lean=-6.0, chest=-6.0, head=-8.0, twist=-25.0, rh=(-0.12, 0.50, 0.10), rb=120.0,
                    lh=(-0.05, 0.45, -0.08), lf=(0.30, ANKLE_H + 0.10, -0.13), rf=(-0.22, ANKLE_H + 0.06, 0.13),
                    ltoe=-30.0, rtoe=-40.0)),
        (0.22, dict(hy=0.98, lean=10.0, twist=0.0, rh=(0.12, 0.46, 0.04), rb=80.0, lh=(0.05, 0.42, -0.06))),
        (0.30, dict(hx=0.16, hy=0.58, lean=46.0, chest=8.0, head=-40.0, twist=20.0, rh=(0.48, -0.20, 0.0), rb=-22.0,
                    lh=(0.40, -0.22, -0.05), lf=(0.62, ANKLE_H, -0.14), rf=(-0.34, ANKLE_H, 0.14), ltoe=0.0, rtoe=-30.0)),
        (0.40, dict(hy=0.56, rh=(0.40, -0.40, 0.0), rb=-40.0)),
        (0.62, dict(hy=0.62, lean=36.0, rh=(0.30, -0.42, 0.04), rb=-35.0)),
        (0.85, dict(BASE)),
    ]
    return keyed(k, 0.85), dict(ground='frame', hit=0.30)


def _air_slash():
    tuck = dict(hy=0.94, lean=24.0, chest=6.0, head=-22.0, lt=70.0, lk=110.0, rt=30.0, rk=100.0,
                ltoe=-25.0, rtoe=-30.0, lh=(0.1, -0.2, -0.1))
    k = [
        (0.0, dict(tuck, twist=-35.0, rh=(-0.22, 0.30, 0.18), rb=130.0, rbz=10.0)),
        (0.08, dict(tuck, roll=12.0, twist=30.0, rh=(0.50, 0.0, -0.02), rb=-8.0, rbz=-15.0, lh=(-0.25, -0.3, -0.1))),
        (0.18, dict(tuck, roll=20.0, twist=42.0, rh=(0.30, -0.30, -0.24), rb=-50.0, rbz=-35.0)),
        (0.36, dict(tuck, roll=0.0, twist=10.0, rh=(-0.20, -0.25, 0.12), rb=190.0, rbz=0.0)),
    ]
    return keyed(k, 0.36), dict(ground='none', hit=0.08)


def _up_slash():
    k = [
        (0.0, dict(hy=0.66, lean=30.0, twist=20.0, rh=(0.26, -0.44, -0.06), rb=-60.0)),
        (0.08, dict(hy=0.84, lean=6.0, chest=-6.0, head=-30.0, twist=0.0, rh=(0.24, 0.30, 0.02), rb=80.0,
                    lh=(-0.25, -0.3, -0.1))),
        (0.18, dict(hy=0.86, lean=0.0, head=-34.0, rh=(0.04, 0.50, 0.04), rb=95.0)),
        (0.36, dict(hy=0.80, lean=12.0, head=-20.0, rh=(-0.12, 0.34, 0.1), rb=140.0)),
        (0.50, dict(BASE)),
    ]
    return keyed(k, 0.5), dict(ground='frame', hit=0.12)


def _pogo():
    k = [
        (0.0, dict(hy=0.98, lean=10.0, head=-8.0, twist=0.0, rh=(0.10, 0.20, 0.06), rb=60.0,
                   lt=60.0, lk=100.0, rt=40.0, rk=110.0, ltoe=-20.0, rtoe=-25.0)),
        (0.06, dict(hy=1.0, lean=24.0, head=-50.0, rh=(0.16, -0.40, 0.02), rb=-88.0, lh=(0.18, -0.36, -0.06),
                    lt=78.0, lk=130.0, rt=58.0, rk=135.0)),
        (0.4, dict(hy=1.0, rh=(0.15, -0.42, 0.02), rb=-90.0)),
    ]
    return keyed(k, 0.4), dict(ground='none', hit=0.06)


def _palm():
    k = [
        (0.0, dict()),
        (0.12, dict(hy=0.70, lean=12.0, twist=-40.0, lh=(-0.10, -0.05, -0.12), rh=(-0.34, -0.30, 0.12), rb=190.0)),
        (0.2, dict(hx=0.12, hy=0.68, lean=26.0, twist=-55.0, lh=(0.52, 0.04, 0.02), lpole=(-0.5, -1.0, -0.3),
                   lf=(0.58, ANKLE_H, -0.13), rf=(-0.30, ANKLE_H, 0.13))),
        (0.45, dict(lh=(0.48, 0.02, 0.0))),
        (0.62, dict(BASE)),
    ]
    return keyed(k, 0.62), dict(ground='frame', hit=0.2)


def _hurt():
    k = [
        (0.0, dict(hx=-0.05, hy=0.80, lean=-18.0, chest=-10.0, head=20.0, twist=20.0, rh=(-0.10, 0.02, 0.30), rb=150.0,
                   lh=(0.15, 0.10, -0.30), lf=(0.30, ANKLE_H, -0.13), rf=(-0.36, ANKLE_H, 0.13))),
        (0.3, dict(hy=0.76, lean=2.0, chest=0.0, head=0.0)),
    ]
    return keyed(k, 0.3), dict(ground='frame')


def _wall():
    k = [(0.0, dict(hy=0.92, lean=-6.0, head=-10.0, twist=-20.0, rh=(-0.30, -0.10, 0.14), rb=200.0,
                    lh=(0.20, 0.28, -0.04), lt=70.0, lk=100.0, rt=10.0, rk=40.0, ltoe=0.0, rtoe=-20.0))]
    return keyed(k, 0.4, loop=True), dict(loop=True, ground='none')


def _skid():
    k = [(0.0, dict(hx=-0.08, hy=0.66, lean=-8.0, chest=8.0, head=-6.0, twist=-25.0, rh=(-0.40, -0.10, 0.14), rb=176.0,
                    lh=(0.30, 0.02, -0.06), lf=(0.48, ANKLE_H, -0.13), rf=(-0.12, ANKLE_H, 0.13), ltoe=20.0))]
    return keyed(k, 0.3, loop=True), dict(loop=True, ground='frame')


def build_all():
    clips = {
        'n_idle': _idle(),
        'n_guard': _guard_fwd(),
        'n_run': (run_cycle(0.50), dict(loop=True, ground='clip')),
        'n_walk': (run_cycle(0.80, lean=24.0, stride=0.55, hy=0.80, bob=0.02, arms_back=False), dict(loop=True, ground='clip')),
        'n_land': _land(),
        'n_dash': _dash(),
        'n_air': _air(),
        'n_flip': _flip(False),
        'n_flip_b': _flip(True),
        'n_slash1': _slash1(),
        'n_slash2': _slash2(),
        'n_slash3': _slash3(),
        'n_air_slash': _air_slash(),
        'n_up_slash': _up_slash(),
        'n_pogo': _pogo(),
        'n_palm': _palm(),
        'n_hurt': _hurt(),
        'n_wall': _wall(),
        'n_skid': _skid(),
    }
    out = {}
    for name, (R, o) in clips.items():
        R = _ground(R.copy(), o.get('ground', 'frame'))
        if o.get('loop') and len(R) > 1 and np.allclose(R[0], R[-1], atol=1e-4):
            R = R[:-1]
        info = {'frames': len(R), 'fps': FPS, 'loop': bool(o.get('loop', False)), 'src': 'keyed'}
        if 'hit' in o:
            info['hit'] = o['hit']
            info['reach'] = round(float(R[int(o['hit'] * FPS), I['r_hand'], 0] - R[int(o['hit'] * FPS), 0, 0]), 3)
        info['hips_y'] = round(float(R[0, 0, 1]), 3)
        out[name] = (R.astype(np.float32), info)
    return out
