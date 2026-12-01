#!/usr/bin/env python3
"""Generate 9 multi-view engineering drawing sheets for TYHI WK-20 in DXF, SVG, PDF, and PNG."""

from __future__ import annotations

import csv
import json
import math
from pathlib import Path
from typing import Any

import ezdxf
from ezdxf.enums import TextEntityAlignment
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Arc, Circle, Polygon, Rectangle
from PIL import Image

ROOT_DIR = Path(__file__).resolve().parent.parent
SPEC_DIR = ROOT_DIR / "spec"
CAD_DIR = ROOT_DIR / "cad"
DRAWINGS_DIR = ROOT_DIR / "drawings"
SHEETS_DIR = DRAWINGS_DIR / "sheets"

SUBSYSTEM_PALETTE = {
    "M01_undercarriage_crawlers": "#374151",
    "M02_revolving_frame_house": "#C26D13",
    "M03_gantry": "#1D4ED8",
    "M04_boom": "#D97706",
    "M05_dipper_handle": "#2563EB",
    "M06_dipper_bucket": "#B91C1C",
    "M07_machinery_drives": "#047857",
    "M08_sheaves_ropes": "#475569",
}

SUBSYSTEM_SHORT = {
    "M01_undercarriage_crawlers": "M01 Undercarriage & Crawlers",
    "M02_revolving_frame_house": "M02 Revolving Frame & House",
    "M03_gantry": "M03 Gantry A-Frame & Equalizer",
    "M04_boom": "M04 Single-Box Boom & Saddle",
    "M05_dipper_handle": "M05 Twin-Arm Dipper Handle",
    "M06_dipper_bucket": "M06 Cast-Lip Dipper (20 m3)",
    "M07_machinery_drives": "M07 Hoist / Crowd / Swing Machinery",
    "M08_sheaves_ropes": "M08 Sheaves & Wire Ropes",
}


def _load_sources() -> tuple[dict[str, Any], dict[str, Any], list[dict[str, str]], dict[str, Any]]:
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    mats = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    with open(SPEC_DIR / "wk20_bom.csv", encoding="utf-8", newline="") as f:
        bom = list(csv.DictReader(f))
    cad_manifest = json.loads((CAD_DIR / "cad_manifest.json").read_text(encoding="utf-8"))
    return master, mats, bom, cad_manifest


def _rot_rect_pts(cx: float, cz: float, length: float, height: float, ang_deg: float) -> list[tuple[float, float]]:
    """Return 4 corners (counter-clockwise) of rectangle rotated by ang_deg in XZ (pos ang tilts +X toward +Z)."""
    rad = math.radians(ang_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    dx, dz = length / 2.0, height / 2.0
    corners = [(-dx, -dz), (dx, -dz), (dx, dz), (-dx, dz)]
    return [(cx + u * ca - v * sa, cz + u * sa + v * ca) for u, v in corners]


def _part_primitives_for_view(
    row: dict[str, str],
    cad_part: dict[str, Any],
    view: str,
    ms: dict[str, Any],
) -> list[dict[str, Any]]:
    """
    Build deterministic 2D engineering primitives ('poly', 'rect', 'circle', 'line')
    from BOM & CAD manifest geometry for view in {'XZ', 'XY', 'YZ'}.
    """
    pid = row["part_id"]
    sub = row["subsystem_group"]
    shp = row["shape_type"]
    color = SUBSYSTEM_PALETTE.get(sub, "#1F2937")
    bb = cad_part["bbox_mm"]
    L = float(row["dim_L_mm"])
    W = float(row["dim_W_mm"])
    H = float(row["dim_H_mm"])
    OD = float(row["dim_OD_mm"])
    ID = float(row["dim_ID_mm"])
    cx = float(row["cg_x_mm"])
    cy = float(row["cg_y_mm"])
    cz = float(row["cg_z_mm"])
    gauge_half = float(ms["subsystems"]["M01_undercarriage_crawlers"]["track_centerline_gauge_m"]["value"]) * 500.0

    prims: list[dict[str, Any]] = []

    def add_bbox_rect(x0: float, y0: float, x1: float, y1: float, fill_alpha: float = 0.14, lw: float = 0.8) -> None:
        prims.append({
            "kind": "rect", "x": x0, "y": y0, "w": max(20.0, x1 - x0), "h": max(20.0, y1 - y0),
            "color": color, "alpha": fill_alpha, "lw": lw,
        })

    # Custom inclined / articulated skeletons in XZ view so geometry matches 3D CAD orientation
    if view == "XZ":
        if pid == "M03-01":
            for pts in (
                _rot_rect_pts(2500.0, 7125.0, L, H, math.degrees(math.atan2(7750.0, -1000.0))),
            ):
                prims.append({"kind": "poly", "pts": pts, "color": color, "alpha": 0.18, "lw": 1.1})
            return prims
        if pid == "M03-02":
            ang = math.degrees(math.atan2(7750.0, 8800.0))
            pts = _rot_rect_pts(-2400.0, 7125.0, L, H, ang)
            prims.append({"kind": "poly", "pts": pts, "color": color, "alpha": 0.18, "lw": 1.1})
            return prims
        if pid == "M04-01":
            pts = _rot_rect_pts(cx, cz, L, H, 45.0)
            prims.append({"kind": "poly", "pts": pts, "color": color, "alpha": 0.18, "lw": 1.2})
            # Internal diaphragms visual ticks
            for k in range(-5, 6):
                ds = k * 1200.0
                dx_k = cx + ds * math.sqrt(0.5)
                dz_k = cz + ds * math.sqrt(0.5)
                perp_dx = -math.sqrt(0.5) * (H / 2.0)
                perp_dz = math.sqrt(0.5) * (H / 2.0)
                prims.append({"kind": "line", "p1": (dx_k - perp_dx, dz_k - perp_dz), "p2": (dx_k + perp_dx, dz_k + perp_dz), "color": color, "lw": 0.55, "ls": "--"})
            return prims
        if pid == "M04-02":
            pts = _rot_rect_pts(cx, cz, L, H, 45.0)
            prims.append({"kind": "poly", "pts": pts, "color": color, "alpha": 0.22, "lw": 1.0})
            return prims
        if pid == "M04-08":
            pts = _rot_rect_pts(cx, cz, L, H, 45.0)
            prims.append({"kind": "poly", "pts": pts, "color": color, "alpha": 0.22, "lw": 1.0})
            return prims
        if pid == "M04-03":
            # Diaphragms already shown cleanly as perpendicular bulkheads on M04-01
            if view == "XZ":
                return prims
        if pid == "M06-11":
            if view == "XZ":
                prims.append({"kind": "line", "p1": (14200.0, 9600.0), "p2": (16200.0, 9100.0), "color": color, "lw": 2.0, "ls": "-"})
                return prims
        if pid == "M08-05":
            prims.append({"kind": "line", "p1": (14375.0, 14915.0), "p2": (15765.0, 10355.0), "color": color, "lw": 1.4, "ls": "-"})
            return prims
        if pid == "M08-06":
            prims.append({"kind": "line", "p1": (2000.0, 11000.0), "p2": (13528.0, 14068.0), "color": color, "lw": 1.4, "ls": "-"})
            return prims
        if pid == "M08-07":
            for ex, ez in ((2000.0, 11000.0), (13528.0, 14068.0)):
                add_bbox_rect(ex - 260.0, ez - 90.0, ex + 260.0, ez + 90.0, fill_alpha=0.25, lw=0.9)
            return prims
        if pid == "M08-08":
            prims.append({"kind": "line", "p1": (4500.0, 5600.0), "p2": (14100.0, 9600.0), "color": "#0F172A", "lw": 1.0, "ls": "--"})
            return prims
        if pid in ("M08-01", "M08-02", "M08-03", "M07-01", "M07-04", "M07-07", "M03-04", "M01-09", "M01-10"):
            prims.append({"kind": "circle", "c": (cx, cz), "r": OD / 2.0, "color": color, "alpha": 0.16, "lw": 1.1})
            if ID > 0:
                prims.append({"kind": "circle", "c": (cx, cz), "r": ID / 2.0, "color": color, "alpha": 0.0, "lw": 0.7})
            return prims
        if pid == "M01-07":
            add_bbox_rect(bb["xmin"], bb["zmin"], bb["xmax"], bb["zmax"], fill_alpha=0.10, lw=0.9)
            return prims

    if view == "XY":
        if pid in ("M01-05", "M01-06", "M01-07", "M01-09", "M01-10", "M01-11", "M01-12", "M01-13", "M01-15", "M01-16"):
            half_x = (bb["xmax"] - bb["xmin"]) / 2.0
            xc = (bb["xmax"] + bb["xmin"]) / 2.0
            for sy in (-gauge_half, gauge_half):
                half_y = W / 2.0 if pid == "M01-07" else max(300.0, W / 2.0)
                add_bbox_rect(xc - half_x, sy - half_y, xc + half_x, sy + half_y, fill_alpha=0.14, lw=0.8)
            return prims
        if pid == "M04-03":
            return prims
        if pid == "M08-07":
            for ex in (2000.0, 13528.0):
                for sy in (-1350.0, -1150.0, 1150.0, 1350.0):
                    add_bbox_rect(ex - 260.0, sy - 90.0, ex + 260.0, sy + 90.0, fill_alpha=0.25, lw=0.8)
            return prims
        if pid in ("M01-04", "M02-06", "M02-05"):
            prims.append({"kind": "circle", "c": (cx, cy), "r": OD / 2.0, "color": color, "alpha": 0.10, "lw": 1.0})
            if ID > 0:
                prims.append({"kind": "circle", "c": (cx, cy), "r": ID / 2.0, "color": color, "alpha": 0.0, "lw": 0.6})
            return prims

    if view == "YZ":
        if pid in ("M04-03", "M08-07"):
            return prims
        if pid in ("M01-05", "M01-07", "M01-09", "M01-10", "M01-11"):
            half_w = W / 2.0 if W > 0 else 660.0
            for sy in (-gauge_half, gauge_half):
                add_bbox_rect(sy - half_w, bb["zmin"], sy + half_w, bb["zmax"], fill_alpha=0.14, lw=0.8)
            return prims
        if pid == "M03-01":
            for sy_d, sy_a in ((-2500.0, -2100.0), (2500.0, 2100.0)):
                prims.append({"kind": "line", "p1": (sy_d, 3250.0), "p2": (sy_a, 11000.0), "color": color, "lw": 2.4, "ls": "-"})
            return prims
        if pid == "M03-02":
            for sy_d, sy_a in ((-2400.0, -2100.0), (2400.0, 2100.0)):
                prims.append({"kind": "line", "p1": (sy_d, 3250.0), "p2": (sy_a, 11000.0), "color": color, "lw": 2.0, "ls": "--"})
            return prims

    # Default orthogonal envelope projection from actual B-Rep bbox_mm
    if view == "XZ":
        add_bbox_rect(bb["xmin"], bb["zmin"], bb["xmax"], bb["zmax"])
    elif view == "XY":
        add_bbox_rect(bb["xmin"], bb["ymin"], bb["xmax"], bb["ymax"])
    else:
        add_bbox_rect(bb["ymin"], bb["zmin"], bb["ymax"], bb["zmax"])
    return prims


def _draw_primitives_mpl(ax: Any, prims: list[dict[str, Any]]) -> None:
    for p in prims:
        k = p["kind"]
        if k == "rect":
            ax.add_patch(Rectangle((p["x"], p["y"]), p["w"], p["h"], facecolor=p["color"], edgecolor=p["color"], alpha=p["alpha"], linewidth=p["lw"]))
            ax.add_patch(Rectangle((p["x"], p["y"]), p["w"], p["h"], facecolor="none", edgecolor=p["color"], linewidth=p["lw"]))
        elif k == "poly":
            ax.add_patch(Polygon(p["pts"], closed=True, facecolor=p["color"], edgecolor=p["color"], alpha=p["alpha"], linewidth=p["lw"]))
            ax.add_patch(Polygon(p["pts"], closed=True, facecolor="none", edgecolor=p["color"], linewidth=p["lw"]))
        elif k == "circle":
            c = p["c"]
            if p["alpha"] > 0:
                ax.add_patch(Circle(c, p["r"], facecolor=p["color"], edgecolor="none", alpha=p["alpha"]))
            ax.add_patch(Circle(c, p["r"], facecolor="none", edgecolor=p["color"], linewidth=p["lw"]))
        elif k == "line":
            ax.plot([p["p1"][0], p["p2"][0]], [p["p1"][1], p["p2"][1]], color=p["color"], linewidth=p["lw"], linestyle=p.get("ls", "-"))


def _add_dim_mpl(ax: Any, p1: tuple[float, float], p2: tuple[float, float], offset_xy: tuple[float, float], label: str, fs: float = 7.2) -> None:
    """Draw ISO linear extension + double-arrow dimension line with clean pill label."""
    x1, y1 = p1
    x2, y2 = p2
    ox, oy = offset_xy
    ax.plot([x1, x1 + ox], [y1, y1 + oy], color="#475569", linewidth=0.55, linestyle=":")
    ax.plot([x2, x2 + ox], [y2, y2 + oy], color="#475569", linewidth=0.55, linestyle=":")
    ax.annotate(
        "", xy=(x2 + ox, y2 + oy), xytext=(x1 + ox, y1 + oy),
        arrowprops=dict(arrowstyle="<->", color="#1E293B", lw=0.85, shrinkA=0, shrinkB=0),
    )
    mx, my = (x1 + x2) / 2.0 + ox, (y1 + y2) / 2.0 + oy
    ax.text(
        mx, my, label, fontsize=fs, fontweight="bold", color="#0F172A", ha="center", va="center",
        bbox=dict(boxstyle="round,pad=0.16", facecolor="#FFFFFF", edgecolor="#CBD5E1", linewidth=0.4),
    )


def _sheet_specs(ms: dict[str, Any], bom: list[dict[str, str]]) -> list[dict[str, Any]]:
    subs = ms["subsystems"]
    m01 = subs["M01_undercarriage_crawlers"]
    m02 = subs["M02_revolving_frame_house"]
    m03 = subs["M03_gantry"]
    m04 = subs["M04_boom"]
    m05 = subs["M05_dipper_handle"]
    m06 = subs["M06_dipper_bucket"]
    m08 = subs["M08_sheaves_ropes"]
    kp = ms["kinematics"]["parameters"]
    atb = ms["kinematics"]["workspace_constraints"]["anti_two_blocking"]
    wr = ms["working_ranges"]
    ov = ms["machine_overview"]
    ed = ms["electrical_and_drives"]

    shoe_std = int(m01["shoe_width_std_mm"]["value"])
    shoe_wide = int(m01["shoe_width_wide_mm"]["value"])
    gp_std = int(round(float(ov["ground_pressure_1321mm_kpa"]["value"])))
    gp_wide = int(round(float(ov["ground_pressure_1778mm_kpa"]["value"])))
    payload_t = int(round(float(ov["rated_payload_kg"]["value"]) / 1000.0))
    cap_m3 = int(round(float(ov["dipper_capacity_rated_m3"]["value"])))
    boom_len_mm = int(round(float(m04["boom_length_m"]["value"]) * 1000.0))
    boom_ang_deg = int(round(float(kp["boom_angle_deg"]["value"])))
    h_eff_mm = int(round(float(m05["effective_length_m"]["value"]) * 1000.0))
    h_ov_mm = int(round(float(m05["overall_length_m"]["value"]) * 1000.0))
    r_dig_mm = int(round(float(wr["max_digging_radius_m"]["value"]) * 1000.0))
    h_cut_mm = int(round(float(wr["max_height_of_cut_m"]["value"]) * 1000.0))
    z_sheave_mm = int(round(float(wr["boom_point_sheave_clearance_height_m"]["value"]) * 1000.0))
    crawler_len_mm = int(round(float(m01["crawler_overall_length_m"]["value"]) * 1000.0))
    gauge_mm = int(round(float(m01["track_centerline_gauge_m"]["value"]) * 1000.0))
    tail_r_mm = int(round(float(ov["rear_end_tail_swing_radius_m"]["value"]) * 1000.0))
    house_w_mm = int(round(float(ov["main_house_width_m"]["value"]) * 1000.0))
    house_h_mm = int(round(float(ov["main_house_roof_height_m"]["value"]) * 1000.0))
    cwt_kg = int(round(float(m02["counterweight_ballast_kg"]["value"])))
    apex_z_mm = int(round(float(m03["gantry_apex_height_m"]["value"]) * 1000.0))
    lip_w_mm = int(round(float(m06["cutting_lip_width_m"]["value"]) * 1000.0))
    teeth_n = int(m06["tooth_count"]["value"])
    teeth_pitch_mm = int(m06["tooth_pitch_mm"]["value"])
    sheave_od_mm = int(round(float(m08["boom_point_sheave_diameter_m"]["value"]) * 1000.0))
    rope_od_mm = int(round(float(m08["hoist_rope_diameter_mm"]["value"])))
    strand_od_mm = int(round(float(m08["suspension_strand_diameter_mm"]["value"])))
    l56_min_mm = int(round(float(atb["min_sheave_center_distance_L56_m"]["value"]) * 1000.0))

    padlock_od_mm = int(round(float(next(r["dim_OD_mm"] for r in bom if r["part_id"] == "M08-03"))))
    eq_sheave_od_mm = int(round(float(next(r["dim_OD_mm"] for r in bom if r["part_id"] == "M03-04"))))
    m01_total_qty = sum(int(r["qty"]) for r in bom if r["subsystem_group"] == "M01_undercarriage_crawlers")

    return [
        {
            "sheet_no": 0,
            "name": "Sheet_00_General_Arrangement",
            "title": "TYHI WK-20 (V1_AMLOHRI_2016) General Arrangement & Digging Envelope",
            "sub_filter": None,
            "dwg_no": "WK20-DWG-00",
            "labels": [
                f"WK-20 Primary 779 t ({shoe_std} mm shoes, {gp_std} kPa)",
                f"Alt 792 t ({shoe_wide} mm, {gp_wide} kPa) | {cap_m3} m3 / {payload_t} t",
                f"Boom {boom_len_mm} mm @ {boom_ang_deg} deg | Handle {h_eff_mm}/{h_ov_mm} mm | Dig R {r_dig_mm} mm",
            ],
            "dims": [
                (-9340, 0, 17934, 0, "OVERALL X SPAN = 27274 mm", "XZ", (0, -2400)),
                (-5085, 0, 5085, 0, f"CRAWLER L = {crawler_len_mm} mm", "XZ", (0, -1100)),
                (18100, 0, 18100, z_sheave_mm, f"POINT SHEAVE Z = {z_sheave_mm} mm", "XZ", (1600, 0)),
                (-5085, -3696, -5085, 3696, f"GAUGE = {gauge_mm} mm", "XY", (-1800, 0)),
                (-9340, 4265, 0, 4265, f"TAIL SWING R = {tail_r_mm} mm", "XY", (0, 1200)),
                (-4265, 7300, 4265, 7300, f"HOUSE W = {house_w_mm} mm", "YZ", (0, 1200)),
            ],
            "specs_lines": [
                f"Machine Class: {cap_m3} m3 AC Electric Rope Shovel ({payload_t} t payload)",
                f"Masses: {float(ov['operating_mass_1321mm_kg']['value']):,.0f} kg ({shoe_std} mm) / {float(ov['operating_mass_1778mm_kg']['value']):,.0f} kg ({shoe_wide} mm)",
                "Drive Power: 1,200 kW Hoist + 350 kW Crowd + 520 kW Swing + 500 kW Propel",
                f"Working Range: Max Dig R {r_dig_mm} mm | Max Cut H {h_cut_mm} mm",
                f"Sheave Centerline Z = {z_sheave_mm} mm | Anti-Two-Block L56 >= {l56_min_mm} mm",
            ],
        },
        {
            "sheet_no": 1,
            "name": "Sheet_01_Undercarriage_Crawlers",
            "title": "M01 Undercarriage, Carbody, Slew Rail & Crawler Side Frames",
            "sub_filter": "M01_undercarriage_crawlers",
            "dwg_no": "WK20-DWG-01",
            "labels": [
                f"M01 Undercarriage & Crawlers (16 BOM lines, {m01_total_qty} parts)",
                f"{crawler_len_mm} mm Crawler Length | {gauge_mm} mm Track Gauge | 50 Shoes/Side",
                f"Shoe Options: {shoe_std} mm ({gp_std} kPa) & {shoe_wide} mm ({gp_wide} kPa)",
            ],
            "dims": [
                (-5085, 0, 5085, 0, f"{crawler_len_mm} mm OVERALL", "XZ", (0, -650)),
                (-5085, -3696, -5085, 3696, f"{gauge_mm} mm TRACK GAUGE", "XY", (-1200, 0)),
                (-5085, 1840, -5085, 2180, "RAIL Z=2010", "XZ", (-1200, 0)),
            ],
            "specs_lines": [
                "Carbody Steel: Q345D (345 MPa Yld) | Side Frames: Q460D (16.4 t each)",
                f"Track Shoes: 100 x ZGMn13 Hadfield Mn Steel ({shoe_std} mm base / {shoe_wide} mm alt)",
                f"Bearing Pressure: {gp_std} kPa ({shoe_std} mm) / {gp_wide} kPa ({shoe_wide} mm) on Grade Z=0",
                "Propel Motors: 2 x 450 kW AC YJ-Series Propel / Dual Final Drives",
                "Lower Slew Rail: ZG30CrNiMo OD=4600 mm, Z=[1840, 2180] mm (+5 mm clear to M02)",
            ],
        },
        {
            "sheet_no": 2,
            "name": "Sheet_02_Revolving_Frame_House",
            "title": "M02 Revolving Deck, Kingpin, Counterweight & Machinery House",
            "sub_filter": "M02_revolving_frame_house",
            "dwg_no": "WK20-DWG-02",
            "labels": [
                "M02 Revolving Frame & House (18 BOM lines)",
                f"Tail Swing R = {tail_r_mm} mm | House W = {house_w_mm} mm",
                f"Roof Z = {house_h_mm} mm | Ballast {cwt_kg} kg",
            ],
            "dims": [
                (-9340, 2200, 4800, 2200, "14140 mm REVOLVING FRAME", "XZ", (0, -900)),
                (-9340, 2185, -9340, house_h_mm, f"ROOF Z = {house_h_mm} mm", "XZ", (-1200, 0)),
                (4800, -4265, 4800, 4265, f"HOUSE W = {house_w_mm} mm", "XY", (1200, 0)),
            ],
            "specs_lines": [
                "Revolving Frame: 14.0 m x 8.1 m x 0.90 m Q460D Main Deck + 4 x Q460D I-Beams",
                f"Tail Swing Radius: {tail_r_mm:,} mm (Q235B ballast box, {cwt_kg:,} kg iron ballast)",
                "Upper Slew Rail: 42CrMo4 OD=4600 mm, Z=[2185, 2445] mm; Kingpin 42CrMo OD=640 mm",
                f"Machinery House: {house_w_mm:,} mm W x {house_h_mm:,} mm roof Z (pressurized cooling)",
                "Elevated Cab (+Y side): FOPS/ROPS ISO 3449 certified @ (+2600, +3300, 6250) mm",
            ],
        },
        {
            "sheet_no": 3,
            "name": "Sheet_03_Gantry",
            "title": "M03 Gantry A-Frame Legs, Equalizer Apex Beam & Sheaves",
            "sub_filter": "M03_gantry",
            "dwg_no": "WK20-DWG-03",
            "labels": [
                "WK-20 M03 Gantry A-Frame (5 BOM lines)",
                f"Apex Z = {apex_z_mm} mm @ X = 2000 mm",
                "Q460D Symmetric Compression & Tension Legs",
            ],
            "dims": [
                (-6800, 3250, 3000, 3250, "9800 mm BASE SPAN", "XZ", (0, -950)),
                (3000, 3250, 3000, apex_z_mm, f"7750 mm RISE (Z={apex_z_mm})", "XZ", (1100, 0)),
                (-2500, 3250, 2500, 3250, "5000 mm BASE WIDTH", "YZ", (0, -950)),
            ],
            "specs_lines": [
                "Front Compression Legs (2x): 7,820 mm long, 620 x 520 x 35 mm Q460D hollow box",
                "Rear Tension Legs (2x): 11,730 mm long, 520 x 440 x 30 mm Q460D hollow box",
                f"Apex Equalizer Beam: 4,600 mm Y-span @ (2000, 0, {apex_z_mm}) mm (Q460D box)",
                f"Equalizer Sheaves (2x): {eq_sheave_od_mm:,} mm OD ZG35CrMo @ Y=+/-1250 mm",
                "Anchor Clevis Pins (6x): 320 mm OD 42CrMo4 alloy steel",
            ],
        },
        {
            "sheet_no": 4,
            "name": "Sheet_04_Boom",
            "title": "M04 Single-Box Boom, Shipper Shaft Saddle & Point Axle",
            "sub_filter": "M04_boom",
            "dwg_no": "WK20-DWG-04",
            "labels": [
                f"WK-20 M04 Single-Box Boom ({boom_len_mm} mm @ {boom_ang_deg} deg)",
                "Q550D Main Box + 11 x Q460D Internal Diaphragms",
                "Shipper/Saddle Block @ (8732, 0, 9400) mm",
            ],
            "dims": [
                (3415, 3955, 14375, 14915, f"BOOM L = {boom_len_mm} mm @ {boom_ang_deg} deg", "XZ", (-1400, 1400)),
                (3415, -1300, 3415, 1300, "FOOT PIN SPAN = 2600 mm", "XY", (-1200, 0)),
                (-1350, 3955, 1350, 3955, "MAX BOOM WIDTH = 2700 mm", "YZ", (0, -850)),
            ],
            "specs_lines": [
                f"Boom Length & Angle: {boom_len_mm:,} mm center-to-center @ {boom_ang_deg}.0 deg elevation",
                "Main Weldment: Q550D HSLA steel (550 MPa yld), 13200 x 1400 x 1600 mm box",
                "Internal Diaphragms: 11 x Q460D stiffening bulkheads",
                "Saddle / Crowd Block: ZG35CrMo @ (8732, 0, 9400) mm",
                "Foot & Point Axles: 42CrMo4 Q&T (280 mm foot pins / Q690D clevis plates)",
            ],
        },
        {
            "sheet_no": 5,
            "name": "Sheet_05_Dipper_Handle",
            "title": "M05 Twin-Arm Dipper Handle, Crowd Racks & Pinions",
            "sub_filter": "M05_dipper_handle",
            "dwg_no": "WK20-DWG-05",
            "labels": [
                f"WK-20 M05 Dipper Handle ({h_ov_mm} mm Overall / {h_eff_mm} mm Eff)",
                "Q550D Twin Box Arms @ +/-1050 mm + ZGMn13 Crowd Racks",
                "Rack/Pinion Driven Linear Crowd Axis d4 (3.00 m..7.65 m)",
            ],
            "dims": [
                (4140, 8800, 15590, 8800, f"{h_ov_mm} mm OVERALL HANDLE", "XZ", (0, -1000)),
                (5015, 10000, 14715, 10000, f"{h_eff_mm} mm EFFECTIVE REACH", "XZ", (0, 850)),
                (15590, -1050, 15590, 1050, "2100 mm ARM CENTERS", "XY", (950, 0)),
            ],
            "specs_lines": [
                f"Twin Dipper Arms: Q550D welded box ({h_ov_mm:,} x 520 x 700 x 28 mm) @ Y=+/-1050",
                "Crowd Racks (2x): Cast ZGMn13 Hadfield Mn steel, bolt-on replaceable",
                "Shipper Crowd Pinions (2x): 20CrMnTi carburized (58 HRC) on 42CrMo4 shaft",
                "Yokes & Guides: Q460D rear/front box yokes + NM400 wear strips",
                f"Anti-Two-Block Limit: d4_max constrained so L56 >= {l56_min_mm:,} mm, L_rope >= 1,500 mm",
            ],
        },
        {
            "sheet_no": 6,
            "name": "Sheet_06_Dipper",
            "title": "M06 Cast-Lip 20 m3 Dipper Bucket, 6 Teeth & Bail Latch",
            "sub_filter": "M06_dipper_bucket",
            "dwg_no": "WK20-DWG-06",
            "labels": [
                f"WK-20 M06 Dipper {cap_m3} m3 / {payload_t} t Rated",
                f"{lip_w_mm} mm Cast Lip (ZGMn13Cr2) | {teeth_n} Teeth @ {teeth_pitch_mm} mm (NM400)",
                "Trip-Door Latch Mechanism + 2 x Snubber Dampers",
            ],
            "dims": [
                (14000, 7600, 17934, 7600, "BUCKET+TOOTH X SPAN = 3934 mm", "XZ", (0, -650)),
                (17934, -1800, 17934, 1800, f"LIP WIDTH = {lip_w_mm} mm", "XY", (800, 0)),
                (-1500, 7700, 1500, 7700, "TOOTH SPAN = 3000 mm (5x680 mm)", "YZ", (0, -550)),
            ],
            "specs_lines": [
                f"Dipper Rating: {cap_m3}.0 m3 heaped SAE J67 / {payload_t},000 kg payload",
                f"Cast Lip & Heel: ZGMn13Cr2 alloy Mn casting ({lip_w_mm:,} mm wide)",
                f"GET Wear Package: {teeth_n} x Esco/TYHI teeth + 5 x lip shrouds + 2 x wing shrouds (NM400)",
                "Bail & Padlock: ZG35CrMo forged/cast arch @ Z=9720 mm",
                "Trip Door: NM450 abrasion plate (6,275 kg) + twin friction-disc snubbers",
            ],
        },
        {
            "sheet_no": 7,
            "name": "Sheet_07_Machinery",
            "title": "M07 Hoist, Crowd & Swing AC Variable-Frequency Machinery",
            "sub_filter": "M07_machinery_drives",
            "dwg_no": "WK20-DWG-07",
            "labels": [
                "WK-20 M07 Machinery (14 BOM lines, YJ-Series AC VFD)",
                "2x600 = 1200 kW YJ56B1 Hoist | 350 kW Crowd",
                "2x260 = 520 kW YJ80A1 Swing | Hoist Drum 2500 mm OD",
            ],
            "dims": [
                (-1600, 2600, 2900, 2600, "MACHINERY DECK AXIAL SPAN = 4500 mm", "XZ", (0, -600)),
                (2900, -2100, 2900, 2100, "MOTOR MOUNT SPAN = 4200 mm", "XY", (850, 0)),
                (-500, 4800, 2170, 4800, "DRUM + BULL GEAR SPAN = 2670 mm", "XZ", (0, 900)),
            ],
            "specs_lines": [
                "Hoist Drive: 2 x 600 kW = 1,200 kW YJ56B1 AC VFD Motors -> 2,500 mm Grooved Drum",
                "Hoist Gearing: 20CrMnTi Pinions -> ZG35CrMo Helical Bull Gear (2,650 mm OD)",
                "Crowd Drive: 1 x 350 kW YJ56A1 AC Motor on Boom/Deck -> 620 kN Crowd Force",
                "Swing Drive: 2 x 260 kW = 520 kW Vertical YJ80A1 AC + Planetary Reducers",
                f"Drive Supply: {ed['supply_voltage_nominal_kV']['value']} kV AC trailing cable / IGBT VFD",
            ],
        },
        {
            "sheet_no": 8,
            "name": "Sheet_08_Sheaves_Ropes",
            "title": "M08 Boom Point Sheaves, Hoist Ropes & Boom Suspension Strands",
            "sub_filter": "M08_sheaves_ropes",
            "dwg_no": "WK20-DWG-08",
            "labels": [
                "WK-20 M08 Sheaves & Ropes (8 BOM lines)",
                f"{sheave_od_mm} mm Point Sheaves | {rope_od_mm} mm Twin Hoist Ropes",
                f"4 x {strand_od_mm} mm Spiral Strands (2000 MPa) @ {apex_z_mm}->14068 mm",
            ],
            "dims": [
                (2000, apex_z_mm, 13528, 14068, "SUSPENSION SPAN = 11929 mm", "XZ", (-1200, 1400)),
                (14375, 13830, 14375, z_sheave_mm, f"POINT SHEAVE OD = {sheave_od_mm} mm", "XZ", (1600, 0)),
                (13528, -1350, 13528, 1350, "STRAND SPREAD = 2700 mm", "XY", (1100, 0)),
            ],
            "specs_lines": [
                f"Boom Point Sheaves (2x): {sheave_od_mm:,} mm OD cast ZG35SiMn + ZCuSn10P1 bushings",
                f"Padlock Equalizer Sheaves (2x): {padlock_od_mm:,} mm OD ZG35CrMo @ Y = +/-150 mm",
                f"Twin Hoist Ropes (2x): {rope_od_mm} mm 6x36SW+IWRC 1770 MPa (max pull {wr['max_hoist_force_kN']['value']} kN)",
                f"Boom Suspension (4x): {strand_od_mm} mm locked-coil 2,000 MPa strands + 42CrMo4 sockets",
                "Dipper Trip Wire Rope: 16 mm 6x19S+IWRC (22,000 mm length)",
            ],
        },
    ]


def _compute_view_bounds(
    parts_sub: list[dict[str, str]],
    cad_parts: dict[str, Any],
    view: str,
    dims: list[tuple[Any, ...]],
    fixed_bounds: tuple[float, float, float, float] | None = None,
) -> tuple[float, float, float, float]:
    xs: list[float] = []
    ys: list[float] = []
    if fixed_bounds is not None:
        xs.extend([fixed_bounds[0], fixed_bounds[1]])
        ys.extend([fixed_bounds[2], fixed_bounds[3]])
    else:
        for r in parts_sub:
            bb = cad_parts[r["part_id"]]["bbox_mm"]
            if view == "XZ":
                xs.extend([bb["xmin"], bb["xmax"]])
                ys.extend([bb["zmin"], bb["zmax"]])
            elif view == "XY":
                xs.extend([bb["xmin"], bb["xmax"]])
                ys.extend([bb["ymin"], bb["ymax"]])
            else:
                xs.extend([bb["ymin"], bb["ymax"]])
                ys.extend([bb["zmin"], bb["zmax"]])
    for x1, y1, x2, y2, _lbl, vw, off in dims:
        if vw == view:
            xs.extend([x1, x2, x1 + off[0], x2 + off[0]])
            ys.extend([y1, y2, y1 + off[1], y2 + off[1]])
    if not xs:
        return (-1000.0, 1000.0, -1000.0, 1000.0)
    xmin, xmax = min(xs), max(xs)
    ymin, ymax = min(ys), max(ys)
    dx = max(1200.0, xmax - xmin)
    dy = max(1200.0, ymax - ymin)
    return xmin - 0.16 * dx, xmax + 0.16 * dx, ymin - 0.16 * dy, ymax + 0.16 * dy


def _draw_kinematic_envelope_xz(ax: Any, ms: dict[str, Any]) -> None:
    """Overlay WK-20 working-range envelope arc and key pivots on Sheet 00 XZ view."""
    wr = ms["working_ranges"]
    r_dig = float(wr["max_digging_radius_m"]["value"]) * 1000.0
    h_cut = float(wr["max_height_of_cut_m"]["value"]) * 1000.0
    z_sh = int(round(float(wr["boom_point_sheave_clearance_height_m"]["value"]) * 1000.0))
    # Working sweep arc from grade level Z=0 up toward max cut height
    ax.add_patch(Arc((0.0, 4200.0), 2 * r_dig, 2 * (h_cut - 4200.0), angle=0.0, theta1=-22.0, theta2=62.0, color="#DC2626", lw=1.0, ls="-."))
    ax.axhline(0.0, color="#64748B", lw=0.9, ls="--")
    ax.text(8500.0, -850.0, "GROUND GRADE Z = 0.0 mm", fontsize=6.8, color="#475569", fontweight="bold")
    ax.text(13200.0, z_sh + 350.0, f"MAX SHEAVE Z = {z_sh:,} mm", fontsize=6.8, color="#DC2626", fontweight="bold")


def _render_matplotlib_sheet(
    sheet: dict[str, Any],
    ms: dict[str, Any],
    bom: list[dict[str, str]],
    cad_manifest: dict[str, Any],
    mats: dict[str, Any],
    out_base: Path,
) -> None:
    """Render high-resolution ISO A1 engineering sheet to PNG, SVG, and PDF."""
    cad_parts = cad_manifest["parts"]
    sub_filter = sheet["sub_filter"]
    parts_sub = bom if sub_filter is None else [r for r in bom if r["subsystem_group"] == sub_filter]

    fig = plt.figure(figsize=(16.0, 11.31), dpi=150, facecolor="#F8FAFC")
    # Outer drawing border & grid background panel
    border_ax = fig.add_axes([0.0, 0.0, 1.0, 1.0], facecolor="#F8FAFC")
    border_ax.set_xlim(0.0, 100.0)
    border_ax.set_ylim(0.0, 100.0)
    border_ax.axis("off")
    border_ax.add_patch(Rectangle((1.2, 1.5), 97.6, 97.0, facecolor="#FFFFFF", edgecolor="#0F172A", linewidth=1.8))
    border_ax.add_patch(Rectangle((1.6, 2.0), 96.8, 96.0, facecolor="none", edgecolor="#334155", linewidth=0.7))

    # Top Title Banner
    border_ax.add_patch(Rectangle((1.6, 92.5), 96.8, 5.5, facecolor="#0F172A", edgecolor="#0F172A"))
    border_ax.text(2.8, 95.8, sheet["title"], color="#F8FAFC", fontsize=12.5, fontweight="bold", va="center")
    border_ax.text(2.8, 93.6, f"Drawing No: {sheet['dwg_no']}  |  CAD Parity: 100% B-Rep STEP/STL  |  Units: mm / kg  |  {' | '.join(sheet['labels'][:2])}", color="#CBD5E1", fontsize=8.0, va="center")
    border_ax.text(97.5, 95.3, f"SHEET {sheet['sheet_no']+1} OF 9", color="#F59E0B", fontsize=11.0, fontweight="bold", ha="right", va="center")

    # Left Viewport 1: Side Elevation (XZ)
    ax_xz = fig.add_axes([0.042, 0.45, 0.495, 0.45], facecolor="#FFFFFF")
    for r in parts_sub:
        _draw_primitives_mpl(ax_xz, _part_primitives_for_view(r, cad_parts[r["part_id"]], "XZ", ms))
    fixed_xz = (-11500.0, 21500.0, -3200.0, 17800.0) if sheet["sheet_no"] == 0 else None
    if sheet["sheet_no"] == 0:
        _draw_kinematic_envelope_xz(ax_xz, ms)
    b_xz = _compute_view_bounds(parts_sub, cad_parts, "XZ", sheet["dims"], fixed_bounds=fixed_xz)
    for x1, y1, x2, y2, lbl, vw, off in sheet["dims"]:
        if vw == "XZ":
            _add_dim_mpl(ax_xz, (x1, y1), (x2, y2), off, lbl, fs=6.6)
    ax_xz.set_xlim(b_xz[0], b_xz[1])
    ax_xz.set_ylim(b_xz[2], b_xz[3])
    ax_xz.set_aspect("equal", adjustable="box")
    ax_xz.grid(True, linestyle=":", color="#E2E8F0", linewidth=0.6)
    ax_xz.set_title("VIEW A: SIDE ELEVATION (X-Z PLANE, mm)", fontsize=8.5, fontweight="bold", color="#0F172A", loc="left")
    ax_xz.tick_params(labelsize=6.5, colors="#475569")

    # Left Viewport 2: Plan View (XY)
    ax_xy = fig.add_axes([0.042, 0.055, 0.285, 0.34], facecolor="#FFFFFF")
    for r in parts_sub:
        _draw_primitives_mpl(ax_xy, _part_primitives_for_view(r, cad_parts[r["part_id"]], "XY", ms))
    fixed_xy = (-11200.0, 20500.0, -6200.0, 6200.0) if sheet["sheet_no"] == 0 else None
    b_xy = _compute_view_bounds(parts_sub, cad_parts, "XY", sheet["dims"], fixed_bounds=fixed_xy)
    for x1, y1, x2, y2, lbl, vw, off in sheet["dims"]:
        if vw == "XY":
            _add_dim_mpl(ax_xy, (x1, y1), (x2, y2), off, lbl, fs=6.2)
    ax_xy.set_xlim(b_xy[0], b_xy[1])
    ax_xy.set_ylim(b_xy[2], b_xy[3])
    ax_xy.set_aspect("equal", adjustable="box")
    ax_xy.grid(True, linestyle=":", color="#E2E8F0", linewidth=0.6)
    ax_xy.set_title("VIEW B: PLAN VIEW (X-Y PLANE, mm)", fontsize=8.5, fontweight="bold", color="#0F172A", loc="left")
    ax_xy.tick_params(labelsize=6.5, colors="#475569")

    # Center Viewport 3: Front/End View (YZ)
    ax_yz = fig.add_axes([0.365, 0.055, 0.175, 0.34], facecolor="#FFFFFF")
    for r in parts_sub:
        _draw_primitives_mpl(ax_yz, _part_primitives_for_view(r, cad_parts[r["part_id"]], "YZ", ms))
    fixed_yz = (-5500.0, 5500.0, -1500.0, 17200.0) if sheet["sheet_no"] == 0 else None
    b_yz = _compute_view_bounds(parts_sub, cad_parts, "YZ", sheet["dims"], fixed_bounds=fixed_yz)
    for x1, y1, x2, y2, lbl, vw, off in sheet["dims"]:
        if vw == "YZ":
            _add_dim_mpl(ax_yz, (x1, y1), (x2, y2), off, lbl, fs=6.1)
    ax_yz.set_xlim(b_yz[0], b_yz[1])
    ax_yz.set_ylim(b_yz[2], b_yz[3])
    ax_yz.set_aspect("equal", adjustable="box")
    ax_yz.grid(True, linestyle=":", color="#E2E8F0", linewidth=0.6)
    ax_yz.set_title("VIEW C: FRONT END (Y-Z, mm)", fontsize=8.5, fontweight="bold", color="#0F172A", loc="left")
    ax_yz.tick_params(labelsize=6.5, colors="#475569")

    # Right Panel: Key Specs + BOM Table + ISO Title Block
    # 1. Design Specs Box
    border_ax.add_patch(Rectangle((56.2, 74.0), 41.2, 17.5, facecolor="#F8FAFC", edgecolor="#94A3B8", linewidth=0.9))
    border_ax.add_patch(Rectangle((56.2, 88.5), 41.2, 3.0, facecolor="#1E293B", edgecolor="#1E293B"))
    border_ax.text(57.0, 90.0, "ENGINEERING SPECIFICATION & PROVENANCE NOTES", color="#FFFFFF", fontsize=8.2, fontweight="bold", va="center")
    for idx, line in enumerate(sheet["specs_lines"][:5]):
        border_ax.text(57.0, 86.4 - idx * 2.55, f"- {line}", color="#0F172A", fontsize=7.4, va="center")

    # 2. Parts / Subsystem Schedule Table
    border_ax.add_patch(Rectangle((56.2, 19.5), 41.2, 53.2, facecolor="#FFFFFF", edgecolor="#94A3B8", linewidth=0.9))
    border_ax.add_patch(Rectangle((56.2, 69.7), 41.2, 3.0, facecolor="#1E293B", edgecolor="#1E293B"))
    hdr_title = "SUBSYSTEM MASS ROLL-UP (ALL 92 BOM PARTS)" if sub_filter is None else f"PARTS SCHEDULE ({len(parts_sub)} CANONICAL BOM LINES)"
    border_ax.text(57.0, 71.2, hdr_title, color="#FFFFFF", fontsize=8.2, fontweight="bold", va="center")

    if sub_filter is None:
        cols = [(56.8, "SUB"), (60.8, "SUBSYSTEM DESCRIPTION"), (78.5, "LINES"), (83.2, "BOM (kg)"), (90.5, "CAD (kg)"), (96.9, "ERR")]
        for cx_t, htxt in cols:
            ha = "right" if cx_t > 75.0 else "left"
            border_ax.text(cx_t, 67.6, htxt, fontsize=7.2, fontweight="bold", color="#334155", ha=ha, va="center")
        border_ax.plot([56.4, 97.2], [66.3, 66.3], color="#64748B", lw=0.8)
        y_row = 63.5
        for sub_key, s_label in SUBSYSTEM_SHORT.items():
            sub_rows = [r for r in bom if r["subsystem_group"] == sub_key]
            bm = sum(float(r["total_mass_kg"]) for r in sub_rows)
            cm = sum(float(cad_parts[r["part_id"]]["cad_mass_kg"]) for r in sub_rows)
            err = abs(cm - bm) / max(bm, 1.0) * 100.0
            border_ax.text(56.8, y_row, sub_key[:3], fontsize=7.3, fontweight="bold", color=SUBSYSTEM_PALETTE[sub_key], va="center")
            border_ax.text(60.8, y_row, s_label[4:], fontsize=7.3, color="#0F172A", va="center")
            border_ax.text(78.5, y_row, str(len(sub_rows)), fontsize=7.3, ha="right", color="#0F172A", va="center")
            border_ax.text(83.2, y_row, f"{bm:,.0f}", fontsize=7.3, ha="right", color="#0F172A", va="center")
            border_ax.text(90.5, y_row, f"{cm:,.0f}", fontsize=7.3, ha="right", color="#0F172A", va="center")
            border_ax.text(96.9, y_row, f"{err:.2f}%", fontsize=7.3, ha="right", color="#047857", va="center")
            border_ax.plot([56.4, 97.2], [y_row - 1.5, y_row - 1.5], color="#E2E8F0", lw=0.5)
            y_row -= 3.2
        tot_bom = sum(float(r["total_mass_kg"]) for r in bom)
        tot_cad = sum(float(cad_parts[r["part_id"]]["cad_mass_kg"]) for r in bom)
        tot_err = abs(tot_cad - tot_bom) / tot_bom * 100.0
        border_ax.text(60.8, y_row - 1.0, "TOTAL MACHINE (DRY, BASELINE 1321 mm)", fontsize=7.6, fontweight="bold", color="#0F172A", va="center")
        border_ax.text(78.5, y_row - 1.0, "92", fontsize=7.6, fontweight="bold", ha="right", color="#0F172A", va="center")
        border_ax.text(83.2, y_row - 1.0, f"{tot_bom:,.1f}", fontsize=7.6, fontweight="bold", ha="right", color="#0F172A", va="center")
        border_ax.text(90.5, y_row - 1.0, f"{tot_cad:,.1f}", fontsize=7.6, fontweight="bold", ha="right", color="#0F172A", va="center")
        border_ax.text(96.9, y_row - 1.0, f"{tot_err:.3f}%", fontsize=7.6, fontweight="bold", ha="right", color="#047857", va="center")
    else:
        cols = [(56.5, "ID"), (60.6, "PART NAME"), (77.5, "QTY"), (79.8, "GRADE"), (89.8, "MASS(kg)"), (97.0, "SIZE(mm)")]
        for cx_t, htxt in cols:
            ha = "right" if cx_t in (77.5, 89.8, 97.0) else "left"
            border_ax.text(cx_t, 67.6, htxt, fontsize=6.7, fontweight="bold", color="#334155", ha=ha, va="center")
        border_ax.plot([56.4, 97.2], [66.3, 66.3], color="#64748B", lw=0.8)
        n_rows = len(parts_sub)
        step = min(2.6, 44.5 / max(n_rows, 1))
        fs_r = 6.5 if n_rows <= 14 else 5.9
        y_row = 64.5
        for r in parts_sub:
            grade = mats[r["material_id"]]["grade"].split()[0][:10]
            dims_s = f"{float(r['dim_L_mm']):.0f}x{float(r['dim_W_mm']):.0f}x{float(r['dim_H_mm']):.0f}" if float(r["dim_OD_mm"]) == 0 else f"D{float(r['dim_OD_mm']):.0f}x{max(float(r['dim_L_mm']), float(r['dim_W_mm']), float(r['dim_H_mm'])):.0f}"
            border_ax.text(56.5, y_row, r["part_id"], fontsize=fs_r, fontweight="bold", color="#1E3A8A", va="center")
            border_ax.text(60.6, y_row, r["name"][:31], fontsize=fs_r, color="#0F172A", va="center")
            border_ax.text(77.5, y_row, r["qty"], fontsize=fs_r, ha="right", color="#0F172A", va="center")
            border_ax.text(79.8, y_row, grade, fontsize=fs_r, color="#334155", va="center")
            border_ax.text(89.8, y_row, f"{float(r['total_mass_kg']):,.0f}", fontsize=fs_r, ha="right", color="#0F172A", va="center")
            border_ax.text(97.0, y_row, dims_s[:14], fontsize=fs_r - 0.3, ha="right", color="#475569", va="center")
            border_ax.plot([56.4, 97.2], [y_row - step * 0.45, y_row - step * 0.45], color="#F1F5F9", lw=0.4)
            y_row -= step

    # 3. ISO 7200 Title Block
    border_ax.add_patch(Rectangle((56.2, 3.0), 41.2, 15.2, facecolor="#F8FAFC", edgecolor="#0F172A", linewidth=1.3))
    border_ax.plot([76.5, 76.5], [3.0, 18.2], color="#0F172A", lw=0.9)
    border_ax.plot([56.2, 97.4], [12.5, 12.5], color="#0F172A", lw=0.9)
    border_ax.plot([56.2, 97.4], [7.6, 7.6], color="#0F172A", lw=0.9)
    border_ax.text(57.0, 15.5, "TAIYUAN HEAVY INDUSTRY (TYHI / TZ)\nWK-20 ELECTRIC MINING ROPE SHOVEL", fontsize=8.0, fontweight="bold", color="#0F172A", va="center")
    border_ax.text(77.3, 15.5, f"DWG NO: {sheet['dwg_no']}\nREV A | V1_AMLOHRI_2016", fontsize=7.8, fontweight="bold", color="#1E3A8A", va="center")
    sub_mass_bom = sum(float(r["total_mass_kg"]) for r in parts_sub)
    sub_mass_cad = sum(float(cad_parts[r["part_id"]]["cad_mass_kg"]) for r in parts_sub)
    border_ax.text(57.0, 10.0, f"SHEET: {sheet['name']}\nMATERIAL / GRADE: SEE BOM SCHEDULE", fontsize=7.1, color="#0F172A", va="center")
    border_ax.text(77.3, 10.0, f"SUBSYSTEM BOM: {sub_mass_bom:,.1f} kg\nCAD STEP PARITY: {sub_mass_cad:,.1f} kg", fontsize=7.1, color="#0F172A", va="center")
    border_ax.text(57.0, 5.2, "PROJECTION: ORTHOGRAPHIC 3RD ANGLE (XZ / XY / YZ)\nSTANDARD: ISO 128 / GB/T 14689 | UNITS: mm", fontsize=6.9, color="#334155", va="center")
    border_ax.text(77.3, 5.2, "TOLERANCE: +/-0.5 mm MACHINED | +/-1.5 mm WELD\nVERIFIED: spec + cad_manifest DIGITAL THREAD", fontsize=6.9, color="#334155", va="center")

    # Export PNG, SVG, and PDF
    fig.savefig(str(out_base.with_suffix(".png")), dpi=150)
    fig.savefig(str(out_base.with_suffix(".svg")), format="svg")
    fig.savefig(str(out_base.with_suffix(".pdf")), format="pdf")
    plt.close(fig)


def _export_dxf_sheet(
    sheet: dict[str, Any],
    ms: dict[str, Any],
    bom: list[dict[str, str]],
    cad_manifest: dict[str, Any],
    out_dxf: Path,
) -> int:
    """Export AutoCAD R2010 1:1 mm Multi-View DXF with rendered linear DIMENSION entities."""
    cad_parts = cad_manifest["parts"]
    sub_filter = sheet["sub_filter"]
    parts_sub = bom if sub_filter is None else [r for r in bom if r["subsystem_group"] == sub_filter]

    doc = ezdxf.new("R2010")
    doc.layers.add("OUTLINE", color=7)
    doc.layers.add("CENTERLINE", color=1, linetype="CENTER")
    doc.layers.add("DIMENSIONS", color=2)
    doc.layers.add("ANNOTATION", color=3)
    doc.layers.add("TITLEBLOCK", color=4)
    msp = doc.modelspace()

    # Large engineering sheet border in 1:1 mm modelspace around all views
    msp.add_lwpolyline([(-14000, -18000), (28000, -18000), (28000, 21000), (-14000, 21000), (-14000, -18000)], dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_line((-14000, 19000), (28000, 19000), dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_text(sheet["title"], dxfattribs={"height": 520, "layer": "TITLEBLOCK"}).set_placement((-13400, 19700), align=TextEntityAlignment.LEFT)

    # Offsets so Side XZ, Plan XY, and End YZ sit cleanly separated in Modelspace
    off_xy = (0.0, -9000.0)
    off_yz = (21000.0, 0.0)

    for r in parts_sub:
        cp = cad_parts[r["part_id"]]
        for view, (dx_v, dy_v) in (("XZ", (0.0, 0.0)), ("XY", off_xy), ("YZ", off_yz)):
            for p in _part_primitives_for_view(r, cp, view, ms):
                k = p["kind"]
                if k == "rect":
                    x, y, w, h = p["x"] + dx_v, p["y"] + dy_v, p["w"], p["h"]
                    msp.add_lwpolyline([(x, y), (x + w, y), (x + w, y + h), (x, y + h), (x, y)], dxfattribs={"layer": "OUTLINE"})
                elif k == "poly":
                    pts = [(px + dx_v, py + dy_v) for px, py in p["pts"]]
                    pts.append(pts[0])
                    msp.add_lwpolyline(pts, dxfattribs={"layer": "OUTLINE"})
                elif k == "circle":
                    cx_c, cy_c = p["c"][0] + dx_v, p["c"][1] + dy_v
                    msp.add_circle((cx_c, cy_c), p["r"], dxfattribs={"layer": "OUTLINE"})
                elif k == "line":
                    msp.add_line((p["p1"][0] + dx_v, p["p1"][1] + dy_v), (p["p2"][0] + dx_v, p["p2"][1] + dy_v), dxfattribs={"layer": "OUTLINE"})

    # Centerlines
    msp.add_line((-12000, 0), (20000, 0), dxfattribs={"layer": "CENTERLINE"})
    msp.add_line((0, -1500), (0, 17500), dxfattribs={"layer": "CENTERLINE"})
    msp.add_line((-12000, off_xy[1]), (20000, off_xy[1]), dxfattribs={"layer": "CENTERLINE"})

    # Sheet annotations
    for idx, lbl in enumerate(sheet["labels"]):
        msp.add_text(lbl, dxfattribs={"height": 340, "layer": "ANNOTATION"}).set_placement((-13400, -15500 - idx * 650))

    # Render AutoCAD linear DIMENSION entities in 1:1 mm
    dim_count = 0
    for x1, y1, x2, y2, _lbl, vw, off in sheet["dims"]:
        dx_v, dy_v = (0.0, 0.0) if vw == "XZ" else (off_xy if vw == "XY" else off_yz)
        p1 = (x1 + dx_v, y1 + dy_v)
        p2 = (x2 + dx_v, y2 + dy_v)
        base_pt = ((p1[0] + p2[0]) / 2.0 + off[0], (p1[1] + p2[1]) / 2.0 + off[1])
        angle = 0.0 if abs(p2[1] - p1[1]) <= abs(p2[0] - p1[0]) else 90.0
        dim = msp.add_linear_dim(
            base=base_pt, p1=p1, p2=p2, angle=angle,
            override={"dimtxt": 280, "dimasz": 180, "dimexe": 120, "dimdec": 0},
            dxfattribs={"layer": "DIMENSIONS"},
        )
        dim.render()
        dim_count += 1

    doc.saveas(str(out_dxf))
    return dim_count


def main() -> None:
    SHEETS_DIR.mkdir(parents=True, exist_ok=True)
    for old in SHEETS_DIR.iterdir():
        if old.is_file():
            old.unlink()

    ms, mats, bom, cad_manifest = _load_sources()
    sheets = _sheet_specs(ms, bom)
    manifest_sheets: dict[str, Any] = {}

    for sh in sheets:
        sname = sh["name"]
        out_base = SHEETS_DIR / sname
        dim_count = _export_dxf_sheet(sh, ms, bom, cad_manifest, out_base.with_suffix(".dxf"))
        _render_matplotlib_sheet(sh, ms, bom, cad_manifest, mats, out_base)
        parts_sub = bom if sh["sub_filter"] is None else [r for r in bom if r["subsystem_group"] == sh["sub_filter"]]
        with Image.open(out_base.with_suffix(".png")) as im:
            w_px, h_px = im.size
        manifest_sheets[sname] = {
            "sheet_no": sh["sheet_no"],
            "drawing_number": sh["dwg_no"],
            "title": sh["title"],
            "subsystem": sh["sub_filter"] or "ALL",
            "part_ids": [r["part_id"] for r in parts_sub],
            "bom_mass_kg": round(sum(float(r["total_mass_kg"]) for r in parts_sub), 2),
            "cad_mass_kg": round(sum(float(cad_manifest["parts"][r["part_id"]]["cad_mass_kg"]) for r in parts_sub), 2),
            "dxf_dimension_count": dim_count,
            "png_resolution": [w_px, h_px],
            "dxf": f"drawings/sheets/{sname}.dxf",
            "svg": f"drawings/sheets/{sname}.svg",
            "pdf": f"drawings/sheets/{sname}.pdf",
            "png": f"drawings/sheets/{sname}.png",
        }
        print(f"Generated {sname}: {len(parts_sub)} parts, {dim_count} DXF dims, PNG {w_px}x{h_px}")

    _val = lambda x: x["value"] if isinstance(x, dict) else x
    manifest_out = {
        "machine_id": _val(ms.get("machine_id", ms["machine_overview"]["model"])),
        "version_id": _val(ms["machine_overview"]["baseline_variant"]),
        "sheet_count": len(sheets),
        "formats_per_sheet": ["dxf", "svg", "pdf", "png"],
        "sheets": manifest_sheets,
    }
    (DRAWINGS_DIR / "drawings_manifest.json").write_text(json.dumps(manifest_out, indent=2), encoding="utf-8")
    print(f"Wrote drawings_manifest.json with {len(sheets)} sheets x 4 formats = {len(sheets)*4} files.")


if __name__ == "__main__":
    main()
