# WK-20 GA envelope model - build report (v01)

Built 2026-11-25 18:21 with SolidWorks 34.3.2 by `cad/build_wk20_envelope.ps1` from `cad/wk20_envelope_params.json`.
Pose: P_q3 = 0 deg, P_d4 = 6500 mm. **NOT FOR PUBLICATION**: the model contains assumed (A_) dimensions.

## Checks (measured on the built solids)

| Item | Target | Measured | Tolerance | Result |
|-|-|-|-|-|
| Crawler overall length | 10170 | 10170 | +/-0.5 mm | PASS |
| Crawler overall width | 8713 | 8713 | +/-0.5 mm | PASS |
| Tracks touch ground (lowest point) | 0 | 0 | +/-0.5 mm | PASS |
| Carbody ground clearance | 670 | 670 | +/-0.5 mm | PASS |
| House width | 8530 | 8530 | +/-0.5 mm | PASS |
| House top | 7300 | 7300 | +/-0.5 mm | PASS |
| Rear end radius (upper works, plan) | 9340 | 9340 | +/-1 mm | PASS |
| Eye point (8450 up) inside operator cab (1 = yes) | 1 | 1 | +/-0  | PASS |
| Top of sheave | 16000 | 16000 | +/-0.5 mm | PASS |
| Front of sheave from swing axis | 15460 | 15460 | +/-0.5 mm | PASS |
| Foot pin to sheave centre | 15500 | 15500 | +/-0.5 mm | PASS |
| Boom angle | 45 | 45 | +/-0.01 deg | PASS |
| Handle leg length | 9700 | 9700 | +/-0.5 mm | PASS |
| Handle angle (shaft centre to leg centroid) | 0 | 0 | +/-0.01 deg | PASS |
| Handle leg clearance to boom side | 100 | 100 | +/-0.5 mm | PASS |
| Tooth tip fwd | 16453.932 | 16453.932 | +/-0.5 mm | PASS |
| Tooth tip up | 6643.932 | 6643.932 | +/-0.5 mm | PASS |
| Bail pin centre fwd | 15303.932 | 15303.932 | +/-0.5 mm | PASS |
| Bail pin centre up | 9783.932 | 9783.932 | +/-0.5 mm | PASS |
| Dipper cavity volume (struck) | 20 | 20.006 | +/-2 m3 | PASS |
| Hoist rope tangent to sheave (distance) | 1085 | 1085 | +/-0.5 mm | PASS |
| Unintended body overlaps | 0 | 0 | +/-0 pairs | PASS |
| Solid bodies in STEP export | 31 | 31 | +/-0 bodies | PASS |

23 passed, 0 failed.

## Overlaps

Intended (pins through their bores, ropes seated in the sheave or anchored); bores are not modelled:

| Body | Body | Overlap |
|-|-|-|
| Bail_link_L | Bail_pin | 7.1 litre |
| Saddle_R | Shipper_shaft | 15.7 litre |
| Bail_pin | Bail_link_R | 7.1 litre |
| Bail_pin | Hoist_rope_L | 0.3 litre |
| Bail_pin | Hoist_rope_R | 0.3 litre |
| Saddle_L | Shipper_shaft | 15.7 litre |
| Hoist_rope_L | Sheave | 0.2 litre |
| Suspension_rope_L | Gantry | 1.9 litre |
| Shipper_shaft | Boom | 294.5 litre |
| Boom_foot_pin | Boom | 53.0 litre |
| Suspension_rope_R | Gantry | 1.9 litre |
| Sheave | Hoist_rope_R | 0.2 litre |

Unintended: none.

## Working-range envelope (report only, nothing tuned)

Tooth tip swept over P_q3 -45..+25 deg and P_d4 4200..8800 mm with the current A values.

| Quantity | Model | OEM spec sheet | Difference |
|-|-|-|-|
| Maximum reach (fwd) | 18817 mm at q3 = 6 deg | 21020 mm | -2203 mm |
| Maximum tip height | 11595 mm at q3 = 25 deg | 13540 mm (max height of cut) | -1945 mm |
| Floor-level radius (d4 = 8800) | 15731 mm | 13770 mm | +1961 mm |

The differences point at the front-end A values (A_shipper_along, crowd stroke, dipper and tooth offsets); they need the OEM GA drawing (B2).

## Bodies

| Body | Volume (m3) |
|-|-|
| Bail_link_L | 0.033 |
| Saddle_R | 0.314 |
| Tooth_6 | 0.010 |
| Tooth_5 | 0.010 |
| Swing_circle | 7.238 |
| Dipper | 2.998 |
| Handle_L | 3.395 |
| Bail_pin | 0.269 |
| Bail_link_R | 0.033 |
| Deck | 94.683 |
| Saddle_L | 0.314 |
| Carbody | 52.514 |
| House | 280.637 |
| Hoist_rope_L | 0.011 |
| Tooth_3 | 0.010 |
| Crawler_R | 26.962 |
| Crawler_L | 26.962 |
| Suspension_rope_L | 0.096 |
| Shipper_shaft | 0.330 |
| Boom_foot_pin | 0.141 |
| Operator_cab | 17.123 |
| Suspension_rope_R | 0.096 |
| Tooth_2 | 0.010 |
| Tooth_1 | 0.010 |
| Handle_R | 3.395 |
| Boom | 34.034 |
| Sheave | 2.589 |
| Hoist_rope_R | 0.011 |
| Tooth_4 | 0.010 |
| Gantry | 10.410 |
| Counterweight | 65.813 |

## Files

- WK20_GA_LOD200_v01.SLDPRT (316 KB)
- WK20_GA_LOD200_v01.STEP (378 KB)
- WK20_GA_LOD200_v01_iso.png (257 KB)
- WK20_GA_LOD200_v01_drawing.SLDDRW (174 KB)
- WK20_GA_LOD200_v01_drawing.PDF (44 KB)

Drawing: views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).
