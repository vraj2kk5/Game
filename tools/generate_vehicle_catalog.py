import bpy
import bmesh
import math
import os
import sys
import argparse
from pathlib import Path
from mathutils import Vector, Matrix, Euler

# Portable CLI; do not silently overwrite tuned resource definitions.
PROJECT_DIR = Path(__file__).resolve().parents[1] / "godot-project"
GLB_DIR = None
RES_DIR = None
WRITE_DEFINITIONS = False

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


def add_box(bm, size, center, mat_idx=0, rot_euler=(0.0, 0.0, 0.0), bevel=0.0):
    sx, sy, sz = size
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal(Vector((sx, sy, sz, 1.0)))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = list(ret["verts"])
    faces = {f for v in verts for f in v.link_faces}
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0:
        edges = {e for v in verts for e in v.link_edges}
        result = bmesh.ops.bevel(bm, geom=list(edges), offset=min(bevel, min(size)*0.35),
                                segments=3, affect='EDGES', clamp_overlap=True)
        for f in result.get("faces", []):
            f.material_index = mat_idx


def add_torus(bm, radius, tube, center, mat_idx, rot_euler=(0.0, 0.0, 0.0), major_segments=32, minor_segments=8):
    """A hollow, rounded tire or steering rim, rather than a solid cylinder."""
    transform = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    rings = []
    for i in range(major_segments):
        a = math.tau * i / major_segments
        ring = []
        for j in range(minor_segments):
            b = math.tau * j / minor_segments
            point = Vector(((radius+tube*math.cos(b))*math.cos(a),
                            (radius+tube*math.cos(b))*math.sin(a), tube*math.sin(b)))
            ring.append(bm.verts.new(transform @ point))
        rings.append(ring)
    for i in range(major_segments):
        for j in range(minor_segments):
            face = bm.faces.new((rings[i][j], rings[(i+1)%major_segments][j],
                                 rings[(i+1)%major_segments][(j+1)%minor_segments],
                                 rings[i][(j+1)%minor_segments]))
            face.material_index = mat_idx
            face.smooth = True


def add_quad(bm, coords, material):
    face=bm.faces.new([bm.verts.new(x) for x in coords])
    face.material_index=material


def add_beam(bm, start, end, width, material):
    a,b=Vector(start),Vector(end)
    direction=b-a
    rotation=direction.to_track_quat('Z','Y').to_euler()
    add_box(bm,(width,width,direction.length),tuple((a+b)*.5),material,tuple(rotation),bevel=width*.2)


def greenhouse(bm,w,center,length,base_z,roof_z,is_comm):
    # Tapered cabin with separated glass faces, swept A/C pillars and roof rails.
    base_front=center-length*.48
    base_back=center+length*.48
    top_front=base_front+length*(.07 if is_comm else .22)
    top_back=base_back-length*(.04 if is_comm else .14)
    bottom_w=w*.49
    top_w=w*(.46 if is_comm else .39)
    top_z=roof_z-.065
    a=(-bottom_w,base_front,base_z); b=(bottom_w,base_front,base_z)
    c=(bottom_w,base_back,base_z); d=(-bottom_w,base_back,base_z)
    A=(-top_w,top_front,top_z); B=(top_w,top_front,top_z)
    C=(top_w,top_back,top_z); D=(-top_w,top_back,top_z)
    add_quad(bm,[a,b,B,A],3); add_quad(bm,[b,c,C,B],3)
    add_quad(bm,[c,d,D,C],3); add_quad(bm,[d,a,A,D],3)
    for low,high in ((a,A),(b,B),(c,C),(d,D)):
        add_beam(bm,low,high,.052 if not is_comm else .075,0)
    for side in (-1,1):
        add_beam(bm,(side*bottom_w,center,base_z),(side*top_w,(top_front+top_back)*.5,top_z),.045,4)
        add_beam(bm,(side*bottom_w,base_front,base_z),(side*bottom_w,base_back,base_z),.041,4)
    for left,right in ((A,B),(B,C),(C,D),(D,A)):
        add_beam(bm,left,right,.055,0)
    add_box(bm,(top_w*2.06,top_back-top_front+.03,.09),(0,(top_front+top_back)*.5,roof_z-.04),0,bevel=.037)


def make_curved_shell(prefix, width, length, lower, belt, wheelbase, wheel_radius, materials, parent):
    """Original low-poly lofted body with actual wheel arch openings."""
    bm = bmesh.new()
    span = belt-lower
    # Rounded bumper ends and proud wheel shoulders; front is Blender -Y.
    stations = [(-.50,.82,.58),(-.46,.94,.86),(-.38,1.00,1.0),(-.22,1.00,1.0),
                (0.0,.98,1.0),(.22,1.00,1.0),(.38,1.0,.96),(.46,.94,.85),(.50,.82,.63)]
    # Cross-section follows a shallow undercut, broad shoulder and curved bonnet.
    profile = [(-.42,0.0),(-.48,.14),(-.50,.46),(-.49,.74),(-.43,.94),
               (-.28,1.0),(0.0,1.03),(.28,1.0),(.43,.94),(.49,.74),
               (.50,.46),(.48,.14),(.42,0.0),(0.0,0.0)]
    rings=[]
    for y,wf,hf in stations:
        rings.append([bm.verts.new((x*width*wf,y*length,lower+z*span*hf)) for x,z in profile])
    for n in range(len(rings)-1):
        for j in range(len(profile)):
            f=bm.faces.new((rings[n][j],rings[n+1][j],rings[n+1][(j+1)%len(profile)],rings[n][(j+1)%len(profile)]))
            f.material_index=0
            f.smooth=True
    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))
    shell=make_mesh_object(prefix+".curved_shell",bm,materials,parent=parent)
    bpy.context.view_layer.objects.active=shell
    for side in (-1,1):
        for axle in (-wheelbase*.5,wheelbase*.5):
            bpy.ops.mesh.primitive_cylinder_add(vertices=40,radius=wheel_radius*1.105,
                depth=width*.45,location=(side*width*.49,axle,wheel_radius),
                rotation=(0,math.pi*.5,0))
            cutter=bpy.context.object
            bpy.context.view_layer.objects.active=shell
            mod=shell.modifiers.new("Wheel arch","BOOLEAN")
            mod.operation='DIFFERENCE'
            mod.solver='EXACT'
            mod.object=cutter
            bpy.ops.object.modifier_apply(modifier=mod.name)
            bpy.data.objects.remove(cutter,do_unlink=True)
    bevel=shell.modifiers.new("Panel edge rounding","BEVEL")
    bevel.width=.012
    bevel.segments=2
    bpy.context.view_layer.objects.active=shell
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    return shell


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
    dial_mat = make_mat(f"{prefix}.dial", (0.025, 0.035, 0.045), roughness=0.4, emission=(0.06, 0.10, 0.13), emission_strength=0.12)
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
    make_curved_shell(prefix,w*0.97,l*0.98,ground_clear,belt_z,wb,wr,mats,root)
    add_box(bm, (w * 0.87, 0.15, 0.19), (0.0, -l * 0.46, ground_clear + 0.13), 4, bevel=0.035)
    add_box(bm, (w * 0.87, 0.15, 0.19), (0.0, l * 0.46, ground_clear + 0.13), 4, bevel=0.035)
    add_box(bm, (w * 0.96, l * 0.66, 0.12), (0.0, 0.0, ground_clear + 0.04), 4)

    # Grille & Chrome Accent Bar
    add_box(bm,(w*.54,.045,.16),(0,-l*.47,ground_clear+.25),4,bevel=.025)
    for i in range(5):
        add_box(bm,(w*.49,.015,.009),(0,-l*.496,ground_clear+.19+i*.025),5,bevel=.004)
    add_box(bm,(w*.50,.02,.018),(0,-l*.484,ground_clear+.34),5,bevel=.006)

    # Distinct greenhouse / cabin proportions per category
    gh_y0 = 0.04
    gh_len = l * 0.44
    gh_w = w * 0.82
    if cat == "hatchback":
        gh_y0 = l * 0.03
        gh_len = l * 0.60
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
    greenhouse(bm,gh_w,gh_y0,gh_len,belt_z,cabin_top_z,is_comm)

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
    add_box(bm, (w * 0.78, 0.32, 0.24), (0.0, dash_y_bl, eye_y_godot - 0.32), 1, bevel=.065)
    add_box(bm, (w * 0.74, 0.018, 0.025), (0.0,dash_y_bl+.168,eye_y_godot-.27), 5, bevel=.005)
    # Vents, center display, control buttons and knobs facing the occupants.
    for x in (-w*.31, -0.09, 0.09, w*.31):
        add_box(bm,(.145,.035,.07),(x,dash_y_bl+.18,eye_y_godot-.25),4,bevel=.01)
        for z in (-.019,0.0,.019):
            add_box(bm,(.12,.012,.008),(x,dash_y_bl+.204,eye_y_godot-.25+z),5)
    add_box(bm,(.27,.035,.15),(0.0,dash_y_bl+.10,eye_y_godot-.08),4,bevel=.014)
    screen_bm=bmesh.new()
    add_box(screen_bm,(.245,.012,.124),(0,0,0),11,bevel=.006)
    make_mesh_object(f"{prefix}.infotainment",screen_bm,mats,(0.0,dash_y_bl+.125,eye_y_godot-.08),root)
    for x in (-.082,0.0,.082):
        add_cylinder(bm,.025,.025,.022,16,(x,dash_y_bl+.185,eye_y_godot-.36),5,(math.pi*.5,0,0))
    for x in (-driver_x,driver_x):
        for dx in (-.19,.19):
            add_box(bm,(.065,.40,.11),(x+dx,dash_y_bl+.48,ground_clear+.31),2,bevel=.029)
    add_box(bm, (.49,.08,.20),(driver_x,dash_y_bl-.04,eye_y_godot-.18),4,bevel=.025)
    for dial_x,rad in ((driver_x-.14,.068),(driver_x,.075),(driver_x+.14,.068)):
        add_cylinder(bm,rad,rad,.018,32,(dial_x,dash_y_bl+.010,eye_y_godot-.18),11,(math.pi*.5,0,0))
        add_torus(bm,rad,.004,(dial_x,dash_y_bl+.024,eye_y_godot-.18),5,(math.pi*.5,0,0))
        for i in range(13):
            ang=math.radians(-135+i*22.5)
            add_box(bm,(.003,.005,.012),(dial_x+math.sin(ang)*rad*.84,dash_y_bl+.029,eye_y_godot-.18+math.cos(ang)*rad*.84),5,(0,ang,0))
    # Center console + shifter + passenger infotainment screen
    add_box(bm, (0.24, 0.72, 0.22), (0.0, dash_y_bl + 0.38, ground_clear + 0.32), 1)
    add_cylinder(bm, 0.015, 0.028, 0.22, 8, (0.0, dash_y_bl + 0.32, ground_clear + 0.50), 5, (0.12, 0.0, 0.0))
    # Seats (Driver & Front Passenger)
    add_box(bm, (0.46, 0.50, 0.16), (driver_x, dash_y_bl + 0.46, ground_clear + 0.24), 2, bevel=.055)
    add_box(bm, (0.46, 0.50, 0.16), (-driver_x, dash_y_bl + 0.46, ground_clear + 0.24), 2, bevel=.055)
    add_box(bm, (0.44, 0.14, 0.58), (driver_x, dash_y_bl + 0.68, ground_clear + 0.56), 2, bevel=.048)
    add_box(bm, (0.44, 0.14, 0.58), (-driver_x, dash_y_bl + 0.68, ground_clear + 0.56), 2, bevel=.048)
    for x in (-driver_x,driver_x):
        add_box(bm,(.24,.13,.17),(x,dash_y_bl+.68,ground_clear+.91),2,bevel=.04)
    # Rear-view mirror frame
    add_box(bm, (0.18, 0.05, 0.06), (0.0, dash_y_bl - 0.08, eye_y_godot + 0.06), 4)

    # Exterior Lights + Side-View Mirrors with Reflective Chrome Faces + Exhausts
    for lx, t_mat in ((-w * 0.35, 15), (w * 0.35, 16)):
        add_box(bm,(.30,.09,.11),(lx,-l*.444,belt_z-.16),4,(math.radians(12),0,0),bevel=.026)
        add_box(bm,(.255,.04,.071),(lx,-l*.458,belt_z-.155),8,(math.radians(12),0,0),bevel=.014)
        add_box(bm,(.27,.032,.075),(lx,l*.478,belt_z-.11),9,bevel=.012)
        add_box(bm,(.08,.027,.026),(lx*1.12,l*.484,belt_z-.135),t_mat,bevel=.005)
        add_box(bm,(.065,.025,.025),(lx*.80,l*.48,belt_z-.145),10,bevel=.004)
        # Side mirrors with chrome reflective back plate facing driver
        add_box(bm,(.16,.12,.085),(lx*1.46,dash_y_bl+.04,belt_z+.10),0,bevel=.028)
        add_box(bm,(.13,.018,.062),(lx*1.46,dash_y_bl+.1,belt_z+.10),5,bevel=.018)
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
        add_box(dbm,(.034,gh_len*.5,(belt_z-ground_clear)*.77),(0,gh_len*.25,0),0,bevel=.012)
        add_box(dbm,(.027,.12,.024),(dside*.022,gh_len*.43,.10),5,bevel=.008)
        add_box(dbm, (0.04, gh_len * 0.48, (belt_z - ground_clear) * 0.65), (-dside * 0.04, gh_len * 0.27, 0.0), 1)
        make_mesh_object(f"{prefix}.door.{dname}", dbm, mats, (dside * w * 0.47, dash_y_bl + 0.04, ground_clear + (belt_z - ground_clear) * 0.52), root)

    # Openable Hood (Bonnet) & Trunk (Boot) where practical
    if not is_comm and vid != "breeze_hatch_gl":
        hbm = bmesh.new()
        hood_len = l * 0.30
        add_box(hbm,(w*.76,hood_len*.78,.025),(0,-hood_len*.39,0),0,bevel=.009)
        make_mesh_object(f"{prefix}.hood", hbm, mats, (0.0,dash_y_bl-.16,belt_z-.015),root)
        if cat in ("sedan", "luxury", "hybrid", "sports", "supercar"):
            tbm = bmesh.new()
            trunk_len = l * 0.20
            add_box(tbm, (w * 0.82, trunk_len, 0.06), (0.0, trunk_len * 0.5, 0.0), 0)
            make_mesh_object(f"{prefix}.trunk", tbm, mats, (0.0, l * 0.26, belt_z + 0.02), root)

    # Animated Cockpit Controls: Steering, Speed Needle, RPM Needle, Fuel Needle, Throttle & Brake Pedals
    sw_bm = bmesh.new()
    add_torus(sw_bm,.158,.018,(0,0,0),4,(0,0,0),40,10)
    add_cylinder(sw_bm,.061,.070,.045,24,(0,0,0),4,(0,0,0))
    add_box(sw_bm, (.29,.045,.028),(0,0,0),4,bevel=.011)
    add_box(sw_bm, (.045,.14,.028),(0,-.07,0),5,bevel=.008)
    sw_obj = make_mesh_object(f"{prefix}.steering", sw_bm, mats, (driver_x, dash_y_bl + 0.24, eye_y_godot - 0.15), root)
    sw_obj.rotation_euler = Euler((math.radians(68.0), 0.0, 0.0), "XYZ")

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
        # Annular tire with broad sidewall and smooth shoulder (no solid black disc).
        add_torus(wbm,wr*.79,wr*.21,(0,0,0),6,(0,math.pi*.5,0),40,12)
        for side in (-1,1):
            add_torus(wbm,wr*.65,.018,(side*w_width*.41,0,0),7,(0,math.pi*.5,0),32,6)
        # dark wheel barrel behind open spokes
        add_cylinder(wbm,wr*.62,wr*.62,w_width*.45,32,(0,0,0),4,(0,math.pi*.5,0))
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

    # Imported catalog is normalized by VehicleGeometry at runtime. After its
    # 180-degree heading correction the intended longitudinal coordinate is
    # the original Blender Y; the driver X is adjusted by the same helper.
    eye_z_godot = round(dash_y_bl + 0.56, 3)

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
    if WRITE_DEFINITIONS or not os.path.exists(os.path.join(RES_DIR, f"{vid}.tres")):
        with open(os.path.join(RES_DIR, f"{vid}.tres"), "w", encoding="utf-8") as f:
            f.write(res_tres)


if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--project",type=Path,default=PROJECT_DIR)
    parser.add_argument("--only",nargs="+",required=True,help="Vehicle IDs to regenerate; explicit selection prevents accidental fleet replacement")
    parser.add_argument("--write-definitions",action="store_true",help="Overwrite existing .tres tuning definitions")
    args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
    GLB_DIR=str(args.project / "assets" / "vehicles" / "catalog")
    RES_DIR=str(args.project / "resources" / "vehicles")
    WRITE_DEFINITIONS=args.write_definitions
    os.makedirs(GLB_DIR,exist_ok=True)
    os.makedirs(RES_DIR,exist_ok=True)
    selected=[spec for spec in CATALOG if spec["id"] in args.only]
    if len(selected)!=len(set(args.only)):
        parser.error("Unknown vehicle identifier")
    for spec in selected:
        build_vehicle(spec)
    print(f"GENERATED_CATALOG_OK: {len(selected)} vehicles")
