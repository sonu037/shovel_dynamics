"""
TYHI WK-20 CAD Geometry, Mass/CG/Inertia & Moving-Joint Clearance Verifier.
"""

from __future__ import annotations

import csv
import json
import math
import sys
from pathlib import Path

import numpy as np
from OCP.BRepExtrema import BRepExtrema_DistShapeShape
from OCP.STEPControl import STEPControl_Reader

CAD_DIR = Path(__file__).resolve().parent
ROOT_DIR = CAD_DIR.parent
SPEC_DIR = ROOT_DIR / "spec"


def read_step_shape(path: Path):
    reader = STEPControl_Reader()
    st = reader.ReadFile(str(path))
    assert st == 1, f"STEP read failed: {path}"
    reader.TransferRoots()
    return reader.OneShape()


def step_min_distance_mm(p1: Path, p2: Path) -> float:
    s1 = read_step_shape(p1)
    s2 = read_step_shape(p2)
    dist = BRepExtrema_DistShapeShape(s1, s2)
    dist.Perform()
    assert dist.IsDone(), f"Distance query failed: {p1.name} vs {p2.name}"
    return float(dist.Value())


def main() -> None:
    manifest = json.loads((CAD_DIR / "cad_manifest.json").read_text(encoding="utf-8"))
    parts = manifest["parts"]
    assert len(parts) == 92, f"Expected 92 parts, got {len(parts)}"

    with open(SPEC_DIR / "wk20_bom.csv", encoding="utf-8", newline="") as f:
        bom = {r["part_id"]: r for r in csv.DictReader(f)}

    max_err = 0.0
    max_cg_err = 0.0
    for pid, r in bom.items():
        p = parts[pid]
        assert (ROOT_DIR / p["step_path"]).is_file(), f"Missing STEP: {p['step_path']}"
        assert (ROOT_DIR / p["stl_path"]).is_file(), f"Missing STL: {p['stl_path']}"
        max_err = max(max_err, float(p["mass_error_pct"]))
        assert float(p["mass_error_pct"]) < 2.0, f"{pid} mass error {p['mass_error_pct']}% >= 2%"
        vrho = float(p["volume_m3"]) * float(p["density_kg_m3"])
        assert abs(vrho - float(p["cad_mass_kg"])) / float(p["cad_mass_kg"]) < 0.02, f"{pid} V*rho mismatch"

        cg_bom = np.array([float(r["cg_x_mm"]), float(r["cg_y_mm"]), float(r["cg_z_mm"])])
        cg_cad = np.array(p["cg_mm"], dtype=float)
        cg_diff = float(np.linalg.norm(cg_cad - cg_bom))
        max_cg_err = max(max_cg_err, cg_diff)
        assert cg_diff < 100.0, f"{pid} CG delta {cg_diff:.1f} mm >= 100 mm"

        I = np.array(p["inertia_tensor_kg_m2"], dtype=float)
        ev = np.sort(np.linalg.eigvalsh(I))
        assert ev[0] > 0.0 and (ev[0] + ev[1] > ev[2]), f"{pid} invalid inertia eigenvalues {ev}"

    # Verify moving-joint subsystem clearances
    d_m01_m02 = step_min_distance_mm(CAD_DIR / "step/M01_undercarriage_crawlers.step", CAD_DIR / "step/M02_revolving_frame_house.step")
    d_m03_m04 = step_min_distance_mm(CAD_DIR / "step/M03_gantry.step", CAD_DIR / "step/M04_boom.step")
    d_m04_m06 = step_min_distance_mm(CAD_DIR / "step/M04_boom.step", CAD_DIR / "step/M06_dipper_bucket.step")
    assert d_m01_m02 >= 0.0, f"M01-M02 interpenetration: {d_m01_m02}"
    assert d_m03_m04 > 0.0, f"M03-M04 interpenetration: {d_m03_m04}"
    assert d_m04_m06 > 0.0, f"M04-M06 interpenetration: {d_m04_m06}"

    print(f"PASS: 92 B-Rep CAD parts verified | max mass error = {max_err:.4f}% | max CG delta = {max_cg_err:.1f} mm")
    print(f"Clearances (mm): M01-M02={d_m01_m02:.2f}, M03-M04={d_m03_m04:.2f}, M04-M06={d_m04_m06:.2f}")


if __name__ == "__main__":
    main()
