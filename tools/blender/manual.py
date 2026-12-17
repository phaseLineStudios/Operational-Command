"""FM 22-100 for the HQ table, at the table's half scale: a page block with its sheets showing at
the edges, a soft card cover wrapped round a rounded spine, the front cover's open corner lifted
off the pages from use. It opens: the front cover is a part of its own ("Cover", its origin on
the spine's hinge, opening 180 degrees about glTF +z) with the left page printed inside it; the
right page lies on the page block ("Body").

    <blender> --background --factory-startup --python tools/blender/manual.py

Run tools/prop_textures.py manual first. Writes src/assets/models/field_manual/field_manual.gltf.
The closed book fills the prop's physics box in hq_table.tscn (0.12 x 0.005 x 0.15, centred).
Surface 2 of each part is its page (FieldManual prints the field guide on them), UV in the page
viewport's middle (PAGE_RECT). Blender is z-up with the spine at -x and the title's top at +y;
glTF turns +y into -z, away from the player.
"""

import math
import pathlib
import sys

import bmesh
from mathutils import Matrix, Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import bake_modifiers, bpy, export, join, material, obj_from_bm, smooth  # noqa

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "field_manual"
TEX = OUT / "textures"
X0, X1, Y = -0.0605, 0.0595, 0.0768  # cover: spine edge, fore edge, half height
T = 0.005  # whole thickness
SHEET = 0.0004  # cover stock
SPINE_R = T / 2 - SHEET / 2
ZC = T / 2 - SHEET / 2  # the cover sheet's mid line
SX = X0 + SPINE_R  # the hinge: where the spine meets the covers
# a page: inset from the page block, and where it lies in its viewport (u0, v0, width, height;
# glTF UV, v down) - the page's own aspect, centred like the clipboards' pages
PAGE_X0, PAGE_X1, PAGE_Y = SX + 0.001, X1 - 0.0026, Y - 0.0025
PAGE_RECT = (0.1178, 0.0017, 0.7644, 0.9966)


def lift(x, y):
    """How far the front cover's open corner (fore edge, near the player) stands off the pages."""
    fx = max(0.0, (x - 0.015) / (X1 - 0.015))
    fy = max(0.0, (-y - 0.02) / (Y - 0.02))
    return 0.0016 * (fx * fy) ** 1.6


def sheet(name, path, rows, mat, lifted):
    """Cover stock along [param path] ((x, z) from the fore edge round to wherever), [param rows]
    across the height. Faces up (+z) where the path runs toward -x; the scan's UV everywhere."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    grid = []
    for r in range(rows + 1):
        y = -Y + 2 * Y * r / rows
        grid.append([bm.verts.new((x, y, z + (lift(x, y) if lifted else 0.0))) for x, z in path])
    for r in range(rows):
        for i in range(len(path) - 1):
            f = bm.faces.new([grid[r + 1][i], grid[r + 1][i + 1], grid[r][i + 1], grid[r][i]])
            for loop in f.loops:  # the scan upright for a reader at -y; the back takes the same
                co = loop.vert.co
                loop[uv].uv = ((co.x - X0) / (X1 - X0), (co.y + Y) / (2 * Y))
    return obj_from_bm(name, bm, mat)


def card(ob, inner_offset):
    """Give the sheet its thickness; the inner side takes material [param inner_offset] on."""
    so = ob.modifiers.new("card", "SOLIDIFY")
    so.thickness = SHEET
    so.offset = 0.0
    so.material_offset = inner_offset
    bake_modifiers(ob)
    smooth(ob, 50.0)
    return ob


def front_cover(front, back):
    """The front cover, flat over the pages from the fore edge to the hinge; its inside is
    the back's buff card."""
    n = 14
    path = [(X1 - (X1 - SX) * i / n, ZC) for i in range(n + 1)]
    ob = sheet("Cover", path, 24, front, lifted=True)
    ob.data.materials.append(back)
    return card(ob, 1)


def spine_and_back(back):
    """The rest of the cover: round the spine from the hinge and under the pages."""
    path = []
    for i in range(12):
        a = math.pi / 2 + math.pi * i / 12
        path.append((SX + SPINE_R * math.cos(a), SPINE_R * math.sin(a)))
    n = 14
    path += [(SX + (X1 - SX) * i / n, -ZC) for i in range(n + 1)]
    ob = sheet("Back", path, 24, back, lifted=False)
    return card(ob, 0)


def page(name, mat, z, left):
    """A page quad at height [param z]: the right page faces up on the block; the left one
    faces down under the cover, so it faces up once the cover lies open (mirrored about the
    hinge, so its u runs from the fore edge to the hinge)."""
    u0, v0, w, h = PAGE_RECT
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    corners = [(PAGE_X0, -PAGE_Y), (PAGE_X1, -PAGE_Y), (PAGE_X1, PAGE_Y), (PAGE_X0, PAGE_Y)]
    if left:
        corners.reverse()  # facing down
    vs = [bm.verts.new((x, y, z)) for x, y in corners]
    f = bm.faces.new(vs)
    for loop in f.loops:
        x, y = loop.vert.co.x, loop.vert.co.y
        across = (PAGE_X1 - x if left else x - PAGE_X0) / (PAGE_X1 - PAGE_X0)
        v_down = v0 + h * (PAGE_Y - y) / (2 * PAGE_Y)  # the page's top at the title's top
        loop[uv].uv = (u0 + w * across, 1.0 - v_down)
    return obj_from_bm(name, bm, mat)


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
    # surface 2 of each part: replaced by the guide's pages at runtime
    left = material("LeftPage", rough=0.9, color=(0.9, 0.88, 0.82))
    right = material("RightPage", rough=0.9, color=(0.9, 0.88, 0.82))
    block_top = (T - 2 * SHEET - 0.0002) / 2
    cover = join([front_cover(front, back), page("Left", left, ZC - SHEET / 2 - 0.00005, True)],
                 [front, back, left], "Cover")
    hinge = Vector((SX, 0.0, ZC))
    cover.data.transform(Matrix.Translation(-hinge))
    cover.location = hinge
    join([spine_and_back(back), pages(leaves), page("Right", right, block_top + 0.00005, False)],
         [back, leaves, right], "Body")
    export(OUT / "field_manual.gltf")
    print("MANUAL exported", OUT / "field_manual.gltf")


main()
