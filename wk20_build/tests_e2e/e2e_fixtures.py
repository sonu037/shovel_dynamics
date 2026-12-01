"""
Ephemeral synthetic v2.0 WK-20 artifact tree, parser/solver unit checks,
and 5 negative-mutation builders ONLY used when running `run_e2e.py --self-test`
inside an isolated tempfile.TemporaryDirectory(). Never touches production wk20_build outputs.
"""
from __future__ import annotations

import csv
import json
import math
import shutil
import subprocess
import tempfile
import zlib
from pathlib import Path
from typing import Any
from xml.sax.saxutils import escape as xml_escape

import build123d as bd
import ezdxf
import numpy as np
import pygltflib
from PIL import Image, ImageDraw

from e2e_common import (
    ALL_34_MATS,
    ASSUMP_REQUIRED_COLS,
    BOM_REQUIRED_COLS,
    CANONICAL_92_PART_IDS,
    CANONICAL_SUBSYSTEM_COUNTS,
    SUBSYSTEM_CANONICAL,
    _require_ffmpeg,
    assert_no_nan_or_none,
    compute_kinematic_envelope,
    compute_mass_cg_pressure,
    inspect_dxf,
    inspect_glb,
    inspect_pdf,
    inspect_sldmat,
    inspect_step,
    scan_quarantine_violations,
    unwrap_val,
)


def _build_valid_pdf(pdf_path: Path, pages_text: list[list[str]], width: int = 1190, height: int = 842) -> None:
    """Create a minimal standards-compliant PDF 1.4 with FlateDecode streams and BT/ET text."""
    objects: list[bytes] = []
    num_pages = len(pages_text)
    page_obj_ids = [4 + 2 * i for i in range(num_pages)]
    kids_str = " ".join(f"{pid} 0 R" for pid in page_obj_ids)

    objects.append(b"<< /Type /Catalog /Pages 2 0 R >>")
    objects.append(f"<< /Type /Pages /Kids [{kids_str}] /Count {num_pages} >>".encode("ascii"))
    objects.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")

    for i, lines in enumerate(pages_text):
        page_id = 4 + 2 * i
        stream_id = page_id + 1
        ops = [
            "0.1 w 40 40 1110 762 re S",
            "50 70 1090 722 re S",
            "BT /F1 14 Tf",
        ]
        y = height - 80
        for ln in lines:
            safe = ln.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
            ops.append(f"1 0 0 1 60 {y} Tm ({safe}) Tj")
            y -= 20
        ops.append("ET")
        stream_bytes = "\n".join(ops).encode("latin1", errors="replace")
        comp = zlib.compress(stream_bytes)

        objects.append(
            f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 {width} {height}] "
            f"/Resources << /Font << /F1 3 0 R >> >> /Contents {stream_id} 0 R >>".encode("ascii")
        )
        objects.append(
            f"<< /Length {len(comp)} /Filter /FlateDecode >>\nstream\n".encode("ascii")
            + comp
            + b"\nendstream"
        )

    out = bytearray(b"%PDF-1.4\n%\xe2\xe3\xcf\xd3\n")
    offsets: list[int] = [0]
    for idx, obj in enumerate(objects, start=1):
        offsets.append(len(out))
        out.extend(f"{idx} 0 obj\n".encode("ascii"))
        out.extend(obj)
        out.extend(b"\nendobj\n")

    xref_pos = len(out)
    out.extend(f"xref\n0 {len(objects) + 1}\n".encode("ascii"))
    out.extend(b"0000000000 65535 f \n")
    for off in offsets[1:]:
        out.extend(f"{off:010d} 00000 n \n".encode("ascii"))
    out.extend(
        f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode("ascii")
    )
    pdf_path.write_bytes(bytes(out))


def _build_pdf20_with_objstm(pdf_path: Path) -> None:
    """Synthesize a PDF 2.0 containing compressed /ObjStm with /Type /Page objects for unit verification."""
    objstm_body = b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>"
    comp_objstm = zlib.compress(objstm_body)
    content = zlib.compress(b"BT /F1 12 Tf 72 720 Td (WK-20 ObjStm Page) Tj ET")
    out = (
        b"%PDF-2.0\n"
        b"1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n"
        b"2 0 obj\n<< /Type /Pages /Count 2 /Kids [3 0 R 4 0 R] >>\nendobj\n"
        b"5 0 obj\n<< /Type /ObjStm /N 2 /First 0 /Filter /FlateDecode /Length "
        + str(len(comp_objstm)).encode("ascii")
        + b" >>\nstream\n"
        + comp_objstm
        + b"\nendstream\nendobj\n"
        b"6 0 obj\n<< /Filter /FlateDecode /Length "
        + str(len(content)).encode("ascii")
        + b" >>\nstream\n"
        + content
        + b"\nendstream\nendobj\n"
        b"%%EOF\n"
    )
    pdf_path.write_bytes(out)


def _build_92node_glb(glb_path: Path, part_boxes: list[tuple[str, tuple[float, float, float], tuple[float, float, float]]]) -> None:
    """Create a valid binary GLB with 92 named nodes using node translation transforms."""
    blob = bytearray()
    buffer_views = []
    accessors = []
    meshes = []
    nodes = []

    for i, (pid, bmin, bmax) in enumerate(part_boxes):
        # Store local centered box vertices and apply centroid via node.translation
        cx = 0.5 * (bmin[0] + bmax[0])
        cy = 0.5 * (bmin[1] + bmax[1])
        cz = 0.5 * (bmin[2] + bmax[2])
        hx = max(1.0, 0.5 * (bmax[0] - bmin[0]))
        hy = max(1.0, 0.5 * (bmax[1] - bmin[1]))
        hz = max(1.0, 0.5 * (bmax[2] - bmin[2]))
        pts = np.array([
            [-hx, -hy, -hz],
            [hx, -hy, -hz],
            [hx, hy, hz],
            [-hx, hy, hz],
        ], dtype=np.float32)
        raw = pts.tobytes()
        offset = len(blob)
        blob.extend(raw)
        bv_idx = len(buffer_views)
        buffer_views.append(pygltflib.BufferView(buffer=0, byteOffset=offset, byteLength=len(raw), target=pygltflib.ARRAY_BUFFER))
        acc_idx = len(accessors)
        accessors.append(pygltflib.Accessor(
            bufferView=bv_idx, componentType=pygltflib.FLOAT, count=4,
            type=pygltflib.VEC3, min=[-hx, -hy, -hz], max=[hx, hy, hz],
        ))
        meshes.append(pygltflib.Mesh(name=f"{pid}_mesh", primitives=[
            pygltflib.Primitive(attributes=pygltflib.Attributes(POSITION=acc_idx), mode=pygltflib.TRIANGLES)
        ]))
        nodes.append(pygltflib.Node(name=pid, mesh=i, translation=[float(cx), float(cy), float(cz)]))

    gltf = pygltflib.GLTF2(
        scene=0,
        scenes=[pygltflib.Scene(nodes=list(range(len(nodes))))],
        nodes=nodes,
        meshes=meshes,
        accessors=accessors,
        bufferViews=buffer_views,
        buffers=[pygltflib.Buffer(byteLength=len(blob))],
    )
    gltf.set_binary_blob(bytes(blob))
    gltf.save_binary(str(glb_path))


def _leaf(val: Any, unit: str, ptype: str = "PRIMARY", detail: str = "Amlohri OEM spec", aid: str | None = None) -> dict[str, Any]:
    return {
        "value": val,
        "unit": unit,
        "provenance_type": ptype,
        "provenance_detail": detail,
        "assumption_id": aid,
    }


def _build_34_materials() -> dict[str, dict[str, Any]]:
    specs: list[tuple[str, str, str, str, float, float, float, float | None, float, float | None, str, str, str, str, str | None]] = [
        ("MAT_Q345B", "Q345B", "GB/T 1591-2018", "HSLA Structural Steel", 7850.0, 206.0, 0.30, 345.0, 510.0, 21.0, "150 HBW", "34 J @ +20C", "TYHI_Q345B", "PRIMARY", None),
        ("MAT_Q345D", "Q345D", "GB/T 1591-2018", "HSLA Structural Steel", 7850.0, 206.0, 0.30, 345.0, 510.0, 22.0, "150 HBW", "34 J @ -20C", "TYHI_Q345D", "PRIMARY", None),
        ("MAT_Q345E", "Q345E", "GB/T 1591-2018", "Low-Temp HSLA Steel", 7850.0, 206.0, 0.30, 345.0, 510.0, 22.0, "150 HBW", "27 J @ -40C", "TYHI_Q345E", "PRIMARY", None),
        ("MAT_Q460D", "Q460D", "GB/T 16270-2009", "High-Strength Steel", 7850.0, 206.0, 0.30, 460.0, 610.0, 17.0, "190 HBW", "47 J @ -20C", "TYHI_Q460D", "PRIMARY", None),
        ("MAT_Q550D", "Q550D", "GB/T 16270-2009", "Q&T Structural Steel", 7850.0, 206.0, 0.30, 550.0, 700.0, 16.0, "220 HBW", "47 J @ -20C", "TYHI_Q550D", "PRIMARY", None),
        ("MAT_Q690D", "Q690D", "GB/T 16270-2009", "Ultra-High-Strength Steel", 7850.0, 206.0, 0.30, 690.0, 820.0, 14.0, "260 HBW", "47 J @ -20C", "TYHI_Q690D", "PRIMARY", None),
        ("MAT_NM400", "NM400", "GB/T 24186-2009", "Abrasion Steel Plate", 7850.0, 205.0, 0.30, 1000.0, 1250.0, 10.0, "400 HBW", "24 J @ -20C", "TYHI_NM400", "PRIMARY", None),
        ("MAT_NM450", "NM450", "GB/T 24186-2009", "High-Hardness Wear Plate", 7850.0, 205.0, 0.30, 1100.0, 1350.0, 7.0, "450 HBW", "24 J @ -20C", "TYHI_NM450", "PRIMARY", None),
        ("MAT_ZGMN13", "ZGMn13", "GB/T 5680-2010", "Austenitic Mn Cast Steel", 7880.0, 190.0, 0.30, 350.0, 650.0, 35.0, "200 HBW", "120 J @ +20C", "TYHI_ZGMn13", "PRIMARY", None),
        ("MAT_ZGMN13CR2", "ZGMn13Cr2", "GB/T 5680-2010", "Cr-Mn Cast Steel", 7880.0, 190.0, 0.30, 410.0, 735.0, 30.0, "210 HBW", "100 J @ +20C", "TYHI_ZGMn13Cr2", "PRIMARY", None),
        ("MAT_42CRMO", "42CrMo", "GB/T 3077-2015", "Q&T Alloy Steel", 7850.0, 210.0, 0.29, 930.0, 1080.0, 12.0, "32 HRC", "63 J @ +20C", "TYHI_42CrMo", "PRIMARY", None),
        ("MAT_40CR", "40Cr", "GB/T 3077-2015", "Alloy Structural Steel", 7850.0, 208.0, 0.30, 785.0, 980.0, 9.0, "30 HRC", "47 J @ +20C", "TYHI_40Cr", "PRIMARY", None),
        ("MAT_20CRMNTI", "20CrMnTi", "GB/T 3077-2015", "Carburizing Steel", 7800.0, 206.0, 0.30, 785.0, 1080.0, 10.0, "60 HRC", "55 J @ +20C", "TYHI_20CrMnTi", "PRIMARY", None),
        ("MAT_ZG35CRMO", "ZG35CrMo", "JB/T 6402-2018", "Low-Alloy Cast Steel", 7850.0, 205.0, 0.30, 510.0, 735.0, 12.0, "240 HBW", "35 J @ +20C", "TYHI_ZG35CrMo", "PRIMARY", None),
        ("MAT_ZG30CRNIMO", "ZG30CrNiMo", "JB/T 6402-2018", "Ni-Cr-Mo Cast Steel", 7850.0, 205.0, 0.30, 650.0, 850.0, 12.0, "270 HBW", "40 J @ -20C", "TYHI_ZG30CrNiMo", "PRIMARY", None),
        ("MAT_ZG35SIMN", "ZG35SiMn", "JB/T 6402-2018", "Si-Mn Cast Steel", 7850.0, 205.0, 0.30, 415.0, 650.0, 12.0, "230 HBW", "27 J @ +20C", "TYHI_ZG35SiMn", "PRIMARY", None),
        ("MAT_ZG40MN2", "ZG40Mn2", "JB/T 6402-2018", "Mn Cast Steel", 7850.0, 205.0, 0.30, 375.0, 650.0, 10.0, "190 HBW", "24 J @ +20C", "TYHI_ZG40Mn2", "PRIMARY", None),
        ("MAT_ZCUSN10P1", "ZCuSn10P1", "GB/T 1176-2013", "Cast Tin Bronze", 8900.0, 110.0, 0.34, 150.0, 290.0, 6.0, "90 HBW", "N/A", "TYHI_ZCuSn10P1", "PRIMARY", None),
        ("MAT_ZCUAL10FE3", "ZCuAl10Fe3", "GB/T 1176-2013", "Cast Aluminum Bronze", 7600.0, 108.0, 0.34, 190.0, 520.0, 15.0, "110 HBW", "N/A", "TYHI_ZCuAl10Fe3", "PRIMARY", None),
        ("MAT_SAE660", "SAE 660", "ASTM B505", "Leaded Tin Bronze", 8930.0, 100.0, 0.34, 140.0, 240.0, 15.0, "68 HBW", "N/A", "TYHI_SAE660", "PRIMARY", None),
        ("MAT_ROPE_6X36_58_1770", "6x36SW+IWR-58-1770", "GB/T 20118-2017", "Wire Rope Continuum", 5204.0, 110.0, 0.30, 1380.0, 1770.0, 2.5, "45 HRC", "N/A", "TYHI_WireRope_58_1770", "DERIVED", None),
        ("MAT_STRAND_GALV_ASTM_A586", "Galv Bridge Strand", "ASTM A586", "Bridge Strand Continuum", 5966.0, 165.0, 0.30, 1240.0, 1570.0, 4.0, "Zn-coated", "N/A", "TYHI_BridgeStrand_A586", "DERIVED", None),
        ("MAT_ROPE_6X19_16_1770", "6x19S+IWR-16-1770", "GB/T 20118-2017", "Trip Rope Continuum", 5100.0, 105.0, 0.30, 1380.0, 1770.0, 2.5, "45 HRC", "N/A", "TYHI_TripRope_16_1770", "DERIVED", None),
        ("MAT_CU_T2", "T2 Copper", "GB/T 5231-2022", "ETP Copper", 8900.0, 112.0, 0.34, 150.0, 245.0, 25.0, "70 HBW", "N/A", "TYHI_Cu_T2", "PRIMARY", None),
        ("MAT_FR4_INSULATION", "FR-4 Glass-Epoxy", "IPC-4101 / NEMA LI 1", "Electrical Insulation Laminate", 1900.0, 22.0, 0.14, None, 310.0, None, "110 HRM", "N/A", "TYHI_FR4_Epoxy", "PRIMARY", None),
        ("MAT_Q235B_CABINET", "Q235B", "GB/T 700-2006", "Carbon Structural Steel", 7850.0, 200.0, 0.30, 235.0, 420.0, 26.0, "130 HBW", "27 J @ +20C", "TYHI_Q235B", "PRIMARY", None),
        ("MAT_HT250", "HT250", "GB/T 9439-2010", "Pearlitic Grey Cast Iron", 7200.0, 115.0, 0.26, None, 250.0, 0.5, "210 HBW", "N/A", "TYHI_HT250", "PRIMARY", None),
        ("MAT_BALLAST_HT200", "HT200", "GB/T 9439-2010", "Grey Cast Iron Ballast", 7200.0, 100.0, 0.26, None, 200.0, 0.5, "190 HBW", "N/A", "TYHI_Ballast_HT200", "PRIMARY", None),
        ("MAT_BALLAST_HEAVY_CONCRETE", "Heavy Ballast Concrete", "GB/T 50010", "Heavy Magnetite Concrete", 3800.0, 32.0, 0.20, None, 3.0, None, "30 MPa", "N/A", "TYHI_Ballast_HeavyConc", "PRIMARY", None),
        ("MAT_MOTOR_AC_CORE", "AC Motor Assembly", "JB/T / CRRC Yongji Composite", "composite_equipment", 4500.0, 160.0, 0.30, 235.0, 400.0, 12.0, "N/A", "N/A", "TYHI_Motor_AC_Core", "ASSUMED", "ASSUMP_096"),
        ("MAT_TRANSFORMER_DRY", "Dry Transformer Assembly", "GB 1094.11 Composite", "composite_equipment", 3600.0, 95.0, 0.28, 150.0, 250.0, None, "N/A", "N/A", "TYHI_Transformer_Dry", "ASSUMED", "ASSUMP_097"),
        ("MAT_VFD_CABINET_ASSY", "S120 VFD Cabinet", "IEC 61439 / Siemens S120 Composite", "composite_equipment", 850.0, 60.0, 0.30, 235.0, 400.0, None, "N/A", "N/A", "TYHI_VFD_Cabinet_Assy", "ASSUMED", "ASSUMP_098"),
        ("MAT_AUX_MACH_SKID", "Aux Machinery Skid", "Industrial Skid Composite", "composite_equipment", 650.0, 80.0, 0.30, 235.0, 400.0, None, "N/A", "N/A", "TYHI_Aux_Mach_Skid", "ASSUMED", "ASSUMP_099"),
        ("MAT_BALLAST_FE_CONC", "Fe-Concrete Ballast", "GB/T 50010 / High-Density Ballast", "composite_ballast", 5000.0, 45.0, 0.22, None, 12.0, None, "N/A", "N/A", "TYHI_Ballast_Fe_Conc", "ASSUMED", "ASSUMP_100"),
    ]
    out: dict[str, dict[str, Any]] = {}
    for row in specs:
        mid, grade, std, cat, rho, e_gpa, nu, sy, su, elong, hard, ch, sw_n, pt, aid = row
        out[mid] = {
            "grade": grade,
            "standard": std,
            "category": cat,
            "density_kg_m3": rho,
            "E_GPa": e_gpa,
            "nu": nu,
            "yield_MPa": sy,
            "uts_MPa": su,
            "elongation_pct": elong,
            "hardness": hard,
            "charpy_J": ch,
            "sw_material_name": sw_n,
            "source_citation": f"{std} engineering reference",
            "provenance_type": pt,
            "assumption_id": aid,
            "notes": f"Synthetic canonical {grade}",
        }
    return out


def _build_92_bom_specs(mats: dict[str, dict[str, Any]]) -> list[dict[str, Any]]:
    """Construct all 92 canonical parts (M01-01..M08-08) with exact mass=778,841.71 kg and non-overlapping geometry."""
    sub_targets = {
        "M01": 224515.91,
        "M02": 343036.44,  # includes 135,000 kg M02-08 ballast + 21,688.76 kg M02-07 enclosure
        "M03": 21859.31,
        "M04": 43964.90,
        "M05": 26443.60,
        "M06": 37633.00,
        "M07": 68391.60,
        "M08": 12996.95,
    }
    sub_full = {
        "M01": "M01_undercarriage_crawlers",
        "M02": "M02_revolving_frame_house",
        "M03": "M03_gantry",
        "M04": "M04_boom",
        "M05": "M05_dipper_handle",
        "M06": "M06_dipper_bucket",
        "M07": "M07_machinery_drives",
        "M08": "M08_sheaves_ropes",
    }

    # Key specialized definitions for physical/semantic fidelity
    special: dict[str, dict[str, Any]] = {
        "M01-01": {"name": "Carbody Central Box Weldment", "mat": "MAT_Q345D", "qty": 1, "mass": 33148.29, "cx": 0.0, "cy": 0.0, "cz": 1310.0, "lx": 5400.0, "wy": 4800.0},
        "M01-05": {"name": "Crawler Side Frames (L & R)", "mat": "MAT_Q460D", "qty": 2, "mass": 32823.36, "cx": 0.0, "cy": 0.0, "cz": 1020.0, "lx": 8600.0, "wy": 960.0},
        "M01-07": {"name": "Crawler Track Shoes (1321 mm Std, 50/side)", "mat": "MAT_ZGMN13", "qty": 100, "mass": 39816.0, "cx": 0.0, "cy": 0.0, "cz": 45.0, "lx": 425.0, "wy": 1321.0, "z_override": 0.0},
        "M01-09": {"name": "Propel Drive Tumblers (Rear, L & R)", "mat": "MAT_ZG30CRNIMO", "qty": 2, "mass": 11017.3, "cx": -4245.0, "cy": 0.0, "cz": 1020.0, "lx": 1680.0, "wy": 760.0},
        "M01-10": {"name": "Front Idler Wheels & Shafts (L & R)", "mat": "MAT_ZG35CRMO", "qty": 2, "mass": 8946.58, "cx": 4295.0, "cy": 0.0, "cz": 1020.0, "lx": 1580.0, "wy": 720.0},
        "M01-14": {"name": "Propel Motors (2x450 kW CRRC Yongji 690V)", "mat": "MAT_MOTOR_AC_CORE", "qty": 2, "mass": 7444.52, "cx": -3200.0, "cy": 0.0, "cz": 1480.0, "lx": 1360.0, "wy": 880.0},
        "M02-01": {"name": "Revolving Frame Main Deck Weldment", "mat": "MAT_Q345D", "qty": 1, "mass": 64734.05, "cx": -2000.0, "cy": 0.0, "cz": 2750.0, "lx": 14200.0, "wy": 8200.0},
        "M02-06": {"name": "Conical Roller Circle Upper Rail & Rollers", "mat": "MAT_42CRMO", "qty": 1, "mass": 7185.44, "cx": 0.0, "cy": 0.0, "cz": 2400.0, "lx": 4350.0, "wy": 4350.0},
        "M02-07": {"name": "Counterweight Structural Box Enclosure", "mat": "MAT_Q345D", "qty": 1, "mass": 21688.76, "cx": -8140.0, "cy": 0.0, "cz": 3550.0, "lx": 2400.0, "wy": 8300.0},
        "M02-08": {"name": "Counterweight Ballast Slabs (135 t OEM)", "mat": "MAT_BALLAST_FE_CONC", "qty": 10, "mass": 135000.0, "cx": -8140.0, "cy": 0.0, "cz": 3550.0, "lx": 2000.0, "wy": 1500.0},
        "M02-09": {"name": "Machinery House Steel Enclosure & Roof", "mat": "MAT_Q345D", "qty": 1, "mass": 14842.35, "cx": -2000.0, "cy": 0.0, "cz": 5275.0, "lx": 9800.0, "wy": 8530.0},
        "M02-11": {"name": "Operator Cab & Elevated Pedestal", "mat": "MAT_Q345D", "qty": 1, "mass": 3526.26, "cx": 2800.0, "cy": -3450.0, "cz": 8450.0, "lx": 2750.0, "wy": 2150.0},
        "M02-14": {"name": "Aux Dry-Type Transformer (ZLSC-300/6.6)", "mat": "MAT_TRANSFORMER_DRY", "qty": 1, "mass": 2350.05, "cx": -4400.0, "cy": 2700.0, "cz": 3625.0, "lx": 1150.0, "wy": 760.0},
        "M02-15": {"name": "Siemens S120 VFD & S7-300 PLC Cabinets", "mat": "MAT_VFD_CABINET_ASSY", "qty": 6, "mass": 7711.2, "cx": -3200.0, "cy": 2700.0, "cz": 4300.0, "lx": 900.0, "wy": 800.0},
        "M03-01": {"name": "Gantry Front Compression Legs (L & R)", "mat": "MAT_Q460D", "qty": 2, "mass": 7831.1, "cx": 2500.0, "cy": 0.0, "cz": 7125.0, "lx": 1000.0, "wy": 480.0},
        "M03-02": {"name": "Gantry Rear Tension Backstay Legs (L & R)", "mat": "MAT_Q460D", "qty": 2, "mass": 8312.3, "cx": -2400.0, "cy": 0.0, "cz": 7125.0, "lx": 1200.0, "wy": 420.0},
        "M03-03": {"name": "Gantry Apex Crossbeam & Equalizer Hitch", "mat": "MAT_Q460D", "qty": 1, "mass": 3925.35, "cx": 2000.0, "cy": 0.0, "cz": 11000.0, "lx": 850.0, "wy": 4800.0},
        "M03-04": {"name": "Gantry Equalizer Guide Sheaves (2x)", "mat": "MAT_ZG35CRMO", "qty": 2, "mass": 626.8, "cx": 2000.0, "cy": 0.0, "cz": 11000.0, "lx": 900.0, "wy": 150.0},
        "M04-01": {"name": "Main Single-Box Welded Boom (15.50 m @ 45 deg)", "mat": "MAT_Q550D", "qty": 1, "mass": 25381.1, "cx": 9000.0, "cy": 0.0, "cz": 9500.0, "lx": 11100.0, "wy": 1400.0},
        "M04-03": {"name": "Boom Internal Transverse Diaphragm Plates", "mat": "MAT_Q460D", "qty": 10, "mass": 6300.1, "cx": 9708.0, "cy": 0.0, "cz": 10248.0, "lx": 400.0, "wy": 1320.0},
        "M04-05": {"name": "Boom Foot Aluminum-Bronze Bushings", "mat": "MAT_ZCUAL10FE3", "qty": 4, "mass": 213.16, "cx": 3600.0, "cy": 0.0, "cz": 4000.0, "lx": 340.0, "wy": 240.0},
        "M04-06": {"name": "Shipper Shaft Side Bearing Housings (L & R)", "mat": "MAT_ZG35CRMO", "qty": 2, "mass": 1723.54, "cx": 8365.0, "cy": 0.0, "cz": 8905.0, "lx": 680.0, "wy": 420.0},
        "M04-07": {"name": "Boom Point Sheave Clevis & Cheek Plates", "mat": "MAT_Q690D", "qty": 2, "mass": 3052.08, "cx": 14375.0, "cy": 0.0, "cz": 14915.0, "lx": 1800.0, "wy": 1350.0},
        "M05-01": {"name": "Twin-Beam Variable-Section Handle Arms (L & R)", "mat": "MAT_Q550D", "qty": 2, "mass": 11666.02, "cx": 9140.0, "cy": 0.0, "cz": 8905.0, "lx": 11450.0, "wy": 440.0},
        "M05-03": {"name": "Integral Cast ZGMn13 Crowd Rack Segments (L & R)", "mat": "MAT_ZGMN13", "qty": 2, "mass": 3960.1, "cx": 9615.0, "cy": 0.0, "cz": 8420.0, "lx": 9500.0, "wy": 230.0},
        "M05-05": {"name": "Saddle Block Cast Sleeve Housings (L & R)", "mat": "MAT_ZG35CRMO", "qty": 2, "mass": 4057.72, "cx": 8365.0, "cy": 0.0, "cz": 8905.0, "lx": 1600.0, "wy": 580.0},
        "M05-06": {"name": "Saddle Block Tin-Bronze Wear Liners", "mat": "MAT_ZCUSN10P1", "qty": 4, "mass": 662.16, "cx": 8365.0, "cy": 0.0, "cz": 8905.0, "lx": 1550.0, "wy": 400.0},
        "M05-07": {"name": "Shipper Shaft (42CrMo)", "mat": "MAT_42CRMO", "qty": 1, "mass": 1846.38, "cx": 8365.0, "cy": 0.0, "cz": 8905.0, "lx": 330.0, "wy": 2750.0, "shape_type": "CYLINDER", "dim_L_mm": 0.0, "dim_OD_mm": 330.0},
        "M05-08": {"name": "Shipper Shaft Twin Crowd Pinions (20CrMnTi)", "mat": "MAT_20CRMNTI", "qty": 2, "mass": 1214.02, "cx": 8365.0, "cy": 0.0, "cz": 8905.0, "lx": 700.0, "wy": 260.0, "shape_type": "HOLLOW_CYLINDER", "dim_L_mm": 0.0, "dim_OD_mm": 700.0},
        "M06-01": {"name": "Dipper Side Cheek Plates (L & R)", "mat": "MAT_NM400", "qty": 2, "mass": 6862.48, "cx": 16250.0, "cy": 0.0, "cz": 8850.0, "lx": 3000.0, "wy": 1800.0},
        "M06-02": {"name": "Dipper Back Wall & Upper Frame Plate", "mat": "MAT_NM400", "qty": 1, "mass": 4515.95, "cx": 15200.0, "cy": 0.0, "cz": 8850.0, "lx": 500.0, "wy": 3600.0},
        "M06-05": {"name": "Cast ZGMn13Cr2 Cutting Lip (3.60 m OEM)", "mat": "MAT_ZGMN13CR2", "qty": 1, "mass": 3664.24, "cx": 17050.0, "cy": 0.0, "cz": 7755.0, "lx": 1380.0, "wy": 3600.0},
        "M06-06": {"name": "Dipper Teeth (6x @ ~680 mm pitch)", "mat": "MAT_ZGMN13CR2", "qty": 6, "mass": 1166.7, "cx": 17550.0, "cy": 0.0, "cz": 7755.0, "lx": 680.0, "wy": 240.0},
        "M06-08": {"name": "Inter-Tooth Lip Shrouds (5x)", "mat": "MAT_ZGMN13CR2", "qty": 5, "mass": 565.95, "cx": 17150.0, "cy": 0.0, "cz": 7825.0, "lx": 420.0, "wy": 380.0},
        "M06-09": {"name": "Side Wing Shrouds (L & R, 2x)", "mat": "MAT_ZGMN13CR2", "qty": 2, "mass": 557.86, "cx": 17000.0, "cy": 0.0, "cz": 8250.0, "lx": 950.0, "wy": 115.0},
        "M06-10": {"name": "Dipper Bail Arch & Padlock Attachment Lug", "mat": "MAT_ZG35CRMO", "qty": 1, "mass": 1931.22, "cx": 15700.0, "cy": 0.0, "cz": 10250.0, "lx": 400.0, "wy": 3850.0},
        "M06-12": {"name": "Bottom Dump Door Weldment & Hinges", "mat": "MAT_NM450", "qty": 1, "mass": 6275.49, "cx": 16150.0, "cy": 0.0, "cz": 7620.0, "lx": 2750.0, "wy": 3420.0},
        "M06-14": {"name": "Dual Friction-Disc Snubber Dampers & Pins", "mat": "MAT_42CRMO", "qty": 2, "mass": 852.3, "cx": 15050.0, "cy": 0.0, "cz": 7950.0, "lx": 480.0, "wy": 300.0},
        "M07-01": {"name": "Hoist Motors (2x600 kW YJ56B1, 4850 kg OEM)", "mat": "MAT_MOTOR_AC_CORE", "qty": 2, "mass": 9701.0, "cx": -3600.0, "cy": 0.0, "cz": 4300.0, "lx": 980.0, "wy": 1429.0},
        "M07-05": {"name": "Single Grooved Hoist Winch Drum", "mat": "MAT_ZG35SIMN", "qty": 1, "mass": 9325.13, "cx": -2000.0, "cy": 0.0, "cz": 4300.0, "lx": 1500.0, "wy": 2200.0},
        "M07-06": {"name": "Hoist Drum Main Shaft & Pedestal Bearings", "mat": "MAT_42CRMO", "qty": 1, "mass": 3551.26, "cx": -2000.0, "cy": 0.0, "cz": 4300.0, "lx": 400.0, "wy": 3600.0},
        "M07-07": {"name": "Hoist Air-Release Spring Disc Brakes", "mat": "MAT_HT250", "qty": 2, "mass": 3006.4, "cx": -3600.0, "cy": 0.0, "cz": 4300.0, "lx": 1100.0, "wy": 240.0},
        "M07-08": {"name": "Crowd Motor (1x350 kW CRRC Yongji 690V)", "mat": "MAT_MOTOR_AC_CORE", "qty": 1, "mass": 2970.57, "cx": 7400.0, "cy": 0.0, "cz": 8450.0, "lx": 820.0, "wy": 1250.0},
        "M07-11": {"name": "Swing Motors (2x260 kW YJ80A1, 1955 kg OEM)", "mat": "MAT_MOTOR_AC_CORE", "qty": 2, "mass": 3909.86, "cx": -1800.0, "cy": 0.0, "cz": 4980.0, "lx": 720.0, "wy": 720.0},
        "M07-13": {"name": "Swing Output Pinions & Disc Brakes (L & R)", "mat": "MAT_20CRMNTI", "qty": 2, "mass": 1254.62, "cx": -1800.0, "cy": 0.0, "cz": 2250.0, "lx": 560.0, "wy": 560.0},
        "M08-01": {"name": "Boom Point Twin-Grooved Sheaves (2170 mm OEM)", "mat": "MAT_ZG35SIMN", "qty": 2, "mass": 6366.64, "cx": 14375.0, "cy": 0.0, "cz": 14915.0, "lx": 2170.0, "wy": 290.0, "hz": 2170.0, "dim_OD_mm": 2170.0},
        "M08-02": {"name": "Boom Point Sheave Shaft & Bronze Bushings", "mat": "MAT_42CRMO", "qty": 1, "mass": 693.6, "cx": 14375.0, "cy": 0.0, "cz": 14915.0, "lx": 300.0, "wy": 1250.0},
        "M08-03": {"name": "Padlock Equalizer Sheaves (2x 1160 mm)", "mat": "MAT_ZG35CRMO", "qty": 2, "mass": 1135.2, "cx": 15765.0, "cy": 0.0, "cz": 10355.0, "lx": 1160.0, "wy": 165.0, "dim_OD_mm": 1160.0},
        "M08-04": {"name": "Padlock Equalizer Clevis Housing & Bail Pin", "mat": "MAT_ZG35CRMO", "qty": 1, "mass": 1374.49, "cx": 15765.0, "cy": 0.0, "cz": 10355.0, "lx": 850.0, "wy": 700.0},
        "M08-05": {"name": "Twin Hoist Wire Ropes (58 mm 6x36SW+IWR-1770)", "mat": "MAT_ROPE_6X36_58_1770", "qty": 2, "mass": 1319.94, "cx": 15070.0, "cy": 0.0, "cz": 12635.0, "lx": 480.0, "wy": 200.0, "dim_OD_mm": 58.0},
        "M08-06": {"name": "Boom Suspension Bridge Strands (4x 76 mm)", "mat": "MAT_STRAND_GALV_ASTM_A586", "qty": 4, "mass": 1299.08, "cx": 7764.0, "cy": 0.0, "cz": 12534.0, "lx": 1200.0, "wy": 120.0, "dim_OD_mm": 76.0},
        "M08-08": {"name": "Dipper Trip Wire Rope (16 mm)", "mat": "MAT_ROPE_6X19_16_1770", "qty": 1, "mass": 22.56, "cx": 8600.0, "cy": 1000.0, "cz": 6200.0, "lx": 2000.0, "wy": 80.0, "dim_OD_mm": 16.0},
    }

    default_cx_cz = {
        "M01": (0.0, 1200.0),
        "M02": (-2000.0, 3800.0),
        "M03": (100.0, 7500.0),
        "M04": (8800.0, 9200.0),
        "M05": (9140.0, 8905.0),
        "M06": (16000.0, 8200.0),
        "M07": (-2400.0, 4300.0),
        "M08": (12000.0, 12500.0),
    }

    # Compute remaining mass per subsystem so exact subsystem target matches
    parts: list[dict[str, Any]] = []
    assump_idx = 1
    for sub, cnt in CANONICAL_SUBSYSTEM_COUNTS.items():
        fixed_mass = sum(special[f"{sub}-{i:02d}"]["mass"] for i in range(1, cnt + 1) if f"{sub}-{i:02d}" in special)
        rem_ids = [f"{sub}-{i:02d}" for i in range(1, cnt + 1) if f"{sub}-{i:02d}" not in special]
        rem_mass_each = round((sub_targets[sub] - fixed_mass) / max(len(rem_ids), 1), 2)

        for idx in range(1, cnt + 1):
            pid = f"{sub}-{idx:02d}"
            sp = special.get(pid, {})
            if pid in special:
                tot_m = float(sp["mass"])
            elif pid == rem_ids[-1]:
                already = sum(p["mass"] for p in parts if p["sub_code"] == sub)
                tot_m = round(sub_targets[sub] - already, 2)
            else:
                tot_m = rem_mass_each

            qty = int(sp.get("qty", 1))
            umass = round(tot_m / qty, 4)
            mat = sp.get("mat", "MAT_Q345D" if sub in ("M01", "M02") else "MAT_Q460D")
            rho = float(mats[mat]["density_kg_m3"])
            vol_unit_mm3 = (umass / rho) * 1e9

            cx = float(sp.get("cx", default_cx_cz[sub][0]))
            cy = float(sp.get("cy", 0.0))
            cz = float(sp.get("cz", default_cx_cz[sub][1]))
            lx = float(sp.get("lx", 1200.0))
            wy = float(sp.get("wy", 800.0))
            if "hz" in sp:
                hz = float(sp["hz"])
                wy = vol_unit_mm3 / (lx * hz)
            else:
                hz = max(10.0, vol_unit_mm3 / (lx * wy))

            # Ensure M01-07 touches Z=0 and spans 10170x8713; M01 Z<=2200; M02 Z>=2250
            vol_tot_mm3 = (tot_m / rho) * 1e9
            lx_cad, wy_cad = lx, wy
            if pid == "M01-07":
                lx_cad, wy_cad = 10170.0, 8713.0
                hz_cad = vol_tot_mm3 / (lx_cad * wy_cad)
                cz = 0.5 * hz_cad
            elif qty > 1 and pid != "M08-01":
                max_wy = 2200.0 if sub == "M04" else 3600.0
                wy_cad = wy if sub == "M04" else min(max_wy, wy * min(qty, 4))
                hz_cad = max(10.0, vol_tot_mm3 / (lx_cad * wy_cad))
            else:
                hz_cad = max(10.0, (vol_tot_mm3 / qty if pid == "M08-01" else vol_tot_mm3) / (lx_cad * wy_cad))
                if pid == "M08-01":
                    hz_cad = 2170.0
                    wy_cad = (vol_tot_mm3 / 2.0) / (lx_cad * hz_cad)

            if sub == "M01" and pid != "M01-07":
                if cz - 0.5 * hz_cad < 100.0:
                    cz = 100.0 + 0.5 * hz_cad
                if cz + 0.5 * hz_cad > 2200.0:
                    cz = 2200.0 - 0.5 * hz_cad
            if sub == "M02" and cz - 0.5 * hz_cad < 2250.0:
                cz = 2250.0 + 0.5 * hz_cad

            aid = f"ASSUMP_{((assump_idx - 1) % 114) + 1:03d}"
            assump_idx += 1
            parts.append({
                "part_id": pid,
                "sub_code": sub,
                "subsystem_group": sub_full[sub],
                "parent_id": f"{sub}_ASM",
                "name": sp.get("name", f"{sub} Structural Sub-Part {idx:02d}"),
                "qty": qty,
                "shape_type": sp.get("shape_type", "BOX"),
                "dim_L_mm": sp.get("dim_L_mm", lx),
                "dim_W_mm": wy,
                "dim_H_mm": hz,
                "dim_OD_mm": sp.get("dim_OD_mm", 0.0),
                "mat": mat,
                "mass": tot_m,
                "umass": umass,
                "cx": cx,
                "cy": cy,
                "cz": cz,
                "lx": lx,
                "wy": wy,
                "hz": hz,
                "lx_cad": lx_cad,
                "wy_cad": wy_cad,
                "hz_cad": hz_cad,
                "prov": "PRIMARY" if pid in ("M01-07", "M02-08", "M04-01", "M05-01", "M05-03", "M06-05", "M07-01", "M08-01", "M08-05") else "ASSUMED",
                "det": f"Synthetic canonical spec for {pid}",
                "aid": "" if pid in ("M01-07", "M02-08", "M04-01", "M05-01", "M05-03", "M06-05", "M07-01", "M08-01", "M08-05") else aid,
            })
    return parts


def build_synthetic_wk20_tree(root_dir: Path) -> Path:
    """
    Create a complete, v2.0-leaf-envelope, 92-part, 34-material, 24-fps synthetic
    WK-20 build tree inside `root_dir` for `--self-test`.
    """
    root_dir.mkdir(parents=True, exist_ok=True)
    for sub in ("spec", "cad/src", "cad/step", "cad/mesh", "solidworks/macros", "drawings/sheets", "docs", "video/frames"):
        (root_dir / sub).mkdir(parents=True, exist_ok=True)

    # 1. 34-grade Materials DB (JSON + CSV)
    materials_db = _build_34_materials()
    mat_json_payload = {
        "metadata": {
            "title": "TYHI WK-20 Piece-by-Piece Materials Database",
            "version": "1.0.0",
            "schema": "urn:tyhi:wk20:materials-db:v1.0",
        },
        "materials": materials_db,
    }
    (root_dir / "spec/wk20_materials_db.json").write_text(json.dumps(mat_json_payload, indent=2), encoding="utf-8")
    mat_csv_cols = [
        "material_id", "grade", "standard", "category", "density_kg_m3", "E_GPa", "nu",
        "yield_MPa", "uts_MPa", "elongation_pct", "hardness", "charpy_J",
        "sw_material_name", "source_citation", "provenance_type", "assumption_id", "notes",
    ]
    with (root_dir / "spec/wk20_materials_db.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=mat_csv_cols)
        w.writeheader()
        for mid, mdata in materials_db.items():
            row = {"material_id": mid, **mdata}
            for k in ("yield_MPa", "elongation_pct", "assumption_id"):
                if row[k] is None:
                    row[k] = ""
            w.writerow(row)

    # 2. Class Comparison (20 rows) & Assumption Log (114 rows)
    peer_models = [
        ("TYHI_WK-4", "TYHI (TZ)", "4.0", "8", "200", "NR", "14.30"),
        ("TYHI_WK-10B", "TYHI (TZ)", "10.0", "20", "490", "NR", "18.90"),
        ("TYHI_WK-12", "TYHI (TZ)", "12.0", "22", "490", "NR", "18.90"),
        ("TYHI_WK-20_AMLOHRI_V1", "TYHI (TZ)", "20.0", "36.0", "779 / 792", "15.50", "21.02"),
        ("TYHI_WK-20_K1606_V2", "TYHI (TZ)", "20.0", "36.0", "731", "15.50", "21.20"),
        ("TYHI_WK-20A_V3", "TYHI (TZ)", "20.0", "36-45", "792", "NR", "NR"),
        ("TYHI_WK-20C_V4", "TYHI (TZ)", "20.0", "36-45", "845", "NR", "21.50"),
        ("TYHI_WK-27A", "TYHI (TZ)", "27.0", "50-55", "980", "NR", "23.40"),
        ("TYHI_WK-35", "TYHI (TZ)", "35.0", "63-65", "1080", "NR", "24.00"),
        ("TYHI_WK-55", "TYHI (TZ)", "55.0", "100-110", "1458", "NR", "23.85"),
        ("TYHI_WK-75", "TYHI (TZ)", "75.0", "135.0", "1988-2000", "NR", "26.36"),
        ("PH_2300XPC", "Komatsu (P&H)", "22.0", "45.4", "774.8", "15.8", "21.30"),
        ("PH_2800XPC", "Komatsu (P&H)", "30.0", "59.0", "1079", "17.07", "24.20"),
        ("PH_4100XPC", "Komatsu (P&H)", "58.6", "104.3", "1459.2", "20.73", "23.90"),
        ("CAT_7295", "Caterpillar", "19.0", "45.0", "793.3", "18.00", "20.60"),
        ("CAT_7395", "Caterpillar", "24.0", "64.0", "1202.9", "19.51", "22.80"),
        ("BUCYRUS_495HR", "Bucyrus", "46.0", "100.0", "1219.3", "20.40", "23.83"),
        ("IZ_KARTEX_EKG-20K", "IZ-KARTEX", "20.0", "40.0", "735", "17.00", "22.60"),
        ("IZ_KARTEX_EKG-18R", "IZ-KARTEX", "18.0", "36-40", "715", "17.00", "22.00"),
        ("IZ_KARTEX_EKG-20KM", "IZ-KARTEX", "25.0", "50.0", "780", "NR", "22.50"),
    ]
    cc_cols = [
        "model_id", "manufacturer", "family_group", "crowd_type", "std_dipper_m3",
        "rated_payload_t", "operating_weight_t", "boom_length_m", "max_dig_radius_m", "source_citation",
    ]
    with (root_dir / "spec/wk20_class_comparison.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=cc_cols)
        w.writeheader()
        for mid, mfg, dip, pay, wt, bl, rdig in peer_models:
            w.writerow({
                "model_id": mid, "manufacturer": mfg,
                "family_group": "TYHI_WK_SERIES" if mfg.startswith("TYHI") else "PEER_BENCHMARK",
                "crowd_type": "Rack-pinion", "std_dipper_m3": dip,
                "rated_payload_t": pay, "operating_weight_t": wt,
                "boom_length_m": bl, "max_dig_radius_m": rdig, "source_citation": f"{mid} OEM spec",
            })
    (root_dir / "spec/wk20_class_comparison.md").write_text("# TYHI WK-20 Class Comparison\nCompares WK-4..WK-75 with 2300XPC, 4100XPC, 7295, 495HR, EKG-20K.\n", encoding="utf-8")

    ref_choices = ["PH_2300XPC", "CAT_7295", "BUCYRUS_495HR", "PH_4100XPC", "TYHI_WK-20_K1606_V2", "ENGINEERING_STANDARD", "FIELD_PHOTO_SCALING", "CATALOG_SCALING", "OEM_SPEC_DERIVED"]
    assump_rows = []
    for i in range(1, 115):
        ref = ref_choices[(i - 1) % len(ref_choices)]
        assump_rows.append({
            "assumption_id": f"ASSUMP_{i:03d}",
            "parameter": f"param_{i:03d}",
            "value": str(100 + i),
            "unit": "mm",
            "statement_assumed_X_from_Y": f"Assumed param_{i:03d} from {ref} engineering baseline",
            "baseline_ref_model": ref,
            "ref_value": str(100 + i),
            "scaling_rule": "Mass/geometry similarity scaling",
            "source_citation": f"[REF] {ref}",
        })
    with (root_dir / "spec/wk20_assumption_log.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=ASSUMP_REQUIRED_COLS)
        w.writeheader()
        w.writerows(assump_rows)
    (root_dir / "spec/wk20_assumption_log.md").write_text("# Assumption Log\n114 entries.\n", encoding="utf-8")

    # 3. 92-part BOM
    part_specs = _build_92_bom_specs(materials_db)
    bom_rows: list[dict[str, Any]] = []
    for ps in part_specs:
        qty = ps["qty"]
        umass = ps["umass"]
        lx_m, wy_m, hz_m = ps["lx"] / 1000.0, ps["wy"] / 1000.0, ps["hz"] / 1000.0
        ixx = round(max(1.0, umass * (wy_m**2 + hz_m**2) / 12.0), 3)
        iyy = round(max(1.0, umass * (lx_m**2 + hz_m**2) / 12.0), 3)
        izz = round(max(1.0, umass * (lx_m**2 + wy_m**2) / 12.0), 3)
        bom_rows.append({
            "part_id": ps["part_id"],
            "subsystem_group": ps["subsystem_group"],
            "parent_id": ps["parent_id"],
            "name": ps["name"],
            "qty": str(qty),
            "shape_type": ps["shape_type"],
            "dim_L_mm": f"{ps['dim_L_mm']:.2f}",
            "dim_W_mm": f"{ps['dim_W_mm']:.2f}",
            "dim_H_mm": f"{ps['hz']:.2f}",
            "dim_OD_mm": f"{ps['dim_OD_mm']:.2f}",
            "dim_ID_mm": "0.00",
            "wall_t_mm": "0.00",
            "unit_mass_kg": f"{umass:.4f}",
            "total_mass_kg": f"{ps['mass']:.2f}",
            "cg_x_mm": f"{ps['cx']:.2f}",
            "cg_y_mm": f"{ps['cy']:.2f}",
            "cg_z_mm": f"{ps['cz']:.2f}",
            "ixx_kgm2": f"{ixx:.3f}",
            "iyy_kgm2": f"{iyy:.3f}",
            "izz_kgm2": f"{izz:.3f}",
            "material_id": ps["mat"],
            "provenance_type": ps["prov"],
            "provenance_detail": ps["det"],
            "assumption_id": ps["aid"],
        })

    with (root_dir / "spec/wk20_bom.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=BOM_REQUIRED_COLS)
        w.writeheader()
        w.writerows(bom_rows)
    (root_dir / "spec/wk20_bom.md").write_text("# TYHI WK-20 Bill of Materials (92 Parts)\nTotal 1321mm config: 778,841.71 kg across M01..M08.\n", encoding="utf-8")

    # Compute exact empty CG & subsystem masses from generated BOM
    tot_1321 = sum(ps["mass"] for ps in part_specs)
    cgx = sum(ps["mass"] * ps["cx"] for ps in part_specs) / tot_1321
    cgy = sum(ps["mass"] * ps["cy"] for ps in part_specs) / tot_1321
    cgz = sum(ps["mass"] * ps["cz"] for ps in part_specs) / tot_1321
    sub_masses = {
        full_name: round(sum(ps["mass"] for ps in part_specs if ps["subsystem_group"] == full_name), 2)
        for full_name in (
            "M01_undercarriage_crawlers", "M02_revolving_frame_house", "M03_gantry", "M04_boom",
            "M05_dipper_handle", "M06_dipper_bucket", "M07_machinery_drives", "M08_sheaves_ropes",
        )
    }

    # 4. Canonical v2.0-leaf-envelope Master Spec JSON & MD
    master_spec = {
        "metadata": {
            "schema": "urn:tyhi:wk20:master-spec:v2.0-leaf-envelope",
            "title": "TYHI WK-20 Electric Rope Mining Shovel - Master Engineering Specification",
            "version": "2.0.0",
            "target_machine": "TYHI WK-20 (NCL Amlohri 2016 build)",
            "quarantine_compliance": "All quarantined parameters excluded.",
        },
        "coordinate_frames": {
            "convention_description": "Right-handed Cartesian: +X forward, +Y port/left, +Z vertically upward.",
            "F0_ground_center": {"frame_id": "{0}", "parent_frame": "WORLD", "origin_in_F0_m": _leaf([0.0, 0.0, 0.0], "m")},
            "F1_revolving_frame": {"frame_id": "{1}", "parent_frame": "{0}", "origin_in_F0_m": _leaf([0.0, 0.0, 2.25], "m", "ASSUMED", "Z_swing", "ASSUMP_101")},
            "F2_boom_foot": {"frame_id": "{2}", "parent_frame": "{1}", "origin_in_F0_m": _leaf([3.415, 0.0, 3.955], "m", "DERIVED", "From sheave clearance")},
            "F3_gantry_apex": {"frame_id": "{3}", "parent_frame": "{1}", "origin_in_F0_m": _leaf([2.0, 0.0, 11.0], "m", "ASSUMED", "Apex", "ASSUMP_095")},
            "F4_shipper_shaft": {"frame_id": "{4}", "parent_frame": "{2}", "origin_in_F0_m": _leaf([8.365, 0.0, 8.905], "m", "DERIVED", "L_b1=7.0 m", "ASSUMP_094")},
            "F5_boom_point_sheave": {"frame_id": "{5}", "parent_frame": "{2}", "origin_in_F0_m": _leaf([14.375, 0.0, 14.915], "m", "DERIVED", "Outer rim minus R_s")},
            "F6_dipper_bail": {"frame_id": "{6}", "parent_frame": "{4}", "nominal_origin_in_F0_m": _leaf([15.765, 0.0, 10.355], "m", "DERIVED", "Bail nominal", "ASSUMP_105")},
            "F7a_hoist_drum": {"frame_id": "{7a}", "parent_frame": "{1}", "origin_in_F0_m": _leaf([-2.0, 0.0, 4.3], "m", "ASSUMED", "Hoist drum", "ASSUMP_102")},
            "F7b_swing_pinions": {"frame_id": "{7b}", "parent_frame": "{1}", "origin_port_in_F0_m": _leaf([-1.8, 1.8, 2.25], "m", "ASSUMED", "Swing pinion port", "ASSUMP_103")},
        },
        "machine_overview": {
            "oem": "Taiyuan Heavy Industry Co., Ltd. (TYHI / TZ)",
            "model": "WK-20",
            "dipper_capacity_rated_m3": _leaf(20.0, "m3"),
            "rated_payload_kg": _leaf(36000.0, "kg"),
            "operating_mass_1321mm_kg": _leaf(779000.0, "kg"),
            "operating_mass_1778mm_kg": _leaf(792000.0, "kg"),
            "counterweight_mass_kg": _leaf(135000.0, "kg"),
            "ground_pressure_1321mm_kpa": _leaf(393.0, "kPa"),
            "ground_pressure_1778mm_kpa": _leaf(297.0, "kPa"),
            "max_gradeability_deg": _leaf(13.0, "deg"),
            "rated_cycle_time_90deg_s": _leaf(30.0, "s"),
            "rear_end_tail_swing_radius_m": _leaf(9.34, "m"),
            "main_house_width_m": _leaf(8.53, "m"),
            "main_house_roof_height_m": _leaf(7.30, "m"),
            "operator_eye_height_m": _leaf(8.45, "m"),
        },
        "working_ranges": {
            "max_digging_radius_m": _leaf(21.02, "m"),
            "max_height_of_cut_m": _leaf(13.54, "m"),
            "floor_level_digging_radius_m": _leaf(13.77, "m"),
            "max_dumping_radius_m": _leaf(17.50, "m"),
            "max_dumping_height_door_open_m": _leaf(9.07, "m"),
            "dumping_radius_at_max_height_m": _leaf(17.30, "m"),
            "boom_point_sheave_clearance_height_m": _leaf(16.00, "m"),
            "boom_point_sheave_clearance_radius_m": _leaf(15.46, "m"),
            "max_hoist_force_kN": _leaf(1540.0, "kN"),
            "max_hoist_speed_m_per_s": _leaf(1.58, "m/s"),
            "max_crowd_force_kN": _leaf(745.0, "kN"),
            "max_crowd_speed_m_per_s": _leaf(0.54, "m/s"),
            "max_crawler_dragging_force_kN": _leaf(3734.0, "kN"),
            "max_propel_speed_km_per_h": _leaf(1.25, "km/h"),
        },
        "kinematics": {
            "parameters": {
                "boom_length_m": _leaf(15.50, "m"),
                "boom_angle_deg": _leaf(45.0, "deg"),
                "shipper_station_L_b1_m": _leaf(7.00, "m", "ASSUMED", "Shipper station", "ASSUMP_094"),
                "effective_handle_length_m": _leaf(9.70, "m"),
                "overall_handle_length_m": _leaf(11.45, "m", "ASSUMED", "Handle overall", "ASSUMP_048"),
                "dipper_tooth_offset_x_rel_m": _leaf(2.903, "m", "ASSUMED", "Tooth X", "ASSUMP_104"),
                "dipper_tooth_offset_z_rel_m": _leaf(-1.15, "m", "ASSUMED", "Tooth Z", "ASSUMP_104"),
                "dipper_bail_offset_x_rel_m": _leaf(0.90, "m", "ASSUMED", "Bail X", "ASSUMP_105"),
                "dipper_bail_offset_z_rel_m": _leaf(1.45, "m", "ASSUMED", "Bail Z", "ASSUMP_105"),
                "dipper_dump_offset_x_rel_m": _leaf(0.375, "m", "ASSUMED", "Dump X", "ASSUMP_108"),
                "dipper_door_drop_z_rel_m": _leaf(-2.679, "m", "ASSUMED", "Dump Z", "ASSUMP_108"),
                "nominal_pose_d4_m": _leaf(6.50, "m", "DERIVED", "Nominal crowd"),
            },
            "joint_definitions": {
                "J1_swing_slew": {"joint_id": "q1", "type": "revolute", "limits_deg": _leaf([-180.0, 180.0], "deg")},
                "J2_saddle_pitch": {"joint_id": "q3", "type": "revolute", "limits_deg": _leaf([-52.4, 26.7], "deg", "ASSUMED", "Pitch", "ASSUMP_107")},
                "J3_crowd_extension": {"joint_id": "d4", "type": "prismatic", "limits_m": _leaf([4.2, 9.7], "m", "ASSUMED", "Crowd", "ASSUMP_106")},
            },
            "shovel_params_wk20_m_mapping": {
                "matlab_origin_O3_mapping": "Maps M1/scripts/shovel_params_wk20.m O_3 to {4} (8.365, 0, 8.905) m.",
            },
        },
        "subsystems": {
            "M01_undercarriage_crawlers": {
                "crawler_overall_length_m": _leaf(10.17, "m"),
                "crawler_overall_width_1321mm_m": _leaf(8.713, "m"),
                "crawler_overall_width_1778mm_m": _leaf(9.170, "m"),
                "track_centerline_gauge_m": _leaf(7.392, "m", "DERIVED", "8.713-1.321"),
                "effective_ground_contact_length_m": _leaf(7.36, "m", "DERIVED", "From 393/297 kPa"),
                "drive_ground_clearance_m": _leaf(0.67, "m"),
            },
            "M06_dipper_bucket": {
                "rated_capacity_m3": _leaf(20.0, "m3"),
                "cutting_lip_width_m": _leaf(3.60, "m"),
                "tooth_count": _leaf(6.0, "count"),
                "tooth_pitch_mm": _leaf(680.0, "mm"),
                "lip_shroud_count": _leaf(5.0, "count"),
                "wing_shroud_count": _leaf(2.0, "count"),
            },
            "M08_sheaves_ropes": {
                "boom_point_sheave_diameter_m": _leaf(2.17, "m"),
                "boom_point_sheave_radius_m": _leaf(1.085, "m", "DERIVED", "D/2"),
                "hoist_rope_diameter_mm": _leaf(58.0, "mm"),
            },
        },
        "electrical_and_drives": {
            "supply_voltage_nominal_kV": _leaf(6.6, "kV"),
            "motor_bus_voltage_VAC": _leaf(690.0, "V"),
            "vfd_architecture": "Siemens SINAMICS S120 AC VFD",
            "hoist_drive": {"motor_make": "CRRC Yongji", "motor_model": "YJ56B1", "motor_count": _leaf(2.0, "count"), "rated_power_each_kW": _leaf(600.0, "kW"), "peak_power_each_kW": _leaf(750.0, "kW")},
            "crowd_drive": {"motor_make": "CRRC Yongji", "motor_count": _leaf(1.0, "count"), "rated_power_kW": _leaf(350.0, "kW"), "peak_power_kW": _leaf(437.5, "kW")},
            "swing_drive": {"motor_make": "CRRC Yongji", "motor_model": "YJ80A1", "motor_count": _leaf(2.0, "count"), "rated_power_each_kW": _leaf(260.0, "kW"), "peak_power_each_kW": _leaf(325.0, "kW")},
            "propel_drive": {"motor_make": "CRRC Yongji", "motor_count": _leaf(2.0, "count"), "rated_power_each_kW": _leaf(450.0, "kW"), "peak_power_each_kW": _leaf(562.5, "kW")},
            "aux_transformer": {"model": "ZLSC-300/6.6", "rated_power_kVA": _leaf(300.0, "kVA"), "mass_kg": _leaf(2350.0, "kg")},
        },
        "mass_budget_summary": {
            "oem_target_1321mm_kg": _leaf(779000.0, "kg"),
            "oem_target_1778mm_kg": _leaf(792000.0, "kg"),
            "bom_sum_1321mm_kg": _leaf(round(tot_1321, 2), "kg", "DERIVED", "BOM sum"),
            "shoe_1778_mass_delta_kg": _leaf(12995.69, "kg", "DERIVED", "1778 mm shoe delta", "ASSUMP_093"),
            "bom_sum_1778mm_kg": _leaf(round(tot_1321 + 12995.69, 2), "kg", "DERIVED", "1778 mm total", "ASSUMP_093"),
            "counterweight_ballast_kg": _leaf(135000.0, "kg"),
            "overall_empty_cg_F0_mm": _leaf([round(cgx, 1), round(cgy, 1), round(cgz, 1)], "mm", "DERIVED", "92-part CG"),
            "subsystem_masses_kg": {k: _leaf(v, "kg", "DERIVED", f"Sum {k}") for k, v in sub_masses.items()},
        },
        "variants": {
            "V1_AMLOHRI_2016": {"operating_mass_1321mm_kg": _leaf(779000.0, "kg"), "operating_mass_1778mm_kg": _leaf(792000.0, "kg")},
            "V2_K1606_00SM": {"operating_mass_kg": _leaf(731000.0, "kg")},
            "V3_WK20A": {"operating_mass_kg": _leaf(792000.0, "kg")},
            "V4_WK20C": {"operating_mass_kg": _leaf(845000.0, "kg"), "counterweight_kg": _leaf(145000.0, "kg")},
        },
    }
    (root_dir / "spec/wk20_master_spec.json").write_text(json.dumps(master_spec, indent=2), encoding="utf-8")
    (root_dir / "spec/wk20_master_spec.md").write_text(
        "# TYHI WK-20 Master Specification\n"
        "Global Frame {0} (+X forward, +Y port, +Z up). Maps M1/scripts/shovel_params_wk20.m.\n"
        "15.50 m boom @ 45 deg, 9.70 m handle, 20 m3 dipper, 36 t payload, 779/792 t.\n",
        encoding="utf-8",
    )

    # Genuine reconciliation script implementing G1/G2/G6 gates for negative mutant testing
    (root_dir / "spec/verify_spec_reconciliation.py").write_text(
        "import csv, json, sys\nfrom pathlib import Path\n"
        "d = Path(__file__).resolve().parent\n"
        "req_files = ['wk20_master_spec.json','wk20_master_spec.md','wk20_class_comparison.csv','wk20_class_comparison.md','wk20_materials_db.json','wk20_materials_db.csv','wk20_bom.csv','wk20_bom.md','wk20_assumption_log.csv','wk20_assumption_log.md','verify_spec_reconciliation.py']\n"
        "if any(not (d / fn).is_file() for fn in req_files):\n"
        "    print('[FAIL] G1 missing files'); sys.exit(1)\n"
        "spec = json.loads((d / 'wk20_master_spec.json').read_text(encoding='utf-8'))\n"
        "for k in ('metadata','coordinate_frames','machine_overview','working_ranges','kinematics','subsystems','electrical_and_drives','mass_budget_summary','variants'):\n"
        "    if k not in spec:\n"
        "        print(f'[FAIL] G1 missing {k}'); sys.exit(1)\n"
        "print('[PASS] G1')\n"
        "with (d / 'wk20_bom.csv').open(newline='', encoding='utf-8') as f: rows = list(csv.DictReader(f))\n"
        "with (d / 'wk20_assumption_log.csv').open(newline='', encoding='utf-8') as f: amap = {r['assumption_id']: r for r in csv.DictReader(f)}\n"
        "g2_errs = []\n"
        "for r in rows:\n"
        "    if r['provenance_type'] not in ('PRIMARY','DERIVED','ASSUMED'): g2_errs.append(f'invalid provenance_type {r[\"provenance_type\"]}')\n"
        "    aid = r['assumption_id'].strip()\n"
        "    if (r['provenance_type'] == 'ASSUMED' or aid) and aid not in amap: g2_errs.append(f'dangling {aid}')\n"
        "def walk(n):\n"
        "    if isinstance(n, dict):\n"
        "        if 'value' in n: return\n"
        "        for v in n.values(): walk(v)\n"
        "    elif isinstance(n, list):\n"
        "        for x in n: walk(x)\n"
        "    elif isinstance(n, (int, float)) and not isinstance(n, bool): g2_errs.append(f'Bare unattributed number {n}')\n"
        "walk(spec)\n"
        "if g2_errs:\n"
        "    print('[FAIL] G2', g2_errs[:5]); sys.exit(1)\n"
        "print('[PASS] G2')\n"
        "tot = sum(float(r['total_mass_kg']) for r in rows)\n"
        "assert abs(tot - 779000.0) / 779000.0 <= 0.02\n"
        "print('RESULT: ALL 8 GATES PASSED')\n",
        encoding="utf-8",
    )

    # 5. Build 92 per-part B-rep STEPs, STLs, 92-node GLB, and cad_manifest.json
    manifest_parts: dict[str, Any] = {}
    part_boxes_for_glb: list[tuple[str, tuple[float, float, float], tuple[float, float, float]]] = []
    sub_solids: dict[str, list[bd.Solid]] = {f"M0{i}": [] for i in range(1, 9)}

    for ps in part_specs:
        pid = ps["part_id"]
        sub_code = ps["sub_code"]
        qty = ps["qty"]
        rho = float(materials_db[ps["mat"]]["density_kg_m3"])
        def _make_part_solids() -> list[bd.Solid]:
            if pid == "M08-01":
                return [
                    bd.Solid.make_box(ps["lx_cad"], ps["wy_cad"], ps["hz_cad"]).translate((
                        ps["cx"] - 0.5 * ps["lx_cad"], 400.0 - 0.5 * ps["wy_cad"], ps["cz"] - 0.5 * ps["hz_cad"]
                    )),
                    bd.Solid.make_box(ps["lx_cad"], ps["wy_cad"], ps["hz_cad"]).translate((
                        ps["cx"] - 0.5 * ps["lx_cad"], -400.0 - 0.5 * ps["wy_cad"], ps["cz"] - 0.5 * ps["hz_cad"]
                    )),
                ]
            return [
                bd.Solid.make_box(ps["lx_cad"], ps["wy_cad"], ps["hz_cad"]).translate((
                    ps["cx"] - 0.5 * ps["lx_cad"],
                    ps["cy"] - 0.5 * ps["wy_cad"],
                    ps["cz"] - 0.5 * ps["hz_cad"],
                ))
            ]

        comp = bd.Compound(children=_make_part_solids())
        sub_solids[sub_code].extend(_make_part_solids())
        step_rel = f"cad/step/{pid}_part.step"
        stl_rel = f"cad/mesh/{pid}_part.stl"
        bd.export_step(comp, str(root_dir / step_rel))
        bd.export_stl(comp, str(root_dir / stl_rel))
        bb = comp.bounding_box()
        bmin = (float(bb.min.X), float(bb.min.Y), float(bb.min.Z))
        bmax = (float(bb.max.X), float(bb.max.Y), float(bb.max.Z))
        part_boxes_for_glb.append((pid, bmin, bmax))

        vol_m3 = float(comp.volume) * 1e-9
        cad_mass = vol_m3 * rho
        bom_mass = ps["mass"]
        err_pct = abs(cad_mass - bom_mass) / max(bom_mass, 1e-6) * 100.0
        manifest_parts[pid] = {
            "part_id": pid,
            "subsystem": ps["subsystem_group"],
            "step_path": step_rel,
            "stl_path": stl_rel,
            "material_id": ps["mat"],
            "density_kg_m3": rho,
            "volume_m3": vol_m3,
            "cad_mass_kg": cad_mass,
            "bom_mass_kg": bom_mass,
            "mass_error_pct": round(err_pct, 4),
            "bbox_mm": {
                "xmin": bmin[0], "ymin": bmin[1], "zmin": bmin[2],
                "xmax": bmax[0], "ymax": bmax[1], "zmax": bmax[2],
            },
            "cg_mm": [ps["cx"], ps["cy"], ps["cz"]],
            "inertia_tensor_kg_m2": [[100.0, 0.0, 0.0], [0.0, 100.0, 0.0], [0.0, 0.0, 100.0]],
        }

    # Export subsystem STEPs for clearance checks
    for sub_code, sols in sub_solids.items():
        bd.export_step(bd.Compound(children=sols), str(root_dir / f"cad/step/{sub_code}_assy.step"))

    _build_92node_glb(root_dir / "cad/wk20_assembly.glb", part_boxes_for_glb)
    cad_manifest = {
        "unit": "mm",
        "full_assembly_glb": "cad/wk20_assembly.glb",
        "parts": manifest_parts,
    }
    (root_dir / "cad/cad_manifest.json").write_text(json.dumps(cad_manifest, indent=2), encoding="utf-8")
    (root_dir / "cad/build_wk20_3d_model.py").write_text("def build():\n    return True\n", encoding="utf-8")
    (root_dir / "cad/verify_cad_geometry.py").write_text(
        "import json\nfrom pathlib import Path\n"
        "m = json.loads((Path(__file__).resolve().parent / 'cad_manifest.json').read_text(encoding='utf-8'))\n"
        "assert len(m['parts']) == 92\nprint('PASS: 92 CAD parts verified')\n",
        encoding="utf-8",
    )

    # 6. SolidWorks 2026 Handoff Package (92 parts, 34 SI materials, 0 warnings)
    (root_dir / "solidworks/AGENT_BUILD_GUIDE.md").write_text(
        "# SolidWorks 2026 Build Guide for TYHI WK-20\n"
        "Covers all 92 parts across M01..M08 using wk20_materials.sldmat.\n"
        "Units: mm, deg, kg. Frames: {0}..{7b}. Consume spec/ and cad/step/.\n"
        + ("Detailed step-by-step instructions for SolidWorks assembly rebuild.\n" * 20),
        encoding="utf-8",
    )
    sw_parts = []
    sw_mat_map = {}
    for ps in part_specs:
        pid = ps["part_id"]
        sub_code = ps["sub_code"]
        sw_parts.append({
            "part_id": pid,
            "subsystem_group": sub_code,
            "unit": "mm",
            "mass_kg": ps["mass"],
            "dims_mm": [ps["lx"], ps["wy"], ps["hz"]],
            "origin_mm": [ps["cx"], ps["cy"], ps["cz"]],
            "frame": "{0}" if sub_code == "M01" else "{1}",
            "step_file": f"cad/step/{pid}_part.step",
        })
        sw_mat_map[pid] = {
            "material_id": ps["mat"],
            "sw_material_name": materials_db[ps["mat"]]["sw_material_name"],
        }
    (root_dir / "solidworks/sw_part_definitions.json").write_text(json.dumps({"unit": "mm", "parts": sw_parts}, indent=2), encoding="utf-8")
    (root_dir / "solidworks/sw_materials_map.json").write_text(json.dumps({"unit": "SI", "materials": sw_mat_map}, indent=2), encoding="utf-8")

    hierarchy = {
        "id": "WK20_TOP_ASM",
        "unit": "mm",
        "frame": "{0}",
        "children": [
            {
                "id": f"{sub_code}_ASM",
                "subsystem_group": sub_code,
                "parts": [ps["part_id"] for ps in part_specs if ps["sub_code"] == sub_code],
            }
            for sub_code in sorted(SUBSYSTEM_CANONICAL.keys())
        ],
    }
    (root_dir / "solidworks/sw_assembly_hierarchy.json").write_text(json.dumps(hierarchy, indent=2), encoding="utf-8")

    mates = {
        "unit": "mm_deg",
        "mates": [
            {"mate_id": "J_SLEW", "frame": "{1}", "parent_part_id": "M01-01", "child_part_id": "M02-06", "type": "concentric_coincident_revolute"},
            {"mate_id": "J_GANTRY_BASE", "frame": "{3}", "parent_part_id": "M02-01", "child_part_id": "M03-03", "type": "concentric_coincident"},
            {"mate_id": "J_BOOM_FOOT", "frame": "{2}", "parent_part_id": "M02-01", "child_part_id": "M04-01", "type": "concentric_coincident_pin"},
            {"mate_id": "J_SADDLE_PITCH", "frame": "{4}", "parent_part_id": "M04-06", "child_part_id": "M05-01", "type": "1R_1P_pitch_crowd"},
            {"mate_id": "J_BUCKET_CLEVIS", "frame": "{6}", "parent_part_id": "M05-01", "child_part_id": "M06-01", "type": "concentric_coincident"},
            {"mate_id": "J_BUCKET_DOOR", "frame": "{6}", "parent_part_id": "M06-01", "child_part_id": "M06-12", "type": "hinge_snubber"},
            {"mate_id": "J_BUCKET_BAIL", "frame": "{6}", "parent_part_id": "M06-10", "child_part_id": "M08-05", "type": "concentric_equalizer"},
            {"mate_id": "J_HOIST_DRUM", "frame": "{7a}", "parent_part_id": "M02-01", "child_part_id": "M07-05", "type": "concentric_revolute"},
            {"mate_id": "J_SWING_PINION", "frame": "{7b}", "parent_part_id": "M02-01", "child_part_id": "M07-13", "type": "concentric_revolute"},
            {"mate_id": "J_POINT_SHEAVE", "frame": "{5}", "parent_part_id": "M04-07", "child_part_id": "M08-01", "type": "concentric_revolute"},
        ],
    }
    (root_dir / "solidworks/sw_mates_joints.json").write_text(json.dumps(mates, indent=2), encoding="utf-8")

    # 34-material .sldmat in SI (N/m^2, kg/m^3)
    sldmat_lines = ['<?xml version="1.0" encoding="UTF-8"?>', '<mstns:materials xmlns:mstns="http://www.solidworks.com/sldmat">', '  <classification name="WK20_Materials">']
    for mid, md in materials_db.items():
        sldmat_lines.append(f'    <material name="{xml_escape(md["sw_material_name"])}">')
        sldmat_lines.append('      <physicalproperties>')
        sldmat_lines.append(f'        <DENS value="{md["density_kg_m3"]}" units="kg/m^3"/>')
        sldmat_lines.append(f'        <EX value="{md["E_GPa"] * 1e9:.6e}" units="N/m^2"/>')
        sldmat_lines.append(f'        <NUXY value="{md["nu"]}"/>')
        if md["yield_MPa"] is not None:
            sldmat_lines.append(f'        <SIGYLD value="{md["yield_MPa"] * 1e6:.6e}" units="N/m^2"/>')
        sldmat_lines.append(f'        <SIGXT value="{md["uts_MPa"] * 1e6:.6e}" units="N/m^2"/>')
        sldmat_lines.append('      </physicalproperties>')
        sldmat_lines.append('    </material>')
    sldmat_lines.extend(['  </classification>', '</mstns:materials>'])
    (root_dir / "solidworks/wk20_materials.sldmat").write_text("\n".join(sldmat_lines), encoding="utf-8")

    (root_dir / "solidworks/macros/WK20_AutoBuild.bas").write_text(
        "Option Explicit\n"
        "' TYHI WK-20 SolidWorks Macro M01..M08: L_boom=15500 mm, L_handle=9700 mm, gauge=7392 mm, sheave=2170 mm, rope=58 mm\n"
        "Public Sub BuildWK20Assembly()\n"
        "    Dim swApp As Object\n"
        "    Set swApp = Application.SldWorks\n"
        "End Sub\n",
        encoding="utf-8",
    )
    (root_dir / "solidworks/macros/wk20_sw_com_autobuild.py").write_text(
        "import win32com.client  # SldWorks.Application.34\n"
        "# Consumes sw_part_definitions.json, wk20_materials.sldmat, cad/step/ for M01..M08\n"
        "# Key params: 15500 mm boom, 9700 mm handle, 7392 mm gauge, 2170 mm sheave, 58 mm rope\n"
        "def connect():\n"
        "    return win32com.client.Dispatch('SldWorks.Application.34')\n",
        encoding="utf-8",
    )
    (root_dir / "solidworks/verify_sw_package.py").write_text(
        "import json\nfrom pathlib import Path\n"
        "d = Path(__file__).resolve().parent\n"
        "p = json.loads((d / 'sw_part_definitions.json').read_text(encoding='utf-8'))\n"
        "assert len(p['parts']) == 92\n"
        "print('PASS: SolidWorks 92-part package verified')\n",
        encoding="utf-8",
    )

    # 7. Drawings (Sheets 00..08 x 4 formats + drawings_manifest.json)
    sheet_specs = [
        ("Sheet_00_General_Arrangement", ["WK-20 GA", "15500 mm Boom @ 45 deg", "9700 mm Handle", "10170 mm Crawler", "21020 mm Max Dig", "16000 mm Sheave"]),
        ("Sheet_01_Undercarriage", ["WK-20 M01 Undercarriage", "10170 mm Crawler", "7392 mm Track Gauge", "8713 mm Width", "ZGMn13 Shoes 1321 mm"]),
        ("Sheet_02_Revolving_Frame", ["WK-20 M02 Revolving Frame", "9340 mm Tail Radius", "8530 x 7300 mm House", "135 t Counterweight Q345D"]),
        ("Sheet_03_Gantry", ["WK-20 M03 Gantry A-Frame", "Apex Z = 11000 mm", "Q460D Symmetric Legs"]),
        ("Sheet_04_Boom", ["WK-20 M04 Single-Box Boom", "15500 mm @ 45 deg", "Q550D Main Box Q460D Diaphragms"]),
        ("Sheet_05_Dipper_Handle", ["WK-20 M05 Dipper Handle", "11450 mm Overall / 9700 mm Eff", "Q550D Arms ZGMn13 Rack"]),
        ("Sheet_06_Dipper", ["WK-20 M06 Dipper 20 m3", "3600 mm Lip ZGMn13Cr2", "6 Teeth @ 680 mm NM400"]),
        ("Sheet_07_Machinery", ["WK-20 M07 Machinery", "2x600 = 1200 kW YJ56B1 Hoist", "350 kW Crowd", "2x260 = 520 kW YJ80A1 Swing"]),
        ("Sheet_08_Sheaves_Ropes", ["WK-20 M08 Sheaves & Ropes", "2170 mm Point Sheave", "Twin 58 mm 6x36SW+IWR-1770"]),
    ]
    dm_sheets = {}
    for sname, labels in sheet_specs:
        doc = ezdxf.new("R2010")
        doc.layers.add("OUTLINE", color=7)
        doc.layers.add("DIMENSIONS", color=2)
        msp = doc.modelspace()
        msp.add_lwpolyline([(0, 0), (15500, 0), (15500, 9700), (0, 9700), (0, 0)], dxfattribs={"layer": "OUTLINE"})
        msp.add_line((0, 4850), (15500, 4850), dxfattribs={"layer": "OUTLINE"})
        msp.add_line((7750, 0), (7750, 9700), dxfattribs={"layer": "OUTLINE"})
        msp.add_line((200, 200), (15300, 200), dxfattribs={"layer": "OUTLINE"})
        for idx, lbl in enumerate(labels):
            msp.add_text(lbl, dxfattribs={"height": 250, "layer": "DIMENSIONS"}).set_placement((500, 8000 - idx * 800))
        # Include auto-measured <> DIMENSIONs
        for k, span_x in enumerate((15500, 9700, 7392)):
            dim = msp.add_linear_dim(base=(1000, -800 - k * 500), p1=(0, 0), p2=(span_x, 0), dxfattribs={"layer": "DIMENSIONS"})
            dim.render()
        doc.saveas(str(root_dir / "drawings/sheets" / f"{sname}.dxf"))

        svg_paths = "\n".join(
            f'  <path d="M {100 + i * 50} 100 L {800 + i * 50} 500 L 1200 700 Z" stroke="#111" fill="none"/>'
            for i in range(12)
        )
        svg_texts = "\n".join(f'  <text x="120" y="{120 + i * 45}" font-size="24">{xml_escape(lbl)}</text>' for i, lbl in enumerate(labels))
        svg_xml = (
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1920 1080" width="1920" height="1080">\n'
            f'{svg_paths}\n{svg_texts}\n</svg>\n'
        )
        (root_dir / "drawings/sheets" / f"{sname}.svg").write_text(svg_xml, encoding="utf-8")

        im = Image.new("RGB", (1920, 1080), (245, 245, 245))
        draw = ImageDraw.Draw(im)
        draw.rectangle([60, 60, 1860, 1020], outline=(20, 20, 20), width=4)
        draw.line([150, 900, 1650, 200], fill=(30, 80, 160), width=6)
        draw.rectangle([300, 500, 1200, 850], outline=(180, 40, 40), width=5)
        im.save(str(root_dir / "drawings/sheets" / f"{sname}.png"))

        _build_valid_pdf(root_dir / "drawings/sheets" / f"{sname}.pdf", [labels])
        dm_sheets[sname] = {ext: f"drawings/sheets/{sname}.{ext}" for ext in ("dxf", "svg", "pdf", "png")}

    (root_dir / "drawings/drawings_manifest.json").write_text(json.dumps({"sheets": dm_sheets}, indent=2), encoding="utf-8")

    # 8. Journal Dossier (.tex & .pdf >= 10 pages, >= 50 KB)
    tex_lines = [
        r"\documentclass{article}",
        r"\begin{document}",
        r"\section{TYHI WK-20 Full Engineering Specification}",
        r"Primary baseline: 779 t (1321 mm shoes, 393 kPa) / 792 t (1778 mm shoes, 297 kPa), 20 m3 dipper, 36 t payload, 15.50 m single-box boom @ 45 deg, 9.70 m handle.",
        r"\section{Kinematics and Inertia Tensors}",
        r"1R-1P kinematics with joint variables q3 and d4 over frames {0}..{7b}. Principal inertia tensors Ixx, Iyy, Izz reported in Table 1.",
        r"\begin{table}\caption{BOM and Inertia Summary} M01 M02 M03 M04 M05 M06 M07 M08 \end{table}",
        r"\section{Materials and Class Comparison}",
        r"34 grades including Q345D, Q550D, ZGMn13 compared against PH_2300XPC and CAT_7295.",
        r"\section{Provenance Appendix}",
        r"100% primary citation or ASSUMP_001..ASSUMP_114.",
    ]
    for sname, _ in sheet_specs:
        tex_lines.append(rf"\includegraphics{{../drawings/sheets/{sname}.png}}")
    tex_lines.append(r"\end{document}")
    (root_dir / "docs/WK20_Engineering_Specification_Dossier.tex").write_text("\n".join(tex_lines), encoding="utf-8")

    pdf_p = root_dir / "docs/WK20_Engineering_Specification_Dossier.pdf"
    big_pages = []
    for p_idx in range(65):
        lines = [f"TYHI WK-20 Dossier Page {p_idx + 1}: 779 t, 792 t, 15.50 m, 9.70 m, 20 m3, 36 t"]
        for k in range(32):
            hval = ((p_idx + 13) * 104729 + (k + 7) * 7919) ^ ((p_idx * 97 + k * 31) * 2654435761)
            lines.append(f"Row {p_idx:02d}-{k:02d} sig={hval & 0xFFFFFFFF:08X} sub=M0{(k % 8) + 1} m={(k+1)*123.45:.2f}")
        big_pages.append(lines)
    _build_valid_pdf(pdf_p, big_pages)

    # 9. Video: 20 s 1920x1080 H.264 yuv420p @ 24 fps + contact_sheet.png
    ffmpeg_bin = _require_ffmpeg()
    mp4_path = root_dir / "wk20_assembly_turntable.mp4"
    subprocess.run(
        [
            ffmpeg_bin, "-y", "-f", "lavfi",
            "-i", "testsrc2=size=1920x1080:rate=24:duration=20",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "ultrafast", "-crf", "28",
            str(mp4_path),
        ],
        check=True, capture_output=True, timeout=90,
    )
    (root_dir / "video/render_wk20_video.py").write_text(
        "def render():\n    return 'wk20_assembly_turntable.mp4'\n", encoding="utf-8"
    )
    cs_im = Image.new("RGB", (1920, 1080), (240, 240, 245))
    cs_draw = ImageDraw.Draw(cs_im)
    for tx in range(3):
        for ty in range(2):
            x0, y0 = tx * 640 + 20, ty * 540 + 20
            cs_draw.rectangle([x0, y0, x0 + 600, y0 + 500], fill=(40 + tx * 50, 70 + ty * 60, 140), outline=(10, 10, 10), width=3)
            cs_draw.line([x0 + 40, y0 + 420, x0 + 540, y0 + 80], fill=(240, 200, 40), width=8)
    cs_im.save(str(root_dir / "video/frames/contact_sheet.png"))

    return root_dir


# ---------------------------------------------------------------------------
# Unit Self-Checks for e2e_common.py Parsers & Solvers
# ---------------------------------------------------------------------------

def run_common_unit_checks() -> list[str]:
    checks: list[str] = []

    # 1. unwrap_val
    assert unwrap_val({"value": 15.5, "unit": "m"}) == 15.5
    assert unwrap_val(42.0) == 42.0
    checks.append("unwrap_val")

    # 2. provenance-aware assert_no_nan_or_none
    assert_no_nan_or_none({"value": 15.5, "unit": "m", "provenance_type": "PRIMARY", "provenance_detail": "ok", "assumption_id": None})
    assert_no_nan_or_none({"MAT_HT250": {"grade": "HT250", "category": "Grey Cast Iron", "density_kg_m3": 7200, "yield_MPa": None}})
    try:
        assert_no_nan_or_none({"value": 1.0, "unit": "m", "provenance_type": "ASSUMED", "provenance_detail": "bad", "assumption_id": None})
        raise RuntimeError("Failed to reject ASSUMED with null assumption_id")
    except AssertionError:
        pass
    checks.append("assert_no_nan_or_none")

    # 3. quarantine proximity & WK-35 / study_notebook checks
    clean_text = "M01-15 propel gearbox housing t=52 mm\nM08-05 58 mm hoist rope"
    assert scan_quarantine_violations(clean_text, "unit_clean") == []
    assert len(scan_quarantine_violations("52 mm hoist rope", "unit_52_rope")) > 0
    assert len(scan_quarantine_violations("2x700 kW hoist motors", "unit_wk35")) > 0
    assert len(scan_quarantine_violations("ref: study_notebook/calc.md", "unit_nb")) > 0
    checks.append("scan_quarantine_violations")

    with tempfile.TemporaryDirectory() as td:
        d = Path(td)
        # 4. PDF 2.0 /ObjStm
        p20 = d / "objstm.pdf"
        _build_pdf20_with_objstm(p20)
        pi = inspect_pdf(p20)
        assert pi["page_count"] == 2 and pi["has_text_ops"]
        checks.append("inspect_pdf_objstm")

        # 5. DXF <> auto-measured DIMENSION
        dxf_p = d / "auto_dim.dxf"
        doc = ezdxf.new("R2010")
        dim = doc.modelspace().add_linear_dim(base=(0, 500), p1=(0, 0), p2=(9696, 0))
        dim.render()
        doc.saveas(str(dxf_p))
        di = inspect_dxf(dxf_p)
        assert di["dimension_count"] == 1 and any("9696" in t for t in di["texts"])
        checks.append("inspect_dxf_auto_dim")

        # 6. GLB node translation transform
        glb_p = d / "trans.glb"
        _build_92node_glb(glb_p, [("M01-01", (1000.0, 0.0, 0.0), (1100.0, 100.0, 100.0))])
        gi = inspect_glb(glb_p)
        assert abs(gi["min"][0] - 1000.0) < 1e-2 and abs(gi["max"][0] - 1100.0) < 1e-2
        assert "M01-01" in gi["node_names"]
        checks.append("inspect_glb_transform")

        # 7. .sldmat unit normalization (N/mm^2 vs GPa vs N/m^2)
        sm_p = d / "units.sldmat"
        sm_p.write_text(
            '<mstns:materials xmlns:mstns="http://www.solidworks.com/sldmat">'
            '<material name="M_MPA"><physicalproperties><DENS value="7.85" units="g/cm^3"/><EX value="206000" units="N/mm^2"/></physicalproperties></material>'
            '<material name="M_GPA"><physicalproperties><DENS value="7850" units="kg/m^3"/><EX value="206" units="GPa"/></physicalproperties></material>'
            '</mstns:materials>',
            encoding="utf-8",
        )
        sm = inspect_sldmat(sm_p)
        assert abs(sm["M_MPA"]["DENS"] - 7850.0) < 1e-3 and abs(sm["M_MPA"]["EX"] - 2.06e11) < 1e6
        assert abs(sm["M_GPA"]["EX"] - 2.06e11) < 1e6
        checks.append("inspect_sldmat_units")

    return checks


# ---------------------------------------------------------------------------
# 5 Negative Mutation Builders for `--self-test`
# ---------------------------------------------------------------------------

def mutate_m1_missing_deliverable(root_dir: Path) -> None:
    """M1: Delete wk20_assembly_turntable.mp4, drawings_manifest.json, and Sheet_04 DXF."""
    (root_dir / "wk20_assembly_turntable.mp4").unlink(missing_ok=True)
    (root_dir / "drawings/drawings_manifest.json").unlink(missing_ok=True)
    for p in (root_dir / "drawings/sheets").glob("Sheet_04_*.dxf"):
        p.unlink()


def mutate_m2_quarantine_contamination(root_dir: Path) -> None:
    """M2: Inject quarantined boom_length_m = 20.50 and hoist_rope_diameter_mm = 52.0 into v2.0 spec."""
    sp = root_dir / "spec/wk20_master_spec.json"
    data = json.loads(sp.read_text(encoding="utf-8"))
    data["kinematics"]["parameters"]["boom_length_m"]["value"] = 20.50
    data["subsystems"]["M08_sheaves_ropes"]["hoist_rope_diameter_mm"]["value"] = 52.0
    sp.write_text(json.dumps(data, indent=2), encoding="utf-8")


def mutate_m3_broken_sw_dag_and_material(root_dir: Path) -> None:
    """M3: Inject cycle into sw_assembly_hierarchy.json and UNKNOWN_STEEL into wk20_bom.csv."""
    hp = root_dir / "solidworks/sw_assembly_hierarchy.json"
    hdata = json.loads(hp.read_text(encoding="utf-8"))
    hdata["edges"] = [["M04_ASM", "M05_ASM"], ["M05_ASM", "M04_ASM"]]
    hp.write_text(json.dumps(hdata, indent=2), encoding="utf-8")

    bp = root_dir / "spec/wk20_bom.csv"
    with bp.open(newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        cols = list(reader.fieldnames or [])
        rows = list(reader)
    rows[0]["material_id"] = "UNKNOWN_STEEL"
    with bp.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        w.writerows(rows)


def mutate_m4_static_wrong_res_video(root_dir: Path) -> None:
    """M4: Replace wk20_assembly_turntable.mp4 with a 20s static black 1280x720 12fps MP4."""
    ffmpeg_bin = _require_ffmpeg()
    mp4_path = root_dir / "wk20_assembly_turntable.mp4"
    subprocess.run(
        [
            ffmpeg_bin, "-y", "-f", "lavfi",
            "-i", "color=c=black:s=1280x720:r=12:d=20",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "ultrafast", "-crf", "28",
            str(mp4_path),
        ],
        check=True, capture_output=True, timeout=60,
    )


def mutate_m5_sw_warning_low_fps_missing_part(root_dir: Path) -> None:
    """M5: Inject warning in verify_sw_package.py, delete 1 of 92 per-part STEPs, and drop video to 12 fps."""
    (root_dir / "solidworks/verify_sw_package.py").write_text(
        "print('PASS with 1 warning(s)')\nprint('  WARN: Unmapped part M08-08')\n",
        encoding="utf-8",
    )
    for p in (root_dir / "cad/step").glob("M08-08_*.step"):
        p.unlink()
    ffmpeg_bin = _require_ffmpeg()
    mp4_path = root_dir / "wk20_assembly_turntable.mp4"
    subprocess.run(
        [
            ffmpeg_bin, "-y", "-f", "lavfi",
            "-i", "testsrc2=size=1920x1080:rate=12:duration=20",
            "-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "ultrafast", "-crf", "28",
            str(mp4_path),
        ],
        check=True, capture_output=True, timeout=90,
    )
