"""
Tier 3 E2E Tests — Cross-Feature Pairwise Interface Matrix (20 tests: T3_01..T3_20).
"""
from __future__ import annotations

import json
import math
import re
import unittest
from pathlib import Path
from typing import Any

from e2e_common import (
    ALL_34_MATS,
    CANONICAL_92_PART_IDS,
    SUBSYSTEM_CANONICAL,
    VALID_NON_MACHINE_REFS,
    _collect_part_ids_from_defs,
    _extract_point_xz_m,
    assert_no_quarantine_violations,
    audit_video_frames,
    collect_part_ids_from_hierarchy,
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


def _subsystem_bbox(sub_code: str, manifest: dict[str, Any] | None = None) -> tuple[list[float], list[float]]:
    base = get_target_dir()
    step_dir = base / "cad/step"
    if step_dir.exists():
        sub_matches = sorted(p for p in step_dir.glob(f"{sub_code}_*.step") if p.is_file())
        if sub_matches:
            info = inspect_step(sub_matches[0])
            return list(info["bbox_min"]), list(info["bbox_max"])
    if manifest is None:
        manifest = load_cad_manifest()
    bmin = [float("inf"), float("inf"), float("inf")]
    bmax = [float("-inf"), float("-inf"), float("-inf")]
    for pid, p in manifest["parts_map"].items():
        if normalize_subsystem_id(p.get("subsystem", p.get("subsystem_group", pid[:3]))) != sub_code:
            continue
        bb = p.get("bbox_mm")
        if isinstance(bb, dict):
            mn = [float(bb["xmin"]), float(bb["ymin"]), float(bb["zmin"])]
            mx = [float(bb["xmax"]), float(bb["ymax"]), float(bb["zmax"])]
        else:
            mn = [float(x) for x in p["bbox_min_mm"]]
            mx = [float(x) for x in p["bbox_max_mm"]]
        for ax in range(3):
            bmin[ax] = min(bmin[ax], mn[ax])
            bmax[ax] = max(bmax[ax], mx[ax])
    return bmin, bmax


def _global_cad_bbox(manifest: dict[str, Any]) -> tuple[list[float], list[float]]:
    bmin = [float("inf"), float("inf"), float("inf")]
    bmax = [float("-inf"), float("-inf"), float("-inf")]
    for p in manifest["parts_map"].values():
        bb = p.get("bbox_mm")
        if isinstance(bb, dict):
            mn = [float(bb["xmin"]), float(bb["ymin"]), float(bb["zmin"])]
            mx = [float(bb["xmax"]), float(bb["ymax"]), float(bb["zmax"])]
        else:
            mn = [float(x) for x in p["bbox_min_mm"]]
            mx = [float(x) for x in p["bbox_max_mm"]]
        for ax in range(3):
            bmin[ax] = min(bmin[ax], mn[ax])
            bmax[ax] = max(bmax[ax], mx[ax])
    return bmin, bmax


class TestTier3Pairwise(unittest.TestCase):
    def test_T3_01_spec_vs_bom_subsystems(self) -> None:
        spec = load_master_spec()
        _, rows = load_bom()
        self.assertEqual(len(rows), 92, f"Expected 92 BOM parts, found {len(rows)}")
        self.assertEqual({r["part_id"] for r in rows}, set(CANONICAL_92_PART_IDS))

        bom_counts = {s: 0 for s in SUBSYSTEM_CANONICAL}
        for r in rows:
            sc = normalize_subsystem_id(r["subsystem_group"])
            if sc in bom_counts:
                bom_counts[sc] += 1
        for s, cnt in bom_counts.items():
            self.assertGreaterEqual(cnt, 1, f"Subsystem {s} has 0 BOM rows")

        subs_spec = get_spec_mass_summary(spec)["subsystems_kg"]
        for s in SUBSYSTEM_CANONICAL:
            self.assertIn(s, subs_spec, f"Missing {s} in spec mass_budget_summary")

    def test_T3_02_bom_vs_materials_db_parity(self) -> None:
        _, rows = load_bom()
        mats_json = load_materials_db()
        mats_csv = {r["material_id"]: r for r in load_materials_csv()}
        self.assertEqual(len(mats_json), 34)
        self.assertEqual(set(mats_json.keys()), ALL_34_MATS)
        self.assertEqual(set(mats_csv.keys()), set(mats_json.keys()))

        for mid, mj in mats_json.items():
            mc = mats_csv[mid]
            for fld in ("density_kg_m3", "E_GPa", "nu", "uts_MPa"):
                vj, vc = float(mj[fld]), float(mc[fld])
                self.assertAlmostEqual(vj, vc, delta=max(1e-4, 0.01 * abs(vj)), msg=f"{mid}.{fld} JSON/CSV mismatch")
            if mj["yield_MPa"] is None:
                self.assertIn(mc["yield_MPa"].strip().lower(), {"", "none", "null"})
            else:
                vj, vc = float(mj["yield_MPa"]), float(mc["yield_MPa"])
                self.assertAlmostEqual(vj, vc, delta=max(1e-3, 0.01 * vj), msg=f"{mid}.yield_MPa mismatch")

        for r in rows:
            mid = r["material_id"]
            self.assertIn(mid, mats_json, f"BOM material_id '{mid}' missing in wk20_materials_db.json")
            self.assertIn(mid, mats_csv, f"BOM material_id '{mid}' missing in wk20_materials_db.csv")

    def test_T3_03_provenance_assumption_class_comparison(self) -> None:
        _, rows = load_bom()
        _, a_rows = load_assumptions()
        a_map = {a["assumption_id"]: a for a in a_rows}
        cc_models = {r["model_id"].lower() for r in load_class_comparison()}
        valid_non_machine = {v.lower() for v in VALID_NON_MACHINE_REFS}

        for a in a_rows:
            self.assertRegex(a["statement_assumed_X_from_Y"].lower(), r"assumed .+ from .+")
            ref = a["baseline_ref_model"].strip().lower()
            self.assertTrue(
                ref in cc_models or ref in valid_non_machine,
                f"{a['assumption_id']}: baseline_ref_model '{a['baseline_ref_model']}' not in class comparison or valid non-machine refs",
            )

        for r in rows:
            pt = r["provenance_type"].strip().upper()
            self.assertTrue(len(r["provenance_detail"].strip()) > 0)
            aid = r["assumption_id"].strip()
            if "ASSUMED" in pt or "EST" in pt or aid:
                self.assertIn(aid, a_map, f"BOM {r['part_id']} assumption_id '{aid}' missing from log")

    def test_T3_04_bom_vs_spec_mass_reconciliation(self) -> None:
        spec = load_master_spec()
        ms = get_spec_mass_summary(spec)
        _, rows = load_bom()
        bom_sub = {s: 0.0 for s in SUBSYSTEM_CANONICAL}
        for r in rows:
            q, um, tm = float(r["qty"]), float(r["unit_mass_kg"]), float(r["total_mass_kg"])
            self.assertLessEqual(abs(q * um - tm), 1.0)
            bom_sub[normalize_subsystem_id(r["subsystem_group"])] += tm
        spec_sub = ms["subsystems_kg"]
        for s in SUBSYSTEM_CANONICAL:
            self.assertAlmostEqual(bom_sub[s], float(spec_sub[s]), delta=0.02 * float(spec_sub[s]))
        tot = sum(bom_sub.values())
        self.assertAlmostEqual(tot, 779000.0, delta=779000.0 * 0.02)
        m1778 = float(ms["working_mass_1778_kg"])
        self.assertAlmostEqual(m1778, 792000.0, delta=792000.0 * 0.02)

    def test_T3_05_bom_vs_cad_manifest_and_steps(self) -> None:
        _, rows = load_bom()
        manifest = load_cad_manifest()
        parts_m = manifest["parts_map"]
        self.assertEqual(len(parts_m), 92, f"Expected 92 parts in cad_manifest.json, found {len(parts_m)}")
        for r in rows:
            pid = r["part_id"]
            self.assertIn(pid, parts_m, f"BOM part_id '{pid}' missing from cad_manifest.json")
            step_p = require_glob("cad/step", f"{pid}_*.step", min_count=1)[0]
            self.assertTrue(inspect_step(step_p)["valid"], f"Invalid B-Rep STEP for {pid}")
            stl_p = require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)[0]
            self.assertGreater(inspect_binary_stl(stl_p)["tris"], 0)
        self.assertGreater(inspect_glb(require_file("cad/wk20_assembly.glb"))["verts"], 0)

    def test_T3_06_bom_materials_vs_cad_brep_mass(self) -> None:
        _, rows = load_bom()
        manifest = load_cad_manifest()
        mats = load_materials_db()
        parts_m = manifest["parts_map"]
        bom_map = {r["part_id"]: r for r in rows}

        bom_sub = {s: 0.0 for s in SUBSYSTEM_CANONICAL}
        cad_sub = {s: 0.0 for s in SUBSYSTEM_CANONICAL}
        for r in rows:
            bom_sub[normalize_subsystem_id(r["subsystem_group"])] += float(r["total_mass_kg"])

        for pid in CANONICAL_92_PART_IDS:
            pm = parts_m[pid]
            br = bom_map[pid]
            rho = float(mats[pm["material_id"]]["density_kg_m3"])
            vol_m3 = float(pm["volume_m3"])
            cad_m = float(pm["cad_mass_kg"])
            bom_m = float(br["total_mass_kg"])
            self.assertAlmostEqual(vol_m3 * rho, cad_m, delta=max(5.0, 0.02 * cad_m), msg=f"{pid} V*rho != cad_mass_kg")
            err_pct = float(pm.get("mass_error_pct", abs(cad_m - bom_m) / max(bom_m, 1e-6) * 100.0))
            self.assertLessEqual(err_pct, 2.0, f"{pid} mass_error_pct={err_pct:.2f}% > 2%")
            cg = pm["cg_mm"]
            self.assertAlmostEqual(float(cg[0]), float(br["cg_x_mm"]), delta=100.0, msg=f"{pid} CG X mismatch")
            self.assertAlmostEqual(float(cg[1]), float(br["cg_y_mm"]), delta=100.0, msg=f"{pid} CG Y mismatch")
            self.assertAlmostEqual(float(cg[2]), float(br["cg_z_mm"]), delta=100.0, msg=f"{pid} CG Z mismatch")
            self.assertIn("bbox_mm", pm)
            self.assertIn("inertia_tensor_kg_m2", pm)
            cad_sub[normalize_subsystem_id(br["subsystem_group"])] += cad_m

        for s in SUBSYSTEM_CANONICAL:
            self.assertAlmostEqual(cad_sub[s], bom_sub[s], delta=0.02 * bom_sub[s], msg=f"Subsystem {s} CAD vs BOM mass")

    def test_T3_07_spec_vs_full_cad_envelopes(self) -> None:
        manifest = load_cad_manifest()
        bmin, bmax = _global_cad_bbox(manifest)
        self.assertAlmostEqual(bmin[2], 0.0, delta=50.0)
        m01_min, m01_max = _subsystem_bbox("M01", manifest)
        w_y = m01_max[1] - m01_min[1]
        self.assertTrue(abs(w_y - 8713.0) <= 150.0 or abs(w_y - 9170.0) <= 150.0, f"Crawler width {w_y} mm")
        self.assertAlmostEqual(m01_max[0] - m01_min[0], 10170.0, delta=150.0)
        self.assertGreaterEqual(bmin[0], -9340.0 - 150.0)
        self.assertAlmostEqual(bmax[2], 16000.0, delta=500.0)

    def test_T3_08_spec_frames_vs_cad_pin_continuity(self) -> None:
        spec = load_master_spec()
        frames = get_spec_frames(spec)
        manifest = load_cad_manifest()

        x2, z2 = _extract_point_xz_m(frames["{2}"])
        x3, z3 = _extract_point_xz_m(frames["{3}"])
        x4, z4 = _extract_point_xz_m(frames["{4}"])
        x5, z5 = _extract_point_xz_m(frames["{5}"])
        x6, z6 = _extract_point_xz_m(frames["{6}"])
        x7a, z7a = _extract_point_xz_m(frames["{7a}"])
        x7b, z7b = _extract_point_xz_m(frames["{7b}"])

        dist_mm = math.hypot(x5 - x2, z5 - z2) * 1000.0
        ang_deg = math.degrees(math.atan2(z5 - z2, x5 - x2))
        self.assertAlmostEqual(dist_mm, 15500.0, delta=250.0)
        self.assertAlmostEqual(ang_deg, 45.0, delta=1.0)

        m03_min, m03_max = _subsystem_bbox("M03", manifest)
        m04_min, m04_max = _subsystem_bbox("M04", manifest)
        m05_min, m05_max = _subsystem_bbox("M05", manifest)
        m06_min, m06_max = _subsystem_bbox("M06", manifest)
        m07_min, m07_max = _subsystem_bbox("M07", manifest)

        for pt_mm, bmin, bmax, lbl in (
            ((x2 * 1000.0, z2 * 1000.0), m04_min, m04_max, "{2} in M04"),
            ((x5 * 1000.0, z5 * 1000.0), m04_min, m04_max, "{5} in M04"),
            ((x3 * 1000.0, z3 * 1000.0), m03_min, m03_max, "{3} in M03"),
            ((x4 * 1000.0, z4 * 1000.0), m05_min, m05_max, "{4} in M05"),
            ((x6 * 1000.0, z6 * 1000.0), m06_min, m06_max, "{6} in M06"),
            ((x7a * 1000.0, z7a * 1000.0), m07_min, m07_max, "{7a} in M07"),
            ((x7b * 1000.0, z7b * 1000.0), m07_min, m07_max, "{7b} in M07"),
        ):
            self.assertTrue(bmin[0] - 250.0 <= pt_mm[0] <= bmax[0] + 250.0, f"{lbl} X={pt_mm[0]} outside [{bmin[0]}, {bmax[0]}]")
            self.assertTrue(bmin[2] - 250.0 <= pt_mm[1] <= bmax[2] + 250.0, f"{lbl} Z={pt_mm[1]} outside [{bmin[2]}, {bmax[2]}]")

    def test_T3_09_cad_step_stl_glb_parity(self) -> None:
        manifest = load_cad_manifest()
        cmin, cmax = _global_cad_bbox(manifest)
        glb_i = inspect_glb(require_file("cad/wk20_assembly.glb"))
        node_blob = " ".join(glb_i["node_names"])
        for pid in CANONICAL_92_PART_IDS:
            self.assertIn(pid, node_blob, f"GLB missing named node for {pid}")

        stl_min = [float("inf"), float("inf"), float("inf")]
        stl_max = [float("-inf"), float("-inf"), float("-inf")]
        for pid in CANONICAL_92_PART_IDS:
            si = inspect_binary_stl(require_glob("cad/mesh", f"{pid}_*.stl", min_count=1)[0])
            for ax in range(3):
                stl_min[ax] = min(stl_min[ax], si["min"][ax])
                stl_max[ax] = max(stl_max[ax], si["max"][ax])

        scale = 1000.0 if (glb_i["max"][2] < 100.0 and cmax[2] > 1000.0) else 1.0
        for ax in range(3):
            span = max(100.0, cmax[ax] - cmin[ax])
            self.assertAlmostEqual(glb_i["min"][ax] * scale, cmin[ax], delta=0.01 * span + 50.0)
            self.assertAlmostEqual(glb_i["max"][ax] * scale, cmax[ax], delta=0.01 * span + 50.0)
            self.assertAlmostEqual(stl_min[ax], cmin[ax], delta=0.01 * span + 50.0)
            self.assertAlmostEqual(stl_max[ax], cmax[ax], delta=0.01 * span + 50.0)

    def test_T3_10_drawing_sheet_completeness(self) -> None:
        dm = load_drawings_manifest()
        dm_txt = json.dumps(dm)
        for i in range(9):
            self.assertIn(f"Sheet_0{i}", dm_txt)
            pdf = inspect_pdf(require_glob("drawings/sheets", f"Sheet_0{i}_*.pdf")[0])
            dxf = inspect_dxf(require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf")[0])
            svg = inspect_svg(require_glob("drawings/sheets", f"Sheet_0{i}_*.svg")[0])
            png = inspect_png(require_glob("drawings/sheets", f"Sheet_0{i}_*.png")[0])
            self.assertGreaterEqual(pdf["page_count"], 1)
            self.assertGreaterEqual(pdf["streams_ok"], 1)
            self.assertGreaterEqual(dxf["entity_count"], 10)
            self.assertGreaterEqual(dxf["dimension_count"], 3)
            self.assertGreaterEqual(svg["primitive_count"], 10)
            self.assertGreaterEqual(png["width"], 1600)
            self.assertGreaterEqual(png["height"], 800)
            self.assertGreater(png["std_luma"], 5.0)

    def test_T3_11_sheet00_ga_dimensions(self) -> None:
        dxf = inspect_dxf(require_glob("drawings/sheets", "Sheet_00_*.dxf")[0])
        svg = inspect_svg(require_glob("drawings/sheets", "Sheet_00_*.svg")[0])
        txt = (" ".join(dxf["texts"]) + " " + svg["texts_and_comments"]).upper()
        self.assertIn("WK-20", txt)
        for pats in (
            (r"\b15500\b", r"\b15\.50?\b"),
            (r"\b9700\b", r"\b9\.70?\b"),
            (r"\b10170\b", r"\b10\.17\b"),
            (r"\b21020\b", r"\b21\.02\b"),
            (r"\b16000\b", r"\b16\.00?\b"),
            (r"\b45(?:\.0)?\b",),
        ):
            self.assertTrue(any(re.search(p, txt) for p in pats), f"Missing GA dimension {pats}")

    def test_T3_12_subsystem_sheets_01_to_08_dims(self) -> None:
        checks = {
            1: ((r"\b7392\b", r"\b7\.392\b"), (r"\b8713\b", r"\b10170\b"), (r"ZGMN13", r"Q345D")),
            2: ((r"\b9340\b", r"\b9\.34\b"), (r"\b135\b", r"\b8530\b"), (r"Q345D", r"M02")),
            3: ((r"\b11000\b", r"\b11\.00?\b", r"\b12100\b"), (r"GANTRY",), (r"Q460D", r"M03")),
            4: ((r"\b15500\b", r"\b15\.50?\b"), (r"\b45(?:\.0)?\b",), (r"Q550D", r"Q460D")),
            5: ((r"\b9700\b", r"\b9696\b", r"\b11450\b", r"\b9\.70?\b"), (r"ZGMN13",), (r"Q550D", r"Q690D")),
            6: ((r"\b3600\b", r"\b3\.60?\b"), (r"\b20\s*M",), (r"NM400", r"ZGMN13")),
            7: ((r"\b600\b", r"\b1200\b"), (r"\b350\b",), (r"\b260\b", r"\b520\b")),
            8: ((r"\b2170\b", r"\b2\.17\b"), (r"\b58\b",), (r"1770", r"M08")),
        }
        for i, groups in checks.items():
            dxf = inspect_dxf(require_glob("drawings/sheets", f"Sheet_0{i}_*.dxf")[0])
            svg = inspect_svg(require_glob("drawings/sheets", f"Sheet_0{i}_*.svg")[0])
            txt = (" ".join(dxf["texts"]) + " " + svg["texts_and_comments"]).upper()
            for g in groups:
                self.assertTrue(any(re.search(p, txt) for p in g), f"Sheet_0{i} missing callout group {g}")
            assert_no_quarantine_violations(txt, f"Sheet_0{i}")

    def test_T3_13_journal_dossier_tex_pdf_parity(self) -> None:
        tex_p = require_file("docs/WK20_Engineering_Specification_Dossier.tex")
        pdf_p = require_file("docs/WK20_Engineering_Specification_Dossier.pdf")
        tex = tex_p.read_text(encoding="utf-8")
        pdf = inspect_pdf(pdf_p)
        self.assertGreaterEqual(pdf["page_count"], 8)
        self.assertGreaterEqual(pdf["size_bytes"], 50_000)
        self.assertTrue(pdf["has_text_ops"])
        self.assertGreaterEqual(pdf_p.stat().st_mtime + 2.0, tex_p.stat().st_mtime)
        for bad in ("TODO", "TBD", "??"):
            self.assertNotIn(bad, tex)
            self.assertFalse(bad in pdf["text_blob"], f"Found unresolved '{bad}' in PDF text_blob")
        for val in ("779", "792", "15.50", "9.70", "20", "36", "ASSUMP_"):
            self.assertIn(val, tex)
        low = tex.lower()
        for tok in ("kinematic", "inertia", "q345", "2300xpc", "\\begin{table"):
            self.assertIn(tok, low)
        assert_no_quarantine_violations(pdf["text_blob"], "WK20_Dossier.pdf")
        for m in re.findall(r"\\includegraphics(?:\[[^\]]*\])?\{([^}]+)\}", tex):
            target = (tex_p.parent / m).resolve()
            self.assertTrue(target.exists(), f"Missing \\includegraphics target: {target}")

    def test_T3_14_bom_cad_vs_sw_part_definitions(self) -> None:
        _, rows = load_bom()
        manifest = load_cad_manifest()
        sw = load_sw_package()
        sw_parts = _collect_part_ids_from_defs(sw["parts"])
        self.assertEqual(len(sw_parts), 92)
        self.assertEqual(set(sw_parts.keys()), set(CANONICAL_92_PART_IDS))
        for r in rows:
            pid = r["part_id"]
            self.assertIn(pid, sw_parts, f"BOM part {pid} missing in sw_part_definitions.json")
            self.assertIn(pid, manifest["parts_map"], f"BOM part {pid} missing in cad_manifest.json")
            sw_p = sw_parts[pid]
            sw_m = float(sw_p["mass_kg"])
            bom_m = float(r["total_mass_kg"])
            self.assertAlmostEqual(sw_m, bom_m, delta=max(1.0, 0.02 * bom_m))
            self.assertIn("dims_mm", sw_p)
            self.assertIn("origin_mm", sw_p)
            self.assertTrue(bool(sw_p.get("step_file")))

    def test_T3_15_materials_db_vs_sldmat_and_map(self) -> None:
        mats = load_materials_db()
        sw = load_sw_package()
        sld = inspect_sldmat(sw["sldmat_path"])
        mmap = sw["materials_map"].get("materials", sw["materials_map"])
        self.assertEqual(set(mmap.keys()), set(CANONICAL_92_PART_IDS))
        self.assertGreaterEqual(len(sld), 34)

        for mid, m in mats.items():
            sw_name = m["sw_material_name"]
            self.assertIn(sw_name, sld, f"Material {mid} ({sw_name}) missing from .sldmat")
            self.assertAlmostEqual(sld[sw_name]["DENS"], float(m["density_kg_m3"]), delta=0.02 * float(m["density_kg_m3"]))
            self.assertAlmostEqual(sld[sw_name]["EX"], float(m["E_GPa"]) * 1e9, delta=0.02 * float(m["E_GPa"]) * 1e9)
            if "NUXY" in sld[sw_name]:
                self.assertAlmostEqual(sld[sw_name]["NUXY"], float(m["nu"]), delta=0.02)
            if "SIGXT" in sld[sw_name]:
                self.assertAlmostEqual(sld[sw_name]["SIGXT"], float(m["uts_MPa"]) * 1e6, delta=0.02 * float(m["uts_MPa"]) * 1e6)
            if "SIGYLD" in sld[sw_name] and m["yield_MPa"] is not None:
                self.assertAlmostEqual(sld[sw_name]["SIGYLD"], float(m["yield_MPa"]) * 1e6, delta=0.02 * float(m["yield_MPa"]) * 1e6)

        for pid, entry in mmap.items():
            mid = entry["material_id"]
            self.assertIn(mid, mats)
            self.assertIn(entry["sw_material_name"], sld)

    def test_T3_16_spec_vs_sw_hierarchy_and_mates(self) -> None:
        spec = load_master_spec()
        sw = load_sw_package()
        sw_parts = _collect_part_ids_from_defs(sw["parts"])
        hier_ids = collect_part_ids_from_hierarchy(sw["hierarchy"])
        self.assertEqual(hier_ids, set(sw_parts.keys()))
        mates = sw["mates"].get("mates", sw["mates"].get("joints", []))
        self.assertGreaterEqual(len(mates), 8)
        m_txt = json.dumps(mates)
        for fid in ("{1}", "{2}", "{3}", "{4}", "{5}", "{6}"):
            self.assertIn(fid, m_txt)
        self.assertTrue("{7a}" in m_txt or "{7b}" in m_txt or "{7}" in m_txt)
        self.assertGreater(float(get_spec_working_ranges(spec)["L_boom_m"]), 0.0)

    def test_T3_17_sw_artifacts_vs_vba_com_scripts(self) -> None:
        sw = load_sw_package()
        guide_txt = sw["guide_path"].read_text(encoding="utf-8")
        for tok in ("M01", "M08", "92", "wk20_materials.sldmat"):
            self.assertIn(tok, guide_txt, f"AGENT_BUILD_GUIDE.md missing '{tok}'")
        bas_files = require_glob("solidworks/macros", "*.bas", min_count=1)
        py_files = require_glob("solidworks/macros", "*.py", min_count=1)
        bas_txt = ""
        for b in bas_files:
            inspect_vba_bas(b)
            bas_txt += b.read_text(encoding="utf-8") + "\n"
        py_txt = ""
        for p in py_files:
            inspect_python_syntax(p)
            py_txt += p.read_text(encoding="utf-8") + "\n"
        self.assertIn("SldWorks.Application", py_txt)
        self.assertIn("sw_part_definitions.json", py_txt)
        self.assertIn("wk20_materials.sldmat", py_txt)
        self.assertIn("M01", bas_txt)
        self.assertIn("M08", bas_txt)

    def test_T3_18_video_stream_and_contact_sheet(self) -> None:
        info = probe_video_ffmpeg(require_file("wk20_assembly_turntable.mp4"))
        self.assertEqual((info["width"], info["height"]), (1920, 1080))
        self.assertTrue(info["h264"] and info["yuv420p"])
        self.assertGreaterEqual(info["duration_s"], 20.0)
        self.assertGreaterEqual(info["fps"], 24.0)
        cs = inspect_png(require_file("video/frames/contact_sheet.png"))
        self.assertGreaterEqual(cs["width"], 1280)
        self.assertGreaterEqual(cs["height"], 720)
        self.assertGreater(cs["std_luma"], 5.0)

    def test_T3_19_video_framing_coverage(self) -> None:
        audit = audit_video_frames(require_file("wk20_assembly_turntable.mp4"), pcts=(0.0, 0.25, 0.50, 0.75, 0.95))
        for fstat in audit["frames"]:
            self.assertTrue(0.15 <= fstat["fg_w_ratio"] <= 1.0, f"fg_w_ratio={fstat['fg_w_ratio']}")
            self.assertTrue(0.15 <= fstat["fg_h_ratio"] <= 1.0, f"fg_h_ratio={fstat['fg_h_ratio']}")

    def test_T3_20_video_multi_angle_progression(self) -> None:
        audit = audit_video_frames(require_file("wk20_assembly_turntable.mp4"), pcts=(0.0, 0.25, 0.50, 0.75, 0.95))
        for d in audit["consecutive_l1"]:
            self.assertGreaterEqual(d, 2.0)
        self.assertGreaterEqual(audit["zero_vs_mid_l1"], 2.0)
