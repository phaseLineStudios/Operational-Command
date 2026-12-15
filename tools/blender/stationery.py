"""Small map tools for the HQ table: grease pencils (paper-wrapped wax, the wrap peeled back in a
spiral at the tip), a pink rubber eraser with bevelled ends, and a clear plastic coordinate scale
and protractor.

    <blender> --background --factory-startup --python tools/blender/stationery.py

Run tools/prop_textures.py stationery first. Writes src/assets/models/stationery/*.gltf. Each
model sits in its prop's own space in hq_table.tscn: the pencils lie along y with the tip at +y
(the end that touches the map when held), the eraser along z, the protractor flat.
"""

import math
import pathlib
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    bake_modifiers, bpy, export, join, lathe, material, obj_from_bm, quad, smooth)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "stationery"
TEX = OUT / "textures"
PENCIL_R, WAX_R = 0.0042, 0.0036
PENCIL_BACK, PENCIL_TIP = -0.0645, 0.0593
ERASER = (0.026, 0.07, 0.014)  # x, y (long), z
ERASER_BOTTOM = -0.010
PLATE, PLATE_T = 0.1, 0.0012
WAX = {"black": (0.012, 0.012, 0.014), "blue": (0.02, 0.05, 0.2), "red": (0.32, 0.025, 0.02)}


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)


def pencil(colour, seed):
    rng = random.Random(seed)
    wrap = material(f"wrap_{colour}", TEX / f"pencil_{colour}.png", rough=0.8)
    wax = material(f"wax_{colour}", rough=0.45, color=WAX[colour])

    def peel(a):  # the wrap's torn end climbs one turn of the spiral
        return 0.043 + 0.0045 * a / (2 * math.pi)

    paper = lathe("Wrap", [(0.0, PENCIL_BACK), (PENCIL_R - 0.0005, PENCIL_BACK),
                           (PENCIL_R, PENCIL_BACK + 0.0005), (PENCIL_R, peel),
                           (WAX_R, peel)], wrap, segments=32,
                  v_span=0.115)
    # the core: blunt and a little uneven where it has been drawn with
    wobble = [rng.uniform(-0.00012, 0.00012) for _ in range(4)]

    def worn(r0):
        return lambda a: r0 + sum(w * math.cos((k + 2) * a) for k, w in enumerate(wobble))

    # a short blunt point, worn round: grease pencils are never sharp
    rings = [(WAX_R, 0.041), (WAX_R, 0.051), (0.0033, 0.0545), (0.0027, 0.0568),
             (0.0019, 0.0583), (0.0009, 0.0591), (0.0, PENCIL_TIP)]
    bm_core = lathe("Core", [(r, z) for r, z in rings], wax, segments=32)
    for v in bm_core.data.vertices:  # the wobble on the cone only
        if 0.052 < v.co.z < PENCIL_TIP - 1e-5:
            a = math.atan2(v.co.y, v.co.x)
            f = worn(1.0)(a)
            v.co.x *= f
            v.co.y *= f
    join([paper, bm_core], [wrap, wax], "Pencil")
    export(OUT / f"grease_pencil_{colour}.gltf")
    clear()


def eraser():
    rubber = material("rubber", TEX / "eraser_diff.png", rough=0.78)
    w, length, h = ERASER
    bevel = 0.008
    bm = bmesh.new()
    prof = [(-length / 2, 0), (length / 2, 0), (length / 2 - bevel, h), (-length / 2 + bevel, h)]
    a = [bm.verts.new((-w / 2, y, ERASER_BOTTOM + z)) for y, z in prof]
    b = [bm.verts.new((w / 2, y, ERASER_BOTTOM + z)) for y, z in prof]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new([a[i], b[i], b[j], a[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = obj_from_bm("Eraser", bm, rubber)
    bv = ob.modifiers.new("worn", "BEVEL")
    bv.width = 0.0014
    bv.segments = 3
    bake_modifiers(ob)
    smooth(ob, 40.0)
    # u across, v along the length, so the texture's grey ends land on the bevels
    me = ob.data
    layer = me.uv_layers.new()
    for p in me.polygons:
        n = p.normal
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if abs(n.x) > 0.7:
                layer.data[li].uv = ((co.z - ERASER_BOTTOM) / length, co.y / length + 0.5)
            else:
                layer.data[li].uv = (co.x / length + 0.5, co.y / length + 0.5)
    export(OUT / "eraser.gltf")
    clear()


def protractor():
    plastic = material("plastic", rough=0.05, color=(0.9, 0.93, 0.92), alpha=0.07)
    ink = material("print", TEX / "protractor.png", rough=0.4)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((PLATE, PLATE, PLATE_T)), verts=bm.verts)
    corners = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 1e-6]
    bmesh.ops.bevel(bm, geom=corners, offset=0.004, segments=6, affect="EDGES")
    plate = obj_from_bm("Plate", bm, plastic)
    bv = plate.modifiers.new("edge", "BEVEL")
    bv.width = 0.0003
    bv.segments = 2
    bv.limit_method = "ANGLE"
    bake_modifiers(plate)
    smooth(plate, 60.0)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    z = PLATE_T / 2 + 0.00005
    s = PLATE / 2 - 0.0015
    quad(bm, uv, [(-s, -s, z), (s, -s, z), (s, s, z), (-s, s, z)],
         [(0, 0), (1, 0), (1, 1), (0, 1)])
    join([plate, obj_from_bm("Print", bm, ink)], [plastic, ink], "Protractor")
    export(OUT / "protractor.gltf")
    clear()


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for k, colour in enumerate(WAX):
        pencil(colour, 90 + k)
    eraser()
    protractor()
    print("STATIONERY exported", sorted(p.name for p in OUT.glob("*.gltf")))


main()
