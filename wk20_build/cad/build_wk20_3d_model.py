#!/usr/bin/env python3
"""
TYHI WK-20 Electric Rope Mining Shovel — Full 3-D Reference Model Builder
=========================================================================
Generates box / cylinder approximation solids for every major subsystem using
build123d, then exports individual STEP + STL per subsystem, the full assembly
STEP + STL, a GLB for web viewing, and a JSON CAD manifest.

All dimensions in **millimetres**.  Origin at ground centre of the machine.

Coordinate convention (ISO right-hand, Z-up):
    X  → positive toward dipper (boom front)
    Y  → positive toward left-hand crawler
    Z  → positive upward

Assumed mass-density provenance:
    Steel densities are NOT used for geometry sizing — every part is sized by
    its bounding-box or cylinder dimensions.  Mass values in the manifest come
    directly from the WK-20 engineering weight statement (see parent task).

Author : Gemini — TYHI WK-20 Build Package
Date   : 2026-11-26
"""

from __future__ import annotations
import json, math, os, sys, time
from pathlib import Path

# ---------------------------------------------------------------------------
# build123d imports
# ---------------------------------------------------------------------------
from build123d import (
    Box, Cylinder, Location, Compound, Part, Axis,
    export_step, export_stl,
)

try:
    from build123d import export_gltf  # available in newer builds
    HAS_GLTF = True
except ImportError:
    HAS_GLTF = False

# ---------------------------------------------------------------------------
# Paths
# ---------------------------------------------------------------------------
BASE = Path(__file__).resolve().parent          # …/wk20_build/cad
STEP_DIR = BASE / "step"
MESH_DIR = BASE / "mesh"
GLB_PATH = BASE / "wk20_assembly.glb"
MANIFEST = BASE / "cad_manifest.json"

STEP_DIR.mkdir(parents=True, exist_ok=True)
MESH_DIR.mkdir(parents=True, exist_ok=True)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def _box(cx: float, cy: float, cz: float,
         lx: float, ly: float, lz: float,
         ry_deg: float = 0.0) -> Part:
    """Return a Part comprising a single box centred at (cx, cy, cz).
    Optional *ry_deg* rotates around the global Y axis (for the boom)."""
    b = Box(lx, ly, lz)
    if ry_deg != 0.0:
        b = b.rotate(Axis.Y, ry_deg)
    return b.locate(Location((cx, cy, cz)))


def _cyl(cx: float, cy: float, cz: float,
         radius: float, height: float,
         axis: str = "Z") -> Part:
    """Cylinder centred at (cx, cy, cz) aligned along *axis*."""
    c = Cylinder(radius, height)
    if axis.upper() == "Y":
        c = c.rotate(Axis.X, 90)
    elif axis.upper() == "X":
        c = c.rotate(Axis.Y, 90)
    return c.locate(Location((cx, cy, cz)))


# ---------------------------------------------------------------------------
# Sub-system builders  (each returns a Compound + a part-list for manifest)
# ---------------------------------------------------------------------------

def build_m01_undercarriage():
    """M01  Undercarriage — 210 000 kg."""
    parts_meta = []

    carbody = _box(0, 0, 1500, 4400, 4400, 592)
    parts_meta.append(dict(name="Carbody", mass_kg=90000, material="Q345E",
                           cx=0, cy=0, cz=1500, lx=4400, ly=4400, lz=592))

    lsf = _box(0, 3696, 900, 10170, 900, 418)
    parts_meta.append(dict(name="Left Side Frame", mass_kg=30000, material="Q345E",
                           cx=0, cy=3696, cz=900, lx=10170, ly=900, lz=418))

    rsf = _box(0, -3696, 900, 10170, 900, 418)
    parts_meta.append(dict(name="Right Side Frame", mass_kg=30000, material="Q345E",
                           cx=0, cy=-3696, cz=900, lx=10170, ly=900, lz=418))

    lcs = _box(0, 3696, 94.5, 10170, 1321, 189)
    parts_meta.append(dict(name="Left Crawler Shoes", mass_kg=20000, material="ZGMn13",
                           cx=0, cy=3696, cz=94.5, lx=10170, ly=1321, lz=189))

    rcs = _box(0, -3696, 94.5, 10170, 1321, 189)
    parts_meta.append(dict(name="Right Crawler Shoes", mass_kg=20000, material="ZGMn13",
                           cx=0, cy=-3696, cz=94.5, lx=10170, ly=1321, lz=189))

    tumblers = _box(0, 0, 850, 3000, 1800, 283)
    parts_meta.append(dict(name="Tumblers/Idlers", mass_kg=12000, material="ZG35CrMo",
                           cx=0, cy=0, cz=850, lx=3000, ly=1800, lz=283))

    propel = _box(-1200, 0, 1050, 1500, 1500, 453)
    parts_meta.append(dict(name="Propel Motors", mass_kg=8000, material="42CrMo",
                           cx=-1200, cy=0, cz=1050, lx=1500, ly=1500, lz=453))

    assy = Compound(children=[carbody, lsf, rsf, lcs, rcs, tumblers, propel])
    return assy, parts_meta


def build_m02_revolving_frame():
    """M02  Revolving Frame — 304 000 kg."""
    parts_meta = []

    rc = _cyl(0, 0, 2300, 2100, 173, axis="Z")
    parts_meta.append(dict(name="Roller Circle", mass_kg=24000, material="20CrMnTi",
                           cx=0, cy=0, cz=2300, r=2100, h=173))

    deck = _box(-2200, 0, 2700, 11000, 6800, 162)
    parts_meta.append(dict(name="Deck", mass_kg=95000, material="Q345E",
                           cx=-2200, cy=0, cz=2700, lx=11000, ly=6800, lz=162))

    house = _box(-3235, 0, 6800, 8530, 7300, 74)
    parts_meta.append(dict(name="House", mass_kg=36000, material="Q345E",
                           cx=-3235, cy=0, cz=6800, lx=8530, ly=7300, lz=74))

    cab = _box(2100, 2500, 8450, 2000, 1500, 170)
    parts_meta.append(dict(name="Cab", mass_kg=4000, material="Q345E",
                           cx=2100, cy=2500, cz=8450, lx=2000, ly=1500, lz=170))

    cwt = _box(-8090, 0, 3800, 2500, 6400, 1075)
    parts_meta.append(dict(name="Counterweight", mass_kg=135000, material="Q345E",
                           cx=-8090, cy=0, cz=3800, lx=2500, ly=6400, lz=1075))

    vfd = _box(-4500, 2000, 4500, 2000, 1500, 425)
    parts_meta.append(dict(name="VFD/Transformer", mass_kg=10000, material="Q345E",
                           cx=-4500, cy=2000, cz=4500, lx=2000, ly=1500, lz=425))

    assy = Compound(children=[rc, deck, house, cab, cwt, vfd])
    return assy, parts_meta


def build_m03_gantry():
    """M03  Gantry — 22 000 kg."""
    parts_meta = []

    fl_l = _box(-800, 1200, 9200, 500, 500, 2803)
    parts_meta.append(dict(name="Front Leg Left", mass_kg=5500, material="Q460D",
                           cx=-800, cy=1200, cz=9200, lx=500, ly=500, lz=2803))

    fl_r = _box(-800, -1200, 9200, 500, 500, 2803)
    parts_meta.append(dict(name="Front Leg Right", mass_kg=5500, material="Q460D",
                           cx=-800, cy=-1200, cz=9200, lx=500, ly=500, lz=2803))

    rl_l = _box(-2200, 1200, 9200, 450, 450, 2831)
    parts_meta.append(dict(name="Rear Leg Left", mass_kg=4500, material="Q460D",
                           cx=-2200, cy=1200, cz=9200, lx=450, ly=450, lz=2831))

    rl_r = _box(-2200, -1200, 9200, 450, 450, 2831)
    parts_meta.append(dict(name="Rear Leg Right", mass_kg=4500, material="Q460D",
                           cx=-2200, cy=-1200, cz=9200, lx=450, ly=450, lz=2831))

    apex = _box(-1500, 0, 12000, 800, 1600, 199)
    parts_meta.append(dict(name="Apex", mass_kg=2000, material="Q460D",
                           cx=-1500, cy=0, cz=12000, lx=800, ly=1600, lz=199))

    assy = Compound(children=[fl_l, fl_r, rl_l, rl_r, apex])
    return assy, parts_meta


def build_m04_boom():
    """M04  Boom — 68 000 kg.  Box boom rotated -45° about Y."""
    parts_meta = []

    boom_box = _box(8895, 0, 9435, 15500, 1200, 384, ry_deg=-45)
    parts_meta.append(dict(name="Box Boom", mass_kg=56000, material="Q460D",
                           cx=8895, cy=0, cz=9435, lx=15500, ly=1200, lz=384,
                           ry_deg=-45))

    diaph = _box(4200, 0, 4500, 1200, 1100, 579)
    parts_meta.append(dict(name="Diaphragms", mass_kg=6000, material="Q460D",
                           cx=4200, cy=0, cz=4500, lx=1200, ly=1100, lz=579))

    saddle = _box(7304, 0, 7844, 1000, 1200, 637)
    parts_meta.append(dict(name="Saddle Mount", mass_kg=6000, material="ZG35CrMo",
                           cx=7304, cy=0, cz=7844, lx=1000, ly=1200, lz=637))

    assy = Compound(children=[boom_box, diaph, saddle])
    return assy, parts_meta


def build_m05_dipper_handle():
    """M05  Dipper Handle — 32 000 kg."""
    parts_meta = []

    lb = _box(11200, 1050, 7844, 9696, 400, 394)
    parts_meta.append(dict(name="Left Beam", mass_kg=12000, material="Q690D",
                           cx=11200, cy=1050, cz=7844, lx=9696, ly=400, lz=394))

    rb = _box(11200, -1050, 7844, 9696, 400, 394)
    parts_meta.append(dict(name="Right Beam", mass_kg=12000, material="Q690D",
                           cx=11200, cy=-1050, cz=7844, lx=9696, ly=400, lz=394))

    rack = _box(10500, 0, 6900, 8000, 400, 317)
    parts_meta.append(dict(name="Crowd Rack", mass_kg=8000, material="ZGMn13",
                           cx=10500, cy=0, cz=6900, lx=8000, ly=400, lz=317))

    assy = Compound(children=[lb, rb, rack])
    return assy, parts_meta


def build_m06_dipper():
    """M06  Dipper (Bucket) — 45 000 kg."""
    parts_meta = []

    body = _box(15200, 0, 7500, 2800, 3200, 341)
    parts_meta.append(dict(name="Dipper Body", mass_kg=24000, material="NM400",
                           cx=15200, cy=0, cz=7500, lx=2800, ly=3200, lz=341))

    lip = _box(16900, 0, 6900, 500, 3600, 494)
    parts_meta.append(dict(name="Lip", mass_kg=7000, material="ZGMn13",
                           cx=16900, cy=0, cz=6900, lx=500, ly=3600, lz=494))

    # 6 teeth evenly spaced across 3600 mm lip width
    teeth = []
    n_teeth = 6
    spacing = 3600 / (n_teeth + 1)
    for i in range(n_teeth):
        ypos = -3600/2 + spacing * (i + 1)
        t = _box(17400, ypos, 6900, 350, 180, 403)
        teeth.append(t)
        parts_meta.append(dict(name=f"Tooth_{i+1}", mass_kg=1200, material="ZGMn13",
                               cx=17400, cy=round(ypos, 1), cz=6900,
                               lx=350, ly=180, lz=403))

    # 5 lip shrouds
    shrouds = []
    n_shrouds = 5
    s_spacing = 3600 / (n_shrouds + 1)
    for i in range(n_shrouds):
        ypos = -3600/2 + s_spacing * (i + 1)
        s = _box(17050, ypos, 6400, 250, 250, 406)
        shrouds.append(s)
        parts_meta.append(dict(name=f"Lip_Shroud_{i+1}", mass_kg=1000,
                               material="ZGMn13",
                               cx=17050, cy=round(ypos, 1), cz=6400,
                               lx=250, ly=250, lz=406))

    # 2 wing shrouds
    ws_l = _box(16200, 1650, 7400, 300, 180, 2350)
    parts_meta.append(dict(name="Wing Shroud Left", mass_kg=1000, material="ZGMn13",
                           cx=16200, cy=1650, cz=7400, lx=300, ly=180, lz=2350))

    ws_r = _box(16200, -1650, 7400, 300, 180, 2350)
    parts_meta.append(dict(name="Wing Shroud Right", mass_kg=1000, material="ZGMn13",
                           cx=16200, cy=-1650, cz=7400, lx=300, ly=180, lz=2350))

    bail = _box(14900, 0, 8400, 600, 1800, 531)
    parts_meta.append(dict(name="Bail", mass_kg=4500, material="ZG35CrMo",
                           cx=14900, cy=0, cz=8400, lx=600, ly=1800, lz=531))

    door = _box(15200, 0, 6300, 2400, 2600, 129)
    parts_meta.append(dict(name="Door/Snubbers", mass_kg=6300, material="NM400",
                           cx=15200, cy=0, cz=6300, lx=2400, ly=2600, lz=129))

    all_children = [body, lip] + teeth + shrouds + [ws_l, ws_r, bail, door]
    assy = Compound(children=all_children)
    return assy, parts_meta


def build_m07_machinery():
    """M07  Machinery — 78 000 kg."""
    parts_meta = []

    hm_l = _cyl(-2500, 2200, 3800, 500, 637, axis="Z")
    parts_meta.append(dict(name="Hoist Motor Left", mass_kg=14000, material="42CrMo",
                           cx=-2500, cy=2200, cz=3800, r=500, h=637))

    hm_r = _cyl(-2500, -2200, 3800, 500, 637, axis="Z")
    parts_meta.append(dict(name="Hoist Motor Right", mass_kg=14000, material="42CrMo",
                           cx=-2500, cy=-2200, cz=3800, r=500, h=637))

    drum = _cyl(-2500, 0, 3800, 900, 2200, axis="Y")
    parts_meta.append(dict(name="Hoist Drum", mass_kg=26000, material="ZG35CrMo",
                           cx=-2500, cy=0, cz=3800, r=900, h=2200))

    crowd = _box(400, 0, 4000, 1200, 1200, 1062)
    parts_meta.append(dict(name="Crowd Drive", mass_kg=12000, material="42CrMo",
                           cx=400, cy=0, cz=4000, lx=1200, ly=1200, lz=1062))

    sw_l = _cyl(-1200, 1800, 4000, 500, 1401, axis="Z")
    parts_meta.append(dict(name="Swing Drive Left", mass_kg=11000, material="20CrMnTi",
                           cx=-1200, cy=1800, cz=4000, r=500, h=1401))

    sw_r = _cyl(-1200, -1800, 4000, 500, 1401, axis="Z")
    parts_meta.append(dict(name="Swing Drive Right", mass_kg=11000, material="20CrMnTi",
                           cx=-1200, cy=-1800, cz=4000, r=500, h=1401))

    brakes = _box(-4200, -2000, 4000, 1000, 1000, 455)
    parts_meta.append(dict(name="Brakes/Bushings", mass_kg=4000, material="ZCuSn10P1",
                           cx=-4200, cy=-2000, cz=4000, lx=1000, ly=1000, lz=455))

    assy = Compound(children=[hm_l, hm_r, drum, crowd, sw_l, sw_r, brakes])
    return assy, parts_meta


def build_m08_sheaves_ropes():
    """M08  Sheaves & Ropes — 20 000 kg."""
    parts_meta = []

    ps_l = _cyl(14375, 400, 14915, 1085, 160, axis="Y")
    parts_meta.append(dict(name="Point Sheave Left", mass_kg=4000, material="ZG35CrMo",
                           cx=14375, cy=400, cz=14915, r=1085, h=160))

    ps_r = _cyl(14375, -400, 14915, 1085, 160, axis="Y")
    parts_meta.append(dict(name="Point Sheave Right", mass_kg=4000, material="ZG35CrMo",
                           cx=14375, cy=-400, cz=14915, r=1085, h=160))

    hr_l = _box(12000, 400, 11800, 3000, 160, 796)
    parts_meta.append(dict(name="Hoist Rope Set Left", mass_kg=3000, material="ROPE_1770",
                           cx=12000, cy=400, cz=11800, lx=3000, ly=160, lz=796))

    hr_r = _box(12000, -400, 11800, 3000, 160, 796)
    parts_meta.append(dict(name="Hoist Rope Set Right", mass_kg=3000, material="ROPE_1770",
                           cx=12000, cy=-400, cz=11800, lx=3000, ly=160, lz=796))

    susp = _box(6500, 0, 13500, 4000, 240, 796)
    parts_meta.append(dict(name="Suspension Strands", mass_kg=6000, material="ROPE_1770",
                           cx=6500, cy=0, cz=13500, lx=4000, ly=240, lz=796))

    assy = Compound(children=[ps_l, ps_r, hr_l, hr_r, susp])
    return assy, parts_meta


# ---------------------------------------------------------------------------
# MAIN
# ---------------------------------------------------------------------------

BUILDERS = [
    ("M01_undercarriage",    build_m01_undercarriage),
    ("M02_revolving_frame",  build_m02_revolving_frame),
    ("M03_gantry",           build_m03_gantry),
    ("M04_boom",             build_m04_boom),
    ("M05_dipper_handle",    build_m05_dipper_handle),
    ("M06_dipper",           build_m06_dipper),
    ("M07_machinery",        build_m07_machinery),
    ("M08_sheaves_ropes",    build_m08_sheaves_ropes),
]


def main() -> None:
    t0 = time.time()
    manifest = {
        "project": "TYHI WK-20 Electric Rope Mining Shovel",
        "units": "mm",
        "coordinate_system": "ISO right-hand, Z-up, X toward dipper",
        "generated_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "subsystems": [],
    }

    all_subsystem_parts: list[Part | Compound] = []

    for tag, builder_fn in BUILDERS:
        print(f"  Building {tag} …", end=" ", flush=True)
        assy, parts_meta = builder_fn()

        step_path = STEP_DIR / f"{tag}.step"
        stl_path  = MESH_DIR / f"{tag}.stl"

        export_step(assy, str(step_path))
        export_stl(assy,  str(stl_path))

        total_mass = sum(p["mass_kg"] for p in parts_meta)
        manifest["subsystems"].append(dict(
            id=tag,
            step_file=str(step_path.relative_to(BASE)),
            stl_file=str(stl_path.relative_to(BASE)),
            total_mass_kg=total_mass,
            part_count=len(parts_meta),
            parts=parts_meta,
        ))
        all_subsystem_parts.append(assy)
        print(f"OK  ({len(parts_meta)} parts, {total_mass:,.0f} kg)")

    # Full assembly
    print("  Assembling full machine …", end=" ", flush=True)
    full = Compound(children=all_subsystem_parts)
    full_step = STEP_DIR / "wk20_full_assembly.step"
    full_stl  = MESH_DIR / "wk20_full_assembly.stl"
    export_step(full, str(full_step))
    export_stl(full,  str(full_stl))
    manifest["full_assembly_step"] = str(full_step.relative_to(BASE))
    manifest["full_assembly_stl"]  = str(full_stl.relative_to(BASE))
    print("OK")

    # GLB export (best effort)
    if HAS_GLTF:
        print("  Exporting GLB …", end=" ", flush=True)
        try:
            export_gltf(full, str(GLB_PATH))
            manifest["glb_file"] = str(GLB_PATH.relative_to(BASE))
            print("OK")
        except Exception as exc:
            print(f"SKIP ({exc})")
            manifest["glb_file"] = None
    else:
        # Try trimesh-based conversion from STL → GLB
        print("  GLB via trimesh …", end=" ", flush=True)
        try:
            import trimesh
            mesh = trimesh.load(str(full_stl))
            mesh.export(str(GLB_PATH))
            manifest["glb_file"] = str(GLB_PATH.relative_to(BASE))
            print("OK")
        except Exception as exc:
            print(f"SKIP ({exc})")
            manifest["glb_file"] = None

    # Manifest
    with open(MANIFEST, "w") as f:
        json.dump(manifest, f, indent=2)
    print(f"  Manifest → {MANIFEST}")

    grand_mass = sum(s["total_mass_kg"] for s in manifest["subsystems"])
    grand_parts = sum(s["part_count"] for s in manifest["subsystems"])
    dt = time.time() - t0
    print(f"\n  ✓ WK-20 build complete: {grand_parts} parts, "
          f"{grand_mass:,.0f} kg total, {dt:.1f}s")


if __name__ == "__main__":
    main()
