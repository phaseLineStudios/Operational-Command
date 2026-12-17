"""FM 22-100 for the HQ table, at the table's half scale: a page block with its sheets showing at
the edges, a soft card cover wrapped round a rounded spine, the front cover's open corner lifted
off the pages from use.

    <blender> --background --factory-startup --python tools/blender/manual.py

Run tools/prop_textures.py manual first. Writes src/assets/models/field_manual/field_manual.gltf.
The book fills the prop's physics box in hq_table.tscn (0.12 x 0.005 x 0.15, centred). Blender
is z-up with the spine at -x and the title's top at +y; glTF turns +y into -z, away from the
player.
"""

import math
import pathlib
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import bake_modifiers, bpy, export, join, material, obj_from_bm, smooth  # noqa

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "field_manual"
TEX = OUT / "textures"
X0, X1, Y = -0.0605, 0.0595, 0.0768  # cover: spine edge, fore edge, half height
T = 0.005  # whole thickness
SHEET = 0.0004  # cover stock
SPINE_R = T / 2 - SHEET / 2


def lift(x, y):
    """How far the front cover's open corner (fore edge, near the player) stands off the pages."""
    fx = max(0.0, (x - 0.015) / (X1 - 0.015))
    fy = max(0.0, (-y - 0.02) / (Y - 0.02))
    return 0.0016 * (fx * fy) ** 1.6


def cover(front, back):
    """The cover as one sheet: front over the pages, round the spine, back under them."""
    zc = T / 2 - SHEET / 2  # the sheet's mid line
    sx = X0 + SPINE_R
    path = []  # (x, z, on_front)
    n = 14
    for i in range(n + 1):
        path.append((X1 - (X1 - sx) * i / n, zc, True))
    for i in range(1, 12):
        a = math.pi / 2 + math.pi * i / 12
        path.append((sx + SPINE_R * math.cos(a), SPINE_R * math.sin(a), False))
    for i in range(n + 1):
        path.append((sx + (X1 - sx) * i / n, -zc, False))
    rows = 24
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    grid = []
    for r in range(rows + 1):
        y = -Y + 2 * Y * r / rows
        row = []
        for x, z, top in path:
            z2 = z + (lift(x, y) if top else 0.0)
            row.append(bm.verts.new((x, y, z2)))
        grid.append(row)
    for r in range(rows):
        for i in range(len(path) - 1):
            top = path[i][2] and path[i + 1][2]
            f = bm.faces.new([grid[r][i], grid[r][i + 1], grid[r + 1][i + 1], grid[r + 1][i]])
            f.material_index = 0 if top else 1
            for loop in f.loops:  # the scan upright for a reader at -y; the back takes the same
                co = loop.vert.co
                loop[uv].uv = ((co.x - X0) / (X1 - X0), (co.y + Y) / (2 * Y))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = obj_from_bm("Cover", bm, front)
    ob.data.materials.append(back)
    so = ob.modifiers.new("card", "SOLIDIFY")
    so.thickness = SHEET
    so.offset = 0.0
    bake_modifiers(ob)
    smooth(ob, 50.0)
    return ob


def pages(mat):
    """The block of sheets inside the cover; u along each edge, v across the thickness."""
    h = T - 2 * SHEET - 0.0002
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((X1 - X0 - SPINE_R - 0.0016, 2 * Y - 0.003, h)),
                    verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(((X0 + SPINE_R + X1 - 0.0016) / 2, 0, 0)),
                        verts=bm.verts)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        for loop in f.loops:
            co = loop.vert.co
            along = co.y if abs(n.x) > 0.5 else co.x
            loop[uv].uv = (along / 0.06, (co.z + h / 2) / h)
    ob = obj_from_bm("Pages", bm, mat)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    front = material("Cover", TEX / "cover_diff.png", rough=0.85)
    back = material("Back", TEX / "back_diff.png", rough=0.85)
    leaves = material("Pages", TEX / "pages_diff.png", rough=0.95)
    join([cover(front, back), pages(leaves)], [front, back, leaves], "FieldManual")
    export(OUT / "field_manual.gltf")
    print("MANUAL exported", OUT / "field_manual.gltf")


main()
