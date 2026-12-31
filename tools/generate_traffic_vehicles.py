import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"C:\Users\Asus\OneDrive\Desktop\Game\godot-project\assets\traffic"
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.5, metallic=0.1, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(bm, size, center, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
    sx, sy, sz = size
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal(Vector((sx, sy, sz, 1.0)))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def add_wheel(bm, radius, width, center, tire_idx=0, rim_idx=1):
    # Wheel axle along X axis in Blender before glTF export (-Y forward in Blender -> -Z forward in Godot)
    add_cylinder(bm, radius, radius, width, 16, center, tire_idx, (0.0, math.pi * 0.5, 0.0))
    add_cylinder(bm, radius * 0.56, radius * 0.56, width + 0.02, 12, center, rim_idx, (0.0, math.pi * 0.5, 0.0))


def add_cylinder(bm, radius1, radius2, depth, segments, center, mat_idx=0, rot_euler=(0.0, 0.0, 0.0)):
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    )
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat,
    )
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def finish_mesh(name, bm, materials):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in materials:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def export_glb(filepath):
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
    )


# Vehicle convention for glTF (-Y forward in Blender = -Z forward in Godot!)
def build_autorickshaw():
    reset_scene()
    yellow = make_mat("AutoYellow", (0.94, 0.72, 0.05), roughness=0.35, metallic=0.2)
    black_canopy = make_mat("AutoCanopy", (0.11, 0.12, 0.13), roughness=0.72)
    glass = make_mat("AutoGlass", (0.62, 0.78, 0.86), roughness=0.1, metallic=0.2)
    tire = make_mat("Rubber", (0.07, 0.07, 0.08), roughness=0.88)
    steel = make_mat("Steel", (0.65, 0.67, 0.70), roughness=0.35, metallic=0.75)
    headlamp = make_mat("Headlamp", (1.0, 0.96, 0.82), emission=(1.0, 0.95, 0.78), emission_strength=1.2)
    taillamp = make_mat("Taillamp", (0.85, 0.06, 0.04), emission=(0.85, 0.06, 0.04), emission_strength=0.9)
    bm = bmesh.new()

    # Lower body chassis & rear cab
    add_box(bm, (1.28, 0.62, 1.45), (0.0, 0.30, 0.56), 0)
    add_box(bm, (0.92, 1.15, 0.55), (0.0, -0.58, 0.52), 0)
    add_box(bm, (1.26, 0.45, 0.92), (0.0, 0.80, 0.88), 0)
    # Canopy top & rear fabric flap
    add_box(bm, (1.30, 1.65, 0.14), (0.0, 0.25, 1.62), 1)
    add_box(bm, (1.26, 0.18, 0.74), (0.0, 1.00, 1.24), 1)
    # Windshield frame & front cowl
    add_box(bm, (1.04, 0.08, 0.56), (0.0, -0.62, 1.28), 2, (-0.18, 0.0, 0.0))
    add_box(bm, (0.08, 0.08, 0.78), (-0.54, -0.56, 1.26), 1)
    add_box(bm, (0.08, 0.08, 0.78), (0.54, -0.56, 1.26), 1)
    # Driver & passenger seats
    add_box(bm, (0.52, 0.44, 0.16), (0.0, -0.15, 0.52), 1)
    add_box(bm, (1.06, 0.48, 0.20), (0.0, 0.58, 0.58), 1)
    # Lights & Mudguards
    add_cylinder(bm, 0.11, 0.11, 0.08, 12, (0.0, -1.16, 0.62), 5, (math.pi * 0.5, 0.0, 0.0))
    add_box(bm, (0.14, 0.05, 0.14), (-0.48, 1.04, 0.58), 6)
    add_box(bm, (0.14, 0.05, 0.14), (0.48, 1.04, 0.58), 6)
    # 3 Wheels
    add_wheel(bm, 0.23, 0.14, (0.0, -0.92, 0.23), 3, 4)
    add_wheel(bm, 0.23, 0.14, (-0.58, 0.76, 0.23), 3, 4)
    add_wheel(bm, 0.23, 0.14, (0.58, 0.76, 0.23), 3, 4)

    finish_mesh("IndianAutoRickshaw", bm, [yellow, black_canopy, glass, tire, steel, headlamp, taillamp])
    export_glb(os.path.join(OUT_DIR, "traffic_autorickshaw.glb"))


def build_city_bus():
    reset_scene()
    bus_red = make_mat("BusRed", (0.78, 0.11, 0.12), roughness=0.35, metallic=0.2)
    cream = make_mat("BusCream", (0.90, 0.87, 0.78), roughness=0.45)
    window = make_mat("BusGlass", (0.16, 0.24, 0.30), roughness=0.12, metallic=0.35)
    tire = make_mat("Rubber", (0.07, 0.07, 0.08), roughness=0.88)
    steel = make_mat("Steel", (0.64, 0.66, 0.68), roughness=0.35, metallic=0.75)
    headlamp = make_mat("Headlamp", (1.0, 0.96, 0.82), emission=(1.0, 0.95, 0.78), emission_strength=1.2)
    taillamp = make_mat("Taillamp", (0.88, 0.06, 0.04), emission=(0.88, 0.06, 0.04), emission_strength=1.0)
    bm = bmesh.new()

    # Main hull & cream belt stripe
    add_box(bm, (2.42, 9.20, 2.35), (0.0, 0.0, 1.55), 0)
    add_box(bm, (2.44, 9.22, 0.68), (0.0, 0.0, 1.52), 1)
    add_box(bm, (2.36, 9.05, 0.32), (0.0, 0.0, 2.86), 1)
    # Continuous glass window belt + windshield + destination display
    add_box(bm, (2.45, 7.90, 0.82), (0.0, 0.15, 2.18), 2)
    add_box(bm, (2.22, 0.12, 1.15), (0.0, -4.58, 2.02), 2)
    add_box(bm, (1.45, 0.08, 0.26), (0.0, -4.60, 2.72), 5)
    # Bumpers & roof AC vents
    add_box(bm, (2.46, 0.25, 0.34), (0.0, -4.58, 0.50), 4)
    add_box(bm, (2.46, 0.25, 0.34), (0.0, 4.58, 0.50), 4)
    for ry in (-2.0, 1.5):
        add_box(bm, (1.45, 1.65, 0.22), (0.0, ry, 3.12), 1)
    # Headlights & tail lights
    for lx in (-0.88, 0.88):
        add_box(bm, (0.34, 0.08, 0.22), (lx, -4.61, 0.86), 5)
        add_box(bm, (0.28, 0.08, 0.42), (lx, 4.61, 0.98), 6)
    # 4 heavy wheels
    for wy in (-2.95, 2.85):
        for wx in (-1.08, 1.08):
            add_wheel(bm, 0.46, 0.28, (wx, wy, 0.46), 3, 4)

    finish_mesh("IndianCityBus", bm, [bus_red, cream, window, tire, steel, headlamp, taillamp])
    export_glb(os.path.join(OUT_DIR, "traffic_city_bus.glb"))


def build_cargo_truck():
    reset_scene()
    cab_blue = make_mat("TruckBlue", (0.14, 0.34, 0.62), roughness=0.38, metallic=0.25)
    cargo_ochre = make_mat("CargoBody", (0.76, 0.44, 0.14), roughness=0.72)
    tarp = make_mat("TruckTarp", (0.24, 0.34, 0.24), roughness=0.88)
    window = make_mat("CabGlass", (0.16, 0.24, 0.30), roughness=0.12, metallic=0.35)
    tire = make_mat("Rubber", (0.07, 0.07, 0.08), roughness=0.88)
    steel = make_mat("Steel", (0.48, 0.50, 0.52), roughness=0.45, metallic=0.75)
    headlamp = make_mat("Headlamp", (1.0, 0.96, 0.82), emission=(1.0, 0.95, 0.78), emission_strength=1.2)
    taillamp = make_mat("Taillamp", (0.88, 0.06, 0.04), emission=(0.88, 0.06, 0.04), emission_strength=1.0)
    bm = bmesh.new()

    # Chassis rails
    add_box(bm, (1.85, 7.20, 0.28), (0.0, 0.10, 0.62), 5)
    # Forward cab
    add_box(bm, (2.25, 2.05, 1.85), (0.0, -2.55, 1.55), 0)
    add_box(bm, (2.05, 0.10, 0.74), (0.0, -3.56, 2.02), 3)
    add_box(bm, (2.30, 0.22, 0.32), (0.0, -3.60, 0.55), 5)
    # Rear decorated cargo box + canvas tarp roof
    add_box(bm, (2.36, 4.90, 1.75), (0.0, 1.15, 1.65), 1)
    add_box(bm, (2.32, 4.86, 0.55), (0.0, 1.15, 2.75), 2)
    for lx in (-0.84, 0.84):
        add_box(bm, (0.30, 0.08, 0.18), (lx, -3.58, 0.88), 6)
        add_box(bm, (0.28, 0.08, 0.20), (lx, 3.62, 0.78), 7)
    # 6 wheels (front steer + dual rear axle feel)
    for wy in (-2.45, 1.35, 2.45):
        for wx in (-1.04, 1.04):
            add_wheel(bm, 0.44, 0.26, (wx, wy, 0.44), 4, 5)

    finish_mesh("IndianCargoTruck", bm, [cab_blue, cargo_ochre, tarp, window, tire, steel, headlamp, taillamp])
    export_glb(os.path.join(OUT_DIR, "traffic_cargo_truck.glb"))


def build_motorcycle():
    reset_scene()
    tank_red = make_mat("BikeRed", (0.76, 0.11, 0.12), roughness=0.28, metallic=0.4)
    dark = make_mat("BikeDark", (0.10, 0.11, 0.13), roughness=0.55, metallic=0.5)
    tire = make_mat("Rubber", (0.07, 0.07, 0.08), roughness=0.88)
    chrome = make_mat("Chrome", (0.82, 0.84, 0.86), roughness=0.18, metallic=0.9)
    headlamp = make_mat("Headlamp", (1.0, 0.96, 0.82), emission=(1.0, 0.95, 0.78), emission_strength=1.2)
    taillamp = make_mat("Taillamp", (0.88, 0.06, 0.04), emission=(0.88, 0.06, 0.04), emission_strength=0.9)
    bm = bmesh.new()

    add_box(bm, (0.34, 0.65, 0.34), (0.0, -0.18, 0.78), 0)
    add_box(bm, (0.28, 0.72, 0.16), (0.0, 0.38, 0.76), 1)
    add_box(bm, (0.32, 0.55, 0.42), (0.0, 0.05, 0.46), 3)
    add_box(bm, (0.74, 0.08, 0.08), (0.0, -0.45, 0.98), 3)
    add_cylinder(bm, 0.06, 0.06, 0.75, 8, (0.0, -0.58, 0.66), 3, (0.35, 0.0, 0.0))
    add_cylinder(bm, 0.09, 0.09, 0.08, 10, (0.0, -0.66, 0.86), 4, (math.pi * 0.5, 0.0, 0.0))
    add_box(bm, (0.14, 0.06, 0.10), (0.0, 0.78, 0.78), 5)
    add_wheel(bm, 0.30, 0.10, (0.0, -0.68, 0.30), 2, 3)
    add_wheel(bm, 0.30, 0.10, (0.0, 0.66, 0.30), 2, 3)

    finish_mesh("IndianMotorcycle", bm, [tank_red, dark, tire, chrome, headlamp, taillamp])
    export_glb(os.path.join(OUT_DIR, "traffic_motorcycle.glb"))


if __name__ == "__main__":
    build_autorickshaw()
    build_city_bus()
    build_cargo_truck()
    build_motorcycle()
    print("GENERATED_TRAFFIC_MODELS_OK")
