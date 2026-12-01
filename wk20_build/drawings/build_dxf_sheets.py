#!/usr/bin/env python3
"""
TYHI WK-20 — Dimensioned DXF Engineering Drawing Sheets
========================================================
Generates 9 DXF drawing sheets (Sheet_00 through Sheet_08) using **ezdxf**.
Each sheet contains:
  • Title block ("TYHI WK-20 Electric Rope Shovel" + subsystem name)
  • Plan (top-down, XY) and Side (XZ) elevation views
  • DIMENSION entities for major extents
  • TEXT annotations (part names, materials)
  • Scale 1:100 (all model coords in mm → paper at 1:100)

Coordinate convention matches the 3-D model: X toward dipper, Y toward
left crawler, Z upward.  Origin at ground centre.

Author : Gemini — TYHI WK-20 Build Package
Date   : 2026-11-26
"""

from __future__ import annotations
import math, os
from pathlib import Path
from typing import NamedTuple

import ezdxf
from ezdxf import units
from ezdxf.math import Vec3

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------
SCALE = 1 / 100          # model mm → paper mm
SHEET_W = 841             # A1 landscape (mm on paper)
SHEET_H = 594
MARGIN  = 25
TB_H    = 30              # title-block height

SHEETS_DIR = Path(__file__).resolve().parent.parent / "drawings" / "sheets"
SHEETS_DIR.mkdir(parents=True, exist_ok=True)

# ---------------------------------------------------------------------------
# Part definition
# ---------------------------------------------------------------------------
class RectPart(NamedTuple):
    name: str
    material: str
    cx: float; cy: float; cz: float
    lx: float; ly: float; lz: float


# ---------------------------------------------------------------------------
# Data per subsystem
# ---------------------------------------------------------------------------

M01_PARTS = [
    RectPart("Carbody",         "Q345E",   0, 0, 1500,   4400, 4400, 592),
    RectPart("Left Side Frame", "Q345E",   0, 3696, 900,  10170, 900, 418),
    RectPart("Right Side Frame","Q345E",   0,-3696, 900,  10170, 900, 418),
    RectPart("Left Crawlers",   "ZGMn13",  0, 3696, 94.5, 10170,1321,189),
    RectPart("Right Crawlers",  "ZGMn13",  0,-3696, 94.5, 10170,1321,189),
    RectPart("Tumblers/Idlers", "ZG35CrMo",0, 0, 850,    3000,1800,283),
    RectPart("Propel Motors",   "42CrMo", -1200,0,1050,   1500,1500,453),
]

M02_PARTS = [
    RectPart("Roller Circle","20CrMnTi",0,0,2300,       4200,4200,173),
    RectPart("Deck",         "Q345E",  -2200,0,2700,    11000,6800,162),
    RectPart("House",        "Q345E",  -3235,0,6800,     8530,7300,74),
    RectPart("Cab",          "Q345E",   2100,2500,8450,  2000,1500,170),
    RectPart("Counterweight","Q345E",  -8090,0,3800,     2500,6400,1075),
    RectPart("VFD/Transformer","Q345E",-4500,2000,4500,  2000,1500,425),
]

M03_PARTS = [
    RectPart("Front Leg L","Q460D", -800, 1200,9200, 500,500,2803),
    RectPart("Front Leg R","Q460D", -800,-1200,9200, 500,500,2803),
    RectPart("Rear Leg L", "Q460D",-2200, 1200,9200, 450,450,2831),
    RectPart("Rear Leg R", "Q460D",-2200,-1200,9200, 450,450,2831),
    RectPart("Apex",       "Q460D",-1500,    0,12000,800,1600,199),
]

M04_PARTS = [
    RectPart("Box Boom",    "Q460D",   8895,0,9435,  15500,1200,384),
    RectPart("Diaphragms",  "Q460D",   4200,0,4500,   1200,1100,579),
    RectPart("Saddle Mount","ZG35CrMo",7304,0,7844,   1000,1200,637),
]

M05_PARTS = [
    RectPart("Left Beam",  "Q690D", 11200, 1050,7844, 9696,400,394),
    RectPart("Right Beam", "Q690D", 11200,-1050,7844, 9696,400,394),
    RectPart("Crowd Rack", "ZGMn13",10500,    0,6900, 8000,400,317),
]

M06_PARTS = [
    RectPart("Dipper Body",  "NM400",  15200,0,7500,  2800,3200,341),
    RectPart("Lip",          "ZGMn13", 16900,0,6900,   500,3600,494),
    RectPart("Bail",         "ZG35CrMo",14900,0,8400,  600,1800,531),
    RectPart("Door/Snubbers","NM400",  15200,0,6300,  2400,2600,129),
]

M07_PARTS = [
    RectPart("Hoist Motor L","42CrMo", -2500, 2200,3800, 1400,1000,637),
    RectPart("Hoist Motor R","42CrMo", -2500,-2200,3800, 1400,1000,637),
    RectPart("Hoist Drum",  "ZG35CrMo",-2500,    0,3800, 1800,2200,836),
    RectPart("Crowd Drive", "42CrMo",    400,    0,4000, 1200,1200,1062),
    RectPart("Swing Drive L","20CrMnTi",-1200,1800,4000, 1000,1000,1401),
    RectPart("Swing Drive R","20CrMnTi",-1200,-1800,4000,1000,1000,1401),
    RectPart("Brakes/Bushings","ZCuSn10P1",-4200,-2000,4000,1000,1000,455),
]

M08_PARTS = [
    RectPart("Point Sheave L","ZG35CrMo",14375, 400,14915, 2170,160,2170),
    RectPart("Point Sheave R","ZG35CrMo",14375,-400,14915, 2170,160,2170),
    RectPart("Hoist Rope L",  "ROPE_1770",12000, 400,11800,3000,160,796),
    RectPart("Hoist Rope R",  "ROPE_1770",12000,-400,11800,3000,160,796),
    RectPart("Suspension",    "ROPE_1770", 6500,   0,13500,4000,240,796),
]

SUBSYSTEMS = [
    ("Sheet_01_Undercarriage",    "Undercarriage (M01)",       M01_PARTS),
    ("Sheet_02_Revolving_Frame",  "Revolving Frame (M02)",     M02_PARTS),
    ("Sheet_03_Gantry",           "Gantry (M03)",              M03_PARTS),
    ("Sheet_04_Boom",             "Boom (M04)",                M04_PARTS),
    ("Sheet_05_Dipper_Handle",    "Dipper Handle (M05)",       M05_PARTS),
    ("Sheet_06_Dipper_Bucket",    "Dipper / Bucket (M06)",     M06_PARTS),
    ("Sheet_07_Machinery",        "Machinery (M07)",           M07_PARTS),
    ("Sheet_08_Sheaves_Ropes",    "Sheaves & Ropes (M08)",     M08_PARTS),
]


# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------

def _add_title_block(msp, doc, sheet_name: str, subsystem_title: str):
    """Draw a title block in the bottom-right corner (paper coords)."""
    x0 = MARGIN
    y0 = MARGIN
    x1 = SHEET_W - MARGIN
    y1 = y0 + TB_H

    msp.add_line((x0, y0), (x1, y0), dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_line((x0, y1), (x1, y1), dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_line((x0, y0), (x0, y1), dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_line((x1, y0), (x1, y1), dxfattribs={"layer": "TITLEBLOCK"})

    # Vertical dividers
    div1 = x0 + 350
    div2 = x0 + 550
    msp.add_line((div1, y0), (div1, y1), dxfattribs={"layer": "TITLEBLOCK"})
    msp.add_line((div2, y0), (div2, y1), dxfattribs={"layer": "TITLEBLOCK"})

    h_text = 3.5
    msp.add_text(
        "TYHI WK-20 Electric Rope Shovel",
        height=h_text,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((x0 + 5, y0 + TB_H / 2 + 2))

    msp.add_text(
        subsystem_title,
        height=h_text,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((x0 + 5, y0 + TB_H / 2 - 6))

    msp.add_text(
        f"Sheet: {sheet_name}",
        height=2.5,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((div1 + 5, y0 + TB_H / 2 + 2))

    msp.add_text(
        "Scale 1:100  |  Units: mm",
        height=2.5,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((div1 + 5, y0 + TB_H / 2 - 6))

    msp.add_text(
        "TYHI / IIT KGP",
        height=2.5,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((div2 + 5, y0 + TB_H / 2 + 2))

    msp.add_text(
        "2026-11-26",
        height=2.5,
        dxfattribs={"layer": "TITLEBLOCK"},
    ).set_placement((div2 + 5, y0 + TB_H / 2 - 6))

    # Border
    msp.add_line((MARGIN, MARGIN), (SHEET_W - MARGIN, MARGIN),
                 dxfattribs={"layer": "BORDER"})
    msp.add_line((SHEET_W - MARGIN, MARGIN), (SHEET_W - MARGIN, SHEET_H - MARGIN),
                 dxfattribs={"layer": "BORDER"})
    msp.add_line((SHEET_W - MARGIN, SHEET_H - MARGIN), (MARGIN, SHEET_H - MARGIN),
                 dxfattribs={"layer": "BORDER"})
    msp.add_line((MARGIN, SHEET_H - MARGIN), (MARGIN, MARGIN),
                 dxfattribs={"layer": "BORDER"})


def _view_bounds(parts: list[RectPart], proj):
    """Compute bounding box in a 2-D projection.
    *proj* maps (cx,cy,cz,lx,ly,lz) → (u_centre, v_centre, u_size, v_size)."""
    u_min = float("inf"); u_max = float("-inf")
    v_min = float("inf"); v_max = float("-inf")
    for p in parts:
        uc, vc, us, vs = proj(p)
        u_min = min(u_min, uc - us/2)
        u_max = max(u_max, uc + us/2)
        v_min = min(v_min, vc - vs/2)
        v_max = max(v_max, vc + vs/2)
    return u_min, u_max, v_min, v_max


def _proj_top(p: RectPart):
    """Top view: X → right, Y → up."""
    return p.cx, p.cy, p.lx, p.ly

def _proj_side(p: RectPart):
    """Side elevation: X → right, Z → up."""
    return p.cx, p.cz, p.lx, p.lz


def _draw_view(msp, parts: list[RectPart], proj, origin_u: float, origin_v: float,
               scale: float, label: str, layer_rect: str, layer_dim: str,
               layer_text: str, dim_style: str):
    """Draw rectangles for each part in a given 2-D projection, plus dims."""
    # View label
    msp.add_text(
        label, height=4,
        dxfattribs={"layer": layer_text},
    ).set_placement((origin_u, origin_v + 10))

    for p in parts:
        uc, vc, us, vs = proj(p)
        x0 = origin_u + uc * scale - us * scale / 2
        y0 = origin_v + vc * scale - vs * scale / 2
        x1 = x0 + us * scale
        y1 = y0 + vs * scale

        # Rectangle
        msp.add_line((x0, y0), (x1, y0), dxfattribs={"layer": layer_rect})
        msp.add_line((x1, y0), (x1, y1), dxfattribs={"layer": layer_rect})
        msp.add_line((x1, y1), (x0, y1), dxfattribs={"layer": layer_rect})
        msp.add_line((x0, y1), (x0, y0), dxfattribs={"layer": layer_rect})

        # Part name label (small text at centre)
        msp.add_text(
            p.name, height=1.8,
            dxfattribs={"layer": layer_text},
        ).set_placement(((x0 + x1) / 2, (y0 + y1) / 2))

        # Material label
        msp.add_text(
            f"[{p.material}]", height=1.4,
            dxfattribs={"layer": layer_text, "color": 5},
        ).set_placement(((x0 + x1) / 2, (y0 + y1) / 2 - 2.5))

    # Overall bounding-box dimension lines
    u_min, u_max, v_min, v_max = _view_bounds(parts, proj)
    bx0 = origin_u + u_min * scale
    bx1 = origin_u + u_max * scale
    by0 = origin_v + v_min * scale
    by1 = origin_v + v_max * scale

    # Horizontal extent dim (below view)
    dim_offset = by0 - 8
    msp.add_linear_dim(
        base=(bx0, dim_offset),
        p1=(bx0, dim_offset),
        p2=(bx1, dim_offset),
        dimstyle=dim_style,
        override={"dimtxt": 2.0},
        dxfattribs={"layer": layer_dim},
    ).render()

    # Vertical extent dim (left of view)
    dim_offset_v = bx0 - 8
    msp.add_linear_dim(
        base=(dim_offset_v, by0),
        p1=(dim_offset_v, by0),
        p2=(dim_offset_v, by1),
        angle=90,
        dimstyle=dim_style,
        override={"dimtxt": 2.0},
        dxfattribs={"layer": layer_dim},
    ).render()


# ---------------------------------------------------------------------------
# Sheet generator
# ---------------------------------------------------------------------------

def create_sheet(sheet_name: str, subsystem_title: str, parts: list[RectPart]):
    doc = ezdxf.new("R2010")
    doc.units = units.MM
    msp = doc.modelspace()

    # Layers
    doc.layers.new("BORDER",     dxfattribs={"color": 7})
    doc.layers.new("TITLEBLOCK", dxfattribs={"color": 7})
    doc.layers.new("GEOMETRY",   dxfattribs={"color": 2})
    doc.layers.new("DIMENSIONS", dxfattribs={"color": 1})
    doc.layers.new("TEXT",       dxfattribs={"color": 3})

    # Dimension style
    dim_style = "WK20_DIM"
    doc.dimstyles.new(dim_style, dxfattribs={
        "dimtxt": 2.5,
        "dimasz": 1.5,
        "dimexe": 1.0,
        "dimexo": 0.5,
        "dimlfac": 100.0,   # multiply displayed value ×100 → model mm
    })

    _add_title_block(msp, doc, sheet_name, subsystem_title)

    # Compute auto-scales to fit both views on the sheet
    draw_area_w = SHEET_W - 2 * MARGIN - 20
    draw_area_h = SHEET_H - 2 * MARGIN - TB_H - 40

    # Top view on left half, side view on right half
    half_w = draw_area_w / 2 - 20

    # Top view bounds
    tu_min, tu_max, tv_min, tv_max = _view_bounds(parts, _proj_top)
    t_extent_u = tu_max - tu_min if tu_max > tu_min else 1
    t_extent_v = tv_max - tv_min if tv_max > tv_min else 1
    t_scale = min(half_w / t_extent_u, draw_area_h / t_extent_v) * 0.70

    # Side view bounds
    su_min, su_max, sv_min, sv_max = _view_bounds(parts, _proj_side)
    s_extent_u = su_max - su_min if su_max > su_min else 1
    s_extent_v = sv_max - sv_min if sv_max > sv_min else 1
    s_scale = min(half_w / s_extent_u, draw_area_h / s_extent_v) * 0.70

    # Use uniform scale (smaller of two)
    view_scale = min(t_scale, s_scale)

    # Origins (paper coords) — centre each view in its half
    top_origin_u = MARGIN + 10 + half_w / 2 - (tu_min + tu_max) / 2 * view_scale
    top_origin_v = MARGIN + TB_H + 20 + draw_area_h / 2 - (tv_min + tv_max) / 2 * view_scale

    side_origin_u = MARGIN + 10 + half_w + 20 + half_w / 2 - (su_min + su_max) / 2 * view_scale
    side_origin_v = MARGIN + TB_H + 20 + draw_area_h / 2 - (sv_min + sv_max) / 2 * view_scale

    _draw_view(msp, parts, _proj_top, top_origin_u, top_origin_v,
               view_scale, "PLAN VIEW (Top — XY)", "GEOMETRY", "DIMENSIONS",
               "TEXT", dim_style)

    _draw_view(msp, parts, _proj_side, side_origin_u, side_origin_v,
               view_scale, "SIDE ELEVATION (XZ)", "GEOMETRY", "DIMENSIONS",
               "TEXT", dim_style)

    out = SHEETS_DIR / f"{sheet_name}.dxf"
    doc.saveas(str(out))
    return out


def create_general_arrangement():
    """Sheet_00 — full machine side elevation (XZ)."""
    all_parts = []
    for _, _, parts in SUBSYSTEMS:
        all_parts.extend(parts)

    doc = ezdxf.new("R2010")
    doc.units = units.MM
    msp = doc.modelspace()

    doc.layers.new("BORDER",     dxfattribs={"color": 7})
    doc.layers.new("TITLEBLOCK", dxfattribs={"color": 7})
    doc.layers.new("GEOMETRY",   dxfattribs={"color": 2})
    doc.layers.new("DIMENSIONS", dxfattribs={"color": 1})
    doc.layers.new("TEXT",       dxfattribs={"color": 3})

    dim_style = "WK20_DIM"
    doc.dimstyles.new(dim_style, dxfattribs={
        "dimtxt": 2.5, "dimasz": 1.5, "dimexe": 1.0, "dimexo": 0.5,
        "dimlfac": 100.0,
    })

    _add_title_block(msp, doc, "Sheet_00", "General Arrangement")

    draw_area_w = SHEET_W - 2 * MARGIN - 20
    draw_area_h = SHEET_H - 2 * MARGIN - TB_H - 40

    su_min, su_max, sv_min, sv_max = _view_bounds(all_parts, _proj_side)
    s_eu = su_max - su_min if su_max > su_min else 1
    s_ev = sv_max - sv_min if sv_max > sv_min else 1
    view_scale = min(draw_area_w / s_eu, draw_area_h / s_ev) * 0.80

    ox = MARGIN + 10 + draw_area_w / 2 - (su_min + su_max) / 2 * view_scale
    oy = MARGIN + TB_H + 20 + draw_area_h / 2 - (sv_min + sv_max) / 2 * view_scale

    _draw_view(msp, all_parts, _proj_side, ox, oy, view_scale,
               "GENERAL ARRANGEMENT — Side Elevation (XZ)",
               "GEOMETRY", "DIMENSIONS", "TEXT", dim_style)

    out = SHEETS_DIR / "Sheet_00_General_Arrangement.dxf"
    doc.saveas(str(out))
    return out


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    print("  Generating DXF drawing sheets …")
    ga = create_general_arrangement()
    print(f"    {ga.name}")
    for sheet_name, title, parts in SUBSYSTEMS:
        p = create_sheet(sheet_name, title, parts)
        print(f"    {p.name}")
    print("  ✓ All 9 DXF sheets generated.")


if __name__ == "__main__":
    main()
