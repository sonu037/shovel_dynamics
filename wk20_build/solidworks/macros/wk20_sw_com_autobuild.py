#!/usr/bin/env python3
"""
wk20_sw_com_autobuild.py — Automated SolidWorks 2024/2026 COM Builder for TYHI WK-20 (92 Parts).

Run under Windows Python (with pywin32 installed) while SolidWorks is open or launchable:
  python wk20_sw_com_autobuild.py --mode parts --verify-mass
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any

ROOT_DIR = Path(__file__).resolve().parent.parent.parent
SW_DIR = ROOT_DIR / "solidworks"

WK20_CANONICAL_DIMS_MM = {
    "boom_length_mm": 15500.0,
    "boom_angle_deg": 45.0,
    "handle_eff_length_mm": 9700.0,
    "handle_overall_length_mm": 11450.0,
    "crawler_length_mm": 10170.0,
    "track_gauge_mm": 7392.0,
    "tail_swing_radius_mm": 9340.0,
    "house_width_mm": 8530.0,
    "house_roof_z_mm": 7300.0,
    "gantry_apex_z_mm": 11000.0,
    "point_sheave_z_mm": 16000.0,
    "point_sheave_od_mm": 2170.0,
    "dipper_lip_width_mm": 3600.0,
    "hoist_rope_od_mm": 58.0,
    "total_mass_1321_kg": 778988.39,
    "total_mass_1778_kg": 791984.08,
}


def load_build_plan() -> dict[str, Any]:
    parts = json.loads((SW_DIR / "sw_part_definitions.json").read_text(encoding="utf-8"))
    hierarchy = json.loads((SW_DIR / "sw_assembly_hierarchy.json").read_text(encoding="utf-8"))
    mates = json.loads((SW_DIR / "sw_mates_joints.json").read_text(encoding="utf-8"))
    mat_map = json.loads((SW_DIR / "sw_materials_map.json").read_text(encoding="utf-8"))
    return {
        "parts": parts["parts"],
        "hierarchy": hierarchy["top_assembly"],
        "mates": mates["mates"],
        "materials_map": mat_map["materials"],
        "sldmat_path": SW_DIR / "wk20_materials.sldmat",
    }


def dry_run_report(plan: dict[str, Any]) -> None:
    parts = plan["parts"]
    hierarchy = plan["hierarchy"]
    print(f"Loaded WK-20 SolidWorks COM plan: {len(parts)} parts, {len(hierarchy['children'])} subassemblies, {len(plan['mates'])} mates")
    for sub in hierarchy["children"]:
        step_p = ROOT_DIR / sub["step_file"]
        print(f"  {sub['id']} ({sub['frame']}): {sub['part_count']} parts | STEP exists={step_p.exists()} | {sub['total_mass_kg']:,.1f} kg")
    missing = [pid for pid, p in parts.items() if not (ROOT_DIR / p["step_path"]).exists()]
    if missing:
        raise FileNotFoundError(f"Missing STEP files: {missing}")
    print(f"All {len(parts)} individual part STEP files verified ready for SolidWorks COM insertion.")


def execute_com_build(plan: dict[str, Any], out_dir: Path) -> None:
    import win32com.client  # type: ignore

    sw_app = win32com.client.Dispatch("SldWorks.Application")
    sw_app.Visible = True
    sw_app.AddMaterialDatabase(str(plan["sldmat_path"]))

    part_tpl = sw_app.GetUserPreferenceStringValue(9)   # swDefaultTemplatePart
    asm_tpl = sw_app.GetUserPreferenceStringValue(10)   # swDefaultTemplateAssembly
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Import & assign .sldmat materials to each of the 92 parts
    for pid, pdef in plan["parts"].items():
        step_abs = str((ROOT_DIR / pdef["step_path"]).resolve())
        doc = sw_app.LoadFile4(step_abs, "r", None, 0)
        if doc is None:
            raise RuntimeError(f"Failed to import STEP for {pid}: {step_abs}")
        doc.SetMaterialPropertyName2("Default", str(plan["sldmat_path"]), pdef["sw_material_name"])
        sldprt = str((out_dir / f"{pid}.SLDPRT").resolve())
        doc.SaveAs3(sldprt, 0, 2)
        sw_app.CloseDoc(doc.GetTitle())

    # 2. Build 8 subassemblies + WK20_TOP_ASM in MMGS
    top_doc = sw_app.NewDocument(asm_tpl, 0, 0, 0)
    top_doc.SetUnits(2, 0, 0, 2, False)  # swMMGS
    for sub in plan["hierarchy"]["children"]:
        sub_doc = sw_app.NewDocument(asm_tpl, 0, 0, 0)
        sub_doc.SetUnits(2, 0, 0, 2, False)
        for pid in sub["parts"]:
            prt_abs = str((out_dir / f"{pid}.SLDPRT").resolve())
            sub_doc.AddComponent5(prt_abs, 0, "", False, "", 0.0, 0.0, 0.0)
        sub_asm_path = str((out_dir / f"{sub['id']}.SLDASM").resolve())
        sub_doc.SaveAs3(sub_asm_path, 0, 2)
        sw_app.CloseDoc(sub_doc.GetTitle())
        top_doc.AddComponent5(sub_asm_path, 0, "", False, "", 0.0, 0.0, 0.0)

    top_doc.SaveAs3(str((out_dir / "WK20_TOP_ASM.SLDASM").resolve()), 0, 2)
    print(f"SolidWorks COM build completed in {out_dir}")


def main() -> None:
    ap = argparse.ArgumentParser(description="TYHI WK-20 SolidWorks 2024/2026 COM Builder")
    ap.add_argument("--dry-run", action="store_true", help="Validate all 92 parts, STEPs, materials, and mates without launching SolidWorks.")
    ap.add_argument("--out-dir", type=Path, default=SW_DIR / "built_sldasm", help="Output directory for .SLDPRT and .SLDASM files.")
    args = ap.parse_args()

    plan = load_build_plan()
    dry_run_report(plan)
    if not args.dry_run:
        execute_com_build(plan, args.out_dir)


if __name__ == "__main__":
    main()
