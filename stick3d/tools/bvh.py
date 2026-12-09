"""Minimal BVH reader with forward kinematics (numpy), for the CMU motion capture database.

Reads the hierarchy and motion, and returns world positions of the joints the game uses,
in metres, Y up, for every frame.
"""
import numpy as np

# game joint name -> (bvh joint, use end site?)
JOINTS = [
    ("hips", "Hips", False), ("spine", "Spine", False), ("chest", "Neck", False),
    ("neck", "Neck1", False), ("head", "Head", False), ("head_top", "Head", True),
    ("l_shoulder", "LeftArm", False), ("l_elbow", "LeftForeArm", False), ("l_wrist", "LeftHand", False), ("l_hand", "LeftHandIndex1", False),
    ("r_shoulder", "RightArm", False), ("r_elbow", "RightForeArm", False), ("r_wrist", "RightHand", False), ("r_hand", "RightHandIndex1", False),
    ("l_hip", "LeftUpLeg", False), ("l_knee", "LeftLeg", False), ("l_ankle", "LeftFoot", False), ("l_toe", "LeftToeBase", False),
    ("r_hip", "RightUpLeg", False), ("r_knee", "RightLeg", False), ("r_ankle", "RightFoot", False), ("r_toe", "RightToeBase", False),
]
NAMES = [j[0] for j in JOINTS]
IDX = {n: i for i, n in enumerate(NAMES)}
# limbs drawn between joints
BONES = [("hips", "spine"), ("spine", "chest"), ("chest", "neck"), ("neck", "head"),
         ("chest", "l_shoulder"), ("l_shoulder", "l_elbow"), ("l_elbow", "l_wrist"), ("l_wrist", "l_hand"),
         ("chest", "r_shoulder"), ("r_shoulder", "r_elbow"), ("r_elbow", "r_wrist"), ("r_wrist", "r_hand"),
         ("hips", "l_hip"), ("l_hip", "l_knee"), ("l_knee", "l_ankle"), ("l_ankle", "l_toe"),
         ("hips", "r_hip"), ("r_hip", "r_knee"), ("r_knee", "r_ankle"), ("r_ankle", "r_toe")]

UNIT = 0.0254 * 2.2  # rough: CMU bvh units to metres (rescaled later anyway)


def _rot(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    if axis == "X":
        return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    if axis == "Y":
        return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def _rot_batch(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    n = len(a)
    m = np.zeros((n, 3, 3))
    if axis == "X":
        m[:, 0, 0] = 1; m[:, 1, 1] = c; m[:, 1, 2] = -s; m[:, 2, 1] = s; m[:, 2, 2] = c
    elif axis == "Y":
        m[:, 1, 1] = 1; m[:, 0, 0] = c; m[:, 0, 2] = s; m[:, 2, 0] = -s; m[:, 2, 2] = c
    else:
        m[:, 2, 2] = 1; m[:, 0, 0] = c; m[:, 0, 1] = -s; m[:, 1, 0] = s; m[:, 1, 1] = c
    return m


class BVH:
    def __init__(self, path):
        self.joints = []  # dicts: name, parent, offset, channels, end
        txt = open(path).read().split("MOTION")
        self._parse_hier(txt[0])
        lines = txt[1].strip().splitlines()
        self.frames = int(lines[0].split(":")[1])
        self.dt = float(lines[1].split(":")[1])
        self.data = np.array([[float(v) for v in l.split()] for l in lines[2:2 + self.frames]])

    def _parse_hier(self, h):
        toks = h.split()
        stack = []
        i = 0
        cur = None
        while i < len(toks):
            t = toks[i]
            if t in ("ROOT", "JOINT"):
                cur = {"name": toks[i + 1], "parent": stack[-1] if stack else -1, "offset": None, "channels": [], "end": None}
                self.joints.append(cur)
                i += 2
            elif t == "End":
                # End Site { OFFSET x y z }
                j = len(self.joints) - 1 if cur is None else self.joints.index(cur)
                off = np.array([float(toks[i + 4]), float(toks[i + 5]), float(toks[i + 6])])
                self.joints[stack[-1]]["end"] = off
                i += 8
                continue
            elif t == "{":
                stack.append(len(self.joints) - 1)
                i += 1
            elif t == "}":
                stack.pop()
                i += 1
            elif t == "OFFSET":
                self.joints[stack[-1]]["offset"] = np.array([float(toks[i + 1]), float(toks[i + 2]), float(toks[i + 3])])
                i += 4
            elif t == "CHANNELS":
                n = int(toks[i + 1])
                self.joints[stack[-1]]["channels"] = toks[i + 2:i + 2 + n]
                i += 2 + n
            else:
                i += 1

    def positions(self, step=1):
        """World positions [frames, len(JOINTS), 3] in metres."""
        data = self.data[::step]
        n = len(data)
        col = 0
        world_r = []
        world_p = []
        for j in self.joints:
            ch = j["channels"]
            vals = data[:, col:col + len(ch)]
            col += len(ch)
            pos = np.tile(j["offset"], (n, 1))
            rot = np.tile(np.eye(3), (n, 1, 1))
            for k, c in enumerate(ch):
                if c.endswith("position"):
                    pos[:, "XYZ".index(c[0])] = vals[:, k] if j["parent"] == -1 else pos[:, "XYZ".index(c[0])]
                else:
                    rot = rot @ _rot_batch(c[0], vals[:, k])
            if j["parent"] == -1:
                wr, wp = rot, pos
            else:
                pr, pp = world_r[j["parent"]], world_p[j["parent"]]
                wp = pp + np.einsum("nij,nj->ni", pr, pos)
                wr = pr @ rot
            world_r.append(wr)
            world_p.append(wp)
        names = [j["name"] for j in self.joints]
        out = np.zeros((n, len(JOINTS), 3))
        for k, (gn, bn, end) in enumerate(JOINTS):
            ji = names.index(bn)
            if end:
                out[:, k] = world_p[ji] + np.einsum("nij,j->ni", world_r[ji], self.joints[ji]["end"])
            else:
                out[:, k] = world_p[ji]
        return out * UNIT
