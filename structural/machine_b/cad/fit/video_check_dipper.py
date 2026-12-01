"""Check of the site videos for views of the WK-20 dipper (2026-12-01).

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: check the videos for side-on views of the dipper).

All 20 site videos in reference/Photos_and_Videos (main checkout) were sampled at 6 evenly spaced frames each. Only
VID20261008125835 (12.7 s, filmed from a vehicle) shows a shovel's front end: the machine faces the camera with the dipper
raised, so the dipper is seen from the front, never side-on. The house carries the marking "23" (photo IMG20261008125059 shows a
machine marked TZ-2), so it is probably another shovel of the same type at the mine. The other clips show drive cabinets, the
hoist drum, a haul truck, the guest house and the campus.

From the front view (frame at 2.2 s, 1080 x 1920, read by eye on a 2x enlargement of the crop x 370-760, y 360-760):
  7 teeth with 6 lip shrouds between them, as in the CAD (A_teeth_n = 7, 6 shrouds); a full-width bail with one equalizer on top,
  pinned on the dipper side walls, as in the CAD.
  Span of the tooth centres over the spacing of the bail pins (scale-free in a front view): compared below with the CAD.

Frame extraction (ffmpeg shipped with Tecplot on this computer):
  ffmpeg -ss 2.2 -i VID20261008125835.mp4 -frames:v 1 f_2.2.png
Run: python -I fit/video_check_dipper.py
"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
p = json.load(open(os.path.join(HERE, "..", "params", "wk20_envelope_params_v04.json"), encoding="utf-8"))
v = {k: e["value"] for g in ("A", "V") for k, e in p[g].items() if isinstance(e, dict) and "value" in e}

W = v["A_dip_wid"] / 2; n = int(v["A_teeth_n"])
span_cad = (n - 1) * 2 * W / n                                   # tooth centres, first to last (teeth at pitch 2W/n)
pins_cad = 2 * (W + v["A_bail_gap"] + v["A_bail_arm_t"] / 2)     # bail arm centres at the side pins
# video, pixel x of the enlarged crop: first and last tooth centre, left and right bail pin centre (read by eye, +/- 10 px)
teeth_px, pins_px = (120, 580), (55, 585)
r_vid = (teeth_px[1] - teeth_px[0]) / (pins_px[1] - pins_px[0])
r_cad = span_cad / pins_cad
err = (10 * 2 / (teeth_px[1] - teeth_px[0]) + 10 * 2 / (pins_px[1] - pins_px[0])) * r_vid
print(f"CAD: tooth span {span_cad:.0f} mm, bail pin spacing {pins_cad:.0f} mm, ratio {r_cad:.3f}")
print(f"video: ratio {r_vid:.3f} +/- {err:.3f} (picking); difference {100 * (r_vid / r_cad - 1):+.1f} %")
