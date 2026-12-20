"""Mesh helpers shared by the prop scripts in this folder (imported, not run)."""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector


def material(name, tex=None, rough=0.8, metal=0.0, color=(0.8, 0.8, 0.8), normal=None,
             double=False, alpha=1.0, normal_strength=0.6, rough_tex=None):
    m = bpy.data.materials.new(name)
    m.use_backface_culling = not double
    nodes = m.node_tree.nodes
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Alpha"].default_value = alpha
    if alpha < 1.0:
        m.surface_render_method = "BLENDED"
    if tex:
        img = nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(str(tex))
        m.node_tree.links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
        if img.image.depth == 32:
            m.node_tree.links.new(img.outputs["Alpha"], bsdf.inputs["Alpha"])
            m.surface_render_method = "DITHERED"
    if rough_tex:  # a scan's roughness map instead of one value
        rimg = nodes.new("ShaderNodeTexImage")
        rimg.image = bpy.data.images.load(str(rough_tex))
        rimg.image.colorspace_settings.name = "Non-Color"
        m.node_tree.links.new(rimg.outputs["Color"], bsdf.inputs["Roughness"])
    if normal:
        nimg = nodes.new("ShaderNodeTexImage")
        nimg.image = bpy.data.images.load(str(normal))
        nimg.image.colorspace_settings.name = "Non-Color"
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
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


def open_box(name, size, mat, keep_top, bevel=0.0015, sheet=0.0009):
    """A box of sheet with one face (top or bottom) open, folded edges rounded."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    drop = [f for f in bm.faces if (f.normal.z > 0.9 if not keep_top else f.normal.z < -0.9)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    ob = obj_from_bm(name, bm, mat)
    so = ob.modifiers.new("sheet", "SOLIDIFY")
    so.thickness = sheet
    so.offset = -1.0
    bevel_and_bake(ob, bevel)
    return ob


def box(name, size, at, mat, bevel=0.0015, segments=2, uv_m=0.25, corner=0.0):
    """A box of [param size] centred on [param at], its edges rounded by [param bevel]; with
    [param corner], its upright edges rounded off that far first (a board's corners in plan)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(at), verts=bm.verts)
    if corner:
        upright = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) > 1e-6]
        bmesh.ops.bevel(bm, geom=upright, offset=corner, segments=8, affect="EDGES")
    ob = obj_from_bm(name, bm, mat)
    if bevel:
        bevel_and_bake(ob, bevel, segments, uv_m)
    else:
        box_uv(ob, uv_m)
        smooth(ob)
    return ob


def bevel_and_bake(ob, width, segments=3, uv_metres=0.25):
    bv = ob.modifiers.new("round", "BEVEL")
    bv.width = width
    bv.segments = segments
    bv.limit_method = "ANGLE"
    bake_modifiers(ob)
    box_uv(ob, uv_metres)
    smooth(ob)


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


def lathe(name, rings, mat, segments=24, v_span=None):
    """Turned round z: [param rings] are (radius, z) or (radius, f(angle) -> z), bottom to top.
    UV u goes round, v up from the first ring to [param v_span] metres (default: the height);
    flat rings (two rings at the same z) and the step get the plain spot (0.9, 0.5). A ring whose
    z depends on the angle leaves a step at angle 0; a face closes it."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.verify()

    def z_at(z, a):
        return z(a) if callable(z) else z

    z0 = z_at(rings[0][1], 0.0)
    span = v_span or (z_at(rings[-1][1], 0.0) - z0) or 1.0
    grid = []
    for r, z in rings:
        row = []
        for i in range(segments + 1):
            a = 2 * math.pi * i / segments
            row.append(bm.verts.new((r * math.cos(a), r * math.sin(a), z_at(z, a))))
        grid.append(row)
    for k in range(len(rings) - 1):
        for i in range(segments):
            vs = [grid[k][i], grid[k][i + 1], grid[k + 1][i + 1], grid[k + 1][i]]
            if len({v.co.to_tuple(7) for v in vs}) < 3:
                continue
            f = bm.faces.new(vs)
            flat = rings[k][1] is rings[k + 1][1]  # a flat ring (an end): one plain spot
            for loop, (kk, ii) in zip(f.loops, [(k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i)]):
                loop[uv].uv = (0.9, 0.5) if flat else (ii / segments, (loop.vert.co.z - z0) / span)
    for k in range(len(rings) - 1):  # the step a spiral ring leaves at angle 0
        if callable(rings[k][1]) or callable(rings[k + 1][1]):
            a, b = grid[k][0], grid[k][segments]
            c, d = grid[k + 1][segments], grid[k + 1][0]
            if (a.co - b.co).length > 1e-6 or (c.co - d.co).length > 1e-6:
                f = bm.faces.new([a, b, c, d])
                for loop in f.loops:  # plain wrap: clear of the print
                    loop[uv].uv = (0.9, 0.5)
    bmesh.ops.remove_doubles(bm, verts=[v for row in grid for v in row if v.co.xy.length < 1e-7],
                             dist=1e-7)
    ob = obj_from_bm(name, bm, mat)
    smooth(ob, 50.0)
    return ob


def join(obs, order, name):
    """One mesh object of [param obs], its surfaces in the order of the materials in [param order]
    (glTF writes one primitive per slot, so this is the surface index Godot sees)."""
    bpy.ops.object.select_all(action="DESELECT")
    for ob in obs:
        ob.select_set(True)
        if ob.data.uv_layers:  # one name, or the join keeps them as separate UV channels
            ob.data.uv_layers.active.name = "UVMap"
    body = obs[0]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.join()
    body.name = name
    me = body.data
    remap = [order.index(m) for m in me.materials]
    for p in me.polygons:
        p.material_index = remap[p.material_index]
    for i, m in enumerate(order):  # the join made one slot per material
        me.materials[i] = m
    return body


def export(path, keep_originals=True):
    """glTF beside its .bin; the textures stay where they are, or with [param keep_originals]
    false are copied next to it (for inputs outside the Godot project)."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLTF_SEPARATE",
        export_keep_originals=keep_originals,
        export_texture_dir="textures",
        export_yup=True,
        export_apply=True,
        use_active_scene=True,  # not other scenes of a live Blender
    )
