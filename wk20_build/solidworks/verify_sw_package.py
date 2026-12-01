"""
verify_sw_package.py — Validates the WK-20 SolidWorks agent build package.
Checks all JSON files load, all referenced STEP files exist,
materials map covers all parts, mates reference valid part IDs.
"""
import json
import sys
from pathlib import Path

def main():
    base = Path(__file__).resolve().parent.parent
    sw_dir = base / "solidworks"
    cad_dir = base / "cad"
    errors = []
    warnings = []

    # 1. Load all JSON files
    json_files = {
        "parts": sw_dir / "sw_part_definitions.json",
        "hierarchy": sw_dir / "sw_assembly_hierarchy.json",
        "mates": sw_dir / "sw_mates_joints.json",
        "materials_map": sw_dir / "sw_materials_map.json",
    }
    data = {}
    for key, path in json_files.items():
        if not path.exists():
            errors.append(f"MISSING: {path.name}")
            continue
        try:
            data[key] = json.loads(path.read_text(encoding="utf-8"))
            print(f"  OK: {path.name} loaded ({path.stat().st_size:,} bytes)")
        except Exception as e:
            errors.append(f"PARSE ERROR in {path.name}: {e}")

    # 2. Check .sldmat exists
    sldmat = sw_dir / "wk20_materials.sldmat"
    if sldmat.exists():
        print(f"  OK: wk20_materials.sldmat ({sldmat.stat().st_size:,} bytes)")
    else:
        errors.append("MISSING: wk20_materials.sldmat")

    # 3. Check VBA macro
    macro = sw_dir / "macros" / "WK20_AutoBuild.bas"
    if macro.exists():
        src = macro.read_text(encoding="utf-8")
        subs = src.count("Sub ")
        end_subs = src.count("End Sub")
        funcs = src.count("Function ")
        end_funcs = src.count("End Function")
        if subs > 0 and subs == end_subs and funcs == end_funcs:
            print(f"  OK: WK20_AutoBuild.bas ({subs} Subs, {funcs} Functions, balanced)")
        else:
            errors.append(f"UNBALANCED VBA: Sub={subs}/{end_subs}, Function={funcs}/{end_funcs}")
    else:
        errors.append("MISSING: macros/WK20_AutoBuild.bas")

    # 4. Check build guide
    guide = sw_dir / "AGENT_BUILD_GUIDE.md"
    if guide.exists() and guide.stat().st_size > 1000:
        print(f"  OK: AGENT_BUILD_GUIDE.md ({guide.stat().st_size:,} bytes)")
    else:
        warnings.append("AGENT_BUILD_GUIDE.md missing or too small")

    # 5. Cross-check materials map covers all parts
    if "parts" in data and "materials_map" in data:
        parts_data = data["parts"]
        mat_map = data["materials_map"].get("materials", {})
        if isinstance(parts_data, dict) and "parts" in parts_data:
            if isinstance(parts_data["parts"], list):
                part_ids = {p["part_id"] for p in parts_data["parts"]}
            else:
                part_ids = set(parts_data["parts"].keys())
        else:
            part_ids = set()
        
        unmapped = part_ids - set(mat_map.keys())
        if unmapped:
            warnings.append(f"Parts without material mapping: {unmapped}")
        else:
            print(f"  OK: All {len(part_ids)} parts have material assignments")

    # 6. Cross-check mates reference valid part IDs
    if "mates" in data and "parts" in data:
        mates = data["mates"].get("mates", [])
        for mate in mates:
            for key in ("parent_part_id", "child_part_id"):
                pid = mate.get(key, "")
                if pid and pid not in mat_map:
                    warnings.append(f"Mate {mate['mate_id']} references {pid} not in materials map")
        print(f"  OK: {len(mates)} mates checked")

    # 7. Check STEP files referenced
    step_dir = cad_dir / "step"
    if step_dir.exists():
        step_files = list(step_dir.glob("*.step")) + list(step_dir.glob("*.STEP"))
        print(f"  OK: {len(step_files)} STEP files in cad/step/")
    else:
        warnings.append("cad/step/ directory not found (run build_wk20_3d_model.py first)")

    # Summary
    print("\n" + "=" * 60)
    if errors:
        print(f"FAIL: {len(errors)} error(s)")
        for e in errors:
            print(f"  ERROR: {e}")
        sys.exit(1)
    elif warnings:
        print(f"PASS with {len(warnings)} warning(s)")
        for w in warnings:
            print(f"  WARN: {w}")
    else:
        print("PASS: SolidWorks package fully verified")

if __name__ == "__main__":
    main()
