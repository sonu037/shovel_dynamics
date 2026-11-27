# WK-20 GA envelope model - build report (v02)

Built 2026-11-25 18:58 with SolidWorks 34.3.2 by `cad/build_wk20_envelope.ps1` from `cad/wk20_envelope_params.json`.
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
| Handle angle (top edge of the leg) | 0 | 0 | +/-0.01 deg | PASS |
| Handle leg clearance to boom side | 100 | 100 | +/-0.5 mm | PASS |
| Tooth tip fwd | 16453.932 | 16453.932 | +/-0.5 mm | PASS |
| Tooth tip up | 6643.932 | 6643.932 | +/-0.5 mm | PASS |
| Bail pin centre fwd | 15303.932 | 15303.932 | +/-0.5 mm | PASS |
| Bail pin centre up | 9783.932 | 9783.932 | +/-0.5 mm | PASS |
| Dipper cavity volume (struck) | 20 | 20.006 | +/-2 m3 | PASS |
| Hoist rope tangent to sheave (distance) | 1085 | 1085 | +/-0.5 mm | PASS |
| Unintended body overlaps | 0 | 0 | +/-0 pairs | PASS |
| Solid bodies in STEP export | 88 | 88 | +/-0 bodies | PASS |

23 passed, 0 failed.

## Overlaps

Intended (pins through their bores, ropes seated in the sheave or anchored); bores are not modelled:

| Body | Body | Overlap |
|-|-|-|
| Bail_link_R | Bail_pin | 7.1 litre |
| Handle_L | Pitch_brace_L | 2.2 litre |
| Sheave_R | Hoist_rope_4 | 0.2 litre |
| Sheave_R | Hoist_backfall_R | 0.2 litre |
| Sheave_R | Hoist_rope_3 | 0.2 litre |
| Hoist_rope_4 | Equalizer | 0.7 litre |
| Hoist_rope_4 | Bail_pin | 0.3 litre |
| Handle_R | Pitch_brace_R | 2.2 litre |
| House | Hoist_backfall_R | 0.0 litre |
| House | Hoist_backfall_L | 0.0 litre |
| Hoist_rope_1 | Equalizer | 0.7 litre |
| Hoist_rope_1 | Sheave_L | 0.2 litre |
| Hoist_rope_1 | Bail_pin | 0.3 litre |
| Hoist_rope_3 | Equalizer | 0.7 litre |
| Hoist_rope_3 | Bail_pin | 0.3 litre |
| Equalizer | Hoist_rope_2 | 0.7 litre |
| Equalizer | Bail_pin | 70.7 litre |
| Sheave_L | Hoist_backfall_L | 0.2 litre |
| Sheave_L | Hoist_rope_2 | 0.2 litre |
| Pitch_brace_L | Dipper | 10.1 litre |
| Gantry | Suspension_strand_3 | 1.9 litre |
| Gantry | Suspension_strand_2 | 1.9 litre |
| Gantry | Suspension_strand_4 | 1.9 litre |
| Gantry | Suspension_strand_1 | 1.9 litre |
| Pitch_brace_R | Dipper | 10.1 litre |
| Saddle_R | Shipper_shaft | 15.7 litre |
| Shipper_shaft | Saddle_L | 15.7 litre |
| Shipper_shaft | Boom | 294.5 litre |
| Hoist_rope_2 | Bail_pin | 0.3 litre |
| Bail_link_L | Bail_pin | 7.1 litre |
| Boom | Boom_foot_pin | 53.0 litre |

Unintended: none.

## Working-range envelope (report only, nothing tuned)

Tooth tip swept over P_q3 -45..+25 deg and P_d4 4200..8800 mm with the current A values.

| Quantity | Model | OEM spec sheet | Difference |
|-|-|-|-|
| Maximum reach (fwd) | 18817 mm at q3 = 6 deg | 21020 mm | -2203 mm |
| Maximum tip height | 11595 mm at q3 = 25 deg | 13540 mm (max height of cut) | -1945 mm |
| Floor-level radius (d4 = 8800) | 15731 mm | 13770 mm | +1961 mm |
| Dig depth below floor | 1101 mm | 1640 mm (TYHI list, secondary source) | -539 mm |

The differences point at the front-end A values (A_shipper_along, crowd stroke, dipper and tooth offsets); they need the OEM GA drawing (B2).

## Bodies

| Body | Volume (m3) |
|-|-|
| Roller_R_4 | 0.200 |
| Tooth_5 | 0.010 |
| Bail_link_R | 0.033 |
| Handle_L | 3.251 |
| Boom_walkway_1 | 0.079 |
| Pintle | 0.113 |
| Tumbler_L | 1.951 |
| Sheave_R | 1.110 |
| Hoist_rope_4 | 0.011 |
| Railing_rear | 0.114 |
| Dipper_lip | 0.211 |
| Boom_walkway_2 | 0.281 |
| Carbody | 50.329 |
| Handle_tie | 0.714 |
| Crawler_frame_L | 6.870 |
| Handle_R | 3.251 |
| House | 280.637 |
| Stairs_L | 1.650 |
| House_filter_L | 2.352 |
| Crawler_L | 7.250 |
| Roller_L_7 | 0.200 |
| Hoist_rope_1 | 0.011 |
| Roller_L_6 | 0.200 |
| Roller_R_7 | 0.200 |
| Roller_L_2 | 0.200 |
| Hoist_backfall_R | 0.030 |
| Cab_roof | 0.853 |
| Tooth_4 | 0.010 |
| Roller_R_5 | 0.200 |
| Shroud_L | 0.008 |
| Railing_L | 0.086 |
| Idler_L | 1.951 |
| Hoist_rope_3 | 0.011 |
| Walkway_R | 0.927 |
| Roller_L_5 | 0.200 |
| House_filter_R | 2.352 |
| Railing_front | 0.082 |
| Swing_rack | 0.939 |
| Cab_window_side | 0.092 |
| Equalizer | 0.300 |
| Crowd_gearcase | 0.980 |
| Sheave_L | 1.110 |
| Crawler_R | 7.250 |
| Door_latch | 0.018 |
| Roller_R_1 | 0.200 |
| Pitch_brace_L | 0.114 |
| Gantry | 10.410 |
| Idler_R | 1.951 |
| Snubber_R | 0.013 |
| Roller_R_2 | 0.200 |
| Roller_L_4 | 0.200 |
| Pitch_brace_R | 0.114 |
| Shroud_R | 0.008 |
| Tooth_2 | 0.010 |
| Railing_R | 0.123 |
| Roller_circle | 1.433 |
| Tumbler_R | 1.951 |
| Snubber_L | 0.013 |
| Saddle_R | 0.314 |
| Hoist_backfall_L | 0.030 |
| Suspension_strand_3 | 0.096 |
| Walkway_L | 0.927 |
| Deck | 94.683 |
| Roller_R_3 | 0.200 |
| Suspension_strand_2 | 0.096 |
| Tooth_1 | 0.010 |
| Shipper_shaft | 0.330 |
| Crawler_frame_R | 6.870 |
| Roller_R_6 | 0.200 |
| Propel_gearcase_L | 0.929 |
| Hoist_rope_2 | 0.011 |
| Bail_link_L | 0.033 |
| Saddle_L | 0.314 |
| Roller_L_1 | 0.200 |
| Suspension_strand_4 | 0.096 |
| Operator_cab | 17.123 |
| Cab_window_front | 0.077 |
| Counterweight | 90.257 |
| Suspension_strand_1 | 0.096 |
| Dipper_door | 0.239 |
| Tooth_3 | 0.010 |
| Propel_gearcase_R | 0.929 |
| Roller_L_3 | 0.200 |
| Tooth_6 | 0.010 |
| Dipper | 2.998 |
| Boom | 34.034 |
| Bail_pin | 0.269 |
| Boom_foot_pin | 0.141 |

## Files

- WK20_GA_LOD200_v02.SLDPRT (1,640 KB)
- WK20_GA_LOD200_v02.STEP (3,324 KB)
- WK20_GA_LOD200_v02_iso.png (288 KB)
- WK20_GA_LOD200_v02_drawing.SLDDRW (828 KB)
- WK20_GA_LOD200_v02_drawing.PDF (129 KB)

Drawing: views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).
