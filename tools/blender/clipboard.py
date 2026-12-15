"""Hardboard clipboard for the HQ table, at the table's half scale: a brown board with rounded
corners, a nickel lever clip riveted on with its hinge roll and hanging hole, and a few sheets
under the top page.

    <blender> --background --factory-startup --python tools/blender/clipboard.py

Run tools/prop_textures.py clipboard first. Writes src/assets/models/clipboard/clipboard.gltf.
TableProp needs one mesh whose fourth surface is the top page: one flat quad, its UV the square
page viewport's middle (u 0.152..0.850). The board keeps the old model's size, so the physics
boxes in hq_table.tscn still fit. Blender is z-up with the clip at +y; glTF turns that into y-up
with the clip at -z.
"""

import math
import pathlib
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    bake_modifiers, box_uv, bpy, cylinder, export, join, material, obj_from_bm, quad, smooth)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "clipboard"
TEX = OUT / "textures"
BOARD_X, BOARD_Y0, BOARD_Y1, BOARD_T = 0.0575, -0.0749, 0.0954, 0.0025
PAGE_X, PAGE_Y0, PAGE_Y1, PAGE_Z = 0.0525, -0.0699, 0.0801, 0.00266
PAGE_U = (0.1521, 0.8497)
PAGE_V = (0.0017, 0.9983)
CLIP_W = 0.048
rng = random.Random(1983)


def board(mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((2 * BOARD_X, BOARD_Y1 - BOARD_Y0, BOARD_T)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector((0, (BOARD_Y0 + BOARD_Y1) / 2, BOARD_T / 2)),
                        verts=bm.verts)
    corners = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 1e-6]
    bmesh.ops.bevel(bm, geom=corners, offset=0.007, segments=8, affect="EDGES")
    ob = obj_from_bm("Board", bm, mat)
    bv = ob.modifiers.new("round", "BEVEL")
    bv.width = 0.0005
    bv.segments = 2
    bv.limit_method = "ANGLE"
    bv.angle_limit = math.radians(60)
    bake_modifiers(ob)
    box_uv(ob, 0.2)
    smooth(ob, 60.0)
    return ob


def clip_profile():
    """The lever's side view (y, z): jaw on the paper, hinge roll, lever rising to its back."""
    pts = [(0.0762, 0.0029), (0.0790, 0.0034), (0.0830, 0.0050), (0.0870, 0.0060),
           (0.0930, 0.0068), (0.1000, 0.0074), (0.1060, 0.0075), (0.1085, 0.0069)]
    out = []
    for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
        for k in range(4):
            t = k / 4
            out.append((y0 + (y1 - y0) * t, z0 + (z1 - z0) * t))
    out.append(pts[-1])
    return out


def lever(mat):
    """The lever as a curved sheet narrowing to the back, its sides bent down into flanges, with
    a round hanging hole."""
    prof = clip_profile()
    cols = 28
    flange = 0.0016
    bm = bmesh.new()
    rows = []
    y_a, y_b = prof[0][0], prof[-1][0]
    hole_c, hole_r = Vector((0, 0.1005)), 0.0042
    for y, z in prof:
        t = (y - y_a) / (y_b - y_a)
        half = CLIP_W / 2 * (1.0 - 0.38 * t ** 1.5)
        row = []
        for i in range(cols + 1):
            p = Vector((-half + 2 * half * i / cols, y))
            d = p - hole_c
            if d.length < hole_r * 1.3:  # pull the grid onto the hole's circle
                p = hole_c + d.normalized() * max(d.length, hole_r)
            row.append(bm.verts.new((p.x, p.y, z)))
        # flanges: the outer edge bent down
        row.insert(0, bm.verts.new((-half - 0.0002, y, z - flange)))
        row.append(bm.verts.new((half + 0.0002, y, z - flange)))
        rows.append(row)
    for r in range(len(rows) - 1):
        for i in range(len(rows[r]) - 1):
            vs = [rows[r][i], rows[r][i + 1], rows[r + 1][i + 1], rows[r + 1][i]]
            c = sum((v.co.xy for v in vs), Vector((0, 0))) / 4
            if (c - hole_c).length < hole_r * 0.98:
                continue
            bm.faces.new(vs)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    ob = obj_from_bm("Lever", bm, mat)
    so = ob.modifiers.new("sheet", "SOLIDIFY")
    so.thickness = 0.0006
    so.offset = 1.0
    bake_modifiers(ob)
    box_uv(ob, 0.05)
    smooth(ob, 50.0)
    return ob


def base_plate(mat):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((CLIP_W - 0.004, 0.011, 0.0006)), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector((0, 0.0895, BOARD_T + 0.0003)), verts=bm.verts)
    ob = obj_from_bm("Base", bm, mat)
    bv = ob.modifiers.new("round", "BEVEL")
    bv.width = 0.00025
    bv.segments = 2
    bake_modifiers(ob)
    box_uv(ob, 0.05)
    smooth(ob)
    return ob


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
    wood = material("Board", TEX / "board_diff.png", rough=0.62)
    nickel = material("Clasp", rough=0.32, metal=1.0, color=(0.8, 0.79, 0.76))
    under = material("Paper", TEX / "paper_diff.png", rough=0.95, double=True)
    # surface 3 is replaced at runtime by the page viewport
    face = material("PaperFace", rough=1.0, color=(0.9, 0.9, 0.88))
    order = [wood, nickel, under, face]

    obs = [board(wood), lever(nickel), base_plate(nickel)]
    obs.append(cylinder("Hinge", 0.0017, CLIP_W * 0.7, nickel, (0, 0.0858, 0.0043), "X"))
    # the jaw's rolled lip on the paper
    obs.append(cylinder("Lip", 0.0007, CLIP_W - 0.001, nickel, (0, 0.0764, 0.0034), "X"))
    for x in (-0.016, 0.016):
        obs.append(cylinder("Rivet", 0.0016, 0.0007, nickel, (x, 0.0925, BOARD_T + 0.0008)))
    # a few sheets under the top page, not quite squared up, tucked under the clip
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    for k in range(3):
        dx, dy = rng.uniform(-0.0012, 0.0012), rng.uniform(-0.0012, 0.0004)
        sheet(bm, uv, -PAGE_X + dx, PAGE_X + dx, PAGE_Y0 + dy, PAGE_Y1 + 0.006,
              BOARD_T + 0.00004 * (k + 1), math.radians(rng.uniform(-0.9, 0.9)))
    obs.append(obj_from_bm("Sheets", bm, under))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    (u0, u1), (v0, v1) = PAGE_U, PAGE_V
    quad(bm, uv, [(-PAGE_X, PAGE_Y0, PAGE_Z), (PAGE_X, PAGE_Y0, PAGE_Z),
                  (PAGE_X, PAGE_Y1, PAGE_Z), (-PAGE_X, PAGE_Y1, PAGE_Z)],
         [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    obs.append(obj_from_bm("Page", bm, face))
    join(obs, order, "Clipboard")
    export(OUT / "clipboard.gltf")
    print("CLIPBOARD exported", OUT / "clipboard.gltf")


main()
