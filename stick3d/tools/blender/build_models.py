"""Builds the game's 3D models in Blender, from code, and exports them as glTF.

    blender -b -P tools/blender/build_models.py -- OUT_DIR [PREVIEW_DIR]

Everything here is original: shapes are made from lathed profiles, boxes and bevels.
Materials carry names the game recognises and recolours at run time:
  body, head, accent, eye, metal  (characters: tinted per fighter)
  wood, wood_dark, stone, roof, paper, gold, red_lacquer  (scenery)

Axes: Blender Z is up (Godot Y), Blender +X is forward (Godot +X), Blender Y is depth.
Body parts run along Z, centred on the origin, from the parent joint (-Z) to the child (+Z),
at the length of the game's rest skeleton, so the rig can stretch them onto its bones.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0] if argv else "assets/models")
PREVIEW = os.path.abspath(argv[1]) if len(argv) > 1 else ""
os.makedirs(OUT, exist_ok=True)

MAT_COLORS = {
    "body": (0.03, 0.03, 0.035), "head": (0.03, 0.03, 0.04), "accent": (0.7, 0.05, 0.07),
    "eye": (1.0, 0.95, 0.9), "metal": (0.75, 0.77, 0.8),
    "wood": (0.33, 0.2, 0.11), "wood_dark": (0.14, 0.08, 0.05), "stone": (0.42, 0.41, 0.39),
    "roof": (0.12, 0.12, 0.14), "paper": (0.95, 0.88, 0.7), "gold": (0.85, 0.62, 0.2),
    "red_lacquer": (0.62, 0.06, 0.05), "belt": (0.92, 0.92, 0.9), "blade": (0.85, 0.87, 0.9), "wrap": (0.1, 0.07, 0.06),
    "straw": (0.55, 0.43, 0.22), "rope": (0.5, 0.4, 0.26), "ice": (0.75, 0.9, 1.0), "armor": (0.3, 0.08, 0.07),
}


# ---------------------------------------------------------------- scene helpers

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        c = MAT_COLORS.get(name, (0.5, 0.5, 0.5))
        bsdf.inputs["Base Color"].default_value = (c[0], c[1], c[2], 1.0)
        bsdf.inputs["Roughness"].default_value = 0.35 if name in ("metal", "blade", "gold") else 0.75
        bsdf.inputs["Metallic"].default_value = 0.9 if name in ("metal", "blade", "gold") else 0.0
        if name == "eye" or name == "paper":
            bsdf.inputs["Emission Color"].default_value = (c[0], c[1], c[2], 1.0)
            bsdf.inputs["Emission Strength"].default_value = 1.5 if name == "eye" else 0.6
    return m


def new_obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.data.materials.append(mat(material))
    return ob


def lathe(name, profile, material, seg=12, sx=1.0, sy=1.0, cap_bottom=False, cap_top=False):
    """profile: [(radius, z), ...] bottom to top, spun around Z; sx/sy squash the section."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(seg):
            a = i / seg * math.tau
            ring.append(bm.verts.new((math.cos(a) * r * sx, math.sin(a) * r * sy, z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    if cap_bottom:
        bm.faces.new(list(reversed(rings[0])))
    if cap_top:
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj(name, bm, material)


def box(name, size, material, loc=(0, 0, 0), rot=(0, 0, 0), bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    ob = new_obj(name, bm, material)
    ob.location = loc
    ob.rotation_euler = rot
    if bevel > 0.0:
        md = ob.modifiers.new("bevel", "BEVEL")
        md.width = bevel
        md.segments = 2
    return ob


def cyl(name, r, h, material, loc=(0, 0, 0), rot=(0, 0, 0), seg=12, r_top=None):
    rt = r if r_top is None else r_top
    ob = lathe(name, [(r, -h / 2), (rt, h / 2)], material, seg=seg, cap_bottom=True, cap_top=True)
    ob.location = loc
    ob.rotation_euler = rot
    return ob


def sphere(name, r, material, loc=(0, 0, 0), scale=(1, 1, 1), seg=14, rings=8):
    prof = []
    for k in range(rings + 1):
        t = -math.pi / 2 + math.pi * k / rings
        prof.append((max(0.0001, math.cos(t) * r), math.sin(t) * r))
    ob = lathe(name, prof, material, seg=seg)
    ob.location = loc
    ob.scale = scale
    return ob


def join(name, objs):
    """Joins objects into one mesh (materials kept per face), transforms applied."""
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objs:
        bpy.context.view_layer.objects.active = o
        for md in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=md.name)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(40))
    return ob


def export(filename, objs):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, filename), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    print("exported", filename)


# ---------------------------------------------------------------- the ninja (parts for the rig)

def band(name, r, z, h, material, seg=12, sx=1.0, sy=1.0):
    return lathe(name, [(r * 0.97, z - h / 2), (r, z - h / 3), (r, z + h / 3), (r * 0.97, z + h / 2)],
                 material, seg=seg, sx=sx, sy=sy)


def ninja_parts():
    parts = []
    # upper arm (shoulder -Z to elbow +Z), L 0.29: a loose sleeve gathered at the elbow
    L = 0.29
    sl = lathe("p", [(0.040, -L / 2), (0.047, -L * 0.3), (0.050, 0.0), (0.045, L * 0.3), (0.034, L * 0.45), (0.032, L / 2)],
               "body", seg=12)
    cuff = band("c", 0.036, L * 0.42, 0.03, "body")
    parts.append(join("upper_arm", [sl, cuff]))
    # forearm (elbow to wrist), L 0.25: armguard (tekko) wraps in the accent colour near the wrist
    L = 0.25
    fa = lathe("p", [(0.031, -L / 2), (0.033, -L * 0.25), (0.029, L * 0.2), (0.024, L / 2)], "body", seg=12)
    wraps = [band("w%d" % i, 0.031 - i * 0.002, L * (0.02 + i * 0.12), 0.026, "accent" if i == 2 else "body") for i in range(4)]
    plate = box("pl", (0.012, 0.04, 0.12), "metal", loc=(0.027, 0, L * 0.12), bevel=0.004)
    parts.append(join("forearm", [fa, plate] + wraps))
    # thigh (hip to knee), L 0.44: baggy trousers that billow at the knee
    L = 0.44
    th = lathe("p", [(0.052, -L / 2), (0.058, -L * 0.25), (0.064, L * 0.15), (0.06, L * 0.38), (0.042, L / 2)], "body", seg=14)
    parts.append(join("thigh", [th]))
    # shin (knee to ankle), L 0.44: tight wraps (kyahan) in crossing bands
    L = 0.44
    sh = lathe("p", [(0.04, -L / 2), (0.036, -L * 0.3), (0.034, 0.0), (0.028, L * 0.35), (0.024, L / 2)], "body", seg=12)
    wr = [band("w%d" % i, 0.036 - i * 0.0018, -L * 0.28 + i * 0.07, 0.022, "body") for i in range(6)]
    tie = band("t", 0.03, L * 0.38, 0.018, "accent")
    parts.append(join("shin", [sh, tie] + wr))
    # foot (ankle to toe), L 0.14: a split-toe tabi, sole flat on the -X side of the bone
    L = 0.14
    ft = lathe("p", [(0.024, -L / 2), (0.03, -L * 0.15), (0.028, L * 0.3), (0.016, L / 2)], "body", seg=10, sx=0.85, sy=1.1)
    toe = sphere("toe", 0.012, "body", loc=(0.0, 0.012, L * 0.5), scale=(0.9, 0.9, 1.3), seg=8, rings=5)
    parts.append(join("foot", [ft, toe]))
    # abdomen (hips to spine), L 0.20: the obi sash with a knot on the front
    L = 0.20
    ab = lathe("p", [(0.07, -L / 2), (0.075, -L * 0.2), (0.072, L * 0.2), (0.074, L / 2)], "body", seg=16, sy=0.85)
    obi = lathe("o", [(0.078, -L * 0.18), (0.082, -L * 0.1), (0.082, L * 0.12), (0.078, L * 0.2)], "belt", seg=16, sy=0.86)
    knot = box("k", (0.03, 0.05, 0.035), "belt", loc=(0.075, 0.025, 0.0), rot=(0.4, 0, 0), bevel=0.006)
    tail1 = box("t1", (0.012, 0.03, 0.11), "belt", loc=(0.076, 0.035, -0.07), rot=(0.25, 0, 0), bevel=0.004)
    tail2 = box("t2", (0.012, 0.03, 0.09), "belt", loc=(0.076, 0.012, -0.065), rot=(-0.15, 0, 0), bevel=0.004)
    parts.append(join("abdomen", [ab, obi, knot, tail1, tail2]))
    # chest (spine to chest), L 0.22: the jacket, wider at the shoulders, crossed lapels in front
    L = 0.22
    ch = lathe("p", [(0.076, -L / 2), (0.082, -L * 0.15), (0.094, L * 0.25), (0.098, L * 0.45), (0.07, L / 2 + 0.01)],
               "body", seg=16, sy=0.8)
    lap1 = box("l1", (0.01, 0.026, 0.2), "body", loc=(0.088, 0.02, 0.01), rot=(0.55, 0, 0), bevel=0.004)
    lap2 = box("l2", (0.01, 0.026, 0.2), "body", loc=(0.09, -0.02, 0.01), rot=(-0.55, 0, 0), bevel=0.004)
    mesh_shirt = box("m", (0.008, 0.05, 0.05), "accent", loc=(0.084, 0, 0.085), bevel=0.003)
    parts.append(join("chest", [ch, lap1, lap2, mesh_shirt]))
    # shoulder (chest to shoulder), L 0.17
    L = 0.17
    sd = lathe("p", [(0.05, -L / 2), (0.054, 0.0), (0.046, L / 2)], "body", seg=12)
    parts.append(join("shoulder", [sd]))
    # hip (hips to hip joint), L 0.11
    L = 0.11
    hp = lathe("p", [(0.062, -L / 2), (0.064, 0.0), (0.054, L / 2)], "body", seg=12)
    parts.append(join("hip", [hp]))
    # neck (chest to head), L 0.15: a raised collar
    L = 0.15
    nk = lathe("p", [(0.05, -L / 2), (0.046, -L * 0.2), (0.034, L * 0.2), (0.03, L / 2)], "body", seg=12)
    parts.append(join("neck", [nk]))
    # head: a hood (r 0.178) with an opening for the eyes, a brow band and its knot at the back.
    # Faces +X. The eye slit is its own small mesh so it can glow.
    r = 0.178
    prof = []
    for k in range(11):
        t = -math.pi / 2 + math.pi * k / 10
        prof.append((max(0.001, math.cos(t) * r), math.sin(t) * r * 1.06))
    hood = lathe("h", prof, "head", seg=18, sx=0.97)
    # a short peak at the back of the hood and folds that fall onto the neck
    peak = sphere("pk", 0.07, "head", loc=(-0.13, 0.0, 0.11), scale=(1.4, 0.9, 0.8), seg=10, rings=6)
    fold = sphere("fd", 0.09, "head", loc=(-0.07, 0.0, -0.14), scale=(1.4, 1.3, 0.7), seg=10, rings=6)
    mask = lathe("mk", [(r * 1.0, -0.07), (r * 1.03, -0.045), (r * 1.03, -0.005), (r * 1.0, 0.008)], "head", seg=18, sx=0.97)
    brow = lathe("bw", [(r * 1.0, 0.045), (r * 1.06, 0.06), (r * 1.06, 0.09), (r * 1.0, 0.105)], "accent", seg=18, sx=0.97)
    knot = sphere("kn", 0.032, "accent", loc=(-r * 1.02, 0.0, 0.075), scale=(0.8, 1.6, 1.0), seg=10, rings=6)
    head = join("head", [hood, peak, fold, mask, brow, knot])
    slit = box("eyes", (0.03, 0.15, 0.024), "eye", loc=(r * 0.97, 0.0, 0.026), bevel=0.006)
    slit = join("eyes", [slit])
    parts += [head, slit]
    for i, p in enumerate(parts):
        p.location = (0, 0, 0)
    export("ninja_parts.glb", parts)
    return parts


# ---------------------------------------------------------------- the foes (outfits for the same rig)
# Same part names and lengths as the ninja. On limbs pointing down, Blender +X faces backward,
# so anything that must read from every side is lathed all the way round.

def head_ball(hr, material="head"):
    return sphere("hd", hr, material, scale=(0.95, 0.95, 1.08), seg=16, rings=10)


def eye_pair(hr, z=0.012, spread=0.05, r=0.022):
    a = sphere("e1", r, "eye", loc=(hr * 0.9, spread, z), scale=(0.6, 1.0, 0.8), seg=8, rings=5)
    b = sphere("e2", r, "eye", loc=(hr * 0.9, -spread, z), scale=(0.6, 1.0, 0.8), seg=8, rings=5)
    return join("eyes", [a, b])


def kasa(name, r, h, material, z, ragged=0.0, seg=22, seed=3, thick=0.012):
    """A conical hat; ragged > 0 frays the brim."""
    import random
    rnd = random.Random(seed)
    bm = bmesh.new()
    top = bm.verts.new((0, 0, z + h))
    rings = []
    for k, (rr, zz) in enumerate(((0.12, 0.86), (0.5, 0.42), (1.0, 0.0))):
        ring = []
        for i in range(seg):
            a = i / seg * math.tau
            f = rr
            dz = zz * h
            if k == 2 and ragged > 0.0:
                f *= 1.0 - ragged * rnd.random()
                dz += rnd.uniform(-1, 1) * ragged * 0.15
            ring.append(bm.verts.new((math.cos(a) * r * f, math.sin(a) * r * f, z + dz)))
        rings.append(ring)
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((top, rings[0][i], rings[0][j]))
        for k in range(2):
            bm.faces.new((rings[k][i], rings[k + 1][i], rings[k + 1][j], rings[k][j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, material)
    md = ob.modifiers.new("thick", "SOLIDIFY")
    md.thickness = thick
    return ob


def skirt_plates(n, r, z_top, length, width, material, tilt=0.28, name="sk", skip_front=False):
    """Plates hanging round an axis, flaring out: armour skirts and shoulder guards."""
    out = []
    for i in range(n):
        a = i / n * math.tau
        if skip_front and math.cos(a) > 0.8:
            continue
        p = box("%s%d" % (name, i), (0.012, width, length), material, bevel=0.003)
        rot = Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(-tilt, 4, "Y")
        p.matrix_world = Matrix.Translation((math.cos(a) * r, math.sin(a) * r, z_top - length / 2)) @ rot
        out.append(p)
    return out


def sandal(L, skin="head"):
    ft = lathe("p", [(0.022, -L / 2), (0.027, -L * 0.15), (0.025, L * 0.3), (0.015, L / 2)], skin, seg=10, sx=0.85, sy=1.1)
    sole = box("so", (0.012, 0.06, L * 1.05), "wood_dark", loc=(0.024, 0, 0.005), bevel=0.003)
    st1 = band("s1", 0.027, -L * 0.1, 0.012, "rope", sx=0.85, sy=1.1)
    st2 = band("s2", 0.024, L * 0.25, 0.012, "rope", sx=0.85, sy=1.1)
    return [ft, sole, st1, st2]


def bandit_parts():
    """A ronin bandit: frayed straw hat, cloth over the mouth, rolled sleeves, rope belt, sandals."""
    P = []
    L = 0.29
    sl = lathe("p", [(0.045, -L / 2), (0.05, -L * 0.25), (0.048, -L * 0.02)], "body", seg=12)
    roll = band("r", 0.052, -L * 0.04, 0.04, "body")
    arm = lathe("a", [(0.034, -L * 0.05), (0.037, L * 0.22), (0.031, L / 2)], "head", seg=12)
    P.append(join("upper_arm", [sl, roll, arm]))
    L = 0.25
    fa = lathe("p", [(0.031, -L / 2), (0.034, -L * 0.2), (0.026, L / 2)], "head", seg=12)
    wr = [band("w%d" % i, 0.03 - i * 0.0013, L * (0.05 + i * 0.1), 0.02, "wrap") for i in range(4)]
    P.append(join("forearm", [fa] + wr))
    L = 0.44
    th = lathe("p", [(0.056, -L / 2), (0.064, -L * 0.2), (0.07, L * 0.2), (0.064, L * 0.4), (0.045, L / 2)], "body", seg=14)
    patch = box("pt", (0.01, 0.05, 0.06), "wrap", loc=(0.0, 0.066, L * 0.1), bevel=0.003)
    P.append(join("thigh", [th, patch]))
    L = 0.44
    sh = lathe("p", [(0.042, -L / 2), (0.038, -L * 0.3), (0.034, 0.0), (0.028, L * 0.35), (0.025, L / 2)], "body", seg=12)
    ties = [band("t%d" % i, 0.037 - i * 0.004, -L * 0.25 + i * 0.16, 0.016, "rope") for i in range(3)]
    P.append(join("shin", [sh] + ties))
    P.append(join("foot", sandal(0.14)))
    L = 0.20
    ab = lathe("p", [(0.074, -L / 2), (0.078, -L * 0.2), (0.074, L * 0.2), (0.076, L / 2)], "body", seg=16, sy=0.85)
    rope = [band("rb%d" % i, 0.081, -L * 0.1 + i * 0.03, 0.022, "rope", seg=16, sy=0.86) for i in range(2)]
    knot = sphere("k", 0.022, "rope", loc=(0.07, 0.04, -0.02), seg=8, rings=5)
    tail = box("tl", (0.01, 0.014, 0.1), "rope", loc=(0.072, 0.045, -0.08), rot=(0.2, 0, 0))
    gourd = sphere("g", 0.03, "straw", loc=(-0.02, 0.085, -0.06), scale=(1, 1, 1.4), seg=10, rings=6)
    P.append(join("abdomen", [ab, knot, tail, gourd] + rope))
    L = 0.22
    ch = lathe("p", [(0.078, -L / 2), (0.084, -L * 0.15), (0.096, L * 0.25), (0.1, L * 0.45), (0.072, L / 2 + 0.01)],
               "body", seg=16, sy=0.8)
    shirt = box("sh", (0.008, 0.06, 0.12), "wrap", loc=(0.09, 0, 0.04), bevel=0.003)
    lap1 = box("l1", (0.012, 0.03, 0.21), "body", loc=(0.092, 0.03, 0.01), rot=(0.5, 0, 0), bevel=0.004)
    lap2 = box("l2", (0.012, 0.03, 0.21), "body", loc=(0.094, -0.03, 0.01), rot=(-0.5, 0, 0), bevel=0.004)
    P.append(join("chest", [ch, shirt, lap1, lap2]))
    L = 0.17
    P.append(join("shoulder", [lathe("p", [(0.05, -L / 2), (0.055, 0.0), (0.047, L / 2)], "body", seg=12)]))
    L = 0.11
    P.append(join("hip", [lathe("p", [(0.064, -L / 2), (0.066, 0.0), (0.056, L / 2)], "body", seg=12)]))
    L = 0.15
    P.append(join("neck", [lathe("p", [(0.045, -L / 2), (0.04, -L * 0.2), (0.032, L * 0.2), (0.03, L / 2)], "head", seg=12)]))
    hr = 0.145
    hd = head_ball(hr)
    cloth = lathe("cl", [(hr * 0.9, -0.1), (hr * 1.02, -0.06), (hr * 1.03, -0.015), (hr * 0.98, 0.0)], "wrap", seg=18, sx=0.97)
    hat = kasa("hat", 0.34, 0.15, "straw", hr * 0.55, ragged=0.12)
    tie = band("ti", hr * 0.7, hr * 0.4, 0.012, "rope", seg=14)
    P.append(join("head", [hd, cloth, hat, tie]))
    P.append(eye_pair(hr))
    for p in P:
        p.location = (0, 0, 0)
    export("bandit_parts.glb", P)
    return P


def guard_parts():
    """An armoured foot soldier: iron jingasa hat, half mask, laced breastplate, skirt plates, shin guards."""
    P = []
    L = 0.29
    sl = lathe("p", [(0.044, -L / 2), (0.048, -L * 0.2), (0.042, L * 0.3), (0.034, L / 2)], "body", seg=12)
    sode = skirt_plates(6, 0.05, -L / 2 + 0.01, 0.13, 0.05, "armor", tilt=0.22, name="sd")
    cord = band("cd", 0.05, -L / 2 + 0.005, 0.014, "accent")
    P.append(join("upper_arm", [sl, cord] + sode))
    L = 0.25
    fa = lathe("p", [(0.034, -L / 2), (0.035, -L * 0.2), (0.028, L / 2)], "body", seg=12)
    kote = [band("k%d" % i, 0.036 - i * 0.002, -L * 0.3 + i * 0.075, 0.05, "metal") for i in range(5)]
    P.append(join("forearm", [fa] + kote))
    L = 0.44
    th = lathe("p", [(0.058, -L / 2), (0.064, -L * 0.2), (0.066, L * 0.2), (0.058, L * 0.4), (0.044, L / 2)], "body", seg=14)
    P.append(join("thigh", [th]))
    L = 0.44
    sh = lathe("p", [(0.042, -L / 2), (0.038, -L * 0.3), (0.034, 0.0), (0.028, L * 0.35), (0.025, L / 2)], "body", seg=12)
    sune = lathe("sn", [(0.04, -L * 0.42), (0.046, -L * 0.36), (0.042, L * 0.0), (0.036, L * 0.3), (0.031, L * 0.36)],
                 "metal", seg=12)
    splints = [box("sp%d" % i, (0.008, 0.012, 0.26), "metal", loc=(math.cos(a) * 0.045, math.sin(a) * 0.045, -L * 0.05),
                   rot=(0, 0.07 * math.cos(a), 0), bevel=0.002) for i, a in enumerate((math.pi * 0.85, math.pi, math.pi * 1.15))]
    ties = [band("t%d" % i, 0.046 - i * 0.008, -L * 0.33 + i * 0.3, 0.012, "accent") for i in range(2)]
    P.append(join("shin", [sh, sune] + splints + ties))
    P.append(join("foot", sandal(0.14, skin="body")))
    L = 0.20
    ab = lathe("p", [(0.08, -L / 2), (0.085, -L * 0.2), (0.084, L * 0.2), (0.088, L / 2)], "armor", seg=16, sy=0.85)
    lames = [band("lm%d" % i, 0.089, -L * 0.1 + i * 0.05, 0.03, "armor", seg=16, sy=0.86) for i in range(3)]
    sk = skirt_plates(7, 0.085, -L * 0.25, 0.17, 0.065, "armor", tilt=0.3, name="ks")
    lace = band("lc", 0.087, -L * 0.24, 0.012, "accent", seg=16, sy=0.86)
    P.append(join("abdomen", [ab, lace] + lames + sk))
    L = 0.22
    ch = lathe("p", [(0.09, -L / 2), (0.094, -L * 0.15), (0.104, L * 0.25), (0.106, L * 0.42), (0.074, L / 2 + 0.01)],
               "armor", seg=16, sy=0.82)
    rows = [band("r%d" % i, 0.1 + i * 0.002, -L * 0.3 + i * 0.07, 0.008, "accent", seg=16, sy=0.83) for i in range(4)]
    mon = cyl("mon", 0.028, 0.01, "gold", loc=(0.105, 0, 0.03), rot=(0, math.pi / 2, 0), seg=12)
    P.append(join("chest", [ch, mon] + rows))
    L = 0.17
    sd = lathe("p", [(0.056, -L / 2), (0.06, 0.0), (0.052, L / 2)], "armor", seg=12)
    P.append(join("shoulder", [sd]))
    L = 0.11
    P.append(join("hip", [lathe("p", [(0.064, -L / 2), (0.066, 0.0), (0.056, L / 2)], "body", seg=12)]))
    L = 0.15
    nk = lathe("p", [(0.06, -L / 2), (0.056, -L * 0.25), (0.04, L * 0.2), (0.033, L / 2)], "armor", seg=12)
    P.append(join("neck", [nk]))
    hr = 0.145
    hd = head_ball(hr)
    hat = kasa("hat", 0.26, 0.12, "metal", hr * 0.5, thick=0.016, seg=24)
    rim = band("rm", 0.258, hr * 0.5, 0.012, "accent", seg=24)
    knob = sphere("kb", 0.02, "gold", loc=(0, 0, hr * 0.5 + 0.12), seg=8, rings=5)
    mask = lathe("mk", [(hr * 0.88, -0.12), (hr * 1.04, -0.07), (hr * 1.05, -0.02), (hr * 1.0, -0.005)], "metal", seg=18, sx=0.97)
    strap = band("st", hr * 0.98, -0.03, 0.012, "accent", seg=16)
    P.append(join("head", [hd, hat, rim, knob, mask, strap]))
    P.append(eye_pair(hr))
    for p in P:
        p.location = (0, 0, 0)
    export("guard_parts.glb", P)
    return P


def monk_parts():
    """A warrior monk: shaved head, robe with a kesa sash across the chest, wide sleeves, bare forearms."""
    P = []
    L = 0.29
    sl = lathe("p", [(0.05, -L / 2), (0.056, -L * 0.2), (0.068, L * 0.2), (0.08, L * 0.45), (0.078, L / 2)], "body", seg=14)
    P.append(join("upper_arm", [sl]))
    L = 0.25
    fa = lathe("p", [(0.036, -L / 2), (0.04, -L * 0.25), (0.036, L * 0.1), (0.029, L / 2)], "head", seg=12)
    wr = [band("w%d" % i, 0.032 - i * 0.0012, L * (0.2 + i * 0.07), 0.02, "wrap") for i in range(3)]
    P.append(join("forearm", [fa] + wr))
    L = 0.44
    th = lathe("p", [(0.06, -L / 2), (0.07, -L * 0.2), (0.08, L * 0.2), (0.078, L * 0.42), (0.05, L / 2)], "body", seg=14)
    P.append(join("thigh", [th]))
    L = 0.44
    sh = lathe("p", [(0.046, -L / 2), (0.04, -L * 0.3), (0.036, 0.0), (0.03, L * 0.35), (0.026, L / 2)], "wrap", seg=12)
    P.append(join("shin", [sh]))
    P.append(join("foot", sandal(0.14)))
    L = 0.20
    ab = lathe("p", [(0.078, -L / 2), (0.082, -L * 0.2), (0.08, L * 0.2), (0.082, L / 2)], "body", seg=16, sy=0.85)
    sash = lathe("o", [(0.084, -L * 0.2), (0.088, -L * 0.1), (0.088, L * 0.14), (0.084, L * 0.22)], "accent", seg=16, sy=0.86)
    knot = box("k", (0.03, 0.06, 0.04), "accent", loc=(0.08, -0.03, 0.0), bevel=0.008)
    tails = [box("t%d" % i, (0.012, 0.035, 0.15), "accent", loc=(0.082, -0.03 + i * 0.03, -0.09), rot=(0.12 * (i * 2 - 1), 0, 0),
                 bevel=0.004) for i in range(2)]
    P.append(join("abdomen", [ab, sash, knot] + tails))
    L = 0.22
    ch = lathe("p", [(0.082, -L / 2), (0.088, -L * 0.15), (0.1, L * 0.25), (0.104, L * 0.45), (0.074, L / 2 + 0.01)],
               "body", seg=16, sy=0.82)
    skin = box("sk", (0.008, 0.06, 0.08), "head", loc=(0.096, 0, 0.07), bevel=0.003)
    # the kesa: a broad band slung diagonally from one shoulder across the chest
    ring = lathe("kr", [(0.1, -0.022), (0.108, -0.01), (0.108, 0.01), (0.1, 0.022)], "accent", seg=18, sy=0.84)
    ring.rotation_euler = (0.62, 0, 0)
    P.append(join("chest", [ch, skin, ring]))
    L = 0.17
    P.append(join("shoulder", [lathe("p", [(0.058, -L / 2), (0.064, 0.0), (0.055, L / 2)], "body", seg=12)]))
    L = 0.11
    P.append(join("hip", [lathe("p", [(0.07, -L / 2), (0.072, 0.0), (0.06, L / 2)], "body", seg=12)]))
    L = 0.15
    P.append(join("neck", [lathe("p", [(0.05, -L / 2), (0.046, -L * 0.2), (0.038, L * 0.2), (0.034, L / 2)], "head", seg=12)]))
    hr = 0.16
    hd = head_ball(hr)
    brow = lathe("bw", [(hr * 0.96, 0.03), (hr * 1.04, 0.045), (hr * 1.02, 0.07)], "head", seg=18, sx=0.97)
    ears = [sphere("ea%d" % i, 0.03, "head", loc=(0.0, s * hr * 0.97, 0.0), scale=(0.7, 0.4, 1.0), seg=8, rings=5)
            for i, s in enumerate((1, -1))]
    dots = [sphere("dt%d" % i, 0.009, "accent", loc=(math.cos(a) * hr * 0.42 + 0.02, math.sin(a) * hr * 0.42, hr * 0.93),
                   seg=6, rings=4) for i, a in enumerate([k * math.tau / 6 for k in range(6)])]
    P.append(join("head", [hd, brow] + ears + dots))
    P.append(eye_pair(hr, z=0.006))
    for p in P:
        p.location = (0, 0, 0)
    export("monk_parts.glb", P)
    return P


def lotus_parts():
    """A duellist in a battle kimono: long hanging sleeves, a wide obi with a bow at the back, flared hakama.
    No head: the game keeps her painted face and hair knot."""
    P = []
    L = 0.29
    sl = lathe("p", [(0.046, -L / 2), (0.054, -L * 0.2), (0.07, L * 0.2), (0.086, L * 0.5)], "body", seg=14)
    hang = box("hg", (0.11, 0.012, 0.2), "body", loc=(-0.05, 0.0, L * 0.4), bevel=0.01)
    trim = band("tr", 0.086, L * 0.49, 0.016, "accent", seg=14)
    P.append(join("upper_arm", [sl, hang, trim]))
    L = 0.44
    th = lathe("p", [(0.06, -L / 2), (0.072, -L * 0.2), (0.084, L * 0.2), (0.09, L * 0.5), (0.086, L * 0.62)], "body", seg=16)
    P.append(join("thigh", [th]))
    L = 0.44
    sh = lathe("p", [(0.088, -L * 0.6), (0.092, -L / 2), (0.098, -L * 0.1), (0.1, L * 0.3), (0.096, L / 2)], "body", seg=16)
    hem = band("hm", 0.095, L * 0.47, 0.02, "accent", seg=16)
    P.append(join("shin", [sh, hem]))
    L = 0.20
    ab = lathe("p", [(0.07, -L / 2), (0.074, -L * 0.2), (0.07, L * 0.2), (0.072, L / 2)], "body", seg=16, sy=0.85)
    obi = lathe("o", [(0.076, -L * 0.3), (0.082, -L * 0.2), (0.082, L * 0.3), (0.076, L * 0.38)], "accent", seg=16, sy=0.86)
    bow1 = sphere("b1", 0.05, "accent", loc=(-0.09, 0.04, 0.01), scale=(0.5, 1.0, 0.7), seg=10, rings=6)
    bow2 = sphere("b2", 0.05, "accent", loc=(-0.09, -0.04, 0.01), scale=(0.5, 1.0, 0.7), seg=10, rings=6)
    cord = band("cd", 0.084, 0.0, 0.01, "gold", seg=16, sy=0.87)
    P.append(join("abdomen", [ab, obi, bow1, bow2, cord]))
    L = 0.22
    ch = lathe("p", [(0.072, -L / 2), (0.078, -L * 0.15), (0.09, L * 0.25), (0.092, L * 0.45), (0.066, L / 2 + 0.01)],
               "body", seg=16, sy=0.8)
    col1 = box("c1", (0.012, 0.022, 0.2), "accent", loc=(0.084, 0.02, 0.02), rot=(0.55, 0, 0), bevel=0.004)
    col2 = box("c2", (0.012, 0.022, 0.2), "accent", loc=(0.086, -0.02, 0.02), rot=(-0.55, 0, 0), bevel=0.004)
    P.append(join("chest", [ch, col1, col2]))
    for p in P:
        p.location = (0, 0, 0)
    export("lotus_parts.glb", P)
    return P


def arc_band(name, r0, z0, r1, z1, a0, a1, material, seg=12, thick=0.01):
    """A strip of a cone between two heights, only over the angles a0..a1 (0 = front, +X)."""
    bm = bmesh.new()
    top, bot = [], []
    for i in range(seg + 1):
        a = a0 + (a1 - a0) * i / seg
        top.append(bm.verts.new((math.cos(a) * r0, math.sin(a) * r0, z0)))
        bot.append(bm.verts.new((math.cos(a) * r1, math.sin(a) * r1, z1)))
    for i in range(seg):
        bm.faces.new((top[i], bot[i], bot[i + 1], top[i + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, material)
    md = ob.modifiers.new("thick", "SOLIDIFY")
    md.thickness = thick
    return ob


def neck_guard(r, z, n, material, step=0.05, a=0.62):
    """The helmet's shikoro: overlapping lames round the back and sides, open at the face."""
    return [arc_band("sk%d" % i, r * (1.08 + i * 0.1), z - i * step, r * (1.2 + i * 0.1), z - i * step - 0.06,
                     math.pi * a, math.pi * (2.0 - a), material, seg=14) for i in range(n)]


def boss_gear():
    """Head and shoulder pieces worn over the ninja hood by the bosses of chapters III-V."""
    G = []
    r = 0.178
    # Frost Monk: a wide frosted kasa with icicles hanging off the brim
    hat = kasa("fh", 0.36, 0.17, "accent", r * 0.55, seg=26)
    ice = []
    for i in range(12):
        a = i / 12 * math.tau
        ice.append(lathe("ic%d" % i, [(0.016, 0.0), (0.001, -0.07 - 0.03 * (i % 3))], "ice", seg=6))
        ice[-1].location = (math.cos(a) * 0.33, math.sin(a) * 0.33, r * 0.55 + 0.01)
    G.append(join("frost_head", [hat] + ice))
    # Storm Dragon: an iron helmet with a flared neck guard and golden horns sweeping back
    bowl = lathe("bw", [(r * 1.06, 0.02), (r * 1.08, 0.08), (r * 0.9, 0.16), (r * 0.5, 0.21), (0.01, 0.225)], "metal", seg=20)
    shik = neck_guard(r, 0.04, 3, "accent")
    brim = arc_band("brm", r * 1.07, 0.07, r * 1.3, 0.05, -math.pi * 0.42, math.pi * 0.42, "metal", seg=12)
    horns = []
    for s in (1, -1):
        # kuwagata: two golden blades rising from the brow in a wide V
        pts = [(0.17, s * 0.025, 0.1), (0.21, s * 0.08, 0.2), (0.21, s * 0.14, 0.31), (0.17, s * 0.17, 0.41)]
        for k in range(len(pts) - 1):
            a, b = Vector(pts[k]), Vector(pts[k + 1])
            d = b - a
            c = cyl("hn", 0.026 * (1.0 - k * 0.25), d.length, "gold", seg=8, r_top=0.026 * (1.0 - (k + 1) * 0.25))
            c.location = (a + b) / 2
            c.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
            horns.append(c)
    crest = box("cr", (0.02, 0.012, 0.09), "gold", loc=(r * 1.0, 0, 0.11), bevel=0.004)
    G.append(join("storm_head", [bowl, crest, brim] + shik + horns))
    # Shadow Emperor: a tall crowned helmet with a crescent and a heavy mantle over the shoulders
    bowl = lathe("bw", [(r * 1.05, 0.03), (r * 1.06, 0.09), (r * 0.85, 0.17), (r * 0.4, 0.22), (0.01, 0.23)], "body", seg=20)
    crown = [box("cw%d" % i, (0.02, 0.04, 0.12 + 0.05 * (i == 2)), "gold",
                 loc=(r * 0.95 - abs(i - 2) * 0.03, (i - 2) * 0.05, 0.2 + 0.02 * (i == 2)), rot=((i - 2) * -0.25, 0, 0), bevel=0.004)
             for i in range(5)]
    moon = lathe("mn", [(0.11, -0.006), (0.12, 0.0), (0.11, 0.006)], "gold", seg=24)
    moon.rotation_euler = (0, math.pi / 2, 0)
    moon.location = (r * 1.0, 0, 0.3)
    shik = neck_guard(r, 0.05, 3, "accent", step=0.055)
    G.append(join("emperor_head", [bowl, moon] + crown + shik))
    mantle = []
    for s in (1, -1):
        pads = skirt_plates(5, 0.05, 0.03, 0.14, 0.07, "accent", tilt=0.5, name="pd")
        for p in pads:
            p.matrix_world = Matrix.Translation((0, s * 0.17, 0)) @ Matrix.Rotation(s * -0.5, 4, "X") @ p.matrix_world
        mantle += pads
        mantle.append(sphere("sb", 0.07, "body", loc=(0, s * 0.17, 0.0), scale=(1.2, 1.0, 0.7), seg=10, rings=6))
    collar = lathe("cl", [(0.1, -0.03), (0.13, 0.02), (0.15, 0.08)], "gold", seg=18, sy=0.8)
    G.append(join("emperor_chest", mantle + [collar]))
    for g in G:
        g.location = (0, 0, 0)
    export("boss_gear.glb", G)
    return G


# ---------------------------------------------------------------- weapons

def katana():
    objs = []
    # blade: curved, from the guard down -Z, bending toward -X
    n = 14
    L = 0.95
    bm = bmesh.new()
    pts = []
    ang = 0.0
    p = Vector((0, 0, -0.095))
    for i in range(n + 1):
        t = i / n
        w = 0.025 * (1.0 - 0.3 * t)  # half width, spine to edge
        d = Vector((math.sin(ang), 0, -math.cos(ang)))
        side = Vector((math.cos(ang), 0, math.sin(ang)))
        pts.append((p.copy(), side, w))
        p += d * (L / n)
        ang -= 0.012
    rows = []
    for c, side, w in pts:
        th = 0.0045
        rows.append([
            bm.verts.new(c + side * w),             # back (spine)
            bm.verts.new(c + Vector((0, th, 0))),
            bm.verts.new(c - side * w * 1.05),      # edge
            bm.verts.new(c - Vector((0, th, 0))),
        ])
    for k in range(len(rows) - 1):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]))
    tip = bm.verts.new(pts[-1][0] + (pts[-1][0] - pts[-2][0]).normalized() * 0.07 - pts[-1][1] * 0.02)
    for i in range(4):
        bm.faces.new((rows[-1][i], rows[-1][(i + 1) % 4], tip))
    bm.faces.new(list(reversed(rows[0])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    objs.append(new_obj("blade", bm, "blade"))
    # habaki collar, round tsuba with four cut-outs suggested by bumps, wrapped tsuka, kashira cap
    objs.append(cyl("habaki", 0.016, 0.03, "gold", loc=(0, 0, -0.1), seg=8))
    tsuba = lathe("tsuba", [(0.058, -0.007), (0.062, -0.003), (0.062, 0.003), (0.058, 0.007)], "metal", seg=20, sy=0.86,
                  cap_bottom=True, cap_top=True)
    tsuba.location = (0, 0, -0.082)
    objs.append(tsuba)
    objs.append(cyl("tsuka", 0.021, 0.23, "wrap", loc=(0, 0, 0.04), seg=8, r_top=0.019))
    for i in range(7):
        d = box("diamond%d" % i, (0.03, 0.044, 0.018), "accent", loc=(0, 0, -0.055 + i * 0.032), rot=(0, 0, 0.785), bevel=0.003)
        objs.append(d)
    objs.append(sphere("kashira", 0.021, "metal", loc=(0, 0, 0.16), scale=(1, 1, 0.6), seg=10, rings=5))
    kat = join("katana", objs)
    export("katana.glb", [kat])
    return [kat]


# ---------------------------------------------------------------- scenery

def curved_roof(name, w, d, h, curl, material, z, ridge=0.0):
    """A hip roof whose eaves turn up at the corners: a 2D grid bent by a curve.
    ridge > 0 stretches the top into a ridge line along X (that fraction of the width)."""
    bm = bmesh.new()
    nx, ny = 10, 6
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            u = i / nx * 2 - 1
            v = j / ny * 2 - 1
            uu = max(0.0, (abs(u) - ridge) / (1.0 - ridge)) if ridge > 0.0 else abs(u)
            m = max(uu, abs(v))
            zz = h * (1 - m) ** 1.25 + curl * (abs(u) * abs(v)) ** 2 + curl * 0.4 * m ** 4
            row.append(bm.verts.new((u * w / 2, v * d / 2, z + zz)))
        grid.append(row)
    for j in range(ny):
        for i in range(nx):
            bm.faces.new((grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]))
    ob = new_obj(name, bm, material)
    md = ob.modifiers.new("thick", "SOLIDIFY")
    md.thickness = 0.12
    return ob


def torii():
    o = []
    for y in (-1.4, 1.4):
        o.append(cyl("post", 0.17, 4.2, "red_lacquer", loc=(0, y, 2.1), seg=14, r_top=0.14))
        o.append(cyl("foot", 0.24, 0.3, "stone", loc=(0, y, 0.15), seg=14))
    o.append(box("nuki", (0.22, 3.6, 0.22), "red_lacquer", loc=(0, 0, 3.3), bevel=0.03))
    o.append(box("gakuzuka", (0.16, 0.18, 0.55), "red_lacquer", loc=(0, 0, 3.7)))
    o.append(box("plaque", (0.06, 0.5, 0.7), "wood_dark", loc=(0.1, 0, 3.75), bevel=0.02))
    # kasagi: the top beam, sweeping up at both ends
    bm = bmesh.new()
    n = 16
    rows = []
    for i in range(n + 1):
        t = i / n * 2 - 1
        y = t * 2.3
        z = 4.25 + 0.28 * t ** 4
        hw = 0.22
        rows.append([bm.verts.new((-hw, y, z)), bm.verts.new((hw, y, z)),
                     bm.verts.new((hw * 1.2, y, z + 0.28)), bm.verts.new((-hw * 1.2, y, z + 0.28))])
    for k in range(n):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]))
    bm.faces.new(list(reversed(rows[0])))
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o.append(new_obj("kasagi", bm, "roof"))
    o.append(box("shimaki", (0.3, 4.2, 0.16), "red_lacquer", loc=(0, 0, 4.18), bevel=0.03))
    t = join("torii", o)
    export("torii.glb", [t])
    return [t]


def stone_lantern():
    o = []
    o.append(lathe("base", [(0.42, 0.0), (0.42, 0.12), (0.3, 0.22), (0.16, 0.26)], "stone", seg=8, cap_bottom=True))
    o.append(cyl("pole", 0.12, 0.9, "stone", loc=(0, 0, 0.7), seg=8, r_top=0.1))
    o.append(lathe("plate", [(0.16, 1.12), (0.32, 1.2), (0.34, 1.28), (0.3, 1.3)], "stone", seg=6, cap_bottom=True, cap_top=True))
    fire = box("firebox", (0.42, 0.42, 0.38), "stone", loc=(0, 0, 1.5), bevel=0.02)
    o.append(fire)
    for y in (-0.22, 0.22):
        o.append(box("win", (0.2, 0.02, 0.22), "paper", loc=(0, y, 1.5)))
    for x in (-0.22, 0.22):
        o.append(box("win2", (0.02, 0.2, 0.22), "paper", loc=(x, 0, 1.5)))
    roof = lathe("roof", [(0.58, 1.7), (0.6, 1.74), (0.35, 1.86), (0.08, 2.02)], "stone", seg=6, cap_bottom=True)
    o.append(roof)
    o.append(sphere("hoju", 0.1, "stone", loc=(0, 0, 2.1), scale=(1, 1, 1.3), seg=8, rings=6))
    t = join("stone_lantern", o)
    export("stone_lantern.glb", [t])
    return [t]


def pagoda(levels=5):
    o = []
    o.append(box("plinth", (4.2, 4.2, 0.6), "stone", loc=(0, 0, 0.3), bevel=0.05))
    z = 0.6
    w = 3.0
    for k in range(levels):
        hgt = 1.5 if k == 0 else 1.1
        o.append(box("story%d" % k, (w, w, hgt), "red_lacquer", loc=(0, 0, z + hgt / 2), bevel=0.04))
        # wall panels and a railing
        for s in (-1, 1):
            o.append(box("panel", (0.04, w * 0.5, hgt * 0.55), "wood_dark", loc=(s * w / 2, 0, z + hgt * 0.45)))
            o.append(box("panel2", (w * 0.5, 0.04, hgt * 0.55), "wood_dark", loc=(0, s * w / 2, z + hgt * 0.45)))
        o.append(box("rail", (w + 0.3, w + 0.3, 0.08), "wood_dark", loc=(0, 0, z + 0.08)))
        z += hgt
        o.append(curved_roof("roof%d" % k, w + 1.6, w + 1.6, 0.55, 0.45, "roof", z - 0.05))
        z += 0.45
        w *= 0.84
    o.append(cyl("sorin", 0.07, 2.2, "gold", loc=(0, 0, z + 1.1), seg=8))
    for i in range(6):
        o.append(lathe("ring%d" % i, [(0.18, -0.03), (0.2, 0.0), (0.18, 0.03)], "gold", seg=12, cap_bottom=True, cap_top=True))
        o[-1].location = (0, 0, z + 0.4 + i * 0.25)
    o.append(sphere("tama", 0.16, "gold", loc=(0, 0, z + 2.3), seg=10, rings=6))
    t = join("pagoda", o)
    export("pagoda.glb", [t])
    return [t]


def temple_hall():
    o = []
    o.append(box("platform", (6.4, 4.8, 0.7), "stone", loc=(0, 0, 0.35), bevel=0.05))
    for i in range(5):
        o.append(box("step%d" % i, (0.35, 2.0, 0.14), "stone", loc=(3.35 + i * 0.3, 0, 0.63 - i * 0.14)))
    for x in (-2.6, -0.9, 0.9, 2.6):
        for y in (-1.9, 1.9):
            o.append(cyl("pillar", 0.16, 2.6, "red_lacquer", loc=(x, y, 2.0), seg=10))
    o.append(box("back", (0.1, 3.8, 2.6), "wood_dark", loc=(-2.6, 0, 2.0)))
    for x in (-1.7, 0.0, 1.7):
        o.append(box("door", (0.06, 1.5, 2.2), "paper", loc=(2.62, 0, 1.8) if x == 0.0 else (x, 1.9, 1.8)))
        if x != 0.0:
            o.append(box("door2", (1.5, 0.06, 2.2), "paper", loc=(x, -1.9, 1.8)))
    o.append(box("beam", (6.0, 4.4, 0.25), "wood_dark", loc=(0, 0, 3.35)))
    o.append(curved_roof("roof", 8.4, 6.6, 1.7, 0.6, "roof", 3.4, ridge=0.4))
    o.append(box("ridge", (3.6, 0.32, 0.3), "roof", loc=(0, 0, 5.12), bevel=0.04))
    for x in (-1.85, 1.85):
        o.append(box("shachi", (0.22, 0.2, 0.5), "gold", loc=(x, 0, 5.4), rot=(0, 0.3 if x > 0 else -0.3, 0), bevel=0.04))
    o.append(box("sign", (0.08, 1.2, 0.5), "gold", loc=(3.05, 0, 3.0)))
    t = join("temple_hall", o)
    export("temple_hall.glb", [t])
    return [t]


def bridge():
    o = []
    # an arched red bridge, 6 m long, deck along X
    n = 12
    for i in range(n):
        x0 = -3.0 + i * 6.0 / n
        x1 = x0 + 6.0 / n
        xm = (x0 + x1) / 2
        z = 0.9 * (1 - (xm / 3.0) ** 2)
        slope = -2 * 0.9 * xm / 9.0
        o.append(box("plank%d" % i, (6.0 / n + 0.02, 1.6, 0.1), "wood", loc=(xm, 0, z + 0.05), rot=(0, -math.atan(slope), 0)))
    for y in (-0.8, 0.8):
        for i in range(7):
            x = -3.0 + i
            z = 0.9 * (1 - (x / 3.0) ** 2)
            o.append(cyl("post%d" % i, 0.06, 0.8, "red_lacquer", loc=(x, y, z + 0.4), seg=8))
            o.append(sphere("giboshi", 0.08, "gold", loc=(x, y, z + 0.85), scale=(1, 1, 1.4), seg=8, rings=5))
        for i in range(6):
            xa = -3.0 + i
            xb = xa + 1
            za = 0.9 * (1 - (xa / 3.0) ** 2) + 0.65
            zb = 0.9 * (1 - (xb / 3.0) ** 2) + 0.65
            L = math.hypot(1, zb - za)
            o.append(box("rail%d" % i, (L, 0.07, 0.07), "red_lacquer", loc=((xa + xb) / 2, y, (za + zb) / 2),
                         rot=(0, -math.atan2(zb - za, 1), 0)))
    t = join("bridge", o)
    export("bridge.glb", [t])
    return [t]


# ---------------------------------------------------------------- previews

def preview(objs, name, dist=3.0, height=0.5, target_z=None):
    if not PREVIEW:
        return
    os.makedirs(PREVIEW, exist_ok=True)
    sc = bpy.context.scene
    for ob in bpy.data.objects:
        ob.hide_render = ob not in objs and ob.type == "MESH"
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for ob in objs:
        for c in ob.bound_box:
            w = ob.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    ctr = (lo + hi) / 2
    size = max((hi - lo).length, 0.1)
    cam = bpy.data.objects.get("cam")
    if cam is None:
        cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        sc.collection.objects.link(cam)
        sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        sun.data.energy = 3.0
        sun.rotation_euler = (math.radians(50), 0, math.radians(35))
        sc.collection.objects.link(sun)
        rim = bpy.data.objects.new("rim", bpy.data.lights.new("rim", "SUN"))
        rim.data.energy = 2.0
        rim.data.color = (0.6, 0.8, 1.0)
        rim.rotation_euler = (math.radians(60), 0, math.radians(200))
        sc.collection.objects.link(rim)
        world = bpy.data.worlds.new("w")
        world.use_nodes = True
        world.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.34, 0.38, 1)
        world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
        sc.world = world
        sc.camera = cam
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 24
        sc.cycles.device = "CPU"
        sc.render.resolution_x = 640
        sc.render.resolution_y = 640
        sc.render.film_transparent = False
    d = size * dist * 0.5
    cam.location = ctr + Vector((d * 0.8, -d, d * height))
    direction = ctr - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 50
    sc.render.filepath = os.path.join(PREVIEW, name + ".png")
    bpy.ops.render.render(write_still=True)


def layout_parts(parts):
    """Lays the body parts side by side for one picture."""
    x = 0.0
    for p in parts:
        p.location = (0, x, 0)
        x += 0.22



def clear():
    """Removes every object, so the next model's names stay free (glTF nodes are named after them)."""
    for o in list(bpy.data.objects):
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    for me in list(bpy.data.meshes):
        if me.users == 0:
            bpy.data.meshes.remove(me)


reset()
for build, nm, kw in ((ninja_parts, "ninja_parts", "parts"), (bandit_parts, "bandit_parts", "parts"),
                      (guard_parts, "guard_parts", "parts"), (monk_parts, "monk_parts", "parts"),
                      (lotus_parts, "lotus_parts", "parts"), (boss_gear, "boss_gear", "parts"),
                      (katana, "katana", "weapon"), (torii, "torii", "scene"), (stone_lantern, "stone_lantern", "scene"),
                      (pagoda, "pagoda", "scene"), (temple_hall, "temple_hall", "scene"), (bridge, "bridge", "scene")):
    clear()
    obs = build()
    if kw == "parts":
        layout_parts(obs)
        preview(obs, nm, dist=1.6, height=0.35)
    elif kw == "weapon":
        preview(obs, nm, dist=1.5, height=0.3)
    else:
        preview(obs, nm, dist=1.7, height=0.45)
print("done")
