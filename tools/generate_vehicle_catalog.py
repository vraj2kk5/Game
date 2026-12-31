import bpy
import bmesh
import math
import os
from mathutils import Vector, Matrix, Euler

GLB_DIR = r"C:\Users\Asus\OneDrive\Desktop\Game\godot-project\assets\vehicles\catalog"
RES_DIR = r"C:\Users\Asus\OneDrive\Desktop\Game\godot-project\resources\vehicles"
os.makedirs(GLB_DIR, exist_ok=True)
os.makedirs(RES_DIR, exist_ok=True)

# 30 Blender-generated distinct vehicles + 3 existing CC0 GLBs = 33 total distinct vehicles
CATALOG = [
    # Hatchbacks (4)
    {"id": "breeze_hatch_gl", "name": "Breeze City Hatch", "cat": "hatchback", "dims": (1.74, 1.50, 3.68), "wb": 2.42, "wr": 0.30, "mass": 960.0, "drive": 0, "torque": 135.0, "idle": 820.0, "red": 6200.0, "gears": [3.55, 2.05, 1.38, 0.98, 0.78], "ev": False, "cyl": 3, "grip": 1.32, "color": (0.14, 0.44, 0.78), "freq": 1.15},
    {"id": "swiftline_rs", "name": "SwiftLine RS Turbo", "cat": "hatchback", "dims": (1.78, 1.46, 3.84), "wb": 2.48, "wr": 0.31, "mass": 1060.0, "drive": 0, "torque": 215.0, "idle": 880.0, "red": 6800.0, "gears": [3.50, 2.12, 1.44, 1.04, 0.82, 0.69], "ev": False, "cyl": 4, "grip": 1.44, "color": (0.86, 0.14, 0.14), "freq": 1.08},
    {"id": "altria_turbo", "name": "Altria Touring Hatch", "cat": "hatchback", "dims": (1.80, 1.49, 3.96), "wb": 2.52, "wr": 0.31, "mass": 1140.0, "drive": 0, "torque": 195.0, "idle": 800.0, "red": 6400.0, "gears": [3.48, 2.08, 1.40, 1.00, 0.80], "ev": False, "cyl": 4, "grip": 1.38, "color": (0.76, 0.64, 0.12), "freq": 1.02},
    {"id": "micro_ev_city", "name": "VoltCity Micro EV", "cat": "hatchback", "dims": (1.68, 1.56, 3.35), "wb": 2.25, "wr": 0.28, "mass": 1080.0, "drive": 0, "torque": 190.0, "idle": 0.0, "red": 12000.0, "gears": [8.4], "ev": True, "cyl": 0, "grip": 1.30, "color": (0.12, 0.68, 0.56), "freq": 1.0},

    # Sedans (3 + 1 existing = 4)
    {"id": "desh_sedan", "name": "Desh Compact Sedan", "cat": "sedan", "dims": (1.78, 1.48, 3.99), "wb": 2.52, "wr": 0.31, "mass": 1160.0, "drive": 0, "torque": 165.0, "idle": 800.0, "red": 6300.0, "gears": [3.52, 2.06, 1.38, 1.00, 0.80], "ev": False, "cyl": 4, "grip": 1.34, "color": (0.85, 0.86, 0.88), "freq": 1.04},
    {"id": "civic_cruiser", "name": "Civic Grand Touring", "cat": "sedan", "dims": (1.86, 1.42, 4.58), "wb": 2.72, "wr": 0.33, "mass": 1390.0, "drive": 0, "torque": 255.0, "idle": 780.0, "red": 6800.0, "gears": [3.46, 2.15, 1.46, 1.05, 0.83, 0.68], "ev": False, "cyl": 4, "grip": 1.42, "color": (0.14, 0.26, 0.52), "freq": 1.0},
    {"id": "executive_v6", "name": "Meridian V6 Saloon", "cat": "sedan", "dims": (1.90, 1.45, 4.82), "wb": 2.86, "wr": 0.34, "mass": 1640.0, "drive": 1, "torque": 390.0, "idle": 720.0, "red": 6900.0, "gears": [3.65, 2.25, 1.52, 1.12, 0.86, 0.70], "ev": False, "cyl": 6, "grip": 1.45, "color": (0.20, 0.22, 0.26), "freq": 0.92},

    # Compact SUVs (4)
    {"id": "nexa_cross", "name": "Nexa Urban Cross", "cat": "compact_suv", "dims": (1.84, 1.62, 3.99), "wb": 2.54, "wr": 0.34, "mass": 1290.0, "drive": 0, "torque": 230.0, "idle": 820.0, "red": 6200.0, "gears": [3.60, 2.14, 1.42, 1.02, 0.82], "ev": False, "cyl": 4, "grip": 1.36, "color": (0.18, 0.42, 0.58), "freq": 0.96},
    {"id": "cretos_tourer", "name": "Cretos Highway SUV", "cat": "compact_suv", "dims": (1.86, 1.64, 4.32), "wb": 2.64, "wr": 0.35, "mass": 1440.0, "drive": 0, "torque": 275.0, "idle": 780.0, "red": 5800.0, "gears": [3.65, 2.18, 1.44, 1.04, 0.84, 0.70], "ev": False, "cyl": 4, "grip": 1.38, "color": (0.78, 0.79, 0.80), "freq": 0.90},
    {"id": "kush_gt", "name": "Kushal GT TSI", "cat": "compact_suv", "dims": (1.83, 1.60, 4.24), "wb": 2.65, "wr": 0.34, "mass": 1350.0, "drive": 0, "torque": 260.0, "idle": 820.0, "red": 6500.0, "gears": [3.55, 2.12, 1.42, 1.02, 0.81, 0.67], "ev": False, "cyl": 4, "grip": 1.43, "color": (0.72, 0.24, 0.14), "freq": 0.98},
    {"id": "ev_compact_suv", "name": "NexVolt EV Cross", "cat": "compact_suv", "dims": (1.86, 1.63, 4.18), "wb": 2.60, "wr": 0.34, "mass": 1590.0, "drive": 2, "torque": 340.0, "idle": 0.0, "red": 14000.0, "gears": [8.8], "ev": True, "cyl": 0, "grip": 1.42, "color": (0.10, 0.56, 0.44), "freq": 1.0},

    # Full-Size & Off-Road SUVs (4 + 1 existing = 5)
    {"id": "thar_trail_4x4", "name": "Dakota Trail 4x4", "cat": "offroad", "dims": (1.92, 1.84, 4.02), "wb": 2.48, "wr": 0.39, "mass": 1820.0, "drive": 2, "torque": 370.0, "idle": 740.0, "red": 5200.0, "gears": [4.10, 2.42, 1.56, 1.06, 0.84], "ev": False, "cyl": 4, "grip": 1.40, "color": (0.18, 0.28, 0.16), "freq": 0.82},
    {"id": "safari_overland", "name": "Safar Overland 7S", "cat": "suv_full", "dims": (1.96, 1.78, 4.68), "wb": 2.76, "wr": 0.37, "mass": 1960.0, "drive": 2, "torque": 395.0, "idle": 760.0, "red": 5400.0, "gears": [3.95, 2.34, 1.52, 1.04, 0.82], "ev": False, "cyl": 4, "grip": 1.37, "color": (0.12, 0.24, 0.44), "freq": 0.84},
    {"id": "fortuno_diesel", "name": "Fortuno Expedition V6", "cat": "suv_full", "dims": (1.98, 1.84, 4.82), "wb": 2.78, "wr": 0.39, "mass": 2180.0, "drive": 2, "torque": 500.0, "idle": 720.0, "red": 5000.0, "gears": [4.05, 2.38, 1.54, 1.06, 0.82, 0.68], "ev": False, "cyl": 6, "grip": 1.39, "color": (0.86, 0.86, 0.86), "freq": 0.78},
    {"id": "g_wagon_monolith", "name": "Monolith G-Offroad", "cat": "offroad", "dims": (2.02, 1.94, 4.72), "wb": 2.84, "wr": 0.40, "mass": 2440.0, "drive": 2, "torque": 640.0, "idle": 750.0, "red": 6200.0, "gears": [3.90, 2.35, 1.55, 1.08, 0.84, 0.68], "ev": False, "cyl": 8, "grip": 1.44, "color": (0.16, 0.17, 0.19), "freq": 0.76},

    # Pickup Trucks (3)
    {"id": "hilux_expedition", "name": "Kisan Crew Pickup 4x4", "cat": "pickup", "dims": (1.96, 1.82, 5.18), "wb": 3.08, "wr": 0.39, "mass": 2080.0, "drive": 2, "torque": 460.0, "idle": 740.0, "red": 5200.0, "gears": [4.08, 2.38, 1.54, 1.05, 0.82], "ev": False, "cyl": 4, "grip": 1.38, "color": (0.72, 0.22, 0.12), "freq": 0.80},
    {"id": "scorpio_workhorse", "name": "Shakti Utility Truck", "cat": "pickup", "dims": (1.90, 1.80, 4.92), "wb": 2.96, "wr": 0.38, "mass": 1950.0, "drive": 1, "torque": 380.0, "idle": 750.0, "red": 4800.0, "gears": [4.15, 2.40, 1.55, 1.05, 0.84], "ev": False, "cyl": 4, "grip": 1.32, "color": (0.82, 0.82, 0.80), "freq": 0.78},
    {"id": "ranger_raptor_x", "name": "Baja Raptor 4x4", "cat": "pickup", "dims": (2.08, 1.88, 5.26), "wb": 3.16, "wr": 0.42, "mass": 2290.0, "drive": 2, "torque": 580.0, "idle": 780.0, "red": 6400.0, "gears": [3.95, 2.32, 1.52, 1.04, 0.82, 0.67], "ev": False, "cyl": 6, "grip": 1.46, "color": (0.14, 0.36, 0.74), "freq": 0.85},

    # Sports & Hybrid Coupes (3 + 1 existing = 4)
    {"id": "apex_gt_coupe", "name": "Apex GT V8 Coupe", "cat": "sports", "dims": (1.96, 1.32, 4.48), "wb": 2.68, "wr": 0.35, "mass": 1480.0, "drive": 1, "torque": 540.0, "idle": 880.0, "red": 7600.0, "gears": [3.40, 2.15, 1.48, 1.08, 0.84, 0.68], "ev": False, "cyl": 8, "grip": 1.56, "color": (0.76, 0.10, 0.12), "freq": 0.90},
    {"id": "track_boxer_s", "name": "Berger Flat-6 S", "cat": "sports", "dims": (1.90, 1.28, 4.38), "wb": 2.48, "wr": 0.34, "mass": 1340.0, "drive": 1, "torque": 450.0, "idle": 920.0, "red": 8200.0, "gears": [3.42, 2.16, 1.50, 1.12, 0.88, 0.72], "ev": False, "cyl": 6, "grip": 1.62, "color": (0.90, 0.70, 0.08), "freq": 1.12},
    {"id": "hybrid_gt_tourer", "name": "Solstice Hybrid GT", "cat": "hybrid", "dims": (1.94, 1.34, 4.62), "wb": 2.74, "wr": 0.35, "mass": 1620.0, "drive": 2, "torque": 560.0, "idle": 750.0, "red": 7400.0, "gears": [3.45, 2.14, 1.46, 1.05, 0.82, 0.66], "ev": False, "cyl": 6, "grip": 1.54, "color": (0.14, 0.50, 0.44), "freq": 0.96},

    # Luxury & Hybrid Saloons (3)
    {"id": "zenith_limo_v8", "name": "Zenith LWB V8 Luxury", "cat": "luxury", "dims": (1.96, 1.48, 5.16), "wb": 3.06, "wr": 0.35, "mass": 1980.0, "drive": 2, "torque": 620.0, "idle": 680.0, "red": 6600.0, "gears": [3.60, 2.22, 1.50, 1.06, 0.82, 0.66], "ev": False, "cyl": 8, "grip": 1.48, "color": (0.09, 0.11, 0.15), "freq": 0.78},
    {"id": "e_class_hybrid", "name": "Aurelia Plug-In Hybrid", "cat": "hybrid", "dims": (1.90, 1.46, 4.92), "wb": 2.92, "wr": 0.34, "mass": 1840.0, "drive": 2, "torque": 510.0, "idle": 700.0, "red": 6400.0, "gears": [3.55, 2.20, 1.48, 1.04, 0.80, 0.64], "ev": False, "cyl": 4, "grip": 1.46, "color": (0.42, 0.46, 0.50), "freq": 0.88},
    {"id": "mayfair_v12", "name": "Sovereign V12 Prestige", "cat": "luxury", "dims": (2.00, 1.52, 5.34), "wb": 3.18, "wr": 0.36, "mass": 2360.0, "drive": 1, "torque": 780.0, "idle": 640.0, "red": 6400.0, "gears": [3.55, 2.18, 1.46, 1.04, 0.80, 0.64], "ev": False, "cyl": 12, "grip": 1.46, "color": (0.28, 0.12, 0.16), "freq": 0.72},

    # Supercars & Hyper EV (3)
    {"id": "stratos_v10", "name": "Vajra V10 Supercar", "cat": "supercar", "dims": (2.04, 1.18, 4.46), "wb": 2.66, "wr": 0.35, "mass": 1390.0, "drive": 2, "torque": 640.0, "idle": 980.0, "red": 8600.0, "gears": [3.35, 2.16, 1.52, 1.12, 0.88, 0.71], "ev": False, "cyl": 10, "grip": 1.72, "color": (0.92, 0.42, 0.04), "freq": 1.18},
    {"id": "valkyrie_track_r", "name": "Rudra V12 Track R", "cat": "supercar", "dims": (2.06, 1.15, 4.62), "wb": 2.74, "wr": 0.36, "mass": 1320.0, "drive": 1, "torque": 720.0, "idle": 1050.0, "red": 9000.0, "gears": [3.30, 2.14, 1.50, 1.10, 0.86, 0.69], "ev": False, "cyl": 12, "grip": 1.78, "color": (0.06, 0.46, 0.24), "freq": 1.24},
    {"id": "hyperion_ev_x", "name": "Hyperion Tri-Motor EV", "cat": "supercar", "dims": (2.04, 1.22, 4.58), "wb": 2.76, "wr": 0.36, "mass": 1760.0, "drive": 2, "torque": 820.0, "idle": 0.0, "red": 18000.0, "gears": [8.2], "ev": True, "cyl": 0, "grip": 1.74, "color": (0.16, 0.56, 0.88), "freq": 1.0},

    # Commercial Vehicles (3)
    {"id": "delivery_van_commercial", "name": "Vahan Express Van", "cat": "commercial_van", "dims": (2.02, 2.28, 5.15), "wb": 3.10, "wr": 0.36, "mass": 2350.0, "drive": 1, "torque": 420.0, "idle": 700.0, "red": 4400.0, "gears": [4.25, 2.48, 1.58, 1.08, 0.84], "ev": False, "cyl": 4, "grip": 1.32, "color": (0.86, 0.88, 0.90), "freq": 0.74},
    {"id": "cargo_truck_commercial", "name": "Bharati Heavy Hauler", "cat": "commercial_truck", "dims": (2.36, 2.95, 7.10), "wb": 4.20, "wr": 0.45, "mass": 5600.0, "drive": 1, "torque": 1150.0, "idle": 620.0, "red": 3200.0, "gears": [5.20, 3.15, 2.02, 1.38, 1.00, 0.78], "ev": False, "cyl": 6, "grip": 1.28, "color": (0.14, 0.34, 0.62), "freq": 0.62},
    {"id": "city_bus_commercial", "name": "MetroLink City Coach", "cat": "commercial_bus", "dims": (2.42, 3.05, 8.60), "wb": 5.10, "wr": 0.46, "mass": 7200.0, "drive": 1, "torque": 1350.0, "idle": 600.0, "red": 3000.0, "gears": [5.40, 3.25, 2.08, 1.42, 1.02, 0.80], "ev": False, "cyl": 6, "grip": 1.26, "color": (0.78, 0.12, 0.12), "freq": 0.58},
]


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color, roughness=0.4, metallic=0.1, emission=None, emission_strength=0.0):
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
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius1, radius2=radius2, depth=depth, matrix=mat)
    for v in ret["verts"]:
        for f in v.link_faces:
            f.material_index = mat_idx


def make_mesh_object(name, bm, materials, location=(0.0, 0.0, 0.0), parent=None):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.to_mesh(mesh)
    bm.free()
    for m in materials:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    bpy.context.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def build_vehicle(spec):
    reset_scene()
    vid = spec["id"]
    prefix = vid
    w, h, l = spec["dims"]
    wb = spec["wb"]
    wr = spec["wr"]
    cat = spec["cat"]
    col = spec["color"]
    is_comm = cat.startswith("commercial")

    paint = make_mat(f"{prefix}.paint", col, roughness=0.22, metallic=0.35)
    interior_mat = make_mat(f"{prefix}.interior", (0.18, 0.19, 0.21), roughness=0.72)
    seat_mat = make_mat(f"{prefix}.seat", (0.64, 0.56, 0.46), roughness=0.76)
    glass = make_mat(f"{prefix}.glass", (0.72, 0.84, 0.92), roughness=0.06, metallic=0.15)
    dark_trim = make_mat(f"{prefix}.plastic", (0.09, 0.10, 0.11), roughness=0.62)
    chrome = make_mat(f"{prefix}.chrome", (0.86, 0.88, 0.90), roughness=0.08, metallic=0.96)
    tire = make_mat(f"{prefix}.rubber", (0.06, 0.06, 0.07), roughness=0.88)
    alloy = make_mat(f"{prefix}.alloy", (0.78, 0.80, 0.84), roughness=0.20, metallic=0.88)
    hl_mat = make_mat(f"{prefix}.light.headlamp.left", (0.98, 0.96, 0.88), roughness=0.15)
    tl_mat = make_mat(f"{prefix}.light.tail.left", (0.76, 0.06, 0.04), roughness=0.2)
    rev_mat = make_mat(f"{prefix}.light.reverse.left", (0.92, 0.94, 0.96), roughness=0.2)
    dial_mat = make_mat(f"{prefix}.dial", (0.07, 0.09, 0.12), roughness=0.28, emission=(0.70, 0.88, 0.98), emission_strength=0.55)
    needle_mat = make_mat(f"{prefix}.needle", (0.98, 0.36, 0.06), roughness=0.25, emission=(0.98, 0.36, 0.06), emission_strength=0.9)
    caliper_mat = make_mat(f"{prefix}.caliper", (0.82, 0.10, 0.08) if cat in ("sports", "supercar") else (0.78, 0.62, 0.10), roughness=0.35, metallic=0.4)
    disc_mat = make_mat(f"{prefix}.disc", (0.58, 0.60, 0.62), roughness=0.32, metallic=0.85)
    turn_l_mat = make_mat(f"{prefix}.light.turn.rear.left", (0.92, 0.44, 0.04), roughness=0.2)
    turn_r_mat = make_mat(f"{prefix}.light.turn.rear.right", (0.92, 0.44, 0.04), roughness=0.2)

    mats = [paint, interior_mat, seat_mat, glass, dark_trim, chrome, tire, alloy, hl_mat, tl_mat, rev_mat, dial_mat, needle_mat, caliper_mat, disc_mat, turn_l_mat, turn_r_mat]

    root = bpy.data.objects.new(prefix, None)
    bpy.context.collection.objects.link(root)

    ground_clear = wr * 0.62 if cat not in ("offroad", "pickup", "commercial_truck") else wr * 0.78
    belt_z = ground_clear + (h - ground_clear) * (0.48 if not is_comm else 0.42)
    cabin_top_z = ground_clear + h * 0.88

    bm = bmesh.new()
    # Chassis & bumpers + side rockers
    add_box(bm, (w * 0.94, l * 0.94, belt_z - ground_clear), (0.0, 0.0, ground_clear + (belt_z - ground_clear) * 0.5), 0)
    add_box(bm, (w * 0.98, 0.22, 0.26), (0.0, -l * 0.48, ground_clear + 0.15), 4)
    add_box(bm, (w * 0.98, 0.22, 0.26), (0.0, l * 0.48, ground_clear + 0.15), 4)
    add_box(bm, (w * 0.96, l * 0.66, 0.12), (0.0, 0.0, ground_clear + 0.04), 4)

    # Grille & Chrome Accent Bar
    add_box(bm, (w * 0.56, 0.06, 0.24), (0.0, -l * 0.475, ground_clear + 0.30), 4)
    add_box(bm, (w * 0.60, 0.04, 0.04), (0.0, -l * 0.48, ground_clear + 0.37), 5)

    # Distinct greenhouse / cabin proportions per category
    gh_y0 = 0.04
    gh_len = l * 0.44
    gh_w = w * 0.82
    if cat == "hatchback":
        gh_y0 = l * 0.14
        gh_len = l * 0.48
    elif cat in ("compact_suv", "suv_full", "offroad"):
        gh_y0 = l * 0.10
        gh_len = l * 0.54
        gh_w = w * 0.86
    elif cat == "pickup":
        gh_y0 = -l * 0.06
        gh_len = l * 0.34
        gh_w = w * 0.86
    elif cat in ("sports", "supercar"):
        gh_y0 = 0.02
        gh_len = l * 0.40
        gh_w = w * 0.78
    elif cat == "commercial_van":
        gh_y0 = -l * 0.08
        gh_len = l * 0.78
        gh_w = w * 0.90
    elif cat == "commercial_truck":
        gh_y0 = -l * 0.30
        gh_len = l * 0.26
        gh_w = w * 0.90
    elif cat == "commercial_bus":
        gh_y0 = 0.0
        gh_len = l * 0.92
        gh_w = w * 0.94

    gh_h = cabin_top_z - belt_z
    add_box(bm, (gh_w, gh_len * 0.94, 0.08), (0.0, gh_y0, cabin_top_z - 0.04), 0)
    for px in (-gh_w * 0.47, gh_w * 0.47):
        tilt_f = 0.10 if is_comm else 0.28
        add_box(bm, (0.07, 0.09, gh_h), (px, gh_y0 - gh_len * 0.46, belt_z + gh_h * 0.5), 4, (tilt_f, 0.0, 0.0))
        add_box(bm, (0.08, 0.10, gh_h), (px, gh_y0 + gh_len * 0.46, belt_z + gh_h * 0.5), 0, (-0.14 if not is_comm else 0.0, 0.0, 0.0))
    # Clear Windshield + Rear & Side Windows
    add_box(bm, (gh_w * 0.92, 0.02, gh_h * 0.88), (0.0, gh_y0 - gh_len * 0.47, belt_z + gh_h * 0.48), 3, (0.10 if is_comm else 0.28, 0.0, 0.0))
    add_box(bm, (gh_w * 0.90, 0.02, gh_h * 0.84), (0.0, gh_y0 + gh_len * 0.47, belt_z + gh_h * 0.48), 3, (-0.14 if not is_comm else 0.0, 0.0, 0.0))
    for sx in (-gh_w * 0.49, gh_w * 0.49):
        add_box(bm, (0.02, gh_len * 0.80, gh_h * 0.82), (sx, gh_y0, belt_z + gh_h * 0.48), 3)

    if cat in ("compact_suv", "suv_full", "offroad"):
        for rx in (-w * 0.34, w * 0.34):
            add_box(bm, (0.07, l * 0.42, 0.08), (rx, gh_y0, cabin_top_z + 0.05), 5)
        if cat == "offroad":
            add_cylinder(bm, wr * 0.88, wr * 0.88, 0.24, 14, (0.0, l * 0.49, belt_z + 0.08), 6, (math.pi * 0.5, 0.0, 0.0))
    elif cat == "pickup":
        add_box(bm, (0.12, l * 0.34, 0.44), (-w * 0.42, l * 0.30, belt_z + 0.18), 0)
        add_box(bm, (0.12, l * 0.34, 0.44), (w * 0.42, l * 0.30, belt_z + 0.18), 0)
        add_box(bm, (w * 0.86, 0.12, 0.44), (0.0, l * 0.46, belt_z + 0.18), 0)
        add_box(bm, (w * 0.82, l * 0.32, 0.06), (0.0, l * 0.30, belt_z - 0.04), 4)
    elif cat == "commercial_truck":
        add_box(bm, (w * 0.96, l * 0.62, h * 0.62), (0.0, l * 0.16, belt_z + h * 0.28), 2)
    elif cat == "commercial_van":
        add_box(bm, (w * 0.92, l * 0.42, gh_h * 0.96), (0.0, l * 0.26, belt_z + gh_h * 0.48), 0)
    elif cat in ("sports", "supercar"):
        add_box(bm, (w * 0.86, 0.24, 0.05), (0.0, l * 0.43, belt_z + 0.24), 4)
        for sx in (-w * 0.26, w * 0.26):
            add_box(bm, (0.05, 0.12, 0.22), (sx, l * 0.43, belt_z + 0.12), 4)

    # Interior Dashboard, Illuminated Binnacle, Center Console, Shifter & Door Panels
    eye_y_godot = ground_clear + (h - ground_clear) * 0.74
    dash_y_bl = gh_y0 - gh_len * 0.34
    driver_x = -0.36 if not is_comm else -w * 0.24
    add_box(bm, (w * 0.78, 0.32, 0.24), (0.0, dash_y_bl, eye_y_godot - 0.32), 1)
    add_box(bm, (0.50, 0.08, 0.18), (driver_x, dash_y_bl - 0.04, eye_y_godot - 0.18), 11)
    # Center console + shifter + passenger infotainment screen
    add_box(bm, (0.24, 0.72, 0.22), (0.0, dash_y_bl + 0.38, ground_clear + 0.32), 1)
    add_cylinder(bm, 0.015, 0.028, 0.22, 8, (0.0, dash_y_bl + 0.32, ground_clear + 0.50), 5, (0.12, 0.0, 0.0))
    # Seats (Driver & Front Passenger)
    add_box(bm, (0.46, 0.50, 0.16), (driver_x, dash_y_bl + 0.46, ground_clear + 0.24), 2)
    add_box(bm, (0.46, 0.50, 0.16), (-driver_x, dash_y_bl + 0.46, ground_clear + 0.24), 2)
    add_box(bm, (0.44, 0.14, 0.58), (driver_x, dash_y_bl + 0.68, ground_clear + 0.56), 2)
    add_box(bm, (0.44, 0.14, 0.58), (-driver_x, dash_y_bl + 0.68, ground_clear + 0.56), 2)
    # Rear-view mirror frame
    add_box(bm, (0.18, 0.05, 0.06), (0.0, dash_y_bl - 0.08, eye_y_godot + 0.06), 4)

    # Exterior Lights + Side-View Mirrors with Reflective Chrome Faces + Exhausts
    for lx, t_mat in ((-w * 0.35, 15), (w * 0.35, 16)):
        add_box(bm, (0.26, 0.08, 0.13), (lx, -l * 0.47, belt_z - 0.08), 8)
        add_box(bm, (0.28, 0.08, 0.12), (lx, l * 0.47, belt_z - 0.05), 9)
        add_box(bm, (0.12, 0.08, 0.08), (lx * 1.12, l * 0.47, belt_z - 0.05), t_mat)
        add_box(bm, (0.10, 0.08, 0.06), (lx * 0.80, l * 0.47, belt_z - 0.14), 10)
        # Side mirrors with chrome reflective back plate facing driver
        add_box(bm, (0.15, 0.10, 0.10), (lx * 1.46, dash_y_bl + 0.04, belt_z + 0.10), 0)
        add_box(bm, (0.13, 0.02, 0.08), (lx * 1.46, dash_y_bl + 0.095, belt_z + 0.10), 5)
    if not spec["ev"]:
        add_cylinder(bm, 0.045, 0.045, 0.18, 8, (-w * 0.24, l * 0.48, ground_clear + 0.08), 5, (math.pi * 0.5, 0.0, 0.0))

    # Static Brake Disc + Caliper Assembly behind wheel wells (so rotation shows stationary calipers!)
    track = w * 0.84
    ax_front_y = -wb * 0.5
    ax_rear_y = wb * 0.5
    for wx in (-track * 0.47, track * 0.47):
        for wy in (ax_front_y, ax_rear_y):
            add_box(bm, (0.06, 0.08, wr * 0.45), (wx, wy + wr * 0.28, wr), 13)

    make_mesh_object(f"{prefix}.body", bm, mats, (0.0, 0.0, 0.0), root)

    # Openable Left & Right Front Doors (pivoted cleanly at front A-pillar)
    for dside, dname in ((-1.0, "left"), (1.0, "right")):
        dbm = bmesh.new()
        add_box(dbm, (0.08, gh_len * 0.54, (belt_z - ground_clear) * 0.85), (0.0, gh_len * 0.27, 0.0), 0)
        add_box(dbm, (0.09, 0.16, 0.05), (dside * 0.03, gh_len * 0.45, 0.08), 5)
        add_box(dbm, (0.04, gh_len * 0.48, (belt_z - ground_clear) * 0.65), (-dside * 0.04, gh_len * 0.27, 0.0), 1)
        make_mesh_object(f"{prefix}.door.{dname}", dbm, mats, (dside * w * 0.47, dash_y_bl + 0.04, ground_clear + (belt_z - ground_clear) * 0.52), root)

    # Openable Hood (Bonnet) & Trunk (Boot) where practical
    if not is_comm:
        hbm = bmesh.new()
        hood_len = l * 0.30
        add_box(hbm, (w * 0.84, hood_len, 0.06), (0.0, -hood_len * 0.5, 0.0), 0)
        make_mesh_object(f"{prefix}.hood", hbm, mats, (0.0, dash_y_bl - 0.16, belt_z + 0.02), root)
        if cat in ("sedan", "luxury", "hybrid", "sports", "supercar"):
            tbm = bmesh.new()
            trunk_len = l * 0.20
            add_box(tbm, (w * 0.82, trunk_len, 0.06), (0.0, trunk_len * 0.5, 0.0), 0)
            make_mesh_object(f"{prefix}.trunk", tbm, mats, (0.0, l * 0.26, belt_z + 0.02), root)

    # Animated Cockpit Controls: Steering, Speed Needle, RPM Needle, Fuel Needle, Throttle & Brake Pedals
    sw_bm = bmesh.new()
    add_cylinder(sw_bm, 0.17, 0.17, 0.035, 18, (0.0, 0.0, 0.0), 4, (math.pi * 0.5, 0.0, 0.0))
    add_box(sw_bm, (0.30, 0.03, 0.04), (0.0, 0.0, 0.0), 5)
    add_box(sw_bm, (0.04, 0.03, 0.15), (0.0, 0.0, -0.07), 5)
    sw_obj = make_mesh_object(f"{prefix}.steering", sw_bm, mats, (driver_x, dash_y_bl + 0.18, eye_y_godot - 0.22), root)
    sw_obj.rotation_euler = Euler((math.radians(-68.0), 0.0, 0.0), "XYZ")

    for nname, ox in (("needle.speed", driver_x), ("needle.rpm", driver_x + 0.14), ("needle.fuel", driver_x - 0.14)):
        nd_bm = bmesh.new()
        add_box(nd_bm, (0.014, 0.014, 0.068), (0.0, 0.0, 0.032), 12)
        make_mesh_object(f"{prefix}.{nname}", nd_bm, mats, (ox, dash_y_bl + 0.02, eye_y_godot - 0.18), root)

    for pname, px in (("pedal.brake", driver_x - 0.04), ("pedal.throttle", driver_x + 0.08)):
        pbm = bmesh.new()
        add_box(pbm, (0.07, 0.02, 0.11), (0.0, -0.03, -0.06), 5, (0.45, 0.0, 0.0))
        make_mesh_object(f"{prefix}.{pname}", pbm, mats, (px, dash_y_bl + 0.06, ground_clear + 0.26), root)

    # 4 Wheels with Tires, 5-Spoke Alloy Rims & Brake Rotor Discs
    w_width = 0.22 if wr < 0.34 else (0.30 if is_comm else 0.26)
    corners = [
        ("front.left", True, -track * 0.5, ax_front_y),
        ("front.right", True, track * 0.5, ax_front_y),
        ("rear.left", False, -track * 0.5, ax_rear_y),
        ("rear.right", False, track * 0.5, ax_rear_y),
    ]
    for cname, is_front, wx, wy in corners:
        wbm = bmesh.new()
        add_cylinder(wbm, wr, wr, w_width, 20, (0.0, 0.0, 0.0), 6, (0.0, math.pi * 0.5, 0.0))
        # Brake Disc Rotor visible inside wheel barrel
        add_cylinder(wbm, wr * 0.54, wr * 0.54, 0.04, 16, (-0.04 if wx < 0 else 0.04, 0.0, 0.0), 14, (0.0, math.pi * 0.5, 0.0))
        # Center Alloy Hub + 5 Spokes
        add_cylinder(wbm, wr * 0.24, wr * 0.24, w_width + 0.02, 12, (0.0, 0.0, 0.0), 7, (0.0, math.pi * 0.5, 0.0))
        for sp in range(5):
            ang = sp * (math.tau / 5.0)
            add_box(wbm, (w_width + 0.015, 0.045, wr * 0.56), (0.0, math.sin(ang) * wr * 0.30, math.cos(ang) * wr * 0.30), 7, (ang, 0.0, 0.0))
        if is_front:
            steer_empty = bpy.data.objects.new(f"{prefix}.wheel.{cname}.steer", None)
            steer_empty.location = Vector((wx, wy, wr))
            bpy.context.collection.objects.link(steer_empty)
            steer_empty.parent = root
            make_mesh_object(f"{prefix}.wheel.{cname}", wbm, mats, (0.0, 0.0, 0.0), steer_empty)
        else:
            make_mesh_object(f"{prefix}.wheel.{cname}", wbm, mats, (wx, wy, wr), root)

    out_glb = os.path.join(GLB_DIR, f"{vid}.glb")
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", use_selection=False, export_apply=True)

    eye_z_godot = -(dash_y_bl + 0.32)
    # Wait: in Blender Y -> Godot Z: dash_y_bl is negative, driver sits at dash_y_bl + 0.32 -> check sign!
    # Wait: above, driver seat is at (dash_y_bl + 0.46) in Blender Y, so eye is around (dash_y_bl + 0.38) in Blender Y = same value in Godot Z!
    eye_z_godot = round(dash_y_bl + 0.34, 3)

    res_tres = f"""[gd_resource type="Resource" script_class="VehicleDefinition" load_steps=4 format=3]

[ext_resource type="Script" path="res://scripts/vehicles/VehicleDefinition.gd" id="1_script"]
[ext_resource type="PackedScene" path="res://assets/vehicles/catalog/{vid}.glb" id="2_exterior"]

[sub_resource type="Curve" id="Curve_torque"]
min_value = 0.5
max_value = 1.0
_data = [Vector2(0, {"0.95" if spec["ev"] else "0.62"}), 0.0, 0.0, 0, 0, Vector2(0.28, 0.92), 0.0, 0.0, 0, 0, Vector2(0.55, 1), 0.0, 0.0, 0, 0, Vector2(0.80, 0.88), 0.0, 0.0, 0, 0, Vector2(1, 0.65), 0.0, 0.0, 0, 0]
point_count = 5

[resource]
script = ExtResource("1_script")
identifier = &"{vid}"
display_name = "{spec["name"]}"
exterior_scene = ExtResource("2_exterior")
model_prefix = &"{prefix}"
dimensions_m = Vector3({w}, {h}, {l})
mass_kg = {spec["mass"]}
wheelbase_m = {wb}
track_width_m = {track}
wheel_radius_m = {wr}
drivetrain = {spec["drive"]}
suspension_stiffness = {38.0 if is_comm else (32.0 if cat in ("offroad", "pickup") else 35.0)}
suspension_travel_m = {0.22 if is_comm else (0.24 if cat in ("offroad", "pickup") else 0.19)}
damping_compression = 0.36
damping_relaxation = 0.52
tire_friction_slip = {spec["grip"]}
service_brake_force = {round(spec["mass"] * 0.027, 1)}
handbrake_force = {round(spec["mass"] * 0.032, 1)}
rolling_resistance = {0.020 if is_comm else 0.015}
drag_coefficient = {0.65 if is_comm else (0.26 if cat == "supercar" else (0.44 if cat in ("offroad", "pickup") else 0.33))}
frontal_area_m2 = {round(w * h * 0.85, 2)}
engine_idle_rpm = {spec["idle"]}
engine_redline_rpm = {spec["red"]}
peak_torque_nm = {spec["torque"]}
forward_gear_ratios = PackedFloat32Array({", ".join(str(g) for g in spec["gears"])})
reverse_gear_ratio = {8.4 if spec["ev"] else (4.2 if is_comm else 3.2)}
final_drive_ratio = {1.0 if spec["ev"] else 3.73}
drivetrain_efficiency = {0.92 if spec["ev"] else 0.88}
torque_curve = SubResource("Curve_torque")
automatic_transmission = true
manual_transmission_available = {"false" if spec["ev"] else "true"}
driver_eye_position = Vector3({round(driver_x, 3)}, {round(eye_y_godot, 3)}, {eye_z_godot})
steering_node_suffix = &"steering"
steering_axis = Vector3(0, 1, 0)
steering_turns_lock_to_lock = 3.2
speed_needle_suffix = &"needle.speed"
needle_axis = Vector3(0, 1, 0)
speedometer_max_kmh = {160.0 if is_comm else (320.0 if cat == "supercar" else 220.0)}
interior_node_suffix = &"body"
engine_cylinders = {spec["cyl"]}
electric_motor = {"true" if spec["ev"] else "false"}
engine_audio_frequency_scale = {spec["freq"]}
customizable_material_slots = PackedStringArray("{prefix}.paint")
"""
    with open(os.path.join(RES_DIR, f"{vid}.tres"), "w", encoding="utf-8") as f:
        f.write(res_tres)


if __name__ == "__main__":
    for spec in CATALOG:
        build_vehicle(spec)
    print(f"GENERATED_CATALOG_OK: {len(CATALOG)} vehicles")
