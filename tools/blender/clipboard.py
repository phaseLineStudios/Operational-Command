"""Clipboard for the HQ table, at the table's half scale: Poly Haven's scanned clipboard (CC0,
by ProgrammerOnCoffee), a few loose sheets under the top page, and the page itself.

    python tools/fetch_polyhaven.py model clipboard 2k tools/blender/sources
    python tools/prop_textures.py clipboard
    <blender> --background --factory-startup --python tools/blender/clipboard.py

Writes src/assets/models/clipboard/clipboard.gltf with the scan's textures beside it. TableProp
needs one mesh whose fourth surface is the top page: one flat quad, its UV the square page
viewport's middle (u 0.152..0.850). The scan is scaled so its clip's jaw only covers the page's
top margin; the documents' physics boxes in hq_table.tscn match its size. Blender is z-up with
the clip at +y; glTF turns that into y-up with the clip at -z.
"""

import math
import pathlib
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import bpy, export, join, material, obj_from_bm, quad  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "clipboard"
TEX = OUT / "textures"
SCAN = ROOT / "tools" / "blender" / "sources" / "clipboard" / "clipboard_2k.gltf"
SCALE = 0.525  # the scan is a 229 x 337 mm board; this puts its jaw 11 mm into the page
BOARD_Y0 = -0.0749  # the board's near edge, as before
PAGE_X, PAGE_Y0, PAGE_Y1 = 0.0525, -0.0699, 0.0801
PAGE_U = (0.1521, 0.8497)
PAGE_V = (0.0017, 0.9983)
CLIP_LIFT = 0.0004  # the jaw rests on the paper, not in it
rng = random.Random(1983)


def scanned_board():
    """The scan, scaled and moved so its near edge is at BOARD_Y0 and it stands on z = 0; its
    clip a surface of its own. Returns the object, its two materials, the board's top z and the
    y of the clip's jaw."""
    bpy.ops.import_scene.gltf(filepath=str(SCAN))
    ob = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    ob.scale = (SCALE, SCALE, SCALE)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    me = ob.data
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
    shift = Vector((-(lo.x + hi.x) / 2, BOARD_Y0 - lo.y, -lo.z))
    for v in me.vertices:
        v.co += shift
    # the scanned board's top rises 0.8 mm toward the clip; level it at its highest so the page
    # (one flat quad) lies on it everywhere
    jaw = min(v.co.y for v in me.vertices if v.co.z > 0.006)  # the clip's front edge
    top = max(v.co.z for v in me.vertices if v.co.y < jaw - 0.004 and v.co.z < 0.006)
    for v in me.vertices:
        if top - 0.0009 < v.co.z < top and v.co.y < jaw:
            v.co.z = top
    board = me.materials[0]
    board.name = "Board"
    clasp = board.copy()
    clasp.name = "Clasp"
    me.materials.append(clasp)
    for v in me.vertices:
        if v.co.z > top + 0.0002:
            v.co.z += CLIP_LIFT
    for p in me.polygons:
        if p.center.z > top + 0.0003:
            p.material_index = 1
    return ob, board, clasp, top, jaw


def sheet(bm, uv, x0, x1, y0, y1, z, rot):
    c, s = math.cos(rot), math.sin(rot)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2

    def p(x, y):
        dx, dy = x - cx, y - cy
        return (cx + dx * c - dy * s, cy + dx * s + dy * c, z)

    quad(bm, uv, [p(x0, y0), p(x1, y0), p(x1, y1), p(x0, y1)],
         [(0, 0), (1, 0), (1, 1), (0, 1)])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scan, board, clasp, top, jaw = scanned_board()
    # the paper tucks 1.5 mm under the jaw and stops short of the clip's base plate
    y1 = jaw + 0.0015
    under = material("Paper", TEX / "paper_diff.png", rough=0.95, double=True)
    # surface 3 is replaced at runtime by the page viewport
    face = material("PaperFace", rough=1.0, color=(0.9, 0.9, 0.88))
    obs = [scan]
    # a few sheets under the top page, not quite squared up, tucked under the clip
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    for k in range(3):
        dx, dy = rng.uniform(-0.0012, 0.0012), rng.uniform(-0.0012, 0.0004)
        sheet(bm, uv, -PAGE_X + dx, PAGE_X + dx, PAGE_Y0 + dy, y1 + 0.001,
              top + 0.00004 * (k + 1), math.radians(rng.uniform(-0.9, 0.9)))
    obs.append(obj_from_bm("Sheets", bm, under))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    (u0, u1), (v0, v1) = PAGE_U, PAGE_V
    v1 = v0 + (v1 - v0) * (y1 - PAGE_Y0) / (PAGE_Y1 - PAGE_Y0)  # same page, its top cut off
    z = top + 0.00016
    quad(bm, uv, [(-PAGE_X, PAGE_Y0, z), (PAGE_X, PAGE_Y0, z), (PAGE_X, y1, z),
                  (-PAGE_X, y1, z)], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    obs.append(obj_from_bm("Page", bm, face))
    body = join(obs, [board, clasp, under, face], "Clipboard")
    lo = [min(v.co[i] for v in body.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in body.data.vertices) for i in range(3)]
    export(OUT / "clipboard.gltf", keep_originals=False)
    print("CLIPBOARD exported", OUT / "clipboard.gltf", "bounds", lo, hi, "top", top, "jaw", jaw)


main()
