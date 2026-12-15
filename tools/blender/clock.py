"""Early-1980s desk timer for the HQ table, at the table's half scale: a black moulded case with a
sloped front, a red display behind smoked glass, three push keys on top and printed legends.

    <blender> --background --factory-startup --python tools/blender/clock.py

Run tools/prop_textures.py clock first. Writes src/assets/models/clock/clock.gltf. TableClock
needs one skinned mesh whose second surface is the display (UV 0..1 across the window, drawn
from a 256 x 91 viewport) and bones Button.Pause / Button.Play / Button.Speed that it moves down
to press the keys. Blender is z-up with the front facing +x; glTF makes that y-up, the keys in a
row along z.
"""

import math
import pathlib
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    bevel_and_bake, bpy, cylinder, export, material, obj_from_bm, open_box, quad)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "clock"
TEX = OUT / "textures"
L = 0.15  # length along y
BACK, FRONT, PLINTH, TOP = -0.031, 0.031, 0.012, 0.052
FACE_TOP = 0.022  # x where the sloped front meets the top
KEYS = {"Button.Pause": -0.042, "Button.Play": 0.0, "Button.Speed": 0.042}
KEY_X = -0.009
KEY = (0.024, 0.032, 0.012)  # x, y, z
WINDOW = (0.09, 0.032)  # width, height: the display viewport's 256 x 91


def case(mat):
    """The side profile extruded along y, its edges rounded like a moulding."""
    bm = bmesh.new()
    prof = [(BACK, 0.0), (FRONT, 0.0), (FRONT, PLINTH), (FACE_TOP, TOP), (BACK, TOP)]
    a = [bm.verts.new((x, -L / 2, z)) for x, z in prof]
    b = [bm.verts.new((x, L / 2, z)) for x, z in prof]
    n = len(prof)
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = obj_from_bm("Case", bm, mat)
    bevel_and_bake(ob, 0.0028, segments=4, uv_metres=0.06)
    return ob


def face_frame():
    """Matrix from the window's own space (x across, y up the slope, z out) to the case."""
    lo, hi = Vector((FRONT, 0, PLINTH)), Vector((FACE_TOP, 0, TOP))
    up = (hi - lo).normalized()
    out = Vector((up.z, 0, -up.x))
    m = Matrix((Vector((0, 1, 0)), up, out)).transposed().to_4x4()
    m.translation = (lo + hi) / 2
    return m


def flat(name, mat, frame, w, h, lift, uvs=((0, 0), (1, 0), (1, 1), (0, 1))):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    quad(bm, uv, [frame @ Vector((x, y, lift)) for x, y in pts], uvs)
    return obj_from_bm(name, bm, mat)


def key(name, mat, y):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(KEY), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector((KEY_X, y, TOP)), verts=bm.verts)
    ob = obj_from_bm(name, bm, mat)
    bevel_and_bake(ob, 0.0022, segments=4, uv_metres=0.06)
    return ob


def weight(ob, bone):
    g = ob.vertex_groups.new(name=bone)
    g.add(range(len(ob.data.vertices)), 1.0, "REPLACE")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    nor = TEX / "plastic_nor.png"
    plastic = material("plastic", rough=0.42, color=(0.018, 0.018, 0.02), normal=nor,
                       normal_strength=0.25)
    # surface 1 is replaced at runtime by the display viewport; this is its look when off
    lcd = material("lcd", rough=0.3, color=(0.04, 0.0, 0.0))
    glass = material("glass", rough=0.06, color=(0.02, 0.01, 0.01), alpha=0.35)
    keys = material("keys", rough=0.55, color=(0.09, 0.09, 0.095), normal=nor,
                    normal_strength=0.25)
    legend = material("legend", TEX / "legend.png", rough=0.6)
    rubber = material("rubber", rough=0.9, color=(0.03, 0.03, 0.03))
    order = [plastic, lcd, glass, keys, legend, rubber]

    parts = {"Case": [case(plastic)]}
    frame = face_frame()
    w, h = WINDOW
    bezel = open_box("Bezel", (w + 0.007, h + 0.006, 0.0016), plastic, keep_top=False,
                     bevel=0.0007, sheet=0.0012)
    bezel.matrix_world = frame @ Matrix.Translation((0, 0, 0.0005))
    parts["Case"] += [bezel, flat("Lcd", lcd, frame, w, h, 0.0012),
                      flat("Glass", glass, frame, w + 0.004, h + 0.003, 0.0019)]
    # legends: key names on the top in front of the keys, a line along the plinth
    top = Matrix(((1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 1, TOP + 0.00015), (0, 0, 0, 1)))
    lx = (KEY_X + KEY[0] / 2 + FACE_TOP - 0.003) / 2
    strip = Matrix(((0, -1, 0, lx), (1, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
    parts["Case"].append(flat("Keys legend", legend, top @ strip, 0.126, 0.0105, 0,
                              ((0, 0.5), (1, 0.5), (1, 1), (0, 1))))
    plinth = Matrix(((0, 0, 1, FRONT + 0.00015), (1, 0, 0, 0), (0, 1, 0, PLINTH / 2),
                     (0, 0, 0, 1)))
    parts["Case"].append(flat("Plinth legend", legend, plinth, 0.115, 0.0072, 0,
                              ((0, 0), (1, 0), (1, 0.5), (0, 0.5))))
    for x in (BACK + 0.008, FRONT - 0.008):
        for y in (-L / 2 + 0.012, L / 2 - 0.012):
            parts["Case"].append(cylinder("Foot", 0.005, 0.003, rubber, (x, y, -0.0012)))
    for bone, y in KEYS.items():
        parts[bone] = [key(bone, keys, y)]

    # one mesh, every part weighted to its bone
    obs = []
    for bone, group in parts.items():
        for ob in group:
            weight(ob, bone)
            obs.append(ob)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
    body = obs[0]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    body.name = "Timer"
    me = body.data
    names = [m.name for m in me.materials]
    remap = [order.index(bpy.data.materials[n]) for n in names]
    for p in me.polygons:
        p.material_index = remap[p.material_index]
    for i, m in enumerate(order):  # the join made one slot per material, so six
        me.materials[i] = m

    arm = bpy.data.armatures.new("Armature")
    rig = bpy.data.objects.new("Armature", arm)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    root = arm.edit_bones.new("Case")
    root.head, root.tail = (0, 0, 0), (0, 0, 0.02)
    for bone, y in KEYS.items():
        b = arm.edit_bones.new(bone)
        b.head, b.tail = (KEY_X, y, TOP), (KEY_X, y, TOP + 0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    body.parent = rig
    body.modifiers.new("rig", "ARMATURE").object = rig

    export(OUT / "clock.gltf")
    print("CLOCK exported", OUT / "clock.gltf", math.degrees(math.atan2(FRONT - FACE_TOP,
                                                                         TOP - PLINTH)))


main()
