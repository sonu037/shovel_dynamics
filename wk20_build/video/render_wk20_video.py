#!/usr/bin/env python3
"""
Render high-definition 1920x1080 3D CAD assembly, 360-degree turntable, and kinematic
simulation video for TYHI WK-20 (V1_AMLOHRI_2016) directly from all 92 STL meshes + specs.

Outputs:
  - wk20_build/wk20_assembly_turntable.mp4 (1920x1080, H.264 yuv420p, 24 fps, 21.0 s)
  - wk20_build/video/frames/keyframe_*.png
  - wk20_build/video/frames/contact_sheet.png (1920x1080 labeled 6-panel keyframe montage)
"""

from __future__ import annotations

import csv
import json
import math
import shutil
import subprocess
import time
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT_DIR = Path(__file__).resolve().parent.parent
SPEC_DIR = ROOT_DIR / "spec"
CAD_DIR = ROOT_DIR / "cad"
VIDEO_DIR = ROOT_DIR / "video"
FRAMES_DIR = VIDEO_DIR / "frames"

W, H = 1920, 1080
FPS = 24
TOTAL_FRAMES = 504  # 21.0 seconds >= 20.0 s

SUBSYSTEM_ORDER = [
    "M01_undercarriage_crawlers",
    "M02_revolving_frame_house",
    "M03_gantry",
    "M04_boom",
    "M05_dipper_handle",
    "M06_dipper_bucket",
    "M07_machinery_drives",
    "M08_sheaves_ropes",
]

SUBSYSTEM_RGB = {
    "M01_undercarriage_crawlers": np.array([72, 82, 96], dtype=np.float32),
    "M02_revolving_frame_house": np.array([218, 128, 32], dtype=np.float32),
    "M03_gantry": np.array([42, 92, 165], dtype=np.float32),
    "M04_boom": np.array([232, 134, 24], dtype=np.float32),
    "M05_dipper_handle": np.array([62, 114, 178], dtype=np.float32),
    "M06_dipper_bucket": np.array([175, 52, 42], dtype=np.float32),
    "M07_machinery_drives": np.array([44, 138, 92], dtype=np.float32),
    "M08_sheaves_ropes": np.array([120, 132, 146], dtype=np.float32),
}

SUBSYSTEM_LABELS = {
    "M01_undercarriage_crawlers": "M01 Undercarriage & Crawlers (224.5 t | 7.39 m Gauge)",
    "M02_revolving_frame_house": "M02 Revolving Frame, Ballast & House (343.0 t | 9.34 m R)",
    "M03_gantry": "M03 Gantry A-Frame & Equalizer (21.9 t | Apex Z = 11.00 m)",
    "M04_boom": "M04 Single-Box Boom (44.1 t | 15.50 m @ 45 deg)",
    "M05_dipper_handle": "M05 Twin-Arm Dipper Handle (26.4 t | 9.70 m Eff / 11.45 m)",
    "M06_dipper_bucket": "M06 Cast-Lip Dipper (37.6 t | 20 m3 / 36 t Rated)",
    "M07_machinery_drives": "M07 Hoist / Crowd / Swing Drives (68.4 t | 2,070 kW)",
    "M08_sheaves_ropes": "M08 Sheaves & Ropes (13.0 t | Z = 16.00 m / 58 mm Rope)",
}

STL_DTYPE = np.dtype([("normal", "<3f4"), ("verts", "<9f4"), ("attr", "<u2")])


def _find_ffmpeg() -> str:
    found = shutil.which("ffmpeg")
    if found:
        return found
    fallback = Path(r"C:\Program Files\Tecplot\Tecplot 360 EX 2024 R1\bin\ffmpeg.exe")
    if fallback.exists():
        return str(fallback)
    raise FileNotFoundError("ffmpeg executable not found on PATH or Tecplot bin directory.")


def _load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf" if bold else r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arialbd.ttf" if bold else r"C:\Windows\Fonts\arial.ttf",
        r"C:\Windows\Fonts\calibrib.ttf" if bold else r"C:\Windows\Fonts\calibri.ttf",
    ]
    for c in candidates:
        p = Path(c)
        if p.exists():
            return ImageFont.truetype(str(p), size=size)
    return ImageFont.load_default()


def _load_stl_meshes() -> tuple[list[dict[str, Any]], dict[str, Any]]:
    ms = json.loads((SPEC_DIR / "wk20_master_spec.json").read_text(encoding="utf-8"))
    cad_manifest = json.loads((CAD_DIR / "cad_manifest.json").read_text(encoding="utf-8"))
    with open(SPEC_DIR / "wk20_bom.csv", encoding="utf-8", newline="") as f:
        bom = list(csv.DictReader(f))

    sub_rank = {k: i for i, k in enumerate(SUBSYSTEM_ORDER)}
    meshes: list[dict[str, Any]] = []
    for idx, row in enumerate(bom):
        pid = row["part_id"]
        sub = row["subsystem_group"]
        stl_path = ROOT_DIR / cad_manifest["parts"][pid]["stl_path"]
        raw = stl_path.read_bytes()
        tris = np.frombuffer(raw[84:], dtype=STL_DTYPE)["verts"].reshape(-1, 3, 3).astype(np.float32)
        if len(tris) == 0:
            continue
        # Subdivide oversized planar box triangles (> 2200 mm edge) so Painter's sort never mis-orders intersections
        for _ in range(2):
            edges = np.maximum(
                np.linalg.norm(tris[:, 1] - tris[:, 0], axis=1),
                np.maximum(
                    np.linalg.norm(tris[:, 2] - tris[:, 1], axis=1),
                    np.linalg.norm(tris[:, 0] - tris[:, 2], axis=1),
                ),
            )
            big = edges > 2200.0
            if not np.any(big):
                break
            bt = tris[big]
            m01 = 0.5 * (bt[:, 0] + bt[:, 1])
            m12 = 0.5 * (bt[:, 1] + bt[:, 2])
            m20 = 0.5 * (bt[:, 2] + bt[:, 0])
            c0 = np.stack([bt[:, 0], m01, m20], axis=1)
            c1 = np.stack([m01, bt[:, 1], m12], axis=1)
            c2 = np.stack([m20, m12, bt[:, 2]], axis=1)
            c3 = np.stack([m01, m12, m20], axis=1)
            tris = np.concatenate([tris[~big], c0, c1, c2, c3], axis=0)
        v0 = tris[:, 0, :]
        e1 = tris[:, 1, :] - v0
        e2 = tris[:, 2, :] - v0
        normals = np.cross(e1, e2)
        n_len = np.linalg.norm(normals, axis=1, keepdims=True)
        n_len = np.where(n_len < 1e-9, 1.0, n_len)
        normals = normals / n_len

        base_rgb = SUBSYSTEM_RGB[sub].copy()
        # Subtle deterministic tone modulation across part_id so adjacent components separate cleanly
        shade = 0.88 + 0.22 * ((idx % 5) / 4.0)
        rgb = np.clip(base_rgb * shade, 20.0, 245.0).astype(np.float32)

        meshes.append({
            "part_id": pid,
            "sub": sub,
            "sub_idx": sub_rank[sub],
            "verts": tris,
            "normals": normals,
            "rgb": rgb,
        })
    return meshes, ms


def _rotate_y_about(pts: np.ndarray, origin: np.ndarray, ang_rad: float, vec_only: bool = False) -> np.ndarray:
    c, s = math.cos(ang_rad), math.sin(ang_rad)
    rel = pts if vec_only else (pts - origin)
    out = rel.copy()
    out[..., 0] = rel[..., 0] * c + rel[..., 2] * s
    out[..., 2] = -rel[..., 0] * s + rel[..., 2] * c
    return out if vec_only else (out + origin)


def _rotate_z_about_origin(pts: np.ndarray, ang_rad: float) -> np.ndarray:
    c, s = math.cos(ang_rad), math.sin(ang_rad)
    out = pts.copy()
    out[..., 0] = pts[..., 0] * c - pts[..., 1] * s
    out[..., 1] = pts[..., 0] * s + pts[..., 1] * c
    return out


def _transform_part_geometry(
    mesh: dict[str, Any],
    z_drop_mm: float,
    q1_rad: float,
    q3_rad: float,
    d4_delta_mm: float,
) -> tuple[np.ndarray, np.ndarray]:
    """Apply assembly drop-in (+Z) or 1R-1P + swing rigid-body kinematics to a mesh."""
    verts = mesh["verts"]
    norms = mesh["normals"]
    sub = mesh["sub"]
    pid = mesh["part_id"]

    # Fast path when no articulation and no drop offset
    if z_drop_mm == 0.0 and q1_rad == 0.0 and q3_rad == 0.0 and d4_delta_mm == 0.0:
        return verts, norms

    v = verts.copy()
    n = norms.copy()

    # Articulation in upper works frame before slew
    if sub == "M01_undercarriage_crawlers":
        if z_drop_mm != 0.0:
            v[..., 2] += z_drop_mm
        return v, n

    # Crowd + pitch articulation around shipper shaft {4} = (8365, 0, 8905) mm
    shipper = np.array([8365.0, 0.0, 8905.0], dtype=np.float32)
    if (q3_rad != 0.0 or d4_delta_mm != 0.0) and (
        sub in ("M05_dipper_handle", "M06_dipper_bucket") or pid in ("M08-03", "M08-04", "M08-08")
    ):
        if d4_delta_mm != 0.0:
            v[..., 0] += d4_delta_mm
        if q3_rad != 0.0:
            v = _rotate_y_about(v, shipper, q3_rad, vec_only=False)
            n = _rotate_y_about(n, shipper, q3_rad, vec_only=True)

    if z_drop_mm != 0.0:
        v[..., 2] += z_drop_mm

    if q1_rad != 0.0:
        v = _rotate_z_about_origin(v, q1_rad)
        n = _rotate_z_about_origin(n, q1_rad)

    return v, n


def _smoothstep(edge0: float, edge1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - edge0) / max(edge1 - edge0, 1e-9)))
    return t * t * (3.0 - 2.0 * t)


def _frame_schedule(f_idx: int) -> dict[str, Any]:
    """
    Determine animation parameters for frame f_idx in [0 .. TOTAL_FRAMES-1]:
      - Act 1 (0..167, 0.0..7.0 s): Progressive 8-subsystem CAD assembly with smooth zoom-out
      - Act 2 (168..359, 7.0..15.0 s): Full 360-degree isometric turntable inspection
      - Act 3 (360..503, 15.0..21.0 s): Live 1R-1P crowd/pitch + swing slew kinematics
    """
    if f_idx < 168:
        # Each of the 8 subsystems docks in 21 frames (0.875 s each); M01 rests firmly on grade Z=0
        active_stage = min(7, f_idx // 21)
        local_u = (f_idx % 21) / 20.0
        drop_u = 1.0 - _smoothstep(0.0, 0.85, local_u)
        z_drops = {i: 0.0 for i in range(8)}
        visible_max = active_stage
        z_drops[active_stage] = 0.0 if active_stage == 0 else (3800.0 * drop_u)

        # Smooth camera orbit & zoom tightly onto M01 early -> full WK-20 by end of Act 1
        p = f_idx / 167.0
        az_deg = -54.0 + 48.0 * p
        el_deg = 22.0 - 4.0 * math.sin(math.pi * p)
        zoom_u = _smoothstep(0.0, 1.0, p)
        target = np.array([
            0.0 * (1.0 - zoom_u) + 3800.0 * zoom_u,
            0.0,
            1100.0 * (1.0 - zoom_u) + 7400.0 * zoom_u,
        ], dtype=np.float32)
        cam_dist = 23500.0 * (1.0 - zoom_u) + 46500.0 * zoom_u
        q1_deg = 0.0
        q3_deg = 0.0
        d4_delta = 0.0
        phase_title = f"ACT 1: PROGRESSIVE CAD ASSEMBLY ({active_stage + 1}/8)"
        status_line = SUBSYSTEM_LABELS[SUBSYSTEM_ORDER[active_stage]]
    elif f_idx < 360:
        p = (f_idx - 168) / (360 - 168)
        visible_max = 7
        z_drops = {i: 0.0 for i in range(8)}
        az_deg = -6.0 + 360.0 * p
        el_deg = 17.0 + 7.0 * math.sin(2.0 * math.pi * p)
        target = np.array([3800.0, 0.0, 7400.0], dtype=np.float32)
        cam_dist = 46500.0 - 2000.0 * math.sin(math.pi * p)
        q1_deg = 0.0
        q3_deg = 0.0
        d4_delta = 0.0
        phase_title = "ACT 2: 360-DEGREE FULL-ASSEMBLY TURNTABLE"
        status_line = f"Complete 92-Part B-Rep CAD | Azimuth {int(round((az_deg + 360.0) % 360.0)):03d} deg | Mass 778,650 kg"
    else:
        p = (f_idx - 360) / (TOTAL_FRAMES - 360 - 1)
        visible_max = 7
        z_drops = {i: 0.0 for i in range(8)}
        az_deg = -40.0 + 32.0 * math.sin(math.pi * p)
        el_deg = 16.0
        target = np.array([4200.0, 0.0, 7400.0], dtype=np.float32)
        cam_dist = 46800.0
        # Smooth dig -> hoist pitch -> swing -> return cycle
        q1_deg = 24.0 * _smoothstep(0.35, 0.72, p) * (1.0 - _smoothstep(0.75, 0.98, p))
        q3_deg = -14.0 * math.sin(math.pi * p)
        d4_delta = 1400.0 * math.sin(2.0 * math.pi * p)
        phase_title = "ACT 3: 1R-1P KINEMATICS (SLEW q1, PITCH q3, CROWD d4)"
        status_line = f"q1={q1_deg:+5.1f} deg | q3={q3_deg:+5.1f} deg | Crowd d4={6500.0 + d4_delta:,.0f} mm (L56 >= 1,851 mm)"

    return {
        "visible_max": visible_max,
        "z_drops": z_drops,
        "az_deg": az_deg,
        "el_deg": el_deg,
        "target": target,
        "cam_dist": cam_dist,
        "q1_rad": math.radians(q1_deg),
        "q3_rad": math.radians(q3_deg),
        "d4_delta_mm": d4_delta,
        "phase_title": phase_title,
        "status_line": status_line,
    }


def _project_points(
    pts: np.ndarray,
    target: np.ndarray,
    cam_right: np.ndarray,
    cam_up: np.ndarray,
    cam_out: np.ndarray,
    cam_dist: float,
    focal_px: float,
) -> tuple[np.ndarray, np.ndarray]:
    rel = pts - target
    depth_out = rel @ cam_out  # larger => closer to camera
    z_cam = np.maximum(1500.0, cam_dist - depth_out)
    scale = focal_px / z_cam
    sx = (W * 0.5) + (rel @ cam_right) * scale
    sy = (H * 0.53) - (rel @ cam_up) * scale
    return np.stack([sx, sy], axis=-1), depth_out


def _render_frame(
    f_idx: int,
    meshes: list[dict[str, Any]],
    fonts: tuple[Any, Any, Any],
    summary_str: str,
) -> Image.Image:
    sched = _frame_schedule(f_idx)
    az = math.radians(sched["az_deg"])
    el = math.radians(sched["el_deg"])
    cam_out = np.array([math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)], dtype=np.float32)
    view_dir = -cam_out
    world_up = np.array([0.0, 0.0, 1.0], dtype=np.float32)
    cam_right = np.cross(view_dir, world_up)
    cam_right = cam_right / np.linalg.norm(cam_right)
    cam_up = np.cross(cam_right, view_dir)

    key_light = (0.45 * cam_right + 0.65 * cam_up + 0.60 * cam_out)
    key_light /= np.linalg.norm(key_light)
    fill_light = (-0.55 * cam_right + 0.20 * cam_up + 0.45 * cam_out)
    fill_light /= np.linalg.norm(fill_light)

    target = sched["target"]
    cam_dist = float(sched["cam_dist"])
    focal_px = 1.65 * H

    # Crisp light engineering studio backdrop
    im = Image.new("RGB", (W, H), (236, 240, 246))
    draw = ImageDraw.Draw(im)

    # 1. Draw subtle 3D perspective studio ground grid at Z = 0
    grid_vals = np.arange(-16000.0, 24001.0, 2000.0, dtype=np.float32)
    grid_lines: list[np.ndarray] = []
    for x in grid_vals:
        grid_lines.append(np.array([[x, -14000.0, 0.0], [x, 14000.0, 0.0]], dtype=np.float32))
    for y in np.arange(-14000.0, 14001.0, 2000.0, dtype=np.float32):
        grid_lines.append(np.array([[-16000.0, y, 0.0], [24000.0, y, 0.0]], dtype=np.float32))
    g_pts, _ = _project_points(np.stack(grid_lines, axis=0).reshape(-1, 3), target, cam_right, cam_up, cam_out, cam_dist, focal_px)
    g_segs = g_pts.reshape(-1, 2, 2)
    for seg in g_segs:
        draw.line([(float(seg[0, 0]), float(seg[0, 1])), (float(seg[1, 0]), float(seg[1, 1]))], fill=(214, 222, 232), width=1)

    # Soft ground contact shadow footprint under M01 crawler footprint
    sh_pts_3d = np.array([
        [-5800.0, -4900.0, 5.0],
        [5800.0, -4900.0, 5.0],
        [5800.0, 4900.0, 5.0],
        [-5800.0, 4900.0, 5.0],
    ], dtype=np.float32)
    sh_2d, _ = _project_points(sh_pts_3d, target, cam_right, cam_up, cam_out, cam_dist, focal_px)
    draw.polygon([(float(p[0]), float(p[1])) for p in sh_2d], fill=(196, 204, 216))

    # 2. Gather front-facing triangles across visible subsystems
    proj_batches: list[np.ndarray] = []
    depth_batches: list[np.ndarray] = []
    color_batches: list[np.ndarray] = []

    vis_max = sched["visible_max"]
    z_drops = sched["z_drops"]
    for m in meshes:
        s_idx = m["sub_idx"]
        if s_idx > vis_max:
            continue
        v3, n3 = _transform_part_geometry(
            m,
            z_drops[s_idx],
            sched["q1_rad"],
            sched["q3_rad"],
            sched["d4_delta_mm"],
        )
        # Back-face culling in camera direction
        cam_dot = n3 @ cam_out
        mask = cam_dot > -0.02
        if not np.any(mask):
            continue
        v_vis = v3[mask]
        n_vis = n3[mask]

        # Project vertices to screen 2D + depth
        p2, d_verts = _project_points(v_vis.reshape(-1, 3), target, cam_right, cam_up, cam_out, cam_dist, focal_px)
        tri_2d = p2.reshape(-1, 3, 2)
        tri_depth = d_verts.reshape(-1, 3).mean(axis=1)

        # Lambertian two-light shading
        l1 = np.maximum(0.0, n_vis @ key_light)
        l2 = np.maximum(0.0, n_vis @ fill_light)
        lum = np.clip(0.32 + 0.56 * l1 + 0.20 * l2, 0.25, 1.05)[:, None]
        # Highlight active arriving subsystem slightly during Act 1
        tint = m["rgb"][None, :] * (1.10 if (f_idx < 168 and s_idx == vis_max) else 1.0)
        cols = np.clip(tint * lum, 18.0, 252.0).astype(np.uint8)

        proj_batches.append(tri_2d)
        depth_batches.append(tri_depth)
        color_batches.append(cols)

    if proj_batches:
        all_tri = np.concatenate(proj_batches, axis=0)
        all_depth = np.concatenate(depth_batches, axis=0)
        all_cols = np.concatenate(color_batches, axis=0)

        # Painter's algorithm: far -> near
        order = np.argsort(all_depth, kind="quicksort")
        sorted_tri = np.rint(all_tri[order]).astype(np.int32)
        sorted_cols = all_cols[order]

        # Draw shaded 3D triangles cleanly onto PIL framebuffer
        poly_fn = draw.polygon
        tri_list = sorted_tri.tolist()
        col_list = [tuple(c) for c in sorted_cols.tolist()]
        for pts, col in zip(tri_list, col_list):
            poly_fn([tuple(pts[0]), tuple(pts[1]), tuple(pts[2])], fill=col)

    # 3. Crisp Engineering HUD Overlays (Top title strip + bottom progress/telemetry bar)
    f_title, f_sub, f_sm = fonts
    draw.rectangle([0, 0, W, 68], fill=(15, 23, 42))
    draw.text((28, 12), "TAIYUAN HEAVY INDUSTRY (TYHI / TZ) WK-20 (V1_AMLOHRI_2016) — 92-PART B-REP CAD BUILD", font=f_title, fill=(248, 250, 252))
    draw.text((28, 41), summary_str, font=f_sm, fill=(148, 163, 184))
    draw.text((W - 28, 20), f"t = {f_idx / FPS:04.1f} s / {TOTAL_FRAMES / FPS:04.1f} s", font=f_sub, fill=(245, 158, 11), anchor="ra")

    draw.rectangle([0, H - 58, W, H], fill=(15, 23, 42))
    draw.text((28, H - 46), sched["phase_title"], font=f_sub, fill=(245, 158, 11))
    draw.text((28, H - 22), sched["status_line"], font=f_sm, fill=(226, 232, 240))

    # Subsystem completion pills on bottom-right
    pill_x = W - 28 - 8 * 48
    for i in range(8):
        x0 = pill_x + i * 48
        active = i <= sched["visible_max"]
        fill_p = tuple(int(c) for c in SUBSYSTEM_RGB[SUBSYSTEM_ORDER[i]]) if active else (51, 65, 85)
        draw.rectangle([x0, H - 42, x0 + 42, H - 16], fill=fill_p, outline=(203, 213, 225) if active else (71, 85, 105))
        draw.text((x0 + 21, H - 29), f"M0{i+1}", font=f_sm, fill=(255, 255, 255), anchor="mm")

    return im


def _build_contact_sheet(keyframes: list[tuple[str, Image.Image]], out_path: Path, fonts: tuple[Any, Any, Any]) -> None:
    """Arrange 6 rendered 1080p keyframes into a crisp 1920x1080 3x2 labeled contact sheet."""
    sheet = Image.new("RGB", (W, H), (240, 244, 248))
    draw = ImageDraw.Draw(sheet)
    _, f_sub, f_sm = fonts

    draw.rectangle([0, 0, W, 56], fill=(15, 23, 42))
    draw.text((28, 14), "TYHI WK-20 (V1_AMLOHRI_2016) — 92-PART ASSEMBLY, TURNTABLE & KINEMATICS KEYFRAME SHEET", font=f_sub, fill=(248, 250, 252))

    tile_w, tile_h = 612, 468
    margin_x, top_y, gap_x, gap_y = 24, 76, 18, 28
    for idx, (caption, frame_im) in enumerate(keyframes[:6]):
        col = idx % 3
        row = idx // 3
        x0 = margin_x + col * (tile_w + gap_x)
        y0 = top_y + row * (tile_h + gap_y)
        thumb = frame_im.resize((tile_w, tile_h - 32), Image.Resampling.LANCZOS)
        sheet.paste(thumb, (x0, y0))
        draw.rectangle([x0, y0, x0 + tile_w, y0 + tile_h], outline=(51, 65, 85), width=2)
        draw.rectangle([x0, y0 + tile_h - 32, x0 + tile_w, y0 + tile_h], fill=(30, 41, 59))
        draw.text((x0 + 12, y0 + tile_h - 16), caption, font=f_sm, fill=(248, 250, 252), anchor="lm")

    sheet.save(str(out_path))


def main() -> None:
    t0 = time.time()
    FRAMES_DIR.mkdir(parents=True, exist_ok=True)
    for stale in FRAMES_DIR.glob("*.png"):
        stale.unlink()

    meshes, ms = _load_stl_meshes()
    ov = ms["machine_overview"]
    m04 = ms["subsystems"]["M04_boom"]
    m05 = ms["subsystems"]["M05_dipper_handle"]
    m08 = ms["subsystems"]["M08_sheaves_ropes"]
    summary_str = (
        f"779 t ({ms['subsystems']['M01_undercarriage_crawlers']['shoe_width_std_mm']['value']} mm) / "
        f"792 t ({ms['subsystems']['M01_undercarriage_crawlers']['shoe_width_wide_mm']['value']} mm)  |  "
        f"{int(round(float(ov['dipper_capacity_rated_m3']['value'])))} m3 / {int(round(float(ov['rated_payload_kg']['value'])/1000.0))} t  |  "
        f"Boom {float(m04['boom_length_m']['value']):.2f} m @ 45 deg  |  "
        f"Handle {float(m05['effective_length_m']['value']):.2f}/{float(m05['overall_length_m']['value']):.2f} m  |  "
        f"Hoist {int(round(float(m08['hoist_rope_diameter_mm']['value'])))} mm"
    )
    fonts = (_load_font(22, bold=True), _load_font(18, bold=True), _load_font(14, bold=False))

    ffmpeg_bin = _find_ffmpeg()
    mp4_path = ROOT_DIR / "wk20_assembly_turntable.mp4"
    ffmpeg_log = FRAMES_DIR / "ffmpeg_encode.log"
    cmd = [
        ffmpeg_bin, "-y", "-loglevel", "warning",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "fast", "-crf", "20",
        "-movflags", "+faststart",
        str(mp4_path),
    ]
    log_fh = open(ffmpeg_log, "wb")
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=log_fh)
    assert proc.stdin is not None

    key_indices = {
        0: "01. Act 1 Start — M01 Undercarriage & Crawlers (t=0.0 s)",
        63: "02. Act 1 Mid — M01..M04 Deck, Gantry & Boom (t=2.6 s)",
        147: "03. Act 1 Done — All 8 Subsystems Locked (t=6.1 s)",
        240: "04. Act 2 Orbit — 360 Turntable Quarter View (t=10.0 s)",
        312: "05. Act 2 Rear — Tail Counterweight & Gantry (t=13.0 s)",
        450: "06. Act 3 Kinematics — Live Slew & Crowd Stroke (t=18.8 s)",
    }
    captured: list[tuple[str, Image.Image]] = []

    print(f"Rendering {TOTAL_FRAMES} frames ({TOTAL_FRAMES / FPS:.1f} s @ {FPS} fps, {W}x{H}) from {len(meshes)} STL meshes...")
    for f_idx in range(TOTAL_FRAMES):
        im = _render_frame(f_idx, meshes, fonts, summary_str)
        proc.stdin.write(im.tobytes())
        if f_idx in key_indices:
            kf_path = FRAMES_DIR / f"keyframe_{len(captured)+1:02d}_f{f_idx:03d}.png"
            im.save(str(kf_path))
            captured.append((key_indices[f_idx], im.copy()))
        if f_idx % 84 == 0:
            print(f"  Frame {f_idx:3d}/{TOTAL_FRAMES} ({time.time() - t0:.1f}s elapsed)")

    proc.stdin.close()
    ret = proc.wait(timeout=60)
    log_fh.close()
    if ret != 0:
        err_msg = ffmpeg_log.read_text(encoding="utf-8", errors="replace")
        raise RuntimeError(f"ffmpeg failed (exit={ret}): {err_msg}")

    _build_contact_sheet(captured, FRAMES_DIR / "contact_sheet.png", fonts)
    print(f"Rendered {mp4_path.name} ({mp4_path.stat().st_size:,} bytes) + contact_sheet.png in {time.time() - t0:.1f}s.")


if __name__ == "__main__":
    main()
