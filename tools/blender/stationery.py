"""Small map tools for the HQ table: grease pencils (wood-cased chinagraph: a black lacquered
hexagonal barrel dipped in the wax colour at the back, sharpened to a blunt wax point), a pink
rubber eraser with bevelled ends, and a clear plastic coordinate scale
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
    bake_modifiers, box, bpy, export, join, lathe, material, obj_from_bm, quad, smooth)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "stationery"
TEX = OUT / "textures"
PENCIL_TIP, PENCIL_LENGTH = 0.0593, 0.15
PENCIL_BACK = PENCIL_TIP - PENCIL_LENGTH
PENCIL_FLAT = 0.0034  # centre to the middle of a face of the hexagon
PENCIL_ROUND = 0.0008  # radius of its rounded corners
CONE = 0.0165  # length of the sharpened wood, at the corners
LEAD_R, LEAD_LENGTH = 0.0015, 0.005  # the wax where it leaves the wood, and how far it shows
DIP, RING = 0.011, 0.0013  # the coloured dip at the back, and the white ring below it
ERASER = (0.026, 0.07, 0.014)  # x, y (long), z
ERASER_BOTTOM = -0.010
PLATE, PLATE_T = 0.1, 0.0012
WAX = {"black": (0.012, 0.012, 0.014), "blue": (0.005, 0.06, 0.62), "red": (0.62, 0.018, 0.012)}


def clear():
    for ob in list(bpy.context.scene.objects):  # this scene's only: safe in a live Blender
        bpy.data.objects.remove(ob)


def hexagon(points_per_corner=5, points_per_face=4):
    """The barrel's outline: a hexagon PENCIL_FLAT from centre to face, corners rounded by
    PENCIL_ROUND, as points (x, y) going round."""
    out = []
    centre = (PENCIL_FLAT - PENCIL_ROUND) / math.cos(math.pi / 6)
    for k in range(6):
        c = math.radians(60 * k)
        cx, cy = centre * math.cos(c), centre * math.sin(c)
        for i in range(points_per_corner):  # the rounded corner
            a = c + math.radians(-30 + 60 * i / (points_per_corner - 1))
            out.append((cx + PENCIL_ROUND * math.cos(a), cy + PENCIL_ROUND * math.sin(a)))
        n = math.radians(60 * k + 30)  # the face to the next corner
        nx, ny = math.cos(n), math.sin(n)
        tx, ty = -ny, nx
        half = centre * math.sin(math.pi / 6)
        for i in range(1, points_per_face):
            t = -half + 2 * half * i / points_per_face
            out.append((nx * PENCIL_FLAT + tx * t, ny * PENCIL_FLAT + ty * t))
    return out


def pencil(colour, seed):
    rng = random.Random(seed)
    lacquer = material(f"lacquer_{colour}", TEX / f"pencil_print_{colour}.png", rough=0.42)
    dip = material(f"dip_{colour}", rough=0.32, color=WAX[colour])
    ring = material("ring", rough=0.4, color=(0.85, 0.85, 0.82))
    wood = material("cedar", rough=0.75, color=(0.5, 0.3, 0.16))
    wax = material(f"wax_{colour}", rough=0.45, color=WAX[colour])
    mats = [lacquer, dip, ring, wood, wax]
    outline = hexagon()
    dirs = [Vector((x, y, 0.0)).normalized() for x, y in outline]
    radii = [Vector((x, y)).length for x, y in outline]
    lead_z = PENCIL_TIP - LEAD_LENGTH
    corner = max(radii)
    slope = (corner - LEAD_R) / CONE

    def cone_z(r):  # where the sharpened cone is r from the axis
        return lead_z - (r - LEAD_R) / slope

    bm = bmesh.new()
    rows = []  # (verts, material of the band above it)

    def row(points, mat):
        rows.append(([bm.verts.new(p) for p in points], mat))

    shrink = 0.96  # the back end's edge, worn round
    row([(x * shrink, y * shrink, PENCIL_BACK) for x, y in outline], 1)
    for z, m in [(PENCIL_BACK + 0.0005, 1), (PENCIL_BACK + DIP, 2), (PENCIL_BACK + DIP + RING, 0)]:
        row([(x, y, z) for x, y in outline], m)
    # where the sharpener cut into the faces: lower at the corners, a scallop on each face
    row([(x, y, cone_z(r)) for (x, y), r in zip(outline, radii)], 3)
    mid = [(d * (r + LEAD_R) / 2, cone_z((r + LEAD_R) / 2)) for d, r in zip(dirs, radii)]
    row([(v.x, v.y, z) for v, z in mid], 3)
    # the wax: out of the wood, worn to a blunt round point (a little uneven: it has been used)
    wobble = [rng.uniform(0.94, 1.06) for _ in range(3)]
    for r, z in [(LEAD_R, lead_z), (0.0015, lead_z + 0.0022), (0.0011, PENCIL_TIP - 0.0018),
                 (0.0006, PENCIL_TIP - 0.0006)]:
        pts = []
        for d in dirs:
            a = math.atan2(d.y, d.x)
            w = 1.0 if r == LEAD_R else wobble[0] + (wobble[1] - 1) * math.cos(2 * a + wobble[2])
            pts.append((d.x * r * w, d.y * r * w, z))
        row(pts, 4)
    n = len(outline)
    uv = bm.loops.layers.uv.verify()
    # outline points of the printed face (normal at 90 deg: up as the pencils lie on the table)
    face = range(12, 17)
    barrel_from, barrel_to = PENCIL_BACK + DIP + RING, cone_z(corner)
    for (lo, m), (hi, _) in zip(rows, rows[1:]):
        for i in range(n):
            f = bm.faces.new([lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]])
            f.material_index = m
            for loop, k in zip(f.loops, [i, (i + 1) % n, (i + 1) % n, i]):
                if m == 0 and i in face and i + 1 in face:  # tip at u = 0, the print's start
                    u = (barrel_to - loop.vert.co.z) / (barrel_to - barrel_from)
                    loop[uv].uv = (u, (k - face.start) / (len(face) - 1))
                else:
                    loop[uv].uv = (0.02, 0.5)  # plain lacquer
    tip = bm.verts.new((0.0, 0.0, PENCIL_TIP))
    last = rows[-1][0]
    for i in range(n):
        bm.faces.new([last[i], last[(i + 1) % n], tip]).material_index = 4
    bm.faces.new(list(reversed(rows[0][0]))).material_index = 1  # the dipped back end
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Pencil")
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(m)
    ob = bpy.data.objects.new("Pencil", me)
    bpy.context.collection.objects.link(ob)
    smooth(ob, 40.0)
    return ob


def export_pencil(colour, seed):
    pencil(colour, seed)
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
    plate = box("Plate", (PLATE, PLATE, PLATE_T), (0, 0, 0), plastic, bevel=0.0003, uv_m=PLATE,
                corner=0.004)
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
        export_pencil(colour, 90 + k)
    eraser()
    protractor()
    print("STATIONERY exported", sorted(p.name for p in OUT.glob("*.gltf")))


if __name__ == "__main__":
    main()
