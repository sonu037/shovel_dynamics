"""Rough check of the shipper shaft position along the boom from site photo IMG20261008125059 (one oblique view, front-left).

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: measure the dipper from the site photos before refitting).
The photo shows the whole front end; the dipper is seen from the front only, so its side profile cannot be measured. What can be
checked is where the saddle (on the shipper shaft) sits between the boom foot and the boom-point sheave.

Points were read by eye from gridded full-resolution crops (pixel coordinates of the EXIF-upright 6144 x 8192 image):
  F  boom foot, near-side pin end          (2875, 4785)   uncertain: the foot is partly hidden
  S  boom-point sheave, near disc centre   (3928, 2850)
  O  near saddle centre (on the shaft)     (3250, 3930)   +/- 50 px
Local image scales, also read by eye:
  at the sheave: its vertical diameter, 390 px for 2170 mm (V)               -> 180 px/m
  near the house front: house top to ground at the near front corner, 1025 px for 7300 mm (V) -> 140 px/m
The far end of the boom (sheave) is nearer the camera, so the image magnifies it; a one-dimensional perspective map along the
boom, u(s) = A s / (1 + c s), with u'(L) / u'(0) = k (the scale ratio between the ends), undoes that. Lateral offsets of the
picked points from the machine's centre plane (near-side foot pin, near saddle, near sheave disc) are not corrected; together
with the picking they make this a rough check (about +/- 1 m), not a measurement.

Run: python -I fit/photo_check_shipper.py   (prints the result; numbers quoted in notes/front_end_fit_notes.md)
"""
import math

F, S, O = (2875.0, 4785.0), (3928.0, 2850.0), (3250.0, 3930.0)
L = 15500.0                                   # boom length, foot pin to sheave centre, mm (V)
foot_up, sheave_up = 3955.0, 14915.0          # heights from the V boom geometry used by the CAD (Geometry())


def frac_along(o):
    """fraction of the image boom line F->S at the projection of point o"""
    dx, dy = S[0] - F[0], S[1] - F[1]
    return ((o[0] - F[0]) * dx + (o[1] - F[1]) * dy) / (dx * dx + dy * dy)


def frac_height(o):
    """fraction by image height between F and S"""
    return (F[1] - o[1]) / (F[1] - S[1])


def undo_perspective(t, k):
    """boom fraction s/L from the image fraction t, for an end-to-end scale ratio k = scale(S) / scale(F)"""
    b = 1 / math.sqrt(k) - 1                  # c L
    return t / ((1 + b) - b * t)


rows = []
for name, t in (("projection on the boom line", frac_along(O)), ("image height", frac_height(O))):
    for k in (1.0, 180 / 140, 1.45):
        rows.append((name, t, k, undo_perspective(t, k) * L))
print("method | image fraction | scale ratio k | shaft along the boom, mm")
for r in rows:
    print(f"{r[0]} | {r[1]:.3f} | {r[2]:.2f} | {r[3]:.0f}")
vals = [r[3] for r in rows if r[2] != 1.0]
print(f"with perspective (k 1.29 to 1.45): {min(vals):.0f} to {max(vals):.0f} mm; v04 5500 mm, fit A1 8675 mm")
