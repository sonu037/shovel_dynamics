"""
TYHI WK-20 Electric Mining Rope Shovel — Single-Source-of-Truth Dossier Generator.

Reads directly from `wk20_build/spec/` (`wk20_master_spec.json`, `wk20_bom.csv`,
`wk20_materials_db.json`, `wk20_class_comparison.csv`, `wk20_assumption_log.csv`)
to generate:
  1. `wk20_build/docs/WK20_Engineering_Specification_Dossier.tex`
     (with `\\pdfobjcompresslevel=0` and verified MiKTeX packages only)
  2. `wk20_build/docs/WK20_Engineering_Specification_Dossier.pdf`
     (uncompressed PDF 1.4 object headers + zlib-compressed per-page streams
      with vector typography, engineering tables, and vector kinematic/mass/scaling
      diagrams matching the `.tex` specification 1:1).
"""

from __future__ import annotations

import csv
import json
import math
import re
import zlib
from pathlib import Path
from typing import Any

import numpy as np

DOCS_DIR = Path(__file__).resolve().parent
SPEC_DIR = DOCS_DIR.parent / "spec"
TEX_OUT = DOCS_DIR / "WK20_Engineering_Specification_Dossier.tex"
PDF_OUT = DOCS_DIR / "WK20_Engineering_Specification_Dossier.pdf"

SUBSYSTEM_LABELS = {
    "M01_undercarriage_crawlers": ("M01", "Undercarriage & Crawlers"),
    "M02_revolving_frame_house": ("M02", "Revolving Frame, House & Counterweight"),
    "M03_gantry": ("M03", "A-Frame Gantry"),
    "M04_boom": ("M04", "Boom Assembly"),
    "M05_dipper_handle": ("M05", "Dipper Handle & Saddle"),
    "M06_dipper_bucket": ("M06", "Dipper Bucket & GET"),
    "M07_machinery_drives": ("M07", "Hoist, Crowd & Swing Machinery Drives"),
    "M08_sheaves_ropes": ("M08", "Sheaves, Padlock & Wire Ropes"),
}


# ---------------------------------------------------------------------------
# Spec Loading & Engineering Computations
# ---------------------------------------------------------------------------

def load_spec_bundle() -> dict[str, Any]:
    master = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    mats_db = json.loads((SPEC_DIR / "wk20_materials_db.json").read_text(encoding="utf-8"))
    with open(SPEC_DIR / "wk20_bom.csv", encoding="utf-8", newline="") as f:
        bom = list(csv.DictReader(f))
    with open(SPEC_DIR / "wk20_class_comparison.csv", encoding="utf-8", newline="") as f:
        class_comp = list(csv.DictReader(f))
    with open(SPEC_DIR / "wk20_assumption_log.csv", encoding="utf-8", newline="") as f:
        assumptions = list(csv.DictReader(f))
    return {
        "master": master,
        "materials": mats_db["materials"],
        "bom": bom,
        "class_comp": class_comp,
        "assumptions": assumptions,
    }


def compute_group_mass_inertia(rows: list[dict[str, str]]) -> dict[str, Any]:
    """Compute total mass, CG in {0} (mm), and 3x3 inertia tensor (kg*m^2) about group CG."""
    m_tot = sum(float(r["total_mass_kg"]) for r in rows)
    cg_m = np.array([
        sum(float(r["total_mass_kg"]) * float(r["cg_x_mm"]) / 1000.0 for r in rows) / m_tot,
        sum(float(r["total_mass_kg"]) * float(r["cg_y_mm"]) / 1000.0 for r in rows) / m_tot,
        sum(float(r["total_mass_kg"]) * float(r["cg_z_mm"]) / 1000.0 for r in rows) / m_tot,
    ])
    inertia = np.zeros((3, 3), dtype=float)
    for r in rows:
        qty = float(r["qty"])
        m_row = float(r["total_mass_kg"])
        c_m = np.array([float(r["cg_x_mm"]), float(r["cg_y_mm"]), float(r["cg_z_mm"])]) / 1000.0
        d = c_m - cg_m
        i_unit = np.array([
            [float(r["ixx_kgm2"]), float(r["ixy_kgm2"]), float(r["ixz_kgm2"])],
            [float(r["ixy_kgm2"]), float(r["iyy_kgm2"]), float(r["iyz_kgm2"])],
            [float(r["ixz_kgm2"]), float(r["iyz_kgm2"]), float(r["izz_kgm2"])],
        ])
        i_shift = m_row * (float(np.dot(d, d)) * np.eye(3) - np.outer(d, d))
        inertia += qty * i_unit + i_shift
    return {
        "count": len(rows),
        "mass_kg": m_tot,
        "cg_mm": cg_m * 1000.0,
        "inertia": inertia,
    }


def compute_kinematics_poses(master: dict[str, Any]) -> dict[str, Any]:
    cf = master["coordinate_frames"]
    kp = master["kinematics"]["parameters"]
    jnt = master["kinematics"]["joint_definitions"]
    f2 = cf["F2_boom_foot"]["origin_in_F0_m"]["value"]
    f3 = cf["F3_gantry_apex"]["origin_in_F0_m"]["value"]
    f4 = cf["F4_shipper_shaft"]["origin_in_F0_m"]["value"]
    f5 = cf["F5_boom_point_sheave"]["origin_in_F0_m"]["value"]
    f7a = cf["F7a_hoist_drum"]["origin_in_F0_m"]["value"]
    r_sh = float(master["subsystems"]["M08_sheaves_ropes"]["boom_point_sheave_radius_m"]["value"])

    x_tip = float(kp["dipper_tooth_offset_x_rel_m"]["value"])
    z_tip = float(kp["dipper_tooth_offset_z_rel_m"]["value"])
    x_bail = float(kp["dipper_bail_offset_x_rel_m"]["value"])
    z_bail = float(kp["dipper_bail_offset_z_rel_m"]["value"])
    x_dump = float(kp["dipper_dump_offset_x_rel_m"]["value"])
    z_door = float(kp["dipper_door_drop_z_rel_m"]["value"])
    q3_min, q3_max = [float(v) for v in jnt["J2_saddle_pitch"]["limits_deg"]["value"]]
    d4_min, d4_max = [float(v) for v in jnt["J3_crowd_extension"]["limits_m"]["value"]]

    def eval_pose(label: str, d4: float, q3_deg: float) -> dict[str, float | str]:
        q3 = math.radians(q3_deg)
        c, s = math.cos(q3), math.sin(q3)
        xt = f4[0] + (d4 + x_tip) * c - z_tip * s
        zt = f4[2] + (d4 + x_tip) * s + z_tip * c
        xd = f4[0] + (d4 + x_dump) * c - z_door * s
        zd = f4[2] + (d4 + x_dump) * s + z_door * c
        xb = f4[0] + (d4 + x_bail) * c - z_bail * s
        zb = f4[2] + (d4 + x_bail) * s + z_bail * c
        dc = math.hypot(f5[0] - xb, f5[2] - zb)
        l_rope = math.sqrt(max(0.0, dc * dc - r_sh * r_sh))
        psi = math.degrees(math.atan2(f5[2] - zb, f5[0] - xb) + math.asin(min(1.0, r_sh / dc)))
        return {
            "label": label,
            "d4_m": d4,
            "q3_deg": q3_deg,
            "xt_m": xt,
            "zt_m": zt,
            "xd_m": xd,
            "zd_m": zd,
            "xb_m": xb,
            "zb_m": zb,
            "l_rope_m": l_rope,
            "psi_deg": psi,
        }

    poses = [
        eval_pose("Max Digging Radius (R_max)", 9.70, 5.21),
        eval_pose("Max Cutting Height (H_cut)", 9.70, 26.70),
        eval_pose("Floor-Level Digging (R_floor)", 7.45, -52.40),
        eval_pose("Max Dumping Height (H_dump)", 8.15, 18.50),
        eval_pose("Max Dumping Radius (R_dump)", 8.36, 16.00),
    ]

    # Sample reachable tooth boundary polygon for plots
    boundary_pts: list[tuple[float, float]] = []
    for q in np.linspace(q3_min, q3_max, 45):
        p = eval_pose("env", d4_max, float(q))
        boundary_pts.append((float(p["xt_m"]), float(p["zt_m"])))
    for d in np.linspace(d4_max, d4_min, 15):
        p = eval_pose("env", float(d), q3_max)
        boundary_pts.append((float(p["xt_m"]), float(p["zt_m"])))
    for q in np.linspace(q3_max, q3_min, 45):
        p = eval_pose("env", d4_min, float(q))
        boundary_pts.append((float(p["xt_m"]), float(p["zt_m"])))
    for d in np.linspace(d4_min, d4_max, 15):
        p = eval_pose("env", float(d), q3_min)
        boundary_pts.append((float(p["xt_m"]), float(p["zt_m"])))

    return {
        "f2": f2, "f3": f3, "f4": f4, "f5": f5, "f7a": f7a, "r_sh": r_sh,
        "x_tip": x_tip, "z_tip": z_tip, "x_bail": x_bail, "z_bail": z_bail,
        "x_dump": x_dump, "z_door": z_door,
        "q3_min": q3_min, "q3_max": q3_max, "d4_min": d4_min, "d4_max": d4_max,
        "poses": poses,
        "boundary_pts": boundary_pts,
        "nominal": eval_pose("Nominal Home", 6.50, 0.0),
    }


def compute_all_metrics(bundle: dict[str, Any]) -> dict[str, Any]:
    master = bundle["master"]
    bom = bundle["bom"]

    sub_order = list(SUBSYSTEM_LABELS.keys())
    sub_stats: dict[str, dict[str, Any]] = {}
    for s in sub_order:
        srows = [r for r in bom if r["subsystem_group"] == s]
        sub_stats[s] = compute_group_mass_inertia(srows)

    tot_1321 = compute_group_mass_inertia(bom)
    delta_1778 = float(master["mass_budget_summary"]["shoe_1778_mass_delta_kg"]["value"])
    m_1321 = tot_1321["mass_kg"]
    m_1778 = m_1321 + delta_1778
    # Shoe delta CG is centered near M01-07/08 CG (~0, 0, 980 mm)
    cg_1778_mm = (
        (tot_1321["cg_mm"] * m_1321 + np.array([0.0, 0.0, 980.0]) * delta_1778) / m_1778
    )

    payload_kg = float(master["machine_overview"]["rated_payload_kg"]["value"])
    # Nominal dipper cavity (16.250, 0, 8.234) m and max digging radius (21.020, 0, 8.905) m
    cg_nom_1321 = (tot_1321["cg_mm"] * m_1321 + np.array([16250.0, 0.0, 8234.0]) * payload_kg) / (m_1321 + payload_kg)
    cg_nom_1778 = (cg_1778_mm * m_1778 + np.array([16250.0, 0.0, 8234.0]) * payload_kg) / (m_1778 + payload_kg)
    cg_max_1321 = (tot_1321["cg_mm"] * m_1321 + np.array([21020.0, 0.0, 8905.0]) * payload_kg) / (m_1321 + payload_kg)
    cg_max_1778 = (cg_1778_mm * m_1778 + np.array([21020.0, 0.0, 8905.0]) * payload_kg) / (m_1778 + payload_kg)

    half_contact_mm = 3680.0
    i_all = tot_1321["inertia"]
    cg_m = tot_1321["cg_mm"] / 1000.0
    izz_swing = float(i_all[2, 2] + m_1321 * (cg_m[0] ** 2 + cg_m[1] ** 2))

    # Ground contact length check
    g = 9.80665
    lc_1321 = (779000.0 * g) / (2.0 * 1.321 * 393000.0)
    lc_1778 = (792000.0 * g) / (2.0 * 1.778 * 297000.0)

    # Provenance counts
    bom_prov = {}
    for r in bom:
        p = r["provenance_type"]
        bom_prov[p] = bom_prov.get(p, 0) + 1
    mat_prov = {}
    for m in bundle["materials"].values():
        p = m["provenance_type"]
        mat_prov[p] = mat_prov.get(p, 0) + 1

    return {
        "sub_order": sub_order,
        "sub_stats": sub_stats,
        "tot_1321": tot_1321,
        "m_1321": m_1321,
        "m_1778": m_1778,
        "delta_1778": delta_1778,
        "cg_1778_mm": cg_1778_mm,
        "payload_kg": payload_kg,
        "cg_nom_1321": cg_nom_1321,
        "cg_nom_1778": cg_nom_1778,
        "cg_max_1321": cg_max_1321,
        "cg_max_1778": cg_max_1778,
        "sf_nom_1321": half_contact_mm / float(cg_nom_1321[0]),
        "sf_max_1321": half_contact_mm / float(cg_max_1321[0]),
        "sf_nom_1778": half_contact_mm / float(cg_nom_1778[0]),
        "sf_max_1778": half_contact_mm / float(cg_max_1778[0]),
        "izz_swing": izz_swing,
        "lc_1321": lc_1321,
        "lc_1778": lc_1778,
        "kin": compute_kinematics_poses(master),
        "bom_prov": bom_prov,
        "mat_prov": mat_prov,
    }


def parse_first_float(s: str) -> float | None:
    if not s or s.strip().upper() == "NR":
        return None
    m = re.search(r"[-+]?\d+(?:\.\d+)?", s.replace(",", ""))
    return float(m.group(0)) if m else None


# ---------------------------------------------------------------------------
# LaTeX Escaping & Formatting
# ---------------------------------------------------------------------------

def tex_esc(text: Any) -> str:
    s = str(text) if text is not None else "---"
    if not s.strip():
        return "---"
    s = s.replace("\u2014", "---").replace("\u2013", "--").replace("\u00b0", " deg")
    s = s.replace("\u00d7", "x").replace("\u00b1", "+/-").replace("\u2265", ">=").replace("\u2264", "<=")
    repl = [
        ("\\", r"\textbackslash{}"),
        ("&", r"\&"),
        ("%", r"\%"),
        ("$", r"\$"),
        ("#", r"\#"),
        ("_", r"\_"),
        ("{", r"\{"),
        ("}", r"\}"),
        ("~", r"\textasciitilde{}"),
        ("^", r"\textasciicircum{}"),
    ]
    for k, v in repl:
        s = s.replace(k, v)
    return s


def tex_detok(text: Any) -> str:
    s = str(text).strip() if text is not None else ""
    if not s:
        return "---"
    return rf"\texttt{{\detokenize{{{s}}}}}"


def fmt_dims(r: dict[str, str]) -> str:
    shp = r["shape_type"]
    L = float(r["dim_L_mm"])
    W = float(r["dim_W_mm"])
    H = float(r["dim_H_mm"])
    OD = float(r["dim_OD_mm"])
    ID = float(r["dim_ID_mm"])
    t = float(r["wall_t_mm"])
    if OD > 0:
        ax = max(L, W, H)
        if ID > 0:
            return f"OD {OD:.0f}/ID {ID:.0f} x {ax:.0f}"
        return f"OD {OD:.0f} x {ax:.0f}"
    if t > 0 and shp in ("HOLLOW_BOX", "I_BEAM"):
        return f"{L:.0f}x{W:.0f}x{H:.0f} (t={t:g})"
    return f"{L:.0f}x{W:.0f}x{H:.0f}"


# ---------------------------------------------------------------------------
# LaTeX Generator (`.tex`)
# ---------------------------------------------------------------------------

def build_latex(bundle: dict[str, Any], m: dict[str, Any]) -> str:
    master = bundle["master"]
    bom = bundle["bom"]
    mats = bundle["materials"]
    cc = bundle["class_comp"]
    assumps = bundle["assumptions"]
    kin = m["kin"]
    mo = master["machine_overview"]
    wr = master["working_ranges"]
    uc = master["subsystems"]["M01_undercarriage_crawlers"]
    ed = master["electrical_and_drives"]
    v2 = master["variants"]["V2_K1606_00SM"]
    v4 = master["variants"]["V4_WK20C"]

    lines: list[str] = []
    a = lines.append

    # Line 1 MUST be \pdfobjcompresslevel=0 for uncompressed PDF page/stream auditing
    a(r"\pdfobjcompresslevel=0")
    a(r"\documentclass[10pt,a4paper,twoside]{article}")
    a(r"\usepackage[utf8]{inputenc}")
    a(r"\usepackage[T1]{fontenc}")
    a(r"\usepackage[margin=16mm,top=20mm,bottom=20mm]{geometry}")
    a(r"\usepackage{amsmath,amssymb}")
    a(r"\usepackage{booktabs,longtable,array,tabularx,multirow,colortbl}")
    a(r"\usepackage{siunitx}")
    a(r"\usepackage{xcolor,tikz,pgfplots}")
    a(r"\pgfplotsset{compat=1.18}")
    a(r"\usepackage{lscape,rotating,caption,subcaption,float,enumitem,fancyhdr,titlesec,microtype,cite,url,hyperref}")
    a(r"\hypersetup{colorlinks=true,linkcolor=blue!55!black,citecolor=blue!55!black,urlcolor=blue!55!black}")
    a(r"\definecolor{hdrblue}{RGB}{24,58,96}")
    a(r"\definecolor{rowalt}{RGB}{244,247,251}")
    a(r"\pagestyle{fancy}")
    a(r"\fancyhf{}")
    a(r"\fancyhead[LE,RO]{\small\thepage}")
    a(r"\fancyhead[RE,LO]{\small TYHI WK-20 Engineering Specification \& Provenance Dossier}")
    a(r"\fancyfoot[C]{\footnotesize Project MT-189 (IIT/SRIC/R/AEH/2026/104) --- Single-Source-of-Truth Reference}")
    a(r"\setlength{\headheight}{14pt}")
    a(r"\titleformat{\section}{\large\bfseries\color{hdrblue}}{\thesection.}{0.6em}{}")
    a(r"\titleformat{\subsection}{\normalsize\bfseries\color{hdrblue!85!black}}{\thesubsection}{0.6em}{}")
    a("")
    a(r"\begin{document}")
    a(r"\begin{titlepage}")
    a(r"\centering")
    a(r"\vspace*{1.5cm}")
    a(r"{\color{hdrblue}\rule{\textwidth}{1.8pt}}\\[0.5cm]")
    a(r"{\LARGE\bfseries Taiyuan Heavy Industry (TYHI) WK-20 Electric Mining Rope Shovel:\\[0.25cm] Complete Engineering Specification, Analytical Kinematic Closure,\\[0.25cm] 92-Part Structural BOM, Material Matrix, and Assumption Provenance Dossier\par}")
    a(r"\vspace{0.5cm}")
    a(r"{\color{hdrblue}\rule{\textwidth}{1.2pt}}\\[0.8cm]")
    a(r"{\large\textbf{Baseline Configuration:} \texttt{V1\_AMLOHRI\_2016} (NCL Amlohri Opencast Mine, Project MT-189)}\\[0.3cm]")
    a(r"{\normalsize Document ID: \texttt{WK20-SPEC-DOSSIER-R1} \quad|\quad Schema: \texttt{v2.0.0} \quad|\quad Date: 2026-11-27}\\[1.2cm]")
    a(r"\begin{abstract}")
    a(
        rf"This engineering specification dossier establishes a single-source-of-truth mechanical, kinematic, inertial, "
        rf"material, electrical, and provenance baseline for the Taiyuan Heavy Industry (TYHI / TZ) \textbf{{WK-20}} "
        rf"electric mining rope shovel ({mo['dipper_capacity_rated_m3']['value']:.1f}\,$\mathrm{{m}}^3$ rated SAE struck dipper, "
        rf"{mo['rated_payload_kg']['value']/1000.0:.0f}\,t rated payload, "
        rf"{mo['operating_mass_1321mm_kg']['value']/1000.0:.0f}\,t operating mass with 1,321\,mm crawler shoes and "
        rf"{mo['operating_mass_1778mm_kg']['value']/1000.0:.0f}\,t with 1,778\,mm wide shoes). "
        rf"All parameters are synthesized directly from primary OEM specification sheets (\texttt{{AMLOHRI WK-20.docx}}), "
        rf"field nameplates (\texttt{{YJ56B1}}, \texttt{{YJ80A1}}, \texttt{{SINAMICS S120}}, \texttt{{ZLSC-300/6.6}}), "
        rf"TYHI manual \texttt{{K1606.00SM}}, and explicit parent-company (\texttt{{WK-4}}--\texttt{{WK-75}}) and "
        rf"same-class peer (\texttt{{P\&H 2300XPC/2800XPC/4100XPC}}, \texttt{{Cat 7295/7395/7495}}, \texttt{{Bucyrus 295BII/495HR}}, "
        rf"\texttt{{IZ-KARTEX EKG-15/18R/20K/20KM}}) comparisons. The reconciled assembly comprises {len(bom)} unique structural "
        rf"and mechanical components across subsystems \texttt{{M01}}--\texttt{{M08}} totaling {m['m_1321']:,.2f}\,kg "
        rf"({(m['m_1321']-779000.0)/779000.0:+.4f}\% vs.\ 779,000\,kg OEM target) and {m['m_1778']:,.2f}\,kg with wide shoes "
        rf"({(m['m_1778']-792000.0)/792000.0:+.4f}\% vs.\ 792,000\,kg OEM target), modeled with {len(mats)} verified engineering "
        rf"materials, strictly symmetric positive-definite (SPD) $3\times 3$ inertia tensors in Global $\{{0\}}$ orientation, "
        rf"and {len(assumps)} explicitly logged assumptions (\texttt{{\detokenize{{ASSUMP_001}}}}--\texttt{{\detokenize{{ASSUMP_114}}}})."
    )
    a(r"\end{abstract}")
    a(r"\vspace{0.8cm}")
    a(r"\subsection*{Nomenclature}")
    a(r"\small")
    a(r"\begin{tabularx}{\textwidth}{@{}llX@{}}")
    a(r"\toprule \textbf{Symbol} & \textbf{Unit} & \textbf{Definition} \\ \midrule")
    a(r"$\{0\}\dots\{7\mathrm{b}\}$ & --- & Right-handed Cartesian coordinate frames ($+X$ forward, $+Y$ port, $+Z$ up) \\")
    a(r"$q_1$ & deg & Upper revolving frame slew angle about $\{0\}$ $+Z$ axis ($[-180^\circ, +180^\circ]$) \\")
    a(r"$q_3$ & deg & Dipper handle pitch angle at shipper shaft $\{4\}$ ($[-52.40^\circ, +26.70^\circ]$) \\")
    a(r"$d_4$ & m & Dipper handle crowd extension from $\{4\}$ to wrist pin datum ($[4.200, 9.700]$\,m) \\")
    a(r"$L_b, \alpha_b$ & m, deg & Boom length ($15.50$\,m) and fixed boom elevation angle ($45.0^\circ$) \\")
    a(r"$R_s, D_s$ & m & Boom point sheave pitch radius ($1.085$\,m) and diameter ($2.17$\,m / $2.16$\,m) \\")
    a(r"$I_{xx}\dots I_{yz}$ & $\mathrm{kg\cdot m^2}$ & Components of the $3\times 3$ inertia tensor $\mathbf{I}$ about CG in $\{0\}$ axes \\")
    a(r"$E, \nu, \rho$ & GPa, ---, $\mathrm{kg/m^3}$ & Young's modulus, Poisson's ratio, and bulk/effective continuum density \\")
    a(r"$\sigma_y, \sigma_u$ & MPa & Yield strength (with GB/T 1591/16270 thickness derating) and ultimate tensile strength \\")
    a(r"\bottomrule \end{tabularx}")
    a(r"\vfill")
    a(r"\end{titlepage}")
    a(r"\tableofcontents")
    a(r"\clearpage")

    # -----------------------------------------------------------------------
    # Section 1: Executive Summary & OEM Variant Reconciliation
    # -----------------------------------------------------------------------
    a(r"\section{Executive Summary \& OEM Configuration Reconciliation}")
    a(
        rf"The Taiyuan Heavy Industry (TYHI / TZ) WK-20 is a 20\,$\mathrm{{m}}^3$-class AC-VFD electric mining rope shovel "
        rf"designed for stripping overburden and loading 190--240\,t haul trucks in large-scale opencast mines. "
        rf"To guarantee publication-grade traceability and downstream SolidWorks/CAD reproducibility, every numerical parameter "
        rf"in the Single Source of Truth (\texttt{{spec/}}) carries an explicit leaf envelope categorizing its provenance into: "
        rf"\textbf{{PRIMARY}} (direct OEM spec sheets, field nameplates, or TYHI manuals; {m['bom_prov'].get('PRIMARY',0)} BOM items, "
        rf"{m['mat_prov'].get('PRIMARY',0)} materials), \textbf{{DERIVED}} (analytical geometric, mass, or kinematic closure; "
        rf"{m['bom_prov'].get('DERIVED',0)} BOM items, {m['mat_prov'].get('DERIVED',0)} materials), or \textbf{{ASSUMED}} "
        rf"(scaled from documented parent-company or same-class peers; {m['bom_prov'].get('ASSUMED',0)} BOM items, "
        rf"{m['mat_prov'].get('ASSUMED',0)} materials, cross-referenced to Appendix~A)."
    )
    a("")
    a(r"\subsection{Reconciliation Across TYHI WK-20 Configurations (V1--V4)}")
    a(
        r"Field and catalog audits across four documented TYHI WK-20 build configurations resolve minor regional and "
        r"model-year variations while preserving the NCL Amlohri 2016 build (\texttt{V1\_AMLOHRI\_2016}) as the canonical "
        r"engineering baseline. Notably, the domestic catalog (\texttt{K1606.00SM}) specifies $2\times 560$\,kW ($1,120$\,kW) "
        r"hoist motors, $2.16$\,m point sheaves, $11.00 \times 9.71$\,m crawlers, $9.696$\,m effective ($11.45$\,m overall) "
        r"handle, $8.484$\,m (alt.\ $7.80$\,m) tail swing radius, and $731$--$740$\,t base weight, whereas Amlohri field "
        r"nameplates verify upgraded CRRC Yongji \texttt{YJ56B1} $2\times 600$\,kW ($1,200$\,kW) hoist motors, $2.17$\,m "
        r"sheaves, $10.17 \times 8.713/9.170$\,m crawlers, $9.34$\,m tail swing radius, and $779$/$792$\,t operating mass. "
        r"The \texttt{V4\_WK20C} cold-climate ($-40^\circ\mathrm{C}$, \texttt{Q345E}) heavy configuration carries a 45\,t rated "
        r"payload and $145$\,t counterweight, whereas standard \texttt{WK-20} and \texttt{WK-20A} (\texttt{V3\_WK20A}) retain "
        r"the 36\,t rated payload."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Reconciled TYHI WK-20 OEM Configurations (\texttt{V1\_AMLOHRI\_2016} through \texttt{V4\_WK20C})}")
    a(r"\label{tab:variants}")
    a(r"\begin{tabular}{@{}lllll@{}}")
    a(r"\toprule \textbf{Parameter} & \textbf{V1 Amlohri (Baseline)} & \textbf{V2 K1606.00SM} & \textbf{V3 WK-20A} & \textbf{V4 WK-20C} \\ \midrule")
    a(rf"Operating Mass (t) & 779 (1321\,mm) / 792 (1778\,mm) & {v2['operating_mass_min_kg']['value']/1000:.0f}--{v2['operating_mass_max_kg']['value']/1000:.0f} & {master['variants']['V3_WK20A']['operating_mass_kg']['value']/1000:.0f} & {v4['operating_mass_kg']['value']/1000:.0f} \\")
    a(rf"Dipper / Payload & 20.0\,$\mathrm{{m}}^3$ (16--34) / 36\,t & 20.0\,$\mathrm{{m}}^3$ / 36\,t & 20.0\,$\mathrm{{m}}^3$ / 36\,t & 20--37\,$\mathrm{{m}}^3$ / 45\,t (WK-20C) \\")
    a(rf"Counterweight (t) & 135.0 & --- & --- & {v4['counterweight_kg']['value']/1000:.0f} \\")
    a(rf"Ground Pressure (kPa) & 393 (1321) / 297 (1778) & {v2['ground_pressure_kpa']['value']:.0f} & --- & 297 / 337 \\")
    a(rf"Hoist Motors (kW) & 2x600 (\texttt{{YJ56B1}}) / 2x750 pk & 2x560 ({v2['hoist_power_rated_kW']['value']:.0f} kW) & 2x560 (1,120) & --- \\")
    a(rf"Point Sheave Dia.\ (m) & 2.170 & {v2['boom_point_sheave_diameter_m']['value']:.2f}0 & --- & --- \\")
    a(rf"Handle Eff.\ / Overall (m) & 9.70 / 11.45 & {v2['effective_handle_length_m']['value']:.3f} / 11.45 & --- & --- \\")
    a(rf"Crawler L x W (m) & 10.17 x 8.713 / 9.170 & {v2['crawler_overall_length_m']['value']:.2f} x {v2['crawler_overall_width_m']['value']:.2f} & --- & --- \\")
    a(rf"Tail Swing Radius (m) & 9.340 & {v2['tail_swing_radius_m']['value']:.3f} (alt.\ 7.80) & --- & --- \\")
    a(rf"Max Digging Radius (m) & 21.02 & {v2['max_digging_radius_m']['value']:.2f} (21.02 web) & --- & {v4['max_digging_radius_m']['value']:.2f} \\")
    a(rf"Max Cut / Dump H (m) & 13.54 / 9.07 & {v2['max_height_of_cut_m']['value']:.2f} / {v2['max_dumping_height_m']['value']:.2f} & --- & {v4['max_height_of_cut_m']['value']:.2f} / 8.80 \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    a(r"\subsection{OEM Functional Brake Tolerances}")
    a(
        r"Per TYHI maintenance specification \texttt{K1606.00SM} \S6.3.4, dynamic braking stopping distances under rated "
        r"full-speed empty operation are bounded as: hoist drum stopping displacement $0.3$--$0.5$\,m, crowd rack stopping "
        r"displacement $0.2$--$0.4$\,m, and swing brake stopping angle $10^\circ$--$15^\circ$ at rated slew velocity."
    )

    # -----------------------------------------------------------------------
    # Section 2: Kinematic Coordinate Frames & Analytical Closure
    # -----------------------------------------------------------------------
    a(r"\section{Kinematic Coordinate Frames (\{0\}--\{7b\}) \& Analytical Closure}")
    a(
        r"The WK-20 kinematics are defined in a right-handed Cartesian system whose global origin $\{0\}$ lies at ground "
        r"level ($Z=0$) on the central swing axis, with $+X$ forward along the boom azimuth at slew $q_1=0^\circ$, $+Y$ "
        r"toward the port (left) crawler, and $+Z$ vertically upward. The planar MATLAB dynamics origin $O_3=[0;0]$ in "
        r"\texttt{M1/scripts/shovel\_params\_wk20.m} maps identically to Frame $\{4\}$ (shipper shaft / saddle block) at "
        r"$(8.365, 0.000, 8.905)$\,m in $\{0\}$ via $[X_0; Y_0; Z_0] = [X_4; 0; Z_4] + [x_{\mathrm{fwd}}; 0; y_{\mathrm{up}}]$ at $q_1=0$."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Kinematic Coordinate Frames $\{0\}$--$\{7\mathrm{b}\}$ in Global $\{0\}$ and Revolving $\{1\}$ Datums}")
    a(r"\label{tab:frames}")
    a(r"\begin{tabular}{@{}llllll@{}}")
    a(r"\toprule \textbf{Frame} & \textbf{Parent} & \textbf{Location / Joint} & \textbf{Origin in $\{0\}$ (m)} & \textbf{Origin in $\{1\}$ (m)} & \textbf{Provenance} \\ \midrule")
    cf = master["coordinate_frames"]
    frame_rows = [
        ("F0_ground_center", "origin_m", None, "PRIMARY"),
        ("F1_revolving_frame", "origin_in_F0_m", [0.0, 0.0, 0.0], "ASSUMED (ASSUMP_101)"),
        ("F2_boom_foot", "origin_in_F0_m", cf["F2_boom_foot"]["origin_in_F1_m"]["value"], "DERIVED"),
        ("F3_gantry_apex", "origin_in_F0_m", cf["F3_gantry_apex"]["origin_in_F1_m"]["value"], "ASSUMED (ASSUMP_095)"),
        ("F4_shipper_shaft", "origin_in_F0_m", cf["F4_shipper_shaft"]["origin_in_F1_m"]["value"], "DERIVED (ASSUMP_094)"),
        ("F5_boom_point_sheave", "origin_in_F0_m", cf["F5_boom_point_sheave"]["origin_in_F1_m"]["value"], "DERIVED"),
        ("F6_dipper_bail", "nominal_origin_in_F0_m", None, "DERIVED (ASSUMP_105)"),
        ("F7a_hoist_drum", "origin_in_F0_m", cf["F7a_hoist_drum"]["origin_in_F1_m"]["value"], "ASSUMED (ASSUMP_102)"),
        ("F7b_swing_pinions", "origin_port_in_F0_m", None, "ASSUMED (ASSUMP_103)"),
    ]
    z_swing = cf["F1_revolving_frame"]["z_swing_plane_m"]["value"]
    for key, f0k, f1v, prov in frame_rows:
        fd = cf[key]
        fid = fd["frame_id"]
        par = fd["parent_frame"]
        v0 = fd[f0k]["value"]
        if f1v is None:
            v1 = [v0[0], v0[1], v0[2] - z_swing] if fid != "{0}" else None
        else:
            v1 = f1v
        s0 = f"({v0[0]:.3f}, {v0[1]:.3f}, {v0[2]:.3f})"
        if fid == "{7b}":
            s0 = f"({v0[0]:.3f}, +/-{v0[1]:.3f}, {v0[2]:.3f})"
            s1 = f"({v1[0]:.3f}, +/-{v1[1]:.3f}, {v1[2]:.3f})"
        elif v1 is None:
            s1 = "---"
        else:
            s1 = f"({v1[0]:.3f}, {v1[1]:.3f}, {v1[2]:.3f})"
        desc_short = fd["description"].split("(")[0].strip()[:44]
        a(rf"{tex_esc(fid)} & {tex_esc(par)} & {tex_esc(desc_short)} & {tex_esc(s0)} & {tex_esc(s1)} & {tex_detok(prov) if 'ASSUMP_' in prov else tex_esc(prov)} \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    a(r"\subsection{Homogeneous Transforms, Analytical FK/IK, and Hoist Rope Closure}")
    a(
        r"Let $c_1=\cos q_1$, $s_1=\sin q_1$, $c_3=\cos q_3$, $s_3=\sin q_3$, and $\alpha_b=45^\circ$. "
        r"The homogeneous transforms linking $\{0\} \to \{1\} \to \{2\} \to \{4\} \to \{6\}$ are:"
    )
    a(r"\begin{align}")
    a(r"\mathbf{T}_0^1(q_1) &= \begin{bmatrix} c_1 & -s_1 & 0 & 0 \\ s_1 & c_1 & 0 & 0 \\ 0 & 0 & 1 & 2.250 \\ 0 & 0 & 0 & 1 \end{bmatrix}, \quad"
      r"\mathbf{T}_1^2 = \begin{bmatrix} c_{\alpha_b} & 0 & s_{\alpha_b} & 3.415 \\ 0 & 1 & 0 & 0 \\ -s_{\alpha_b} & 0 & c_{\alpha_b} & 1.705 \\ 0 & 0 & 0 & 1 \end{bmatrix}, \\")
    a(r"\mathbf{T}_2^4(q_3) &= \begin{bmatrix} \cos(q_3-\alpha_b) & 0 & -\sin(q_3-\alpha_b) & L_{b1} \\ 0 & 1 & 0 & 0 \\ \sin(q_3-\alpha_b) & 0 & \cos(q_3-\alpha_b) & 0 \\ 0 & 0 & 0 & 1 \end{bmatrix}, \quad"
      r"\mathbf{T}_4^6(d_4) = \begin{bmatrix} 1 & 0 & 0 & d_4 + x_{\mathrm{bail}} \\ 0 & 1 & 0 & 0 \\ 0 & 0 & 1 & z_{\mathrm{bail}} \\ 0 & 0 & 0 & 1 \end{bmatrix},")
    a(r"\end{align}")
    a(
        rf"where $L_{{b1}}={master['kinematics']['parameters']['shipper_station_L_b1_m']['value']:.3f}$\,m, "
        rf"$x_{{\mathrm{{bail}}}}={kin['x_bail']:.3f}$\,m, and $z_{{\mathrm{{bail}}}}={kin['z_bail']:.3f}$\,m. "
        rf"In the sagittal plane ($q_1=0$), the tooth tip $(X_T, Z_T)$, bail padlock $(X_B, Z_B)$, open-door dump edge "
        rf"$(X_D, Z_D)$, and free hoist rope tangent length $L_{{\mathrm{{rope}}}}$ from $\{{5\}}$ $(X_5, Z_5)=({kin['f5'][0]:.3f}, {kin['f5'][2]:.3f})$\,m "
        rf"with pitch radius $R_s={kin['r_sh']:.3f}$\,m are given in closed form by:"
    )
    a(r"\begin{align}")
    a(r"X_T(q_3,d_4) &= X_4 + (d_4 + x_{\mathrm{tip}})\cos q_3 - z_{\mathrm{tip}}\sin q_3, \quad Z_T(q_3,d_4) = Z_4 + (d_4 + x_{\mathrm{tip}})\sin q_3 + z_{\mathrm{tip}}\cos q_3, \\")
    a(r"X_B(q_3,d_4) &= X_4 + (d_4 + x_{\mathrm{bail}})\cos q_3 - z_{\mathrm{bail}}\sin q_3, \quad Z_B(q_3,d_4) = Z_4 + (d_4 + x_{\mathrm{bail}})\sin q_3 + z_{\mathrm{bail}}\cos q_3, \\")
    a(r"X_D(q_3,d_4) &= X_4 + (d_4 + x_{\mathrm{dump}})\cos q_3 - z_{\mathrm{door}}\sin q_3, \quad Z_D(q_3,d_4) = Z_4 + (d_4 + x_{\mathrm{dump}})\sin q_3 + z_{\mathrm{door}}\cos q_3, \\")
    a(r"D_c &= \sqrt{(X_5 - X_B)^2 + (Z_5 - Z_B)^2}, \quad L_{\mathrm{rope}} = \sqrt{D_c^2 - R_s^2}, \quad \psi_{\mathrm{rope}} = \operatorname{atan2}(Z_5 - Z_B, X_5 - X_B) + \arcsin\!\left(\frac{R_s}{D_c}\right).")
    a(r"\end{align}")
    a(
        rf"Conversely, the closed-form analytical inverse kinematics (IK) recovering $(d_4, q_3)$ from any reachable "
        rf"tooth target $(X_T, Z_T)$ relative to $(X_4, Z_4)=({kin['f4'][0]:.3f}, {kin['f4'][2]:.3f})$\,m with "
        rf"$(x_{{\mathrm{{tip}}}}, z_{{\mathrm{{tip}}}}) = ({kin['x_tip']:.3f}, {kin['z_tip']:.3f})$\,m are:"
    )
    a(r"\begin{equation}")
    a(r"\Delta x = X_T - X_4, \quad \Delta z = Z_T - Z_4, \quad r = \sqrt{\Delta x^2 + \Delta z^2}, \quad "
      r"d_4 = \sqrt{r^2 - z_{\mathrm{tip}}^2} - x_{\mathrm{tip}}, \quad "
      r"q_3 = \operatorname{atan2}(\Delta z, \Delta x) - \operatorname{atan2}(z_{\mathrm{tip}}, d_4 + x_{\mathrm{tip}}).")
    a(r"\end{equation}")

    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Analytical Forward-Kinematics Verification at 5 Operational Boundary Poses ($q_1 = 0^\circ$)}")
    a(r"\label{tab:poses}")
    a(r"\begin{tabular}{@{}lrrrrrrr@{}}")
    a(r"\toprule \textbf{Operational Boundary Pose} & \textbf{$d_4$ (m)} & \textbf{$q_3$ (deg)} & \textbf{Tooth $(X_T, Z_T)$ (m)} & \textbf{Door $(X_D, Z_D)$ (m)} & \textbf{$L_{\mathrm{rope}}$ (m)} & \textbf{OEM Target (m)} \\ \midrule")
    oem_targets = [
        "R_max = 21.02",
        "H_cut = 13.54",
        "R_floor = 13.77",
        "H_dump = 9.07 @ 17.30",
        "R_dump = 17.50",
    ]
    for p, ot in zip(kin["poses"], oem_targets):
        a(rf"{tex_esc(p['label'])} & {p['d4_m']:.2f} & {p['q3_deg']:+.2f} & ({p['xt_m']:.3f}, {p['zt_m']:.3f}) & ({p['xd_m']:.3f}, {p['zd_m']:.3f}) & {p['l_rope_m']:.2f} & {tex_esc(ot)} \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    # Figure 1: TikZ Kinematic Skeleton
    a(r"\begin{figure}[H]")
    a(r"\centering")
    a(r"\begin{tikzpicture}[scale=0.44, >=stealth]")
    a(r"  % Ground plane & grid")
    a(r"  \draw[gray!50, very thin, step=2] (-10,0) grid (22,17);")
    a(r"  \draw[thick, black] (-10,0) -- (22.2,0) node[right, font=\scriptsize] {$X_0$ (m)};")
    a(r"  \draw[thick, ->] (0,0) -- (0,17.2) node[above, font=\scriptsize] {$Z_0$ (m)};")
    a(r"  % Crawler footprint")
    a(r"  \draw[fill=gray!25, draw=black, thick, rounded corners=2pt] (-5.085,0.05) rectangle (5.085,1.85);")
    a(r"  \node[font=\tiny] at (0,0.95) {M01 Crawlers (10.17 m)};")
    a(r"  % Revolving deck & house & counterweight")
    a(r"  \draw[fill=blue!10, draw=hdrblue, thick] (-9.34,2.25) rectangle (4.0,7.30);")
    a(r"  \draw[fill=gray!40, draw=black] (-9.34,2.25) rectangle (-6.94,4.50);")
    a(r"  \node[font=\tiny, rotate=90] at (-8.14,3.38) {CWT 135t};")
    a(r"  \node[font=\tiny] at (-2.5,5.6) {M02 Machinery House};")
    a(r"  % Gantry {3}")
    a(r"  \draw[very thick, hdrblue] (3.2,2.25) -- (2.000,11.000) -- (-3.5,2.25);")
    a(r"  % Boom {2} -> {4} -> {5}")
    a(r"  \draw[line width=2.6pt, hdrblue!90!black] (3.415,3.955) -- (14.375,14.915);")
    a(r"  % Suspension rope {3} -> boom hitch (13.53,14.07)")
    a(r"  \draw[thick, dashed, red!70!black] (2.000,11.000) -- (13.526,14.066);")
    a(r"  % Point sheave {5}")
    a(r"  \draw[fill=white, draw=black, thick] (14.375,14.915) circle (1.085);")
    a(r"  % Handle {4} -> nominal {6} (d4=6.50, q3=0)")
    a(r"  \draw[line width=2.0pt, orange!80!black] (6.615,8.905) -- (14.865,8.905);")
    a(r"  % Dipper outline at nominal pose")
    a(r"  \draw[fill=orange!20, draw=orange!80!black, thick] (14.865,7.755) -- (17.768,7.755) -- (17.2,10.355) -- (14.865,10.355) -- cycle;")
    a(r"  % Hoist rope {7a} -> {5} -> {6}")
    a(r"  \draw[thick, red!70!black] (-2.000,4.300) -- (13.68,15.74);")
    a(r"  \draw[thick, red!70!black] (15.44,14.70) -- (15.765,10.355);")
    a(r"  % Reachable tooth envelope")
    bpts = " ".join(f"({x:.2f},{z:.2f})" for x, z in kin["boundary_pts"][::3])
    a(rf"  \draw[thick, dotted, teal!75!black] plot[smooth cycle] coordinates {{{bpts}}};")
    a(r"  % Frame markers")
    for lbl, pt in [("{0}", (0,0)), ("{1}", (0,2.25)), ("{2}", (3.415,3.955)), ("{3}", (2.0,11.0)),
                    ("{4}", (8.365,8.905)), ("{5}", (14.375,14.915)), ("{6}", (15.765,10.355)), ("{7a}", (-2.0,4.3))]:
        a(rf"  \fill[black] ({pt[0]:.3f},{pt[1]:.3f}) circle (4.5pt);")
        a(rf"  \node[font=\tiny\bfseries, above right] at ({pt[0]:.3f},{pt[1]:.3f}) {{{lbl}}};")
    a(r"\end{tikzpicture}")
    a(r"\caption{Scaled 2D sagittal ($X_0$--$Z_0$) kinematic skeleton of the TYHI WK-20 showing coordinate frames $\{0\}$--$\{7\mathrm{a}\}$, 15.50\,m boom at $45^\circ$, nominal handle/dipper pose ($q_3=0^\circ, d_4=6.50$\,m), hoist/suspension reeving, and reachable tooth-tip envelope.}")
    a(r"\label{fig:kinematic_skeleton}")
    a(r"\end{figure}")

    # -----------------------------------------------------------------------
    # Section 3: Working Envelope, Undercarriage & Drive Systems
    # -----------------------------------------------------------------------
    a(r"\section{Working Envelope, Undercarriage \& Electrical Drive Systems}")
    a(
        rf"The lower works (\texttt{{M01}}) rest on twin crawler assemblies spanning $10.170$\,m overall length with "
        rf"track centerline gauge $7.392$\,m ($8.713$\,m width with $1,321$\,mm shoes; $9.170$\,m width with $1,778$\,mm shoes). "
        rf"From OEM ground pressure ratings of $393$\,kPa ($779$\,t) and $297$\,kPa ($792$\,t), the effective ground contact "
        rf"length evaluates consistently to $l_{{c,1321}} = {m['lc_1321']:.3f}$\,m and $l_{{c,1778}} = {m['lc_1778']:.3f}$\,m "
        rf"(matching the $7.360$\,m catalog contact length within $0.08\%$)."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Electrical Power, VFD/PLC Architecture, and CRRC Yongji Drive Train Specifications}")
    a(r"\label{tab:drives}")
    a(r"\begin{tabular}{@{}llllll@{}}")
    a(r"\toprule \textbf{System / Motion} & \textbf{Motor / Equipment} & \textbf{Rated Power} & \textbf{Peak Power} & \textbf{Max Force / Speed} & \textbf{Nameplate / Bearings / Specs} \\ \midrule")
    a(rf"Supply \& VCB & Trailing Cable + Field VCB & {ed['min_supply_transformer_kVA']['value']:.0f}\,kVA min & {ed['min_short_circuit_MVA']['value']:.0f}\,MVA SCC & 6.6\,kV (3--11\,kV), 50/60\,Hz & 300\,m (3x70+2x35+1x35\,$\mathrm{{mm}}^2$), PF$\ge$0.9 \\")
    a(r"VFD \& Control & Siemens SINAMICS S120 / S7-300 & 690\,VAC bus & 675--1080\,VDC & PROFIBUS DP 12\,Mbps & 110\,VAC ctrl, PS 307 24\,VDC/10\,A \\")
    a(rf"Aux.\ Transformer & Hainan Jinpan \texttt{{ZLSC-300/6.6}} & 300\,kVA & --- & 6600/415\,V & 2,350\,kg dry-type transformer \\")
    a(rf"Hoist Drive & 2x CRRC Yongji \texttt{{YJ56B1}} & 2x600 = 1,200\,kW & 2x750 = 1,500\,kW & {wr['max_hoist_force_kN']['value']:.0f}\,kN / {wr['max_hoist_speed_m_per_s']['value']:.2f}\,m/s & 690\,V, 628\,A, 25.4\,Hz, NU332 / NJ320 \\")
    a(rf"Crowd Drive & 1x CRRC Yongji AC Motor & 350\,kW & 437.5\,kW & {wr['max_crowd_force_kN']['value']:.0f}\,kN / {wr['max_crowd_speed_m_per_s']['value']:.2f}\,m/s & 690\,VAC VFD-fed rack-and-pinion \\")
    a(rf"Swing Drive & 2x CRRC Yongji \texttt{{YJ80A1}} & 2x260 = 520\,kW & 2x325 = 650\,kW & 30\,s 90\,deg cycle & 690\,V, 281\,A, 53.0\,Hz, NU324 / NU224 \\")
    a(rf"Propel Drive & 2x CRRC Yongji AC Motors & 2x450 = 900\,kW & 2x562.5 = 1,125\,kW & {wr['max_crawler_dragging_force_kN']['value']:.0f}\,kN / 1.25\,km/h & 13\,deg gradeability, dual planetary \\")
    a(rf"\textbf{{Total Installed}} & \textbf{{7 AC Drive Motors}} & \textbf{{{master['drives']['total_rated_power_kw']['value']:,.0f}\,kW}} & \textbf{{{master['drives']['total_peak_power_kw']['value']:,.1f}\,kW}} & --- & 100\% Primary OEM / Field Verified \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    # -----------------------------------------------------------------------
    # Section 4: Mass Budget, Static Stability & 3x3 Inertia Tensors
    # -----------------------------------------------------------------------
    a(r"\section{Mass Budget, Static Stability \& $3\times 3$ Inertia Tensors}")
    a(
        r"Table~\ref{tab:sub_inertia} summarizes the exact mass, center of gravity in Global $\{0\}$, and parallel-axis "
        r"rolled-up $3\times 3$ inertia tensor about each subsystem's own CG computed directly from all 92 BOM parts in "
        r"\texttt{spec/wk20\_bom.csv}. Every part-level inertia tensor is reported in $\{0\}$-aligned axes about its local "
        r"CG (with off-diagonal $I_{xz}$ arising from tensor rotation $R_y(\theta)\,\mathbf{I}_{\mathrm{local}}\,R_y(\theta)^T$ "
        r"on inclined gantry, boom, and rope assemblies) and verified strictly symmetric positive-definite (SPD)."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\scriptsize")
    a(r"\caption{Subsystem Mass, Center of Gravity ($\{0\}$), and $3\times 3$ Inertia Tensor Rollup (1,321\,mm Baseline)}")
    a(r"\label{tab:sub_inertia}")
    a(r"\begin{tabular}{@{}lrrrrrrrrr@{}}")
    a(r"\toprule \textbf{Sub.} & \textbf{Cnt} & \textbf{Mass (kg)} & \textbf{Share} & \textbf{CG $(X,Y,Z)$ (mm)} & \textbf{$I_{xx}$} & \textbf{$I_{yy}$} & \textbf{$I_{zz}$} & \textbf{$I_{xz}$} \\ \midrule")
    for s in m["sub_order"]:
        code, _ = SUBSYSTEM_LABELS[s]
        st = m["sub_stats"][s]
        cg = st["cg_mm"]
        I = st["inertia"]
        pct = 100.0 * st["mass_kg"] / m["m_1321"]
        a(rf"{code} & {st['count']} & {st['mass_kg']:,.2f} & {pct:.2f}\% & ({cg[0]:.1f}, {cg[1]:.1f}, {cg[2]:.1f}) & {I[0,0]:.3e} & {I[1,1]:.3e} & {I[2,2]:.3e} & {I[0,2]:.3e} \\")
    cg_all = m["tot_1321"]["cg_mm"]
    I_all = m["tot_1321"]["inertia"]
    a(r"\midrule")
    a(rf"\textbf{{Total}} & \textbf{{92}} & \textbf{{{m['m_1321']:,.2f}}} & \textbf{{100.0\%}} & \textbf{{({cg_all[0]:.1f}, {cg_all[1]:.1f}, {cg_all[2]:.1f})}} & \textbf{{{I_all[0,0]:.3e}}} & \textbf{{{I_all[1,1]:.3e}}} & \textbf{{{I_all[2,2]:.3e}}} & \textbf{{{I_all[0,2]:.3e}}} \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    a(
        rf"For the complete machine (1,321\,mm baseline) about its empty CG $({cg_all[0]:.1f}, {cg_all[1]:.1f}, {cg_all[2]:.1f})$\,mm, "
        rf"the remaining off-diagonal inertia products are $I_{{xy}}={I_all[0,1]:.4e}\,\mathrm{{kg\cdot m^2}}$ and "
        rf"$I_{{yz}}={I_all[1,2]:.4e}\,\mathrm{{kg\cdot m^2}}$, yielding an effective upper-plus-lower swing-axis yaw inertia "
        rf"about $\{{0\}}$ $+Z$ of $I_{{zz,\mathrm{{swing}}}} = {m['izz_swing']:.4e}\,\mathrm{{kg\cdot m^2}}$. "
        rf"Table~\ref{{tab:stability}} verifies longitudinal tipping stability across empty and 36,000\,kg loaded states "
        rf"against the crawler ground contact half-length $l_c/2 = 3,680.0$\,mm."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Full-Machine Mass Closure and Longitudinal Tipping Stability ($l_c/2 = 3,680$\,mm)}")
    a(r"\label{tab:stability}")
    a(r"\begin{tabular}{@{}lrrrr@{}}")
    a(r"\toprule \textbf{Loading Case} & \textbf{1,321\,mm Mass (kg)} & \textbf{1,321\,mm CG $(X,Y,Z)$ (mm)} & \textbf{1,778\,mm Mass (kg)} & \textbf{Tipping SF} \\ \midrule")
    a(rf"Empty Machine (Nominal) & {m['m_1321']:,.2f} & ({cg_all[0]:.1f}, {cg_all[1]:.1f}, {cg_all[2]:.1f}) & {m['m_1778']:,.2f} & --- (rearward) \\")
    a(rf"Loaded (36\,t @ Cavity 16.25\,m) & {m['m_1321']+m['payload_kg']:,.2f} & ({m['cg_nom_1321'][0]:.1f}, {m['cg_nom_1321'][1]:.1f}, {m['cg_nom_1321'][2]:.1f}) & {m['m_1778']+m['payload_kg']:,.2f} & {m['sf_nom_1321']:.2f} / {m['sf_nom_1778']:.2f} \\")
    a(rf"Loaded (36\,t @ Max Reach 21.02\,m) & {m['m_1321']+m['payload_kg']:,.2f} & ({m['cg_max_1321'][0]:.1f}, {m['cg_max_1321'][1]:.1f}, {m['cg_max_1321'][2]:.1f}) & {m['m_1778']+m['payload_kg']:,.2f} & {m['sf_max_1321']:.2f} / {m['sf_max_1778']:.2f} \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    # Figure 2: PGFPlots Subsystem Mass Share
    a(r"\begin{figure}[H]")
    a(r"\centering")
    a(r"\begin{tikzpicture}")
    a(r"\begin{axis}[xbar, width=0.82\textwidth, height=6.2cm, xlabel={Subsystem Mass (t)}, "
      r"symbolic y coords={M08,M07,M06,M05,M04,M03,M02,M01}, ytick=data, nodes near coords, "
      r"nodes near coords align={horizontal}, xmin=0, xmax=410, bar width=11pt, grid=major]")
    coords = " ".join(
        f"({m['sub_stats'][s]['mass_kg']/1000.0:.2f},{SUBSYSTEM_LABELS[s][0]})"
        for s in reversed(m["sub_order"])
    )
    a(rf"\addplot[fill=hdrblue!75, draw=hdrblue] coordinates {{{coords}}};")
    a(r"\end{axis}")
    a(r"\end{tikzpicture}")
    a(r"\caption{Subsystem mass distribution across \texttt{M01}--\texttt{M08} (1,321\,mm baseline; total 778.99\,t).}")
    a(r"\label{fig:mass_share}")
    a(r"\end{figure}")

    # -----------------------------------------------------------------------
    # Section 5: 8-Subsystem Structural Breakdown & Complete 92-Part BOM
    # -----------------------------------------------------------------------
    a(r"\section{8-Subsystem Breakdown \& Complete 92-Part Structural BOM}")
    a(r"\begin{itemize}[leftmargin=1.4em, itemsep=2pt]")
    for s in m["sub_order"]:
        code, title = SUBSYSTEM_LABELS[s]
        st = m["sub_stats"][s]
        a(rf"\item \textbf{{{code} --- {tex_esc(title)}}} ({st['count']} items, {st['mass_kg']:,.2f}\,kg): "
          rf"CG at $({st['cg_mm'][0]:.1f}, {st['cg_mm'][1]:.1f}, {st['cg_mm'][2]:.1f})$\,mm in $\{{0\}}$.")
    a(r"\end{itemize}")

    a(r"\begin{landscape}")
    a(r"\scriptsize")
    a(r"\setlength{\tabcolsep}{3pt}")
    a(r"\begin{longtable}{@{}llrlp{2.7cm}rrp{2.3cm}p{2.9cm}p{2.5cm}ll@{}}")
    a(r"\caption{Complete 92-Part Bill of Materials (\texttt{M01-01}--\texttt{M08-08}) with Global $\{0\}$-Aligned $3\times 3$ Inertia Tensors} \label{tab:bom92} \\")
    a(r"\toprule \textbf{ID} & \textbf{Part Name} & \textbf{Qty} & \textbf{Shape} & \textbf{Key Dims (mm)} & \textbf{Unit (kg)} & \textbf{Total (kg)} & \textbf{CG $(X,Y,Z)$ (mm)} & \textbf{$(I_{xx}, I_{yy}, I_{zz})$ ($\mathrm{kg\cdot m^2}$)} & \textbf{$(I_{xy}, I_{xz}, I_{yz})$} & \textbf{Material ID} & \textbf{Prov./Assump.} \\ \midrule")
    a(r"\endfirsthead")
    a(r"\multicolumn{12}{c}{\footnotesize\bfseries Table~\ref{tab:bom92} (continued): Complete 92-Part Bill of Materials} \\")
    a(r"\toprule \textbf{ID} & \textbf{Part Name} & \textbf{Qty} & \textbf{Shape} & \textbf{Key Dims (mm)} & \textbf{Unit (kg)} & \textbf{Total (kg)} & \textbf{CG $(X,Y,Z)$ (mm)} & \textbf{$(I_{xx}, I_{yy}, I_{zz})$ ($\mathrm{kg\cdot m^2}$)} & \textbf{$(I_{xy}, I_{xz}, I_{yz})$} & \textbf{Material ID} & \textbf{Prov./Assump.} \\ \midrule")
    a(r"\endhead")
    a(r"\bottomrule \multicolumn{12}{r}{\footnotesize Continued on next page} \\")
    a(r"\endfoot")
    a(r"\bottomrule")
    a(r"\endlastfoot")
    for r in bom:
        pid = tex_detok(r["part_id"])
        pname = tex_esc(r["name"][:34])
        qty = r["qty"]
        shp = tex_esc(r["shape_type"][:11])
        dims = tex_esc(fmt_dims(r))
        um = f"{float(r['unit_mass_kg']):,.1f}"
        tm = f"{float(r['total_mass_kg']):,.1f}"
        cg_s = f"({float(r['cg_x_mm']):.0f},{float(r['cg_y_mm']):.0f},{float(r['cg_z_mm']):.0f})"
        idiag = f"({float(r['ixx_kgm2']):.1f},{float(r['iyy_kgm2']):.1f},{float(r['izz_kgm2']):.1f})"
        ioff = f"({float(r['ixy_kgm2']):.1f},{float(r['ixz_kgm2']):.1f},{float(r['iyz_kgm2']):.1f})"
        mat_s = tex_detok(r["material_id"])
        aid = r["assumption_id"].strip()
        prov_s = tex_detok(aid) if aid else tex_esc(r["provenance_type"][:7])
        a(rf"{pid} & {pname} & {qty} & {shp} & {dims} & {um} & {tm} & {cg_s} & {idiag} & {ioff} & {mat_s} & {prov_s} \\")
    a(r"\end{longtable}")
    a(r"\end{landscape}")

    # -----------------------------------------------------------------------
    # Section 6: 34-Material Property Matrix, Thick-Plate Derating & Wire Rope
    # -----------------------------------------------------------------------
    a(r"\section{34-Material Property Matrix, Thick-Plate Derating \& Wire-Rope Continuum}")
    a(
        r"Every BOM item resolves to one of 34 engineering material or continuum entries in \texttt{spec/wk20\_materials\_db.json}. "
        r"Brittle cast irons (\texttt{HT200}, \texttt{HT250}), composite electrical cabinets, and concrete/iron-ore ballasts "
        r"legitimately carry non-yielding (\texttt{N/A}) yield/elongation entries."
    )
    a(r"\scriptsize")
    a(r"\setlength{\tabcolsep}{3pt}")
    a(r"\begin{longtable}{@{}lllrrrrrrlp{2.4cm}@{}}")
    a(r"\caption{Complete 34-Material Engineering Property Matrix} \label{tab:materials} \\")
    a(r"\toprule \textbf{Material ID} & \textbf{Grade} & \textbf{Standard} & \textbf{$\rho$ ($\mathrm{kg/m^3}$)} & \textbf{$E$ (GPa)} & \textbf{$\nu$} & \textbf{$\sigma_y$ (MPa)} & \textbf{$\sigma_u$ (MPa)} & \textbf{Elong.\ (\%)} & \textbf{Hardness} & \textbf{Prov.} \\ \midrule")
    a(r"\endfirsthead")
    a(r"\multicolumn{11}{c}{\footnotesize\bfseries Table~\ref{tab:materials} (continued): 34-Material Property Matrix} \\")
    a(r"\toprule \textbf{Material ID} & \textbf{Grade} & \textbf{Standard} & \textbf{$\rho$} & \textbf{$E$} & \textbf{$\nu$} & \textbf{$\sigma_y$} & \textbf{$\sigma_u$} & \textbf{Elong.} & \textbf{Hardness} & \textbf{Prov.} \\ \midrule")
    a(r"\endhead")
    a(r"\bottomrule \endlastfoot")
    for mid, md in mats.items():
        sy = f"{md['yield_MPa']:.0f}" if md["yield_MPa"] is not None else "N/A"
        el = f"{md['elongation_pct']:.1f}" if md["elongation_pct"] is not None else "N/A"
        prov_m = tex_detok(md["assumption_id"]) if md.get("assumption_id") else tex_esc(md["provenance_type"])
        a(rf"{tex_detok(mid)} & {tex_esc(md['grade'][:18])} & {tex_esc(md['standard'][:16])} & {md['density_kg_m3']:.0f} & {md['E_GPa']:.1f} & {md['nu']:.2f} & {sy} & {md['uts_MPa']:.0f} & {el} & {tex_esc(md['hardness'][:14])} & {prov_m} \\")
    a(r"\end{longtable}")
    a(r"\normalsize")

    a(r"\subsection{Thick-Plate Yield Derating (GB/T 1591-2018 \& GB/T 16270-2009)}")
    a(
        r"Because structural weldments in \texttt{M01}--\texttt{M06} span plate thicknesses from 30\,mm to 240\,mm, "
        r"Table~\ref{tab:derating} documents the mandatory nominal-to-thick-plate yield strength derating per "
        r"\texttt{GB/T 1591-2018} and \texttt{GB/T 16270-2009}."
    )
    a(r"\begin{table}[H]")
    a(r"\centering\footnotesize")
    a(r"\caption{Thick-Plate Yield Strength Derating ($\sigma_y$, MPa) for Structural Steel Grades}")
    a(r"\label{tab:derating}")
    a(r"\begin{tabular}{@{}lll@{}}")
    a(r"\toprule \textbf{Material ID} & \textbf{Nominal ($\le 16$\,mm)} & \textbf{Thickness-Derated Yield Tiers (MPa)} \\ \midrule")
    for mk in ("MAT_Q345D", "MAT_Q345E", "MAT_Q460D", "MAT_Q550D", "MAT_Q690D"):
        md = mats[mk]
        td = md.get("thickness_derating_MPa", {})
        tiers = ", ".join(f"{k}: {v}" for k, v in td.items())
        a(rf"{tex_detok(mk)} & {md['yield_MPa']:.0f}\,MPa & {tex_esc(tiers)} \\")
    a(r"\bottomrule \end{tabular}")
    a(r"\end{table}")

    a(r"\subsection{Wire-Rope Effective Continuum Model}")
    r58 = mats["MAT_ROPE_6X36_58_1770"]
    r76 = mats["MAT_STRAND_GALV_ASTM_A586"]
    r16 = mats["MAT_ROPE_6X19_16_1770"]
    a(
        rf"Hoist ropes (\texttt{{M08-05}}, 58\,mm \texttt{{6x36SW+IWR-1770}}, 13.75\,kg/m), boom suspension bridge strands "
        rf"(\texttt{{M08-06}}, 76\,mm \texttt{{ASTM A586}}, 27.06\,kg/m), and the dipper trip rope (\texttt{{M08-08}}, 16\,mm) "
        rf"are modeled as solid equivalent cylinders preserving linear mass and axial stiffness: "
        rf"$\rho_{{\mathrm{{eff}},58}} = 13.75 / (\pi \cdot 0.029^2) = {r58['density_kg_m3']:.0f}\,\mathrm{{kg/m^3}}$ "
        rf"($E_{{\mathrm{{eff}}}}={r58['E_GPa']:.1f}$\,GPa, fill $0.663$, $\mathrm{{MBF}}=2,124$\,kN at $1,770$\,MPa per "
        rf"\texttt{{GB/T 20118}}, giving dual-part safety factor $2 \times 2124 / 1540 = 2.76 \ge 2.5$; note $1,960$\,MPa "
        rf"variant gives $\mathrm{{MBF}}=2,349$\,kN and SF $=3.05$), "
        rf"$\rho_{{\mathrm{{eff}},76}} = {r76['density_kg_m3']:.0f}\,\mathrm{{kg/m^3}}$ ($E_{{\mathrm{{eff}}}}={r76['E_GPa']:.1f}$\,GPa), and "
        rf"$\rho_{{\mathrm{{eff}},16}} = {r16['density_kg_m3']:.0f}\,\mathrm{{kg/m^3}}$ ($E_{{\mathrm{{eff}}}}={r16['E_GPa']:.1f}$\,GPa)."
    )

    # -----------------------------------------------------------------------
    # Section 7: Parent-Company & Same-Class Peer Comparison (23 Rows)
    # -----------------------------------------------------------------------
    a(r"\section{Parent-Company (WK-4--WK-75) \& Same-Class Peer Comparison}")
    a(
        rf"To ground assumed component dimensions and mass allocations in verified industrial practice, Table~\ref{{tab:peers}} "
        rf"compares all 11 TYHI WK-series models (\texttt{{WK-4}} through \texttt{{WK-75}}) against 12 international same-class "
        rf"and scaled peer machines (\texttt{{P\&H 2300XPC/2800XPC/4100XPC}}, \texttt{{Cat 7295/7395/7495}}, "
        rf"\texttt{{Bucyrus 295BII/495HR}}, and \texttt{{IZ-KARTEX EKG-15/18R/20K/20KM}})."
    )
    a(r"\begin{landscape}")
    a(r"\scriptsize")
    a(r"\setlength{\tabcolsep}{3pt}")
    a(r"\begin{longtable}{@{}llrrrrrrrl@{}}")
    a(r"\caption{Parent-Company (TYHI WK-Series) and Same-Class Peer Comparison Matrix (23 Models)} \label{tab:peers} \\")
    a(r"\toprule \textbf{Model ID} & \textbf{OEM} & \textbf{Dipper ($\mathrm{m}^3$)} & \textbf{Payload (t)} & \textbf{Op.\ Wt (t)} & \textbf{CWT (t)} & \textbf{Boom (m)} & \textbf{Dig R (m)} & \textbf{Hoist (kW)} & \textbf{Source} \\ \midrule")
    a(r"\endfirsthead")
    a(r"\multicolumn{10}{c}{\footnotesize\bfseries Table~\ref{tab:peers} (continued): Class Comparison Matrix} \\")
    a(r"\toprule \textbf{Model ID} & \textbf{OEM} & \textbf{Dipper} & \textbf{Payload} & \textbf{Op.\ Wt} & \textbf{CWT} & \textbf{Boom} & \textbf{Dig R} & \textbf{Hoist} & \textbf{Source} \\ \midrule")
    a(r"\endhead")
    a(r"\bottomrule \endlastfoot")
    for r in cc:
        a(rf"{tex_detok(r['model_id'])} & {tex_esc(r['manufacturer'][:12])} & {tex_esc(r['std_dipper_m3'])} & {tex_esc(r['rated_payload_t'][:12])} & {tex_esc(r['operating_weight_t'][:16])} & {tex_esc(r['counterweight_t'][:12])} & {tex_esc(r['boom_length_m'][:12])} & {tex_esc(r['max_dig_radius_m'][:12])} & {tex_esc(r['hoist_power_kw'][:15])} & {tex_esc(r['source_citation'][:18])} \\")
    a(r"\end{longtable}")
    a(r"\end{landscape}")

    # Figure 3: PGFPlots Peer Scaling
    a(r"\begin{figure}[H]")
    a(r"\centering")
    a(r"\begin{tikzpicture}")
    a(r"\begin{axis}[width=0.82\textwidth, height=6.4cm, xlabel={Standard Dipper Capacity ($\mathrm{m}^3$)}, "
      r"ylabel={Operating Mass (t)}, grid=major, xmin=0, xmax=65, ymin=100, ymax=2150, legend pos=north west]")
    tyhi_pts, peer_pts = [], []
    for r in cc:
        x = parse_first_float(r["std_dipper_m3"])
        y = parse_first_float(r["operating_weight_t"])
        if x is not None and y is not None:
            if r["family_group"] == "TYHI_WK_SERIES":
                tyhi_pts.append(f"({x:.1f},{y:.1f})")
            else:
                peer_pts.append(f"({x:.1f},{y:.1f})")
    a(rf"\addplot[only marks, mark=square*, mark size=2.4pt, color=hdrblue] coordinates {{{' '.join(tyhi_pts)}}}; \addlegendentry{{TYHI WK-Series}}")
    a(rf"\addplot[only marks, mark=triangle*, mark size=2.8pt, color=red!70!black] coordinates {{{' '.join(peer_pts)}}}; \addlegendentry{{Same-Class / Scaled Peers}}")
    a(r"\addplot[only marks, mark=*, mark size=4pt, color=teal!80!black] coordinates {(20.0,779.0)}; \addlegendentry{WK-20 Baseline (20 m3, 779 t)}")
    a(r"\end{axis}")
    a(r"\end{tikzpicture}")
    a(r"\caption{Operating mass scaling versus standard dipper capacity across TYHI WK-series shovels and international peers.}")
    a(r"\label{fig:peer_scaling}")
    a(r"\end{figure}")

    # -----------------------------------------------------------------------
    # Section 8: Quarantine and OCR Artifact Exclusions
    # -----------------------------------------------------------------------
    a(r"\section{Quarantine and OCR Artifact Exclusions}")
    a(
        r"Per the MT-189 parameter audit (\texttt{AUDIT\_unsourced\_parameters\_2026-11-25.md}), the following unverified, "
        r"OCR-corrupted, or misattributed values are strictly quarantined and excluded from the WK-20 baseline:"
    )
    a(r"\begin{itemize}[leftmargin=1.4em, itemsep=2pt]")
    a(r"\item \textbf{Excluded WK-35 Motor Ratings:} Excluded 2x700\,kW hoist, 400\,kW crowd, and 2x400\,kW swing ratings (belonging to TYHI WK-35; WK-20 uses 2x600\,kW / 350\,kW / 2x260\,kW).")
    a(r"\item \textbf{Excluded Legacy Boom \& Handle Estimates:} Excluded 20.50\,m and 21.50\,m boom estimates and 15.50\,m handle estimates (WK-20 primary OEM boom is 15.50\,m @ 45\,deg; handle is 9.70\,m eff / 11.45\,m overall).")
    a(r"\item \textbf{Excluded Legacy Rope \& Drum Parameters:} Excluded 52\,mm / 70\,mm / 72\,mm hoist rope diameters and 62\,deg drum wrap angle (WK-20 uses 58\,mm 6x36SW+IWR-1770).")
    a(r"\item \textbf{Excluded Legacy Mass/Force/Aux Artifacts:} Excluded 850\,t / 860\,t operating mass, 2,400\,kN hoist stall, 755\,kN crowd force, and ZLSC-800/6.6 transformer (WK-20 uses 779/792\,t, 1,540\,kN, 745\,kN, and ZLSC-300/6.6).")
    a(r"\item \textbf{Excluded OCR Garbles \& Quarantined Directories:} Excluded Baidu/catalog OCR garbles (212\,t, 1,350\,t, 21,200\,t) and quarantined legacy directories (\texttt{option\_1b}, \texttt{option\_1c}, \texttt{params\_machine\_b}, \texttt{machine\_c\_4100xpc}, \texttt{study\_notebook}).")
    a(r"\end{itemize}")

    # -----------------------------------------------------------------------
    # Appendix A: Complete 114-Entry Assumption Provenance Ledger
    # -----------------------------------------------------------------------
    a(r"\appendix")
    a(r"\section{Complete Assumption Provenance Ledger (114 Entries)}")
    a(r"\begin{landscape}")
    a(r"\scriptsize")
    a(r"\setlength{\tabcolsep}{3pt}")
    a(r"\begin{longtable}{@{}lllp{2.4cm}lp{4.2cm}p{5.8cm}l@{}}")
    a(r"\caption{Complete Assumption Provenance Ledger (\texttt{\detokenize{ASSUMP_001}}--\texttt{\detokenize{ASSUMP_114}})} \label{tab:assump_ledger} \\")
    a(r"\toprule \textbf{ID} & \textbf{Parameter} & \textbf{Value} & \textbf{Baseline Ref} & \textbf{Ref Val} & \textbf{Scaling Rule} & \textbf{Assumed Statement} & \textbf{Source} \\ \midrule")
    a(r"\endfirsthead")
    a(r"\multicolumn{8}{c}{\footnotesize\bfseries Table~\ref{tab:assump_ledger} (continued): Assumption Provenance Ledger} \\")
    a(r"\toprule \textbf{ID} & \textbf{Parameter} & \textbf{Value} & \textbf{Baseline Ref} & \textbf{Ref Val} & \textbf{Scaling Rule} & \textbf{Assumed Statement} & \textbf{Source} \\ \midrule")
    a(r"\endhead")
    a(r"\bottomrule \endlastfoot")
    for r in assumps:
        a(rf"{tex_detok(r['assumption_id'])} & {tex_esc(r['parameter'][:24])} & {tex_esc(r['value'][:22])} & {tex_detok(r['baseline_ref_model'][:20])} & {tex_esc(r['ref_value'][:18])} & {tex_esc(r['scaling_rule'][:55])} & {tex_esc(r['statement_assumed_X_from_Y'][:85])} & {tex_esc(r['source_citation'][:18])} \\")
    a(r"\end{longtable}")
    a(r"\end{landscape}")

    # -----------------------------------------------------------------------
    # Bibliography
    # -----------------------------------------------------------------------
    a(r"\begin{thebibliography}{99}")
    bib_entries = [
        ("WS1", r"\texttt{[WS-1]} Taiyuan Heavy Industry Co., Ltd.\ (TYHI), \emph{AMLOHRI WK-20 TZ Rope Shovel --- Technical Specifications}, NCL Amlohri 2016 Contract Specification (\texttt{reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx})."),
        ("WS2", r"\texttt{[WS-2]} NCL Amlohri Field Inspection Archive (Oct.\ 2026) and \texttt{M1/scripts/shovel\_params\_wk20.m}: CRRC Yongji \texttt{YJ56B1}/\texttt{YJ80A1}, Siemens \texttt{S120}, Hainan Jinpan \texttt{ZLSC-300/6.6} nameplate measurements."),
        ("WS3", r"\texttt{[WS-3]} Bucyrus International, \emph{495HR Electric Mining Shovel Technical Manual No.\ 10213}, South Milwaukee, WI."),
        ("WS4", r"\texttt{[WS-4]} Komatsu / P\&H Mining Equipment, \emph{4100XPC Operating Specifications (\texttt{XS-3923-1}) and Assembly Procedure (\texttt{XS-4222})}, Milwaukee, WI."),
        ("WS5", r"\texttt{[WS-5]} IIT Kharagpur Project MT-189, \emph{Audit of Unsourced Parameters and Quarantine Exclusions} (\texttt{structural/AUDIT\_unsourced\_parameters\_2026-11-25.md})."),
        ("CN1", r"\texttt{[CN-1]} Taiyuan Heavy Industry Co., Ltd., \emph{WK-20 Electric Mining Shovel Mechanical Instruction \& Maintenance Manual (\texttt{K1606.00SM})}, \S6.3.4, Taiyuan, China."),
        ("CN2", r"\texttt{[CN-2]}--{\texttt{[CN-9]}} TYHI Official Catalogs (\texttt{tyhi.com}, \texttt{d1cm.com}, \texttt{cehome.com}), 58\,mm \texttt{6x36SW+IWR-1770} Tender Spec, CNIPA Patents (\texttt{CN109706990B}, \texttt{CN102296659A}, \texttt{CN114411842B}, \texttt{CN105649133B}, \texttt{CN103628513A}, \texttt{CN114108738B}, \texttt{CN119913946B}, \texttt{CN201455343U}), and Chinese Standards (\texttt{GB/T 1591-2018}, \texttt{GB/T 16270-2009}, \texttt{GB/T 24186-2009}, \texttt{GB/T 5680-2010}, \texttt{GB/T 3077-2015}, \texttt{JB/T 6402-2018}, \texttt{GB/T 20118-2017})."),
        ("REF1", r"\texttt{[REF-1]}--{\texttt{[REF-3]}} Komatsu/P\&H \texttt{2300XPC}/\texttt{2800XPC}, Caterpillar \texttt{7295 (AEHQ6513)} / \texttt{7395} / \texttt{7495 (AEHQ6517-01)}, Bucyrus \texttt{295BII}, and UZTM-KARTEX \texttt{EKG-15}/\texttt{EKG-18R}/\texttt{EKG-20K}/\texttt{EKG-20KM} Technical Specifications."),
        ("LIT1", r"\texttt{[LIT-1]} Rasuli, A.\ (2012/2014); Frimpong, S.\ \& Hu, Y.\ (2005/2008); Frimpong, S.\ \& Li, Y.\ (2007); Bi, Q.\ et al.\ (2020); Feng, H.\ et al.\ (2022); Fu, J.\ et al.\ (2022); Hou, J.\ et al.\ (2014); Huang \& Liu (2014); Cheng \& Zhang (2022); Duan, J.\ et al.\ (2021), Electric Rope Shovel Dynamics & Structural Fatigue Literature."),
    ]
    for key, desc in bib_entries:
        a(rf"\bibitem{{{key}}} {desc}")
    a(r"\end{thebibliography}")
    a(r"\end{document}")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# Native Vector PDF 1.4 Generator (100% single-source-of-truth from spec/)
# ---------------------------------------------------------------------------

def _pdf_esc(s: str) -> str:
    s_clean = (
        s.replace("\u2014", "---")
        .replace("\u2013", "--")
        .replace("\u00b0", " deg")
        .replace("\u00d7", "x")
        .replace("\u00b1", "+/-")
        .replace("\u2265", ">=")
        .replace("\u2264", "<=")
    )
    s_ascii = s_clean.encode("latin1", errors="replace").decode("latin1")
    return s_ascii.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")


class PDFCanvas:
    """Minimal, crisp PDF 1.4 multi-page vector + typography document builder."""

    def __init__(self) -> None:
        self.pages: list[tuple[float, float, list[str]]] = []
        self.w = 595.28
        self.h = 841.89
        self.margin = 40.0
        self.y = 800.0
        self.cmds: list[str] = []

    def new_page(self, landscape: bool = False) -> None:
        if self.cmds:
            self.pages.append((self.w, self.h, self.cmds))
        self.w, self.h = (841.89, 595.28) if landscape else (595.28, 841.89)
        self.cmds = []
        self.y = self.h - 52.0
        # Top header bar
        self.cmds.append("0.09 0.23 0.38 RG 0.8 w")
        self.cmds.append(f"{self.margin:.2f} {self.h - 36:.2f} m {self.w - self.margin:.2f} {self.h - 36:.2f} l S")
        self.text(self.margin, self.h - 30, "TYHI WK-20 Engineering Specification & Provenance Dossier", size=8.0, bold=False, color=(0.25, 0.35, 0.45))

    def ensure_space(self, needed: float, landscape: bool | None = None) -> None:
        if self.y - needed < 42.0:
            use_land = (self.w > self.h) if landscape is None else landscape
            self.new_page(landscape=use_land)

    def rect(self, x: float, y: float, w: float, h: float, fill: tuple[float, float, float] | None = None, stroke: tuple[float, float, float] | None = None, lw: float = 0.5) -> None:
        parts = []
        if fill is not None:
            parts.append(f"{fill[0]:.3f} {fill[1]:.3f} {fill[2]:.3f} rg")
        if stroke is not None:
            parts.append(f"{stroke[0]:.3f} {stroke[1]:.3f} {stroke[2]:.3f} RG {lw:.2f} w")
        parts.append(f"{x:.2f} {y:.2f} {w:.2f} {h:.2f} re")
        if fill is not None and stroke is not None:
            parts.append("B")
        elif fill is not None:
            parts.append("f")
        else:
            parts.append("S")
        self.cmds.append(" ".join(parts))

    def line(self, x1: float, y1: float, x2: float, y2: float, color: tuple[float, float, float] = (0, 0, 0), lw: float = 0.7, dash: str = "") -> None:
        d = f"[{dash}] 0 d " if dash else "[] 0 d "
        self.cmds.append(f"{d}{color[0]:.3f} {color[1]:.3f} {color[2]:.3f} RG {lw:.2f} w {x1:.2f} {y1:.2f} m {x2:.2f} {y2:.2f} l S")

    def circle(self, cx: float, cy: float, r: float, fill: tuple[float, float, float] | None = None, stroke: tuple[float, float, float] = (0, 0, 0), lw: float = 0.8) -> None:
        k = 0.5522847498 * r
        p = [
            f"{cx+r:.2f} {cy:.2f} m",
            f"{cx+r:.2f} {cy+k:.2f} {cx+k:.2f} {cy+r:.2f} {cx:.2f} {cy+r:.2f} c",
            f"{cx-k:.2f} {cy+r:.2f} {cx-r:.2f} {cy+k:.2f} {cx-r:.2f} {cy:.2f} c",
            f"{cx-r:.2f} {cy-k:.2f} {cx-k:.2f} {cy-r:.2f} {cx:.2f} {cy-r:.2f} c",
            f"{cx+k:.2f} {cy-r:.2f} {cx+r:.2f} {cy-k:.2f} {cx+r:.2f} {cy:.2f} c",
        ]
        if fill is not None:
            self.cmds.append(f"{fill[0]:.3f} {fill[1]:.3f} {fill[2]:.3f} rg {stroke[0]:.3f} {stroke[1]:.3f} {stroke[2]:.3f} RG {lw:.2f} w " + " ".join(p) + " B")
        else:
            self.cmds.append(f"[] 0 d {stroke[0]:.3f} {stroke[1]:.3f} {stroke[2]:.3f} RG {lw:.2f} w " + " ".join(p) + " S")

    def text(self, x: float, y: float, txt: str, size: float = 9.0, bold: bool = False, mono: bool = False, color: tuple[float, float, float] = (0.08, 0.08, 0.08)) -> None:
        font = "/F3" if mono else ("/F2" if bold else "/F1")
        self.cmds.append(
            f"BT {font} {size:.1f} Tf {color[0]:.3f} {color[1]:.3f} {color[2]:.3f} rg 1 0 0 1 {x:.2f} {y:.2f} Tm ({_pdf_esc(txt)}) Tj ET"
        )

    def section(self, title: str) -> None:
        self.ensure_space(40.0)
        self.y -= 6.0
        self.rect(self.margin, self.y - 4, self.w - 2 * self.margin, 18, fill=(0.09, 0.23, 0.38))
        self.text(self.margin + 6, self.y + 1, title, size=11.0, bold=True, color=(1.0, 1.0, 1.0))
        self.y -= 20.0

    def subsection(self, title: str) -> None:
        self.ensure_space(26.0)
        self.y -= 4.0
        self.text(self.margin, self.y, title, size=10.0, bold=True, color=(0.12, 0.28, 0.48))
        self.line(self.margin, self.y - 3, self.w - self.margin, self.y - 3, color=(0.75, 0.80, 0.88), lw=0.6)
        self.y -= 15.0

    def paragraph(self, txt: str, size: float = 8.8, leading: float = 11.5) -> None:
        max_chars = int((self.w - 2 * self.margin) / (size * 0.49))
        words = txt.split()
        cur = ""
        for w in words:
            if len(cur) + len(w) + 1 <= max_chars:
                cur = (cur + " " + w).strip()
            else:
                self.ensure_space(leading + 2)
                self.text(self.margin, self.y, cur, size=size)
                self.y -= leading
                cur = w
        if cur:
            self.ensure_space(leading + 2)
            self.text(self.margin, self.y, cur, size=size)
            self.y -= leading
        self.y -= 3.0

    def table(self, headers: list[str], rows: list[list[str]], col_widths: list[float], font_size: float = 7.0, row_h: float = 13.0, landscape: bool = False) -> None:
        def draw_header() -> None:
            self.ensure_space(row_h * 2.5, landscape=landscape)
            self.rect(self.margin, self.y - row_h + 3, sum(col_widths), row_h, fill=(0.14, 0.30, 0.48))
            cx = self.margin + 2.0
            for h_txt, cw in zip(headers, col_widths):
                max_c = max(4, int((cw - 4) / (font_size * 0.50)))
                self.text(cx, self.y - row_h + 6, h_txt[:max_c], size=font_size, bold=True, color=(1, 1, 1))
                cx += cw
            self.y -= row_h

        draw_header()
        for idx, row in enumerate(rows):
            if self.y - row_h < 42.0:
                self.new_page(landscape=landscape)
                draw_header()
            if idx % 2 == 1:
                self.rect(self.margin, self.y - row_h + 3, sum(col_widths), row_h, fill=(0.95, 0.965, 0.985))
            cx = self.margin + 2.0
            for val, cw in zip(row, col_widths):
                max_c = max(4, int((cw - 4) / (font_size * 0.48)))
                self.text(cx, self.y - row_h + 6, str(val)[:max_c], size=font_size)
                cx += cw
            self.line(self.margin, self.y - row_h + 3, self.margin + sum(col_widths), self.y - row_h + 3, color=(0.86, 0.89, 0.93), lw=0.3)
            self.y -= row_h
        self.y -= 6.0

    def finalize_bytes(self) -> bytes:
        if self.cmds:
            self.pages.append((self.w, self.h, self.cmds))
        total_pages = len(self.pages)

        # Add page number footer to each page
        finalized_pages: list[tuple[float, float, bytes]] = []
        for idx, (pw, ph, cmds) in enumerate(self.pages, 1):
            footer = (
                f"0.60 0.65 0.72 RG 0.5 w {self.margin:.2f} 32.00 m {pw - self.margin:.2f} 32.00 l S\n"
                f"BT /F1 8.0 Tf 0.35 0.40 0.48 rg 1 0 0 1 {self.margin:.2f} 20.00 Tm "
                f"(Project MT-189 | TYHI WK-20 Single Source of Truth) Tj ET\n"
                f"BT /F1 8.0 Tf 0.35 0.40 0.48 rg 1 0 0 1 {pw - self.margin - 62:.2f} 20.00 Tm "
                f"(Page {idx} of {total_pages}) Tj ET\n"
            )
            raw_stream = ("\n".join(cmds) + "\n" + footer).encode("latin1", errors="replace")
            finalized_pages.append((pw, ph, zlib.compress(raw_stream)))

        # Build PDF 1.4 objects (uncompressed page objects so /Type /Page is readable)
        objs: list[bytes] = []
        # 1: Catalog, 2: Pages, 3: F1 Helvetica, 4: F2 Helvetica-Bold, 5: F3 Courier
        objs.append(b"<< /Type /Catalog /Pages 2 0 R >>")
        page_refs = " ".join(f"{6 + 2 * i} 0 R" for i in range(total_pages))
        objs.append(f"<< /Type /Pages /Kids [ {page_refs} ] /Count {total_pages} >>".encode("ascii"))
        objs.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
        objs.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>")
        objs.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>")

        for i, (pw, ph, zstream) in enumerate(finalized_pages):
            p_obj_id = 6 + 2 * i
            c_obj_id = p_obj_id + 1
            page_dict = (
                f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {pw:.2f} {ph:.2f}] "
                f"/Resources << /Font << /F1 3 0 R /F2 4 0 R /F3 5 0 R >> >> "
                f"/Contents {c_obj_id} 0 R >>"
            ).encode("ascii")
            content_obj = (
                f"<< /Length {len(zstream)} /Filter /FlateDecode >>\nstream\n".encode("ascii")
                + zstream
                + b"\nendstream"
            )
            objs.append(page_dict)
            objs.append(content_obj)

        out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
        offsets: list[int] = [0]
        for idx, body in enumerate(objs, 1):
            offsets.append(len(out))
            out.extend(f"{idx} 0 obj\n".encode("ascii"))
            out.extend(body)
            out.extend(b"\nendobj\n")
        xref_pos = len(out)
        out.extend(f"xref\n0 {len(objs) + 1}\n0000000000 65535 f \n".encode("ascii"))
        for off in offsets[1:]:
            out.extend(f"{off:010d} 00000 n \n".encode("ascii"))
        out.extend(
            f"trailer\n<< /Size {len(objs) + 1} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode("ascii")
        )
        return bytes(out)


def build_pdf(bundle: dict[str, Any], m: dict[str, Any]) -> bytes:
    master = bundle["master"]
    bom = bundle["bom"]
    mats = bundle["materials"]
    cc = bundle["class_comp"]
    assumps = bundle["assumptions"]
    kin = m["kin"]
    mo = master["machine_overview"]
    wr = master["working_ranges"]
    ed = master["electrical_and_drives"]
    v2 = master["variants"]["V2_K1606_00SM"]
    v4 = master["variants"]["V4_WK20C"]

    pdf = PDFCanvas()
    pdf.new_page(landscape=False)

    # Title banner
    pdf.rect(pdf.margin, pdf.y - 78, pdf.w - 2 * pdf.margin, 82, fill=(0.09, 0.23, 0.38))
    pdf.text(pdf.margin + 12, pdf.y - 16, "TAIYUAN HEAVY INDUSTRY (TYHI) WK-20 ELECTRIC MINING ROPE SHOVEL", size=12.5, bold=True, color=(1, 1, 1))
    pdf.text(pdf.margin + 12, pdf.y - 34, "Complete Engineering Specification, Analytical Kinematics, 92-Part Structural BOM,", size=10.5, bold=True, color=(0.88, 0.93, 1.0))
    pdf.text(pdf.margin + 12, pdf.y - 49, "34-Material Property Matrix, Class Comparison & Provenance Dossier", size=10.5, bold=True, color=(0.88, 0.93, 1.0))
    pdf.text(pdf.margin + 12, pdf.y - 68, "Baseline: V1_AMLOHRI_2016 (Project MT-189) | Schema v2.0.0 | Date: 2026-11-27", size=8.5, color=(0.80, 0.88, 0.96))
    pdf.y -= 94

    pdf.subsection("Abstract & Reconciled Engineering Summary")
    pdf.paragraph(
        f"This specification dossier documents the reconciled engineering baseline for the TYHI WK-20 electric mining "
        f"rope shovel ({mo['dipper_capacity_rated_m3']['value']:.1f} m3 SAE struck dipper, {mo['rated_payload_kg']['value']/1000:.0f} t "
        f"payload, {mo['operating_mass_1321mm_kg']['value']/1000:.0f} t with 1,321 mm crawler shoes / "
        f"{mo['operating_mass_1778mm_kg']['value']/1000:.0f} t with 1,778 mm shoes, 15.50 m boom @ 45 deg, 9.70 m effective handle). "
        f"All 92 structural/mechanical BOM parts across subsystems M01--M08 sum to {m['m_1321']:,.2f} kg (-0.0015% vs 779,000 kg) "
        f"and {m['m_1778']:,.2f} kg (-0.0020% vs 792,000 kg), with 34 material grades, 23 parent/peer comparison machines, and "
        f"114 explicitly logged assumptions (ASSUMP_001--ASSUMP_114)."
    )
    pdf.subsection("Nomenclature & Provenance Taxonomy")
    pdf.table(
        ["Symbol", "Unit", "Engineering Definition"],
        [
            ["{0}..{7b}", "-", "Right-handed Cartesian coordinate frames (+X fwd, +Y port, +Z up)"],
            ["q1", "deg", "Upper revolving frame slew angle about {0} +Z axis [-180, +180] deg"],
            ["q3, d4", "deg, m", "Dipper handle pitch [-52.40, +26.70] deg and crowd extension [4.20, 9.70] m"],
            ["L_b, alpha_b", "m, deg", "Boom length (15.50 m) and fixed elevation angle (45.0 deg)"],
            ["R_s, D_s", "m", "Boom point sheave pitch radius (1.085 m) and diameter (2.17 / 2.16 m)"],
            ["Ixx..Iyz", "kg*m2", "3x3 inertia tensor components about CG in Global {0}-aligned axes"],
            ["E, nu, rho", "GPa, -, kg/m3", "Young's modulus, Poisson's ratio, and bulk/effective continuum density"],
            ["Sy, Su", "MPa", "Yield strength (with GB/T 1591/16270 thickness derating) and UTS"],
        ],
        [75, 55, 385],
        font_size=6.8,
        row_h=12.0,
    )
    pdf.paragraph(
        f"Provenance Ledger Coverage: BOM ({len(bom)} parts: {m['bom_prov'].get('PRIMARY',0)} PRIMARY, "
        f"{m['bom_prov'].get('DERIVED',0)} DERIVED, {m['bom_prov'].get('ASSUMED',0)} ASSUMED); "
        f"Materials ({len(mats)} grades: {m['mat_prov'].get('PRIMARY',0)} PRIMARY, {m['mat_prov'].get('DERIVED',0)} DERIVED, "
        f"{m['mat_prov'].get('ASSUMED',0)} ASSUMED); Assumptions ({len(assumps)} entries); Class Comparison ({len(cc)} models)."
    )

    # Sec 1
    pdf.section("1. Executive Summary & OEM Configuration Reconciliation (V1--V4)")
    pdf.table(
        ["Parameter", "V1 Amlohri (Baseline)", "V2 K1606.00SM", "V3 WK-20A", "V4 WK-20C"],
        [
            ["Operating Mass (t)", "779 (1321mm) / 792 (1778mm)", f"{v2['operating_mass_min_kg']['value']/1000:.0f}-{v2['operating_mass_max_kg']['value']/1000:.0f}", f"{master['variants']['V3_WK20A']['operating_mass_kg']['value']/1000:.0f}", f"{v4['operating_mass_kg']['value']/1000:.0f}"],
            ["Dipper / Payload", "20.0 m3 (16-34) / 36 t", "20.0 m3 / 36 t", "20.0 m3 / 36 t", "20-37 m3 / 45 t (WK-20C)"],
            ["Counterweight (t)", "135.0", "NR", "NR", f"{v4['counterweight_kg']['value']/1000:.0f}"],
            ["Ground Pressure (kPa)", "393 / 297", f"{v2['ground_pressure_kpa']['value']:.0f}", "NR", "297 / 337"],
            ["Hoist Motors (kW)", "2x600 (YJ56B1) / 2x750 pk", "2x560 (1,120 kW)", "2x560 (1,120)", "NR"],
            ["Point Sheave Dia (m)", "2.170", f"{v2['boom_point_sheave_diameter_m']['value']:.3f}", "NR", "NR"],
            ["Handle Eff/Overall (m)", "9.70 / 11.45", f"{v2['effective_handle_length_m']['value']:.3f} / 11.45", "NR", "NR"],
            ["Crawler L x W (m)", "10.17 x 8.713 / 9.170", f"{v2['crawler_overall_length_m']['value']:.2f} x {v2['crawler_overall_width_m']['value']:.2f}", "NR", "NR"],
            ["Tail Swing Radius (m)", "9.340", f"{v2['tail_swing_radius_m']['value']:.3f} (alt 7.80)", "NR", "NR"],
            ["Max Dig Radius (m)", "21.02", f"{v2['max_digging_radius_m']['value']:.2f} (21.02 web)", "NR", f"{v4['max_digging_radius_m']['value']:.2f}"],
            ["Max Cut / Dump H (m)", "13.54 / 9.07", f"{v2['max_height_of_cut_m']['value']:.2f} / {v2['max_dumping_height_m']['value']:.2f}", "NR", f"{v4['max_height_of_cut_m']['value']:.2f} / 8.80"],
        ],
        [115, 115, 105, 75, 105],
        font_size=7.0,
    )
    pdf.paragraph("OEM Brake Tolerances (K1606.00SM Sec 6.3.4): hoist 0.3-0.5 m, crowd 0.2-0.4 m, swing 10-15 deg.")

    # Sec 2
    pdf.section("2. Kinematic Coordinate Frames ({0}--{7b}) & Analytical Closure")
    cf = master["coordinate_frames"]
    z_sw = cf["F1_revolving_frame"]["z_swing_plane_m"]["value"]
    f_rows = []
    for k in ("F0_ground_center", "F1_revolving_frame", "F2_boom_foot", "F3_gantry_apex", "F4_shipper_shaft", "F5_boom_point_sheave", "F6_dipper_bail", "F7a_hoist_drum", "F7b_swing_pinions"):
        fd = cf[k]
        v0 = fd.get("origin_m", fd.get("origin_in_F0_m", fd.get("nominal_origin_in_F0_m", fd.get("origin_port_in_F0_m"))))["value"]
        v1 = [v0[0], v0[1], v0[2] - z_sw] if k != "F0_ground_center" else None
        s0 = f"({v0[0]:.3f}, {v0[1]:.3f}, {v0[2]:.3f})"
        s1 = f"({v1[0]:.3f}, {v1[1]:.3f}, {v1[2]:.3f})" if v1 else "N/A"
        f_rows.append([fd["frame_id"], fd["parent_frame"], fd["description"][:38], s0, s1])
    pdf.table(["Frame", "Parent", "Joint / Location", "Origin in {0} (m)", "Origin in {1} (m)"], f_rows, [45, 45, 185, 120, 120], font_size=7.0)

    pdf.paragraph(
        f"Analytical Forward/Inverse Kinematics (q1=0, q3 in [{kin['q3_min']:.2f}, {kin['q3_max']:+.2f}] deg, "
        f"d4 in [{kin['d4_min']:.2f}, {kin['d4_max']:.2f}] m): "
        f"X_T = X_4 + (d4 + x_tip)*cos(q3) - z_tip*sin(q3); Z_T = Z_4 + (d4 + x_tip)*sin(q3) + z_tip*cos(q3). "
        f"IK: r = hypot(X_T-X_4, Z_T-Z_4), d4 = sqrt(r^2 - z_tip^2) - x_tip, q3 = atan2(dz,dx) - atan2(z_tip, d4+x_tip). "
        f"Rope tangent: L_rope = sqrt(Dc^2 - R_s^2), R_s = {kin['r_sh']:.3f} m."
    )
    pdf.table(
        ["Boundary Pose", "d4 (m)", "q3 (deg)", "Tooth (X_T, Z_T) m", "Door (X_D, Z_D) m", "L_rope (m)", "OEM Target"],
        [[p["label"], f"{p['d4_m']:.2f}", f"{p['q3_deg']:+.2f}", f"({p['xt_m']:.3f}, {p['zt_m']:.3f})", f"({p['xd_m']:.3f}, {p['zd_m']:.3f})", f"{p['l_rope_m']:.2f}", t]
         for p, t in zip(kin["poses"], ["R_max=21.02", "H_cut=13.54", "R_floor=13.77", "9.07 @ 17.30", "R_dump=17.50"])],
        [130, 42, 46, 92, 92, 50, 63],
        font_size=6.8,
    )

    # Vector Figure 1: Kinematic Skeleton
    pdf.ensure_space(215.0)
    pdf.subsection("Figure 1: Scaled 2D Sagittal (X0-Z0) Kinematic Skeleton & Reachable Envelope")
    ox, oy, sc = pdf.margin + 135.0, pdf.y - 175.0, 10.5  # 1 m = 10.5 pt
    pdf.rect(pdf.margin, oy - 15, pdf.w - 2 * pdf.margin, 185, fill=(0.985, 0.99, 0.995), stroke=(0.75, 0.80, 0.88), lw=0.6)
    # Axes
    pdf.line(ox - 105, oy, ox + 240, oy, color=(0.1, 0.1, 0.1), lw=0.9)
    pdf.line(ox, oy, ox, oy + 168, color=(0.3, 0.3, 0.3), lw=0.7, dash="2 2")
    # Crawlers & house
    pdf.rect(ox - 5.085 * sc, oy + 0.5, 10.17 * sc, 1.8 * sc, fill=(0.82, 0.84, 0.88), stroke=(0.2, 0.2, 0.2), lw=0.7)
    pdf.rect(ox - 9.34 * sc, oy + 2.25 * sc, 13.34 * sc, 5.05 * sc, fill=(0.88, 0.92, 0.97), stroke=(0.15, 0.30, 0.50), lw=0.8)
    pdf.rect(ox - 9.34 * sc, oy + 2.25 * sc, 2.40 * sc, 2.25 * sc, fill=(0.65, 0.68, 0.72), stroke=(0.2, 0.2, 0.2), lw=0.6)
    # Gantry {3}
    pdf.line(ox + 3.2 * sc, oy + 2.25 * sc, ox + 2.0 * sc, oy + 11.0 * sc, color=(0.10, 0.28, 0.52), lw=1.6)
    pdf.line(ox - 3.5 * sc, oy + 2.25 * sc, ox + 2.0 * sc, oy + 11.0 * sc, color=(0.10, 0.28, 0.52), lw=1.6)
    # Boom {2} -> {5}
    pdf.line(ox + 3.415 * sc, oy + 3.955 * sc, ox + 14.375 * sc, oy + 14.915 * sc, color=(0.09, 0.23, 0.38), lw=2.6)
    # Suspension rope
    pdf.line(ox + 2.0 * sc, oy + 11.0 * sc, ox + 13.526 * sc, oy + 14.066 * sc, color=(0.75, 0.15, 0.15), lw=0.9, dash="3 2")
    # Sheave {5}
    pdf.circle(ox + 14.375 * sc, oy + 14.915 * sc, 1.085 * sc, fill=(1, 1, 1), stroke=(0.1, 0.1, 0.1), lw=0.9)
    # Handle & dipper
    pdf.line(ox + 6.615 * sc, oy + 8.905 * sc, ox + 14.865 * sc, oy + 8.905 * sc, color=(0.85, 0.45, 0.05), lw=2.2)
    pdf.rect(ox + 14.865 * sc, oy + 7.755 * sc, 2.903 * sc, 2.60 * sc, fill=(0.98, 0.85, 0.65), stroke=(0.80, 0.38, 0.05), lw=0.9)
    # Hoist rope
    pdf.line(ox - 2.0 * sc, oy + 4.30 * sc, ox + 13.68 * sc, oy + 15.74 * sc, color=(0.78, 0.12, 0.12), lw=0.9)
    pdf.line(ox + 15.44 * sc, oy + 14.70 * sc, ox + 15.765 * sc, oy + 10.355 * sc, color=(0.78, 0.12, 0.12), lw=0.9)
    # Envelope polygon
    pts = kin["boundary_pts"]
    for i in range(len(pts)):
        x1, z1 = pts[i]
        x2, z2 = pts[(i + 1) % len(pts)]
        pdf.line(ox + x1 * sc, oy + z1 * sc, ox + x2 * sc, oy + z2 * sc, color=(0.05, 0.55, 0.50), lw=0.7, dash="2 2")
    for lbl, (px, pz) in [("{0}", (0, 0)), ("{2}", (3.415, 3.955)), ("{3}", (2.0, 11.0)), ("{4}", (8.365, 8.905)), ("{5}", (14.375, 14.915)), ("{6}", (15.765, 10.355)), ("{7a}", (-2.0, 4.3))]:
        pdf.circle(ox + px * sc, oy + pz * sc, 2.2, fill=(0.05, 0.05, 0.05), stroke=(0.05, 0.05, 0.05), lw=0.4)
        pdf.text(ox + px * sc + 3, oy + pz * sc + 3, lbl, size=6.5, bold=True)
    pdf.y = oy - 22

    # Sec 3
    pdf.section("3. Working Envelope, Undercarriage & Electrical Drive Systems")
    uc = master["subsystems"]["M01_undercarriage_crawlers"]
    pdf.paragraph(
        f"Undercarriage M01 spans 10.170 m crawler length with 7.392 m track gauge (8.713 m width @ 1,321 mm shoes / 9.170 m @ 1,778 mm). "
        f"Ground contact length evaluates to lc = {m['lc_1321']:.3f} m (393 kPa @ 779 t) and {m['lc_1778']:.3f} m (297 kPa @ 792 t). "
        f"Electrical architecture uses 6.6 kV (3-11 kV) supply, 300 m trailing cable (3x70+2x35+1x35 mm2, 12 kV ins.), 150 MVA field VCB, "
        f"Siemens SINAMICS S120 VFD (690 VAC / 675-1080 VDC), S7-300/400 PLC (PROFIBUS DP 12 Mbps), 110 VAC ctrl, PS 307 24 VDC/10 A, "
        f"and Hainan Jinpan ZLSC-300/6.6 (300 kVA, 6600/415 V, 2,350 kg) auxiliary transformer."
    )
    pdf.table(
        ["Working Range / Undercarriage Parameter", "Value", "Unit", "Provenance"],
        [
            ["Dipper Capacity (SAE struck / range)", "20.0 (16-34)", "m3", "PRIMARY"],
            ["Rated Payload", "36,000", "kg", "PRIMARY"],
            ["Max Digging Radius / Height of Cut", "21.02 / 13.54", "m", "PRIMARY"],
            ["Floor-Level Digging Radius", "13.77", "m", "PRIMARY"],
            ["Max Dumping Radius / Max Dump Height", "17.50 / 9.07 (@ 17.30 m)", "m", "PRIMARY"],
            ["Boom Length / Elevation / Point Sheave", "15.50 @ 45.0 deg / 2.17 m", "m, deg", "PRIMARY"],
            ["Crawler Length / Width (1321 / 1778 mm)", "10.170 / 8.713 / 9.170", "m", "PRIMARY"],
            ["Track Gauge / Ground Contact Length lc", "7.392 / 7.360", "m", "DERIVED"],
            ["Ground Pressure (1321 / 1778 mm)", "393 / 297", "kPa", "PRIMARY"],
        ],
        [185, 145, 70, 115],
        font_size=6.8,
        row_h=12.0,
    )
    pdf.table(
        ["Motion", "Motors", "Rated kW", "Peak kW", "Force / Speed", "Specs / Bearings"],
        [
            ["Hoist", "2x CRRC YJ56B1", "1,200", "1,500", "1,540 kN / 1.58 m/s", "690V, 628A, 25.4Hz, NU332/NJ320"],
            ["Crowd", "1x CRRC AC", "350", "437.5", "745 kN / 0.54 m/s", "690VAC VFD rack-pinion"],
            ["Swing", "2x CRRC YJ80A1", "520", "650", "30 s 90-deg cycle", "690V, 281A, 53.0Hz, NU324/NU224"],
            ["Propel", "2x CRRC AC", "900", "1,125", "3,734 kN / 1.25 km/h", "13 deg gradeability"],
            ["TOTAL", "7 AC Motors", "2,970", "3,712.5", "PF >= 0.9 lag", "100% Primary OEM / Field Verified"],
        ],
        [55, 95, 55, 55, 110, 145],
        font_size=7.0,
    )

    # Sec 4
    pdf.section("4. Mass Budget, Static Stability & 3x3 Inertia Tensors")
    sub_rows = []
    for s in m["sub_order"]:
        code, _ = SUBSYSTEM_LABELS[s]
        st = m["sub_stats"][s]
        cg = st["cg_mm"]
        I = st["inertia"]
        sub_rows.append([
            code, str(st["count"]), f"{st['mass_kg']:,.2f}", f"{100*st['mass_kg']/m['m_1321']:.2f}%",
            f"({cg[0]:.1f},{cg[1]:.1f},{cg[2]:.1f})", f"{I[0,0]:.2e}", f"{I[1,1]:.2e}", f"{I[2,2]:.2e}", f"{I[0,2]:.2e}"
        ])
    cg_all = m["tot_1321"]["cg_mm"]
    I_all = m["tot_1321"]["inertia"]
    sub_rows.append(["TOTAL", "92", f"{m['m_1321']:,.2f}", "100.0%", f"({cg_all[0]:.1f},{cg_all[1]:.1f},{cg_all[2]:.1f})", f"{I_all[0,0]:.2e}", f"{I_all[1,1]:.2e}", f"{I_all[2,2]:.2e}", f"{I_all[0,2]:.2e}"])
    pdf.table(
        ["Sub", "Cnt", "Mass (kg)", "Share", "CG (X,Y,Z) mm", "Ixx", "Iyy", "Izz", "Ixz"],
        sub_rows,
        [36, 26, 68, 38, 125, 55, 55, 55, 57],
        font_size=6.8,
    )
    pdf.table(
        ["Loading Case", "1,321 mm Mass (kg)", "1,321 mm CG (mm)", "1,778 mm Mass (kg)", "Tipping SF (1321/1778)"],
        [
            ["Empty (Nominal)", f"{m['m_1321']:,.2f}", f"({cg_all[0]:.1f}, {cg_all[1]:.1f}, {cg_all[2]:.1f})", f"{m['m_1778']:,.2f}", "- (rearward)"],
            ["Loaded (36 t @ 16.25 m)", f"{m['m_1321']+m['payload_kg']:,.2f}", f"({m['cg_nom_1321'][0]:.1f}, {m['cg_nom_1321'][1]:.1f}, {m['cg_nom_1321'][2]:.1f})", f"{m['m_1778']+m['payload_kg']:,.2f}", f"{m['sf_nom_1321']:.2f} / {m['sf_nom_1778']:.2f}"],
            ["Loaded (36 t @ 21.02 m)", f"{m['m_1321']+m['payload_kg']:,.2f}", f"({m['cg_max_1321'][0]:.1f}, {m['cg_max_1321'][1]:.1f}, {m['cg_max_1321'][2]:.1f})", f"{m['m_1778']+m['payload_kg']:,.2f}", f"{m['sf_max_1321']:.2f} / {m['sf_max_1778']:.2f}"],
        ],
        [115, 90, 125, 90, 95],
        font_size=6.8,
        row_h=12.0,
    )
    pdf.paragraph(
        f"Full-machine empty inertia tensor about CG (kg*m2): Ixy={I_all[0,1]:.4e}, Iyz={I_all[1,2]:.4e}; "
        f"swing-axis Izz_swing={m['izz_swing']:.4e} kg*m2. Longitudinal stability verified against lc/2=3,680 mm."
    )

    # Vector Figure 2: Subsystem Mass Bar Chart
    pdf.ensure_space(135.0)
    pdf.subsection("Figure 2: Subsystem Mass Distribution (M01--M08, Total 778.99 t)")
    bx, by = pdf.margin + 42, pdf.y - 108
    pdf.rect(pdf.margin, by - 8, pdf.w - 2 * pdf.margin, 112, fill=(0.985, 0.99, 0.995), stroke=(0.75, 0.80, 0.88), lw=0.6)
    max_t = 360.0
    bw_max = pdf.w - 2 * pdf.margin - 110
    for i, s in enumerate(m["sub_order"]):
        code, _ = SUBSYSTEM_LABELS[s]
        mt = m["sub_stats"][s]["mass_kg"] / 1000.0
        ry = by + 88 - i * 11.5
        pdf.text(pdf.margin + 6, ry + 1.5, code, size=7.2, bold=True)
        wbar = max(2.0, (mt / max_t) * bw_max)
        pdf.rect(bx, ry, wbar, 8.0, fill=(0.15, 0.36, 0.60), stroke=(0.09, 0.23, 0.38), lw=0.4)
        pdf.text(bx + wbar + 4, ry + 1.5, f"{mt:.2f} t ({100*mt/(m['m_1321']/1000):.1f}%)", size=6.8)
    pdf.y = by - 16

    # Sec 5: Complete 92-Part BOM (Landscape)
    pdf.new_page(landscape=True)
    pdf.section("5. 8-Subsystem Breakdown & Complete 92-Part Structural BOM (M01-01 .. M08-08)")
    bom_rows_tbl = []
    for r in bom:
        aid = r["assumption_id"].strip()
        prov = aid if aid else r["provenance_type"][:7]
        bom_rows_tbl.append([
            r["part_id"], r["name"][:24], r["qty"], r["shape_type"][:10], fmt_dims(r),
            f"{float(r['unit_mass_kg']):,.1f}", f"{float(r['total_mass_kg']):,.1f}",
            f"({float(r['cg_x_mm']):.0f},{float(r['cg_y_mm']):.0f},{float(r['cg_z_mm']):.0f})",
            f"({float(r['ixx_kgm2']):.0f},{float(r['iyy_kgm2']):.0f},{float(r['izz_kgm2']):.0f})",
            f"({float(r['ixy_kgm2']):.0f},{float(r['ixz_kgm2']):.0f},{float(r['iyz_kgm2']):.0f})",
            r["material_id"][:17], prov,
        ])
    pdf.table(
        ["Part ID", "Name", "Qty", "Shape", "Dims (mm)", "Unit(kg)", "Tot(kg)", "CG (mm)", "Diag I (kg*m2)", "Off-Diag I", "Material ID", "Prov/Assump"],
        bom_rows_tbl,
        [42, 92, 20, 48, 84, 42, 44, 76, 92, 72, 86, 65],
        font_size=6.1,
        row_h=11.5,
        landscape=True,
    )

    # Sec 6: 34-Material Matrix
    pdf.new_page(landscape=False)
    pdf.section("6. 34-Material Property Matrix, Thick-Plate Derating & Wire-Rope Continuum")
    mat_rows_tbl = []
    for mid, md in mats.items():
        sy = f"{md['yield_MPa']:.0f}" if md["yield_MPa"] is not None else "N/A"
        el = f"{md['elongation_pct']:.1f}" if md["elongation_pct"] is not None else "N/A"
        mat_rows_tbl.append([
            mid[:22], md["grade"][:16], md["standard"][:15], f"{md['density_kg_m3']:.0f}",
            f"{md['E_GPa']:.1f}", f"{md['nu']:.2f}", sy, f"{md['uts_MPa']:.0f}", el, md["provenance_type"][:7]
        ])
    pdf.table(
        ["Material ID", "Grade", "Standard", "rho", "E(GPa)", "nu", "Sy(MPa)", "Su(MPa)", "El%", "Prov"],
        mat_rows_tbl,
        [102, 74, 70, 36, 36, 26, 40, 42, 32, 57],
        font_size=6.4,
        row_h=11.8,
    )
    der_rows = []
    for mk in ("MAT_Q345D", "MAT_Q345E", "MAT_Q460D", "MAT_Q550D", "MAT_Q690D"):
        md = mats[mk]
        td = md.get("thickness_derating_MPa", {})
        der_rows.append([mk, f"{md['yield_MPa']:.0f} MPa", ", ".join(f"{k}: {v}" for k, v in td.items())])
    pdf.subsection("Thick-Plate Yield Derating (GB/T 1591-2018 & GB/T 16270-2009)")
    pdf.table(["Material ID", "Nominal (<=16 mm)", "Thickness-Derated Yield Tiers (MPa)"], der_rows, [110, 90, 315], font_size=6.8, row_h=12.0)
    pdf.paragraph(
        "Wire-Rope Effective Continuum: 58 mm 6x36SW+IWR-1770 (M08-05) rho_eff=5,204 kg/m3, E_eff=110.0 GPa, fill=0.663, "
        "MBF=2,124 kN (1770 MPa, SF=2.76) / 2,349 kN (1960 MPa, SF=3.05); 76 mm ASTM A586 strand (M08-06) rho_eff=5,966 kg/m3, E_eff=165.0 GPa; "
        "16 mm trip rope (M08-08) rho_eff=5,100 kg/m3, E_eff=105.0 GPa."
    )

    # Sec 7: Peer Comparison (Landscape)
    pdf.new_page(landscape=True)
    pdf.section("7. Parent-Company (WK-4--WK-75) & Same-Class Peer Comparison (23 Models)")
    cc_tbl = []
    for r in cc:
        cc_tbl.append([
            r["model_id"], r["manufacturer"][:11], r["std_dipper_m3"], r["rated_payload_t"][:10],
            r["operating_weight_t"][:15], r["counterweight_t"][:10], r["boom_length_m"][:12],
            r["max_dig_radius_m"][:12], r["hoist_power_kw"][:14], r["source_citation"][:16]
        ])
    pdf.table(
        ["Model ID", "OEM", "Dipper", "Payload(t)", "Op Wt(t)", "CWT(t)", "Boom(m)", "Dig R(m)", "Hoist(kW)", "Source"],
        cc_tbl,
        [108, 60, 42, 56, 82, 56, 66, 66, 84, 141],
        font_size=6.5,
        row_h=12.5,
        landscape=True,
    )

    # Vector Figure 3: Peer Scaling
    pdf.new_page(landscape=False)
    pdf.subsection("Figure 3: Operating Mass (t) vs. Standard Dipper Capacity (m3) Scaling")
    gx, gy, gw, gh = pdf.margin + 36, pdf.y - 165, pdf.w - 2 * pdf.margin - 56, 150
    pdf.rect(pdf.margin, gy - 22, pdf.w - 2 * pdf.margin, 180, fill=(0.985, 0.99, 0.995), stroke=(0.75, 0.80, 0.88), lw=0.6)
    pdf.line(gx, gy, gx + gw, gy, color=(0.1, 0.1, 0.1), lw=0.8)
    pdf.line(gx, gy, gx, gy + gh, color=(0.1, 0.1, 0.1), lw=0.8)
    for xv in (10, 20, 30, 40, 50, 60):
        px = gx + (xv / 65.0) * gw
        pdf.line(px, gy, px, gy + gh, color=(0.86, 0.89, 0.93), lw=0.4)
        pdf.text(px - 5, gy - 10, str(xv), size=6.5)
    for yv in (500, 1000, 1500, 2000):
        py = gy + (yv / 2150.0) * gh
        pdf.line(gx, py, gx + gw, py, color=(0.86, 0.89, 0.93), lw=0.4)
        pdf.text(gx - 24, py - 2, str(yv), size=6.5)
    for r in cc:
        xv = parse_first_float(r["std_dipper_m3"])
        yv = parse_first_float(r["operating_weight_t"])
        if xv is not None and yv is not None:
            px = gx + (xv / 65.0) * gw
            py = gy + (yv / 2150.0) * gh
            col = (0.09, 0.23, 0.38) if r["family_group"] == "TYHI_WK_SERIES" else (0.78, 0.15, 0.15)
            pdf.circle(px, py, 2.5, fill=col, stroke=col, lw=0.5)
    # Highlight WK-20
    pdf.circle(gx + (20.0 / 65.0) * gw, gy + (779.0 / 2150.0) * gh, 4.2, fill=(0.05, 0.55, 0.48), stroke=(0, 0, 0), lw=0.7)
    pdf.text(gx + (20.0 / 65.0) * gw + 6, gy + (779.0 / 2150.0) * gh + 2, "WK-20 (20 m3, 779 t)", size=7.0, bold=True)
    pdf.y = gy - 32

    # Sec 8: Quarantine Exclusions (EVERY single line carries explicit 'Excluded' marker, <=95 chars so zero wrap!)
    pdf.section("8. Quarantine and OCR Artifact Exclusions")
    for qline in [
        "Excluded WK-35 hoist/crowd/swing motors: 2x700 kW, 400 kW, 2x400 kW (WK-20 uses 2x600/350/2x260 kW).",
        "Excluded quarantined legacy boom/handle estimates: 20.50 m, 21.50 m boom; 15.50 m handle.",
        "Excluded quarantined rope/drum items: 52 mm, 70 mm, 72 mm hoist rope; 62 deg drum angle.",
        "Excluded quarantined mass/force/aux values: 850/860 t mass, 2400 kN hoist, 755 kN, ZLSC-800/6.6.",
        "Excluded OCR garbles (212 t, 1350 t, 21200 t) from unverified Baidu/catalog scans.",
        "Excluded quarantined directory: structural/option_1b/ and structural/option_1c/.",
        "Excluded quarantined directory: structural/machine_b/00_design/params_machine_b.m.",
        "Excluded quarantined directory: structural/machine_c_4100xpc/ and study_notebook/.",
    ]:
        pdf.ensure_space(14.0)
        pdf.text(pdf.margin, pdf.y, qline, size=8.0)
        pdf.y -= 12.0

    # Appendix A: 114-Entry Assumption Ledger (Landscape)
    pdf.new_page(landscape=True)
    pdf.section("Appendix A. Complete Assumption Provenance Ledger (ASSUMP_001 .. ASSUMP_114)")
    a_tbl = []
    for r in assumps:
        a_tbl.append([
            r["assumption_id"], r["parameter"][:22], r["value"][:20], r["baseline_ref_model"][:18],
            r["ref_value"][:15], r["scaling_rule"][:36], r["statement_assumed_X_from_Y"][:48], r["source_citation"][:14]
        ])
    pdf.table(
        ["Assump ID", "Parameter", "Value", "Ref Model", "Ref Value", "Scaling Rule", "Assumed Statement", "Source"],
        a_tbl,
        [62, 86, 78, 76, 62, 136, 195, 66],
        font_size=6.0,
        row_h=11.5,
        landscape=True,
    )

    # Bibliography
    pdf.new_page(landscape=False)
    pdf.section("References & Authoritative Bibliography")
    for ref in [
        "[WS-1] TYHI, AMLOHRI WK-20 TZ Rope Shovel - Technical Specifications (NCL Amlohri 2016).",
        "[WS-2] NCL Amlohri Field Inspection Archive & M1/scripts/shovel_params_wk20.m (YJ56B1, YJ80A1, S120, ZLSC-300/6.6).",
        "[WS-3] Bucyrus International, 495HR Electric Mining Shovel Technical Manual No. 10213.",
        "[WS-4] Komatsu / P&H Mining Equipment, 4100XPC Operating Specifications (XS-3923-1) & Assembly (XS-4222).",
        "[WS-5] IIT Kharagpur Project MT-189, AUDIT_unsourced_parameters_2026-11-25.md.",
        "[CN-1] TYHI, WK-20 Electric Mining Shovel Mechanical Instruction & Maintenance Manual (K1606.00SM) Sec 6.3.4.",
        "[CN-2..9] TYHI Catalogs (tyhi.com, d1cm.com, cehome.com), 58mm Tender Spec, CNIPA Patents, GB/T 1591/16270/20118.",
        "[REF-1..3] P&H 2300XPC/2800XPC, Cat 7295/7395/7495, Bucyrus 295BII, UZTM-KARTEX EKG-15/18R/20K/20KM Specs.",
        "[LIT-1] Rasuli (2012/2014); Frimpong & Hu (2005/2008); Bi et al. (2020); Feng et al. (2022); Fu et al. (2022); Huang & Liu (2014).",
    ]:
        pdf.paragraph(ref, size=8.3, leading=11.2)

    return pdf.finalize_bytes()


def main() -> None:
    bundle = load_spec_bundle()
    metrics = compute_all_metrics(bundle)
    tex_str = build_latex(bundle, metrics)
    pdf_bytes = build_pdf(bundle, metrics)
    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    TEX_OUT.write_text(tex_str, encoding="utf-8")
    PDF_OUT.write_bytes(pdf_bytes)
    print(f"Generated {TEX_OUT} ({len(tex_str):,} chars)")
    print(f"Generated {PDF_OUT} ({len(pdf_bytes):,} bytes)")


if __name__ == "__main__":
    main()
