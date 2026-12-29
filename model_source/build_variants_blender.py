"""Build 4 high-detail chip models in Blender and export .smd files.

Run:  blender --background --python this_script.py

Writes:  model_source/python_chip_vN.smd  (visual, with layers/bevels/glyphs)
"""
import bpy
import os
import math
import sys

HIGHS = {"v1": 6.2, "v2": 3.65, "v3": 2.95, "v4": 8.3}

def get_out_dir():
    # Use repo model_source dir
    return os.path.join(os.path.dirname(os.path.abspath(__file__)))

MATERIALS = {}

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATERIALS.clear()

def mesh_from_object(obj, depsgraph):
    return obj.evaluated_get(depsgraph).to_mesh()

def add_bevel_box(w, h, z0, z1, chamfer, seg, material, x=0.0, y=0.0):
    # Create a box and bake it at exact size, then bevel
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, (z0 + z1) / 2))
    obj = bpy.context.active_object
    obj.scale = (w, h, (z1 - z0))
    bpy.ops.object.transform_apply(scale=True)
    # After transform_apply, obj.location is (x,y,(z0+z1)/2) and scale=1
    if chamfer and chamfer > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = chamfer
        mod.segments = seg
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(30)
    # smooth shading
    for p in obj.data.polygons:
        p.use_smooth = True
    mesh = obj.data
    mat = ensure_material(material)
    if mesh.materials:
        mesh.materials[0] = mat
    else:
        mesh.materials.append(mat)
    # Apply bevel by re-evaluating (we keep modifier for evaluated mesh)
    return obj

def ensure_material(name):
    if name in MATERIALS:
        return MATERIALS[name]
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name=name)
    MATERIALS[name] = mat
    return mat

def add_cylinder(r, z0, z1, material, x=0.0, y=0.0, seg=24):
    bpy.ops.mesh.primitive_cylinder_add(
        radius=r, depth=(z1 - z0),
        location=(x, y, (z0 + z1) / 2),
        vertices=seg,
    )
    # bake the location so the evaluated mesh carries world coordinates
    bpy.ops.object.transform_apply()
    obj = bpy.context.active_object
    # smooth shading
    for p in obj.data.polygons:
        p.use_smooth = True
    mat = ensure_material(material)
    obj.data.materials.append(mat)
    return obj

def add_sphere_panel(rx, ry, z0, z1, material, x=0.0, y=0.0):
    # flattened ellipsoid panel
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1, location=(x, y, z1), segments=32, ring_count=16)
    obj = bpy.context.active_object
    obj.scale = (rx, ry, (z1 - z0) / 2.0)
    bpy.ops.object.transform_apply(scale=True)
    obj.location = (x, y, (z0 + z1) / 2)
    # flatten bottom half: keep only top half via clip? Instead just let it be a half-dome look
    for p in obj.data.polygons:
        p.use_smooth = True
    mat = ensure_material(material)
    obj.data.materials.append(mat)
    return obj

def compute_smooth_normals(mesh, depsgraph):
    # per-vertex averaged normals (face-normal weighted by triangle area)
    # Build triangle list from mesh polygons
    triangles = []
    for poly in mesh.polygons:
        idx = list(poly.vertices)
        if len(idx) < 3:
            continue
        for i in range(1, len(idx) - 1):
            triangles.append((idx[0], idx[i], idx[i + 1]))
    normals = {}
    for v0, v1, v2 in triangles:
        p0 = mesh.vertices[v0].co
        p1 = mesh.vertices[v1].co
        p2 = mesh.vertices[v2].co
        u = (p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2])
        v = (p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2])
        n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        d = math.sqrt(sum(x * x for x in n))
        if d < 1e-8:
            continue
        n = tuple(x / d for x in n)
        area = d / 2.0
        for vidx in (v0, v1, v2):
            normals.setdefault(vidx, [0.0, 0.0, 0.0])
            normals[vidx][0] += n[0] * area
            normals[vidx][1] += n[1] * area
            normals[vidx][2] += n[2] * area
    result = {}
    for vidx, acc in normals.items():
        d = math.sqrt(sum(x * x for x in acc))
        if d < 1e-12:
            d = 1.0
        result[vidx] = (acc[0] / d, acc[1] / d, acc[2] / d)
    return triangles, result

def export_smd(out_path):
    lines = []
    lines.append("version 1")
    lines.append("nodes")
    lines.append('0 "root" -1')
    lines.append("end")
    lines.append("skeleton")
    lines.append("time 0")
    lines.append("0 0 0 0 0 0 0")
    lines.append("end")
    lines.append("triangles")
    depsgraph = bpy.context.evaluated_depsgraph_get()
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for obj in objs:
        mesh = obj.evaluated_get(depsgraph).to_mesh()
        if not mesh or not mesh.vertices:
            continue
        triangles, normal_map = compute_smooth_normals(mesh, depsgraph)
        # group triangles by material
        # We need material for each polygon, so re-derive triangles with material info
        # Re-iterate polygons to keep material association
        for poly in mesh.polygons:
            if poly.material_index < 0 or poly.material_index >= len(mesh.materials):
                continue
            mat_name = mesh.materials[poly.material_index].name
            idx = list(poly.vertices)
            if len(idx) < 3:
                continue
            for i in range(1, len(idx) - 1):
                v0, v1, v2 = idx[0], idx[i], idx[i + 1]
                # face normal from cross product (for stability fallback)
                p0 = mesh.vertices[v0].co
                p1 = mesh.vertices[v1].co
                p2 = mesh.vertices[v2].co
                u = (p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2])
                v = (p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2])
                fn = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                d = math.sqrt(sum(x * x for x in fn))
                if d < 1e-8:
                    continue
                fn = tuple(x / d for x in fn)
                # pick normal per vertex; averaged normal if available else face normal
                lines.append(mat_name)
                for v_ in (v0, v1, v2):
                    nn = normal_map.get(v_, fn)
                    vv = mesh.vertices[v_].co
                    lines.append("0 " + " ".join(f"{q:.6f}" for q in (*vv, *nn, 0.0, 0.0)) + " 1 0 1")
    lines.append("end")
    with open(out_path, "w", encoding="ascii", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("SMD written:", out_path, "lines:", len(lines))

def build_v1():
    """CYAN CORE - standard chip with inset glass panel and cyan glow."""
    reset_scene()
    add_bevel_box(45, 45, -3, 1.5, 3.0, 4, "chassis")
    add_bevel_box(43.6, 43.6, 1.3, 1.95, 2.8, 3, "gold")
    add_bevel_box(39, 39, 1.85, 2.45, 2.0, 3, "board")
    add_bevel_box(24, 22, 2.45, 2.75, 1.2, 2, "ceramic")
    add_bevel_box(23.4, 21.4, 2.75, 2.9, 1.0, 2, "cyan")
    # glass dome center panel
    add_cylinder(5.0, 2.9, 3.3, "glass", seg=32)
    # glowing cyan core
    add_cylinder(3.4, 3.3, 3.7, "cyan", seg=32)
    # gold corner studs
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_cylinder(1.5, 1.95, 2.5, "gold", x=sx * 17.5, y=sy * 17.5, seg=16)
            add_cylinder(0.85, 2.5, 2.65, "cyan", x=sx * 17.5, y=sy * 17.5, seg=12)
    # gold edge strips
    for side in (-1, 1):
        add_bevel_box(2.6, 30, 1.85, 2.3, 0.5, 2, "gold", x=side * 18.0, y=0.0)
    return os.path.join(get_out_dir(), "python_chip_v1.smd")

def build_v2():
    """AMBER VAULT - low, wide vault with amber glow."""
    reset_scene()
    add_bevel_box(45, 45, -3, 0.9, 2.6, 4, "chassis")
    add_bevel_box(44, 44, 0.7, 1.5, 2.4, 3, "gold")
    add_bevel_box(40, 42, 1.4, 2.05, 2.0, 3, "board")
    add_bevel_box(30, 26, 2.05, 2.5, 1.4, 2, "ceramic")
    add_bevel_box(29, 25, 2.5, 2.85, 1.2, 2, "amber")
    # vault ridge
    add_bevel_box(34, 8, 2.85, 3.2, 1.0, 2, "gold")
    # wide glowing band
    add_bevel_box(18, 22, 2.85, 3.05, 0.8, 2, "amber")
    # corner studs
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_cylinder(1.7, 1.4, 2.2, "gold", x=sx * 16.5, y=sy * 16.5, seg=16)
            add_cylinder(0.9, 2.2, 2.4, "amber", x=sx * 16.5, y=sy * 16.5, seg=12)
    return os.path.join(get_out_dir(), "python_chip_v2.smd")

def build_v3():
    """GOLD EDGE - thin plaque with gold rails."""
    reset_scene()
    add_bevel_box(45, 45, -3, 0.7, 2.4, 4, "chassis")
    add_bevel_box(43.4, 43.4, 0.5, 1.05, 2.2, 3, "gold")
    add_bevel_box(38, 38, 0.95, 1.45, 1.8, 3, "board")
    add_bevel_box(24, 22, 1.45, 1.9, 1.2, 2, "ceramic")
    add_bevel_box(23, 21, 1.9, 2.15, 1.0, 2, "cyan")
    add_cylinder(4.5, 2.15, 2.75, "glass", seg=32)
    # thin side rails
    for side in (-1, 1):
        add_bevel_box(2.8, 32, 0.5, 1.4, 0.6, 2, "gold", x=side * 18.5, y=0.0)
    # corner studs
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_cylinder(1.4, 0.95, 1.55, "bezel", x=sx * 16.5, y=sy * 16.5, seg=16)
            add_cylinder(0.7, 1.55, 1.75, "cyan", x=sx * 16.5, y=sy * 16.5, seg=12)
    return os.path.join(get_out_dir(), "python_chip_v3.smd")

def build_v4():
    """SILVER WHITE - tall tower with fins and glass crown."""
    reset_scene()
    add_bevel_box(45, 45, -3, 1.3, 2.8, 4, "chassis")
    add_bevel_box(43.2, 43.2, 1.1, 1.9, 2.6, 3, "gold")
    add_bevel_box(38.5, 38.5, 1.8, 2.5, 1.9, 3, "board")
    # tall ceramic totem
    add_bevel_box(24, 22, 2.5, 6.8, 1.3, 3, "ceramic")
    add_bevel_box(23, 21, 6.8, 7.15, 1.0, 2, "cyan")
    add_bevel_box(21.5, 19.5, 7.15, 7.9, 0.85, 2, "glass")
    # vertical fins
    for side in (-1, 1):
        add_bevel_box(28, 2.6, 1.8, 4.8, 0.5, 2, "bezel", y=side * 12.0)
        for i in range(9):
            add_bevel_box(1.5, 3.0, 4.8, 5.7, 0.2, 2, "chassis", x=-11.0 + i * 2.75, y=side * 12.0)
    # corner pylons
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_bevel_box(4.2, 4.2, 1.8, 4.6, 0.6, 3, "bezel", x=sx * 15.5, y=sy * 15.5)
            add_bevel_box(2.6, 2.6, 4.6, 4.95, 0.4, 2, "cyan", x=sx * 15.5, y=sy * 15.5)
    # gold crest
    add_bevel_box(18, 2.0, 1.8, 2.4, 0.3, 2, "gold")
    return os.path.join(get_out_dir(), "python_chip_v4.smd")

def main():
    builders = {"v1": build_v1, "v2": build_v2, "v3": build_v3, "v4": build_v4}
    for kind, build in builders.items():
        out_path = build()
        export_smd(out_path)

if __name__ == "__main__":
    main()
