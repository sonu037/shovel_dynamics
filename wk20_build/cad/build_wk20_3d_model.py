"""
TYHI WK-20 Electric Mining Rope Shovel — Single-Source-of-Truth 92-Part B-Rep CAD Builder.

Reads directly from:
  - spec/wk20_bom.csv (all 92 canonical parts M01-01 .. M08-08)
  - spec/wk20_materials_db.json (all 34 material densities rho_kg_m3)
  - spec/wk20_master_spec.json (kinematic frames {0}..{7b}, angles, envelopes)

Outputs:
  - cad/step/{PART_ID}_{slug}.step (92 individual B-Rep STEP solids/compounds)
  - cad/mesh/{PART_ID}_{slug}.stl (92 binary STL meshes, in mm)
  - cad/step/M01_undercarriage_crawlers.step .. M08_sheaves_ropes.step (8 subsystem assemblies)
  - cad/step/wk20_full_assembly.step & cad/mesh/wk20_full_assembly.stl
  - cad/wk20_assembly.glb (glTF 2.0 binary with >= 92 named nodes containing part IDs, in mm)
  - cad/cad_manifest.json (per-part volume, mass, error%, bbox, CG, 3x3 inertia tensor)
"""

from __future__ import annotations

import copy
import csv
import json
import math
import re
import struct
import time
from pathlib import Path
from typing import Any

import build123d as bd
from OCP.BRepGProp import BRepGProp
from OCP.GProp import GProp_GProps

CAD_DIR = Path(__file__).resolve().parent
ROOT_DIR = CAD_DIR.parent
SPEC_DIR = ROOT_DIR / "spec"
STEP_DIR = CAD_DIR / "step"
MESH_DIR = CAD_DIR / "mesh"
GLB_PATH = CAD_DIR / "wk20_assembly.glb"
MANIFEST_PATH = CAD_DIR / "cad_manifest.json"

SUBSYSTEM_COLORS = {
    "M01_undercarriage_crawlers": [0.22, 0.25, 0.29, 1.0],
    "M02_revolving_frame_house": [0.88, 0.62, 0.12, 1.0],
    "M03_gantry": [0.16, 0.34, 0.56, 1.0],
    "M04_boom": [0.90, 0.52, 0.08, 1.0],
    "M05_dipper_handle": [0.28, 0.45, 0.62, 1.0],
    "M06_dipper_bucket": [0.55, 0.20, 0.16, 1.0],
    "M07_machinery_drives": [0.18, 0.50, 0.35, 1.0],
    "M08_sheaves_ropes": [0.42, 0.46, 0.52, 1.0],
}


def _slug(name: str) -> str:
    s = re.sub(r"[^A-Za-z0-9]+", "_", name.strip()).strip("_")
    return s[:36] or "part"


def _euler_loc(cx: float, cy: float, cz: float, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> bd.Location:
    return bd.Location((cx, cy, cz), (rx, ry, rz))


def _bake(shape: bd.Shape) -> bd.Shape:
    """Bake any pending Shape.location transform permanently into B-Rep geometry (Identity location)."""
    from OCP.BRepBuilderAPI import BRepBuilderAPI_Transform
    from OCP.TopLoc import TopLoc_Location

    trsf = shape.location.wrapped.Transformation()
    # Strip top-level TopLoc_Location first so BRepBuilderAPI_Transform applies `trsf` only once.
    unlocated = shape.wrapped.Located(TopLoc_Location())
    return bd.Shape(BRepBuilderAPI_Transform(unlocated, trsf, True).Shape())


def _place(shape: bd.Shape, cx: float, cy: float, cz: float, rx: float = 0.0, ry: float = 0.0, rz: float = 0.0) -> bd.Shape:
    return copy.copy(shape).locate(bd.Location((cx, cy, cz), (rx, ry, rz)))


def _box_solid(L: float, W: float, H: float) -> bd.Shape:
    return bd.Box(L, W, H)


def _hollow_box_solid(L: float, W: float, H: float, t: float, bore_d: float = 0.0) -> bd.Shape:
    outer = bd.Box(L, W, H)
    li, wi, hi = max(1.0, L - 2.0 * t), max(1.0, W - 2.0 * t), max(1.0, H - 2.0 * t)
    inner = bd.Box(li, wi, hi)
    res = outer - inner
    if bore_d > 0.0:
        # Center vertical bore so mating kingpin shaft clears cleanly
        res = res - bd.Cylinder(bore_d / 2.0, H + 40.0)
    return res


def _hollow_tube_along(axis: str, L: float, W: float, H: float, t: float) -> bd.Shape:
    """Open-ended hollow structural tube extruded along the given axis ('X', 'Y', or 'Z')."""
    ax = axis.upper()
    outer = bd.Box(L, W, H)
    if ax == "X":
        inner = bd.Box(L + 4.0, max(1.0, W - 2.0 * t), max(1.0, H - 2.0 * t))
    elif ax == "Y":
        inner = bd.Box(max(1.0, L - 2.0 * t), W + 4.0, max(1.0, H - 2.0 * t))
    else:
        inner = bd.Box(max(1.0, L - 2.0 * t), max(1.0, W - 2.0 * t), H + 4.0)
    return outer - inner


def _cyl_solid(ax: str, radius: float, length: float, id_val: float = 0.0) -> bd.Shape:
    c = bd.Cylinder(radius, length)
    if id_val > 0.0:
        c = c - bd.Cylinder(id_val / 2.0, length + 4.0)
    if ax.upper() == "X":
        c = _bake(c.rotate(bd.Axis.Y, 90.0))
    elif ax.upper() == "Y":
        c = _bake(c.rotate(bd.Axis.X, 90.0))
    return c


def _webbed_wheel_solid(od: float, id_val: float, width: float, web_t: float, vreq_mm3: float) -> bd.Shape:
    """Build authentic stepped hub + recessed web + outer rim wheel/sheave matching Vreq exactly."""
    r_out = od / 2.0
    r_bore = max(10.0, id_val / 2.0)
    r_hub = min(r_out * 0.45, max(r_bore * 1.65, r_bore + 25.0))
    v_full_hollow = math.pi * (r_out**2 - r_bore**2) * width
    denom = math.pi * max(1.0, width - web_t)
    delta_r2 = max(0.0, (v_full_hollow - vreq_mm3) / denom)
    r_rim = math.sqrt(min(r_out**2 - 10.0, r_hub**2 + delta_r2))
    # Construct by subtracting symmetric front/back web pockets from hollow cylinder
    base = bd.Cylinder(r_out, width) - bd.Cylinder(r_bore, width + 4.0)
    pocket_depth = (width - web_t) / 2.0
    if pocket_depth > 0.5 and r_rim > r_hub + 2.0:
        ring = bd.Cylinder(r_rim, pocket_depth + 2.0) - bd.Cylinder(r_hub, pocket_depth + 4.0)
        z_off = (width - pocket_depth) / 2.0 + 1.0
        base = base - ring.locate(bd.Location((0, 0, z_off))) - ring.locate(bd.Location((0, 0, -z_off)))
    return _bake(base.rotate(bd.Axis.X, 90.0))  # Wheel axis baked along Y


def _ibeam_solid(L: float, W: float, H: float, t: float) -> bd.Shape:
    """True H/I-beam extruded along X with flange width W, height H, web & flange thickness t."""
    top_fl = bd.Box(L, W, t).locate(bd.Location((0, 0, (H - t) / 2.0)))
    bot_fl = bd.Box(L, W, t).locate(bd.Location((0, 0, -(H - t) / 2.0)))
    web_h = max(1.0, H - 2.0 * t)
    web = bd.Box(L, t, web_h)
    return top_fl + bot_fl + web


def _wedge_solid(L: float, W: float, H: float, fill: float = 0.72) -> tuple[bd.Shape, float]:
    """
    Trapezoidal tapered GET wedge extruded along Y (length L in X, width W in Y, rear H to front 0.44*H in Z).
    Returns (centered-in-Y-and-Z solid, x_cg_local_offset) where local volume CG is shifted by x_cg_local_offset.
    """
    h_front = max(0.05 * H, (2.0 * fill - 1.0) * H)  # For fill=0.72, h_front = 0.44*H
    pts = [
        bd.Vector(-L / 2.0, 0.0, -H / 2.0),
        bd.Vector(L / 2.0, 0.0, -h_front / 2.0),
        bd.Vector(L / 2.0, 0.0, h_front / 2.0),
        bd.Vector(-L / 2.0, 0.0, H / 2.0),
        bd.Vector(-L / 2.0, 0.0, -H / 2.0),
    ]
    face = bd.Face(bd.Wire.make_polygon(pts))
    solid = _bake(bd.extrude(face, amount=W, dir=(0, 1, 0)).locate(bd.Location((0, -W / 2.0, 0))))
    # Analytical X centroid of trapezoid from -L/2 to +L/2
    x_cg = -L * (H - h_front) / (6.0 * (H + h_front))
    return solid, x_cg


def _orient_and_place_x_shape(
    base_x_shape: bd.Shape,
    p1: tuple[float, float, float],
    p2: tuple[float, float, float],
) -> tuple[bd.Shape, float]:
    """Rotate a +X-aligned centered B-Rep shape onto p1->p2 and translate to midpoint."""
    from OCP.BRepBuilderAPI import BRepBuilderAPI_Transform
    from OCP.TopLoc import TopLoc_Location
    from OCP.gp import gp_Trsf

    dx, dy, dz = p2[0] - p1[0], p2[1] - p1[1], p2[2] - p1[2]
    dist = math.sqrt(dx * dx + dy * dy + dz * dz)
    ux, uy, uz = dx / dist, dy / dist, dz / dist
    horiz = math.hypot(ux, uy)
    if horiz > 1e-6:
        yx, yy, yz = -uy / horiz, ux / horiz, 0.0
        zx, zy, zz = -ux * uz / horiz, -uy * uz / horiz, horiz
    else:
        sx = 1.0 if uz >= 0.0 else -1.0
        ux, uy, uz = 0.0, 0.0, sx
        yx, yy, yz = 0.0, 1.0, 0.0
        zx, zy, zz = -sx, 0.0, 0.0
    mx, my, mz = (p1[0] + p2[0]) / 2.0, (p1[1] + p2[1]) / 2.0, (p1[2] + p2[2]) / 2.0
    trsf = gp_Trsf()
    trsf.SetValues(
        ux, yx, zx, mx,
        uy, yy, zy, my,
        uz, yz, zz, mz,
    )
    unlocated = base_x_shape.wrapped.Located(TopLoc_Location())
    return bd.Shape(BRepBuilderAPI_Transform(unlocated, trsf, True).Shape()), dist


def _gantry_leg_transform(p1: tuple[float, float, float], p2: tuple[float, float, float], W: float, H: float, t: float, L_nom: float) -> tuple[bd.Shape, float]:
    """Orient open-ended hollow beam along vector p1 -> p2 centered at midpoint."""
    tube = _hollow_tube_along("X", L_nom, W, H, t)
    return _orient_and_place_x_shape(tube, p1, p2)


def _cyl_between(p1: tuple[float, float, float], p2: tuple[float, float, float], od: float, length_bom: float) -> bd.Shape:
    cyl = _cyl_solid("X", od / 2.0, length_bom)
    shp, _ = _orient_and_place_x_shape(cyl, p1, p2)
    return shp


def _crawler_shoe_poses(side_y: float) -> list[tuple[float, float, float, float]]:
    """Return 50 (cx, cy, cz, ry_deg) poses around left or right crawler loop spanning [-5085, +5085] x [0, 1960]."""
    poses: list[tuple[float, float, float, float]] = []
    # 20 bottom shoes resting on Z=0..90 -> Z_c=45 mm, X in [-4245, +4295]
    for i in range(20):
        x = -4100.0 + (8300.0 * i / 19.0)
        poses.append((x, side_y, 45.0, 0.0))
    # 20 top return shoes Z_c=1915 mm (average with 45 == 980.0 mm!)
    for i in range(20):
        x = -4100.0 + (8300.0 * i / 19.0)
        poses.append((x, side_y, 1915.0, 0.0))
    # 5 rear arc shoes around (-4245, side_y, 980) with radius ~800 (outer face at -5085)
    for k in range(5):
        ang = math.radians(115.0 + 130.0 * k / 4.0)  # 115..245 deg
        r = 795.0
        x = -4245.0 + r * math.cos(ang)
        z = 980.0 + r * math.sin(ang)
        poses.append((x, side_y, z, math.degrees(ang) - 90.0))
    # 5 front arc shoes around (+4295, side_y, 980) with radius ~745 (outer face at +5085)
    for k in range(5):
        ang = math.radians(-65.0 + 130.0 * k / 4.0)  # -65..+65 deg
        r = 745.0
        x = 4295.0 + r * math.cos(ang)
        z = 980.0 + r * math.sin(ang)
        poses.append((x, side_y, z, math.degrees(ang) - 90.0))
    return poses


def build_part_compound(r: dict[str, str], rho: float, ms: dict[str, Any]) -> bd.Compound:
    """Construct parametric build123d Compound in global {0} (mm) for a single BOM row."""
    pid = r["part_id"]
    qty = int(r["qty"])
    shp = r["shape_type"]
    L = float(r["dim_L_mm"])
    W = float(r["dim_W_mm"])
    H = float(r["dim_H_mm"])
    OD = float(r["dim_OD_mm"])
    ID = float(r["dim_ID_mm"])
    t = float(r["wall_t_mm"])
    cx = float(r["cg_x_mm"])
    cy = float(r["cg_y_mm"])
    cz = float(r["cg_z_mm"])
    um = float(r["unit_mass_kg"])
    vreq = (um / rho) * 1e9  # mm^3 per unit
    gauge_half = float(ms["subsystems"]["M01_undercarriage_crawlers"]["track_centerline_gauge_m"]["value"]) * 500.0  # 3696.0 mm

    children: list[bd.Shape] = []

    # --- Custom & Special Subsystem Geometries ---
    if pid == "M01-01":
        # Central kingpin bore ID=700 mm so M02-05 clears cleanly (<1.1% volume diff)
        children.append(_place(_hollow_box_solid(L, W, H, t, bore_d=700.0), cx, cy, cz))
    elif pid == "M01-02":
        ys = [-1900.0, -1300.0, -700.0, 700.0, 1300.0, 1900.0]
        base = _box_solid(L, W, H)
        for y in ys:
            children.append(_place(base, cx, y, cz))
    elif pid == "M01-03":
        base = _hollow_tube_along("Y", L, W, H, t)
        for sx in (-1700.0, 1700.0):
            for sy in (-3040.0, 3040.0):
                children.append(_place(base, sx, sy, cz))
    elif pid == "M01-04":
        # Lower swing rail shifted -90 mm from 2100 -> 2010 (Z=[1840, 2180]) for +5 mm clear below M02-06
        children.append(_place(_cyl_solid("Z", OD / 2.0, H, ID), cx, cy, 2010.0))
    elif pid == "M01-05":
        base = _hollow_tube_along("X", L, W, H, t)
        for sy in (-gauge_half, gauge_half):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M01-06":
        base = _box_solid(L, W, H)
        xs = [-3500.0 + i * 1000.0 for i in range(8)]
        for sy in (-gauge_half, gauge_half):
            for x in xs:
                children.append(_place(base, x, sy, cz))
    elif pid == "M01-07":
        base = _box_solid(L, W, H)
        for sy in (-gauge_half, gauge_half):
            for sx, sy0, sz, ryd in _crawler_shoe_poses(sy):
                children.append(_place(base, sx, sy0, sz, ry=ryd))
    elif pid == "M01-08":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-gauge_half, gauge_half):
            for sx, sy0, sz, ryd in _crawler_shoe_poses(sy):
                children.append(_place(base, sx, sy0, sz, ry=ryd))
    elif pid in ("M01-09", "M01-10"):
        base = _webbed_wheel_solid(OD, ID, W, t, vreq)
        for sy in (-gauge_half, gauge_half):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M01-11":
        base = _cyl_solid("Y", OD / 2.0, W)
        xs = [-3150.0 + i * 1050.0 for i in range(7)]
        for sy in (-gauge_half, gauge_half):
            for x in xs:
                children.append(_place(base, x, sy, cz))
    elif pid == "M01-12":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-gauge_half, gauge_half):
            for x in (-2200.0, 2200.0):
                children.append(_place(base, x, sy, cz))
    elif pid in ("M01-13", "M01-15", "M01-16"):
        base = _hollow_box_solid(L, W, H, t) if shp == "HOLLOW_BOX" else _cyl_solid("X" if L > 0 else "Y", OD / 2.0, max(L, W))
        for sy in (-gauge_half, gauge_half):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M01-14":
        base = _cyl_solid("X", OD / 2.0, L)
        for sy in (-2800.0, 2800.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M02-02":
        base = _ibeam_solid(L, W, H, t)
        for sy in (-3600.0, -1200.0, 1200.0, 3600.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M02-03":
        base = _box_solid(L, W, H)
        for i in range(10):
            x = -8000.0 + i * (12000.0 / 9.0)
            children.append(_place(base, x, cy, cz))
    elif pid == "M02-04":
        base = _box_solid(L, W, H)
        for sy in (-1100.0, 1100.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M02-06":
        # Upper roller rail shifted +65 mm from 2250 -> 2315 (Z=[2185, 2445]) for +5 mm clear above M01-04
        children.append(_place(_cyl_solid("Z", OD / 2.0, H, ID), cx, cy, 2315.0))
    elif pid == "M02-08":
        base = _box_solid(L, W, H)
        for row_z in (cz - 480.0, cz + 480.0):
            for k in range(5):
                y = -3200.0 + k * 1600.0
                children.append(_place(base, cx, y, row_z))
    elif pid == "M02-10":
        # 16 vertical columns along Z (dim_L=3900 is column height)
        base = _hollow_tube_along("Z", W, H, L, t)
        for sy in (-4100.0, 4100.0):
            for i in range(8):
                x = -6500.0 + i * (9000.0 / 7.0)
                children.append(_place(base, x, sy, cz))
    elif pid == "M02-12":
        children.append(_place(_hollow_tube_along("X", L, W, H, t), cx, cy, cz))
    elif pid == "M02-15":
        base = _box_solid(L, W, H)
        for i in range(6):
            x = cx - 2250.0 + i * 900.0
            children.append(_place(base, x, cy, cz))
    elif pid == "M03-01":
        for sy_d, sy_a in ((-2500.0, -2100.0), (2500.0, 2100.0)):
            shp_leg, _ = _gantry_leg_transform((3000.0, sy_d, 3250.0), (2000.0, sy_a, 11000.0), W, H, t, L)
            children.append(shp_leg)
    elif pid == "M03-02":
        for sy_d, sy_a in ((-2400.0, -2100.0), (2400.0, 2100.0)):
            shp_leg, _ = _gantry_leg_transform((-6800.0, sy_d, 3250.0), (2000.0, sy_a, 11000.0), W, H, t, L)
            children.append(shp_leg)
    elif pid == "M03-03":
        children.append(_place(_hollow_tube_along("Y", L, W, H, t), cx, cy, cz))
    elif pid == "M03-04":
        base = _webbed_wheel_solid(OD, ID, W, t, vreq)
        for sy in (-1250.0, 1250.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M03-05":
        base = _cyl_solid("Y", OD / 2.0, W)
        for px, py, pz in ((3000.0, -2500.0, 3250.0), (3000.0, 2500.0, 3250.0), (-6800.0, -2400.0, 3250.0), (-6800.0, 2400.0, 3250.0), (2000.0, -2100.0, 11000.0), (2000.0, 2100.0, 11000.0)):
            children.append(_place(base, px, py, pz))
    elif pid == "M04-01":
        children.append(_place(_hollow_tube_along("X", L, W, H, t), cx, cy, cz, ry=-45.0))
    elif pid == "M04-02":
        for sy_f, sy_m in ((-1100.0, -700.0), (1100.0, 700.0)):
            shp_arm, _ = _gantry_leg_transform((3415.0, sy_f, 3955.0), (5041.0, sy_m, 5581.0), W, H, t, L)
            children.append(shp_arm)
    elif pid == "M04-03":
        base = _bake(_box_solid(L, W, H).rotate(bd.Axis.Y, -45.0))
        s_step = 1200.0 * math.sqrt(0.5)
        for k in range(-5, 6):
            children.append(_place(base, cx + k * s_step, cy, cz + k * s_step))
    elif pid == "M04-04":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-1100.0, 1100.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M04-05":
        base = _cyl_solid("Y", OD / 2.0, W, ID)
        for sy in (-1300.0, -900.0, 900.0, 1300.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M04-06":
        base = _cyl_solid("Y", OD / 2.0, W, ID)
        for sy in (-1050.0, 1050.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M04-07":
        base = _box_solid(L, W, H)
        for sy in (-700.0, 700.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M04-08":
        children.append(_place(_hollow_tube_along("X", L, W, H, t), cx, cy, cz, ry=-45.0))
    elif pid in ("M05-01", "M05-03", "M05-04", "M05-05", "M05-08", "M05-09"):
        if shp == "CUSTOM_EXTRUSION":
            base = _hollow_tube_along("X", L, W, H, t)
        elif shp == "HOLLOW_BOX":
            base = _hollow_box_solid(L, W, H, t)
        elif shp == "HOLLOW_CYLINDER":
            base = _cyl_solid("Y", OD / 2.0, W, ID)
        else:
            base = _box_solid(L, W, H)
        for sy in (-1050.0, 1050.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M05-02":
        base = _hollow_tube_along("Y", L, W, H, t)
        for x in (4500.0, 13600.0):
            children.append(_place(base, x, cy, cz))
    elif pid == "M05-06":
        base = _box_solid(L, W, H)
        for sy in (-1050.0, 1050.0):
            for sz in (cz - 420.0, cz + 420.0):
                children.append(_place(base, cx, sy, sz))
    elif pid == "M06-01":
        base = _box_solid(L, W, H)
        for sy in (-1769.0, 1769.0):
            children.append(_place(base, cx, sy, cz))
    elif pid in ("M06-05", "M06-06", "M06-07", "M06-08", "M06-09"):
        base, xoff = _wedge_solid(L, W, H, fill=0.72)
        if qty == 1:
            children.append(_place(base, cx - xoff, cy, cz))
        elif qty == 2:
            for sy in (-1780.0, 1780.0):
                children.append(_place(base, cx - xoff, sy, cz))
        elif qty == 5:
            for y in (-1200.0, -600.0, 0.0, 600.0, 1200.0):
                children.append(_place(base, cx - xoff, y, cz))
        elif qty == 6:
            for i in range(6):
                y = -1500.0 + i * 600.0
                children.append(_place(base, cx - xoff, y, cz))
    elif pid == "M06-10":
        children.append(_place(_hollow_tube_along("Y", L, W, H, t), cx, cy, cz))
    elif pid == "M06-11":
        for sy in (-1300.0, 1300.0):
            children.append(_cyl_between((14200.0, sy, 9600.0), (16200.0, sy, 9100.0), OD, L))
    elif pid == "M06-14":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-1400.0, 1400.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M07-01":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-1500.0, 1500.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M07-04":
        base = _cyl_solid("Y", OD / 2.0, W)
        for sy in (-900.0, 900.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M07-07":
        base = _cyl_solid("Y", OD / 2.0, W, ID)
        for sy in (-1500.0, 1500.0):
            children.append(_place(base, cx, sy, cz))
    elif pid in ("M07-11", "M07-12", "M07-13"):
        base = _cyl_solid("Z", OD / 2.0, H, ID)
        for sy in (-1800.0, 1800.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M08-01":
        base = _webbed_wheel_solid(OD, ID, W, t, vreq)
        for sy in (-220.0, 220.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M08-03":
        base = _webbed_wheel_solid(OD, ID, W, t, vreq)
        for sy in (-150.0, 150.0):
            children.append(_place(base, cx, sy, cz))
    elif pid == "M08-05":
        p5 = (14375.0, 0.0, 14915.0)
        p6 = (15765.0, 0.0, 10355.0)
        dx_r, dz_r = p6[0] - p5[0], p6[2] - p5[2]
        ang_r = math.degrees(math.atan2(dx_r, -dz_r))
        strand_len = H / 10.0
        single_strand = _bake(_cyl_solid("Z", OD / 2.0, strand_len).rotate(bd.Axis.Y, -ang_r))
        for sy in (-220.0, 220.0):
            passes = []
            for k in range(10):
                dx_p = ((k // 5) - 0.5) * 65.0
                dy_p = ((k % 5) - 2.0) * 65.0
                passes.append(_place(single_strand, cx + dx_p, sy + dy_p, cz))
            children.append(bd.Compound(children=passes))
    elif pid == "M08-06":
        for sy in (-1350.0, -1150.0, 1150.0, 1350.0):
            children.append(_cyl_between((2000.0, sy, 11000.0), (13528.0, sy, 14068.0), OD, L))
    elif pid == "M08-07":
        dx = 13528.0 - 2000.0
        dz = 14068.0 - 11000.0
        ang = math.degrees(math.atan2(-dz, dx))
        base = _cyl_solid("X", OD / 2.0, L)
        for end_pt in ((2000.0, 11000.0), (13528.0, 14068.0)):
            for sy in (-1350.0, -1150.0, 1150.0, 1350.0):
                children.append(_place(base, end_pt[0], sy, end_pt[1], ry=ang))
    elif pid == "M08-08":
        half_span = _bake(_cyl_solid("X", OD / 2.0, L / 2.0).rotate(bd.Axis.Y, -17.07))
        children.append(bd.Compound(children=[
            _place(half_span, cx, cy - 25.0, cz),
            _place(half_span, cx, cy + 25.0, cz),
        ]))
    else:
        if shp in ("BOX", "PLATE"):
            children.append(_place(_box_solid(L, W, H), cx, cy, cz))
        elif shp == "HOLLOW_BOX":
            children.append(_place(_hollow_box_solid(L, W, H, t), cx, cy, cz))
        elif shp == "CYLINDER":
            ax = "X" if L > max(W, H) else ("Y" if W > max(L, H) else "Z")
            children.append(_place(_cyl_solid(ax, OD / 2.0, max(L, W, H)), cx, cy, cz))
        elif shp == "HOLLOW_CYLINDER":
            ax = "X" if L > max(W, H) else ("Y" if W > max(L, H) else "Z")
            children.append(_place(_cyl_solid(ax, OD / 2.0, max(L, W, H), ID), cx, cy, cz))
        else:
            children.append(_place(_box_solid(L, W, H), cx, cy, cz))

    assert len(children) == qty, f"{pid}: built {len(children)} instances vs BOM qty={qty}"
    return bd.Compound(children=children)


def _measure_solid(shape: bd.Shape, rho: float) -> dict[str, Any]:
    gp = GProp_GProps()
    BRepGProp.VolumeProperties_s(shape.wrapped, gp)
    vol_mm3 = float(gp.Mass())
    vol_m3 = vol_mm3 * 1e-9
    cad_mass = vol_m3 * rho
    cg = gp.CentreOfMass()
    mat = gp.MatrixOfInertia()
    scale_i = rho * 1e-15  # mm^5 * kg/m^3 -> kg*m^2
    inertia = [
        [float(mat.Value(1, 1)) * scale_i, float(mat.Value(1, 2)) * scale_i, float(mat.Value(1, 3)) * scale_i],
        [float(mat.Value(2, 1)) * scale_i, float(mat.Value(2, 2)) * scale_i, float(mat.Value(2, 3)) * scale_i],
        [float(mat.Value(3, 1)) * scale_i, float(mat.Value(3, 2)) * scale_i, float(mat.Value(3, 3)) * scale_i],
    ]
    bb = shape.bounding_box()
    return {
        "volume_m3": vol_m3,
        "cad_mass_kg": cad_mass,
        "cg_mm": [float(cg.X()), float(cg.Y()), float(cg.Z())],
        "inertia_tensor_kg_m2": inertia,
        "bbox_mm": {
            "xmin": float(bb.min.X), "ymin": float(bb.min.Y), "zmin": float(bb.min.Z),
            "xmax": float(bb.max.X), "ymax": float(bb.max.Y), "zmax": float(bb.max.Z),
        },
    }


def _read_binary_stl_triangles(path: Path) -> bytes:
    """Return tightly packed float32 xyz vertex bytes (9 floats per tri = 3 vertices * 3 floats) and tri count & min/max."""
    data = path.read_bytes()
    n_tri = struct.unpack("<I", data[80:84])[0]
    verts = bytearray()
    vmin = [float("inf"), float("inf"), float("inf")]
    vmax = [float("-inf"), float("-inf"), float("-inf")]
    off = 84
    for _ in range(n_tri):
        # skip normal (12 bytes), read 3 vertices (36 bytes), skip attr (2 bytes)
        vbytes = data[off + 12 : off + 48]
        verts.extend(vbytes)
        coords = struct.unpack("<9f", vbytes)
        for k in range(0, 9, 3):
            for ax in range(3):
                val = coords[k + ax]
                if val < vmin[ax]:
                    vmin[ax] = val
                if val > vmax[ax]:
                    vmax[ax] = val
        off += 50
    return bytes(verts), n_tri * 3, vmin, vmax


def _build_glb_from_meshes(out_path: Path, parts_for_glb: list[dict[str, Any]]) -> None:
    """Assemble valid glTF 2.0 binary (.glb) with >= 92 named nodes using actual STL triangle meshes (in mm)."""
    bin_blob = bytearray()
    buffer_views = []
    accessors = []
    meshes = []
    nodes = []
    materials = []

    sub_list = sorted(SUBSYSTEM_COLORS.keys())
    sub_to_mat_idx = {s: i for i, s in enumerate(sub_list)}
    for s in sub_list:
        materials.append({
            "name": s,
            "pbrMetallicRoughness": {
                "baseColorFactor": SUBSYSTEM_COLORS[s],
                "metallicFactor": 0.35,
                "roughnessFactor": 0.55,
            },
        })

    for idx, entry in enumerate(parts_for_glb):
        stl_path = ROOT_DIR / entry["stl_path"]
        vbytes, vcount, vmin, vmax = _read_binary_stl_triangles(stl_path)
        while len(bin_blob) % 4 != 0:
            bin_blob.append(0)
        byte_offset = len(bin_blob)
        bin_blob.extend(vbytes)

        bv_idx = len(buffer_views)
        buffer_views.append({
            "buffer": 0,
            "byteOffset": byte_offset,
            "byteLength": len(vbytes),
            "target": 34962,  # ARRAY_BUFFER
        })
        acc_idx = len(accessors)
        accessors.append({
            "bufferView": bv_idx,
            "componentType": 5126,  # FLOAT
            "count": vcount,
            "type": "VEC3",
            "min": vmin,
            "max": vmax,
        })
        meshes.append({
            "name": entry["glb_node_name"],
            "primitives": [{
                "attributes": {"POSITION": acc_idx},
                "material": sub_to_mat_idx[entry["subsystem"]],
            }],
        })
        nodes.append({"name": entry["glb_node_name"], "mesh": idx})

    while len(bin_blob) % 4 != 0:
        bin_blob.append(0)

    gltf_json = {
        "asset": {"version": "2.0", "generator": "TYHI-WK20-CAD-Builder"},
        "scene": 0,
        "scenes": [{"name": "WK20_Full_Assembly", "nodes": list(range(len(nodes)))}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": materials,
        "accessors": accessors,
        "bufferViews": buffer_views,
        "buffers": [{"byteLength": len(bin_blob)}],
    }
    json_bytes = json.dumps(gltf_json, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_blob)
    glb = bytearray()
    glb.extend(struct.pack("<III", 0x46546C67, 2, total_len))
    glb.extend(struct.pack("<II", len(json_bytes), 0x4E4F534A))
    glb.extend(json_bytes)
    glb.extend(struct.pack("<II", len(bin_blob), 0x004E4942))
    glb.extend(bin_blob)
    out_path.write_bytes(bytes(glb))


def main() -> None:
    t0 = time.time()
    STEP_DIR.mkdir(parents=True, exist_ok=True)
    MESH_DIR.mkdir(parents=True, exist_ok=True)
    for stale in list(STEP_DIR.glob("*.step")) + list(MESH_DIR.glob("*.stl")):
        stale.unlink()

    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    mats = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    with open(SPEC_DIR / "wk20_bom.csv", encoding="utf-8", newline="") as f:
        bom = list(csv.DictReader(f))

    sub_solids: dict[str, list[bd.Shape]] = {k: [] for k in SUBSYSTEM_COLORS}
    manifest_parts: dict[str, dict[str, Any]] = {}
    parts_for_glb: list[dict[str, Any]] = []

    print(f"Building {len(bom)} canonical TYHI WK-20 B-Rep parts from spec/...")
    for r in bom:
        pid = r["part_id"]
        sub = r["subsystem_group"]
        mat_id = r["material_id"]
        rho = float(mats[mat_id]["density_kg_m3"])
        bom_mass = float(r["total_mass_kg"])
        slug = _slug(r["name"])

        comp = build_part_compound(r, rho, master)
        sub_solids[sub].extend(bd.Shape(s.wrapped) for s in comp.solids())

        step_rel = f"cad/step/{pid}_{slug}.step"
        stl_rel = f"cad/mesh/{pid}_{slug}.stl"
        bd.export_step(comp, str(ROOT_DIR / step_rel))
        # Use coarse deflection on massive track-shoe / rope arrays to keep STL/GLB compact
        tol = 8.0 if int(r["qty"]) > 12 or r["shape_type"] == "COMPOUND_ROPE" else 3.0
        bd.export_stl(comp, str(ROOT_DIR / stl_rel), tolerance=tol, angular_tolerance=0.25)

        meas = _measure_solid(comp, rho)
        err_pct = abs(meas["cad_mass_kg"] - bom_mass) / max(bom_mass, 1e-6) * 100.0
        node_name = f"{pid}_{slug}"

        entry = {
            "part_id": pid,
            "name": r["name"],
            "subsystem": sub,
            "qty": int(r["qty"]),
            "shape_type": r["shape_type"],
            "step_path": step_rel,
            "stl_path": stl_rel,
            "glb_node_name": node_name,
            "material_id": mat_id,
            "density_kg_m3": rho,
            "volume_m3": round(meas["volume_m3"], 6),
            "cad_mass_kg": round(meas["cad_mass_kg"], 3),
            "bom_mass_kg": bom_mass,
            "mass_error_pct": round(err_pct, 4),
            "bbox_mm": {k: round(v, 3) for k, v in meas["bbox_mm"].items()},
            "cg_mm": [round(v, 3) for v in meas["cg_mm"]],
            "inertia_tensor_kg_m2": [[round(x, 4) for x in row] for row in meas["inertia_tensor_kg_m2"]],
        }
        manifest_parts[pid] = entry
        parts_for_glb.append(entry)

    # Export all 8 canonical subsystem STEPs
    sub_summaries: dict[str, dict[str, Any]] = {}
    all_solids: list[bd.Shape] = []
    for sub, sols in sub_solids.items():
        sub_assy = bd.Compound(children=[bd.Shape(s.wrapped) for s in sols])
        sub_step_rel = f"cad/step/{sub}.step"
        bd.export_step(sub_assy, str(ROOT_DIR / sub_step_rel))
        all_solids.extend(bd.Shape(s.wrapped) for s in sols)
        sub_parts = [p for p in manifest_parts.values() if p["subsystem"] == sub]
        sub_summaries[sub] = {
            "step_path": sub_step_rel,
            "part_count": len(sub_parts),
            "cad_mass_kg": round(sum(p["cad_mass_kg"] for p in sub_parts), 2),
            "bom_mass_kg": round(sum(p["bom_mass_kg"] for p in sub_parts), 2),
        }

    # Export full machine STEP & STL
    full_assy = bd.Compound(children=all_solids)
    full_step_rel = "cad/step/wk20_full_assembly.step"
    full_stl_rel = "cad/mesh/wk20_full_assembly.stl"
    bd.export_step(full_assy, str(ROOT_DIR / full_step_rel))
    bd.export_stl(full_assy, str(ROOT_DIR / full_stl_rel), tolerance=8.0, angular_tolerance=0.3)

    # Build 92-node GLB directly from actual STL triangles
    _build_glb_from_meshes(GLB_PATH, parts_for_glb)

    total_cad_kg = sum(p["cad_mass_kg"] for p in manifest_parts.values())
    total_bom_kg = sum(p["bom_mass_kg"] for p in manifest_parts.values())
    full_bb = full_assy.bounding_box()

    manifest = {
        "schema_version": "2.0.0",
        "target_machine": "TYHI WK-20 Electric Rope Mining Shovel (V1_AMLOHRI_2016)",
        "unit": "mm",
        "coordinate_system": "ISO right-hand {0}: +X forward, +Y port, +Z up; Z=0 ground plane",
        "part_count": len(manifest_parts),
        "total_cad_mass_kg": round(total_cad_kg, 2),
        "total_bom_mass_kg": round(total_bom_kg, 2),
        "overall_mass_error_pct": round(abs(total_cad_kg - total_bom_kg) / total_bom_kg * 100.0, 4),
        "overall_bbox_mm": {
            "xmin": round(float(full_bb.min.X), 2),
            "ymin": round(float(full_bb.min.Y), 2),
            "zmin": round(float(full_bb.min.Z), 2),
            "xmax": round(float(full_bb.max.X), 2),
            "ymax": round(float(full_bb.max.Y), 2),
            "zmax": round(float(full_bb.max.Z), 2),
        },
        "full_assembly_glb": "cad/wk20_assembly.glb",
        "full_assembly_step": full_step_rel,
        "full_assembly_stl": full_stl_rel,
        "subsystems": sub_summaries,
        "parts": manifest_parts,
    }
    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    dt = time.time() - t0
    print(f"Built {len(manifest_parts)} parts in {dt:.1f}s | CAD={total_cad_kg:,.2f} kg vs BOM={total_bom_kg:,.2f} kg ({manifest['overall_mass_error_pct']:.4f}%)")
    print(f"Overall bbox (mm): X=[{manifest['overall_bbox_mm']['xmin']}, {manifest['overall_bbox_mm']['xmax']}], Y=[{manifest['overall_bbox_mm']['ymin']}, {manifest['overall_bbox_mm']['ymax']}], Z=[{manifest['overall_bbox_mm']['zmin']}, {manifest['overall_bbox_mm']['zmax']}]")


if __name__ == "__main__":
    main()
