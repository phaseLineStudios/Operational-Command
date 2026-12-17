"""Folding field table for the HQ tent, at the table's half scale: a painted plywood top on a steel
angle frame, tubular legs that fold on hinge brackets, a stretcher between each pair of legs and a
folding brace to the frame, rubber feet.

    <blender> --background --factory-startup --python tools/blender/table.py

Run tools/prop_textures.py table first. Writes src/assets/models/table/table.gltf, with the old
model's bounds (top at 0.7, 1.0 x 0.75), so hq_table.tscn and everything on the table stay where
they are. Blender is z-up; glTF turns the near edge (-y) into +z, toward the player.
"""

import pathlib
import sys

import bmesh
from mathutils import Vector

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    bake_modifiers, box_uv, bpy, export, join, material, obj_from_bm, smooth)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "table"
TEX = OUT / "textures"
PROPS = ROOT / "src" / "assets" / "textures" / "props"
W, D, TOP, PLY = 1.0, 0.75, 0.7, 0.012
LEG_R, LEG_IN = 0.011, 0.055  # tube radius; legs this far in from each corner
FRAME_H = 0.035


def box(name, size, at, mat, bevel=0.0015, uv_m=0.25):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    ob = obj_from_bm(name, bm, mat)
    if bevel:
        bv = ob.modifiers.new("round", "BEVEL")
        bv.width = bevel
        bv.segments = 2
        bake_modifiers(ob)
    box_uv(ob, uv_m)
    smooth(ob)
    return ob


def tube(name, a, b, r, mat, sides=14):
    """A tube from point [param a] to [param b]."""
    a, b = Vector(a), Vector(b)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r,
                          depth=(b - a).length)
    rot = Vector((0, 0, 1)).rotation_difference((b - a).normalized()).to_matrix().to_4x4()
    for v in bm.verts:
        v.co = rot @ v.co + (a + b) / 2
    ob = obj_from_bm(name, bm, mat)
    box_uv(ob, 0.1)
    smooth(ob, 50.0)
    return ob


def top(paint, ply):
    """The plywood slab: the painted face up, raw ply on the edges and underside."""
    ob = box("Top", (W, D, PLY), (0, 0, TOP - PLY / 2), ply, bevel=0.002, uv_m=0.3)
    ob.data.materials.append(paint)
    layer = ob.data.uv_layers.active
    for p in ob.data.polygons:
        if p.normal.z > 0.9:
            p.material_index = 1
            for li in p.loop_indices:
                co = ob.data.vertices[ob.data.loops[li].vertex_index].co
                layer.data[li].uv = (co.x / W + 0.5, co.y / D + 0.5)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    paint = material("Paint", TEX / "top_diff.png", rough=0.7,
                     normal=PROPS / "plywood" / "plywood_nor_gl_2k.jpg", normal_strength=0.3)
    ply = material("Ply", PROPS / "plywood" / "plywood_diff_2k.jpg", rough=0.8)
    steel = material("Steel", TEX / "frame_diff.png", rough=0.55,
                     normal=PROPS / "blue_metal_plate" / "blue_metal_plate_nor_gl_1k.jpg")
    rubber = material("Rubber", rough=0.9, color=(0.025, 0.025, 0.025))
    obs = [top(paint, ply)]
    # the angle-iron frame under the top: an upright web and a flange screwed to the ply
    z_web = TOP - PLY - FRAME_H / 2
    inset = 0.03
    for sy in (-1, 1):
        y = sy * (D / 2 - inset)
        obs.append(box("Rail", (W - 2 * inset, 0.003, FRAME_H), (0, y, z_web), steel, 0.0006))
        obs.append(box("Flange", (W - 2 * inset, 0.022, 0.003),
                       (0, y - sy * 0.011, TOP - PLY - 0.0015), steel, 0.0006))
    for sx in (-1, 1):
        x = sx * (W / 2 - inset)
        obs.append(box("End", (0.003, D - 2 * inset, FRAME_H), (x, 0, z_web), steel, 0.0006))
    # legs: tubes from the floor to hinge brackets inside the frame's corners, splayed a little
    foot_z = 0.018
    hinge_z = TOP - PLY - FRAME_H + 0.004
    for sx in (-1, 1):
        x_top = sx * (W / 2 - LEG_IN)
        x_foot = sx * (W / 2 - LEG_IN + 0.012)

        def leg_x(z, x_top=x_top, x_foot=x_foot):  # the splayed leg's x at height z
            return x_foot + (x_top - x_foot) * (z - foot_z) / (hinge_z - foot_z)

        for sy in (-1, 1):
            y = sy * (D / 2 - LEG_IN)
            obs.append(tube("Leg", (x_foot, y, foot_z), (x_top, y, hinge_z), LEG_R, steel))
            obs.append(box("Bracket", (0.05, 0.03, 0.03), (x_top, y, hinge_z + 0.012), steel,
                           0.001))
            obs.append(tube("Foot", (x_foot, y, 0.0), (x_foot, y, foot_z + 0.004),
                            LEG_R + 0.0025, rubber))
            # the folding brace from the leg up to the frame's middle
            obs.append(tube("Brace", (leg_x(0.42), y, 0.42), (x_top * 0.55, y, hinge_z + 0.006),
                            0.0055, steel))
        # stretcher between the two legs at each end
        y_s = D / 2 - LEG_IN
        obs.append(tube("Stretcher", (leg_x(0.14), -y_s, 0.14), (leg_x(0.14), y_s, 0.14), 0.008,
                        steel))
    join(obs, [ply, paint, steel, rubber], "Table")
    export(OUT / "table.gltf")
    print("TABLE exported", OUT / "table.gltf")


main()
