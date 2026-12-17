"""Field kit for the tent, at real scale: a TA-312 field telephone in its canvas case with the
H-60 handset in its cradle, a DR-8 reel of field wire and a steel folding chair.

    python tools/prop_textures.py field_kit
    <blender> --background --factory-startup --python tools/blender/field_kit.py

Writes src/assets/models/field_kit/{field_phone,wire_reel,folding_chair}.gltf, each standing on
y = 0. Blender is z-up with the front at -y; glTF makes that y-up with the front at +z.
"""

import math
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from blender_util import (  # noqa: E402
    box, bpy, cylinder, export, join, lathe, material, tube)

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "src" / "assets" / "models" / "field_kit"
TEX = OUT / "textures"
PROPS = ROOT / "src" / "assets" / "textures" / "props"


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)


def field_phone(canvas, plastic, brass):
    w, d, h = 0.245, 0.12, 0.2
    obs = [box("Case", (w, d, h), (0, 0, h / 2), canvas, bevel=0.012, segments=4, uv_m=0.15)]
    # the handset in its cradle on top: a handle between an earpiece and a mouthpiece
    top = h + 0.004
    obs.append(box("Cradle", (0.2, 0.05, 0.008), (0, 0.01, top), plastic, bevel=0.003))
    obs.append(box("Handle", (0.15, 0.028, 0.024), (0, 0.01, top + 0.03), plastic, bevel=0.009,
                   segments=4))
    for x, r in ((-0.085, 0.031), (0.085, 0.028)):
        obs.append(lathe("Cup", [(0.0, top + 0.004), (r * 0.8, top + 0.004), (r, top + 0.012),
                                 (r * 0.95, top + 0.026), (0.012, top + 0.03)], plastic,
                         segments=24))
        obs[-1].location.x = x
        obs[-1].location.y = 0.01
    obs.append(box("TalkBar", (0.03, 0.012, 0.008), (0.03, -0.006, top + 0.044), plastic,
                   bevel=0.003))
    # binding posts for the field wire, and the ringing generator's crank on the side
    for x in (0.07, 0.095):
        obs.append(cylinder("Post", 0.006, 0.016, brass, (x, -0.045, top + 0.004)))
        obs.append(cylinder("Nut", 0.009, 0.005, plastic, (x, -0.045, top + 0.012)))
    obs.append(box("CrankArm", (0.006, 0.012, 0.06), (w / 2 + 0.006, 0.0, 0.12), plastic,
                   bevel=0.002))
    obs.append(cylinder("CrankKnob", 0.008, 0.025, plastic, (w / 2 + 0.018, 0.0, 0.095), "X"))
    return obs


def wire_reel(steel, wire, plastic):
    r_flange, width, r_drum = 0.14, 0.18, 0.11
    obs = []
    for x in (-width / 2, width / 2):  # flanges: steel discs, the rim rolled
        rim = lathe("Flange", [(0.02, -0.0015), (r_flange - 0.004, -0.0015), (r_flange, 0.0),
                               (r_flange - 0.004, 0.0015), (0.02, 0.0015)], steel, segments=40)
        rim.rotation_euler = (0, math.pi / 2, 0)
        rim.location = (x, 0, r_flange + 0.003)
        obs.append(rim)
        for k in range(5):  # spokes, and the holes between them read as dark
            a = 2 * math.pi * k / 5
            obs.append(tube("Spoke", (x, 0.02 * math.cos(a), r_flange + 0.003 + 0.02 * math.sin(a)),
                            (x, (r_flange - 0.02) * math.cos(a),
                             r_flange + 0.003 + (r_flange - 0.02) * math.sin(a)), 0.006, steel))
    drum = lathe("Wire", [(0.0, -width / 2 + 0.002), (r_drum, -width / 2 + 0.002),
                          (r_drum + 0.004, -width / 4), (r_drum + 0.002, 0.0),
                          (r_drum + 0.005, width / 4), (r_drum, width / 2 - 0.002),
                          (0.0, width / 2 - 0.002)], wire, segments=48, v_span=0.02)
    drum.rotation_euler = (0, math.pi / 2, 0)
    drum.location = (0, 0, r_flange + 0.003)
    obs.append(drum)
    axle_z = r_flange + 0.003
    obs.append(tube("Axle", (-width / 2 - 0.05, 0, axle_z), (width / 2 + 0.05, 0, axle_z), 0.01,
                    steel))
    obs.append(tube("Crank", (width / 2 + 0.05, 0, axle_z), (width / 2 + 0.05, 0, axle_z + 0.09),
                    0.008, steel))
    obs.append(cylinder("Grip", 0.012, 0.06, plastic, (width / 2 + 0.08, 0, axle_z + 0.09), "X"))
    return obs


def folding_chair(steel, rubber):
    obs = []
    seat_z, half = 0.46, 0.2
    for sx in (-1, 1):
        x = sx * half
        # front leg running up into the back upright
        obs.append(tube("Front", (x, -0.21, 0.015), (x, 0.17, 0.86), 0.011, steel))
        # rear leg up to the seat's pivot
        obs.append(tube("Rear", (x * 0.92, 0.23, 0.015), (x * 0.92, -0.08, seat_z - 0.01),
                        0.011, steel))
        obs.append(cylinder("Foot", 0.014, 0.025, rubber, (x, -0.21, 0.012)))
        obs.append(cylinder("Foot", 0.014, 0.025, rubber, (x * 0.92, 0.23, 0.012)))
        obs.append(tube("SeatRail", (x * 0.96, -0.17, seat_z - 0.012), (x * 0.96, 0.12,
                                                                        seat_z - 0.012), 0.008,
                        steel))
    obs.append(tube("FrontBar", (-half, -0.17, 0.12), (half, -0.17, 0.12), 0.009, steel))
    obs.append(tube("RearBar", (-half * 0.92, 0.2, 0.1), (half * 0.92, 0.2, 0.1), 0.009, steel))
    seat = box("Seat", (2 * half - 0.01, 0.34, 0.016), (0, -0.03, seat_z), steel, bevel=0.005,
               segments=3, uv_m=0.4)
    obs.append(seat)
    back = box("Back", (2 * half - 0.02, 0.016, 0.17), (0, 0.15, 0.74), steel, bevel=0.005,
               segments=3, uv_m=0.4)
    back.rotation_euler = (math.radians(-12), 0, 0)
    obs.append(back)
    return obs


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    steel_nor = PROPS / "blue_metal_plate" / "blue_metal_plate_nor_gl_1k.jpg"
    canvas = material("Canvas", TEX / "canvas_diff.png", rough=0.92,
                      normal=PROPS / "rough_linen" / "rough_linen_nor_gl_1k.jpg",
                      normal_strength=0.8)
    plastic = material("Bakelite", rough=0.45, color=(0.02, 0.02, 0.018))
    brass = material("Brass", rough=0.35, metal=1.0, color=(0.55, 0.42, 0.2))
    steel = material("Steel", TEX / "steel_diff.png", rough=0.55, normal=steel_nor)
    wire = material("Wire", rough=0.55, color=(0.018, 0.022, 0.014))
    rubber = material("Rubber", rough=0.9, color=(0.02, 0.02, 0.02))
    for name, parts, order in [
        ("field_phone", lambda: field_phone(canvas, plastic, brass), [canvas, plastic, brass]),
        ("wire_reel", lambda: wire_reel(steel, wire, plastic), [steel, wire, plastic]),
        ("folding_chair", lambda: folding_chair(steel, rubber), [steel, rubber]),
    ]:
        join(parts(), order, name)
        export(OUT / f"{name}.gltf")
        clear()
    print("FIELDKIT exported", sorted(p.name for p in OUT.glob("*.gltf")))


main()
