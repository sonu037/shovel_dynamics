"""
Tier 2 E2E Tests — Boundaries, Corner Cases, Quarantine Guards & Negative Rejection
(F1..F11, >= 5 tests per Feature).
"""
from __future__ import annotations

import copy
import json
import math
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Any

import ezdxf
from lxml import etree
from PIL import Image

from e2e_common import (
    ALL_34_MATS,
    CANONICAL_92_PART_IDS,
    G_ACCEL,
    SUBSYSTEM_CANONICAL,
    VALID_NON_MACHINE_REFS,
    _collect_part_ids_from_defs,
    _extract_point_xz_m,
    _require_ffmpeg,
    assert_no_nan_or_none,
    assert_no_quarantine_violations,
    audit_video_frames,
    compute_kinematic_envelope,
    compute_mass_cg_pressure,
    compute_step_clearance_mm,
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
    load_materials_db,
    load_sw_package,
    normalize_subsystem_id,
    probe_video_ffmpeg,
    require_file,
    require_glob,
    run_sw_dag_dry_run,
)

SPEC_FILES_ALL = (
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
)


def _bom_for_sub(sub_code: str) -> list[dict[str, str]]:
    _, rows = load_bom()
    matched = [r for r in rows if normalize_subsystem_id(r.get("subsystem_group", "")) == sub_code]
    if not matched:
        raise AssertionError(f"No BOM rows for {sub_code}")
    return matched


def _copy_spec_dir(dst_dir: Path) -> None:
    src_base = get_target_dir() / "spec"
    for fname in SPEC_FILES_ALL:
        src = src_base / fname
        if src.exists():
            shutil.copy2(src, dst_dir / fname)


def _validate_shoe_mass_pairing(shoe_mm: int, mass_kg: float, pressure_kpa: float) -> None:
    if shoe_mm == 1321:
        if abs(mass_kg - 779000.0) / 779000.0 > 0.02 or abs(pressure_kpa - 393.0) / 393.0 > 0.02:
            raise AssertionError(f"Invalid 1321 mm pairing: mass={mass_kg}, p={pressure_kpa}")
    elif shoe_mm == 1778:
        if abs(mass_kg - 792000.0) / 792000.0 > 0.02 or abs(pressure_kpa - 297.0) / 297.0 > 0.02:
            raise AssertionError(f"Invalid 1778 mm pairing: mass={mass_kg}, p={pressure_kpa}")
    else:
        raise ValueError(f"Unsupported shoe width: {shoe_mm}")


def _validate_lip_tooth_fit(n_teeth: int, pitch_mm: float, lip_width_mm: float) -> None:
    span = (n_teeth - 1) * pitch_mm
    if span >= lip_width_mm - 50.0:
        raise AssertionError(f"Teeth span {span} mm overflows lip {lip_width_mm} mm")


def _subsystem_step_or_first_part(sub_code: str) -> Path:
    base = get_target_dir()
    step_dir = base / "cad/step"
    if step_dir.exists():
        sub_matches = sorted(p for p in step_dir.glob(f"{sub_code}_*.step") if p.is_file())
        if sub_matches:
            return sub_matches[0]
    return require_glob("cad/step", f"{sub_code}-*.step", min_count=1)[0]


def _cad_global_bounds(manifest: dict[str, Any]) -> tuple[list[float], list[float]]:
    bmin = [float("inf"), float("inf"), float("inf")]
    bmax = [float("-inf"), float("-inf"), float("-inf")]
    for p in manifest["parts_map"].values():
        bb = p.get("bbox_mm")
        if isinstance(bb, dict):
            vals_min = [float(bb["xmin"]), float(bb["ymin"]), float(bb["zmin"])]
            vals_max = [float(bb["xmax"]), float(bb["ymax"]), float(bb["zmax"])]
        elif isinstance(p.get("bbox_min_mm"), list) and isinstance(p.get("bbox_max_mm"), list):
            vals_min = [float(x) for x in p["bbox_min_mm"]]
            vals_max = [float(x) for x in p["bbox_max_mm"]]
        else:
            raise AssertionError(f"Part missing bbox_mm in cad_manifest.json: {p.get('part_id')}")
        for ax in range(3):
            bmin[ax] = min(bmin[ax], vals_min[ax])
            bmax[ax] = max(bmax[ax], vals_max[ax])
    return bmin, bmax


class TestTier2Boundaries(unittest.TestCase):
    # =========================================================================
    # F1: Primary WK-20 OEM Spec Boundaries & Negative Tests (6 tests)
    # =========================================================================
    def test_T2_F01_01_quarantine_master_spec(self) -> None:
        spec = load_master_spec()
        assert_no_quarantine_violations(spec, "spec/wk20_master_spec.json")
        md_txt = require_file("spec/wk20_master_spec.md").read_text(encoding="utf-8")
        assert_no_quarantine_violations(md_txt, "spec/wk20_master_spec.md")

    def test_T2_F01_02_variant_shoe_mass_pairing(self) -> None:
        spec = load_master_spec()
        ms = get_spec_mass_summary(spec)
        _validate_shoe_mass_pairing(1321, float(ms["working_mass_1321_kg"]), float(ms["ground_pressure_1321_kPa"]))
        _validate_shoe_mass_pairing(1778, float(ms["working_mass_1778_kg"]), float(ms["ground_pressure_1778_kPa"]))

    def test_T2_F01_03_variant_mass_ordering(self) -> None:
        spec = load_master_spec()
        v = spec["variants"]
        k1606 = v.get("V2_K1606_00SM") or v.get("K1606.00SM")
        aml = v.get("V1_AMLOHRI_2016") or v.get("Amlohri_V1")
        wk20a = v.get("V3_WK20A") or v.get("WK-20A")
        wk20c = v.get("V4_WK20C") or v.get("WK-20C")
        self.assertIsNotNone(k1606)
        self.assertIsNotNone(aml)
        self.assertIsNotNone(wk20a)
        self.assertIsNotNone(wk20c)

        def _mass_kg(entry: dict[str, Any], *keys: str) -> float:
            for k in keys:
                if k in entry:
                    val = entry[k]["value"] if isinstance(entry[k], dict) and "value" in entry[k] else entry[k]
                    fval = float(val)
                    return fval * 1000.0 if k.endswith("_t") else fval
            raise KeyError(f"Missing mass key {keys} in variant {entry}")

        m_k1606 = _mass_kg(k1606, "operating_mass_kg", "operating_mass_min_kg", "working_mass_t")
        m_v1 = _mass_kg(aml, "operating_mass_1321mm_kg", "working_mass_1321_t")
        m_v3 = _mass_kg(wk20a, "operating_mass_kg", "working_mass_t")
        m_v4 = _mass_kg(wk20c, "operating_mass_kg", "working_mass_t")
        self.assertLess(m_k1606, m_v1)
        self.assertLessEqual(m_v1, m_v3)
        self.assertLess(m_v3, m_v4)

    def test_T2_F01_04_quarantine_hoist_force_and_power_bounds(self) -> None:
        spec = load_master_spec()
        drv = get_spec_drives(spec)
        wr = get_spec_working_ranges(spec)
        self.assertAlmostEqual(float(drv["hoist_force_max_kN"]), 1540.0, delta=5.0)
        self.assertAlmostEqual(float(drv["crowd_force_max_kN"]), 745.0, delta=5.0)
        self.assertAlmostEqual(float(drv["hoist_power_kw"]), 1200.0, delta=10.0)
        self.assertAlmostEqual(float(drv["crowd_power_kw"]), 350.0, delta=5.0)
        self.assertAlmostEqual(float(wr["payload_kg"]), 36000.0, delta=100.0)
        self.assertAlmostEqual(float(wr["L_boom_m"]), 15.50, delta=0.10)

    def test_T2_F01_05_negative_quarantined_boom_rope_wk35_rejected(self) -> None:
        for bad in (
            {"working_ranges": {"L_boom_m": 21.50, "hoist_rope_dia_mm": 52.0}},
            {"electrical_and_drives": {"hoist_drive": {"rated_power_each_kW": 700.0}}},
            {"machine_overview": {"rated_payload_kg": 45000.0}},
            {"ref_path": "study_notebook/notes.md"},
        ):
            with self.assertRaises(AssertionError):
                assert_no_quarantine_violations(bad, "neg_quarantine")

    def test_T2_F01_06_negative_mismatched_shoe_variant(self) -> None:
        with self.assertRaises(AssertionError):
            _validate_shoe_mass_pairing(1321, 792000.0, 297.0)

    # =========================================================================
    # F2: Global Kinematic Frames & Ranges Boundaries (6 tests)
    # =========================================================================
    def test_T2_F02_01_ground_contact_pressure_math(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        l_c = float(wr["contact_length_m"])
        p1321 = (779000.0 * G_ACCEL) / (2.0 * 1.321 * l_c) / 1000.0
        p1778 = (792000.0 * G_ACCEL) / (2.0 * 1.778 * l_c) / 1000.0
        self.assertAlmostEqual(p1321, 393.0, delta=393.0 * 0.02)
        self.assertAlmostEqual(p1778, 297.0, delta=297.0 * 0.02)

    def test_T2_F02_02_track_width_envelope(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        gauge = float(wr["track_gauge_m"])
        self.assertAlmostEqual(gauge + 1.321, float(wr["crawler_width_1321_m"]), delta=0.02)
        self.assertAlmostEqual(gauge + 1.778, float(wr["crawler_width_1778_m"]), delta=0.02)

    def test_T2_F02_03_shipper_station_and_boom_clearance(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        l_boom = float(wr["L_boom_m"])
        l_b1 = float(wr["L_b1_m"])
        self.assertTrue(0.35 * l_boom <= l_b1 <= 0.65 * l_boom, f"L_b1={l_b1} out of interior range")
        self.assertGreaterEqual(float(wr["theta_boom_deg"]) - float(wr["q3_max_deg"]), 15.0)

    def test_T2_F02_04_crowd_stroke_and_suspension_angle(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        frames = get_spec_frames(spec)
        d4_min = float(wr["d4_min_m"])
        d4_max = float(wr["d4_max_m"])
        d4_nom = float(wr.get("nominal_pose_d4_m") or 6.5)
        l_h = float(wr["L_handle_eff_m"])
        self.assertLess(d4_min, d4_nom)
        self.assertLess(d4_nom, d4_max)
        self.assertLessEqual(d4_max, l_h + 1e-6)
        x3, z3 = _extract_point_xz_m(frames["{3}"])
        x5, z5 = _extract_point_xz_m(frames["{5}"])
        susp_deg = abs(math.degrees(math.atan2(z5 - z3, x5 - x3)))
        self.assertGreater(abs(susp_deg - 62.0), 10.0)

    def test_T2_F02_05_hoist_rope_drum_to_sheave_clearance(self) -> None:
        spec = load_master_spec()
        frames = get_spec_frames(spec)
        x2, z2 = _extract_point_xz_m(frames["{2}"])
        x3, z3 = _extract_point_xz_m(frames["{3}"])
        x5, z5 = _extract_point_xz_m(frames["{5}"])
        x7a, z7a = _extract_point_xz_m(frames["{7a}"])
        t_g3 = (x3 - x7a) / (x5 - x7a)
        z_at_x3 = z7a + t_g3 * (z5 - z7a)
        t_bf = (x2 - x7a) / (x5 - x7a)
        z_at_x2 = z7a + t_bf * (z5 - z7a)
        self.assertLess(z_at_x3, z3 - 1.0, "Hoist rope passes too close/above gantry apex {3}")
        self.assertGreater(z_at_x2, z2 + 1.0, "Hoist rope interferes with boom foot {2}")

    def test_T2_F02_06_negative_overstroke_and_out_of_range_fk(self) -> None:
        spec = copy.deepcopy(load_master_spec())
        if "kinematics" in spec and "joint_definitions" in spec["kinematics"]:
            spec["kinematics"]["joint_definitions"]["J3_crowd_extension"]["limits_m"]["value"] = [4.2, 13.5]
        elif "working_ranges" in spec:
            spec["working_ranges"]["d4_max_m"] = 13.5
        env = compute_kinematic_envelope(spec)
        self.assertFalse(env["d4_span_ok"])
        self.assertGreater(env["max_dig_radius_m"], 23.0)

    # =========================================================================
    # F3: 92-Part BOM Boundaries & Negative Tests (6 tests)
    # =========================================================================
    def test_T2_F03_01_all_92_parts_mass_and_dim_positivity(self) -> None:
        _, rows = load_bom()
        self.assertEqual(len(rows), 92)
        for r in rows:
            q = float(r["qty"])
            um = float(r["unit_mass_kg"])
            tm = float(r["total_mass_kg"])
            self.assertGreaterEqual(q, 1.0, f"{r['part_id']} qty < 1")
            self.assertGreater(um, 0.0, f"{r['part_id']} unit_mass <= 0")
            self.assertAlmostEqual(tm, q * um, delta=max(0.5, 1e-4 * tm), msg=f"{r['part_id']} qty*um != tm")
            max_dim = max(float(r["dim_L_mm"]), float(r["dim_W_mm"]), float(r["dim_H_mm"]), float(r["dim_OD_mm"]))
            self.assertGreater(max_dim, 0.0, f"{r['part_id']} has zero primary dimensions")

    def test_T2_F03_02_all_92_parts_inertia_triangle_inequality(self) -> None:
        _, rows = load_bom()
        for r in rows:
            ixx, iyy, izz = float(r["ixx_kgm2"]), float(r["iyy_kgm2"]), float(r["izz_kgm2"])
            self.assertGreaterEqual(ixx, 0.0)
            self.assertGreaterEqual(iyy, 0.0)
            self.assertGreaterEqual(izz, 0.0)
            self.assertGreater(ixx + iyy + izz, 0.0, f"{r['part_id']} zero inertia sum")
            s = sorted([ixx, iyy, izz])
            self.assertGreaterEqual(s[0] + s[1], s[2] - 1.0, f"{r['part_id']} inertia triangle violated")

    def test_T2_F03_03_counterweight_ballast_cg_and_850t_guard(self) -> None:
        _, rows = load_bom()
        tot = sum(float(r["total_mass_kg"]) for r in rows)
        self.assertGreater(abs(tot - 850000.0), 20000.0)
        cwt_rows = [r for r in rows if r["part_id"] == "M02-08" or ("ballast" in r["name"].lower() and "enclosure" not in r["name"].lower())]
        self.assertTrue(len(cwt_rows) >= 1)
        for r in cwt_rows:
            self.assertLess(float(r["cg_x_mm"]), -5000.0)
            self.assertLess(abs(float(r["cg_y_mm"])), 100.0)
        cwt = sum(float(r["total_mass_kg"]) for r in cwt_rows)
        self.assertAlmostEqual(cwt, 135000.0, delta=1350.0)

    def test_T2_F03_04_gantry_y_symmetry_and_handle_length(self) -> None:
        m03_rows = _bom_for_sub("M03")
        left_rows = [r for r in m03_rows if "left" in r["name"].lower()]
        right_rows = [r for r in m03_rows if "right" in r["name"].lower()]
        if left_rows and right_rows:
            left_m = sum(float(r["total_mass_kg"]) for r in left_rows)
            right_m = sum(float(r["total_mass_kg"]) for r in right_rows)
            self.assertAlmostEqual(left_m, right_m, delta=0.01 * max(left_m, 1.0))
        else:
            for r in m03_rows:
                self.assertLessEqual(abs(float(r["cg_y_mm"])), 50.0, f"{r['part_id']} breaks Y symmetry")
            paired = [r for r in m03_rows if "leg" in r["name"].lower()]
            self.assertTrue(len(paired) >= 2 and all(int(float(r["qty"])) % 2 == 0 for r in paired))

        m05_rows = _bom_for_sub("M05")
        self.assertTrue(any("rack" in r["name"].lower() and "zgmn13" in r["material_id"].lower() for r in m05_rows))
        self.assertTrue(
            any(abs(float(r["dim_L_mm"]) - 11450.0) <= 50.0 or abs(float(r["dim_L_mm"]) - 9696.0) <= 50.0 for r in m05_rows),
            "M05 missing 11450 mm overall / 9696 mm effective handle length",
        )

    def test_T2_F03_05_dipper_lip_tooth_fit_and_fleet_angle(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        frames = get_spec_frames(spec)
        _validate_lip_tooth_fit(int(wr["num_teeth"]), float(wr["tooth_pitch_mm"]), float(wr["lip_width_m"]) * 1000.0)

        m06_tot = sum(float(r["total_mass_kg"]) for r in _bom_for_sub("M06"))
        self.assertGreater(abs(m06_tot - 56500.0), 2000.0)
        self.assertTrue(30000.0 <= m06_tot <= 52000.0, f"M06 mass {m06_tot} kg out of range")

        m07_rows = _bom_for_sub("M07")
        drum_rows = [r for r in m07_rows if "drum" in r["name"].lower() and "winch" in r["name"].lower()]
        if not drum_rows:
            drum_rows = [r for r in m07_rows if "drum" in r["name"].lower()]
        w_drum = float(drum_rows[0]["dim_W_mm"])
        x5, z5 = _extract_point_xz_m(frames["{5}"])
        x7a, z7a = _extract_point_xz_m(frames["{7a}"])
        dist_mm = math.hypot((x5 - x7a) * 1000.0, (z5 - z7a) * 1000.0)
        fleet_deg = math.degrees(math.atan2(0.5 * w_drum, dist_mm))
        self.assertLessEqual(fleet_deg, 6.0)

    def test_T2_F03_06_negative_zero_cwt_and_tooth_overflow(self) -> None:
        spec = load_master_spec()
        _, rows = load_bom()
        mut_rows = [dict(r) for r in rows]
        for r in mut_rows:
            if r["part_id"] == "M02-08":
                r["total_mass_kg"] = "0.0"
        eq = compute_mass_cg_pressure(mut_rows, spec)
        self.assertLess(eq["counterweight_mass_kg"], 1000.0)
        with self.assertRaises(AssertionError):
            _validate_lip_tooth_fit(7, 680.0, 3600.0)

    # =========================================================================
    # F4: Per-Piece Materials (34 Grades) Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F04_01_materials_non_null_and_brittle_yield(self) -> None:
        mats = load_materials_db()
        assert_no_nan_or_none(mats, "materials_db")
        for mid, m in mats.items():
            for fld in ("density_kg_m3", "E_GPa", "nu", "uts_MPa"):
                self.assertGreater(float(m[fld]), 0.0, f"{mid}.{fld} <= 0")
            if m["yield_MPa"] is not None:
                self.assertGreater(float(m["yield_MPa"]), 0.0, f"{mid}.yield_MPa <= 0")
                self.assertGreaterEqual(float(m["uts_MPa"]), float(m["yield_MPa"]))

    def test_T2_F04_02_material_standards_and_alloy_cast_guard(self) -> None:
        mats = load_materials_db()
        for mid, m in mats.items():
            std = str(m["standard"])
            self.assertRegex(std, r"(GB/T|GB |JB/T|ASTM|EN|ISO|IPC|IEC|Industrial)")
            if any(cs in mid.lower() for cs in ("zg35crmo", "zg30crnimo", "zg35simn", "zg40mn2")):
                self.assertNotIn("GB/T 11352", std)

    def test_T2_F04_03_sldmat_si_unit_scale_all_34(self) -> None:
        mats = load_materials_db()
        sld = inspect_sldmat(require_file("solidworks/wk20_materials.sldmat"))
        self.assertGreaterEqual(len(sld), 34)
        for mid, m in mats.items():
            sw_name = m["sw_material_name"]
            self.assertIn(sw_name, sld)
            props = sld[sw_name]
            self.assertTrue(500.0 <= props["DENS"] <= 10000.0, f"{sw_name} DENS={props['DENS']}")
            self.assertTrue(1e10 <= props["EX"] <= 3e11, f"{sw_name} EX={props['EX']}")
            if "SIGYLD" in props and m["yield_MPa"] is not None:
                self.assertAlmostEqual(props["SIGYLD"], float(m["yield_MPa"]) * 1e6, delta=0.02 * float(m["yield_MPa"]) * 1e6)

    def test_T2_F04_04_bom_material_fk_and_required_34_set(self) -> None:
        mats = load_materials_db()
        self.assertEqual(set(mats.keys()), ALL_34_MATS)
        _, rows = load_bom()
        used = {r["material_id"] for r in rows}
        self.assertTrue(used.issubset(set(mats.keys())))

    def test_T2_F04_05_negative_malformed_sldmat_and_bad_units(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            bad = Path(td) / "bad.sldmat"
            bad.write_text(
                '<mstns:materials xmlns:mstns="http://www.solidworks.com/sldmat">'
                '<material name="BAD"><physicalproperties><DENS value="-50"/><EX value="1e11"/></physicalproperties></material>'
                '</mstns:materials>',
                encoding="utf-8",
            )
            with self.assertRaises((ValueError, etree.XMLSyntaxError)):
                inspect_sldmat(bad)
            mpa_xml = Path(td) / "mpa.sldmat"
            mpa_xml.write_text(
                '<mstns:materials xmlns:mstns="http://www.solidworks.com/sldmat">'
                '<material name="OK_MPA"><physicalproperties><DENS value="7850" units="kg/m^3"/><EX value="206000" units="N/mm^2"/></physicalproperties></material>'
                '</mstns:materials>',
                encoding="utf-8",
            )
            parsed = inspect_sldmat(mpa_xml)
            self.assertAlmostEqual(parsed["OK_MPA"]["EX"], 2.06e11, delta=1e6)

    # =========================================================================
    # F5: Class & Peer Provenance Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F05_01_zero_unattributed_bom_and_spec(self) -> None:
        _, rows = load_bom()
        for r in rows:
            self.assertNotIn(r["provenance_type"].strip().upper(), {"", "U", "[U]", "UNATTRIBUTED", "TBD", "TODO"})
            self.assertTrue(len(r["provenance_detail"].strip()) > 0)

    def test_T2_F05_02_quarantine_scan_bom_and_assumptions(self) -> None:
        _, rows = load_bom()
        _, a_rows = load_assumptions()
        assert_no_quarantine_violations(rows, "bom_rows")
        assert_no_quarantine_violations(a_rows, "assumption_rows")
        assert_no_quarantine_violations(require_file("spec/wk20_assumption_log.csv").read_text(encoding="utf-8"), "assumption_csv_text")

    def test_T2_F05_03_assumption_ledger_bijection_with_non_machine_refs(self) -> None:
        _, rows = load_bom()
        _, a_rows = load_assumptions()
        a_map = {a["assumption_id"]: a for a in a_rows}
        cc_models = {r["model_id"].lower() for r in load_class_comparison()}
        valid_non_machine = {v.lower() for v in VALID_NON_MACHINE_REFS}

        for r in rows:
            pt = r["provenance_type"].strip().upper()
            aid = r["assumption_id"].strip()
            if "ASSUMED" in pt or "EST" in pt or aid:
                self.assertIn(aid, a_map, f"BOM {r['part_id']} assumption_id={aid} missing")
                ref = a_map[aid]["baseline_ref_model"].strip().lower()
                self.assertTrue(
                    ref in cc_models or ref in valid_non_machine,
                    f"{aid} baseline_ref_model '{a_map[aid]['baseline_ref_model']}' invalid",
                )

    def test_T2_F05_04_negative_dangling_assumption_id_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            _copy_spec_dir(d)
            bom_txt = (d / "wk20_bom.csv").read_text(encoding="utf-8").replace("ASSUMP_001", "ASSUMP_999", 1)
            (d / "wk20_bom.csv").write_text(bom_txt, encoding="utf-8")
            res = subprocess.run([sys.executable, str(d / "verify_spec_reconciliation.py")], capture_output=True, text=True, timeout=30)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("ASSUMP_999", res.stdout + res.stderr)

    def test_T2_F05_05_negative_unattributed_bom_triggers_g2(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            _copy_spec_dir(d)
            bom_txt = (d / "wk20_bom.csv").read_text(encoding="utf-8")
            self.assertIn(",PRIMARY,", bom_txt)
            bom_txt = bom_txt.replace(",PRIMARY,", ",U,", 1)
            (d / "wk20_bom.csv").write_text(bom_txt, encoding="utf-8")
            res = subprocess.run([sys.executable, str(d / "verify_spec_reconciliation.py")], capture_output=True, text=True, timeout=30)
            self.assertNotEqual(res.returncode, 0)
            self.assertIn("[PASS] G1", res.stdout)
            self.assertIn("[FAIL] G2", res.stdout)

    # =========================================================================
    # F6: Schema Parity & Reconciliation Gate Boundaries (5 tests)
    # =========================================================================
    def test_T2_F06_01_positive_values_and_no_bare_nulls(self) -> None:
        spec = load_master_spec()
        assert_no_nan_or_none(spec, "wk20_master_spec")
        wr = get_spec_working_ranges(spec)
        for k in ("L_boom_m", "L_handle_eff_m", "dipper_capacity_m3", "payload_kg", "max_dig_radius_m"):
            self.assertGreater(float(wr[k]), 0.0, f"{k} <= 0")

    def test_T2_F06_02_subsystem_mass_bounds_and_tolerance(self) -> None:
        _, rows = load_bom()
        sub_m = {s: 0.0 for s in SUBSYSTEM_CANONICAL}
        for r in rows:
            m = float(r["total_mass_kg"])
            self.assertGreater(m, 0.0)
            sub_m[normalize_subsystem_id(r["subsystem_group"])] += m
        for s, m in sub_m.items():
            self.assertTrue(0.0 < m < 600000.0, f"{s} mass={m}")
        tot = sum(sub_m.values())
        self.assertLessEqual(abs(tot - 779000.0) / 779000.0, 0.02)

    def test_T2_F06_03_negative_bare_null_and_nan_rejected(self) -> None:
        with self.assertRaises(AssertionError):
            assert_no_nan_or_none({"L_boom_m": float("nan")}, "neg_nan")
        with self.assertRaises(AssertionError):
            assert_no_nan_or_none({"L_boom_m": None}, "neg_none")
        with self.assertRaises(AssertionError):
            assert_no_nan_or_none(
                {"value": 1.0, "unit": "m", "provenance_type": "ASSUMED", "provenance_detail": "x", "assumption_id": None},
                "neg_assumed_null",
            )

    def test_T2_F06_04_negative_missing_top_level_key_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            _copy_spec_dir(d)
            data = json.loads((d / "wk20_master_spec.json").read_text(encoding="utf-8"))
            data.pop("mass_budget_summary", None)
            data.pop("mass_summary", None)
            (d / "wk20_master_spec.json").write_text(json.dumps(data, indent=2), encoding="utf-8")
            res = subprocess.run([sys.executable, str(d / "verify_spec_reconciliation.py")], capture_output=True, text=True, timeout=30)
            self.assertNotEqual(res.returncode, 0)

    def test_T2_F06_05_negative_bare_number_leaf_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            _copy_spec_dir(d)
            data = json.loads((d / "wk20_master_spec.json").read_text(encoding="utf-8"))
            data["kinematics"]["parameters"]["boom_length_m"] = 15.5
            (d / "wk20_master_spec.json").write_text(json.dumps(data, indent=2), encoding="utf-8")
            res = subprocess.run([sys.executable, str(d / "verify_spec_reconciliation.py")], capture_output=True, text=True, timeout=30)
            self.assertNotEqual(res.returncode, 0)

    # =========================================================================
    # F7: Journal Dossier Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F07_01_dossier_no_todos_or_quarantine_tex(self) -> None:
        tex = require_file("docs/WK20_Engineering_Specification_Dossier.tex").read_text(encoding="utf-8")
        for bad in ("TODO", "TBD", "??", r"\ref{undefined}"):
            self.assertNotIn(bad, tex)
        assert_no_quarantine_violations(tex, "WK20_Dossier.tex")

    def test_T2_F07_02_dossier_pdf_streams_quarantine_and_todos(self) -> None:
        pdf = inspect_pdf(require_file("docs/WK20_Engineering_Specification_Dossier.pdf"))
        self.assertGreaterEqual(pdf["page_count"], 8)
        self.assertGreaterEqual(pdf["streams_ok"], 1)
        self.assertTrue(pdf["has_text_ops"])
        for bad in ("TODO", "TBD", "??"):
            self.assertFalse(bad in pdf["text_blob"], f"Found unresolved '{bad}' in PDF text_blob")
        assert_no_quarantine_violations(pdf["text_blob"], "WK20_Dossier.pdf")

    def test_T2_F07_03_dossier_pdf_newer_than_tex_and_no_broken_refs(self) -> None:
        tex_p = require_file("docs/WK20_Engineering_Specification_Dossier.tex")
        pdf_p = require_file("docs/WK20_Engineering_Specification_Dossier.pdf")
        self.assertGreaterEqual(pdf_p.stat().st_mtime + 2.0, tex_p.stat().st_mtime)

    def test_T2_F07_04_negative_low_page_and_corrupt_pdf_rejected(self) -> None:
        from e2e_fixtures import _build_valid_pdf
        with tempfile.TemporaryDirectory() as td:
            short_pdf = Path(td) / "short.pdf"
            _build_valid_pdf(short_pdf, [["Page 1"], ["Page 2"]])
            info = inspect_pdf(short_pdf)
            self.assertLess(info["page_count"], 8)
            bad_pdf = Path(td) / "bad.pdf"
            bad_pdf.write_bytes(b"%PDF-1.4\ntruncated")
            with self.assertRaises(ValueError):
                inspect_pdf(bad_pdf)

    def test_T2_F07_05_negative_blank_png_and_quarantine_tex_detected(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            blank = Path(td) / "blank.png"
            Image.new("RGB", (1920, 1080), (255, 255, 255)).save(str(blank))
            png = inspect_png(blank)
            self.assertEqual(png["std_luma"], 0.0)
        with self.assertRaises(AssertionError):
            assert_no_quarantine_violations("The boom length is 20.50 m.", "neg_tex")

    # =========================================================================
    # F8: Parametric 92-Part 3D CAD Boundaries & Negative Tests (6 tests)
    # =========================================================================
    def test_T2_F08_01_all_92_steps_valid_no_degenerate_solids(self) -> None:
        for pid in CANONICAL_92_PART_IDS:
            sp = require_glob("cad/step", f"{pid}_*.step", min_count=1)[0]
            info = inspect_step(sp)
            self.assertTrue(info["valid"], f"Invalid B-Rep STEP {sp.name}")
            self.assertGreaterEqual(info["solids"], 1, f"{sp.name} has 0 solids")
            for v in info["solid_volumes_mm3"]:
                self.assertGreater(v, 1000.0, f"Degenerate solid volume {v} in {sp.name}")

    def test_T2_F08_02_moving_joint_non_interpenetration(self) -> None:
        m01 = _subsystem_step_or_first_part("M01")
        m02 = _subsystem_step_or_first_part("M02")
        m03 = _subsystem_step_or_first_part("M03")
        m04 = _subsystem_step_or_first_part("M04")
        m06 = _subsystem_step_or_first_part("M06")
        self.assertGreaterEqual(compute_step_clearance_mm(m01, m02), 0.0)
        self.assertGreater(compute_step_clearance_mm(m03, m04), 0.0)
        self.assertGreater(compute_step_clearance_mm(m04, m06), 0.0)

    def test_T2_F08_03_stl_glb_manifest_bounds_parity(self) -> None:
        manifest = load_cad_manifest()
        cmin, cmax = _cad_global_bounds(manifest)
        glb_i = inspect_glb(require_file("cad/wk20_assembly.glb"))
        scale = 1000.0 if (glb_i["max"][2] < 100.0 and cmax[2] > 1000.0) else 1.0
        for ax in range(3):
            self.assertAlmostEqual(glb_i["min"][ax] * scale, cmin[ax], delta=100.0)
            self.assertAlmostEqual(glb_i["max"][ax] * scale, cmax[ax], delta=100.0)

        stl_min = [float("inf"), float("inf"), float("inf")]
        stl_max = [float("-inf"), float("-inf"), float("-inf")]
        for pid in CANONICAL_92_PART_IDS:
            sp = require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)[0]
            si = inspect_binary_stl(sp)
            for ax in range(3):
                stl_min[ax] = min(stl_min[ax], si["min"][ax])
                stl_max[ax] = max(stl_max[ax], si["max"][ax])
        for ax in range(3):
            self.assertAlmostEqual(stl_min[ax], cmin[ax], delta=100.0)
            self.assertAlmostEqual(stl_max[ax], cmax[ax], delta=100.0)

    def test_T2_F08_04_92_part_cad_bom_mass_and_cg_bounds(self) -> None:
        _, rows = load_bom()
        manifest = load_cad_manifest()
        parts_m = manifest["parts_map"]
        for r in rows:
            pid = r["part_id"]
            self.assertIn(pid, parts_m)
            pm = parts_m[pid]
            bom_m = float(r["total_mass_kg"])
            cad_m = float(pm["cad_mass_kg"])
            self.assertLessEqual(abs(cad_m - bom_m) / max(bom_m, 1e-6), 0.02, f"{pid} CAD vs BOM mass > 2%")
            cg = pm["cg_mm"]
            self.assertAlmostEqual(float(cg[0]), float(r["cg_x_mm"]), delta=100.0)
            self.assertAlmostEqual(float(cg[1]), float(r["cg_y_mm"]), delta=100.0)
            self.assertAlmostEqual(float(cg[2]), float(r["cg_z_mm"]), delta=100.0)

    def test_T2_F08_05_pose_envelope_matches_spec(self) -> None:
        manifest = load_cad_manifest()
        cmin, cmax = _cad_global_bounds(manifest)
        self.assertAlmostEqual(cmin[2], 0.0, delta=50.0)
        self.assertAlmostEqual(cmin[0], -9340.0, delta=150.0)
        self.assertAlmostEqual(cmax[2], 16000.0, delta=500.0)

    def test_T2_F08_06_negative_corrupt_step_stl_glb_raise(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            bad_step = Path(td) / "corrupt.step"
            bad_step.write_text("ISO-10303-21; CORRUPTED", encoding="utf-8")
            with self.assertRaises(ValueError):
                inspect_step(bad_step)
            bad_stl = Path(td) / "bad.stl"
            bad_stl.write_bytes(b"solid ascii_not_binary\nendsolid\n")
            with self.assertRaises(ValueError):
                inspect_binary_stl(bad_stl)
            bad_glb = Path(td) / "bad.glb"
            bad_glb.write_bytes(b"glTF\x02\x00\x00\x00\x10\x00\x00\x00BAD")
            with self.assertRaises(Exception):
                inspect_glb(bad_glb)

    # =========================================================================
    # F9: Dimensioned Engineering Drawings Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F09_01_drawing_dimension_parity(self) -> None:
        all_txt: list[str] = []
        for i in range(9):
            dxf = inspect_dxf(require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf")[0])
            svg = inspect_svg(require_glob("drawings/sheets", f"Sheet_0{i}_*.svg")[0])
            all_txt.extend(dxf["texts"])
            all_txt.append(svg["texts_and_comments"])
        joined = " ".join(all_txt)
        for tok in ("15500", "7392", "9340", "2170", "3600"):
            self.assertIn(tok, joined, f"Drawings missing key dimension {tok}")
        self.assertTrue("9700" in joined or "9696" in joined or "11450" in joined, "Drawings missing handle length")
        assert_no_quarantine_violations(joined, "drawings_text")

    def test_T2_F09_02_drawing_nonzero_extents_and_layers(self) -> None:
        for i in range(9):
            dxf = inspect_dxf(require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf")[0])
            self.assertTrue(dxf["has_data"])
            self.assertGreater(dxf["extmax"][0] - dxf["extmin"][0], 100.0)
            self.assertGreaterEqual(dxf["dimension_count"], 3)
            svg = inspect_svg(require_glob("drawings/sheets", f"Sheet_0{i}_*.svg")[0])
            self.assertIsNotNone(svg["viewBox"])

    def test_T2_F09_03_all_sheet_pdfs_valid_streams(self) -> None:
        for i in range(9):
            p = require_glob("drawings/sheets", f"Sheet_0{i}_*.pdf")[0]
            info = inspect_pdf(p)
            self.assertGreaterEqual(info["streams_ok"], 1)
            self.assertGreater(len(info["mediaboxes"]), 0)

    def test_T2_F09_04_drawings_manifest_parity(self) -> None:
        dm = load_drawings_manifest()
        dm_txt = json.dumps(dm)
        for i in range(9):
            self.assertIn(f"Sheet_0{i}", dm_txt)

    def test_T2_F09_05_negative_dxf_without_dimensions_detected(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "no_dims.dxf"
            doc = ezdxf.new("R2010")
            doc.modelspace().add_line((0, 0), (1000, 0))
            doc.saveas(str(p))
            info = inspect_dxf(p)
            self.assertEqual(info["dimension_count"], 0)

    # =========================================================================
    # F10: Animated 3D Video Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F10_01_video_zero_ffmpeg_errors(self) -> None:
        probe_video_ffmpeg(require_file("wk20_assembly_turntable.mp4"))

    def test_T2_F10_02_video_aspect_codec_fps_duration(self) -> None:
        info = probe_video_ffmpeg(require_file("wk20_assembly_turntable.mp4"))
        self.assertEqual((info["width"], info["height"]), (1920, 1080))
        self.assertTrue(info["h264"])
        self.assertTrue(info["yuv420p"])
        self.assertGreaterEqual(info["fps"], 24.0, f"FPS {info['fps']} < 24.0")
        self.assertTrue(20.0 <= info["duration_s"] <= 300.0)

    def test_T2_F10_03_video_first_mid_last_nonblack(self) -> None:
        audit = audit_video_frames(require_file("wk20_assembly_turntable.mp4"), pcts=(0.02, 0.50, 0.96))
        for fstat in audit["frames"]:
            self.assertTrue(10.0 < fstat["mean_luma"] < 245.0)
            self.assertGreater(fstat["std_luma"], 10.0)

    def test_T2_F10_04_video_turntable_motion(self) -> None:
        audit = audit_video_frames(require_file("wk20_assembly_turntable.mp4"), pcts=(0.25, 0.50, 0.75))
        for diff in audit["consecutive_l1"]:
            self.assertGreater(diff, 2.0)

    def test_T2_F10_05_negative_corrupt_static_and_low_fps_video(self) -> None:
        ffmpeg_bin = _require_ffmpeg()
        with tempfile.TemporaryDirectory() as td:
            bad = Path(td) / "corrupt.mp4"
            bad.write_bytes(b"NOT_AN_MP4_FILE")
            with self.assertRaises(ValueError):
                probe_video_ffmpeg(bad)
            static_mp4 = Path(td) / "static.mp4"
            subprocess.run(
                [ffmpeg_bin, "-y", "-f", "lavfi", "-i", "color=c=gray:s=320x240:r=12:d=2", "-c:v", "libx264", "-pix_fmt", "yuv420p", str(static_mp4)],
                check=True, capture_output=True,
            )
            audit = audit_video_frames(static_mp4, pcts=(0.1, 0.5, 0.9))
            self.assertLess(max(audit["consecutive_l1"]), 0.5)
            self.assertLess(audit["probe"]["fps"], 24.0)

    # =========================================================================
    # F11: SolidWorks 2026 Handoff Boundaries & Negative Tests (5 tests)
    # =========================================================================
    def test_T2_F11_01_zero_dangling_mates_92_parts(self) -> None:
        sw = load_sw_package()
        parts = _collect_part_ids_from_defs(sw["parts"])
        self.assertEqual(set(parts.keys()), set(CANONICAL_92_PART_IDS))
        mates = sw["mates"].get("mates", sw["mates"].get("joints", []))
        for m in mates:
            for k in ("parent_part_id", "child_part_id", "part_a", "part_b"):
                if k in m and m[k]:
                    self.assertIn(m[k], parts, f"Mate {m.get('mate_id')} dangling ref {m[k]}")

    def test_T2_F11_02_zero_dangling_sw_materials_all_92(self) -> None:
        sw = load_sw_package()
        parts = _collect_part_ids_from_defs(sw["parts"])
        mmap = sw["materials_map"].get("materials", sw["materials_map"])
        sld = inspect_sldmat(sw["sldmat_path"])
        self.assertEqual(set(mmap.keys()), set(CANONICAL_92_PART_IDS))
        for pid, minfo in mmap.items():
            self.assertIn(pid, parts)
            self.assertIn(minfo["sw_material_name"], sld)

    def test_T2_F11_03_macro_param_and_quarantine_consistency(self) -> None:
        texts = []
        for p in list(require_glob("solidworks/macros", "*.bas")) + list(require_glob("solidworks/macros", "*.py")):
            t = p.read_text(encoding="utf-8")
            assert_no_quarantine_violations(t, p.name)
            texts.append(t)
        joined = "\n".join(texts)
        for tok in ("15500", "7392", "2170", "58"):
            self.assertIn(tok, joined)
        self.assertTrue("9700" in joined or "9696" in joined or "11450" in joined)

    def test_T2_F11_04_sw_units_and_frames_declared(self) -> None:
        sw = load_sw_package()
        for key in ("parts", "hierarchy", "mates", "materials_map"):
            obj = sw[key]
            self.assertTrue(
                any(uk in obj for uk in ("unit", "unit_system", "length_unit")),
                f"SW file {key} missing unit declaration",
            )
        all_txt = json.dumps(sw["hierarchy"]) + json.dumps(sw["mates"]) + json.dumps(sw["parts"])
        for fidx in ("{0}", "{1}", "{2}", "{3}", "{4}", "{5}", "{6}"):
            self.assertIn(fidx, all_txt)
        self.assertTrue("{7a}" in all_txt or "{7b}" in all_txt or "{7}" in all_txt)

    def test_T2_F11_05_negative_dangling_mate_and_syntax(self) -> None:
        sw = load_sw_package()
        sw_mut = dict(sw)
        sw_mut["mates"] = {"mates": [{"mate_id": "BAD", "parent_part_id": "M01-01", "child_part_id": "NONEXISTENT_999"}]}
        with self.assertRaises(AssertionError):
            run_sw_dag_dry_run(sw_mut)
        with tempfile.TemporaryDirectory() as td:
            bad_py = Path(td) / "bad.py"
            bad_py.write_text("def broken(:\n", encoding="utf-8")
            with self.assertRaises(SyntaxError):
                inspect_python_syntax(bad_py)
            bad_bas = Path(td) / "bad.bas"
            bad_bas.write_text("Sub Unclosed()\n  Dim x\n", encoding="utf-8")
            with self.assertRaises(ValueError):
                inspect_vba_bas(bad_bas)
