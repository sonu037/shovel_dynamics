# WK-20 front end fitted to the OEM working ranges (2026-12-01)

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: fit the front end before any stress analysis).
Numbers below come from `fit/front_end_fit.md` and `fit/front_end_fit.json`, made by `fit/fit_front_end.ps1`.
The CAD model is **not** rebuilt with the fitted values yet; v04 is unchanged (see "Code changes").

## Why

The front-end sizes that are not on the spec sheet are assumed (A values). Before the fit they missed the six working ranges on the
NCL spec sheet (V) by up to 3.3 m (floor-level radius). Boom and handle moments scale with these sizes, so stresses computed on
them would be wrong by a similar factor.

## Method

- The six spec ranges are computed by the build script's own geometry (`WorkingRanges`): maximum digging radius, maximum height
  of cut, floor-level radius, maximum dumping radius, maximum dumping height (door open), dumping radius at maximum height.
  The fit compiles the same C# code, so fit and CAD cannot disagree.
- Definitions (A, not stated on the spec sheet):
  - digging radius and height are measured to the tooth tip;
  - the floor-level radius is the tooth tip on the floor at full crowd;
  - the dumping height is measured to the lower edge of the open door;
  - the dumping radius is measured to the centre of the dipper's rear opening.
- Least squares (Levenberg-Marquardt within bounds, several starts), weight 10 mm per range.
- The dig depth below the floor, 1640 mm, comes from a secondary source (TYHI list), so it gets a light weight (50 mm).
- Constraints: the tooth tip must reach the floor within the handle's lower limit; the straight hoist rope run should stay at
  least 300 mm at the top handle angle.
- For each parameter set the report gives the residuals, standard errors, and the Jacobian's singular values (which parameter
  combinations the ranges actually pin down).

## Results

| Variant | Parameters fitted | RMS of the six ranges |
|-|-|-|
| F0 | none (v04) | 1567 mm |
| U1 | shaft position, handle top limit, full crowd; handle allowed down to -89 deg; ranges only | 572 mm |
| A1 | shaft position, handle top and bottom limits, full crowd | 574 mm |
| A2 | A1 + dipper pitch | 410 mm |
| A3 | A2 + shaft offset from the boom centre line | 358 mm |
| A4 | A3 + bail length | 357 mm |
| AD | A3, dumping radius to the open door's lower edge | 351 mm |
| P2 | as A2 with the shaft held at 7300 mm (photo check, below) | 835 mm |

A1 residuals (model minus spec), against v04 in brackets:

| Range | A1 | v04 |
|-|-|-|
| digging radius | -491 mm | -1169 mm |
| height of cut | -758 mm | -897 mm |
| floor-level radius | +112 mm | +3327 mm |
| dumping radius | +34 mm | -653 mm |
| dumping height | +1065 mm | +374 mm |
| dumping radius at maximum height | +118 mm | -967 mm |
| dig depth (secondary source) | -834 mm | -231 mm |

## What the fit shows

1. **The shipper shaft sits much higher up the boom than assumed.**
   - Every variant puts it 8.6 to 8.8 m along the boom (A1: 8675 +/- 508 mm), against 5.5 m in v04, an M1 estimate.
   - That puts the shaft about 9.5 m forward and 10.1 m up.
   - The reach and the floor-level radius together force this: their 7.25 m difference needs a high shaft.
2. **The handle has to go much lower than -45 deg.** With the shaft that high, the tooth tip reaches the floor at full crowd only
   at about -64 deg (A1).
3. **Full crowd comes out shorter: about 7.0 to 7.2 m, against 8.8 m.** At full crowd the handle legs then reach about 1.8 m
   behind the saddle.
4. **Our dipper cannot meet the cut height and the dump height together.**
   - Both maxima occur at the same pose (top handle angle, full crowd), so their difference depends only on the dipper.
   - The spec gives 13.54 - 9.07 = 4.47 m. Our dipper gives about 2.6 m (A1: 12.78 - 10.14 m).
   - The same dipper also digs too shallow (depth -0.8 to -1.2 m in every variant).
   - So the teeth sit too close to the handle axis, or the dipper and door are shorter than the real ones.
   - Turning the dipper (A2) helps, but drives the pitch to its bound (36 deg nose-up).
5. **The extra parameters cannot be identified.**
   - The shaft offset and the bail length add singular values of only 7 to 11 mm per 100 mm.
   - Their standard errors are larger than their bounds, and the bail length makes no difference at all.
   - The dumping-radius definition cannot be settled either: 351 mm (AD) and 358 mm (A3) are equal within the scatter.
6. **The hoist rope limit binds.** At the fitted top handle angle the bail comes within about 100 to 240 mm of the sheave at
   retracted crowd, below the 300 mm wanted. The real upper limit is probably set by the hoist (upper limit switch), not by a
   fixed handle angle.

## What it means

- The front-end layout (shaft position, handle limits, crowd stroke) can be fitted from the spec alone. The shaft position is the
  best-determined value and the one with most effect on boom and handle moments.
- The remaining errors of about 0.5 m point at one place: **the dipper's shape and how it hangs below the handle.** No change to
  the shaft or handle removes them. This is what to measure next, from the site photos (dipper height, length, door length, tooth
  position relative to the handle), or to request on the OEM general arrangement drawing (B2).
- Recommended order: measure the dipper from the photos, refit (same script), then rebuild the CAD once as v05.

## Photo check (2026-12-01, user: measure the dipper first)

- **Which photos show the dipper.**
  - Only one of the 109 site photos does: IMG20261008125059, a distant front-left view of the whole machine with the dipper
    resting on the ground, seen from the front.
  - The photos that `reference/media_asset_utilization_plan.md` captions as dipper, tooth or door close-ups are motor
    nameplates and drive cabinets. This is the same caption error found in the v04 audit.
  - The 20 site videos are MATLAB Drive placeholders (197 KB each). Their files are not on this computer.
- **What cannot be measured.** The dipper's side profile cannot be measured from what is here: tooth position relative to the
  handle, dipper height and length, door length.
- **What the photo does show.**
  - The twin handle legs straddle the boom, and the saddle sits where they cross it.
  - 4 hoist ropes come down to one equalizer on top of a full-width bail, with the bail arms pinned on the dipper side walls.
- **Rough shaft position.** `fit/photo_check_shipper.py` places the saddle between the boom foot and the sheave, from points
  read by eye and a one-dimensional perspective correction. Result: the shipper shaft is **about 7.0 to 7.6 m along the boom**
  (rough, about +/- 1 m). That is between v04 (5.5 m) and fit A1 (8.7 m).
- **Fit with the shaft held there.** Variant P2 holds the shaft at 7.3 m and fits the rest. The six ranges then miss by RMS
  835 mm (A1: 574 mm), mainly the digging radius (-1234 mm) and the floor-level radius (+1328 mm).
- **What the two disagree on.**
  - The spec's reach and floor radius pull the shaft up to about 8.7 m; the photo suggests about 7.3 m.
  - The difference is close to the photo's uncertainty, so neither can be settled.
  - It hints that the floor-level radius is measured differently from our assumption (tip on the floor at full crowd), or that
    the dipper hangs differently.
- **No public drawing.** No public WK-20 working-range drawing was found (two web searches, English and Chinese). The only TYHI
  sheet found online is for the WK-75.
- **What would settle it.**
  - The site videos, made available offline in MATLAB Drive: the dig and dump clips should show the dipper side-on.
  - Or the OEM general arrangement drawing (B2), or side-on photos with a scale on the next site visit.

## Literature check (2026-12-01): the floor-level radius is the odd one out

Sources and extracted values: `notes/literature_wk_series.md`. Variants in `fit/front_end_fit.md`:

| Variant | What | Shaft along the boom | RMS of the six ranges | Residuals: digging radius / cut height / floor radius / dump radius / dump height / radius at height / depth |
|-|-|-|-|-|
| A1 | all targets | 8675 mm | 574 mm | -491 / -758 / +112 / +34 / +1065 / +118 / -834 |
| L2 | shaft held at the 35 m3 proportion, 0.397 x 15.5 m | 6153 mm (held) | 1253 mm | -1496 / -463 / +2319 / -789 / +139 / -975 / +12 |
| N1 | as A1, floor-level radius left out | 6502 mm | (1520 mm with the floor radius counted) | -361 / -577 / (+3560) / +154 / +834 / -60 / -2 |
| N2 | as A2 (with dipper pitch), floor-level radius left out | 6139 mm | (1561 mm with the floor radius counted) | -445 / -273 / (+3759) / +260 / +380 / +50 / 0 |

- **Without the floor-level radius the shaft lands where the other evidence puts it.** The fit gives 6.1-6.5 m along the boom.
  The 35 m3 proportion gives 6.15 m and the photo about 7.3 m. The other five ranges then miss by 0.3-0.8 m, and the dig
  depth is met.
- **Only the floor-level radius pulls the shaft up to 8.7 m.** At that height (10.1 m) the shaft would be as high as on the
  WK-55, whose dipper is three times bigger.
- **So the spec's 13.77 m is very likely not "tooth tip on the floor at full crowd".** It may be the radius of a floor the
  dipper can cut level (limited by the rope-to-handle angle), or measured to another point. Settling that needs the OEM
  working-range drawing.
- **The dipper is still off.** The remaining misfit (cut height low, dump height high) still points at the dipper's shape and
  how it hangs.
- **Current best estimate for v05:**
  - shaft about 6.1-6.5 m along the boom (N1/N2), with the photo as a rough upper check;
  - full crowd at its bound, 8.9 m (the handle's saddle limit);
  - handle limits about -52 to +21 deg.
  - Floor-level radius reported, not fitted, until its definition is known.

## Code changes (build script)

- `WorkingRanges` computes all six ranges plus the dig depth with the same formulas as the model. The GA report and the motion
  report now use it. Before, the GA report covered three ranges on a grid and the motion report its own dump-height grid.
- New parameters, all optional. Their defaults keep v04 exactly as it was:
  - `A_q3_min`, `A_q3_max`, `A_d4_min`, `A_d4_max`: handle and crowd limits, before hard-coded as -45..25 deg and 4200..8800 mm;
  - `A_shipper_n`: shaft offset from the boom centre line, default 0;
  - `A_tip_n`: tooth tip height in the handle frame, which sets the dipper pitch; default is the M1 height;
  - `A_dump_r_point`: which point the dumping radius is measured to, default the opening centre.
- The floor-level radius is now searched only within the handle's lower limit. If the tip cannot reach the floor, the report says
  how far above it the tip stays.
- `Geometry` changed, and it is part of every part's fingerprint. So the next build of any version rebuilds all parts once
  (same geometry for v04).
