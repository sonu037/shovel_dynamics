"""Deterministic 8-Gate Verification & Reconciliation Suite for TYHI WK-20 Milestone M1 (spec/)."""
import csv
import json
import math
import re
import sys
from pathlib import Path

SPEC_DIR = Path(__file__).resolve().parent

REQUIRED_FILES = [
    "wk20_master_spec.json",
    "wk20_master_spec.md",
    "wk20_class_comparison.csv",
    "wk20_class_comparison.md",
    "wk20_materials_db.json",
    "wk20_materials_db.csv",
    "wk20_bom.csv",
    "wk20_bom.md",
    "wk20_assumption_log.csv",
    "wk20_assumption_log.md",
    "verify_spec_reconciliation.py",
]

BOM_HEADER = [
    "part_id", "subsystem_group", "parent_id", "name", "qty", "shape_type",
    "dim_L_mm", "dim_W_mm", "dim_H_mm", "dim_OD_mm", "dim_ID_mm", "wall_t_mm",
    "unit_mass_kg", "total_mass_kg", "cg_x_mm", "cg_y_mm", "cg_z_mm",
    "ixx_kgm2", "iyy_kgm2", "izz_kgm2", "ixy_kgm2", "ixz_kgm2", "iyz_kgm2",
    "material_id", "provenance_type", "provenance_detail", "assumption_id",
]

ASM_HEADER = [
    "assumption_id", "parameter", "value", "unit", "statement_assumed_X_from_Y",
    "baseline_ref_model", "ref_value", "scaling_rule", "source_citation",
]

CC_HEADER = [
    "model_id", "manufacturer", "family_group", "crowd_type", "std_dipper_m3", "dipper_range_m3",
    "rated_payload_t", "operating_weight_t", "counterweight_t", "boom_length_m", "handle_length_m",
    "max_dig_radius_m", "max_dig_height_m", "floor_dig_radius_m", "max_dump_radius_m", "max_dump_height_m",
    "tail_swing_radius_m", "crawler_length_m", "crawler_width_m", "shoe_width_mm", "ground_pressure_kpa",
    "hoist_power_kw", "crowd_power_kw", "swing_power_kw", "propel_power_kw",
    "hoist_rope_dia_mm", "point_sheave_dia_mm", "source_citation", "notes",
]

MAT_HEADER = [
    "material_id", "grade", "standard", "category", "density_kg_m3", "E_GPa", "nu",
    "yield_MPa", "uts_MPa", "elongation_pct", "hardness", "charpy_J",
    "sw_material_name", "source_citation", "provenance_type", "assumption_id", "notes",
]

CANONICAL_SUBSYSTEMS = {
    "M01_undercarriage_crawlers",
    "M02_revolving_frame_house",
    "M03_gantry",
    "M04_boom",
    "M05_dipper_handle",
    "M06_dipper_bucket",
    "M07_machinery_drives",
    "M08_sheaves_ropes",
}

CANONICAL_SHAPES = {
    "ASSEMBLY", "BOX", "HOLLOW_BOX", "CYLINDER", "HOLLOW_CYLINDER",
    "PLATE", "I_BEAM", "SHROUD_WEDGE", "COMPOUND_ROPE", "CUSTOM_EXTRUSION",
}

REQUIRED_27_MATS = {
    "MAT_Q345B", "MAT_Q345D", "MAT_Q345E", "MAT_Q460D", "MAT_Q550D", "MAT_Q690D",
    "MAT_NM400", "MAT_NM450", "MAT_ZGMN13", "MAT_ZGMN13CR2", "MAT_42CRMO", "MAT_40CR",
    "MAT_20CRMNTI", "MAT_ZG35CRMO", "MAT_ZG30CRNIMO", "MAT_ZG35SIMN", "MAT_ZG40MN2",
    "MAT_ZCUSN10P1", "MAT_ZCUAL10FE3", "MAT_SAE660", "MAT_ROPE_6X36_58_1770",
    "MAT_STRAND_GALV_ASTM_A586", "MAT_CU_T2", "MAT_FR4_INSULATION", "MAT_Q235B_CABINET",
    "MAT_BALLAST_HT200", "MAT_BALLAST_HEAVY_CONCRETE",
}

REQUIRED_COMPOSITE_MATS = {
    "MAT_MOTOR_AC_CORE", "MAT_TRANSFORMER_DRY", "MAT_VFD_CABINET_ASSY",
    "MAT_AUX_MACH_SKID", "MAT_BALLAST_FE_CONC",
}


def load_csv(path: Path):
    with open(path, encoding="utf-8", newline="") as f:
        reader = csv.DictReader(f)
        return reader.fieldnames, list(reader)


def gate_g1():
    errors = []
    for fname in REQUIRED_FILES:
        p = SPEC_DIR / fname
        if not p.is_file() or p.stat().st_size == 0:
            errors.append(f"Missing or empty deliverable: {fname}")
    if errors:
        return False, errors

    try:
        master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
        mats_json = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))
    except Exception as exc:
        return False, [f"JSON parse error: {exc}"]

    for key in ("metadata", "coordinate_frames", "machine_overview", "working_ranges",
                "kinematics", "subsystems", "electrical_and_drives", "mass_budget_summary", "variants"):
        if key not in master:
            errors.append(f"wk20_master_spec.json missing top-level key: {key}")

    if "materials" not in mats_json or not isinstance(mats_json["materials"], dict):
        errors.append("wk20_materials_db.json missing 'materials' dict")

    bom_hdr, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")
    asm_hdr, asm_rows = load_csv(SPEC_DIR / "wk20_assumption_log.csv")
    cc_hdr, cc_rows = load_csv(SPEC_DIR / "wk20_class_comparison.csv")
    mat_hdr, mat_rows = load_csv(SPEC_DIR / "wk20_materials_db.csv")

    if bom_hdr != BOM_HEADER:
        errors.append(f"wk20_bom.csv header mismatch: {bom_hdr}")
    if asm_hdr != ASM_HEADER:
        errors.append(f"wk20_assumption_log.csv header mismatch: {asm_hdr}")
    if cc_hdr != CC_HEADER:
        errors.append(f"wk20_class_comparison.csv header mismatch: {cc_hdr}")
    if mat_hdr != MAT_HEADER:
        errors.append(f"wk20_materials_db.csv header mismatch: {mat_hdr}")

    if len(cc_rows) < 22:
        errors.append(f"wk20_class_comparison.csv has {len(cc_rows)} rows (< 22 required)")
    if len(bom_rows) < 80:
        errors.append(f"wk20_bom.csv has only {len(bom_rows)} rows")
    if len(asm_rows) < 50:
        errors.append(f"wk20_assumption_log.csv has only {len(asm_rows)} rows")

    return len(errors) == 0, [
        f"11 files verified; BOM={len(bom_rows)} rows, ClassComp={len(cc_rows)} rows, Mats={len(mat_rows)} rows, Assumptions={len(asm_rows)} rows"
    ] if not errors else errors


def gate_g2():
    errors = []
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    mats_json = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")
    _, asm_rows = load_csv(SPEC_DIR / "wk20_assumption_log.csv")
    _, cc_rows = load_csv(SPEC_DIR / "wk20_class_comparison.csv")

    asm_map = {r["assumption_id"]: r for r in asm_rows}
    cc_models = {r["model_id"] for r in cc_rows}
    valid_non_machine_refs = {"ENGINEERING_STANDARD", "FIELD_PHOTO_SCALING", "CATALOG_SCALING", "OEM_SPEC_DERIVED"}

    # Check assumption log statements and baseline_ref_model
    for aid, r in asm_map.items():
        stmt = r["statement_assumed_X_from_Y"]
        if not re.search(r"(?i)\bassumed\b.+\bfrom\b", stmt):
            errors.append(f"{aid}: statement missing explicit 'assumed X from Y' phrasing")
        if r["baseline_ref_model"] not in cc_models and r["baseline_ref_model"] not in valid_non_machine_refs:
            errors.append(f"{aid}: invalid baseline_ref_model '{r['baseline_ref_model']}'")
        if not r["source_citation"].strip():
            errors.append(f"{aid}: empty source_citation")

    # Recursive walk of wk20_master_spec.json for Leaf-Envelope compliance
    leaf_count = 0
    def walk_spec(node, path="root"):
        nonlocal leaf_count
        if isinstance(node, dict):
            if "value" in node:
                req = {"value", "unit", "provenance_type", "provenance_detail", "assumption_id"}
                if set(node.keys()) != req:
                    errors.append(f"Leaf at {path} keys mismatch: {set(node.keys())}")
                    return
                leaf_count += 1
                val = node["value"]
                if isinstance(val, bool) or not (
                    isinstance(val, (int, float))
                    or (isinstance(val, list) and len(val) > 0 and all(isinstance(x, (int, float)) and not isinstance(x, bool) for x in val))
                ):
                    errors.append(f"Leaf at {path} invalid numeric value: {val!r}")
                if not isinstance(node["unit"], str) or not node["unit"].strip():
                    errors.append(f"Leaf at {path} empty unit")
                pt = node["provenance_type"]
                if pt not in ("PRIMARY", "DERIVED", "ASSUMED"):
                    errors.append(f"Leaf at {path} invalid provenance_type: {pt}")
                if not isinstance(node["provenance_detail"], str) or not node["provenance_detail"].strip():
                    errors.append(f"Leaf at {path} empty provenance_detail")
                aid = node["assumption_id"]
                if pt == "ASSUMED" and (not aid or aid not in asm_map):
                    errors.append(f"Leaf at {path} ASSUMED missing/dangling assumption_id: {aid}")
                if aid is not None and aid not in asm_map:
                    errors.append(f"Leaf at {path} dangling assumption_id: {aid}")
            else:
                for k, v in node.items():
                    walk_spec(v, f"{path}.{k}")
        elif isinstance(node, list):
            for idx, item in enumerate(node):
                walk_spec(item, f"{path}[{idx}]")
        elif isinstance(node, (int, float)) and not isinstance(node, bool):
            errors.append(f"Bare unattributed number at {path}: {node}")

    walk_spec(master)

    # Check BOM provenance
    for r in bom_rows:
        pt = r["provenance_type"]
        if pt not in ("PRIMARY", "DERIVED", "ASSUMED"):
            errors.append(f"BOM {r['part_id']} invalid provenance_type: {pt}")
        if not r["provenance_detail"].strip():
            errors.append(f"BOM {r['part_id']} empty provenance_detail")
        aid = r["assumption_id"].strip()
        if pt == "ASSUMED" and aid not in asm_map:
            errors.append(f"BOM {r['part_id']} ASSUMED missing/dangling assumption_id: {aid!r}")
        if aid and aid not in asm_map:
            errors.append(f"BOM {r['part_id']} dangling assumption_id: {aid!r}")

    # Check Materials DB provenance
    for mid, m in mats_json.items():
        pt = m["provenance_type"]
        if pt not in ("PRIMARY", "DERIVED", "ASSUMED"):
            errors.append(f"Material {mid} invalid provenance_type: {pt}")
        if not m["source_citation"].strip():
            errors.append(f"Material {mid} empty source_citation")
        aid = m.get("assumption_id")
        if pt == "ASSUMED" and (not aid or aid not in asm_map):
            errors.append(f"Material {mid} ASSUMED missing/dangling assumption_id: {aid!r}")

    # Check Class Comparison citations
    for r in cc_rows:
        if not r["source_citation"].strip():
            errors.append(f"ClassComp {r['model_id']} empty source_citation")

    return len(errors) == 0, [
        f"100% provenance verified: {leaf_count} JSON leaves, {len(bom_rows)} BOM rows, {len(mats_json)} materials, {len(asm_map)} assumption entries"
    ] if not errors else errors


def gate_g3():
    errors = []
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))

    # Structural assertions
    checks = [
        ("boom_length_m", master["kinematics"]["parameters"]["boom_length_m"]["value"], 15.50),
        ("boom_angle_deg", master["kinematics"]["parameters"]["boom_angle_deg"]["value"], 45.0),
        ("rated_payload_kg", master["machine_overview"]["rated_payload_kg"]["value"], 36000.0),
        ("operating_mass_1321mm_kg", master["machine_overview"]["operating_mass_1321mm_kg"]["value"], 779000.0),
        ("operating_mass_1778mm_kg", master["machine_overview"]["operating_mass_1778mm_kg"]["value"], 792000.0),
        ("hoist_rope_diameter_mm", master["subsystems"]["M08_sheaves_ropes"]["hoist_rope_diameter_mm"]["value"], 58.0),
        ("effective_handle_length_m", master["kinematics"]["parameters"]["effective_handle_length_m"]["value"], 9.70),
        ("rear_end_tail_swing_radius_m", master["machine_overview"]["rear_end_tail_swing_radius_m"]["value"], 9.34),
        ("crawler_overall_length_m", master["subsystems"]["M01_undercarriage_crawlers"]["crawler_overall_length_m"]["value"], 10.17),
    ]
    for name, got, exp in checks:
        if abs(got - exp) > 1e-6:
            errors.append(f"Structural mismatch for {name}: got {got}, expected {exp}")

    # Context-aware quarantine regex scan across all spec/*.{json,csv,md}
    forbidden_patterns = [
        (r"20\.50\s*m\b", "Quarantined 20.50 m boom length"),
        (r"\b62\s*(?:deg|°)", "Quarantined 62 deg drum angle"),
        (r"\b860(?:,000|\s*t\b)", "Quarantined 860 t WK-20 weight"),
        (r"boom[^.\n]{0,40}21\.50|21\.50[^.\n]{0,40}boom", "Quarantined 21.50 m boom"),
        (r"WK-20[^.\n]{0,30}\b55\s*t\b", "Quarantined 55 t WK-20 payload"),
        (r"(?:52|64|72)\s*mm[^.\n]{0,30}(?:hoist|wire)\s*rope|(?:hoist|wire)\s*rope[^.\n]{0,30}(?:52|64|72)\s*mm", "Quarantined hoist rope diameter"),
        (r"(?:gear|ratio)[^.\n]{0,30}\b(?:31\.5|44\.8|124\.0|32\.4|48\.6)\b", "Quarantined unverified gearbox ratio"),
    ]
    for p in sorted(SPEC_DIR.glob("*")):
        if p.suffix.lower() in (".json", ".csv", ".md"):
            txt = p.read_text(encoding="utf-8")
            for pat, desc in forbidden_patterns:
                m = re.search(pat, txt, flags=re.IGNORECASE)
                if m:
                    errors.append(f"{p.name}: {desc} matched '{m.group(0)}'")

    return len(errors) == 0, ["Zero quarantined values detected across all spec/*.{json,csv,md}"] if not errors else errors


def gate_g4():
    errors = []
    mats_json = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    _, mat_rows = load_csv(SPEC_DIR / "wk20_materials_db.csv")
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")

    missing = (REQUIRED_27_MATS | REQUIRED_COMPOSITE_MATS) - set(mats_json.keys())
    if missing:
        errors.append(f"Missing required materials in JSON: {sorted(missing)}")

    csv_map = {r["material_id"]: r for r in mat_rows}
    if set(csv_map.keys()) != set(mats_json.keys()):
        errors.append("Material ID set mismatch between JSON and CSV")

    xml_safe_re = re.compile(r"^[A-Za-z0-9_.\-()/ ]+$")
    for mid, mj in mats_json.items():
        mc = csv_map.get(mid)
        if not mc:
            continue
        if mj["density_kg_m3"] <= 0 or mj["E_GPa"] <= 0 or not (0.0 < mj["nu"] < 0.5):
            errors.append(f"{mid}: invalid physical property (rho={mj['density_kg_m3']}, E={mj['E_GPa']}, nu={mj['nu']})")
        if not xml_safe_re.match(mj["sw_material_name"]):
            errors.append(f"{mid}: non-XML-safe sw_material_name '{mj['sw_material_name']}'")
        for num_field in ("density_kg_m3", "E_GPa", "nu", "uts_MPa"):
            if abs(float(mj[num_field]) - float(mc[num_field])) > 1e-6:
                errors.append(f"{mid}: JSON/CSV mismatch on {num_field}")
        for str_field in ("grade", "standard", "sw_material_name", "provenance_type"):
            if str(mj[str_field]) != str(mc[str_field]):
                errors.append(f"{mid}: JSON/CSV mismatch on {str_field}")

    for r in bom_rows:
        if r["material_id"] not in mats_json:
            errors.append(f"BOM {r['part_id']} broken FK material_id='{r['material_id']}'")

    return len(errors) == 0, [
        f"{len(mats_json)} materials (incl. all 27 standard + 5 composite) JSON/CSV parity & {len(bom_rows)} BOM FK links verified"
    ] if not errors else errors


def gate_g5():
    errors = []
    mats_json = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))["materials"]
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")

    groups_seen = {r["subsystem_group"] for r in bom_rows}
    if groups_seen != CANONICAL_SUBSYSTEMS:
        errors.append(f"Subsystem group mismatch: {groups_seen ^ CANONICAL_SUBSYSTEMS}")

    part_ids = set()
    max_simple_err = 0.0
    for r in bom_rows:
        pid = r["part_id"]
        if pid in part_ids:
            errors.append(f"Duplicate part_id: {pid}")
        part_ids.add(pid)
        shp = r["shape_type"]
        if shp not in CANONICAL_SHAPES:
            errors.append(f"{pid}: invalid shape_type '{shp}'")
            continue
        if shp == "ASSEMBLY":
            continue

        qty = int(r["qty"])
        L = float(r["dim_L_mm"]) / 1000.0
        W = float(r["dim_W_mm"]) / 1000.0
        H = float(r["dim_H_mm"]) / 1000.0
        OD = float(r["dim_OD_mm"]) / 1000.0
        ID = float(r["dim_ID_mm"]) / 1000.0
        t = float(r["wall_t_mm"]) / 1000.0
        umass = float(r["unit_mass_kg"])
        tmass = float(r["total_mass_kg"])
        ixx, iyy, izz = float(r["ixx_kgm2"]), float(r["iyy_kgm2"]), float(r["izz_kgm2"])
        ixy, ixz, iyz = float(r["ixy_kgm2"]), float(r["ixz_kgm2"]), float(r["iyz_kgm2"])
        rho = float(mats_json[r["material_id"]]["density_kg_m3"])

        if abs(umass * qty - tmass) > 0.5:
            errors.append(f"{pid}: qty*unit_mass ({qty*umass:.2f}) != total_mass ({tmass:.2f})")
        if ixx <= 0 or iyy <= 0 or izz <= 0:
            errors.append(f"{pid}: non-positive diagonal inertia ({ixx}, {iyy}, {izz})")
        m2 = ixx * iyy - ixy * ixy
        det3 = (
            ixx * (iyy * izz - iyz * iyz)
            - ixy * (ixy * izz - iyz * ixz)
            + ixz * (ixy * iyz - iyy * ixz)
        )
        if m2 <= 0 or det3 <= 0:
            errors.append(f"{pid}: 3x3 inertia tensor not SPD (m2={m2:.4g}, det={det3:.4g})")
        if ixx + iyy < izz - 1.0 or ixx + izz < iyy - 1.0 or iyy + izz < ixx - 1.0:
            errors.append(f"{pid}: inertia triangle inequality violated ({ixx}, {iyy}, {izz})")

        # Geometric volume check
        if shp in ("BOX", "PLATE"):
            v_geom = L * W * H
            rel = abs(umass - v_geom * rho) / umass
            max_simple_err = max(max_simple_err, rel)
            if rel > 0.15:
                errors.append(f"{pid} ({shp}): mass vs V*rho error {rel*100:.2f}% > 15%")
        elif shp == "HOLLOW_BOX":
            li, wi, hi = max(0.0, L - 2*t), max(0.0, W - 2*t), max(0.0, H - 2*t)
            v_geom = L*W*H - li*wi*hi
            rel = abs(umass - v_geom * rho) / umass
            max_simple_err = max(max_simple_err, rel)
            if rel > 0.15:
                errors.append(f"{pid} ({shp}): mass vs V*rho error {rel*100:.2f}% > 15%")
            mo_hb, mi_hb = rho * L * W * H, rho * li * wi * hi
            ixx_exp = (mo_hb * (W**2 + H**2) - mi_hb * (wi**2 + hi**2)) / 12.0
            iyy_exp = (mo_hb * (L**2 + H**2) - mi_hb * (li**2 + hi**2)) / 12.0
            izz_exp = (mo_hb * (L**2 + W**2) - mi_hb * (li**2 + wi**2)) / 12.0
            for ax_n, got_i, exp_i in (("Ixx", ixx, ixx_exp), ("Iyy", iyy, iyy_exp), ("Izz", izz, izz_exp)):
                if abs(got_i - exp_i) / max(exp_i, 1e-6) > 0.01:
                    errors.append(f"{pid} ({shp}): {ax_n}={got_i:.1f} vs exact {exp_i:.1f} (>1% error)")
        elif shp in ("CYLINDER", "COMPOUND_ROPE"):
            ax = max(L, W, H)
            v_geom = math.pi * (OD / 2.0) ** 2 * ax
            rel = abs(umass - v_geom * rho) / umass
            max_simple_err = max(max_simple_err, rel)
            if rel > 0.15:
                errors.append(f"{pid} ({shp}): mass vs V*rho error {rel*100:.2f}% > 15%")
        elif shp == "HOLLOW_CYLINDER":
            ax = max(L, W, H)
            v_geom = math.pi * ((OD / 2.0) ** 2 - (ID / 2.0) ** 2) * ax
            rel = abs(umass - v_geom * rho) / umass
            max_simple_err = max(max_simple_err, rel)
            if rel > 0.15:
                errors.append(f"{pid} ({shp}): mass vs V*rho error {rel*100:.2f}% > 15%")
        else:
            # I_BEAM, SHROUD_WEDGE, CUSTOM_EXTRUSION -> bounding-volume fill factor in (0.05, 1.05]
            if OD > 0:
                ax = max(L, W, H)
                v_bbox = math.pi * ((OD / 2.0) ** 2 - (ID / 2.0) ** 2) * ax
            else:
                v_bbox = L * W * H
            fill = (umass / rho) / v_bbox if v_bbox > 0 else 0.0
            if not (0.05 < fill <= 1.05):
                errors.append(f"{pid} ({shp}): fill factor {fill:.4f} outside (0.05, 1.05]")

    return len(errors) == 0, [
        f"All 8 subsystems & {len(bom_rows)} unique parts valid; max simple-shape V*rho error = {max_simple_err*100:.4f}%"
    ] if not errors else errors


def gate_g6():
    errors = []
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")

    leaf_rows = [r for r in bom_rows if r["shape_type"] != "ASSEMBLY"]
    m_1321 = sum(float(r["total_mass_kg"]) for r in leaf_rows)
    mx = sum(float(r["total_mass_kg"]) * float(r["cg_x_mm"]) for r in leaf_rows)
    my = sum(float(r["total_mass_kg"]) * float(r["cg_y_mm"]) for r in leaf_rows)
    mz = sum(float(r["total_mass_kg"]) * float(r["cg_z_mm"]) for r in leaf_rows)
    cgx, cgy, cgz = mx / m_1321, my / m_1321, mz / m_1321

    delta_1778 = float(master["mass_budget_summary"]["shoe_1778_mass_delta_kg"]["value"])
    m_1778 = m_1321 + delta_1778

    err_1321 = abs(m_1321 - 779000.0) / 779000.0
    err_1778 = abs(m_1778 - 792000.0) / 792000.0
    if err_1321 > 0.01:
        errors.append(f"1321 mm mass {m_1321:.2f} kg deviates {err_1321*100:.3f}% (> 1%)")
    if err_1778 > 0.01:
        errors.append(f"1778 mm mass {m_1778:.2f} kg deviates {err_1778*100:.3f}% (> 1%)")

    cwt = sum(float(r["total_mass_kg"]) for r in leaf_rows if r["part_id"] == "M02-08")
    if abs(cwt - 135000.0) / 135000.0 > 0.001:
        errors.append(f"Counterweight {cwt:.2f} kg != 135,000 kg (+/-0.1%)")

    if abs(cgy) >= 150.0:
        errors.append(f"|CG_y| = {abs(cgy):.1f} mm >= 150 mm")
    if not (-3680.0 <= cgx <= 3680.0):
        errors.append(f"Empty CG_x = {cgx:.1f} mm outside [-3680, +3680] mm contact footprint")

    # Loaded CG check (+36,000 kg payload centered inside dipper cavity ~16,250 mm)
    cgx_loaded = (mx + 36000.0 * 16250.0) / (m_1321 + 36000.0)
    if not (-3680.0 <= cgx_loaded <= 3680.0):
        errors.append(f"Loaded CG_x = {cgx_loaded:.1f} mm outside [-3680, +3680] mm contact footprint")

    # Cross-check JSON mass_budget_summary
    json_sum = float(master["mass_budget_summary"]["bom_sum_1321mm_kg"]["value"])
    if abs(json_sum - m_1321) > 1.0:
        errors.append(f"JSON bom_sum_1321mm_kg ({json_sum}) != BOM sum ({m_1321})")

    return len(errors) == 0, [
        f"M_1321={m_1321:,.2f} kg ({(m_1321-779000)/779000*100:+.4f}%), M_1778={m_1778:,.2f} kg ({(m_1778-792000)/792000*100:+.4f}%), CWT={cwt:,.2f} kg, CG_empty=({cgx:.1f}, {cgy:.1f}, {cgz:.1f}) mm, CG_x_loaded={cgx_loaded:.1f} mm"
    ] if not errors else errors


def gate_g7():
    errors = []
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")
    bom_map = {r["part_id"]: r for r in bom_rows}

    uc = master["subsystems"]["M01_undercarriage_crawlers"]
    w1321 = float(uc["crawler_overall_width_1321mm_m"]["value"])
    w1778 = float(uc["crawler_overall_width_1778mm_m"]["value"])
    s1321 = float(uc["shoe_width_std_mm"]["value"]) / 1000.0
    s1778 = float(uc["shoe_width_wide_mm"]["value"]) / 1000.0
    gauge = float(uc["track_centerline_gauge_m"]["value"])
    lc = float(uc["effective_ground_contact_length_m"]["value"])

    if abs((w1321 - s1321) - 7.392) > 1e-4 or abs((w1778 - s1778) - 7.392) > 1e-4 or abs(gauge - 7.392) > 1e-4:
        errors.append("Track gauge reconciliation failed (!= 7.392 m)")

    g = 9.80665
    lc_1321 = (779000.0 * g) / (2.0 * 1.321 * 393000.0)
    lc_1778 = (792000.0 * g) / (2.0 * 1.778 * 297000.0)
    if abs(lc_1321 - lc) > 0.02 or abs(lc_1778 - lc) > 0.02:
        errors.append(f"Ground contact length mismatch: lc_1321={lc_1321:.3f}, lc_1778={lc_1778:.3f}, spec={lc:.3f}")

    if abs(float(bom_map["M01-07"]["dim_W_mm"]) - 1321.0) > 1e-3:
        errors.append("BOM M01-07 shoe width != 1321 mm")
    rear_rim = float(bom_map["M01-09"]["cg_x_mm"]) - float(bom_map["M01-09"]["dim_OD_mm"]) / 2.0
    front_rim = float(bom_map["M01-10"]["cg_x_mm"]) + float(bom_map["M01-10"]["dim_OD_mm"]) / 2.0
    if abs((front_rim - rear_rim) - 10170.0) > 5.0:
        errors.append(f"Crawler span {front_rim - rear_rim:.1f} mm != 10170 mm")

    return len(errors) == 0, [
        f"Track gauge=7.392 m, contact length lc_1321={lc_1321:.3f} m / lc_1778={lc_1778:.3f} m (spec {lc:.3f} m), crawler span={front_rim-rear_rim:.1f} mm"
    ] if not errors else errors


def gate_g8():
    errors = []
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    _, bom_rows = load_csv(SPEC_DIR / "wk20_bom.csv")
    bom_map = {r["part_id"]: r for r in bom_rows}

    cf = master["coordinate_frames"]
    kp = master["kinematics"]["parameters"]
    jnt = master["kinematics"]["joint_definitions"]

    f2 = cf["F2_boom_foot"]["origin_in_F0_m"]["value"]
    f3 = cf["F3_gantry_apex"]["origin_in_F0_m"]["value"]
    f4 = cf["F4_shipper_shaft"]["origin_in_F0_m"]["value"]
    f5 = cf["F5_boom_point_sheave"]["origin_in_F0_m"]["value"]
    f6 = cf["F6_dipper_bail"]["nominal_origin_in_F0_m"]["value"]
    f7a = cf["F7a_hoist_drum"]["origin_in_F0_m"]["value"]

    r_sh = float(master["subsystems"]["M08_sheaves_ropes"]["boom_point_sheave_radius_m"]["value"])
    if abs((f5[0] + r_sh) - 15.46) > 0.01 or abs((f5[2] + r_sh) - 16.00) > 0.01:
        errors.append(f"Sheave outer-rim clearance ({f5[0]+r_sh:.3f}, {f5[2]+r_sh:.3f}) != (15.46, 16.00) m")

    boom_dx = f5[0] - f2[0]
    boom_dz = f5[2] - f2[2]
    boom_len_calc = math.hypot(boom_dx, boom_dz)
    boom_ang_calc = math.degrees(math.atan2(boom_dz, boom_dx))
    if abs(boom_len_calc - 15.50) > 0.01 or abs(boom_ang_calc - 45.0) > 0.05:
        errors.append(f"Boom vector L={boom_len_calc:.3f} m @ {boom_ang_calc:.2f} deg != 15.50 m @ 45.0 deg")

    # Closed-form FK working range evaluation
    x_tip = float(kp["dipper_tooth_offset_x_rel_m"]["value"])
    z_tip = float(kp["dipper_tooth_offset_z_rel_m"]["value"])
    x_bail = float(kp["dipper_bail_offset_x_rel_m"]["value"])
    z_bail = float(kp["dipper_bail_offset_z_rel_m"]["value"])
    x_dump = float(kp["dipper_dump_offset_x_rel_m"]["value"])
    z_door = float(kp["dipper_door_drop_z_rel_m"]["value"])

    q3_min, q3_max = jnt["J2_saddle_pitch"]["limits_deg"]["value"]
    d4_min, d4_max = jnt["J3_crowd_extension"]["limits_m"]["value"]

    if (45.0 - q3_max) < 15.0:
        errors.append(f"Insufficient boom clearance at max pitch: 45 - {q3_max} < 15 deg")

    # Evaluate dense grid over [q3_min, q3_max] x [d4_min, d4_max]
    r_max_dig = -1e9
    h_max_cut = -1e9
    r_floor_min = 1e9

    n_q = 400
    n_d = 100
    for iq in range(n_q + 1):
        q3_deg = q3_min + (q3_max - q3_min) * iq / n_q
        q3 = math.radians(q3_deg)
        c, s = math.cos(q3), math.sin(q3)
        for id4 in range(n_d + 1):
            d4 = d4_min + (d4_max - d4_min) * id4 / n_d
            s_tip = d4 + x_tip
            xt = f4[0] + s_tip * c - z_tip * s
            zt = f4[2] + s_tip * s + z_tip * c
            r_max_dig = max(r_max_dig, xt)
            h_max_cut = max(h_max_cut, zt)
            if abs(zt) <= 0.05 and xt > 10.0:
                r_floor_min = min(r_floor_min, xt)

    def eval_pose(d4, q3_deg):
        q3 = math.radians(q3_deg)
        c, s = math.cos(q3), math.sin(q3)
        xt = f4[0] + (d4 + x_tip) * c - z_tip * s
        zt = f4[2] + (d4 + x_tip) * s + z_tip * c
        xd = f4[0] + (d4 + x_dump) * c - z_door * s
        zd = f4[2] + (d4 + x_dump) * s + z_door * c
        xb = f4[0] + (d4 + x_bail) * c - z_bail * s
        zb = f4[2] + (d4 + x_bail) * s + z_bail * c
        dist_5_b = math.hypot(f5[0] - xb, f5[2] - zb)
        l_rope = math.sqrt(max(0.0, dist_5_b ** 2 - r_sh ** 2))
        return xt, zt, xd, zd, l_rope

    # Verify the 5 OEM operational boundary poses and hoist rope clearances
    _, _, _, _, l_rope_max_dig = eval_pose(9.70, 5.21)
    _, _, _, _, l_rope_max_cut = eval_pose(9.70, 26.70)
    _, _, _, _, l_rope_floor = eval_pose(7.45, -52.40)
    _, _, xd_hmax, zd_hmax, l_rope_hmax_dump = eval_pose(8.15, 18.50)
    _, _, xd_rmax, zd_rmax, l_rope_rmax_dump = eval_pose(8.36, 16.00)
    min_rope_len = min(l_rope_max_dig, l_rope_max_cut, l_rope_floor, l_rope_hmax_dump, l_rope_rmax_dump)

    # Also verify hoist rope from {7a} to {5} clears {3} gantry apex and {2} boom foot
    t_g3 = (f3[0] - f7a[0]) / (f5[0] - f7a[0])
    z_rope_at_x3 = f7a[2] + t_g3 * (f5[2] - f7a[2])
    t_bf = (f2[0] - f7a[0]) / (f5[0] - f7a[0])
    z_rope_at_x2 = f7a[2] + t_bf * (f5[2] - f7a[2])
    if z_rope_at_x3 >= f3[2] - 1.0 or z_rope_at_x2 <= f2[2] + 1.0:
        errors.append(f"Hoist drum-to-sheave rope clearance violation: z@gantry={z_rope_at_x3:.2f} (apex {f3[2]}), z@foot={z_rope_at_x2:.2f} (foot {f2[2]})")

    if abs(r_max_dig - 21.02) > 0.15:
        errors.append(f"FK R_max_dig={r_max_dig:.3f} m vs 21.02 m")
    if abs(h_max_cut - 13.54) > 0.15:
        errors.append(f"FK H_max_cut={h_max_cut:.3f} m vs 13.54 m")
    if r_floor_min > 1e8 or abs(r_floor_min - 13.77) > 0.25:
        errors.append(f"FK R_floor={r_floor_min:.3f} m vs 13.77 m")
    if abs(xd_rmax - 17.50) > 0.25:
        errors.append(f"FK R_max_dump={xd_rmax:.3f} m vs 17.50 m")
    if abs(zd_hmax - 9.07) > 0.25 or abs(xd_hmax - 17.30) > 0.25:
        errors.append(f"FK H_max_dump={zd_hmax:.3f} m @ R={xd_hmax:.3f} m vs (9.07, 17.30) m")
    if min_rope_len <= 1.50:
        errors.append(f"Hoist rope free length {min_rope_len:.3f} m <= 1.50 m")

    # Tail swing radius check from BOM M02-07
    cwt_box = bom_map["M02-07"]
    rear_tail_m = abs(float(cwt_box["cg_x_mm"]) - float(cwt_box["dim_L_mm"]) / 2.0) / 1000.0
    if rear_tail_m > 9.34 + 0.005:
        errors.append(f"Rear tail radius {rear_tail_m:.3f} m > 9.34 m")

    # BOM critical joint CG alignment vs master_spec frames (<= 10 mm)
    joint_checks = [
        ("M03-03", f3), ("M03-04", f3),
        ("M04-06", f4), ("M05-05", f4), ("M05-07", f4),
        ("M04-07", f5), ("M08-01", f5), ("M08-02", f5),
        ("M08-03", f6), ("M08-04", f6),
        ("M07-05", f7a), ("M07-06", f7a),
    ]
    for pid, frame_xyz_m in joint_checks:
        r = bom_map[pid]
        dx = abs(float(r["cg_x_mm"]) - frame_xyz_m[0] * 1000.0)
        dy = abs(float(r["cg_y_mm"]) - frame_xyz_m[1] * 1000.0)
        dz = abs(float(r["cg_z_mm"]) - frame_xyz_m[2] * 1000.0)
        if max(dx, dy, dz) > 10.0:
            errors.append(f"BOM {pid} CG ({r['cg_x_mm']},{r['cg_y_mm']},{r['cg_z_mm']}) diverges from frame {frame_xyz_m} by ({dx:.1f},{dy:.1f},{dz:.1f}) mm")

    return len(errors) == 0, [
        f"FK Closure: R_max={r_max_dig:.3f} m, H_cut={h_max_cut:.3f} m, R_floor={r_floor_min:.3f} m, R_dump={xd_rmax:.3f} m, H_dump={zd_hmax:.3f} m (at R={xd_hmax:.3f} m), L_rope_min={min_rope_len:.2f} m, R_tail={rear_tail_m:.3f} m, all 12 BOM joint CGs <= 10 mm"
    ] if not errors else errors


def main():
    gates = [
        ("G1", "File & Schema Integrity", gate_g1),
        ("G2", "100% Provenance Audit", gate_g2),
        ("G3", "Context-Aware Quarantine Scan", gate_g3),
        ("G4", "Materials DB & FK Integrity", gate_g4),
        ("G5", "BOM Completeness & Volume-Mass Sanity", gate_g5),
        ("G6", "Mass & CG Reconciliation", gate_g6),
        ("G7", "Undercarriage & Ground Pressure", gate_g7),
        ("G8", "Kinematics & Clearance Closure", gate_g8),
    ]
    print("=" * 78)
    print("TYHI WK-20 MILESTONE M1 (spec_data) RECONCILIATION AUDIT")
    print("=" * 78)
    all_passed = True
    for gid, gname, fn in gates:
        ok, msgs = fn()
        status = "PASS" if ok else "FAIL"
        print(f"[{status}] {gid} — {gname}")
        for m in msgs:
            print(f"       {m}")
        if not ok:
            all_passed = False
    print("=" * 78)
    print("RESULT:", "ALL 8 GATES PASSED" if all_passed else "AUDIT FAILED")
    sys.exit(0 if all_passed else 1)


if __name__ == "__main__":
    main()
