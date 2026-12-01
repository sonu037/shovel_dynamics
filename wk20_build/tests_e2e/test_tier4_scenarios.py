"""
Tier 4 E2E Tests — Real-World Engineering Workload Scenarios (7 scenarios: T4_1..T4_7).
"""
from __future__ import annotations

import json
import re
import subprocess
import sys
import unittest
from pathlib import Path
from typing import Any

from e2e_common import (
    ALL_34_MATS,
    CANONICAL_92_PART_IDS,
    SUBSYSTEM_CANONICAL,
    VALID_NON_MACHINE_REFS,
    _collect_part_ids_from_defs,
    _extract_point_xyz_m,
    assert_no_nan_or_none,
    assert_no_quarantine_violations,
    audit_video_frames,
    collect_part_ids_from_hierarchy,
    compute_kinematic_envelope,
    compute_mass_cg_pressure,
    get_spec_frames,
    get_spec_mass_summary,
    get_spec_working_ranges,
    get_target_dir,
    inspect_binary_stl,
    inspect_dxf,
    inspect_glb,
    inspect_pdf,
    inspect_png,
    inspect_sldmat,
    inspect_step,
    inspect_svg,
    load_assumptions,
    load_bom,
    load_cad_manifest,
    load_class_comparison,
    load_drawings_manifest,
    load_master_spec,
    load_materials_db,
    load_sw_package,
    normalize_subsystem_id,
    require_file,
    require_glob,
    run_sw_dag_dry_run,
)


def _cad_bbox_from_part(p: dict[str, Any]) -> tuple[list[float], list[float]]:
    bb = p.get("bbox_mm")
    if isinstance(bb, dict):
        return (
            [float(bb["xmin"]), float(bb["ymin"]), float(bb["zmin"])],
            [float(bb["xmax"]), float(bb["ymax"]), float(bb["zmax"])],
        )
    if isinstance(p.get("bbox_min_mm"), list) and isinstance(p.get("bbox_max_mm"), list):
        return [float(x) for x in p["bbox_min_mm"]], [float(x) for x in p["bbox_max_mm"]]
    raise AssertionError(f"Part {p.get('part_id')} missing bbox_mm in cad_manifest.json")


class TestTier4Scenarios(unittest.TestCase):
    def test_T4_1_journal_publication_reproducibility_and_provenance(self) -> None:
        base = get_target_dir()
        script = require_file("spec/verify_spec_reconciliation.py")
        res = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, timeout=30)
        self.assertEqual(res.returncode, 0, f"verify_spec_reconciliation.py failed: {res.stderr}")

        spec = load_master_spec()
        _, bom_rows = load_bom()
        mats = load_materials_db()
        _, a_rows = load_assumptions()
        peers = load_class_comparison()

        assert_no_nan_or_none(spec, "wk20_master_spec")
        assert_no_nan_or_none(mats, "wk20_materials_db")
        a_map = {a["assumption_id"]: a for a in a_rows}
        cc_models = {r["model_id"].lower() for r in peers}
        valid_non_machine = {v.lower() for v in VALID_NON_MACHINE_REFS}

        for r in bom_rows:
            pt = r["provenance_type"].strip().upper()
            self.assertNotIn(pt, {"", "U", "[U]", "UNATTRIBUTED", "TBD", "TODO"})
            aid = r["assumption_id"].strip()
            if "ASSUMED" in pt or "EST" in pt or aid:
                self.assertIn(aid, a_map)
                self.assertRegex(a_map[aid]["statement_assumed_X_from_Y"].lower(), r"assumed .+ from .+")
                ref = a_map[aid]["baseline_ref_model"].strip().lower()
                self.assertTrue(ref in cc_models or ref in valid_non_machine, f"{aid} invalid ref '{ref}'")

        # Expanded quarantine scan across spec, cad manifest, solidworks, drawings, docs
        assert_no_quarantine_violations(spec, "spec/wk20_master_spec.json")
        assert_no_quarantine_violations(bom_rows, "spec/wk20_bom.csv")
        assert_no_quarantine_violations(mats, "spec/wk20_materials_db.json")
        assert_no_quarantine_violations(a_rows, "spec/wk20_assumption_log.csv")
        for spec_md in ("spec/wk20_master_spec.md", "spec/wk20_bom.md", "spec/wk20_assumption_log.md", "spec/wk20_class_comparison.md"):
            assert_no_quarantine_violations(require_file(spec_md).read_text(encoding="utf-8"), spec_md)

        assert_no_quarantine_violations(load_cad_manifest(), "cad/cad_manifest.json")
        for sw_rel in (
            "solidworks/AGENT_BUILD_GUIDE.md",
            "solidworks/sw_part_definitions.json",
            "solidworks/sw_assembly_hierarchy.json",
            "solidworks/sw_mates_joints.json",
            "solidworks/sw_materials_map.json",
        ):
            assert_no_quarantine_violations(require_file(sw_rel).read_text(encoding="utf-8"), sw_rel)
        for p in list((base / "solidworks/macros").glob("*.py")) + list((base / "solidworks/macros").glob("*.bas")):
            assert_no_quarantine_violations(p.read_text(encoding="utf-8"), p.name)

        for dxf_p in require_glob("drawings/sheets", "*.dxf", min_count=9):
            dxf = inspect_dxf(dxf_p)
            assert_no_quarantine_violations(" ".join(dxf["texts"]), dxf_p.name)
        for svg_p in require_glob("drawings/sheets", "*.svg", min_count=9):
            svg = inspect_svg(svg_p)
            assert_no_quarantine_violations(svg["texts_and_comments"], svg_p.name)

        tex_p = require_file("docs/WK20_Engineering_Specification_Dossier.tex")
        pdf_p = require_file("docs/WK20_Engineering_Specification_Dossier.pdf")
        tex_txt = tex_p.read_text(encoding="utf-8")
        assert_no_quarantine_violations(tex_txt, "WK20_Dossier.tex")
        pdf = inspect_pdf(pdf_p)
        self.assertGreaterEqual(pdf["page_count"], 8)
        self.assertTrue(pdf["has_text_ops"])
        assert_no_quarantine_violations(pdf["text_blob"], "WK20_Dossier.pdf")
        self.assertGreaterEqual(pdf_p.stat().st_mtime + 2.0, tex_p.stat().st_mtime)

    def test_T4_2_solidworks_agent_dag_dry_run(self) -> None:
        sw = load_sw_package()
        dag_res = run_sw_dag_dry_run(sw)
        self.assertEqual(set(dag_res["subsystems"]), set(SUBSYSTEM_CANONICAL.keys()))
        self.assertEqual(dag_res["parts_count"], 92)
        self.assertGreaterEqual(dag_res["sldmat_count"], 34)
        self.assertGreater(dag_res["topo_order_len"], 0)
        self.assertGreaterEqual(dag_res["mates_count"], 8)

        script = require_file("solidworks/verify_sw_package.py")
        res = subprocess.run([sys.executable, str(script)], capture_output=True, text=True, timeout=30)
        combined = res.stdout + "\n" + res.stderr
        self.assertEqual(res.returncode, 0, f"verify_sw_package.py failed: {combined}")
        self.assertIsNone(
            re.search(r"\bWARN:|PASS\s+WITH\s+[1-9]\d*\s+WARNING|\b[1-9]\d*\s+WARNING", combined, re.IGNORECASE),
            f"verify_sw_package.py must emit 0 warnings:\n{combined}",
        )

    def test_T4_3_kinematic_working_range_envelope(self) -> None:
        spec = load_master_spec()
        env = compute_kinematic_envelope(spec)

        self.assertAlmostEqual(env["boom_len_from_frames_m"], 15.50, delta=0.10)
        self.assertAlmostEqual(env["sheave_clear_height_m"], 16.00, delta=0.25)
        self.assertAlmostEqual(env["sheave_clear_radius_m"], 15.46, delta=0.25)
        self.assertAlmostEqual(env["max_dig_radius_m"], 21.02, delta=0.50)
        self.assertAlmostEqual(env["max_cut_height_m"], 13.54, delta=0.50)
        self.assertAlmostEqual(env["max_dump_height_m"], 9.07, delta=0.50)
        self.assertAlmostEqual(env["max_dump_radius_m"], 17.50, delta=0.50)
        self.assertGreaterEqual(env["dump_radius_at_hmax_m"], 16.80)
        self.assertAlmostEqual(env["floor_dig_radius_m"], 13.77, delta=0.50)
        self.assertTrue(env["rope_clear_of_sheave"])
        self.assertGreaterEqual(env["min_op_rope_len_m"], 1.50)
        self.assertGreaterEqual(env["min_dump_rope_len_m"], 1.50)
        self.assertTrue(env["d4_span_ok"])
        self.assertGreaterEqual(env["boom_clearance_deg"], 15.0)

        # Cross-verify BOM joint CG alignment vs master spec coordinate frames
        frames = get_spec_frames(spec)
        _, bom_rows = load_bom()
        bom_map = {r["part_id"]: r for r in bom_rows}
        f3 = _extract_point_xyz_m(frames["{3}"])
        f4 = _extract_point_xyz_m(frames["{4}"])
        f5 = _extract_point_xyz_m(frames["{5}"])
        f6 = _extract_point_xyz_m(frames["{6}"])
        f7a = _extract_point_xyz_m(frames["{7a}"])
        for pid, fxyz in (
            ("M03-03", f3), ("M03-04", f3),
            ("M04-06", f4), ("M05-05", f4), ("M05-07", f4),
            ("M04-07", f5), ("M08-01", f5), ("M08-02", f5),
            ("M08-03", f6), ("M08-04", f6),
            ("M07-05", f7a), ("M07-06", f7a),
        ):
            r = bom_map[pid]
            self.assertLessEqual(abs(float(r["cg_x_mm"]) - fxyz[0] * 1000.0), 15.0, f"{pid} CG X vs frame")
            self.assertLessEqual(abs(float(r["cg_y_mm"]) - fxyz[1] * 1000.0), 15.0, f"{pid} CG Y vs frame")
            self.assertLessEqual(abs(float(r["cg_z_mm"]) - fxyz[2] * 1000.0), 15.0, f"{pid} CG Z vs frame")

    def test_T4_4_full_machine_mass_cg_ground_pressure(self) -> None:
        spec = load_master_spec()
        ms = get_spec_mass_summary(spec)
        _, bom_rows = load_bom()
        eq = compute_mass_cg_pressure(bom_rows, spec)

        self.assertAlmostEqual(eq["total_mass_kg"], 779000.0, delta=779000.0 * 0.02)
        self.assertAlmostEqual(eq["mass_1778_kg"], 792000.0, delta=792000.0 * 0.02)
        self.assertAlmostEqual(eq["p_1321_kPa"], 393.0, delta=393.0 * 0.02)
        self.assertAlmostEqual(eq["p_1778_kPa"], 297.0, delta=297.0 * 0.02)

        self.assertLessEqual(abs(eq["cg_empty_m"][1]), 0.15)
        self.assertAlmostEqual(eq["counterweight_mass_kg"], 135000.0, delta=135000.0 * 0.02)
        self.assertLess(eq["counterweight_moment_kgm"], -500_000.0)

        spec_cg = ms["overall_empty_cg_F0_mm"]
        self.assertTrue(isinstance(spec_cg, (list, tuple)) and len(spec_cg) >= 3, "Missing overall_empty_cg_F0_mm")
        for ax in range(3):
            self.assertAlmostEqual(eq["cg_empty_m"][ax] * 1000.0, float(spec_cg[ax]), delta=50.0)

        half_contact = 0.5 * eq["contact_length_m"]  # 3.68 m
        self.assertTrue(-half_contact <= eq["cg_empty_m"][0] <= half_contact)
        self.assertTrue(-half_contact <= eq["cg_loaded_x_m"] <= half_contact)
        self.assertTrue(-half_contact <= eq["cg_loaded_max_reach_x_m"] <= half_contact)

    def test_T4_5_multi_frame_video_visual_audit(self) -> None:
        mp4 = require_file("wk20_assembly_turntable.mp4")
        audit = audit_video_frames(mp4, pcts=(0.0, 0.25, 0.50, 0.75, 0.95))
        p = audit["probe"]
        self.assertEqual((p["width"], p["height"]), (1920, 1080))
        self.assertTrue(p["h264"] and p["yuv420p"])
        self.assertGreaterEqual(p["duration_s"], 20.0)
        self.assertGreaterEqual(p["fps"], 24.0)

        for fstat in audit["frames"]:
            self.assertTrue(15.0 <= fstat["mean_luma"] <= 240.0, f"mean_luma={fstat['mean_luma']}")
            self.assertGreaterEqual(fstat["std_luma"], 12.0)
            self.assertGreaterEqual(fstat["edge_energy"], 0.8)
            self.assertGreater(fstat["color_spread"], 5.0)

        for diff in audit["consecutive_l1"]:
            self.assertGreaterEqual(diff, 2.0)
        self.assertGreaterEqual(audit["zero_vs_mid_l1"], 2.0)

        cs = inspect_png(require_file("video/frames/contact_sheet.png"))
        self.assertGreaterEqual(cs["width"], 1280)
        self.assertGreaterEqual(cs["height"], 720)
        self.assertGreater(cs["std_luma"], 10.0)

    def test_T4_6_drawing_release_and_cad_parity_audit(self) -> None:
        spec = load_master_spec()
        wr = get_spec_working_ranges(spec)
        cad = load_cad_manifest()
        dm = load_drawings_manifest()
        dm_txt = json.dumps(dm)

        # Verify CAD manifest covers 92 parts and matches key spec dimensions
        self.assertEqual(len(cad["parts_map"]), 92)
        bmin_all = [float("inf"), float("inf"), float("inf")]
        bmax_all = [float("-inf"), float("-inf"), float("-inf")]
        for p in cad["parts_map"].values():
            mn, mx = _cad_bbox_from_part(p)
            for ax in range(3):
                bmin_all[ax] = min(bmin_all[ax], mn[ax])
                bmax_all[ax] = max(bmax_all[ax], mx[ax])
        self.assertAlmostEqual(bmin_all[2], 0.0, delta=50.0)
        self.assertAlmostEqual(bmax_all[2], float(wr["sheave_clear_height_m"]) * 1000.0, delta=500.0)

        all_drawing_text: list[str] = []
        for i in range(9):
            prefix = f"Sheet_0{i}"
            self.assertIn(prefix, dm_txt, f"drawings_manifest.json missing {prefix}")
            dxf_p = require_glob("drawings/sheets", f"{prefix}_*.dxf", min_count=1)[0]
            svg_p = require_glob("drawings/sheets", f"{prefix}_*.svg", min_count=1)[0]
            pdf_p = require_glob("drawings/sheets", f"{prefix}_*.pdf", min_count=1)[0]
            png_p = require_glob("drawings/sheets", f"{prefix}_*.png", min_count=1)[0]

            dxf = inspect_dxf(dxf_p)
            svg = inspect_svg(svg_p)
            pdf = inspect_pdf(pdf_p)
            png = inspect_png(png_p)

            self.assertTrue(dxf["has_data"])
            self.assertGreaterEqual(dxf["dimension_count"], 3)
            self.assertGreater(svg["primitive_count"], 10)
            self.assertGreaterEqual(pdf["page_count"], 1)
            self.assertGreaterEqual(png["width"], 1600)
            self.assertGreaterEqual(png["height"], 800)

            sheet_txt = (" ".join(dxf["texts"]) + " " + svg["texts_and_comments"]).upper()
            self.assertIn("WK-20", sheet_txt)
            assert_no_quarantine_violations(sheet_txt, prefix)
            all_drawing_text.append(sheet_txt)

        joined = " ".join(all_drawing_text)
        for pat in (r"\b15500\b", r"\b7392\b", r"\b9340\b", r"\b2170\b", r"\b3600\b"):
            self.assertRegex(joined, pat)

    def test_T4_7_92part_cad_bom_sw_digital_thread(self) -> None:
        _, bom_rows = load_bom()
        mats = load_materials_db()
        cad = load_cad_manifest()
        sw = load_sw_package()

        bom_map = {r["part_id"]: r for r in bom_rows}
        cad_parts = cad["parts_map"]
        sw_parts = _collect_part_ids_from_defs(sw["parts"])
        hier_parts = collect_part_ids_from_hierarchy(sw["hierarchy"])
        mmap = sw["materials_map"].get("materials", sw["materials_map"])
        sld = inspect_sldmat(sw["sldmat_path"])
        glb = inspect_glb(require_file("cad/wk20_assembly.glb"))

        self.assertEqual(set(bom_map.keys()), set(CANONICAL_92_PART_IDS))
        self.assertEqual(set(cad_parts.keys()), set(CANONICAL_92_PART_IDS))
        self.assertEqual(set(sw_parts.keys()), set(CANONICAL_92_PART_IDS))
        self.assertEqual(hier_parts, set(CANONICAL_92_PART_IDS))
        self.assertEqual(set(mmap.keys()), set(CANONICAL_92_PART_IDS))
        self.assertEqual(set(mats.keys()), ALL_34_MATS)

        node_blob = " ".join(glb["node_names"])
        for pid in CANONICAL_92_PART_IDS:
            br = bom_map[pid]
            cp = cad_parts[pid]
            sp = sw_parts[pid]
            mp = mmap[pid]
            mid = br["material_id"]
            self.assertIn(pid, node_blob, f"GLB missing node for {pid}")
            self.assertEqual(mp["material_id"], mid)
            self.assertIn(mp["sw_material_name"], sld)
            require_glob("cad/step", f"{pid}_*.step", min_count=1)
            require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)
            bom_m = float(br["total_mass_kg"])
            cad_m = float(cp["cad_mass_kg"])
            sw_m = float(sp["mass_kg"])
            self.assertLessEqual(abs(cad_m - bom_m) / max(bom_m, 1e-6), 0.02)
            self.assertLessEqual(abs(sw_m - bom_m) / max(bom_m, 1e-6), 0.02)
            self.assertIn("inertia_tensor_kg_m2", cp)
