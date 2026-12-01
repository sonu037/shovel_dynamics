"""
Shared baselines, quarantine guards, schema normalizers, data loaders,
artifact inspectors, and engineering solvers for the TYHI WK-20 opaque-box
E2E test suite.

Authoritative sources:
- ORIGINAL_REQUEST.md (R1-R5)
- PROJECT.md (F1-F13, Interface Contracts 1-5)
- reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx
- structural/AUDIT_unsourced_parameters_2026-11-25.md (Quarantine Q1-Q12)
"""
from __future__ import annotations

import ast
import csv
import math
import os
import re
import shutil
import struct
import subprocess
import tempfile
import zlib
from collections import defaultdict, deque
from pathlib import Path
from typing import Any

import build123d as bd
import ezdxf
import numpy as np
import pygltflib
from ezdxf import bbox as ezbbox
from lxml import etree
from OCP.Bnd import Bnd_Box
from OCP.BRepBndLib import BRepBndLib
from OCP.BRepCheck import BRepCheck_Analyzer
from OCP.BRepExtrema import BRepExtrema_DistShapeShape
from OCP.BRepGProp import BRepGProp
from OCP.GProp import GProp_GProps
from OCP.IFSelect import IFSelect_RetDone
from OCP.STEPControl import STEPControl_Reader
from OCP.TopAbs import TopAbs_SHELL, TopAbs_SOLID
from OCP.TopExp import TopExp_Explorer
from PIL import Image

G_ACCEL = 9.80665

SUBSYSTEM_CANONICAL: dict[str, dict[str, Any]] = {
    "M01": {
        "name": "Undercarriage & Crawlers",
        "aliases": {
            "m01", "s01", "01", "undercarriage", "crawlers",
            "m01_undercarriage", "s01_undercarriage", "m01_undercarriage_crawlers",
        },
        "step_glob": "M01*.step",
        "sheet_glob": "Sheet_01_*",
    },
    "M02": {
        "name": "Revolving Frame & Machinery House",
        "aliases": {
            "m02", "s02", "02", "revolving", "revolving_frame", "house",
            "m02_revolving_frame", "s02_revolving_frame", "m02_revolving_frame_house",
        },
        "step_glob": "M02*.step",
        "sheet_glob": "Sheet_02_*",
    },
    "M03": {
        "name": "Gantry / A-Frame",
        "aliases": {"m03", "s03", "03", "gantry", "a_frame", "m03_gantry", "s03_gantry"},
        "step_glob": "M03*.step",
        "sheet_glob": "Sheet_03_*",
    },
    "M04": {
        "name": "Boom",
        "aliases": {"m04", "s04", "04", "boom", "m04_boom", "s04_boom"},
        "step_glob": "M04*.step",
        "sheet_glob": "Sheet_04_*",
    },
    "M05": {
        "name": "Dipper Handle",
        "aliases": {"m05", "s05", "05", "handle", "dipper_handle", "m05_dipper_handle", "s05_dipper_handle"},
        "step_glob": "M05*.step",
        "sheet_glob": "Sheet_05_*",
    },
    "M06": {
        "name": "Dipper / Bucket",
        "aliases": {
            "m06", "s06", "06", "dipper", "bucket", "m06_dipper", "m06_bucket",
            "s06_dipper", "m06_dipper_bucket",
        },
        "step_glob": "M06*.step",
        "sheet_glob": "Sheet_06_*",
    },
    "M07": {
        "name": "Hoist / Crowd / Swing / Propel Machinery",
        "aliases": {
            "m07", "s07", "07", "machinery", "drives", "m07_machinery",
            "s07_machinery", "m07_machinery_drives",
        },
        "step_glob": "M07*.step",
        "sheet_glob": "Sheet_07_*",
    },
    "M08": {
        "name": "Sheaves & Wire Ropes",
        "aliases": {
            "m08", "s08", "08", "sheaves", "wire_ropes", "sheaves_ropes",
            "m08_sheaves_ropes", "s08_sheaves_ropes",
        },
        "step_glob": "M08*.step",
        "sheet_glob": "Sheet_08_*",
    },
}

CANONICAL_SUBSYSTEM_COUNTS: dict[str, int] = {
    "M01": 16, "M02": 18, "M03": 5, "M04": 8,
    "M05": 9, "M06": 14, "M07": 14, "M08": 8,
}
CANONICAL_92_PART_IDS: list[str] = [
    f"{sub}-{idx:02d}"
    for sub, cnt in CANONICAL_SUBSYSTEM_COUNTS.items()
    for idx in range(1, cnt + 1)
]

REQUIRED_27_MATS: set[str] = {
    "MAT_Q345B", "MAT_Q345D", "MAT_Q345E", "MAT_Q460D", "MAT_Q550D", "MAT_Q690D",
    "MAT_NM400", "MAT_NM450", "MAT_ZGMN13", "MAT_ZGMN13CR2", "MAT_42CRMO", "MAT_40CR",
    "MAT_20CRMNTI", "MAT_ZG35CRMO", "MAT_ZG30CRNIMO", "MAT_ZG35SIMN", "MAT_ZG40MN2",
    "MAT_ZCUSN10P1", "MAT_ZCUAL10FE3", "MAT_SAE660", "MAT_ROPE_6X36_58_1770",
    "MAT_STRAND_GALV_ASTM_A586", "MAT_CU_T2", "MAT_FR4_INSULATION", "MAT_Q235B_CABINET",
    "MAT_BALLAST_HT200", "MAT_BALLAST_HEAVY_CONCRETE",
}
REQUIRED_COMPOSITE_MATS: set[str] = {
    "MAT_MOTOR_AC_CORE", "MAT_TRANSFORMER_DRY", "MAT_VFD_CABINET_ASSY",
    "MAT_AUX_MACH_SKID", "MAT_BALLAST_FE_CONC",
}
REQUIRED_EXTRA_MATS: set[str] = {"MAT_HT250", "MAT_ROPE_6X19_16_1770"}
ALL_34_MATS: set[str] = REQUIRED_27_MATS | REQUIRED_COMPOSITE_MATS | REQUIRED_EXTRA_MATS

VALID_NON_MACHINE_REFS: set[str] = {
    "ENGINEERING_STANDARD",
    "FIELD_PHOTO_SCALING",
    "CATALOG_SCALING",
    "OEM_SPEC_DERIVED",
}

BASELINE_V1: dict[str, Any] = {
    "model_name": "WK-20",
    "dipper_capacity_m3": 20.0,
    "payload_kg": 36000.0,
    "working_mass_1321_kg": 779000.0,
    "working_mass_1778_kg": 792000.0,
    "counterweight_kg": 135000.0,
    "ground_pressure_1321_kPa": 393.0,
    "ground_pressure_1778_kPa": 297.0,
    "gradeability_deg": 13.0,
    "crawler_length_m": 10.17,
    "crawler_width_1321_m": 8.713,
    "crawler_width_1778_m": 9.170,
    "track_gauge_m": 7.392,
    "contact_length_m": 7.36,
    "drive_clearance_m": 0.67,
    "boom_length_m": 15.50,
    "boom_angle_deg": 45.0,
    "sheave_dia_m": 2.17,
    "sheave_clear_height_m": 16.00,
    "sheave_clear_radius_m": 15.46,
    "handle_eff_length_m": 9.70,
    "handle_eff_length_mm": 9696.0,
    "tail_swing_radius_m": 9.34,
    "house_width_m": 8.53,
    "house_height_m": 7.30,
    "eye_height_m": 8.45,
    "max_dig_radius_m": 21.02,
    "max_cut_height_m": 13.54,
    "floor_dig_radius_m": 13.77,
    "max_dump_radius_m": 17.50,
    "max_dump_height_m": 9.07,
    "dump_radius_at_hmax_m": 17.30,
    "lip_width_m": 3.60,
    "num_teeth": 6,
    "tooth_pitch_mm": 680.0,
    "num_lip_shrouds": 5,
    "num_wing_shrouds": 2,
    "hoist_rope_dia_mm": 58.0,
    "hoist_rope_mbf_kN": 2124.0,
    "hoist_force_max_kN": 1540.0,
    "hoist_speed_max_ms": 1.58,
    "crowd_force_max_kN": 745.0,
    "crowd_speed_max_ms": 0.54,
    "drag_force_max_kN": 3734.0,
    "drag_speed_kmh": 1.25,
    "cycle_time_s": 30.0,
    "hoist_power_kw": 1200.0,
    "hoist_peak_kw": 1500.0,
    "crowd_power_kw": 350.0,
    "crowd_peak_kw": 437.5,
    "swing_power_kw": 520.0,
    "propel_power_kw": 900.0,
    "total_rated_power_kw": 2970.0,
    "total_peak_power_kw": 3712.5,
    "supply_kv": 6.6,
    "motor_vac": 690.0,
}

TOLERANCES: dict[str, float] = {
    "mass_rel": 0.02,
    "cad_bom_mass_rel": 0.02,
    "bbox_mm": 50.0,
    "pin_mm": 50.0,
    "envelope_m": 0.50,
    "sheave_m": 0.25,
    "pressure_rel": 0.02,
    "material_prop_rel": 0.02,
}

BOM_REQUIRED_COLS: list[str] = [
    "part_id", "subsystem_group", "parent_id", "name", "qty", "shape_type",
    "dim_L_mm", "dim_W_mm", "dim_H_mm", "dim_OD_mm", "dim_ID_mm", "wall_t_mm",
    "unit_mass_kg", "total_mass_kg", "cg_x_mm", "cg_y_mm", "cg_z_mm",
    "ixx_kgm2", "iyy_kgm2", "izz_kgm2", "material_id",
    "provenance_type", "provenance_detail", "assumption_id",
]

MAT_REQUIRED_FIELDS: list[str] = [
    "grade", "standard", "density_kg_m3", "E_GPa", "nu",
    "yield_MPa", "uts_MPa", "elongation_pct", "hardness",
    "charpy_J", "sw_material_name", "source_citation",
]

ASSUMP_REQUIRED_COLS: list[str] = [
    "assumption_id", "parameter", "value", "unit",
    "statement_assumed_X_from_Y", "baseline_ref_model",
    "ref_value", "scaling_rule", "source_citation",
]

# Quarantine Q1-Q12 rules + PROJECT.md:85-86
QUARANTINE_EXCLUSION_KEYS = {
    "quarantined_values_excluded",
    "rejected_values",
    "audit_exclusion",
    "rejected_quarantine_values",
    "quarantine_audit",
    "excluded_quarantine_values",
    "quarantine_guard",
    "quarantine_compliance",
    "migrated_corrections",
}

QUARANTINED_FILE_PATTERNS = [
    r"option_1b",
    r"option_1c",
    r"params_machine_b",
    r"machine_c_4100xpc",
    r"Volume_02_Chapter_06",
    r"study_notebook",
]

QUARANTINED_BOOM_LENGTHS_M = {20.5, 21.5, 20.726, 20.422, 20.4, 18.30, 16.76}
QUARANTINED_ROPE_MM = {52.0, 72.0, 69.88, 70.0, 73.0}
QUARANTINED_HOIST_KN = {2400.0, 2600.0, 1650.0}
QUARANTINED_CROWD_KN = {755.0, 800.0, 950.0, 1100.0}
QUARANTINED_WEIGHTS_T = {850.0, 860.0}
QUARANTINED_KT_VALS = {2.45, 2.80, 2.85, 2.50, 2.10, 2.00, 2.05, 3.00}
ALLOY_CAST_STEELS = {"zg35crmo", "zg30crnimo", "zg35simn", "zg40mn2"}

VALID_PROVENANCE_TYPES = {
    "PRIMARY", "DERIVED", "ASSUMED", "V", "D", "EST",
    "[V]", "[D]", "[EST]", "PRIMARY_CITED", "DERIVED_GEOM",
}
INVALID_PROVENANCE_TYPES = {"", "U", "[U]", "UNATTRIBUTED", "TBD", "TODO", "NONE", "N/A", "UNKNOWN"}

_VIDEO_AUDIT_CACHE: dict[tuple[str, int, int, tuple[float, ...]], dict[str, Any]] = {}


def get_target_dir() -> Path:
    env_dir = os.environ.get("WK20_E2E_TARGET")
    if env_dir:
        return Path(env_dir).resolve()
    return Path(__file__).resolve().parent.parent


def normalize_subsystem_id(raw: str) -> str:
    s = (raw or "").strip().lower().replace("-", "_").replace(" ", "_")
    for canon, info in SUBSYSTEM_CANONICAL.items():
        if s == canon.lower() or s in info["aliases"]:
            return canon
        if s.startswith(canon.lower() + "_") or s.startswith("s" + canon[1:] + "_"):
            return canon
    return raw.strip()


def require_file(rel_path: str | Path, min_bytes: int = 1, target_dir: Path | None = None) -> Path:
    base = target_dir or get_target_dir()
    p = base / rel_path
    if not p.exists() or not p.is_file():
        raise AssertionError(f"Required deliverable missing: {p}")
    sz = p.stat().st_size
    if sz < min_bytes:
        raise AssertionError(f"Required deliverable too small ({sz} < {min_bytes} B): {p}")
    return p


def require_glob(rel_dir: str | Path, pattern: str, min_count: int = 1, target_dir: Path | None = None) -> list[Path]:
    base = target_dir or get_target_dir()
    d = base / rel_dir
    if not d.exists() or not d.is_dir():
        raise AssertionError(f"Required directory missing: {d}")
    matches = sorted(p for p in d.glob(pattern) if p.is_file() and p.stat().st_size > 0)
    if len(matches) < min_count:
        raise AssertionError(f"Expected >= {min_count} files matching '{pattern}' in {d}, found {len(matches)}")
    return matches


# ---------------------------------------------------------------------------
# Schema Unwrapping & Compatibility Accessors (v2.0-leaf-envelope + aliases)
# ---------------------------------------------------------------------------

def unwrap_val(node: Any) -> Any:
    """Recursively unwrap canonical v2.0 leaf envelopes {'value': ..., 'unit': ...}."""
    cur = node
    seen = 0
    while isinstance(cur, dict) and "value" in cur and seen < 8:
        cur = cur["value"]
        seen += 1
    return cur


def _extract_num(val: Any) -> float | None:
    cur = unwrap_val(val)
    if isinstance(cur, (int, float)) and not isinstance(cur, bool):
        return float(cur)
    if isinstance(cur, dict):
        for k in ("value", "nominal", "nom", "val", "amount", "kg", "m", "mm", "kW", "kN", "kPa", "deg"):
            if k in cur:
                sub = unwrap_val(cur[k])
                if isinstance(sub, (int, float)) and not isinstance(sub, bool):
                    return float(sub)
    return None


def _get_by_dotted_path(obj: Any, path: str) -> Any:
    cur = obj
    for part in path.split("."):
        if isinstance(cur, dict) and part in cur:
            cur = cur[part]
        else:
            return None
    return cur


def get_spec_val(spec: dict[str, Any], paths: list[str] | tuple[str, ...], fallback: Any = None) -> Any:
    """
    Resolve the first matching dotted path in `spec` and unwrap `{value, ...}` envelopes.
    Raises KeyError if none match and `fallback` is None.
    """
    for p in paths:
        raw = _get_by_dotted_path(spec, p)
        if raw is not None:
            return unwrap_val(raw)
    if fallback is not None:
        return fallback
    raise KeyError(f"None of spec paths {list(paths)} found in wk20_master_spec.json")


def _material_allows_null_yield(mat_dict: dict[str, Any]) -> bool:
    txt = " ".join(
        str(mat_dict.get(k, "")).lower()
        for k in ("category", "grade", "standard", "sw_material_name")
    )
    markers = (
        "brittle", "grey cast iron", "cast iron", "ht200", "ht250",
        "concrete", "ballast", "insulation", "laminate", "fr-4", "fr4",
        "composite", "epoxy",
    )
    return any(m in txt for m in markers)


def assert_no_nan_or_none(
    obj: Any,
    path: str = "root",
    parent: dict[str, Any] | None = None,
    key: str | None = None,
) -> None:
    """
    Provenance-aware strict NaN/Inf/None/placeholder checker.
    Permits None ONLY for:
      - `assumption_id` when sibling `provenance_type` is PRIMARY or DERIVED
      - `yield_MPa` or `elongation_pct` on legitimate non-yielding/brittle/composite materials
    """
    if obj is None:
        if key == "assumption_id" and isinstance(parent, dict):
            pt = str(parent.get("provenance_type", "")).strip().upper()
            if pt in {"PRIMARY", "DERIVED"}:
                return
        if key in {"yield_MPa", "elongation_pct"} and isinstance(parent, dict) and "density_kg_m3" in parent:
            if _material_allows_null_yield(parent):
                return
        raise AssertionError(f"Unexpected null/None at {path}")
    if isinstance(obj, float) and (math.isnan(obj) or math.isinf(obj)):
        raise AssertionError(f"Unexpected NaN/Inf at {path}")
    if isinstance(obj, str):
        tok = obj.strip().upper()
        if tok in {"TBD", "TODO", "NAN", "INF", "NONE", "UNATTRIBUTED"}:
            raise AssertionError(f"Placeholder/invalid token '{obj}' at {path}")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            if str(k).lower() in QUARANTINE_EXCLUSION_KEYS:
                continue
            assert_no_nan_or_none(v, f"{path}.{k}", parent=obj, key=str(k))
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            assert_no_nan_or_none(v, f"{path}[{i}]", parent=None, key=None)


def get_spec_frames(spec: dict[str, Any]) -> dict[str, dict[str, Any]]:
    """
    Return normalized coordinate frames supporting both canonical v2.0
    `coordinate_frames` (F0_ground_center..F7b_swing_pinions) and `frames` ({0}..{7b}).
    """
    raw = spec.get("coordinate_frames")
    if not isinstance(raw, dict):
        raw = spec.get("frames")
    if not isinstance(raw, dict):
        raise KeyError("Master spec missing 'coordinate_frames' or 'frames'")

    out: dict[str, dict[str, Any]] = {}
    for k, v in raw.items():
        if not isinstance(v, dict):
            continue
        out[k] = v
        fid = str(v.get("frame_id", "")).strip()
        if fid:
            out[fid] = v
            out[fid.strip("{}")] = v
        # Map canonical key prefixes like F0_ground_center -> {0}, F7a_hoist_drum -> {7a}
        m = re.match(r"^(?:\{)?(F?(\d+[ab]?))(?:_|\}|$)", str(k), re.IGNORECASE)
        if m:
            idx = m.group(2).lower()
            out.setdefault(f"{{{idx}}}", v)
            out.setdefault(idx, v)
            out.setdefault(f"F{idx}", v)
    return out


def get_spec_drives(spec: dict[str, Any]) -> dict[str, Any]:
    """
    Normalize `electrical_and_drives` (v2.0) and `drives` (alias) into a unified dict.
    """
    raw = spec.get("electrical_and_drives")
    if not isinstance(raw, dict):
        raw = spec.get("drives")
    if not isinstance(raw, dict):
        raise KeyError("Master spec missing 'electrical_and_drives' or 'drives'")

    wr = spec.get("working_ranges", {}) if isinstance(spec.get("working_ranges"), dict) else {}
    out: dict[str, Any] = dict(raw)

    if "hoist_drive" in raw and isinstance(raw["hoist_drive"], dict):
        hd = raw["hoist_drive"]
        cnt = _extract_num(hd.get("motor_count")) or 0.0
        p_each = _extract_num(hd.get("rated_power_each_kW")) or 0.0
        pk_each = _extract_num(hd.get("peak_power_each_kW")) or 0.0
        out.setdefault("hoist_power_kw", cnt * p_each)
        out.setdefault("hoist_peak_kw", cnt * pk_each)
        out.setdefault("motor_oem", hd.get("motor_make", ""))
        out.setdefault("hoist_motor_model", hd.get("motor_model", ""))
    elif "hoist_power_kw" in raw:
        out["hoist_power_kw"] = _extract_num(raw.get("hoist_power_kw"))
        out["hoist_peak_kw"] = _extract_num(raw.get("hoist_peak_kw"))

    if "crowd_drive" in raw and isinstance(raw["crowd_drive"], dict):
        cd = raw["crowd_drive"]
        cnt = _extract_num(cd.get("motor_count"))
        if cnt is None:
            raise KeyError("Master spec 'crowd_drive' missing 'motor_count'")
        r_kw = _extract_num(cd.get("rated_power_kW"))
        pk_kw = _extract_num(cd.get("peak_power_kW"))
        if r_kw is None or pk_kw is None:
            raise KeyError("Master spec 'crowd_drive' missing 'rated_power_kW' or 'peak_power_kW'")
        out.setdefault("crowd_power_kw", cnt * r_kw)
        out.setdefault("crowd_peak_kw", cnt * pk_kw)
    elif "crowd_power_kw" in raw:
        out["crowd_power_kw"] = _extract_num(raw.get("crowd_power_kw"))
        out["crowd_peak_kw"] = _extract_num(raw.get("crowd_peak_kw"))

    if "swing_drive" in raw and isinstance(raw["swing_drive"], dict):
        sd = raw["swing_drive"]
        cnt = _extract_num(sd.get("motor_count")) or 0.0
        out.setdefault("swing_power_kw", cnt * (_extract_num(sd.get("rated_power_each_kW")) or 0.0))
        out.setdefault("swing_peak_kw", cnt * (_extract_num(sd.get("peak_power_each_kW")) or 0.0))
    elif "swing_power_kw" in raw:
        out["swing_power_kw"] = _extract_num(raw.get("swing_power_kw"))

    if "propel_drive" in raw and isinstance(raw["propel_drive"], dict):
        pd = raw["propel_drive"]
        cnt = _extract_num(pd.get("motor_count")) or 0.0
        out.setdefault("propel_power_kw", cnt * (_extract_num(pd.get("rated_power_each_kW")) or 0.0))
        out.setdefault("propel_peak_kw", cnt * (_extract_num(pd.get("peak_power_each_kW")) or 0.0))
    elif "propel_power_kw" in raw:
        out["propel_power_kw"] = _extract_num(raw.get("propel_power_kw"))

    # Forces & speeds may reside in working_ranges (v2.0) or drives (alias)
    for out_k, raw_k, wr_k in (
        ("hoist_force_max_kN", "hoist_force_max_kN", "max_hoist_force_kN"),
        ("hoist_speed_max_ms", "hoist_speed_max_ms", "max_hoist_speed_m_per_s"),
        ("crowd_force_max_kN", "crowd_force_max_kN", "max_crowd_force_kN"),
        ("crowd_speed_max_ms", "crowd_speed_max_ms", "max_crowd_speed_m_per_s"),
        ("drag_force_max_kN", "drag_force_max_kN", "max_crawler_dragging_force_kN"),
        ("propel_speed_kmh", "propel_speed_kmh", "max_propel_speed_km_per_h"),
    ):
        val = _extract_num(raw.get(raw_k))
        if val is None:
            val = _extract_num(wr.get(wr_k))
        if val is not None:
            out[out_k] = val

    if "supply_kv" not in out:
        sv = _extract_num(raw.get("supply_voltage_nominal_kV"))
        if sv is not None:
            out["supply_kv"] = sv
    if "motor_vac" not in out:
        mv = _extract_num(raw.get("motor_bus_voltage_VAC"))
        if mv is not None:
            out["motor_vac"] = mv
    if "vfd" not in out and "vfd_architecture" in raw:
        out["vfd"] = raw["vfd_architecture"]
    if "total_rated_power_kw" not in out:
        tot = sum(
            float(out[k]) for k in ("hoist_power_kw", "crowd_power_kw", "swing_power_kw", "propel_power_kw")
            if isinstance(out.get(k), (int, float))
        )
        if tot > 0:
            out["total_rated_power_kw"] = tot
    return out


def get_spec_mass_summary(spec: dict[str, Any]) -> dict[str, Any]:
    """
    Normalize `mass_budget_summary` (v2.0) and `mass_summary` (alias).
    """
    raw = spec.get("mass_budget_summary")
    if not isinstance(raw, dict):
        raw = spec.get("mass_summary")
    if not isinstance(raw, dict):
        raise KeyError("Master spec missing 'mass_budget_summary' or 'mass_summary'")

    mo = spec.get("machine_overview", {}) if isinstance(spec.get("machine_overview"), dict) else {}
    out: dict[str, Any] = dict(raw)

    def _pick_num(d: dict[str, Any], keys: tuple[str, ...]) -> float | None:
        for k in keys:
            if k in d:
                n = _extract_num(d[k])
                if n is not None:
                    return n
        return None

    m1321 = _pick_num(raw, ("oem_target_1321mm_kg", "working_mass_1321_kg")) or _pick_num(mo, ("operating_mass_1321mm_kg",))
    m1778 = _pick_num(raw, ("oem_target_1778mm_kg", "working_mass_1778_kg")) or _pick_num(mo, ("operating_mass_1778mm_kg",))
    cwt = _pick_num(raw, ("counterweight_ballast_kg", "counterweight_kg")) or _pick_num(mo, ("counterweight_mass_kg",))
    p1321 = _pick_num(raw, ("ground_pressure_1321_kPa",)) or _pick_num(mo, ("ground_pressure_1321mm_kpa",))
    p1778 = _pick_num(raw, ("ground_pressure_1778_kPa",)) or _pick_num(mo, ("ground_pressure_1778mm_kpa",))

    if m1321 is not None:
        out["working_mass_1321_kg"] = m1321
    if m1778 is not None:
        out["working_mass_1778_kg"] = m1778
    if cwt is not None:
        out["counterweight_kg"] = cwt
    if p1321 is not None:
        out["ground_pressure_1321_kPa"] = p1321
    if p1778 is not None:
        out["ground_pressure_1778_kPa"] = p1778
    if "bom_sum_1321mm_kg" in raw:
        out["bom_sum_1321mm_kg"] = _extract_num(raw["bom_sum_1321mm_kg"])
    if "bom_sum_1778mm_kg" in raw:
        out["bom_sum_1778mm_kg"] = _extract_num(raw["bom_sum_1778mm_kg"])
    if "shoe_1778_mass_delta_kg" in raw:
        out["shoe_1778_mass_delta_kg"] = _extract_num(raw["shoe_1778_mass_delta_kg"])
    if "overall_empty_cg_F0_mm" in raw:
        out["overall_empty_cg_F0_mm"] = unwrap_val(raw["overall_empty_cg_F0_mm"])

    subs_raw = raw.get("subsystem_masses_kg") or raw.get("subsystems_kg") or {}
    subs_norm: dict[str, float] = {}
    if isinstance(subs_raw, dict):
        for k, v in subs_raw.items():
            n = _extract_num(v)
            if n is not None:
                subs_norm[normalize_subsystem_id(k)] = n
    out["subsystems_kg"] = subs_norm
    return out


def get_spec_working_ranges(spec: dict[str, Any]) -> dict[str, Any]:
    """
    Collect and unwrap canonical working-range, geometry, and kinematic parameters
    across `working_ranges`, `machine_overview`, `kinematics`, and `subsystems`.
    """
    out: dict[str, Any] = {}
    wr = spec.get("working_ranges", {}) if isinstance(spec.get("working_ranges"), dict) else {}
    mo = spec.get("machine_overview", {}) if isinstance(spec.get("machine_overview"), dict) else {}
    kin = spec.get("kinematics", {}) if isinstance(spec.get("kinematics"), dict) else {}
    kp = kin.get("parameters", {}) if isinstance(kin.get("parameters"), dict) else {}
    jnt = kin.get("joint_definitions", {}) if isinstance(kin.get("joint_definitions"), dict) else {}
    subs = spec.get("subsystems", {}) if isinstance(spec.get("subsystems"), dict) else {}

    m01 = subs.get("M01_undercarriage_crawlers", {})
    m04 = subs.get("M04_boom", {})
    m05 = subs.get("M05_dipper_handle", {})
    m06 = subs.get("M06_dipper_bucket", {})
    m08 = subs.get("M08_sheaves_ropes", {})

    mapping: dict[str, list[tuple[dict[str, Any], str]]] = {
        "L_boom_m": [(kp, "boom_length_m"), (m04, "boom_length_m"), (wr, "L_boom_m")],
        "theta_boom_deg": [(kp, "boom_angle_deg"), (wr, "theta_boom_deg")],
        "L_b1_m": [(kp, "shipper_station_L_b1_m"), (wr, "L_b1_m")],
        "L_handle_eff_m": [(kp, "effective_handle_length_m"), (m05, "effective_length_m"), (wr, "L_handle_eff_m")],
        "L_handle_overall_m": [(kp, "overall_handle_length_m"), (m05, "overall_length_m"), (wr, "L_handle_overall_m")],
        "D_sheave_m": [(m08, "boom_point_sheave_diameter_m"), (wr, "D_sheave_m")],
        "sheave_clear_height_m": [(wr, "boom_point_sheave_clearance_height_m"), (wr, "H_sheave_clear")],
        "sheave_clear_radius_m": [(wr, "boom_point_sheave_clearance_radius_m"), (wr, "R_sheave_clear")],
        "dipper_capacity_m3": [(mo, "dipper_capacity_rated_m3"), (m06, "rated_capacity_m3"), (wr, "dipper_capacity_m3")],
        "payload_kg": [(mo, "rated_payload_kg"), (wr, "payload_kg")],
        "max_dig_radius_m": [(wr, "max_digging_radius_m"), (wr, "max_dig_radius_m")],
        "max_cut_height_m": [(wr, "max_height_of_cut_m"), (wr, "max_cut_height_m")],
        "floor_dig_radius_m": [(wr, "floor_level_digging_radius_m"), (wr, "floor_dig_radius_m")],
        "max_dump_radius_m": [(wr, "max_dumping_radius_m"), (wr, "max_dump_radius_m")],
        "max_dump_height_m": [(wr, "max_dumping_height_door_open_m"), (wr, "max_dump_height_m")],
        "dump_radius_at_hmax_m": [(wr, "dumping_radius_at_max_height_m"), (wr, "dump_radius_at_hmax_m")],
        "tail_swing_radius_m": [(mo, "rear_end_tail_swing_radius_m"), (wr, "tail_swing_radius_m")],
        "house_width_m": [(mo, "main_house_width_m"), (wr, "house_width_m")],
        "house_height_m": [(mo, "main_house_roof_height_m"), (wr, "house_height_m")],
        "eye_height_m": [(mo, "operator_eye_height_m"), (wr, "eye_height_m")],
        "gradeability_deg": [(mo, "max_gradeability_deg"), (wr, "gradeability_deg")],
        "cycle_time_s": [(mo, "rated_cycle_time_90deg_s"), (wr, "cycle_time_s")],
        "crawler_length_m": [(m01, "crawler_overall_length_m"), (wr, "crawler_length_m")],
        "crawler_width_1321_m": [(m01, "crawler_overall_width_1321mm_m"), (wr, "crawler_width_1321_m")],
        "crawler_width_1778_m": [(m01, "crawler_overall_width_1778mm_m"), (wr, "crawler_width_1778_m")],
        "track_gauge_m": [(m01, "track_centerline_gauge_m"), (wr, "track_gauge_m")],
        "contact_length_m": [(m01, "effective_ground_contact_length_m"), (wr, "contact_length_m")],
        "drive_clearance_m": [(m01, "drive_ground_clearance_m"), (wr, "drive_clearance_m")],
        "lip_width_m": [(m06, "cutting_lip_width_m"), (wr, "lip_width_m")],
        "num_teeth": [(m06, "tooth_count"), (wr, "num_teeth")],
        "tooth_pitch_mm": [(m06, "tooth_pitch_mm"), (wr, "tooth_pitch_mm")],
        "num_lip_shrouds": [(m06, "lip_shroud_count"), (wr, "num_lip_shrouds")],
        "num_wing_shrouds": [(m06, "wing_shroud_count"), (wr, "num_wing_shrouds")],
        "hoist_rope_dia_mm": [(m08, "hoist_rope_diameter_mm"), (wr, "hoist_rope_dia_mm")],
        "nominal_pose_d4_m": [(kp, "nominal_pose_d4_m"), (wr, "d4_nominal_m")],
        "dipper_tooth_offset_x_rel_m": [(kp, "dipper_tooth_offset_x_rel_m")],
        "dipper_tooth_offset_z_rel_m": [(kp, "dipper_tooth_offset_z_rel_m")],
        "dipper_bail_offset_x_rel_m": [(kp, "dipper_bail_offset_x_rel_m")],
        "dipper_bail_offset_z_rel_m": [(kp, "dipper_bail_offset_z_rel_m")],
        "dipper_dump_offset_x_rel_m": [(kp, "dipper_dump_offset_x_rel_m")],
        "dipper_door_drop_z_rel_m": [(kp, "dipper_door_drop_z_rel_m")],
    }
    for out_k, candidates in mapping.items():
        for src_dict, src_k in candidates:
            if isinstance(src_dict, dict) and src_k in src_dict:
                val = unwrap_val(src_dict[src_k])
                if val is not None:
                    out[out_k] = val
                    break

    # Joint limits
    q3_lim = unwrap_val((jnt.get("J2_saddle_pitch") or {}).get("limits_deg")) if isinstance(jnt, dict) else None
    if isinstance(q3_lim, (list, tuple)) and len(q3_lim) == 2:
        out["q3_min_deg"] = float(q3_lim[0])
        out["q3_max_deg"] = float(q3_lim[1])
    else:
        for k in ("q3_min_deg", "q3_max_deg"):
            if k in wr:
                out[k] = _extract_num(wr[k])

    d4_lim = unwrap_val((jnt.get("J3_crowd_extension") or {}).get("limits_m")) if isinstance(jnt, dict) else None
    if isinstance(d4_lim, (list, tuple)) and len(d4_lim) == 2:
        out["d4_min_m"] = float(d4_lim[0])
        out["d4_max_m"] = float(d4_lim[1])
    else:
        for k in ("d4_min_m", "d4_max_m"):
            if k in wr:
                out[k] = _extract_num(wr[k])

    return out


# ---------------------------------------------------------------------------
# Quarantine Guard
# ---------------------------------------------------------------------------

def _approx_in(val: float, targets: set[float], tol: float = 1e-3) -> bool:
    return any(abs(val - t) <= tol for t in targets)


def scan_quarantine_violations(obj_or_text: Any, context: str = "artifact") -> list[str]:
    """
    Scan JSON dicts, lists, or text strings for Q1-Q12 & PROJECT.md:85-86 quarantine contamination.
    Explicit quarantine-exclusion subtrees and explicit exclusion lines in text are skipped.
    """
    violations: list[str] = []
    _excl_markers = ("quarantin", "rejected", "excluded", "forbidden", "must not", "do not use", "not used", "replaced")

    def _scan_text_line(line: str, loc_label: str) -> None:
        low = line.lower()
        if any(marker in low for marker in _excl_markers):
            return
        for pat in QUARANTINED_FILE_PATTERNS:
            if re.search(pat, line, re.IGNORECASE):
                violations.append(f"[{loc_label}] Q12 quarantined reference '{pat}': {line.strip()[:120]}")
        if "zlsc-800" in low:
            violations.append(f"[{loc_label}] Q11 quarantined ZLSC-800/6.6")
        if re.search(r"\b62(?:\.0)?\s*(?:deg|°)\b", low) and ("drum" in low or "rope" in low):
            violations.append(f"[{loc_label}] Q5 quarantined 62 deg drum angle")
        if (
            re.search(r"(?:20\.50?|21\.50?)\s*m\b[^.\n]{0,35}\bboom\b|\bboom\b[^.\n]{0,35}(?:20\.50?|21\.50?)\s*m\b", low)
            and "wk-20c" not in low
            and not re.search(r"\bdig(?:ging)?\s+(?:radius|reach|depth)\b", low)
        ):
            violations.append(f"[{loc_label}] Q1 quarantined boom length in text: {line.strip()[:120]}")
        if re.search(r"\b(?:52|72)\s*mm\b[^.\n]{0,35}(?:hoist|wire)\s*rope|(?:hoist|wire)\s*rope[^.\n]{0,35}\b(?:52|72)\s*mm\b", low):
            violations.append(f"[{loc_label}] Q7 quarantined hoist rope diameter in text: {line.strip()[:120]}")
        if re.search(r"2\s*[x×]\s*700\s*kw|700\s*kw[^.\n]{0,25}hoist", low):
            violations.append(f"[{loc_label}] WK-35 700 kW hoist motor in text: {line.strip()[:120]}")
        if re.search(r"(?:40\s*[-–]\s*45|45)\s*t\b[^.\n]{0,25}payload", low) and not any(k in low for k in ("wk-20c", "wk-20a", "2300xpc", "7295")):
            violations.append(f"[{loc_label}] Quarantined 40-45 t standard WK-20 payload in text: {line.strip()[:120]}")

    if isinstance(obj_or_text, (dict, list)):
        def _walk(node: Any, path: str) -> None:
            if isinstance(node, dict):
                # Check WK-35 hoist/crowd motor power signatures on motor drive dicts
                kl_keys = {str(k).lower(): v for k, v in node.items()}
                if "hoist_drive" in path.lower():
                    p_each = _extract_num(kl_keys.get("rated_power_each_kw"))
                    if p_each is not None and abs(p_each - 700.0) <= 5.0:
                        violations.append(f"[{context}] WK-35 700 kW hoist motor at {path}")
                if "crowd_drive" in path.lower():
                    p_c = _extract_num(kl_keys.get("rated_power_kw"))
                    if p_c is not None and abs(p_c - 400.0) <= 5.0:
                        violations.append(f"[{context}] WK-35 400 kW crowd motor at {path}")

                for k, v in node.items():
                    kl = str(k).lower()
                    if kl in QUARANTINE_EXCLUSION_KEYS:
                        continue
                    if kl in {"variants", "class_comparison", "peer_machines", "reference_machines"}:
                        _walk_paths_only(v, f"{path}.{k}")
                        continue
                    num = _extract_num(v)
                    if num is not None:
                        if any(t in kl for t in ("boom_len", "l_boom")) and (_approx_in(num, QUARANTINED_BOOM_LENGTHS_M, 0.05) or _approx_in(num, {x * 1000 for x in QUARANTINED_BOOM_LENGTHS_M}, 50.0)):
                            violations.append(f"[{context}] Q1 quarantined boom length {num} at {path}.{k}")
                        if any(t in kl for t in ("rope_dia", "d_rope", "hoist_rope")) and ("diameter" in kl or "dia" in kl or "d_rope" in kl) and _approx_in(num, QUARANTINED_ROPE_MM, 0.1):
                            violations.append(f"[{context}] Q7 quarantined hoist rope dia {num} at {path}.{k}")
                        if "drum_angle" in kl and abs(num - 62.0) <= 0.1:
                            violations.append(f"[{context}] Q5 quarantined drum angle 62 deg at {path}.{k}")
                        if ("hoist_force" in kl or "f_hoist" in kl) and _approx_in(num, QUARANTINED_HOIST_KN, 5.0):
                            violations.append(f"[{context}] Q9 quarantined hoist force {num} kN at {path}.{k}")
                        if ("crowd_force" in kl or "f_crowd" in kl) and _approx_in(num, QUARANTINED_CROWD_KN, 5.0):
                            violations.append(f"[{context}] Q9 quarantined crowd force {num} kN at {path}.{k}")
                        if ("working_weight" in kl or "working_mass" in kl or "operating_weight" in kl or "operating_mass" in kl) and (_approx_in(num, QUARANTINED_WEIGHTS_T, 0.5) or _approx_in(num, {w * 1000 for w in QUARANTINED_WEIGHTS_T}, 500.0)):
                            violations.append(f"[{context}] Q8 quarantined operating weight {num} at {path}.{k}")
                        if "payload" in kl and (_approx_in(num, {40.0, 45.0, 55.0, 40000.0, 45000.0, 55000.0}, 0.5)):
                            violations.append(f"[{context}] Q8 quarantined standard WK-20 payload {num} at {path}.{k}")
                        if kl in {"hoist_power_kw", "hoist_power"} and abs(num - 1400.0) <= 5.0:
                            violations.append(f"[{context}] WK-35 2x700=1400 kW hoist power at {path}.{k}")
                        if kl in {"kt", "k_t", "kappa_y_b", "kappa_z_b"} and _approx_in(num, QUARANTINED_KT_VALS | {0.45, 0.35}, 1e-3):
                            violations.append(f"[{context}] Q6 quarantined Kt/shear factor {num} at {path}.{k}")
                    if isinstance(v, str):
                        for subline in v.splitlines():
                            _scan_text_line(subline, f"{context}:{path}.{k}")
                    _walk(v, f"{path}.{k}")
            elif isinstance(node, list):
                for i, item in enumerate(node):
                    _walk(item, f"{path}[{i}]")

        def _walk_paths_only(node: Any, path: str) -> None:
            if isinstance(node, dict):
                for k, v in node.items():
                    if str(k).lower() in QUARANTINE_EXCLUSION_KEYS:
                        continue
                    _walk_paths_only(v, f"{path}.{k}")
            elif isinstance(node, list):
                for i, item in enumerate(node):
                    _walk_paths_only(item, f"{path}[{i}]")
            elif isinstance(node, str):
                for pat in QUARANTINED_FILE_PATTERNS:
                    if re.search(pat, node, re.IGNORECASE):
                        violations.append(f"[{context}] Q12 quarantined file reference '{pat}' at {path}")

        _walk(obj_or_text, "root")
        return violations

    text = str(obj_or_text)
    in_quarantine_block = False
    for lineno, line in enumerate(text.splitlines(), 1):
        low = line.lower()
        if re.match(r"^\s*(?:#{1,4}\s*|\\section\*?\{|\\subsection\*?\{).*quarantin", low):
            in_quarantine_block = True
            continue
        if in_quarantine_block and re.match(r"^\s*(?:#{1,3}\s*|\\section\*?\{)", low) and "quarantin" not in low:
            in_quarantine_block = False
        if in_quarantine_block:
            continue
        _scan_text_line(line, f"{context}:{lineno}")
    return violations


def assert_no_quarantine_violations(obj_or_text: Any, context: str = "artifact") -> None:
    hits = scan_quarantine_violations(obj_or_text, context=context)
    if hits:
        raise AssertionError("Quarantine guard violation(s):\n  " + "\n  ".join(hits[:15]))


# ---------------------------------------------------------------------------
# Loaders
# ---------------------------------------------------------------------------

def load_master_spec(target_dir: Path | None = None) -> dict[str, Any]:
    import json
    p = require_file("spec/wk20_master_spec.json", target_dir=target_dir)
    return json.loads(p.read_text(encoding="utf-8"))


def load_bom(target_dir: Path | None = None) -> tuple[list[str], list[dict[str, str]]]:
    p = require_file("spec/wk20_bom.csv", target_dir=target_dir)
    with p.open(newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        cols = list(reader.fieldnames or [])
        rows = list(reader)
    if not rows:
        raise AssertionError("spec/wk20_bom.csv has 0 rows")
    return cols, rows


def load_materials_db(target_dir: Path | None = None) -> dict[str, dict[str, Any]]:
    import json
    p = require_file("spec/wk20_materials_db.json", target_dir=target_dir)
    raw = json.loads(p.read_text(encoding="utf-8"))
    if isinstance(raw, dict) and "materials" in raw and isinstance(raw["materials"], dict):
        return raw["materials"]
    if not isinstance(raw, dict) or not raw:
        raise AssertionError("spec/wk20_materials_db.json must be a non-empty JSON object keyed by material_id")
    return raw


def load_materials_csv(target_dir: Path | None = None) -> list[dict[str, str]]:
    p = require_file("spec/wk20_materials_db.csv", target_dir=target_dir)
    with p.open(newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        raise AssertionError("spec/wk20_materials_db.csv has 0 rows")
    return rows


def load_class_comparison(target_dir: Path | None = None) -> list[dict[str, str]]:
    p = require_file("spec/wk20_class_comparison.csv", target_dir=target_dir)
    with p.open(newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if not rows:
        raise AssertionError("spec/wk20_class_comparison.csv has 0 rows")
    return rows


def load_assumptions(target_dir: Path | None = None) -> tuple[list[str], list[dict[str, str]]]:
    p = require_file("spec/wk20_assumption_log.csv", target_dir=target_dir)
    with p.open(newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        cols = list(reader.fieldnames or [])
        rows = list(reader)
    if not rows:
        raise AssertionError("spec/wk20_assumption_log.csv has 0 rows")
    return cols, rows


def normalize_cad_manifest(raw: dict[str, Any]) -> dict[str, Any]:
    """
    Normalize cad_manifest.json supporting Contract 2 (`parts` dict or list,
    `cad_mass_kg`/`volume_m3`/`bbox_mm`/`cg_mm`/`inertia_tensor_kg_m2`) and legacy shapes.
    """
    out = dict(raw)
    parts_raw = raw.get("parts")
    parts_map: dict[str, dict[str, Any]] = {}
    if isinstance(parts_raw, dict):
        for k, v in parts_raw.items():
            if isinstance(v, dict):
                pid = str(v.get("part_id", k))
                parts_map[pid] = dict(v)
    elif isinstance(parts_raw, list):
        for item in parts_raw:
            if isinstance(item, dict) and "part_id" in item:
                parts_map[str(item["part_id"])] = dict(item)

    # Also collect from subsystems list if parts top-level is absent
    subs_raw = raw.get("subsystems")
    subs_map: dict[str, dict[str, Any]] = {}
    if isinstance(subs_raw, dict):
        for k, v in subs_raw.items():
            if isinstance(v, dict):
                subs_map[normalize_subsystem_id(k)] = dict(v)
    elif isinstance(subs_raw, list):
        for item in subs_raw:
            if isinstance(item, dict):
                sc = normalize_subsystem_id(str(item.get("subsystem", item.get("id", ""))))
                subs_map[sc] = dict(item)
                for p in item.get("parts", []):
                    if isinstance(p, dict) and "part_id" in p and p["part_id"] not in parts_map:
                        parts_map[str(p["part_id"])] = dict(p)

    # Normalize per-part fields
    for pid, pdata in parts_map.items():
        if "cad_mass_kg" not in pdata and "computed_mass_kg" in pdata:
            pdata["cad_mass_kg"] = float(pdata["computed_mass_kg"])
        if "computed_mass_kg" not in pdata and "cad_mass_kg" in pdata:
            pdata["computed_mass_kg"] = float(pdata["cad_mass_kg"])
        if "volume_m3" not in pdata and "volume_mm3" in pdata:
            pdata["volume_m3"] = float(pdata["volume_mm3"]) * 1e-9
        if "volume_mm3" not in pdata and "volume_m3" in pdata:
            pdata["volume_mm3"] = float(pdata["volume_m3"]) * 1e9

    out["parts_map"] = parts_map
    out["subsystems_map"] = subs_map
    return out


def load_cad_manifest(target_dir: Path | None = None) -> dict[str, Any]:
    import json
    p = require_file("cad/cad_manifest.json", target_dir=target_dir)
    return normalize_cad_manifest(json.loads(p.read_text(encoding="utf-8")))


def load_drawings_manifest(target_dir: Path | None = None) -> dict[str, Any]:
    import json
    p = require_file("drawings/drawings_manifest.json", target_dir=target_dir)
    return json.loads(p.read_text(encoding="utf-8"))


def load_sw_package(target_dir: Path | None = None) -> dict[str, Any]:
    import json
    base = target_dir or get_target_dir()
    return {
        "guide_path": require_file("solidworks/AGENT_BUILD_GUIDE.md", target_dir=base),
        "parts": json.loads(require_file("solidworks/sw_part_definitions.json", target_dir=base).read_text(encoding="utf-8")),
        "hierarchy": json.loads(require_file("solidworks/sw_assembly_hierarchy.json", target_dir=base).read_text(encoding="utf-8")),
        "mates": json.loads(require_file("solidworks/sw_mates_joints.json", target_dir=base).read_text(encoding="utf-8")),
        "materials_map": json.loads(require_file("solidworks/sw_materials_map.json", target_dir=base).read_text(encoding="utf-8")),
        "sldmat_path": require_file("solidworks/wk20_materials.sldmat", target_dir=base),
        "verify_script": require_file("solidworks/verify_sw_package.py", target_dir=base),
    }


# ---------------------------------------------------------------------------
# Artifact Inspectors (Verified Python 3.14.6 + ffmpeg 4.3.1 APIs)
# ---------------------------------------------------------------------------

def inspect_step(step_path: Path | str) -> dict[str, Any]:
    p = Path(step_path)
    if not p.exists() or p.stat().st_size == 0:
        raise ValueError(f"Missing or empty STEP file: {p}")
    reader = STEPControl_Reader()
    status = reader.ReadFile(str(p))
    if status != IFSelect_RetDone:
        raise ValueError(f"OCP STEPControl_Reader failed on {p} (status={status})")
    nb_roots = reader.TransferRoots()
    if nb_roots <= 0:
        raise ValueError(f"Zero transferable roots in STEP: {p}")
    shape = reader.OneShape()
    if shape.IsNull():
        raise ValueError(f"Null B-Rep shape in STEP: {p}")
    valid = bool(BRepCheck_Analyzer(shape).IsValid())
    bnd = Bnd_Box()
    BRepBndLib.AddOptimal_s(shape, bnd)
    cmin, cmax = bnd.CornerMin(), bnd.CornerMax()
    props = GProp_GProps()
    BRepGProp.VolumeProperties_s(shape, props)
    com = props.CentreOfMass()

    def _count(topo_type: Any) -> int:
        exp = TopExp_Explorer(shape, topo_type)
        n = 0
        while exp.More():
            n += 1
            exp.Next()
        return n

    solids_count = _count(TopAbs_SOLID)
    shells_count = _count(TopAbs_SHELL)
    solid_vols: list[float] = []
    exp_s = TopExp_Explorer(shape, TopAbs_SOLID)
    while exp_s.More():
        sp = GProp_GProps()
        BRepGProp.VolumeProperties_s(exp_s.Current(), sp)
        solid_vols.append(float(sp.Mass()))
        exp_s.Next()

    bd_shp = bd.import_step(str(p))
    bb = bd_shp.bounding_box()
    _ = (bb.min.X, bb.min.Y, bb.min.Z, bb.max.X, bb.max.Y, bb.max.Z)

    return {
        "roots": int(nb_roots),
        "valid": valid,
        "solids": int(solids_count),
        "shells": int(shells_count),
        "volume_mm3": float(props.Mass()),
        "solid_volumes_mm3": solid_vols,
        "com_mm": (float(com.X()), float(com.Y()), float(com.Z())),
        "bbox_min": (float(cmin.X()), float(cmin.Y()), float(cmin.Z())),
        "bbox_max": (float(cmax.X()), float(cmax.Y()), float(cmax.Z())),
    }


def compute_step_clearance_mm(step_a: Path | str, step_b: Path | str) -> float:
    """Compute minimum 3D Euclidean surface distance (mm) between two STEP B-Rep shapes."""
    def _read(path: Path | str) -> Any:
        r = STEPControl_Reader()
        if r.ReadFile(str(path)) != IFSelect_RetDone or r.TransferRoots() <= 0:
            raise ValueError(f"Failed to read STEP for clearance: {path}")
        shp = r.OneShape()
        if shp.IsNull():
            raise ValueError(f"Null shape in {path}")
        return shp

    dist = BRepExtrema_DistShapeShape(_read(step_a), _read(step_b))
    if not dist.IsDone():
        raise RuntimeError(f"BRepExtrema_DistShapeShape failed between {step_a} and {step_b}")
    return float(dist.Value())


def inspect_binary_stl(stl_path: Path | str) -> dict[str, Any]:
    p = Path(stl_path)
    if not p.exists() or p.stat().st_size == 0:
        raise ValueError(f"Missing or empty STL: {p}")
    raw = p.read_bytes()
    if len(raw) < 84:
        raise ValueError(f"STL too short ({len(raw)} bytes): {p}")
    tri_count = struct.unpack("<I", raw[80:84])[0]
    expected_len = 84 + tri_count * 50
    if len(raw) != expected_len:
        if raw.lstrip().startswith(b"solid"):
            raise ValueError(f"ASCII STL not supported; binary STL required: {p}")
        raise ValueError(f"STL byte size mismatch in {p}: {len(raw)} != {expected_len}")
    if tri_count <= 0:
        raise ValueError(f"Empty STL (0 triangles): {p}")
    dt = np.dtype([("n", "<f4", 3), ("v1", "<f4", 3), ("v2", "<f4", 3), ("v3", "<f4", 3), ("attr", "<u2")])
    tris = np.frombuffer(raw[84:], dtype=dt, count=tri_count)
    verts = np.concatenate([tris["v1"], tris["v2"], tris["v3"]], axis=0)
    if not np.all(np.isfinite(verts)):
        raise ValueError(f"Non-finite vertices in STL: {p}")
    return {
        "tris": int(tri_count),
        "min": verts.min(axis=0).tolist(),
        "max": verts.max(axis=0).tolist(),
    }


def _quat_to_rot4(q: list[float]) -> np.ndarray:
    """glTF quaternion [x, y, z, w] -> 4x4 rotation matrix."""
    x, y, z, w = [float(v) for v in q]
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n > 1e-12:
        x, y, z, w = x / n, y / n, z / n, w / n
    m = np.eye(4, dtype=np.float64)
    m[0, 0] = 1.0 - 2.0 * (y * y + z * z)
    m[0, 1] = 2.0 * (x * y - z * w)
    m[0, 2] = 2.0 * (x * z + y * w)
    m[1, 0] = 2.0 * (x * y + z * w)
    m[1, 1] = 1.0 - 2.0 * (x * x + z * z)
    m[1, 2] = 2.0 * (y * z - x * w)
    m[2, 0] = 2.0 * (x * z - y * w)
    m[2, 1] = 2.0 * (y * z + x * w)
    m[2, 2] = 1.0 - 2.0 * (x * x + y * y)
    return m


def _node_local_matrix(node: pygltflib.Node) -> np.ndarray:
    if node.matrix is not None and len(node.matrix) == 16:
        # glTF stores 4x4 matrices in column-major order
        return np.array(node.matrix, dtype=np.float64).reshape(4, 4).T
    t = np.eye(4, dtype=np.float64)
    if node.translation is not None and len(node.translation) == 3:
        t[:3, 3] = [float(v) for v in node.translation]
    r = _quat_to_rot4(node.rotation) if (node.rotation is not None and len(node.rotation) == 4) else np.eye(4, dtype=np.float64)
    s = np.eye(4, dtype=np.float64)
    if node.scale is not None and len(node.scale) == 3:
        s[0, 0], s[1, 1], s[2, 2] = float(node.scale[0]), float(node.scale[1]), float(node.scale[2])
    return t @ r @ s


def inspect_glb(glb_path: Path | str) -> dict[str, Any]:
    p = Path(glb_path)
    if not p.exists() or p.stat().st_size < 12:
        raise ValueError(f"Missing or truncated GLB: {p}")
    g = pygltflib.GLTF2().load_binary(str(p))
    blob = g.binary_blob()
    if not g.scenes or not g.nodes or not g.meshes or not blob:
        raise ValueError(f"Incomplete GLB structure in {p}")

    # Decode raw mesh vertex arrays once
    mesh_verts: dict[int, list[np.ndarray]] = {}
    for m_idx, mesh in enumerate(g.meshes):
        prim_arrs: list[np.ndarray] = []
        for prim in mesh.primitives:
            if prim.attributes.POSITION is None:
                continue
            acc = g.accessors[prim.attributes.POSITION]
            bv = g.bufferViews[acc.bufferView]
            byte_offset = (bv.byteOffset or 0) + (acc.byteOffset or 0)
            stride = bv.byteStride or 12
            if stride == 12:
                buf = blob[byte_offset : byte_offset + acc.count * 12]
                if len(buf) < acc.count * 12:
                    raise ValueError(f"Truncated GLB vertex buffer in {p}")
                arr = np.frombuffer(buf, dtype=np.float32, count=acc.count * 3).reshape(acc.count, 3)
            else:
                pts = []
                for idx in range(acc.count):
                    off = byte_offset + idx * stride
                    pts.append(struct.unpack_from("<3f", blob, off))
                arr = np.array(pts, dtype=np.float32)
            if acc.count == 0 or not np.all(np.isfinite(arr)):
                raise ValueError(f"Empty or non-finite GLB primitive in {p}")
            prim_arrs.append(arr.astype(np.float64))
        mesh_verts[m_idx] = prim_arrs

    # Traverse scene node hierarchy applying world transforms
    total_verts = 0
    mins: list[np.ndarray] = []
    maxs: list[np.ndarray] = []
    visited_meshes: set[int] = set()

    def _visit_node(n_idx: int, parent_mat: np.ndarray) -> None:
        nonlocal total_verts
        node = g.nodes[n_idx]
        world = parent_mat @ _node_local_matrix(node)
        if node.mesh is not None and node.mesh in mesh_verts:
            visited_meshes.add(node.mesh)
            rot = world[:3, :3]
            trans = world[:3, 3]
            for arr in mesh_verts[node.mesh]:
                transformed = arr @ rot.T + trans
                total_verts += len(transformed)
                mins.append(transformed.min(axis=0))
                maxs.append(transformed.max(axis=0))
        if node.children:
            for c_idx in node.children:
                _visit_node(c_idx, world)

    scene_idx = g.scene if g.scene is not None else 0
    root_nodes = g.scenes[scene_idx].nodes if (0 <= scene_idx < len(g.scenes) and g.scenes[scene_idx].nodes) else []
    if not root_nodes and g.nodes:
        child_set = {c for n in g.nodes if n.children for c in n.children}
        root_nodes = [idx for idx in range(len(g.nodes)) if idx not in child_set]
    for rn in root_nodes:
        _visit_node(rn, np.eye(4, dtype=np.float64))

    # Fallback if scene root nodes didn't cover standalone meshes
    if total_verts == 0:
        for m_idx, arrs in mesh_verts.items():
            for arr in arrs:
                total_verts += len(arr)
                mins.append(arr.min(axis=0))
                maxs.append(arr.max(axis=0))

    if total_verts == 0:
        raise ValueError(f"Zero vertices in GLB: {p}")

    node_names = [n.name for n in g.nodes if getattr(n, "name", None)]
    return {
        "nodes": len(g.nodes),
        "node_names": node_names,
        "meshes": len(g.meshes),
        "verts": total_verts,
        "min": np.min(mins, axis=0).tolist(),
        "max": np.max(maxs, axis=0).tolist(),
    }


def inspect_dxf(dxf_path: Path | str) -> dict[str, Any]:
    p = Path(dxf_path)
    doc = ezdxf.readfile(str(p))
    msp = doc.modelspace()
    try:
        ext = ezbbox.extents(msp)
    except Exception:
        ext = ezbbox.extents(msp, fast=True)
    layers = sorted(layer.dxf.name for layer in doc.layers)
    dims = list(msp.query("DIMENSION"))
    texts: list[str] = []
    dim_measurements: list[float] = []
    for ent in msp.query("TEXT MTEXT"):
        if ent.dxftype() == "TEXT":
            texts.append(ent.dxf.text)
        else:
            texts.append(ent.text)
    for d in dims:
        txt = str(getattr(d.dxf, "text", "") or "").strip()
        if txt and txt != "<>":
            texts.append(txt)
        try:
            meas = d.get_measurement()
            if isinstance(meas, (int, float)) and math.isfinite(float(meas)):
                mval = float(meas)
                dim_measurements.append(mval)
                texts.append(f"{mval:.6g}")
                if abs(mval - round(mval)) < 1e-3:
                    texts.append(str(int(round(mval))))
        except Exception:
            pass
        try:
            gblk = d.get_geometry_block()
            if gblk is not None:
                for gent in gblk.query("TEXT MTEXT"):
                    gtxt = gent.dxf.text if gent.dxftype() == "TEXT" else gent.text
                    if gtxt and str(gtxt).strip():
                        texts.append(str(gtxt).strip())
        except Exception:
            pass
    return {
        "entity_count": len(msp),
        "layers": layers,
        "dimension_count": len(dims),
        "dim_measurements": dim_measurements,
        "texts": texts,
        "has_data": bool(ext.has_data),
        "extmin": tuple(float(v) for v in ext.extmin) if ext.has_data else None,
        "extmax": tuple(float(v) for v in ext.extmax) if ext.has_data else None,
    }


def inspect_svg(svg_path: Path | str) -> dict[str, Any]:
    p = Path(svg_path)
    tree = etree.parse(str(p))
    root = tree.getroot()
    if not str(root.tag).endswith("svg"):
        raise ValueError(f"Not an SVG root tag: {root.tag}")
    primitives = root.xpath(
        ".//*[local-name()='path' or local-name()='line' or local-name()='polyline' "
        "or local-name()='polygon' or local-name()='rect' or local-name()='circle']"
    )
    texts = [
        "".join(t.itertext()).strip()
        for t in root.xpath(".//*[local-name()='text' or local-name()='tspan']")
        if "".join(t.itertext()).strip()
    ]
    comments = [
        str(c.text).strip()
        for c in root.xpath("//comment()")
        if c.text and str(c.text).strip()
    ]
    return {
        "viewBox": root.get("viewBox"),
        "width": root.get("width"),
        "height": root.get("height"),
        "primitive_count": len(primitives),
        "texts": texts,
        "comments": comments,
        "texts_and_comments": "\n".join(texts + comments),
    }


def inspect_pdf(pdf_path: Path | str) -> dict[str, Any]:
    p = Path(pdf_path)
    raw = p.read_bytes()
    if not (raw.startswith(b"%PDF-1.") or raw.startswith(b"%PDF-2.")):
        raise ValueError(f"Invalid PDF header in {p}")
    if b"%%EOF" not in raw[-1024:]:
        raise ValueError(f"Missing %%EOF trailer in {p}")

    streams = re.findall(rb"stream\r?\n(.*?)(?:\r?\n)?endstream", raw, re.S)
    decompressed_bytes: list[bytes] = []
    decompressed_str: list[str] = []
    uncompressed_str: list[str] = []
    for s in streams:
        dec: bytes | None = None
        for candidate in (s, s.strip()):
            try:
                dec = zlib.decompress(candidate)
                break
            except zlib.error:
                continue
        if dec is not None:
            decompressed_bytes.append(dec)
            decompressed_str.append(dec.decode("latin1", errors="ignore"))
        elif re.search(rb"\bBT\b|\bET\b|\bre\b|\bm\b|\bl\b|\bTj\b|\bTJ\b", s):
            uncompressed_str.append(s.decode("latin1", errors="ignore"))

    raw_no_streams = re.sub(rb"stream\r?\n.*?(?:\r?\n)?endstream", b"stream\nendstream", raw, flags=re.S)

    # Count /Type /Page across both raw PDF objects and compressed /ObjStm streams (hybrid PDFs)
    pages = len(re.findall(rb"/Type\s*/Page\b(?!s)", raw_no_streams))
    for db in decompressed_bytes:
        pages += len(re.findall(rb"/Type\s*/Page\b(?!s)", db))
    if pages == 0:
        # Fallback to /Pages /Count N (either attribute ordering inside <<...>>)
        pages_dict_counts: list[int] = []
        for blob_b in [raw_no_streams] + decompressed_bytes:
            for m in re.finditer(rb"<<[^<>]*?(?:/Type\s*/Pages\b[^<>]*?/Count\s+(\d+)|/Count\s+(\d+)[^<>]*?/Type\s*/Pages\b)", blob_b, re.S):
                cnt_tok = m.group(1) or m.group(2)
                if cnt_tok:
                    pages_dict_counts.append(int(cnt_tok))
        if pages_dict_counts:
            pages = max(pages_dict_counts)

    mediaboxes = [m.decode("ascii", errors="ignore").strip() for m in re.findall(rb"/MediaBox\s*\[\s*([\d.\s-]+)\]", raw)]
    if not mediaboxes:
        for ds in decompressed_str:
            mediaboxes.extend(m.strip() for m in re.findall(r"/MediaBox\s*\[\s*([\d.\s-]+)\]", ds))

    if pages < 1:
        raise ValueError(f"PDF has 0 pages: {p}")
    all_stream_strs = decompressed_str + uncompressed_str
    if not all_stream_strs and not re.search(rb"\bBT\b|\bre\b|\bm\b|\bl\b", raw):
        raise ValueError(f"PDF has no valid content streams: {p}")

    text_blob = "\n".join(all_stream_strs) + "\n" + raw_no_streams.decode("latin1", errors="ignore")
    has_text_ops = bool(re.search(r"\bBT\b.*?\bET\b", text_blob, re.S)) or bool(
        re.search(r"\([^\)]{1,120}\)\s*Tj|\[[^\]]{1,200}\]\s*TJ", text_blob)
    )
    return {
        "header_ok": True,
        "eof_ok": True,
        "page_count": pages,
        "mediaboxes": mediaboxes,
        "stream_count": len(streams),
        "streams_ok": len(all_stream_strs),
        "has_text_ops": has_text_ops,
        "text_blob": text_blob,
        "size_bytes": len(raw),
    }


def inspect_png(png_path: Path | str) -> dict[str, Any]:
    p = Path(png_path)
    with Image.open(p) as im:
        rgb = im.convert("RGB")
        arr = np.asarray(rgb, dtype=np.float64)
    return {
        "width": int(arr.shape[1]),
        "height": int(arr.shape[0]),
        "mean_luma": float(arr.mean()),
        "std_luma": float(arr.std()),
    }


def _sldmat_stress_scale(units_attr: str | None) -> float:
    u = (units_attr or "").strip().lower().replace(" ", "")
    if u in {"n/mm^2", "n/mm2", "mpa"}:
        return 1e6
    if u == "gpa":
        return 1e9
    if u in {"kpa", "kn/m^2", "kn/m2"}:
        return 1e3
    if u in {"n/m^2", "n/m2", "pa", ""}:
        return 1.0
    raise ValueError(f"Unsupported .sldmat stress/modulus units '{units_attr}'")


def _sldmat_dens_scale(units_attr: str | None) -> float:
    u = (units_attr or "").strip().lower().replace(" ", "")
    if u in {"g/cm^3", "g/cm3", "g/cc"}:
        return 1000.0
    if u in {"kg/m^3", "kg/m3", ""}:
        return 1.0
    raise ValueError(f"Unsupported .sldmat density units '{units_attr}'")


def inspect_sldmat(sldmat_path: Path | str) -> dict[str, dict[str, float]]:
    p = Path(sldmat_path)
    root = etree.parse(str(p)).getroot()
    mats = root.xpath(".//material")
    if not mats:
        raise ValueError(f"No <material> elements found in {p}")
    parsed: dict[str, dict[str, float]] = {}
    for m in mats:
        name = m.get("name")
        if not name:
            raise ValueError(f"Material element without name attribute in {p}")
        dens_els = m.xpath(".//DENS")
        ex_els = m.xpath(".//EX")
        if not dens_els or not ex_els or dens_els[0].get("value") is None or ex_els[0].get("value") is None:
            raise ValueError(f"Material '{name}' missing DENS or EX value in {p}")
        dens = float(dens_els[0].get("value")) * _sldmat_dens_scale(dens_els[0].get("units"))
        ex = float(ex_els[0].get("value")) * _sldmat_stress_scale(ex_els[0].get("units"))
        if dens <= 0 or ex <= 0:
            raise ValueError(f"Material '{name}' has non-positive DENS={dens} or EX={ex}")
        entry: dict[str, float] = {"DENS": dens, "EX": ex}
        for tag in ("NUXY", "SIGYLD", "SIGXT"):
            els = m.xpath(f".//{tag}")
            if els and els[0].get("value") is not None:
                val = float(els[0].get("value"))
                if tag in ("SIGYLD", "SIGXT"):
                    val *= _sldmat_stress_scale(els[0].get("units"))
                entry[tag] = val
        parsed[name] = entry
    return parsed


def inspect_python_syntax(py_path: Path | str) -> None:
    p = Path(py_path)
    src = p.read_text(encoding="utf-8")
    ast.parse(src, filename=str(p))


def inspect_vba_bas(bas_path: Path | str) -> dict[str, int]:
    p = Path(bas_path)
    src = p.read_text(encoding="utf-8")
    subs = len(re.findall(r"(?im)^\s*(?:Public\s+|Private\s+)?Sub\s+\w+", src))
    end_subs = len(re.findall(r"(?im)^\s*End\s+Sub\b", src))
    funcs = len(re.findall(r"(?im)^\s*(?:Public\s+|Private\s+)?Function\s+\w+", src))
    end_funcs = len(re.findall(r"(?im)^\s*End\s+Function\b", src))
    if subs == 0 or subs != end_subs or funcs != end_funcs:
        raise ValueError(f"Invalid/unbalanced VBA procedures in {p}: Sub={subs}/{end_subs}, Func={funcs}/{end_funcs}")
    return {"subs": subs, "funcs": funcs}


def _require_ffmpeg() -> str:
    exe = shutil.which("ffmpeg")
    if not exe:
        raise RuntimeError("ffmpeg executable not found on PATH")
    return exe


def probe_video_ffmpeg(mp4_path: Path | str) -> dict[str, Any]:
    ffmpeg_bin = _require_ffmpeg()
    p = Path(mp4_path)
    if not p.exists() or p.stat().st_size == 0:
        raise ValueError(f"Missing or empty MP4: {p}")
    err = subprocess.run(
        [ffmpeg_bin, "-v", "error", "-i", str(p), "-f", "null", "-"],
        capture_output=True, text=True, timeout=60,
    )
    if err.returncode != 0 or err.stderr.strip():
        raise ValueError(f"ffmpeg stream error in {p} (rc={err.returncode}): {err.stderr.strip()}")
    probe = subprocess.run([ffmpeg_bin, "-i", str(p)], capture_output=True, text=True, timeout=30)
    stderr = probe.stderr
    m_dur = re.search(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)", stderr)
    if not m_dur:
        raise ValueError(f"Could not parse Duration from ffmpeg -i output for {p}")
    dur_s = int(m_dur[1]) * 3600 + int(m_dur[2]) * 60 + float(m_dur[3])
    m_res = re.search(r"Video:[^\n]*?\b(\d{3,5})x(\d{3,5})\b", stderr)
    if not m_res:
        raise ValueError(f"Could not parse resolution from ffmpeg -i output for {p}")
    w, h = int(m_res[1]), int(m_res[2])
    m_fps = re.search(r"(\d+(?:\.\d+)?)\s*fps", stderr)
    if m_fps:
        fps = float(m_fps[1])
    else:
        m_tbr = re.search(r"(\d+(?:\.\d+)?)\s*tbr", stderr)
        fps = float(m_tbr[1]) if m_tbr else 0.0
    is_h264 = "h264" in stderr.lower()
    is_yuv420p = "yuv420p" in stderr.lower()
    return {
        "duration_s": dur_s,
        "width": w,
        "height": h,
        "fps": fps,
        "h264": is_h264,
        "yuv420p": is_yuv420p,
        "size_bytes": p.stat().st_size,
    }


def audit_video_frames(mp4_path: Path | str, pcts: tuple[float, ...] = (0.0, 0.25, 0.50, 0.75, 0.95)) -> dict[str, Any]:
    ffmpeg_bin = _require_ffmpeg()
    p = Path(mp4_path)
    info = probe_video_ffmpeg(p)
    st = p.stat()
    cache_key = (str(p.resolve()), int(st.st_mtime_ns), int(st.st_size), tuple(pcts))
    if cache_key in _VIDEO_AUDIT_CACHE:
        return _VIDEO_AUDIT_CACHE[cache_key]

    dur_s = info["duration_s"]
    frames_arrs: list[np.ndarray] = []
    frame_stats: list[dict[str, float]] = []
    with tempfile.TemporaryDirectory() as td:
        for i, pct in enumerate(pcts):
            ts = max(0.05, min(dur_s - 0.15, dur_s * pct))
            out_png = Path(td) / f"frame_{i}.png"
            subprocess.run(
                [ffmpeg_bin, "-y", "-ss", f"{ts:.3f}", "-i", str(p), "-frames:v", "1", str(out_png)],
                check=True, capture_output=True, timeout=30,
            )
            with Image.open(out_png) as im:
                arr = np.asarray(im.convert("RGB"), dtype=np.float32)
            luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
            dx = np.abs(np.diff(luma, axis=1)).mean()
            dy = np.abs(np.diff(luma, axis=0)).mean()
            edge_energy = float(0.5 * (dx + dy))
            color_spread = float(arr.std(axis=(0, 1)).mean())
            # 4-corner median background estimation (robust against HUD borders)
            corners = np.concatenate([
                arr[:8, :8].reshape(-1, 3),
                arr[:8, -8:].reshape(-1, 3),
                arr[-8:, :8].reshape(-1, 3),
                arr[-8:, -8:].reshape(-1, 3),
            ], axis=0)
            bg = np.median(corners, axis=0)
            fg_mask = np.abs(arr - bg).max(axis=2) > 15.0
            fg_ys, fg_xs = np.where(fg_mask)
            if len(fg_xs) > 0:
                w_cov = float(fg_xs.max() - fg_xs.min()) / arr.shape[1]
                h_cov = float(fg_ys.max() - fg_ys.min()) / arr.shape[0]
            else:
                w_cov, h_cov = 0.0, 0.0
            frames_arrs.append(arr)
            frame_stats.append({
                "pct": pct,
                "mean_luma": float(luma.mean()),
                "std_luma": float(luma.std()),
                "edge_energy": edge_energy,
                "color_spread": color_spread,
                "fg_w_ratio": w_cov,
                "fg_h_ratio": h_cov,
            })
    pair_l1: list[float] = []
    for i in range(len(frames_arrs) - 1):
        pair_l1.append(float(np.abs(frames_arrs[i + 1] - frames_arrs[i]).mean()))
    mid_idx = len(frames_arrs) // 2
    zero_vs_mid_l1 = float(np.abs(frames_arrs[mid_idx] - frames_arrs[0]).mean()) if len(frames_arrs) > 1 else 0.0
    result = {
        "probe": info,
        "frames": frame_stats,
        "consecutive_l1": pair_l1,
        "zero_vs_mid_l1": zero_vs_mid_l1,
    }
    _VIDEO_AUDIT_CACHE[cache_key] = result
    return result


# ---------------------------------------------------------------------------
# Engineering Solvers (Kinematics, Equilibrium, SolidWorks DAG)
# ---------------------------------------------------------------------------

def _find_nested(obj: Any, keys: tuple[str, ...]) -> Any:
    if isinstance(obj, dict):
        for k in keys:
            if k in obj:
                return unwrap_val(obj[k])
        for v in obj.values():
            if isinstance(v, dict):
                res = _find_nested(v, keys)
                if res is not None:
                    return res
    return None


def _to_m(val: float, hint_unit: str | None = None) -> float:
    if hint_unit and hint_unit.lower() == "mm":
        return val / 1000.0
    if abs(val) > 100.0:
        return val / 1000.0
    return val


def _extract_point_xz_m(frame_obj: Any, default_xz: tuple[float, float] | None = None) -> tuple[float, float]:
    """
    Extract (X, Z) in meters in Frame {0} from a v2.0 or alias coordinate frame dict.
    Raises AssertionError if `default_xz` is None and coordinates are missing.
    """
    if not isinstance(frame_obj, dict):
        if default_xz is not None:
            return default_xz
        raise AssertionError("Missing coordinate frame object")

    unit = frame_obj.get("unit")
    pos_node = None
    in_mm = False
    for key in ("origin_in_F0_m", "nominal_origin_in_F0_m", "origin_port_in_F0_m", "origin_m", "origin_mm", "origin", "pos"):
        if key in frame_obj:
            raw_node = frame_obj[key]
            if isinstance(raw_node, dict) and "unit" in raw_node:
                unit = raw_node["unit"]
            if key.endswith("_mm"):
                in_mm = True
            pos_node = unwrap_val(raw_node)
            break
    if pos_node is None:
        pos_node = frame_obj

    if isinstance(pos_node, (list, tuple)) and len(pos_node) >= 3:
        u = "mm" if in_mm else unit
        return (_to_m(float(pos_node[0]), u), _to_m(float(pos_node[2]), u))
    if isinstance(pos_node, dict):
        x = _extract_num(pos_node.get("x_m", pos_node.get("x", pos_node.get("X", pos_node.get("x_mm")))))
        z = _extract_num(pos_node.get("z_m", pos_node.get("z", pos_node.get("Z", pos_node.get("z_mm")))))
        if x is not None and z is not None:
            u = "mm" if ("x_mm" in pos_node or in_mm) else unit
            return (_to_m(float(x), u), _to_m(float(z), u))

    if default_xz is not None:
        return default_xz
    raise AssertionError(f"Could not extract (X, Z) coordinates from frame: {frame_obj}")


def _extract_point_xyz_m(frame_obj: Any) -> tuple[float, float, float]:
    if not isinstance(frame_obj, dict):
        raise AssertionError("Missing coordinate frame object")
    unit = frame_obj.get("unit")
    for key in ("origin_in_F0_m", "nominal_origin_in_F0_m", "origin_port_in_F0_m", "origin_m", "origin_mm", "origin", "pos"):
        if key in frame_obj:
            raw = frame_obj[key]
            if isinstance(raw, dict) and "unit" in raw:
                unit = raw["unit"]
            val = unwrap_val(raw)
            if isinstance(val, (list, tuple)) and len(val) >= 3:
                u = "mm" if key.endswith("_mm") else unit
                return (_to_m(float(val[0]), u), _to_m(float(val[1]), u), _to_m(float(val[2]), u))
    raise AssertionError(f"Could not extract (X, Y, Z) coordinates from frame: {frame_obj}")


def compute_kinematic_envelope(spec: dict[str, Any]) -> dict[str, Any]:
    """
    Perform 1R-1P forward kinematic sweep over (q3, d4) in Global Frame {0}
    from canonical v2.0 (or alias) wk20_master_spec.json parameters.
    """
    frames = get_spec_frames(spec)
    wr = get_spec_working_ranges(spec)

    L_boom = float(wr["L_boom_m"])
    theta_boom_deg = float(wr["theta_boom_deg"])
    D_sheave = float(wr["D_sheave_m"])
    R_s = 0.5 * D_sheave

    _, z_swing = _extract_point_xz_m(frames["{1}"])
    x_bf, z_bf = _extract_point_xz_m(frames["{2}"])
    x_s, z_s = _extract_point_xz_m(frames["{5}"])
    x_3, z_3 = _extract_point_xz_m(frames["{4}"])

    L_b1 = float(wr["L_b1_m"])
    L_handle_eff = float(wr["L_handle_eff_m"])
    d4_min = float(wr["d4_min_m"])
    d4_max = float(wr["d4_max_m"])
    q3_min_deg = float(wr["q3_min_deg"])
    q3_max_deg = float(wr["q3_max_deg"])

    x_tip = float(wr["dipper_tooth_offset_x_rel_m"])
    z_tip = float(wr["dipper_tooth_offset_z_rel_m"])
    x_bail = float(wr["dipper_bail_offset_x_rel_m"])
    z_bail = float(wr["dipper_bail_offset_z_rel_m"])
    x_dump = float(wr["dipper_dump_offset_x_rel_m"])
    z_door = float(wr["dipper_door_drop_z_rel_m"])

    q3_grid = np.linspace(math.radians(q3_min_deg), math.radians(q3_max_deg), 401)
    d4_grid = np.linspace(d4_min, d4_max, 121)
    Q3, D4 = np.meshgrid(q3_grid, d4_grid, indexing="ij")

    cos_q = np.cos(Q3)
    sin_q = np.sin(Q3)

    # Exact 2D body-frame rotation matching verify_spec_reconciliation.py:537-553
    X_T = x_3 + (D4 + x_tip) * cos_q - z_tip * sin_q
    Z_T = z_3 + (D4 + x_tip) * sin_q + z_tip * cos_q

    X_B = x_3 + (D4 + x_bail) * cos_q - z_bail * sin_q
    Z_B = z_3 + (D4 + x_bail) * sin_q + z_bail * cos_q

    X_D = x_3 + (D4 + x_dump) * cos_q - z_door * sin_q
    Z_D = z_3 + (D4 + x_dump) * sin_q + z_door * cos_q

    dx = x_s - X_B
    dz = z_s - Z_B
    D_c = np.hypot(dx, dz)

    valid = (D_c > R_s + 0.1) & (Z_T >= -0.5)
    min_dc = float(D_c.min())
    rope_lens = np.sqrt(np.maximum(D_c**2 - R_s**2, 0.0))
    delta_tang = np.arcsin(np.clip(R_s / np.maximum(D_c, R_s + 1e-6), -1.0, 1.0))
    psi_rope = np.arctan2(dz, dx) + delta_tang
    alpha3 = psi_rope - Q3

    # Floor-level minimum operating radius (Z_T near 0)
    floor_mask = (np.abs(Z_T) <= 0.08) & (X_T > 10.0) & (D_c > R_s + 0.1)
    if not np.any(floor_mask):
        floor_mask = (np.abs(Z_T) <= 0.25) & (X_T > 10.0) & (D_c > R_s + 0.1)
    floor_r_min = float(X_T[floor_mask].min()) if np.any(floor_mask) else float("nan")

    # 5 OEM operational boundary poses (matching verify_spec_reconciliation.py Gate G8)
    def _eval_pose(d4_val: float, q3_deg_val: float) -> tuple[float, float, float]:
        q = math.radians(q3_deg_val)
        c, s = math.cos(q), math.sin(q)
        xd = x_3 + (d4_val + x_dump) * c - z_door * s
        zd = z_3 + (d4_val + x_dump) * s + z_door * c
        xb = x_3 + (d4_val + x_bail) * c - z_bail * s
        zb = z_3 + (d4_val + x_bail) * s + z_bail * c
        l_r = math.sqrt(max(0.0, math.hypot(x_s - xb, z_s - zb) ** 2 - R_s**2))
        return xd, zd, l_r

    _, _, lr_dig = _eval_pose(min(9.70, d4_max), min(5.21, q3_max_deg))
    _, _, lr_cut = _eval_pose(min(9.70, d4_max), q3_max_deg)
    _, _, lr_floor = _eval_pose(min(7.45, d4_max), max(-52.40, q3_min_deg))
    xd_hmax, zd_hmax, lr_hmax = _eval_pose(8.15, 18.50)
    xd_rmax, zd_rmax, lr_rmax = _eval_pose(8.36, 16.00)
    min_op_rope_len = min(lr_dig, lr_cut, lr_floor, lr_hmax, lr_rmax)

    # Also compute open-door dump envelope near Z_D in [8.8, 9.3] across grid
    dump_band = (Z_D >= 8.95) & (Z_D <= 9.20) & (D_c > R_s + 0.1)
    dump_band_rmax = float(X_D[dump_band].max()) if np.any(dump_band) else xd_hmax

    return {
        "L_boom_m": L_boom,
        "theta_boom_deg": theta_boom_deg,
        "L_b1_m": L_b1,
        "L_handle_eff_m": L_handle_eff,
        "d4_min_m": d4_min,
        "d4_max_m": d4_max,
        "q3_min_deg": q3_min_deg,
        "q3_max_deg": q3_max_deg,
        "z_swing_m": z_swing,
        "boom_len_from_frames_m": math.hypot(x_s - x_bf, z_s - z_bf),
        "sheave_clear_radius_m": x_s + R_s,
        "sheave_clear_height_m": z_s + R_s,
        "max_dig_radius_m": float(X_T[valid].max()),
        "max_cut_height_m": float(Z_T[valid].max()),
        "floor_dig_radius_m": floor_r_min,
        "max_dump_height_m": zd_hmax,
        "max_dump_radius_m": xd_rmax,
        "dump_radius_at_hmax_m": xd_hmax,
        "dump_band_rmax_m": dump_band_rmax,
        "min_dc_m": min_dc,
        "min_rope_len_m": float(rope_lens[valid].min()),
        "min_op_rope_len_m": min_op_rope_len,
        "min_dump_rope_len_m": min(lr_hmax, lr_rmax),
        "min_alpha3_deg": float(np.degrees(alpha3[valid]).min()),
        "max_alpha3_deg": float(np.degrees(alpha3[valid]).max()),
        "rope_clear_of_sheave": bool(min_dc > R_s),
        "d4_span_ok": bool(d4_max > d4_min and (d4_max - d4_min) >= 3.0 and d4_max <= L_handle_eff + 1e-6),
        "boom_clearance_deg": float(theta_boom_deg - q3_max_deg),
    }


def _is_counterweight_ballast_row(row: dict[str, str]) -> bool:
    pid = row.get("part_id", "").strip().upper()
    if pid in {"M02-08", "M02_CWT"}:
        return True
    nm = row.get("name", "").lower()
    if "ballast" in nm and "enclosure" not in nm and "box" not in nm:
        return True
    return False


def compute_mass_cg_pressure(bom_rows: list[dict[str, str]], spec: dict[str, Any]) -> dict[str, Any]:
    """
    Compute per-subsystem mass, global CG (empty & 36t loaded),
    counterweight ballast stabilizing moment, and crawler ground pressures.
    """
    ms = get_spec_mass_summary(spec)
    wr = get_spec_working_ranges(spec)

    sub_mass: dict[str, float] = defaultdict(float)
    total_mass = 0.0
    mx, my, mz = 0.0, 0.0, 0.0
    cwt_mass = 0.0
    cwt_mx = 0.0

    for row in bom_rows:
        if row.get("shape_type", "").strip().upper() == "ASSEMBLY":
            continue
        sub = normalize_subsystem_id(row["subsystem_group"])
        m = float(row["total_mass_kg"])
        cx = float(row["cg_x_mm"]) / 1000.0
        cy = float(row["cg_y_mm"]) / 1000.0
        cz = float(row["cg_z_mm"]) / 1000.0
        sub_mass[sub] += m
        total_mass += m
        mx += m * cx
        my += m * cy
        mz += m * cz
        if _is_counterweight_ballast_row(row):
            cwt_mass += m
            cwt_mx += m * cx

    cg_empty = (mx / total_mass, my / total_mass, mz / total_mass)

    payload_kg = float(wr["payload_kg"])
    r_max_dig = float(wr["max_dig_radius_m"])
    m06_rows = [
        r for r in bom_rows
        if r.get("shape_type", "").strip().upper() != "ASSEMBLY"
        and normalize_subsystem_id(r["subsystem_group"]) == "M06"
    ]
    if not m06_rows:
        raise AssertionError("No M06 dipper rows in BOM to compute loaded payload CG")
    m06_mass = sum(float(r["total_mass_kg"]) for r in m06_rows)
    dipper_cavity_x_m = sum(float(r["total_mass_kg"]) * (float(r["cg_x_mm"]) / 1000.0) for r in m06_rows) / m06_mass
    m_loaded = total_mass + payload_kg
    cg_loaded_x = (mx + payload_kg * dipper_cavity_x_m) / m_loaded
    cg_loaded_max_reach_x = (mx + payload_kg * r_max_dig) / m_loaded
    cg_loaded_y = my / m_loaded

    l_contact = float(wr["contact_length_m"])
    p_1321_kpa = (total_mass * G_ACCEL) / (2.0 * 1.321 * l_contact) / 1000.0
    if "shoe_1778_mass_delta_kg" not in ms or ms["shoe_1778_mass_delta_kg"] is None:
        raise KeyError("Master spec mass_summary missing 'shoe_1778_mass_delta_kg'")
    delta_1778 = float(ms["shoe_1778_mass_delta_kg"])
    mass_1778 = total_mass + (delta_1778 if abs(total_mass - 779000.0) < abs(total_mass - 792000.0) else 0.0)
    p_1778_kpa = (mass_1778 * G_ACCEL) / (2.0 * 1.778 * l_contact) / 1000.0

    return {
        "subsystem_masses_kg": dict(sub_mass),
        "total_mass_kg": total_mass,
        "mass_1778_kg": mass_1778,
        "counterweight_mass_kg": cwt_mass,
        "counterweight_moment_kgm": cwt_mx,
        "cg_empty_m": cg_empty,
        "cg_loaded_x_m": cg_loaded_x,
        "cg_loaded_max_reach_x_m": cg_loaded_max_reach_x,
        "cg_loaded_y_m": cg_loaded_y,
        "p_1321_kPa": p_1321_kpa,
        "p_1778_kPa": p_1778_kpa,
        "contact_length_m": l_contact,
    }


def _collect_part_ids_from_defs(parts_obj: Any) -> dict[str, dict[str, Any]]:
    if isinstance(parts_obj, dict) and "parts" in parts_obj:
        parts_obj = parts_obj["parts"]
    result: dict[str, dict[str, Any]] = {}
    if isinstance(parts_obj, dict):
        for k, v in parts_obj.items():
            if isinstance(v, dict):
                pid = str(v.get("part_id", k))
                result[pid] = v
    elif isinstance(parts_obj, list):
        for item in parts_obj:
            if isinstance(item, dict) and "part_id" in item:
                result[str(item["part_id"])] = item
    return result


def collect_part_ids_from_hierarchy(hierarchy: Any) -> set[str]:
    """Structurally extract all part_id strings from sw_assembly_hierarchy.json."""
    found: set[str] = set()

    def _walk(node: Any) -> None:
        if isinstance(node, dict):
            for p in node.get("parts", []):
                if isinstance(p, dict) and "part_id" in p:
                    found.add(str(p["part_id"]))
                elif isinstance(p, str):
                    found.add(p)
            for k, v in node.items():
                if k != "parts" and isinstance(v, (dict, list)):
                    _walk(v)
        elif isinstance(node, list):
            for item in node:
                _walk(item)

    _walk(hierarchy)
    return found


def run_sw_dag_dry_run(sw_pkg: dict[str, Any], target_dir: Path | None = None) -> dict[str, Any]:
    """
    Build full SolidWorks assembly dependency graph and execute Kahn's topological sort.
    Checks: 0 cycles, all 8 subsystems reachable, 0 dangling parts/mates/materials/steps.
    """
    base = target_dir or get_target_dir()
    parts_map = _collect_part_ids_from_defs(sw_pkg["parts"])
    if not parts_map:
        raise AssertionError("sw_part_definitions.json contains 0 parts")

    sldmat = inspect_sldmat(sw_pkg["sldmat_path"])
    mat_map = sw_pkg["materials_map"]
    if isinstance(mat_map, dict) and "materials" in mat_map and isinstance(mat_map["materials"], dict) and len(mat_map) <= 4:
        mat_map = mat_map["materials"]

    hierarchy = sw_pkg["hierarchy"]
    adj: dict[str, set[str]] = defaultdict(set)
    indeg: dict[str, int] = defaultdict(int)
    nodes: set[str] = set()
    referenced_parts: set[str] = set()
    subsystems_seen: set[str] = set()

    def _add_edge(u: str, v: str) -> None:
        nodes.add(u)
        nodes.add(v)
        indeg.setdefault(u, 0)
        indeg.setdefault(v, 0)
        if v not in adj[u]:
            adj[u].add(v)
            indeg[v] += 1

    def _walk_hier(node: Any, parent_id: str | None = None) -> None:
        if isinstance(node, dict):
            if "top_assembly" in node and isinstance(node["top_assembly"], dict):
                _walk_hier(node["top_assembly"], parent_id)
                return
            nid = str(node.get("id") or node.get("assembly_id") or node.get("subsystem_id") or node.get("part_id") or parent_id or "ROOT")
            nodes.add(nid)
            indeg.setdefault(nid, 0)
            if "subsystem_group" in node:
                subsystems_seen.add(normalize_subsystem_id(str(node["subsystem_group"])))
            if "subsystem_id" in node:
                subsystems_seen.add(normalize_subsystem_id(str(node["subsystem_id"])))
            if parent_id and parent_id != nid:
                _add_edge(nid, parent_id)
            for p_ref in node.get("parts", []):
                pid = str(p_ref["part_id"] if isinstance(p_ref, dict) else p_ref)
                referenced_parts.add(pid)
                _add_edge(pid, nid)
            for c_ref in node.get("children", node.get("subassemblies", [])):
                if isinstance(c_ref, str):
                    _add_edge(c_ref, nid)
                    subsystems_seen.add(normalize_subsystem_id(c_ref))
                else:
                    _walk_hier(c_ref, nid)
        elif isinstance(node, list):
            for item in node:
                _walk_hier(item, parent_id)

    _walk_hier(hierarchy)

    if isinstance(hierarchy, dict) and isinstance(hierarchy.get("edges"), list):
        for edge in hierarchy["edges"]:
            if isinstance(edge, (list, tuple)) and len(edge) == 2:
                _add_edge(str(edge[0]), str(edge[1]))
            elif isinstance(edge, dict):
                _add_edge(str(edge["from"]), str(edge["to"]))

    missing_parts = [pid for pid in referenced_parts if pid not in parts_map]
    if missing_parts:
        raise AssertionError(f"Dangling part_ids in sw_assembly_hierarchy.json: {missing_parts[:10]}")

    missing_steps: list[str] = []
    for pid, pdef in parts_map.items():
        if "subsystem_group" in pdef:
            subsystems_seen.add(normalize_subsystem_id(str(pdef["subsystem_group"])))
        step_rel = pdef.get("step_file") or pdef.get("cad_step")
        if step_rel:
            sp = base / step_rel
            if not sp.exists():
                missing_steps.append(str(step_rel))

    if missing_steps:
        raise AssertionError(f"Missing STEP seed files in sw_part_definitions.json: {missing_steps[:10]}")

    mates_raw = sw_pkg["mates"]
    mates_list = mates_raw.get("mates", mates_raw.get("joints", [])) if isinstance(mates_raw, dict) else mates_raw
    dangling_mates: list[str] = []
    for m in mates_list:
        if not isinstance(m, dict):
            continue
        for key in ("parent_part_id", "child_part_id", "part_a", "part_b"):
            if key in m and m[key]:
                ref = str(m[key])
                if ref not in parts_map and ref not in nodes:
                    dangling_mates.append(f"{m.get('mate_id', '?')}:{key}={ref}")
    if dangling_mates:
        raise AssertionError(f"Dangling mate entities in sw_mates_joints.json: {dangling_mates[:10]}")

    q = deque(sorted(n for n in nodes if indeg.get(n, 0) == 0))
    order: list[str] = []
    while q:
        u = q.popleft()
        order.append(u)
        for v in sorted(adj.get(u, ())):
            indeg[v] -= 1
            if indeg[v] == 0:
                q.append(v)

    if len(order) != len(nodes):
        cyclic = sorted(n for n in nodes if indeg.get(n, 0) > 0)
        raise AssertionError(f"Cycle detected in SolidWorks assembly DAG involving: {cyclic[:10]}")

    missing_subs = sorted(set(SUBSYSTEM_CANONICAL.keys()) - subsystems_seen)
    if missing_subs:
        raise AssertionError(f"Subsystems unreachable in SolidWorks hierarchy: {missing_subs}")

    return {
        "nodes_count": len(nodes),
        "topo_order_len": len(order),
        "parts_count": len(parts_map),
        "mates_count": len(mates_list),
        "sldmat_count": len(sldmat),
        "subsystems": sorted(subsystems_seen),
    }
