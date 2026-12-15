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

import bmesh
import bpy
from mathutils import Matrix, Vector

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


def material(name, tex=None, rough=0.8, metal=0.0, color=(0.8, 0.8, 0.8), normal=None,
             double=False):
    m = bpy.data.materials.new(name)
    m.use_backface_culling = not double
    nodes = m.node_tree.nodes
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    if tex:
        img = nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(str(tex))
        m.node_tree.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    if normal:
        nimg = nodes.new("ShaderNodeTexImage")
        nimg.image = bpy.data.images.load(str(normal))
        nimg.image.colorspace_settings.name = "Non-Color"
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.6
        m.node_tree.links.new(nimg.outputs["Color"], nmap.inputs["Color"])
        m.node_tree.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def obj_from_bm(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    return ob


def bake_modifiers(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me


def open_box(name, size, mat, keep_top, bevel=0.0015):
    """A box of sheet with one face (top or bottom) open, folded edges rounded."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    drop = [f for f in bm.faces if (f.normal.z > 0.9 if not keep_top else f.normal.z < -0.9)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    ob = obj_from_bm(name, bm, mat)
    so = ob.modifiers.new("sheet", "SOLIDIFY")
    so.thickness = SHEET
    so.offset = -1.0
    bv = ob.modifiers.new("fold", "BEVEL")
    bv.width = bevel
    bv.segments = 3
    bv.limit_method = "ANGLE"
    bake_modifiers(ob)
    box_uv(ob, 0.25)
    smooth(ob)
    return ob


def box_uv(ob, metres):
    """UVs projected on each face's main axis, [metres] per texture tile."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        axis = max(range(3), key=lambda i: abs(n[i]))
        a, b = [(1, 2), (0, 2), (0, 1)][axis]
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co[a] / metres + 0.37, co[b] / metres + 0.61)
    bm.to_mesh(ob.data)
    bm.free()


def smooth(ob, angle=35.0):
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.set_sharp_from_angle(angle=math.radians(angle))


def quad(bm, uv, corners, uvs):
    vs = [bm.verts.new(c) for c in corners]
    f = bm.faces.new(vs)
    for loop, t in zip(f.loops, uvs):
        loop[uv].uv = t
    return f


def cylinder(name, radius, depth, mat, at, axis="Z", sides=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=radius, radius2=radius,
                          depth=depth)
    rot = {"Z": Matrix(), "X": Matrix.Rotation(math.pi / 2, 4, "Y")}[axis]
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(at)) @ rot, verts=bm.verts)
    ob = obj_from_bm(name, bm, mat)
    box_uv(ob, 0.05)
    smooth(ob, 50.0)
    return ob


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

    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / "card_box.gltf"),
        export_format="GLTF_SEPARATE",
        export_keep_originals=True,
        export_yup=True,
        export_apply=True,
    )
    print("CARDBOX exported", OUT / "card_box.gltf")


main()
