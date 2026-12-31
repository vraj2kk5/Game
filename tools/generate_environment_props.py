import bpy
import bmesh
import math
import os
import random
from mathutils import Vector, Matrix, Euler

OUT_DIR = r"C:\Users\Asus\OneDrive\Desktop\Game\godot-project\assets\environment\generated"
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.7, metallic=0.0, emission=None, emission_strength=0.0):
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


def add_icosphere(bm, radius, subdivisions, center, scale=(1.0, 1.0, 1.0), mat_idx=0):
    mat = (
        Matrix.Translation(Vector(center))
        @ Matrix.Diagonal(Vector((scale[0], scale[1], scale[2], 1.0)))
    )
    ret = bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius, matrix=mat)
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def finish_mesh(name, bm, materials, smooth=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in materials:
        mesh.materials.append(m)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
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


def build_canopy_tree():
    reset_scene()
    bark = make_mat("Bark", (0.19, 0.12, 0.08), roughness=0.94)
    leaf1 = make_mat("LeafDark", (0.08, 0.19, 0.06), roughness=0.88)
    leaf2 = make_mat("LeafMid", (0.12, 0.24, 0.08), roughness=0.84)
    bm = bmesh.new()
    # Trunk and 3 primary branches
    add_cylinder(bm, 0.34, 0.19, 3.6, 8, (0, 0, 1.8), mat_idx=0)
    add_cylinder(bm, 0.15, 0.08, 2.5, 6, (0.75, 0.3, 3.8), mat_idx=0, rot_euler=(-0.3, 0.58, 0.2))
    add_cylinder(bm, 0.15, 0.08, 2.4, 6, (-0.75, -0.25, 3.7), mat_idx=0, rot_euler=(0.25, -0.60, 0.0))
    add_cylinder(bm, 0.14, 0.07, 2.2, 6, (0.0, -0.7, 3.9), mat_idx=0, rot_euler=(0.55, 0.08, 0.0))
    clusters = [
        ((0.0, 0.0, 5.4), 2.1, (1.25, 1.15, 0.78), 1),
        ((1.4, 0.5, 4.7), 1.55, (1.15, 1.0, 0.74), 2),
        ((-1.3, -0.45, 4.6), 1.65, (1.15, 1.05, 0.76), 1),
        ((0.2, -1.3, 4.8), 1.50, (1.05, 1.0, 0.72), 2),
        ((-0.5, 1.2, 5.0), 1.45, (1.0, 1.05, 0.74), 2),
        ((0.35, 0.2, 6.5), 1.35, (1.1, 1.0, 0.68), 2),
        ((0.9, -0.8, 5.6), 1.15, (1.0, 1.0, 0.70), 1),
    ]
    for pos, r, sc, mi in clusters:
        add_icosphere(bm, r, 2, pos, sc, mi)
    # Displace foliage vertices organically so tree crowns look natural and leafy rather than smooth balls
    rng = random.Random(4201)
    for v in bm.verts:
        if v.co.z > 3.1:
            jitter = rng.uniform(0.84, 1.18)
            v.co.x *= 1.0 + (jitter - 1.0) * 0.45
            v.co.y *= 1.0 + (rng.uniform(0.84, 1.18) - 1.0) * 0.45
            v.co.z += rng.uniform(-0.22, 0.22)
    finish_mesh("IndianCanopyTree", bm, [bark, leaf1, leaf2], smooth=False)
    export_glb(os.path.join(OUT_DIR, "indian_tree_canopy.glb"))


def build_palm_tree():
    reset_scene()
    trunk_mat = make_mat("PalmTrunk", (0.31, 0.24, 0.18), roughness=0.9)
    frond_mat = make_mat("PalmFrond", (0.14, 0.30, 0.11), roughness=0.72)
    bm = bmesh.new()
    segs = 7
    cx, cy, cz = 0.0, 0.0, 0.0
    for i in range(segs):
        r1 = 0.24 - i * 0.015
        r2 = r1 - 0.015
        tilt = 0.04 * i
        nx = cx + math.sin(tilt) * 0.45
        nz = cz + 0.92
        add_cylinder(bm, r1, r2, 0.98, 8, ((cx + nx) * 0.5, cy, (cz + nz) * 0.5), 0, (0.0, tilt * 0.45, 0.0))
        cx, cz = nx, nz
    # Crown fronds radiating outward
    for k in range(9):
        ang = k * (math.tau / 9.0)
        dx = math.cos(ang)
        dy = math.sin(ang)
        add_box(bm, (2.2, 0.34, 0.06), (cx + dx * 1.1, cy + dy * 1.1, cz + 0.15), 1, (0.0, 0.22, ang))
        add_box(bm, (1.6, 0.26, 0.05), (cx + dx * 2.5, cy + dy * 2.5, cz - 0.35), 1, (0.0, 0.58, ang))
    finish_mesh("IndianPalmTree", bm, [trunk_mat, frond_mat], smooth=False)
    export_glb(os.path.join(OUT_DIR, "indian_palm_tree.glb"))


def build_highway_gantry():
    reset_scene()
    steel = make_mat("GalvSteel", (0.58, 0.61, 0.64), roughness=0.42, metallic=0.82)
    green_board = make_mat("NHGreen", (0.04, 0.32, 0.17), roughness=0.35)
    white_border = make_mat("SignWhite", (0.92, 0.94, 0.92), roughness=0.35)
    yellow_stripe = make_mat("HazardYellow", (0.94, 0.72, 0.08), roughness=0.4)
    bm = bmesh.new()
    span = 16.5
    # Two side legs + truss crossbeam (aligned along X span, height Z in Blender -> Y in Godot)
    for sx in (-span * 0.5, span * 0.5):
        add_cylinder(bm, 0.22, 0.20, 6.8, 10, (sx, 0.0, 3.4), 0)
        add_box(bm, (0.75, 0.75, 0.45), (sx, 0.0, 0.22), 3)
    add_box(bm, (span + 0.8, 0.35, 0.45), (0.0, 0.0, 6.55), 0)
    add_box(bm, (span + 0.8, 0.35, 0.35), (0.0, 0.0, 5.85), 0)
    # Three directional sign panels
    for px in (-4.4, 0.0, 4.4):
        add_box(bm, (3.6, 0.14, 1.85), (px, -0.22, 5.65), 1)
        add_box(bm, (3.4, 0.16, 0.12), (px, -0.24, 6.45), 2)
        add_box(bm, (3.4, 0.16, 0.12), (px, -0.24, 4.85), 2)
        add_box(bm, (2.2, 0.17, 0.22), (px, -0.25, 5.85), 2)
        add_box(bm, (1.6, 0.17, 0.16), (px, -0.25, 5.35), 2)
    finish_mesh("IndianHighwayGantry", bm, [steel, green_board, white_border, yellow_stripe])
    export_glb(os.path.join(OUT_DIR, "indian_highway_gantry.glb"))


def build_petrol_station():
    reset_scene()
    red_brand = make_mat("FuelRed", (0.82, 0.11, 0.10), roughness=0.35)
    blue_stripe = make_mat("FuelBlue", (0.08, 0.22, 0.56), roughness=0.35)
    white_clean = make_mat("CleanWhite", (0.91, 0.92, 0.93), roughness=0.45)
    concrete = make_mat("ConcretePad", (0.52, 0.53, 0.51), roughness=0.88)
    dark_metal = make_mat("DarkMetal", (0.14, 0.16, 0.18), roughness=0.42, metallic=0.7)
    glass = make_mat("ShopGlass", (0.18, 0.34, 0.44), roughness=0.12, metallic=0.4, emission=(0.3, 0.45, 0.55), emission_strength=0.4)
    screen_glow = make_mat("PumpScreen", (0.85, 0.95, 0.98), roughness=0.2, emission=(0.75, 0.95, 0.88), emission_strength=1.4)
    bm = bmesh.new()

    # Raised concrete forecourt & islands
    add_box(bm, (16.0, 22.0, 0.24), (0, 0, 0.12), 3)
    add_box(bm, (2.2, 8.5, 0.38), (-3.0, 0.0, 0.19), 3)
    add_box(bm, (2.2, 8.5, 0.38), (3.0, 0.0, 0.19), 3)
    # Canopy + fascia stripe + pillars
    add_box(bm, (13.5, 17.5, 0.65), (0, 0, 5.2), 2)
    add_box(bm, (13.7, 17.7, 0.32), (0, 0, 5.55), 0)
    add_box(bm, (13.75, 17.75, 0.14), (0, 0, 5.22), 1)
    for px in (-3.0, 3.0):
        for py in (-5.8, 5.8):
            add_box(bm, (0.55, 0.55, 5.0), (px, py, 2.5), 2)
    # 4 Fuel Dispensers with screens & nozzles
    for px in (-3.0, 3.0):
        for py in (-2.2, 2.2):
            add_box(bm, (0.95, 0.65, 1.75), (px, py, 1.25), 0)
            add_box(bm, (0.98, 0.68, 0.55), (px, py, 1.75), 2)
            add_box(bm, (0.52, 0.70, 0.26), (px, py, 1.55), 6)
            add_box(bm, (0.14, 0.16, 1.1), (px + 0.54, py, 1.1), 4)
    # Convenience shop behind pump
    add_box(bm, (4.8, 12.0, 3.6), (-7.2, 0.0, 1.8), 2)
    add_box(bm, (5.0, 12.2, 0.45), (-7.2, 0.0, 3.7), 0)
    add_box(bm, (0.18, 7.6, 2.3), (-4.75, 0.0, 1.45), 5)
    # Price Totem Sign at roadside corner
    add_box(bm, (1.4, 0.5, 6.2), (6.8, -8.5, 3.1), 1)
    add_box(bm, (1.2, 0.54, 1.6), (6.8, -8.5, 4.8), 6)

    finish_mesh("IndianPetrolStation", bm, [red_brand, blue_stripe, white_clean, concrete, dark_metal, glass, screen_glow])
    export_glb(os.path.join(OUT_DIR, "indian_petrol_station.glb"))


def build_ev_hub():
    reset_scene()
    ev_teal = make_mat("EVTeal", (0.05, 0.58, 0.48), roughness=0.35)
    charcoal = make_mat("EVCharcoal", (0.14, 0.16, 0.19), roughness=0.45, metallic=0.6)
    solar = make_mat("SolarBlue", (0.06, 0.12, 0.28), roughness=0.2, metallic=0.65)
    pad = make_mat("EVPad", (0.45, 0.48, 0.47), roughness=0.85)
    led = make_mat("EVGlow", (0.18, 0.95, 0.72), roughness=0.2, emission=(0.15, 0.95, 0.72), emission_strength=1.8)
    bm = bmesh.new()
    add_box(bm, (10.5, 15.0, 0.20), (0, 0, 0.10), 3)
    # Solar canopy
    add_box(bm, (9.0, 13.0, 0.25), (0, 0, 4.35), 1, (0.0, 0.08, 0.0))
    add_box(bm, (8.6, 12.6, 0.12), (0, 0, 4.52), 2, (0.0, 0.08, 0.0))
    for px in (-2.8, 2.8):
        for py in (-4.8, 4.8):
            add_cylinder(bm, 0.20, 0.18, 4.3, 10, (px, py, 2.15), 1)
    # 4 DC fast-charger kiosks with glowing accent bars
    for py in (-4.2, -1.4, 1.4, 4.2):
        add_box(bm, (0.65, 0.85, 2.05), (-3.1, py, 1.12), 1)
        add_box(bm, (0.70, 0.50, 0.45), (-3.1, py, 1.65), 0)
        add_box(bm, (0.72, 0.10, 1.6), (-3.1, py, 1.1), 4)
        add_cylinder(bm, 0.08, 0.08, 0.85, 8, (-2.2, py, 0.52), 0)
    finish_mesh("IndianEVHub", bm, [ev_teal, charcoal, solar, pad, led])
    export_glb(os.path.join(OUT_DIR, "indian_ev_hub.glb"))


def build_dhaba_building():
    reset_scene()
    stucco = make_mat("WarmStucco", (0.78, 0.67, 0.52), roughness=0.86)
    terracotta = make_mat("TerracottaTrim", (0.64, 0.26, 0.16), roughness=0.72)
    concrete = make_mat("RoofGrey", (0.48, 0.49, 0.47), roughness=0.88)
    window_lit = make_mat("WindowWarm", (0.28, 0.24, 0.18), roughness=0.18, emission=(0.95, 0.72, 0.36), emission_strength=0.65)
    dark_trim = make_mat("IronTrim", (0.14, 0.15, 0.17), roughness=0.5, metallic=0.6)
    bm = bmesh.new()
    # Two-storey roadside Indian building with shopfront overhang, balcony & parapet
    add_box(bm, (9.5, 11.5, 6.8), (0, 0, 3.4), 0)
    add_box(bm, (10.1, 12.1, 0.45), (0, 0, 6.9), 2)
    add_box(bm, (10.1, 12.1, 0.65), (0, 0, 7.45), 1)
    # Front awning + pillars
    add_box(bm, (2.6, 11.2, 0.22), (5.8, 0.0, 3.15), 1, (0.0, 0.16, 0.0))
    for py in (-4.8, 0.0, 4.8):
        add_box(bm, (0.28, 0.28, 3.1), (6.7, py, 1.55), 0)
    # Balcony & windows
    add_box(bm, (1.5, 9.5, 0.22), (5.4, 0.0, 3.65), 2)
    add_box(bm, (0.12, 9.5, 0.9), (6.1, 0.0, 4.2), 4)
    for wy in (-3.2, 0.0, 3.2):
        add_box(bm, (0.18, 1.8, 1.45), (4.76, wy, 5.15), 3)
        add_box(bm, (0.18, 2.2, 1.9), (4.76, wy, 1.45), 3)
    # Rooftop water tank
    add_cylinder(bm, 0.72, 0.72, 1.4, 12, (-2.2, 2.5, 7.8), 4)
    finish_mesh("IndianDhabaBuilding", bm, [stucco, terracotta, concrete, window_lit, dark_trim])
    export_glb(os.path.join(OUT_DIR, "indian_dhaba_building.glb"))


def build_grass_tuft():
    reset_scene()
    grass = make_mat("DryGrass", (0.29, 0.36, 0.14), roughness=0.88)
    bm = bmesh.new()
    for ang in (0.0, 1.05, 2.1):
        add_box(bm, (0.95, 0.04, 0.48), (0.0, 0.0, 0.24), 0, (0.08, 0.0, ang))
    finish_mesh("GrassTuft", bm, [grass])
    export_glb(os.path.join(OUT_DIR, "grass_tuft.glb"))


if __name__ == "__main__":
    build_canopy_tree()
    build_palm_tree()
    build_highway_gantry()
    build_petrol_station()
    build_ev_hub()
    build_dhaba_building()
    build_grass_tuft()
    print("GENERATED_ENVIRONMENT_PROPS_OK")
