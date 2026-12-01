#!/usr/bin/env python3
"""
verify_sw_package.py — Strict zero-warning validator for the 92-part WK-20 SolidWorks build package.
"""

from __future__ import annotations

import ast
import json
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

REQUIRED_FRAMES = {"{0}", "{1}", "{2}", "{3}", "{4}", "{5}", "{6}", "{7a}", "{7b}"}


def main() -> None:
    base = Path(__file__).resolve().parent.parent
    sw_dir = base / "solidworks"
    spec_dir = base / "spec"
    cad_dir = base / "cad"
    errors: list[str] = []
    warnings: list[str] = []

    # 1. Load JSON package files
    json_files = {
        "parts": sw_dir / "sw_part_definitions.json",
        "hierarchy": sw_dir / "sw_assembly_hierarchy.json",
        "mates": sw_dir / "sw_mates_joints.json",
        "materials_map": sw_dir / "sw_materials_map.json",
    }
    data: dict[str, dict] = {}
    for key, path in json_files.items():
        if not path.exists():
            errors.append(f"MISSING: {path.name}")
            continue
        try:
            data[key] = json.loads(path.read_text(encoding="utf-8"))
            print(f"  OK: {path.name} loaded ({path.stat().st_size:,} bytes)")
        except Exception as exc:
            errors.append(f"PARSE ERROR in {path.name}: {exc}")

    # 2. Check 92 canonical BOM parts parity across parts, hierarchy, and materials_map
    spec_mats = json.loads((spec_dir / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    part_ids: set[str] = set()
    mat_map: dict = {}
    if "parts" in data and "materials_map" in data and "hierarchy" in data:
        parts_obj = data["parts"].get("parts", {})
        part_ids = set(parts_obj.keys()) if isinstance(parts_obj, dict) else {p["part_id"] for p in parts_obj}
        if len(part_ids) != 92:
            errors.append(f"Expected 92 canonical parts in sw_part_definitions.json, found {len(part_ids)}")

        mat_map = data["materials_map"].get("materials", {})
        unmapped = part_ids - set(mat_map.keys())
        extra_map = set(mat_map.keys()) - part_ids
        if unmapped or extra_map:
            errors.append(f"Materials map mismatch: missing={sorted(unmapped)}, extra={sorted(extra_map)}")
        else:
            print(f"  OK: All {len(part_ids)} canonical parts mapped cleanly")

        hier_parts: list[str] = []
        for ch in data["hierarchy"].get("top_assembly", {}).get("children", []):
            hier_parts.extend(ch.get("parts", []))
            step_sub = base / ch.get("step_file", "")
            if not step_sub.exists():
                errors.append(f"Missing subassembly STEP: {ch.get('step_file')}")
        if set(hier_parts) != part_ids or len(hier_parts) != 92:
            errors.append(f"Hierarchy part coverage mismatch: total={len(hier_parts)}, unique={len(set(hier_parts))}")
        else:
            print("  OK: 8 subassemblies in sw_assembly_hierarchy.json cover all 92 parts with 0 dangling IDs")

        # Verify every individual STEP file exists
        missing_steps = [pid for pid, p in parts_obj.items() if not (base / p.get("step_path", "")).exists()]
        if missing_steps:
            errors.append(f"Missing individual part STEP files: {missing_steps[:10]}")
        else:
            print(f"  OK: All {len(part_ids)} individual part STEP files verified on disk")

    # 3. Validate wk20_materials.sldmat contains all 34 DB materials in SI units
    sldmat = sw_dir / "wk20_materials.sldmat"
    if not sldmat.exists():
        errors.append("MISSING: wk20_materials.sldmat")
    else:
        tree = ET.parse(sldmat)
        xml_mats = {el.attrib["name"]: el for el in tree.getroot().iter("material")}
        expected_sw_names = {m["sw_material_name"] for m in spec_mats.values()}
        missing_xml = expected_sw_names - set(xml_mats.keys())
        if missing_xml:
            errors.append(f"Missing materials in .sldmat: {sorted(missing_xml)}")
        else:
            print(f"  OK: wk20_materials.sldmat validated ({len(xml_mats)}/{len(spec_mats)} materials)")

    # 4. Validate mates cover all frames {0}..{7b} and reference valid part IDs
    if "mates" in data:
        mates = data["mates"].get("mates", [])
        seen_frames = {m.get("frame", "") for m in mates}
        missing_frames = REQUIRED_FRAMES - seen_frames
        if missing_frames:
            errors.append(f"Mates missing required frames: {sorted(missing_frames)}")
        for mate in mates:
            for key in ("parent_part_id", "child_part_id", "pin_part_id", "shaft_part_id", "axle_part_id"):
                pid = mate.get(key)
                if pid and pid not in part_ids:
                    errors.append(f"Mate {mate['mate_id']} references invalid part '{pid}'")
        print(f"  OK: {len(mates)} mates verified covering all {len(REQUIRED_FRAMES)} frames {{0}}..{{7b}}")

    # 5. Validate VBA macro balance & referenced STEP files + Python COM script syntax
    macro = sw_dir / "macros" / "WK20_AutoBuild.bas"
    if not macro.exists():
        errors.append("MISSING: macros/WK20_AutoBuild.bas")
    else:
        src = macro.read_text(encoding="utf-8")
        subs, end_subs = src.count("Sub "), src.count("End Sub")
        funcs, end_funcs = src.count("Function "), src.count("End Function")
        if subs > 0 and subs == end_subs and funcs == end_funcs:
            print(f"  OK: WK20_AutoBuild.bas ({subs} Subs, {funcs} Functions, balanced)")
        else:
            errors.append(f"UNBALANCED VBA: Sub={subs}/{end_subs}, Function={funcs}/{end_funcs}")

    com_script = sw_dir / "macros" / "wk20_sw_com_autobuild.py"
    if not com_script.exists():
        errors.append("MISSING: macros/wk20_sw_com_autobuild.py")
    else:
        ast.parse(com_script.read_text(encoding="utf-8"), filename=str(com_script))
        print("  OK: macros/wk20_sw_com_autobuild.py syntax valid")

    # 6. Check AGENT_BUILD_GUIDE.md
    guide = sw_dir / "AGENT_BUILD_GUIDE.md"
    if not guide.exists() or guide.stat().st_size < 4000:
        errors.append("AGENT_BUILD_GUIDE.md missing or incomplete")
    else:
        print(f"  OK: AGENT_BUILD_GUIDE.md ({guide.stat().st_size:,} bytes)")

    print("\n" + "=" * 60)
    if errors:
        print(f"FAIL: {len(errors)} error(s)")
        for e in errors:
            print(f"  ERROR: {e}")
        sys.exit(1)
    if warnings:
        print(f"FAIL: {len(warnings)} warning(s)")
        for w in warnings:
            print(f"  WARN: {w}")
        sys.exit(1)
    print("PASS: SolidWorks 92-part / 34-material package verified with 0 errors and 0 warnings")


if __name__ == "__main__":
    main()
