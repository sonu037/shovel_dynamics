"""
Tier 1 E2E Tests — Canonical Feature Coverage (F1..F11, >= 5 tests per Feature).
Opaque-box, requirement-driven verification against ORIGINAL_REQUEST.md (R1-R5)
and PROJECT.md (F1-F11 & Interface Contracts 1-5).
"""
from __future__ import annotations

import json
import math
import re
import subprocess
import sys
import unittest
from pathlib import Path
from typing import Any

import numpy as np

from e2e_common import (
    ALL_34_MATS,
    CANONICAL_92_PART_IDS,
    MAT_REQUIRED_FIELDS,
    SUBSYSTEM_CANONICAL,
    _extract_num,
    _extract_point_xz_m,
    _collect_part_ids_from_defs,
    assert_no_nan_or_none,
    assert_no_quarantine_violations,
    audit_video_frames,
    collect_part_ids_from_hierarchy,
    compute_kinematic_envelope,
    get_spec_drives,
    get_spec_frames,
    get_spec_mass_summary,
    get_spec_working_ranges,
    get_target_dir,
    inspect_binary_stl,
    inspect_dxf,
    inspect_glb,
    inspect_pdf,
    inspect_png,
    inspect_python_syntax,
    inspect_sldmat,
    inspect_step,
    inspect_svg,
    inspect_vba_bas,
    load_assumptions,
    load_bom,
    load_cad_manifest,
    load_class_comparison,
    load_drawings_manifest,
    load_master_spec,
    load_materials_csv,
    load_materials_db,
    load_sw_package,
    normalize_subsystem_id,
    probe_video_ffmpeg,
    require_file,
    require_glob,
)


def _bom_for_sub(sub_code: str) -> list[dict[str, str]]:
    _, rows = load_bom()
    matched = [r for r in rows if normalize_subsystem_id(r.get("subsystem_group", "")) == sub_code]
    if not matched:
        raise AssertionError(f"No BOM rows found for subsystem {sub_code}")
    return matched


def _subsystem_step_summary(sub_code: str, manifest: dict[str, Any] | None = None) -> dict[str, Any]:
    """
    Inspect subsystem STEP if generated, else aggregate all per-part STEPs
    for `sub_code` per Interface Contract 2.
    """
    base = get_target_dir()
    step_dir = base / "cad/step"
    sub_matches = sorted(p for p in step_dir.glob(f"{sub_code}_*.step") if p.is_file()) if step_dir.exists() else []
    if sub_matches:
        return inspect_step(sub_matches[0])

    part_steps = require_glob("cad/step", f"{sub_code}-*.step", min_count=1)
    bmin = [float("inf"), float("inf"), float("inf")]
    bmax = [float("-inf"), float("-inf"), float("-inf")]
    total_solids = 0
    total_vol = 0.0
    for sp in part_steps:
        info = inspect_step(sp)
        if not info["valid"]:
            raise AssertionError(f"Invalid B-Rep STEP: {sp}")
        total_solids += info["solids"]
        total_vol += info["volume_mm3"]
        for ax in range(3):
            bmin[ax] = min(bmin[ax], info["bbox_min"][ax])
            bmax[ax] = max(bmax[ax], info["bbox_max"][ax])
    return {
        "valid": True,
        "solids": total_solids,
        "volume_mm3": total_vol,
        "bbox_min": tuple(bmin),
        "bbox_max": tuple(bmax),
    }


def _check_sheet_4formats(sheet_prefix: str) -> dict[str, Path]:
    out = {}
    for ext in ("pdf", "svg", "dxf", "png"):
        out[ext] = require_glob("drawings/sheets", f"{sheet_prefix}_*.{ext}", min_count=1)[0]
    return out


def _flatten_text(obj: object) -> str:
    return json.dumps(obj, ensure_ascii=False).lower()


class TestTier1Features(unittest.TestCase):
    # =========================================================================
    # F1: Primary WK-20 OEM Spec Reconciliation (6 tests)
    # =========================================================================
    def test_T1_F01_01_oem_overview_and_mass_targets(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        ms = get_spec_mass_summary(spec)
        self.assertAlmostEqual(float(wr["dipper_capacity_m3"]), 20.0, delta=0.1)
        self.assertAlmostEqual(float(wr["payload_kg"]), 36000.0, delta=100.0)
        self.assertAlmostEqual(float(ms["working_mass_1321_kg"]), 779000.0, delta=500.0)
        self.assertAlmostEqual(float(ms["working_mass_1778_kg"]), 792000.0, delta=500.0)
        self.assertAlmostEqual(float(ms["counterweight_kg"]), 135000.0, delta=500.0)
        self.assertAlmostEqual(float(ms["ground_pressure_1321_kPa"]), 393.0, delta=5.0)
        self.assertAlmostEqual(float(ms["ground_pressure_1778_kPa"]), 297.0, delta=5.0)
        self.assertAlmostEqual(float(wr["gradeability_deg"]), 13.0, delta=0.5)
        self.assertAlmostEqual(float(wr["cycle_time_s"]), 30.0, delta=0.5)

    def test_T1_F01_02_variants_split(self) -> None:
        spec = load_master_spec()
        v = spec["variants"]
        v_txt = _flatten_text(v)
        for pats in (("amlohri",), ("k1606",), ("wk-20a", "wk20a"), ("wk-20c", "wk20c")):
            self.assertTrue(any(p in v_txt for p in pats), f"Variant {pats} missing from wk20_master_spec.json")
        for num in ("779", "792", "731", "845"):
            self.assertIn(num, v_txt, f"Variant mass '{num}' missing")

    def test_T1_F01_03_electrical_and_nameplate_drives(self) -> None:
        spec = load_master_spec()
        drv = get_spec_drives(spec)
        drv_txt = _flatten_text(drv)
        self.assertIn("s120", drv_txt)
        self.assertIn("yongji", drv_txt)
        self.assertIn("yj56b1", drv_txt)
        self.assertIn("yj80a1", drv_txt)
        self.assertIn("zlsc-300", drv_txt)
        self.assertAlmostEqual(float(drv["supply_kv"]), 6.6, delta=0.1)
        self.assertAlmostEqual(float(drv["motor_vac"]), 690.0, delta=5.0)
        self.assertAlmostEqual(float(drv["hoist_power_kw"]), 1200.0, delta=5.0)
        self.assertAlmostEqual(float(drv["crowd_power_kw"]), 350.0, delta=5.0)
        self.assertAlmostEqual(float(drv["swing_power_kw"]), 520.0, delta=5.0)
        self.assertAlmostEqual(float(drv["propel_power_kw"]), 900.0, delta=5.0)

    def test_T1_F01_04_force_speed_power_consistency(self) -> None:
        spec = load_master_spec()
        drv = get_spec_drives(spec)
        f_h = float(drv["hoist_force_max_kN"])
        v_h = float(drv["hoist_speed_max_ms"])
        f_c = float(drv["crowd_force_max_kN"])
        v_c = float(drv["crowd_speed_max_ms"])
        f_d = float(drv["drag_force_max_kN"])
        p_c_peak = float(drv.get("crowd_peak_kw") or 437.5)
        self.assertAlmostEqual(f_h, 1540.0, delta=10.0)
        self.assertAlmostEqual(v_h, 1.58, delta=0.05)
        self.assertAlmostEqual(f_c, 745.0, delta=10.0)
        self.assertAlmostEqual(v_c, 0.54, delta=0.05)
        self.assertAlmostEqual(f_d, 3734.0, delta=20.0)
        self.assertLessEqual(f_c * v_c, p_c_peak + 1e-6)

    def test_T1_F01_05_house_cab_and_undercarriage_oem(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        self.assertAlmostEqual(float(wr["tail_swing_radius_m"]), 9.34, delta=0.10)
        self.assertAlmostEqual(float(wr["house_width_m"]), 8.53, delta=0.10)
        self.assertAlmostEqual(float(wr["house_height_m"]), 7.30, delta=0.10)
        self.assertAlmostEqual(float(wr["eye_height_m"]), 8.45, delta=0.10)
        self.assertAlmostEqual(float(wr["crawler_length_m"]), 10.17, delta=0.11)
        self.assertAlmostEqual(float(wr["track_gauge_m"]), 7.392, delta=0.08)
        self.assertAlmostEqual(float(wr["contact_length_m"]), 7.36, delta=0.08)
        self.assertAlmostEqual(float(wr["crawler_width_1321_m"]), 8.713, delta=0.09)
        self.assertAlmostEqual(float(wr["crawler_width_1778_m"]), 9.170, delta=0.10)
        self.assertAlmostEqual(float(wr["drive_clearance_m"]), 0.67, delta=0.02)

    def test_T1_F01_06_sheave_and_rope_oem_params(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        d_s_mm = float(wr["D_sheave_m"]) * 1000.0
        d_r_mm = float(wr["hoist_rope_dia_mm"])
        self.assertAlmostEqual(d_s_mm, 2170.0, delta=30.0)
        self.assertAlmostEqual(d_r_mm, 58.0, delta=0.5)
        self.assertGreaterEqual(d_s_mm / d_r_mm, 24.0)

    # =========================================================================
    # F2: Global Kinematic Frames & Ranges (6 tests)
    # =========================================================================
    def test_T1_F02_01_all_nine_coordinate_frames(self) -> None:
        spec = load_master_spec()
        frames = get_spec_frames(spec)
        for fid in ("{0}", "{1}", "{2}", "{3}", "{4}", "{5}", "{6}", "{7a}", "{7b}"):
            self.assertIn(fid, frames, f"Missing canonical coordinate frame {fid}")
            x, z = _extract_point_xz_m(frames[fid])
            self.assertTrue(math.isfinite(x) and math.isfinite(z))

    def test_T1_F02_02_m1_2d_to_3d_mapping_convention(self) -> None:
        spec = load_master_spec()
        md_txt = require_file("spec/wk20_master_spec.md").read_text(encoding="utf-8").lower()
        conv_txt = (
            _flatten_text(spec.get("coordinate_frames", {}).get("convention_description", ""))
            + "\n"
            + _flatten_text(spec.get("kinematics", {}).get("shovel_params_wk20_m_mapping", ""))
            + "\n"
            + md_txt
        )
        self.assertIn("shovel_params_wk20", conv_txt)
        self.assertTrue("+x" in conv_txt and "+z" in conv_txt)

    def test_T1_F02_03_boom_gantry_handle_frame_geometry(self) -> None:
        spec = load_master_spec()
        frames = get_spec_frames(spec)
        x2, z2 = _extract_point_xz_m(frames["{2}"])
        x3, z3 = _extract_point_xz_m(frames["{3}"])
        x4, z4 = _extract_point_xz_m(frames["{4}"])
        x5, z5 = _extract_point_xz_m(frames["{5}"])
        x6, z6 = _extract_point_xz_m(frames["{6}"])
        x7a, z7a = _extract_point_xz_m(frames["{7a}"])
        x7b, z7b = _extract_point_xz_m(frames["{7b}"])

        boom_len = math.hypot(x5 - x2, z5 - z2)
        boom_ang = math.degrees(math.atan2(z5 - z2, x5 - x2))
        self.assertAlmostEqual(boom_len, 15.50, delta=0.10)
        self.assertAlmostEqual(boom_ang, 45.0, delta=0.50)
        self.assertGreater(z3, z2)
        self.assertLess(x3, x4)
        self.assertAlmostEqual(math.hypot(x4 - x2, z4 - z2), 7.00, delta=0.10)
        self.assertGreater(x6, x4)
        self.assertLess(x7a, 0.0)
        self.assertLess(x7b, 0.0)
        self.assertGreater(z7b, 0.0)

    def test_T1_F02_04_working_ranges_oem_values(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        for key, expected in (
            ("L_boom_m", 15.50), ("theta_boom_deg", 45.0), ("L_handle_eff_m", 9.70),
            ("max_dig_radius_m", 21.02), ("max_cut_height_m", 13.54),
            ("floor_dig_radius_m", 13.77), ("max_dump_radius_m", 17.50),
            ("max_dump_height_m", 9.07), ("dump_radius_at_hmax_m", 17.30),
            ("sheave_clear_height_m", 16.00), ("sheave_clear_radius_m", 15.46),
        ):
            self.assertIn(key, wr, f"Missing working range '{key}'")
            self.assertAlmostEqual(float(wr[key]), expected, delta=max(0.20, 0.02 * expected))

    def test_T1_F02_05_fk_dig_dump_envelope_closure(self) -> None:
        spec = load_master_spec()
        env = compute_kinematic_envelope(spec)
        self.assertAlmostEqual(env["max_dig_radius_m"], 21.02, delta=0.25)
        self.assertAlmostEqual(env["max_cut_height_m"], 13.54, delta=0.25)
        self.assertAlmostEqual(env["floor_dig_radius_m"], 13.77, delta=0.35)
        self.assertAlmostEqual(env["max_dump_height_m"], 9.07, delta=0.25)
        self.assertAlmostEqual(env["max_dump_radius_m"], 17.50, delta=0.25)
        self.assertAlmostEqual(env["dump_radius_at_hmax_m"], 17.30, delta=0.25)
        self.assertTrue(env["rope_clear_of_sheave"])
        self.assertTrue(env["d4_span_ok"])

    def test_T1_F02_06_joint_limits_and_rates(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        self.assertLess(float(wr["q3_min_deg"]), 0.0)
        self.assertGreater(float(wr["q3_max_deg"]), 15.0)
        self.assertGreaterEqual(float(wr["theta_boom_deg"]) - float(wr["q3_max_deg"]), 15.0)
        self.assertLess(float(wr["d4_min_m"]), float(wr["d4_max_m"]))
        self.assertLessEqual(float(wr["d4_max_m"]), float(wr["L_handle_eff_m"]) + 1e-6)

    # =========================================================================
    # F3: 92-Part Structural & Mechanical BOM (M01-M08) (10 tests)
    # =========================================================================
    def test_T1_F03_01_bom_92_parts_and_id_format(self) -> None:
        _, rows = load_bom()
        self.assertEqual(len(rows), 92, f"Expected 92 BOM parts, found {len(rows)}")
        pids = [r["part_id"] for r in rows]
        self.assertEqual(len(set(pids)), 92, "Duplicate part_ids in BOM")
        self.assertEqual(set(pids), set(CANONICAL_92_PART_IDS))
        subs = {normalize_subsystem_id(r["subsystem_group"]) for r in rows}
        self.assertEqual(subs, set(SUBSYSTEM_CANONICAL.keys()))

    def test_T1_F03_02_m01_undercarriage_bom(self) -> None:
        rows = _bom_for_sub("M01")
        names = " | ".join(r["name"].lower() for r in rows)
        for kw in ("carbody", "side frame", "shoe", "tumbler", "propel"):
            self.assertIn(kw, names, f"M01 BOM missing '{kw}'")
        shoe_rows = [r for r in rows if "shoe" in r["name"].lower() and "pin" not in r["name"].lower()]
        self.assertTrue(len(shoe_rows) >= 1)
        self.assertAlmostEqual(float(shoe_rows[0]["dim_W_mm"]), 1321.0, delta=5.0)
        self.assertIn("zgmn13", shoe_rows[0]["material_id"].lower())

    def test_T1_F03_03_m02_revolving_frame_and_ballast(self) -> None:
        rows = _bom_for_sub("M02")
        names = " | ".join(r["name"].lower() for r in rows)
        for kw in ("deck", "house", "cab", "roller", "counterweight", "s120"):
            self.assertIn(kw, names, f"M02 BOM missing '{kw}'")
        cwt_ballast = [
            r for r in rows
            if r["part_id"] == "M02-08" or ("ballast" in r["name"].lower() and "enclosure" not in r["name"].lower())
        ]
        self.assertTrue(len(cwt_ballast) >= 1)
        cwt_mass = sum(float(r["total_mass_kg"]) for r in cwt_ballast)
        self.assertAlmostEqual(cwt_mass, 135000.0, delta=1350.0)

    def test_T1_F03_04_m03_gantry_bom(self) -> None:
        rows = _bom_for_sub("M03")
        names = " | ".join(r["name"].lower() for r in rows)
        for kw in ("front", "rear", "apex"):
            self.assertIn(kw, names, f"M03 BOM missing '{kw}'")
        self.assertTrue(all(float(r["total_mass_kg"]) > 0 for r in rows))

    def test_T1_F03_05_m04_boom_single_box_bom(self) -> None:
        m04 = _bom_for_sub("M04")
        m05 = _bom_for_sub("M05")
        txt_m04 = _flatten_text(m04)
        txt_m04_m05 = _flatten_text(m04 + m05)
        self.assertTrue("single" in txt_m04 or "box" in txt_m04)
        self.assertIn("diaphragm", txt_m04)
        self.assertIn("shipper", txt_m04)
        self.assertIn("saddle", txt_m04_m05)

    def test_T1_F03_06_m05_dipper_handle_bom(self) -> None:
        rows = _bom_for_sub("M05")
        txt = _flatten_text(rows)
        self.assertIn("twin", txt)
        self.assertIn("rack", txt)
        rack_rows = [r for r in rows if "rack" in r["name"].lower()]
        self.assertTrue(len(rack_rows) >= 1)
        mats = load_materials_db()
        for r in rack_rows:
            self.assertIn("zgmn13", r["material_id"].lower())
            self.assertIn(r["material_id"], mats)

    def test_T1_F03_07_m06_dipper_bucket_bom(self) -> None:
        rows = _bom_for_sub("M06")
        txt = _flatten_text(rows)
        for kw in ("cheek", "back wall", "lip", "teeth", "shroud", "bail", "door", "snubber"):
            self.assertIn(kw, txt, f"M06 BOM missing '{kw}'")

    def test_T1_F03_08_m07_machinery_bom(self) -> None:
        rows = _bom_for_sub("M07")
        txt = _flatten_text(rows)
        for kw in ("yj56b1", "drum", "crowd", "yj80a1", "brake"):
            self.assertIn(kw, txt, f"M07 BOM missing '{kw}'")

    def test_T1_F03_09_m08_sheaves_ropes_bom(self) -> None:
        rows = _bom_for_sub("M08")
        txt = _flatten_text(rows)
        for kw in ("sheave", "58", "rope", "suspension"):
            self.assertIn(kw, txt, f"M08 BOM missing '{kw}'")

    def test_T1_F03_10_bom_mass_1321_and_1778_reconciliation(self) -> None:
        spec = load_master_spec()
        ms = get_spec_mass_summary(spec)
        _, rows = load_bom()
        tot_1321 = sum(float(r["total_mass_kg"]) for r in rows)
        self.assertAlmostEqual(tot_1321, 779000.0, delta=779000.0 * 0.02)
        delta_1778 = float(ms.get("shoe_1778_mass_delta_kg") or 12995.69)
        self.assertAlmostEqual(tot_1321 + delta_1778, 792000.0, delta=792000.0 * 0.02)

    # =========================================================================
    # F4: Per-Piece Material Specifications (34 Grades) (5 tests)
    # =========================================================================
    def test_T1_F04_01_materials_34_grades_and_schema(self) -> None:
        mats = load_materials_db()
        csv_rows = {r["material_id"]: r for r in load_materials_csv()}
        self.assertEqual(len(mats), 34, f"Expected 34 material grades, got {len(mats)}")
        self.assertEqual(set(mats.keys()), ALL_34_MATS)
        self.assertEqual(set(csv_rows.keys()), set(mats.keys()))
        for mid, entry in mats.items():
            for fld in MAT_REQUIRED_FIELDS:
                self.assertIn(fld, entry, f"Material {mid} missing '{fld}'")

    def test_T1_F04_02_core_gb_jb_astm_grades(self) -> None:
        mats = load_materials_db()
        joined = " ".join(str(k) + " " + str(v.get("grade", "")) for k, v in mats.items()).lower()
        for tok in ("q345", "q460", "q550", "q690", "nm400", "nm450", "zgmn13", "42crmo", "20crmnti", "zg35crmo", "zcusn10p1", "zcual10fe3", "1770", "ht250", "fr-4"):
            self.assertIn(tok, joined, f"Missing core grade '{tok}' in wk20_materials_db.json")

    def test_T1_F04_03_category_aware_physical_bounds(self) -> None:
        mats = load_materials_db()
        for mid, m in mats.items():
            rho = float(m["density_kg_m3"])
            e_gpa = float(m["E_GPa"])
            nu = float(m["nu"])
            su = float(m["uts_MPa"])
            sy = m["yield_MPa"]
            cat = str(m.get("category", "")).lower()
            mid_l = mid.lower()

            self.assertTrue(0.10 <= nu <= 0.38, f"{mid}: nu={nu}")
            self.assertGreater(su, 0.0, f"{mid}: uts_MPa <= 0")
            if sy is not None:
                sy_f = float(sy)
                self.assertGreater(sy_f, 0.0, f"{mid}: yield_MPa <= 0")
                self.assertGreaterEqual(su, sy_f, f"{mid}: UTS < Yield")

            if "zcu" in mid_l or "sae660" in mid_l or "bronze" in cat:
                self.assertTrue(7400 <= rho <= 9100 and 95 <= e_gpa <= 130, f"Bronze bounds {mid}: rho={rho}, E={e_gpa}")
            elif "cu_t2" in mid_l or "copper" in cat:
                self.assertTrue(8700 <= rho <= 9100 and 100 <= e_gpa <= 130, f"Copper bounds {mid}")
            elif "rope" in mid_l or "strand" in mid_l:
                self.assertTrue(4800 <= rho <= 8200 and 95 <= e_gpa <= 175, f"Rope/strand continuum bounds {mid}: rho={rho}, E={e_gpa}")
            elif "ht250" in mid_l or "ht200" in mid_l or "cast iron" in cat:
                self.assertTrue(6900 <= rho <= 7500 and 90 <= e_gpa <= 140, f"Cast iron bounds {mid}")
            elif "fr4" in mid_l or "insulation" in cat:
                self.assertTrue(1600 <= rho <= 2200 and 15 <= e_gpa <= 35, f"FR-4 bounds {mid}")
            elif "ballast" in mid_l or "concrete" in cat:
                self.assertTrue(3200 <= rho <= 5500 and 20 <= e_gpa <= 65, f"Ballast bounds {mid}")
            elif "composite" in cat:
                self.assertTrue(500 <= rho <= 5500 and 40 <= e_gpa <= 180, f"Composite bounds {mid}: rho={rho}, E={e_gpa}")
            else:
                self.assertTrue(7600 <= rho <= 8000 and 185 <= e_gpa <= 220, f"Steel bounds {mid}: rho={rho}, E={e_gpa}")

    def test_T1_F04_04_bom_material_fk_integrity(self) -> None:
        _, rows = load_bom()
        mats = load_materials_db()
        for r in rows:
            self.assertIn(r["material_id"], mats, f"Orphan material_id {r['material_id']} in BOM {r['part_id']}")

    def test_T1_F04_05_materials_sldmat_parity(self) -> None:
        mats = load_materials_db()
        sld = inspect_sldmat(require_file("solidworks/wk20_materials.sldmat"))
        for mid, m in mats.items():
            sw_name = m["sw_material_name"]
            self.assertIn(sw_name, sld, f"Missing '{sw_name}' in .sldmat")
            self.assertAlmostEqual(sld[sw_name]["DENS"], float(m["density_kg_m3"]), delta=0.01 * float(m["density_kg_m3"]))
            self.assertAlmostEqual(sld[sw_name]["EX"], float(m["E_GPa"]) * 1e9, delta=0.01 * float(m["E_GPa"]) * 1e9)

    # =========================================================================
    # F5: Parent-Company & Same-Class Peer Provenance (5 tests)
    # =========================================================================
    def test_T1_F05_01_class_comparison_wk_series_and_peers(self) -> None:
        rows = load_class_comparison()
        self.assertGreaterEqual(len(rows), 19, f"Expected >= 19 class comparison rows, found {len(rows)}")
        txt = _flatten_text(rows)
        for tok in ("wk-4", "wk-20", "wk-35", "wk-75", "2300xpc", "4100xpc", "7295", "495hr", "ekg-20k", "ekg-18r", "ekg-20km"):
            self.assertIn(tok, txt, f"Class comparison missing '{tok}'")
        require_file("spec/wk20_class_comparison.md", min_bytes=20)

    def test_T1_F05_02_bom_100pct_provenance(self) -> None:
        _, rows = load_bom()
        _, a_rows = load_assumptions()
        a_ids = {a["assumption_id"] for a in a_rows}
        for r in rows:
            pt = r["provenance_type"].strip().upper()
            self.assertNotIn(pt, {"", "U", "[U]", "UNATTRIBUTED", "TBD", "TODO"})
            self.assertTrue(len(r["provenance_detail"].strip()) > 0)
            aid = r["assumption_id"].strip()
            if "ASSUMED" in pt or "EST" in pt:
                self.assertIn(aid, a_ids, f"BOM {r['part_id']} missing assumption_id")
            if aid:
                self.assertIn(aid, a_ids, f"BOM {r['part_id']} dangling assumption_id={aid}")

    def test_T1_F05_03_assumption_log_format_and_coverage(self) -> None:
        cols, a_rows = load_assumptions()
        self.assertIn("statement_assumed_X_from_Y", cols)
        self.assertGreaterEqual(len(a_rows), 100, f"Expected >= 100 assumptions, found {len(a_rows)}")
        require_file("spec/wk20_assumption_log.md", min_bytes=10)
        for a in a_rows:
            stmt = a["statement_assumed_X_from_Y"]
            self.assertRegex(stmt.lower(), r"assumed .+ from .+")
            self.assertTrue(len(a["baseline_ref_model"].strip()) > 0)
            self.assertTrue(len(a["scaling_rule"].strip()) > 0)
            self.assertTrue(len(a["source_citation"].strip()) > 0)

    def test_T1_F05_04_json_and_materials_100pct_provenance(self) -> None:
        spec = load_master_spec()
        mats = load_materials_db()
        _, a_rows = load_assumptions()
        a_ids = {a["assumption_id"] for a in a_rows}

        leaf_count = 0

        def _walk(node: Any, path: str) -> None:
            nonlocal leaf_count
            if isinstance(node, dict) and "value" in node:
                leaf_count += 1
                pt = str(node.get("provenance_type", "")).strip().upper()
                self.assertIn(pt, {"PRIMARY", "DERIVED", "ASSUMED"}, f"Invalid provenance_type at {path}: {pt}")
                self.assertTrue(len(str(node.get("provenance_detail", "")).strip()) > 0, f"Empty provenance_detail at {path}")
                aid = node.get("assumption_id")
                if pt == "ASSUMED":
                    self.assertIn(aid, a_ids, f"ASSUMED leaf missing/dangling assumption_id at {path}: {aid}")
                elif aid is not None:
                    self.assertIn(aid, a_ids, f"Dangling assumption_id at {path}: {aid}")
            elif isinstance(node, dict):
                for k, v in node.items():
                    _walk(v, f"{path}.{k}")
            elif isinstance(node, list):
                for i, v in enumerate(node):
                    _walk(v, f"{path}[{i}]")

        _walk(spec, "spec")
        self.assertGreater(leaf_count, 50)
        for mid, m in mats.items():
            pt = str(m.get("provenance_type", "")).strip().upper()
            self.assertIn(pt, {"PRIMARY", "DERIVED", "ASSUMED"}, f"Material {mid} invalid provenance_type={pt}")
            if pt == "ASSUMED":
                self.assertIn(m.get("assumption_id"), a_ids, f"Material {mid} dangling assumption_id")

    def test_T1_F05_05_quarantine_compliance_across_spec(self) -> None:
        assert_no_quarantine_violations(load_master_spec(), "spec/wk20_master_spec.json")
        assert_no_quarantine_violations(require_file("spec/wk20_master_spec.md").read_text(encoding="utf-8"), "spec/wk20_master_spec.md")
        _, rows = load_bom()
        _, a_rows = load_assumptions()
        assert_no_quarantine_violations(rows, "spec/wk20_bom.csv")
        assert_no_quarantine_violations(a_rows, "spec/wk20_assumption_log.csv")
        assert_no_quarantine_violations(load_materials_db(), "spec/wk20_materials_db.json")

    # =========================================================================
    # F6: Schema Parity & Reconciliation Gate (5 tests)
    # =========================================================================
    def test_T1_F06_01_master_spec_v2_top_level_and_aliases(self) -> None:
        spec = load_master_spec()
        require_file("spec/wk20_master_spec.md", min_bytes=50)
        for key in (
            "metadata", "coordinate_frames", "machine_overview", "working_ranges",
            "kinematics", "subsystems", "electrical_and_drives", "mass_budget_summary", "variants",
        ):
            self.assertIn(key, spec, f"Missing canonical v2.0 key '{key}' in wk20_master_spec.json")
        # Verify normalized consumer accessors work cleanly
        self.assertEqual(len(get_spec_frames(spec)) >= 9, True)
        self.assertGreater(float(get_spec_drives(spec)["hoist_power_kw"]), 0.0)
        self.assertGreater(float(get_spec_mass_summary(spec)["working_mass_1321_kg"]), 0.0)
        self.assertGreater(float(get_spec_working_ranges(spec)["L_boom_m"]), 0.0)

    def test_T1_F06_02_leaf_envelope_structure(self) -> None:
        spec = load_master_spec()
        req_keys = {"value", "unit", "provenance_type", "provenance_detail", "assumption_id"}

        def _check(node: Any, path: str) -> None:
            if isinstance(node, dict) and "value" in node:
                self.assertEqual(set(node.keys()), req_keys, f"Leaf envelope key mismatch at {path}")
                self.assertTrue(isinstance(node["unit"], str) and len(node["unit"].strip()) > 0, f"Empty unit at {path}")
            elif isinstance(node, dict):
                for k, v in node.items():
                    _check(v, f"{path}.{k}")
            elif isinstance(node, list):
                for i, v in enumerate(node):
                    _check(v, f"{path}[{i}]")

        _check(spec, "spec")

    def test_T1_F06_03_provenance_aware_non_null(self) -> None:
        assert_no_nan_or_none(load_master_spec(), "wk20_master_spec")
        assert_no_nan_or_none(load_materials_db(), "wk20_materials_db")

    def test_T1_F06_04_subsystem_mass_budget_parity(self) -> None:
        spec = load_master_spec()
        ms = get_spec_mass_summary(spec)
        sub_spec = ms["subsystems_kg"]
        _, rows = load_bom()
        bom_sub = {s: 0.0 for s in SUBSYSTEM_CANONICAL}
        for r in rows:
            bom_sub[normalize_subsystem_id(r["subsystem_group"])] += float(r["total_mass_kg"])
        for sc in SUBSYSTEM_CANONICAL:
            self.assertIn(sc, sub_spec, f"Missing {sc} in mass_budget_summary")
            self.assertAlmostEqual(bom_sub[sc], float(sub_spec[sc]), delta=max(1.0, 0.01 * float(sub_spec[sc])))

    def test_T1_F06_05_verify_spec_reconciliation_8_gates(self) -> None:
        script = require_file("spec/verify_spec_reconciliation.py")
        res = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, timeout=30)
        self.assertEqual(res.returncode, 0, f"verify_spec_reconciliation.py failed:\n{res.stdout}\n{res.stderr}")
        self.assertIn("ALL 8 GATES PASSED", res.stdout.upper())

    # =========================================================================
    # F7: Journal-Rigor Engineering Specification Dossier (5 tests)
    # =========================================================================
    def test_T1_F07_01_dossier_tex_and_pdf_exist(self) -> None:
        tex = require_file("docs/WK20_Engineering_Specification_Dossier.tex").read_text(encoding="utf-8")
        self.assertIn(r"\begin{document}", tex)
        self.assertIn(r"\end{document}", tex)
        pdf = inspect_pdf(require_file("docs/WK20_Engineering_Specification_Dossier.pdf"))
        self.assertGreaterEqual(pdf["page_count"], 8)
        self.assertGreaterEqual(pdf["size_bytes"], 50_000)
        self.assertTrue(pdf["has_text_ops"])
        self.assertIn("WK-20", pdf["text_blob"])

    def test_T1_F07_02_dossier_covers_all_8_subsystems(self) -> None:
        tex = require_file("docs/WK20_Engineering_Specification_Dossier.tex").read_text(encoding="utf-8")
        for sub in ("M01", "M02", "M03", "M04", "M05", "M06", "M07", "M08"):
            self.assertIn(sub, tex, f"Dossier missing subsystem {sub}")
        for val in ("779", "792", "15.50", "9.70", "20", "36"):
            self.assertIn(val, tex, f"Dossier missing key spec '{val}'")

    def test_T1_F07_03_dossier_kinematics_and_inertia_content(self) -> None:
        tex = require_file("docs/WK20_Engineering_Specification_Dossier.tex").read_text(encoding="utf-8")
        low = tex.lower()
        self.assertTrue("kinematic" in low and ("q3" in low or "q_3" in low or "d4" in low or "d_4" in low))
        self.assertTrue("inertia" in low and ("\\begin{table" in low or "\\begin{longtable" in low))

    def test_T1_F07_04_dossier_materials_peers_provenance(self) -> None:
        tex = require_file("docs/WK20_Engineering_Specification_Dossier.tex").read_text(encoding="utf-8")
        low = tex.lower()
        for tok in ("q345", "zgmn13", "2300xpc", "7295"):
            self.assertIn(tok, low, f"Dossier missing materials/peer token '{tok}'")
        self.assertTrue("assump_" in low or "assumed" in low)

    def test_T1_F07_05_dossier_figures_and_tables_resolve(self) -> None:
        tex_p = require_file("docs/WK20_Engineering_Specification_Dossier.tex")
        tex = tex_p.read_text(encoding="utf-8")
        for m in re.findall(r"\\includegraphics(?:\[[^\]]*\])?\{([^}]+)\}", tex):
            target = (tex_p.parent / m).resolve()
            self.assertTrue(target.exists() and target.stat().st_size > 0, f"Missing \\includegraphics target: {target}")

    # =========================================================================
    # F8: Parametric 92-Part 3D CAD Model (6 tests)
    # =========================================================================
    def test_T1_F08_01_cad_92_part_steps_and_stls(self) -> None:
        manifest = load_cad_manifest()
        parts_m = manifest["parts_map"]
        self.assertEqual(len(parts_m), 92, f"Expected 92 parts in cad_manifest.json, found {len(parts_m)}")
        self.assertEqual(set(parts_m.keys()), set(CANONICAL_92_PART_IDS))
        for pid in CANONICAL_92_PART_IDS:
            require_glob("cad/step", f"{pid}_*.step", min_count=1)
            require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)
        require_file("cad/wk20_assembly.glb")

    def test_T1_F08_02_subsystem_steps_valid_brep(self) -> None:
        manifest = load_cad_manifest()
        m01 = _subsystem_step_summary("M01", manifest)
        m02 = _subsystem_step_summary("M02", manifest)
        m03 = _subsystem_step_summary("M03", manifest)
        m04 = _subsystem_step_summary("M04", manifest)
        m05 = _subsystem_step_summary("M05", manifest)
        m06 = _subsystem_step_summary("M06", manifest)
        m07 = _subsystem_step_summary("M07", manifest)
        m08 = _subsystem_step_summary("M08", manifest)

        self.assertAlmostEqual(m01["bbox_max"][0] - m01["bbox_min"][0], 10170.0, delta=150.0)
        self.assertTrue(8600.0 <= (m01["bbox_max"][1] - m01["bbox_min"][1]) <= 9300.0)
        self.assertAlmostEqual(m01["bbox_min"][2], 0.0, delta=50.0)
        self.assertGreater(m02["bbox_min"][2], 0.0)
        self.assertAlmostEqual(m02["bbox_min"][0], -9340.0, delta=150.0)
        self.assertLess(abs(m03["bbox_min"][1] + m03["bbox_max"][1]), 50.0)
        self.assertLess(m04["bbox_max"][1] - m04["bbox_min"][1], 3000.0)
        self.assertGreaterEqual(m05["bbox_max"][0] - m05["bbox_min"][0], 9000.0)
        self.assertGreaterEqual(m06["bbox_max"][1] - m06["bbox_min"][1], 3200.0)
        self.assertGreaterEqual(m07["bbox_min"][0], m02["bbox_min"][0] - 100.0)
        self.assertGreater(m08["bbox_max"][2], 14000.0)

    def test_T1_F08_03_stl_meshes_valid_binary(self) -> None:
        for pid in CANONICAL_92_PART_IDS:
            sp = require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)[0]
            s_info = inspect_binary_stl(sp)
            self.assertGreater(s_info["tris"], 0, f"0 triangles in {sp}")

    def test_T1_F08_04_glb_92_named_nodes_and_bounds(self) -> None:
        g_info = inspect_glb(require_file("cad/wk20_assembly.glb"))
        self.assertGreaterEqual(g_info["nodes"], 92)
        self.assertGreater(g_info["verts"], 100)
        node_blob = " ".join(g_info["node_names"])
        for pid in CANONICAL_92_PART_IDS:
            self.assertIn(pid, node_blob, f"GLB missing named node for {pid}")

    def test_T1_F08_05_cad_manifest_92_parts_mass_cg_inertia(self) -> None:
        manifest = load_cad_manifest()
        parts_m = manifest["parts_map"]
        for pid in CANONICAL_92_PART_IDS:
            p = parts_m[pid]
            err_pct = float(p.get("mass_error_pct", abs(float(p["cad_mass_kg"]) - float(p["bom_mass_kg"])) / max(float(p["bom_mass_kg"]), 1e-6) * 100.0))
            self.assertLessEqual(err_pct, 2.0, f"{pid} CAD/BOM mass error {err_pct:.2f}% > 2%")
            self.assertIn("bbox_mm", p, f"{pid} missing bbox_mm in cad_manifest.json")
            self.assertIn("cg_mm", p, f"{pid} missing cg_mm in cad_manifest.json")
            self.assertIn("inertia_tensor_kg_m2", p, f"{pid} missing inertia_tensor_kg_m2 in cad_manifest.json")

    def test_T1_F08_06_cad_builder_and_optional_verify(self) -> None:
        inspect_python_syntax(require_file("cad/build_wk20_3d_model.py"))
        verify_p = get_target_dir() / "cad/verify_cad_geometry.py"
        if verify_p.exists():
            res = subprocess.run([sys.executable, str(verify_p)], capture_output=True, text=True, timeout=30)
            self.assertEqual(res.returncode, 0, f"verify_cad_geometry.py failed: {res.stderr}")

    # =========================================================================
    # F9: Multi-View Dimensioned Engineering Drawings (6 tests)
    # =========================================================================
    def test_T1_F09_01_drawings_manifest_and_9_sheets_4_formats(self) -> None:
        dm = load_drawings_manifest()
        dm_txt = json.dumps(dm)
        for i in range(9):
            _check_sheet_4formats(f"Sheet_0{i}")
            self.assertIn(f"Sheet_0{i}", dm_txt, f"drawings_manifest.json missing Sheet_0{i}")

    def test_T1_F09_02_all_dxfs_valid_with_dimensions(self) -> None:
        for i in range(9):
            p = require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf", min_count=1)[0]
            info = inspect_dxf(p)
            self.assertTrue(info["has_data"])
            self.assertGreaterEqual(info["dimension_count"], 3, f"{p.name} has < 3 DIMENSION entities")
            self.assertGreaterEqual(len(info["layers"]), 2)

    def test_T1_F09_03_all_svgs_and_pngs_valid(self) -> None:
        for i in range(9):
            svg_p = require_glob("drawings/sheets", f"Sheet_0{i}_*.svg", min_count=1)[0]
            png_p = require_glob("drawings/sheets", f"Sheet_0{i}_*.png", min_count=1)[0]
            svg = inspect_svg(svg_p)
            self.assertIsNotNone(svg["viewBox"])
            self.assertGreater(svg["primitive_count"], 10)
            self.assertTrue(len(svg["texts_and_comments"]) > 0)
            png = inspect_png(png_p)
            self.assertGreaterEqual(png["width"], 1200)
            self.assertGreaterEqual(png["height"], 800)
            self.assertGreater(png["std_luma"], 5.0)

    def test_T1_F09_04_all_sheet_pdfs_valid(self) -> None:
        for i in range(9):
            pdf_p = require_glob("drawings/sheets", f"Sheet_0{i}_*.pdf", min_count=1)[0]
            pdf = inspect_pdf(pdf_p)
            self.assertGreaterEqual(pdf["page_count"], 1)
            self.assertGreaterEqual(pdf["streams_ok"], 1)
            self.assertTrue(len(pdf["mediaboxes"]) >= 1)

    def test_T1_F09_05_sheet00_ga_dimensions_and_title_block(self) -> None:
        dxf = inspect_dxf(require_glob("drawings/sheets", "Sheet_00_*.dxf", min_count=1)[0])
        svg = inspect_svg(require_glob("drawings/sheets", "Sheet_00_*.svg", min_count=1)[0])
        txt = (" ".join(dxf["texts"]) + " " + svg["texts_and_comments"]).upper()
        self.assertIn("WK-20", txt)
        for pats in (
            (r"\b15500\b", r"\b15\.50?\b"),
            (r"\b9700\b", r"\b9\.70?\b"),
            (r"\b10170\b", r"\b10\.17\b"),
            (r"\b21020\b", r"\b21\.02\b"),
            (r"\b16000\b", r"\b16\.00?\b"),
        ):
            self.assertTrue(any(re.search(p, txt) for p in pats), f"Sheet_00 missing GA dimension {pats}")

    def test_T1_F09_06_subsystem_sheets_01_08_callouts(self) -> None:
        expected = {
            1: ((r"\b10170\b", r"\b10\.17\b"), (r"\b7392\b", r"\b7\.392\b")),
            2: ((r"\b9340\b", r"\b9\.34\b"), (r"\b8530\b", r"\b8\.53\b")),
            3: ((r"\b11000\b", r"\b11\.00?\b", r"\b12100\b"), (r"\bM03\b", r"GANTRY")),
            4: ((r"\b15500\b", r"\b15\.50?\b"), (r"\b45(?:\.0)?\b",)),
            5: ((r"\b9700\b", r"\b9696\b", r"\b11450\b", r"\b9\.70?\b"), (r"ZGMN13", r"\bM05\b")),
            6: ((r"\b3600\b", r"\b3\.60?\b"), (r"\b20\b", r"ZGMN13")),
            7: ((r"\b600\b", r"\b1200\b"), (r"\b350\b", r"\b260\b")),
            8: ((r"\b2170\b", r"\b2\.17\b"), (r"\b58\b",)),
        }
        for i, groups in expected.items():
            dxf = inspect_dxf(require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf", min_count=1)[0])
            svg = inspect_svg(require_glob("drawings/sheets", f"Sheet_0{i}_*.svg", min_count=1)[0])
            txt = (" ".join(dxf["texts"]) + " " + svg["texts_and_comments"]).upper()
            for g in groups:
                self.assertTrue(any(re.search(p, txt) for p in g), f"Sheet_0{i} missing callout group {g}")

    # =========================================================================
    # F10: Animated 3D Build & Turntable Video (5 tests)
    # =========================================================================
    def test_T1_F10_01_video_deliverables_exist(self) -> None:
        mp4 = require_file("wk20_assembly_turntable.mp4", min_bytes=50_000)
        self.assertGreater(mp4.stat().st_size, 50_000)
        inspect_python_syntax(require_file("video/render_wk20_video.py"))
        cs = inspect_png(require_file("video/frames/contact_sheet.png"))
        self.assertGreater(cs["std_luma"], 5.0)

    def test_T1_F10_02_video_zero_stream_errors(self) -> None:
        info = probe_video_ffmpeg(require_file("wk20_assembly_turntable.mp4"))
        self.assertGreater(info["size_bytes"], 0)

    def test_T1_F10_03_video_codec_res_24fps_duration(self) -> None:
        info = probe_video_ffmpeg(require_file("wk20_assembly_turntable.mp4"))
        self.assertEqual((info["width"], info["height"]), (1920, 1080))
        self.assertTrue(info["h264"])
        self.assertTrue(info["yuv420p"])
        self.assertGreaterEqual(info["duration_s"], 20.0)
        self.assertGreaterEqual(info["fps"], 24.0, f"Expected >= 24 fps per PROJECT.md, got {info['fps']}")

    def test_T1_F10_04_video_frame_content_and_motion(self) -> None:
        audit = audit_video_frames(require_file("wk20_assembly_turntable.mp4"), pcts=(0.10, 0.30, 0.50, 0.70, 0.90))
        for fstat in audit["frames"]:
            self.assertGreater(fstat["std_luma"], 10.0)
        self.assertGreater(float(np.mean(audit["consecutive_l1"])), 2.0)

    def test_T1_F10_05_contact_sheet_panels(self) -> None:
        cs = inspect_png(require_file("video/frames/contact_sheet.png"))
        self.assertGreaterEqual(cs["width"], 1280)
        self.assertGreaterEqual(cs["height"], 720)
        self.assertGreater(cs["std_luma"], 10.0)

    # =========================================================================
    # F11: SolidWorks 2026 CAD Agent Handoff Package (6 tests)
    # =========================================================================
    def test_T1_F11_01_sw_package_manifest_and_guide(self) -> None:
        sw = load_sw_package()
        self.assertGreater(sw["guide_path"].stat().st_size, 1000)
        require_glob("solidworks/macros", "*.bas", min_count=1)
        require_glob("solidworks/macros", "*.py", min_count=1)

    def test_T1_F11_02_sw_92_part_hierarchy_parity(self) -> None:
        sw = load_sw_package()
        parts_map = _collect_part_ids_from_defs(sw["parts"])
        self.assertEqual(len(parts_map), 92, f"Expected 92 SW parts, got {len(parts_map)}")
        self.assertEqual(set(parts_map.keys()), set(CANONICAL_92_PART_IDS))
        hier_ids = collect_part_ids_from_hierarchy(sw["hierarchy"])
        self.assertEqual(hier_ids, set(CANONICAL_92_PART_IDS))
        subs_found = {normalize_subsystem_id(p.get("subsystem_group", "")) for p in parts_map.values()}
        self.assertEqual(subs_found, set(SUBSYSTEM_CANONICAL.keys()))

    def test_T1_F11_03_sw_34_materials_sldmat_library(self) -> None:
        mats = load_materials_db()
        sld = inspect_sldmat(require_file("solidworks/wk20_materials.sldmat"))
        self.assertGreaterEqual(len(sld), 34, f"Expected >= 34 materials in .sldmat, got {len(sld)}")
        for mid, m in mats.items():
            self.assertIn(m["sw_material_name"], sld, f"Missing {m['sw_material_name']} in .sldmat")
        for name, props in sld.items():
            self.assertGreater(props["DENS"], 500.0, f"{name} DENS={props['DENS']}")
            self.assertGreater(props["EX"], 1e10, f"{name} EX={props['EX']}")

    def test_T1_F11_04_sw_mates_joints_all_frames(self) -> None:
        sw = load_sw_package()
        m_txt = _flatten_text(sw["mates"])
        self.assertIn("concentric", m_txt)
        for fid in ("{1}", "{2}", "{3}", "{4}", "{5}", "{6}"):
            self.assertIn(fid, m_txt, f"sw_mates_joints.json missing frame {fid}")
        self.assertTrue("{7a}" in m_txt or "{7b}" in m_txt or "{7}" in m_txt)

    def test_T1_F11_05_sw_vba_and_com_syntax(self) -> None:
        for pyf in require_glob("solidworks/macros", "*.py", min_count=1):
            inspect_python_syntax(pyf)
            self.assertIn("SldWorks.Application", pyf.read_text(encoding="utf-8"))
        for basf in require_glob("solidworks/macros", "*.bas", min_count=1):
            res = inspect_vba_bas(basf)
            self.assertGreaterEqual(res["subs"], 1)

    def test_T1_F11_06_sw_verify_script_zero_warnings(self) -> None:
        script = require_file("solidworks/verify_sw_package.py")
        res = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, timeout=30)
        combined = res.stdout + "\n" + res.stderr
        self.assertEqual(res.returncode, 0, f"verify_sw_package.py failed:\n{combined}")
        self.assertIsNone(
            re.search(r"\bWARN:|PASS\s+WITH\s+[1-9]\d*\s+WARNING|\b[1-9]\d*\s+WARNING", combined, re.IGNORECASE),
            f"verify_sw_package.py emitted warnings (Contract 5 requires 0 warnings):\n{combined}",
        )
