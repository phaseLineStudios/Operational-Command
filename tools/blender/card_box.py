"""Steel card index box (8 x 5 in cards) for the HQ table, at the table's half scale: a folded
sheet-steel body, the lid propped open on its hinge, a chrome label holder with a typed label,
rubber feet, and the cards inside with coloured divider tabs standing up.

    <blender> --background --factory-startup --python tools/blender/card_box.py

Run tools/prop_textures.py card_box first. Writes src/assets/models/card_box/card_box.gltf (the
textures stay where prop_textures.py put them). Blender is z-up and the box faces -y; glTF turns
that into y-up facing +z (toward the player).
"""

import math
import pathlib
import random
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    bpy, cylinder, export, material, obj_from_bm, open_box, quad)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "card_box"
TEX = OUT / "textures"
STEEL_NORMAL = ROOT / "src" / "assets" / "textures" / "props" / "blue_metal_plate"
W, D, H = 0.115, 0.16, 0.075  # outside of the body: width (x), depth (y), height (z)
SHEET = 0.0009
FOOT = 0.002
LID_OPEN_DEG = 108.0
CARD_W, CARD_H = 0.104, 0.066
rng = random.Random(1983)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel = material("steel", TEX / "steel_diff.png", rough=0.5,
                     normal=STEEL_NORMAL / "blue_metal_plate_nor_gl_1k.jpg")
    chrome = material("chrome", rough=0.22, metal=1.0, color=(0.78, 0.78, 0.76))
    rubber = material("rubber", rough=0.85, color=(0.03, 0.03, 0.03))
    label = material("label", TEX / "label_diff.png", rough=0.9)
    cards = material("cards", TEX / "cards_diff.png", rough=0.9, double=True)
    tabs = material("tabs", TEX / "tabs_diff.png", rough=0.85, double=True)
    board = material("board", TEX / "board_diff.png", rough=0.85, double=True)

    body = open_box("Body", (W, D, H), steel, keep_top=False)
    body.location = (0, 0, FOOT + H / 2)

    # the lid: a shallow open box over the body, hinged at the back top edge
    lid_h = 0.014
    lid = open_box("Lid", (W + 0.003, D + 0.003, lid_h), steel, keep_top=True)
    for v in lid.data.vertices:
        v.co += Vector((0, -(D + 0.003) / 2, lid_h / 2 - 0.004))
    lid.location = (0, D / 2 + 0.0015, FOOT + H)
    lid.rotation_euler = (math.radians(-LID_OPEN_DEG), 0, 0)
    cylinder("Hinge", 0.0022, W * 0.92, chrome, (0, D / 2 + 0.0015, FOOT + H - 0.001), "X")

    # chrome label holder and the label on the front
    front = -D / 2
    holder = open_box("Holder", (0.062, 0.0014, 0.024), chrome, keep_top=True, bevel=0.0006)
    holder.location = (0, front - 0.0007, FOOT + H * 0.55)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()
    lw, lh = 0.056, 0.0175
    y = front - 0.0016
    z0 = FOOT + H * 0.55
    quad(bm, uv, [(-lw / 2, y, z0 - lh / 2), (lw / 2, y, z0 - lh / 2),
                  (lw / 2, y, z0 + lh / 2), (-lw / 2, y, z0 + lh / 2)],
         [(0, 0), (1, 0), (1, 1), (0, 1)])
    obj_from_bm("Label", bm, label)
    # thumb catch at the top of the front
    catch = open_box("Catch", (0.022, 0.003, 0.007), chrome, keep_top=False, bevel=0.0008)
    catch.location = (0, front - 0.0012, FOOT + H - 0.004)
    for x in (-W / 2 + 0.01, W / 2 - 0.01):
        for yy in (-D / 2 + 0.012, D / 2 - 0.012):
            cylinder("Foot", 0.0055, FOOT, rubber, (x, yy, FOOT / 2))

    # the cards: standing front to back, leaning back against a follower, fanned open near the
    # front where someone was looking; a divider every so often with its tab above the rim
    cbm = bmesh.new()
    cuv = cbm.loops.layers.uv.verify()
    dbm = bmesh.new()
    duv = dbm.loops.layers.uv.verify()
    y = front + 0.012
    n = 0
    tab_i = 0
    while y < D / 2 - 0.018:
        divider = n % 14 == 6
        lean = math.radians(rng.uniform(6, 11) if y > front + 0.035 else rng.uniform(-14, -4))
        h = CARD_H + (0.0 if divider else rng.uniform(-0.002, 0.0015))
        w = CARD_W if not divider else CARD_W + 0.001
        x0 = -w / 2 + rng.uniform(-0.001, 0.001)
        base = FOOT + SHEET + 0.001

        def at(px, pz):
            return (x0 + px, y + math.sin(lean) * pz, base + math.cos(lean) * pz)

        if divider:
            k = tab_i % 4
            quad(dbm, duv, [at(0, 0), at(w, 0), at(w, h), at(0, h)],
                 [(0, 1 - (k + 1) / 4), (0.12, 1 - (k + 1) / 4), (0.12, 1 - k / 4),
                  (0, 1 - k / 4)])
            col, row = tab_i % 2, (tab_i // 2) % 4
            slot = [0.08, 0.37, 0.66][tab_i % 3]
            tw, th = 0.03, 0.0125
            u0, u1 = col / 2, (col + 1) / 2
            v0, v1 = 1 - (row + 1) / 4, 1 - row / 4
            quad(dbm, duv, [at(w * slot, h), at(w * slot + tw, h), at(w * slot + tw, h + th),
                            at(w * slot, h + th)], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
            tab_i += 1
            y += 0.0018
        else:
            k = rng.randrange(4)
            quad(cbm, cuv, [at(0, 0), at(w, 0), at(w, h), at(0, h)],
                 [(0, 1 - (k + 1) / 4), (1, 1 - (k + 1) / 4), (1, 1 - k / 4), (0, 1 - k / 4)])
            y += 0.0011 if y > front + 0.035 else 0.0024
        n += 1
    obj_from_bm("Cards", cbm, cards)
    dividers = obj_from_bm("Dividers", dbm, board)
    dividers.data.materials.append(tabs)
    # tabs (every second face) take the tab atlas
    for i, p in enumerate(dividers.data.polygons):
        p.material_index = i % 2
    # follower block holding the cards up at the back
    follower = open_box("Follower", (W - 0.006, 0.004, 0.03), steel, keep_top=False,
                        bevel=0.0008)
    follower.location = (0, D / 2 - 0.012, FOOT + SHEET + 0.015)
    follower.rotation_euler = (math.radians(-8), 0, 0)

    export(OUT / "card_box.gltf")
    print("CARDBOX exported", OUT / "card_box.gltf")


main()
