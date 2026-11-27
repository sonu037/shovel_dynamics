# WK-20 GA assembly - build report (v03)

Built 2026-11-26 17:36 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1` from `params/wk20_envelope_params_v03.json`.
Pose: P_q3 = 0 deg, P_d4 = 6500 mm. **NOT FOR PUBLICATION**: the model contains assumed (A_) dimensions.

Assembly of 94 components from the part library `models/v03_full_detail_parts/3_parts` (reused unchanged: WK20_lower_works_v03, WK20_track_shoe_v03, WK20_crawler_drive_tumbler_v03, WK20_crawler_front_idler_v03, WK20_upper_works_house_boom_v03, WK20_saddle_blocks_v03, WK20_dipper_and_handle_v03, WK20_dipper_door_v03; built: none): lower works, upper works, saddle, front (handle and dipper), door, 80 track shoes, 4 wheels, 5 ropes. Each part is rebuilt only when its own parameters or code change.

## Checks (measured on the built solids)

| Item | Target | Measured | Tolerance | Result |
|-|-|-|-|-|
| Crawler overall length (shoes) | 10170 | 10170 | +/-0.5 mm | PASS |
| Crawler overall width (shoes) | 8713 | 8713 | +/-0.5 mm | PASS |
| Tracks touch ground (lowest shoe point) | 0 | 0 | +/-0.5 mm | PASS |
| Track shoes, left crawler | 40 | 40 | +/-0  | PASS |
| Track shoes, right crawler | 40 | 40 | +/-0  | PASS |
| Track pins, left crawler | 40 | 40 | +/-0  | PASS |
| Track pins, right crawler | 40 | 40 | +/-0  | PASS |
| Teeth on the lip (video frame count) | 7 | 7 | +/-0  | PASS |
| Cab on the machine's right side (+Z, as in the front video; 1 = yes) | 1 | 1 | +/-0  | PASS |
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
| Bail pin centre up | 9843.932 | 9843.932 | +/-0.5 mm | PASS |
| Dipper cavity volume (struck) | 20 | 20.226 | +/-2 m3 | PASS |
| Hoist rope tangent to sheave (distance) | 1085 | 1085 | +/-0.5 mm | PASS |
| Unintended body overlaps | 0 | 0 | +/-0 pairs | PASS |
| Bodies with a material assigned (read back, every component instance) | 291 | 291 | +/-0 bodies | PASS |
| STEP export holds every component body (unique or per instance) | 1 | 1 | +/-0  | PASS |

30 passed, 0 failed.

## Overlaps

Intended (pins through their bores, ropes seated in the sheave or anchored); bores are not modelled:

| Body | Body | Overlap |
|-|-|-|
| Trailing_cable_1 | Carbody | 0.2 litre |
| Trailing_cable_1 | Trailing_cable_2 | 0.1 litre |
| Gantry_apex_box | Suspension_strand_3 | 2.9 litre |
| Gantry_apex_box | Gantry | 576.0 litre |
| Gantry_apex_box | Suspension_strand_4 | 2.9 litre |
| Gantry_apex_box | Suspension_strand_1 | 2.9 litre |
| Gantry_apex_box | Suspension_strand_2 | 2.9 litre |
| Sheave_R | Hoist_backfall_R | 0.2 litre |
| Sheave_R | Hoist_rope_1 | 0.2 litre |
| Sheave_R | Hoist_rope_2 | 0.2 litre |
| Hoist_backfall_L | House | 0.0 litre |
| Hoist_backfall_L | Sheave_L | 0.2 litre |
| Boom | Shipper_shaft | 294.5 litre |
| Boom | Boom_foot_pin | 53.0 litre |
| Boom | Trip_rope | 0.0 litre |
| Suspension_strand_3 | Gantry | 1.9 litre |
| Shipper_shaft | Saddle_L | 15.7 litre |
| Shipper_shaft | Saddle_R | 15.7 litre |
| Hoist_backfall_R | House | 0.0 litre |
| Gantry | Suspension_strand_4 | 1.9 litre |
| Gantry | Suspension_strand_1 | 1.9 litre |
| Gantry | Suspension_strand_2 | 1.9 litre |
| Sheave_L | Hoist_rope_3 | 0.2 litre |
| Sheave_L | Hoist_rope_4 | 0.2 litre |
| Bail_pin_R | Dipper | 3.9 litre |
| Bail_pin_R | Bail | 4.9 litre |
| Handle_pin_L | Handle_L | 15.7 litre |
| Handle_pin_L | Dipper_lug_L_in | 1.9 litre |
| Handle_pin_L | Dipper_lug_L_out | 1.9 litre |
| Dipper_lip | Adapter_6 | 11.5 litre |
| Dipper_lip | Lip_shroud_5 | 4.6 litre |
| Dipper_lip | Lip_shroud_3 | 4.6 litre |
| Dipper_lip | Lip_shroud_1 | 4.6 litre |
| Dipper_lip | Adapter_7 | 11.5 litre |
| Dipper_lip | Adapter_1 | 11.5 litre |
| Dipper_lip | Lip_shroud_4 | 4.6 litre |
| Dipper_lip | Lip_shroud_2 | 4.6 litre |
| Dipper_lip | Adapter_2 | 11.5 litre |
| Dipper_lip | Lip_shroud_6 | 4.6 litre |
| Dipper_lip | Adapter_3 | 11.5 litre |
| Dipper_lip | Adapter_4 | 11.5 litre |
| Dipper_lip | Adapter_5 | 11.5 litre |
| Tooth_pin_7 | Tooth_7 | 0.7 litre |
| Adapter_6 | Dipper | 7.4 litre |
| Door_snubber_L | Dipper | 1.2 litre |
| Tooth_1 | Tooth_pin_1 | 0.7 litre |
| Lip_shroud_5 | Dipper | 3.3 litre |
| Lip_shroud_3 | Dipper | 3.3 litre |
| Lip_shroud_1 | Dipper | 3.3 litre |
| Tooth_pin_4 | Tooth_4 | 0.7 litre |
| Adapter_7 | Dipper | 7.4 litre |
| Brace_pin_R_2 | Dipper | 1.6 litre |
| Brace_pin_R_2 | Pitch_brace_R | 2.1 litre |
| Tooth_2 | Tooth_pin_2 | 0.7 litre |
| Handle_L | Brace_pin_L_1 | 3.1 litre |
| Handle_L | Pitch_brace_L | 1.8 litre |
| Brace_pin_L_1 | Pitch_brace_L | 2.1 litre |
| Tooth_3 | Tooth_pin_3 | 0.7 litre |
| Dipper_lug_R_in | Handle_pin_R | 1.9 litre |
| Handle_pin_R | Handle_R | 15.7 litre |
| Handle_pin_R | Dipper_lug_R_out | 1.9 litre |
| Door_snubber_R | Dipper | 1.2 litre |
| Tooth_pin_5 | Tooth_5 | 0.7 litre |
| Door_hinge_pin_L | Dipper | 0.9 litre |
| Door_hinge_pin_L | Dipper_door | 1.5 litre |
| Dipper | Brace_pin_L_2 | 1.6 litre |
| Dipper | Adapter_1 | 7.4 litre |
| Dipper | Lip_shroud_4 | 3.3 litre |
| Dipper | Pitch_brace_L | 0.3 litre |
| Dipper | Lip_shroud_2 | 3.3 litre |
| Dipper | Bail_pin_L | 3.9 litre |
| Dipper | Adapter_2 | 7.4 litre |
| Dipper | Lip_shroud_6 | 3.3 litre |
| Dipper | Adapter_3 | 7.4 litre |
| Dipper | Door_hinge_pin_R | 0.9 litre |
| Dipper | Adapter_4 | 7.4 litre |
| Dipper | Pitch_brace_R | 0.3 litre |
| Dipper | Adapter_5 | 7.4 litre |
| Tooth_6 | Tooth_pin_6 | 0.7 litre |
| Brace_pin_L_2 | Pitch_brace_L | 2.1 litre |
| Bail_pin_L | Bail | 4.9 litre |
| Equalizer_pin | Equalizer | 49.1 litre |
| Equalizer_pin | Hoist_rope_1 | 0.3 litre |
| Equalizer_pin | Hoist_rope_2 | 0.3 litre |
| Equalizer_pin | Hoist_rope_3 | 0.3 litre |
| Equalizer_pin | Hoist_rope_4 | 0.3 litre |
| Equalizer | Bail | 3.0 litre |
| Equalizer | Hoist_rope_1 | 0.5 litre |
| Equalizer | Hoist_rope_2 | 0.5 litre |
| Equalizer | Hoist_rope_3 | 0.5 litre |
| Equalizer | Hoist_rope_4 | 0.5 litre |
| Handle_R | Brace_pin_R_1 | 3.1 litre |
| Handle_R | Pitch_brace_R | 1.8 litre |
| Door_hinge_pin_R | Dipper_door | 1.5 litre |
| Brace_pin_R_1 | Pitch_brace_R | 2.1 litre |
| Door_latch | Trip_rope | 0.0 litre |
| Track_pin_R_01 | Shoe_R_01 | 2.8 litre |
| Track_pin_R_01 | Shoe_R_02 | 1.0 litre |
| Shoe_R_01 | Track_pin_R_40 | 1.0 litre |
| Track_pin_R_02 | Shoe_R_02 | 2.8 litre |
| Track_pin_R_02 | Shoe_R_03 | 1.0 litre |
| Track_pin_R_03 | Shoe_R_03 | 2.8 litre |
| Track_pin_R_03 | Shoe_R_04 | 1.7 litre |
| Track_pin_R_04 | Shoe_R_04 | 2.8 litre |
| Track_pin_R_04 | Shoe_R_05 | 2.8 litre |
| Track_pin_R_05 | Shoe_R_05 | 2.8 litre |
| Track_pin_R_05 | Shoe_R_06 | 2.8 litre |
| Track_pin_R_06 | Shoe_R_06 | 2.8 litre |
| Track_pin_R_06 | Shoe_R_07 | 2.8 litre |
| Track_pin_R_07 | Shoe_R_07 | 2.8 litre |
| Track_pin_R_07 | Shoe_R_08 | 2.8 litre |
| Track_pin_R_08 | Shoe_R_08 | 2.8 litre |
| Track_pin_R_08 | Shoe_R_09 | 2.8 litre |
| Track_pin_R_09 | Shoe_R_09 | 2.8 litre |
| Track_pin_R_09 | Shoe_R_10 | 2.8 litre |
| Track_pin_R_10 | Shoe_R_10 | 2.8 litre |
| Track_pin_R_10 | Shoe_R_11 | 2.8 litre |
| Track_pin_R_11 | Shoe_R_11 | 2.8 litre |
| Track_pin_R_11 | Shoe_R_12 | 2.8 litre |
| Track_pin_R_12 | Shoe_R_12 | 2.8 litre |
| Track_pin_R_12 | Shoe_R_13 | 2.8 litre |
| Track_pin_R_13 | Shoe_R_13 | 2.8 litre |
| Track_pin_R_13 | Shoe_R_14 | 2.8 litre |
| Track_pin_R_14 | Shoe_R_14 | 2.8 litre |
| Track_pin_R_14 | Shoe_R_15 | 2.8 litre |
| Track_pin_R_15 | Shoe_R_15 | 2.8 litre |
| Track_pin_R_15 | Shoe_R_16 | 2.8 litre |
| Track_pin_R_16 | Shoe_R_16 | 2.8 litre |
| Track_pin_R_16 | Shoe_R_17 | 2.8 litre |
| Track_pin_R_17 | Shoe_R_17 | 2.8 litre |
| Track_pin_R_17 | Shoe_R_18 | 2.8 litre |
| Track_pin_R_18 | Shoe_R_18 | 2.8 litre |
| Track_pin_R_18 | Shoe_R_19 | 2.4 litre |
| Track_pin_R_19 | Shoe_R_19 | 2.8 litre |
| Track_pin_R_19 | Shoe_R_20 | 1.0 litre |
| Track_pin_R_20 | Shoe_R_20 | 2.8 litre |
| Track_pin_R_20 | Shoe_R_21 | 1.0 litre |
| Track_pin_R_21 | Shoe_R_21 | 2.8 litre |
| Track_pin_R_21 | Shoe_R_22 | 1.0 litre |
| Track_pin_R_22 | Shoe_R_22 | 2.8 litre |
| Track_pin_R_22 | Shoe_R_23 | 1.0 litre |
| Track_pin_R_23 | Shoe_R_23 | 2.8 litre |
| Track_pin_R_23 | Shoe_R_24 | 1.7 litre |
| Track_pin_R_24 | Shoe_R_24 | 2.8 litre |
| Track_pin_R_24 | Shoe_R_25 | 2.8 litre |
| Track_pin_R_25 | Shoe_R_25 | 2.8 litre |
| Track_pin_R_25 | Shoe_R_26 | 2.8 litre |
| Track_pin_R_26 | Shoe_R_26 | 2.8 litre |
| Track_pin_R_26 | Shoe_R_27 | 2.8 litre |
| Track_pin_R_27 | Shoe_R_27 | 2.8 litre |
| Track_pin_R_27 | Shoe_R_28 | 2.8 litre |
| Track_pin_R_28 | Shoe_R_28 | 2.8 litre |
| Track_pin_R_28 | Shoe_R_29 | 2.8 litre |
| Track_pin_R_29 | Shoe_R_29 | 2.8 litre |
| Track_pin_R_29 | Shoe_R_30 | 2.8 litre |
| Track_pin_R_30 | Shoe_R_30 | 2.8 litre |
| Track_pin_R_30 | Shoe_R_31 | 2.8 litre |
| Track_pin_R_31 | Shoe_R_31 | 2.8 litre |
| Track_pin_R_31 | Shoe_R_32 | 2.8 litre |
| Track_pin_R_32 | Shoe_R_32 | 2.8 litre |
| Track_pin_R_32 | Shoe_R_33 | 2.8 litre |
| Track_pin_R_33 | Shoe_R_33 | 2.8 litre |
| Track_pin_R_33 | Shoe_R_34 | 2.8 litre |
| Track_pin_R_34 | Shoe_R_34 | 2.8 litre |
| Track_pin_R_34 | Shoe_R_35 | 2.8 litre |
| Track_pin_R_35 | Shoe_R_35 | 2.8 litre |
| Track_pin_R_35 | Shoe_R_36 | 2.8 litre |
| Track_pin_R_36 | Shoe_R_36 | 2.8 litre |
| Track_pin_R_36 | Shoe_R_37 | 2.8 litre |
| Track_pin_R_37 | Shoe_R_37 | 2.8 litre |
| Track_pin_R_37 | Shoe_R_38 | 2.8 litre |
| Track_pin_R_38 | Shoe_R_38 | 2.8 litre |
| Track_pin_R_38 | Shoe_R_39 | 2.4 litre |
| Track_pin_R_39 | Shoe_R_39 | 2.8 litre |
| Track_pin_R_39 | Shoe_R_40 | 1.0 litre |
| Track_pin_R_40 | Shoe_R_40 | 2.8 litre |
| Track_pin_L_01 | Shoe_L_01 | 2.8 litre |
| Track_pin_L_01 | Shoe_L_02 | 1.0 litre |
| Shoe_L_01 | Track_pin_L_40 | 1.0 litre |
| Track_pin_L_02 | Shoe_L_02 | 2.8 litre |
| Track_pin_L_02 | Shoe_L_03 | 1.0 litre |
| Track_pin_L_03 | Shoe_L_03 | 2.8 litre |
| Track_pin_L_03 | Shoe_L_04 | 1.7 litre |
| Track_pin_L_04 | Shoe_L_04 | 2.8 litre |
| Track_pin_L_04 | Shoe_L_05 | 2.8 litre |
| Track_pin_L_05 | Shoe_L_05 | 2.8 litre |
| Track_pin_L_05 | Shoe_L_06 | 2.8 litre |
| Track_pin_L_06 | Shoe_L_06 | 2.8 litre |
| Track_pin_L_06 | Shoe_L_07 | 2.8 litre |
| Track_pin_L_07 | Shoe_L_07 | 2.8 litre |
| Track_pin_L_07 | Shoe_L_08 | 2.8 litre |
| Track_pin_L_08 | Shoe_L_08 | 2.8 litre |
| Track_pin_L_08 | Shoe_L_09 | 2.8 litre |
| Track_pin_L_09 | Shoe_L_09 | 2.8 litre |
| Track_pin_L_09 | Shoe_L_10 | 2.8 litre |
| Track_pin_L_10 | Shoe_L_10 | 2.8 litre |
| Track_pin_L_10 | Shoe_L_11 | 2.8 litre |
| Track_pin_L_11 | Shoe_L_11 | 2.8 litre |
| Track_pin_L_11 | Shoe_L_12 | 2.8 litre |
| Track_pin_L_12 | Shoe_L_12 | 2.8 litre |
| Track_pin_L_12 | Shoe_L_13 | 2.8 litre |
| Track_pin_L_13 | Shoe_L_13 | 2.8 litre |
| Track_pin_L_13 | Shoe_L_14 | 2.8 litre |
| Track_pin_L_14 | Shoe_L_14 | 2.8 litre |
| Track_pin_L_14 | Shoe_L_15 | 2.8 litre |
| Track_pin_L_15 | Shoe_L_15 | 2.8 litre |
| Track_pin_L_15 | Shoe_L_16 | 2.8 litre |
| Track_pin_L_16 | Shoe_L_16 | 2.8 litre |
| Track_pin_L_16 | Shoe_L_17 | 2.8 litre |
| Track_pin_L_17 | Shoe_L_17 | 2.8 litre |
| Track_pin_L_17 | Shoe_L_18 | 2.8 litre |
| Track_pin_L_18 | Shoe_L_18 | 2.8 litre |
| Track_pin_L_18 | Shoe_L_19 | 2.4 litre |
| Track_pin_L_19 | Shoe_L_19 | 2.8 litre |
| Track_pin_L_19 | Shoe_L_20 | 1.0 litre |
| Track_pin_L_20 | Shoe_L_20 | 2.8 litre |
| Track_pin_L_20 | Shoe_L_21 | 1.0 litre |
| Track_pin_L_21 | Shoe_L_21 | 2.8 litre |
| Track_pin_L_21 | Shoe_L_22 | 1.0 litre |
| Track_pin_L_22 | Shoe_L_22 | 2.8 litre |
| Track_pin_L_22 | Shoe_L_23 | 1.0 litre |
| Track_pin_L_23 | Shoe_L_23 | 2.8 litre |
| Track_pin_L_23 | Shoe_L_24 | 1.7 litre |
| Track_pin_L_24 | Shoe_L_24 | 2.8 litre |
| Track_pin_L_24 | Shoe_L_25 | 2.8 litre |
| Track_pin_L_25 | Shoe_L_25 | 2.8 litre |
| Track_pin_L_25 | Shoe_L_26 | 2.8 litre |
| Track_pin_L_26 | Shoe_L_26 | 2.8 litre |
| Track_pin_L_26 | Shoe_L_27 | 2.8 litre |
| Track_pin_L_27 | Shoe_L_27 | 2.8 litre |
| Track_pin_L_27 | Shoe_L_28 | 2.8 litre |
| Track_pin_L_28 | Shoe_L_28 | 2.8 litre |
| Track_pin_L_28 | Shoe_L_29 | 2.8 litre |
| Track_pin_L_29 | Shoe_L_29 | 2.8 litre |
| Track_pin_L_29 | Shoe_L_30 | 2.8 litre |
| Track_pin_L_30 | Shoe_L_30 | 2.8 litre |
| Track_pin_L_30 | Shoe_L_31 | 2.8 litre |
| Track_pin_L_31 | Shoe_L_31 | 2.8 litre |
| Track_pin_L_31 | Shoe_L_32 | 2.8 litre |
| Track_pin_L_32 | Shoe_L_32 | 2.8 litre |
| Track_pin_L_32 | Shoe_L_33 | 2.8 litre |
| Track_pin_L_33 | Shoe_L_33 | 2.8 litre |
| Track_pin_L_33 | Shoe_L_34 | 2.8 litre |
| Track_pin_L_34 | Shoe_L_34 | 2.8 litre |
| Track_pin_L_34 | Shoe_L_35 | 2.8 litre |
| Track_pin_L_35 | Shoe_L_35 | 2.8 litre |
| Track_pin_L_35 | Shoe_L_36 | 2.8 litre |
| Track_pin_L_36 | Shoe_L_36 | 2.8 litre |
| Track_pin_L_36 | Shoe_L_37 | 2.8 litre |
| Track_pin_L_37 | Shoe_L_37 | 2.8 litre |
| Track_pin_L_37 | Shoe_L_38 | 2.8 litre |
| Track_pin_L_38 | Shoe_L_38 | 2.8 litre |
| Track_pin_L_38 | Shoe_L_39 | 2.4 litre |
| Track_pin_L_39 | Shoe_L_39 | 2.8 litre |
| Track_pin_L_39 | Shoe_L_40 | 1.0 litre |
| Track_pin_L_40 | Shoe_L_40 | 2.8 litre |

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

Branding: name plate **SONU** with raised letters on the right-hand house wall; Author property = SONU.

## v03: what changed and where it came from

Evidence and scope: `notes/v03_scope_notes.md`. Field video VID20261008125835.mp4 (front view): 7 teeth with 6 lip shrouds between them, U-yoke bail pinned to both side walls, hoist ropes ending in a central equalizer, cab on the machine's right. Site photo IMG20261008125059: 4 hoist rope lines bail-to-sheave, handle running into the dipper's top-back, nothing crossing the dipper top (pitch braces end at the top-back corner). Photo 1 (left side): raised rear house section, blue box at the gantry apex. No video shows propel or the door opening: those motions are kinematic assumptions.

Side names: +Z is the machine's right side (operator facing the dipper). v01/v02 called it `_L`; v03 names follow the machine's own left and right.

## Materials (one per body, read back from SolidWorks)

SolidWorks library names stand in for the real material classes (general engineering practice for rope-shovel parts, not WK-20 OEM data; confirm against the TZ parts book). **Mass is not reported**: house, boom, counterweight and similar parts are solid envelopes, so a SolidWorks mass would be far from the OEM 779/792 t.

| Bodies (name starts with) | Count | SolidWorks material | Real material class |
|-|-|-|-|
| `Shoe_` | 80 | Cast Alloy Steel | cast manganese or low-alloy steel track shoe |
| `Track_pin` | 80 | AISI 4340 Steel, normalized | hardened alloy-steel pin |
| `Tooth_pin` | 7 | AISI 4340 Steel, normalized | alloy-steel retaining pin |
| `Bail_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Equalizer_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Handle_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Brace_pin` | 4 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Door_hinge_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Boom_foot_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Pintle` | 1 | AISI 4340 Steel, normalized | forged alloy-steel centre pin |
| `Shipper_shaft` | 1 | AISI 4340 Steel, normalized | forged alloy-steel shaft |
| `Tooth_` | 7 | Cast Alloy Steel | cast alloy wear steel (tooth point) |
| `Adapter` | 7 | Cast Alloy Steel | cast alloy steel |
| `Lip_shroud` | 6 | Cast Alloy Steel | cast alloy wear steel |
| `Shroud` | 2 | Cast Alloy Steel | cast alloy wear steel |
| `Dipper_lip` | 1 | Cast Alloy Steel | cast alloy steel lip |
| `Bail` | 1 | Cast Alloy Steel | cast steel |
| `Equalizer` | 1 | Cast Alloy Steel | cast steel |
| `Door_latch` | 1 | Cast Alloy Steel | cast steel latch |
| `Door_snubber` | 2 | Alloy Steel | friction snubber (steel housing) |
| `Tumbler` | 2 | Cast Alloy Steel | cast alloy steel, hardened lugs |
| `Idler` | 2 | Cast Alloy Steel | cast alloy steel |
| `Roller_circle` | 1 | Alloy Steel | alloy-steel rail and rollers |
| `Roller_` | 14 | Cast Alloy Steel | forged/cast alloy-steel roller |
| `Swing_rack` | 1 | Alloy Steel | forged alloy-steel ring gear |
| `Sheave` | 2 | Cast Carbon Steel | cast steel, hardened groove |
| `Hoist_` | 6 | Alloy Steel | steel wire rope (no wire-rope material in the library) |
| `Suspension_` | 4 | Alloy Steel | steel wire rope (bridge strand) |
| `Trip_rope` | 1 | Alloy Steel | steel wire rope |
| `Propel_gearcase` | 2 | Cast Carbon Steel | cast steel housing |
| `Crowd_gearcase` | 1 | Cast Carbon Steel | cast steel housing |
| `Counterweight` | 1 | Gray Cast Iron | ballast (cast iron / steel punchings in a steel box) |
| `Cab_window` | 2 | Glass | laminated safety glass |
| `Trailing_cable` | 2 | Rubber | rubber sheath; copper conductors not modelled |
| `Cab_roof` | 1 | Plain Carbon Steel | sheet steel |
| `House_filter` | 2 | Plain Carbon Steel | sheet steel |
| `Gantry_apex_box` | 1 | Plain Carbon Steel | sheet steel |
| `Brand_` | 5 | Plain Carbon Steel | painted sheet-steel name plate |
| `Walkway` | 2 | Galvanized Steel | galvanised grating |
| `Boom_walkway` | 2 | Galvanized Steel | galvanised grating |
| `Stairs` | 1 | Galvanized Steel | galvanised steel |
| `Railing` | 3 | Galvanized Steel | galvanised tube |
| `Boarding_ladder` | 1 | Galvanized Steel | galvanised steel |
| all other (structure) | 23 | ASTM A36 Steel | welded structural steel plate (high-strength low-alloy grade in practice) |

## Pins, ropes and cables (counted in the model)

| Item | In model | Diameter (A) | Note |
|-|-|-|-|
| Track pins | 80 | 120 mm | 40 per crawler, one per shoe joint |
| Track shoes | 80 | - | pitch 548.8 mm on a 21952 mm belt |
| Tooth retaining pins | 7 | 60 mm | one per tooth |
| Bail side pins | 2 | 250 mm | bail U-yoke to dipper side walls |
| Equalizer pin | 1 | 250 mm | hoist rope anchor |
| Handle-to-dipper pins | 2 | 200 mm | through the dipper lugs and handle legs |
| Pitch-brace pins | 4 | 150 mm | two per brace |
| Door hinge pins | 2 | 160 mm | door hangs from these |
| Boom foot pin | 1 | 300 mm | modelled as one through pin |
| Shipper shaft | 1 | 500 mm | handle pitch axis, carries the crowd pinions |
| Centre pintle | 1 | 600 mm | swing centre |
| Hoist rope lines (bail to sheave) | 4 | 52 mm | 4 red lines in photo IMG20261008125059 (2 per sheave) |
| Hoist back falls (sheave to drum) | 2 | 52 mm | 2 ropes leave the drum (drum video) |
| Suspension strands | 4 | 90 mm | about 4 visible in photo 1 |
| Dipper trip rope | 1 | 32 mm | door latch to boom |
| Trailing cable | 1 | 65 mm | OEM sheet: 300 m, 6.6 kV, 6-core 3x70 mm2 power + 2x35 earth + 1x35 pilot (2 bodies for the first metres) |

## Bolted joints (not modelled; counts unknown)

No source we hold (OEM spec sheet, TYHI list, photos, videos) gives bolt counts, so none are invented. Bolted joints a later LOD should take from the TZ parts book: swing rack and roller-circle rail to the carbody and to the revolving frame; crawler frames to the carbody; propel gearcase mounting; boom foot and point cheek plates; gantry feet; crowd gearcase; sheave shaft caps; cab, walkways, railings and stairs; dipper lip to body (if bolted rather than welded); wear liners.

## Bodies

| Body | Volume (m3) |
|-|-|
| Roller_circle | 1.433 |
| Roller_L_5 | 0.200 |
| Trailing_cable_1 | 0.005 |
| Swing_rack | 0.939 |
| Roller_L_2 | 0.200 |
| Roller_R_5 | 0.200 |
| Propel_gearcase_L | 0.929 |
| Roller_R_2 | 0.200 |
| Crawler_frame_R | 6.870 |
| Roller_L_6 | 0.200 |
| Carbody | 50.329 |
| Trailing_cable_2 | 0.020 |
| Roller_L_3 | 0.200 |
| Roller_R_6 | 0.200 |
| Propel_gearcase_R | 0.929 |
| Roller_R_3 | 0.200 |
| Crawler_frame_L | 6.870 |
| Roller_L_7 | 0.200 |
| Roller_L_4 | 0.200 |
| Roller_R_7 | 0.200 |
| Roller_L_1 | 0.200 |
| Roller_R_4 | 0.200 |
| Pintle | 0.113 |
| Roller_R_1 | 0.200 |
| Gantry_apex_box | 1.152 |
| Sheave_R | 1.110 |
| Walkway_R | 0.927 |
| Operator_cab | 17.123 |
| Crowd_gearcase | 0.980 |
| Stairs_R | 1.650 |
| Brand_text_2 | 0.002 |
| Counterweight | 90.257 |
| Hoist_backfall_L | 0.030 |
| Boom_walkway_2 | 0.281 |
| Boom | 34.034 |
| Railing_L | 0.123 |
| House_raised | 49.368 |
| Cab_roof | 0.853 |
| Cab_window_front | 0.077 |
| House_filter_R | 2.352 |
| Suspension_strand_3 | 0.096 |
| Railing_R | 0.086 |
| Shipper_shaft | 0.330 |
| Hoist_backfall_R | 0.030 |
| Boarding_ladder | 0.015 |
| Brand_text_1 | 0.002 |
| Gantry | 10.410 |
| Suspension_strand_4 | 0.096 |
| House | 280.637 |
| Brand_plate | 0.062 |
| Deck | 94.683 |
| Suspension_strand_1 | 0.096 |
| Boom_walkway_1 | 0.079 |
| Brand_text_4 | 0.002 |
| Brand_text_3 | 0.001 |
| House_rear | 18.804 |
| Cab_window_side | 0.092 |
| Walkway_L | 0.927 |
| House_filter_L | 2.352 |
| Sheave_L | 1.110 |
| Railing_front | 0.082 |
| Boom_foot_pin | 0.141 |
| Suspension_strand_2 | 0.096 |
| Saddle_L | 0.314 |
| Saddle_R | 0.314 |
| Bail_pin_R | 0.012 |
| Handle_pin_L | 0.019 |
| Dipper_lip | 0.211 |
| Handle_tie | 0.714 |
| Tooth_pin_7 | 0.001 |
| Adapter_6 | 0.053 |
| Door_snubber_L | 0.003 |
| Tooth_1 | 0.010 |
| Lip_shroud_5 | 0.015 |
| Lip_shroud_3 | 0.015 |
| Lip_shroud_1 | 0.015 |
| Tooth_pin_4 | 0.001 |
| Adapter_7 | 0.053 |
| Brace_pin_R_2 | 0.006 |
| Tooth_2 | 0.010 |
| Handle_L | 3.251 |
| Tooth_pin_1 | 0.001 |
| Dipper_lug_L_in | 0.012 |
| Brace_pin_L_1 | 0.006 |
| Tooth_3 | 0.010 |
| Dipper_lug_R_in | 0.012 |
| Shroud_R | 0.005 |
| Handle_pin_R | 0.019 |
| Dipper_lug_L_out | 0.012 |
| Tooth_4 | 0.010 |
| Door_snubber_R | 0.003 |
| Tooth_pin_5 | 0.001 |
| Tooth_5 | 0.010 |
| Door_hinge_pin_L | 0.005 |
| Dipper | 2.778 |
| Tooth_pin_2 | 0.001 |
| Tooth_6 | 0.010 |
| Brace_pin_L_2 | 0.006 |
| Adapter_1 | 0.053 |
| Lip_shroud_4 | 0.015 |
| Pitch_brace_L | 0.088 |
| Lip_shroud_2 | 0.015 |
| Tooth_7 | 0.010 |
| Bail_pin_L | 0.012 |
| Adapter_2 | 0.053 |
| Lip_shroud_6 | 0.015 |
| Equalizer_pin | 0.054 |
| Equalizer | 0.200 |
| Handle_R | 3.251 |
| Tooth_pin_6 | 0.001 |
| Dipper_lug_R_out | 0.012 |
| Adapter_3 | 0.053 |
| Shroud_L | 0.005 |
| Door_hinge_pin_R | 0.005 |
| Bail | 0.366 |
| Tooth_pin_3 | 0.001 |
| Adapter_4 | 0.053 |
| Brace_pin_R_1 | 0.006 |
| Pitch_brace_R | 0.088 |
| Adapter_5 | 0.053 |
| Door_latch | 0.018 |
| Dipper_door | 0.239 |
| Tumbler_R | 1.698 |
| Tumbler_L | 1.698 |
| Idler_R | 1.663 |
| Idler_L | 1.663 |
| Track_pin_R_01 | 0.014 |
| Shoe_R_01 | 0.133 |
| Track_pin_R_02 | 0.014 |
| Shoe_R_02 | 0.133 |
| Track_pin_R_03 | 0.014 |
| Shoe_R_03 | 0.133 |
| Track_pin_R_04 | 0.014 |
| Shoe_R_04 | 0.133 |
| Track_pin_R_05 | 0.014 |
| Shoe_R_05 | 0.133 |
| Track_pin_R_06 | 0.014 |
| Shoe_R_06 | 0.133 |
| Track_pin_R_07 | 0.014 |
| Shoe_R_07 | 0.133 |
| Track_pin_R_08 | 0.014 |
| Shoe_R_08 | 0.133 |
| Track_pin_R_09 | 0.014 |
| Shoe_R_09 | 0.133 |
| Track_pin_R_10 | 0.014 |
| Shoe_R_10 | 0.133 |
| Track_pin_R_11 | 0.014 |
| Shoe_R_11 | 0.133 |
| Track_pin_R_12 | 0.014 |
| Shoe_R_12 | 0.133 |
| Track_pin_R_13 | 0.014 |
| Shoe_R_13 | 0.133 |
| Track_pin_R_14 | 0.014 |
| Shoe_R_14 | 0.133 |
| Track_pin_R_15 | 0.014 |
| Shoe_R_15 | 0.133 |
| Track_pin_R_16 | 0.014 |
| Shoe_R_16 | 0.133 |
| Track_pin_R_17 | 0.014 |
| Shoe_R_17 | 0.133 |
| Track_pin_R_18 | 0.014 |
| Shoe_R_18 | 0.133 |
| Track_pin_R_19 | 0.014 |
| Shoe_R_19 | 0.133 |
| Track_pin_R_20 | 0.014 |
| Shoe_R_20 | 0.133 |
| Track_pin_R_21 | 0.014 |
| Shoe_R_21 | 0.133 |
| Track_pin_R_22 | 0.014 |
| Shoe_R_22 | 0.133 |
| Track_pin_R_23 | 0.014 |
| Shoe_R_23 | 0.133 |
| Track_pin_R_24 | 0.014 |
| Shoe_R_24 | 0.133 |
| Track_pin_R_25 | 0.014 |
| Shoe_R_25 | 0.133 |
| Track_pin_R_26 | 0.014 |
| Shoe_R_26 | 0.133 |
| Track_pin_R_27 | 0.014 |
| Shoe_R_27 | 0.133 |
| Track_pin_R_28 | 0.014 |
| Shoe_R_28 | 0.133 |
| Track_pin_R_29 | 0.014 |
| Shoe_R_29 | 0.133 |
| Track_pin_R_30 | 0.014 |
| Shoe_R_30 | 0.133 |
| Track_pin_R_31 | 0.014 |
| Shoe_R_31 | 0.133 |
| Track_pin_R_32 | 0.014 |
| Shoe_R_32 | 0.133 |
| Track_pin_R_33 | 0.014 |
| Shoe_R_33 | 0.133 |
| Track_pin_R_34 | 0.014 |
| Shoe_R_34 | 0.133 |
| Track_pin_R_35 | 0.014 |
| Shoe_R_35 | 0.133 |
| Track_pin_R_36 | 0.014 |
| Shoe_R_36 | 0.133 |
| Track_pin_R_37 | 0.014 |
| Shoe_R_37 | 0.133 |
| Track_pin_R_38 | 0.014 |
| Shoe_R_38 | 0.133 |
| Track_pin_R_39 | 0.014 |
| Shoe_R_39 | 0.133 |
| Track_pin_R_40 | 0.014 |
| Shoe_R_40 | 0.133 |
| Track_pin_L_01 | 0.014 |
| Shoe_L_01 | 0.133 |
| Track_pin_L_02 | 0.014 |
| Shoe_L_02 | 0.133 |
| Track_pin_L_03 | 0.014 |
| Shoe_L_03 | 0.133 |
| Track_pin_L_04 | 0.014 |
| Shoe_L_04 | 0.133 |
| Track_pin_L_05 | 0.014 |
| Shoe_L_05 | 0.133 |
| Track_pin_L_06 | 0.014 |
| Shoe_L_06 | 0.133 |
| Track_pin_L_07 | 0.014 |
| Shoe_L_07 | 0.133 |
| Track_pin_L_08 | 0.014 |
| Shoe_L_08 | 0.133 |
| Track_pin_L_09 | 0.014 |
| Shoe_L_09 | 0.133 |
| Track_pin_L_10 | 0.014 |
| Shoe_L_10 | 0.133 |
| Track_pin_L_11 | 0.014 |
| Shoe_L_11 | 0.133 |
| Track_pin_L_12 | 0.014 |
| Shoe_L_12 | 0.133 |
| Track_pin_L_13 | 0.014 |
| Shoe_L_13 | 0.133 |
| Track_pin_L_14 | 0.014 |
| Shoe_L_14 | 0.133 |
| Track_pin_L_15 | 0.014 |
| Shoe_L_15 | 0.133 |
| Track_pin_L_16 | 0.014 |
| Shoe_L_16 | 0.133 |
| Track_pin_L_17 | 0.014 |
| Shoe_L_17 | 0.133 |
| Track_pin_L_18 | 0.014 |
| Shoe_L_18 | 0.133 |
| Track_pin_L_19 | 0.014 |
| Shoe_L_19 | 0.133 |
| Track_pin_L_20 | 0.014 |
| Shoe_L_20 | 0.133 |
| Track_pin_L_21 | 0.014 |
| Shoe_L_21 | 0.133 |
| Track_pin_L_22 | 0.014 |
| Shoe_L_22 | 0.133 |
| Track_pin_L_23 | 0.014 |
| Shoe_L_23 | 0.133 |
| Track_pin_L_24 | 0.014 |
| Shoe_L_24 | 0.133 |
| Track_pin_L_25 | 0.014 |
| Shoe_L_25 | 0.133 |
| Track_pin_L_26 | 0.014 |
| Shoe_L_26 | 0.133 |
| Track_pin_L_27 | 0.014 |
| Shoe_L_27 | 0.133 |
| Track_pin_L_28 | 0.014 |
| Shoe_L_28 | 0.133 |
| Track_pin_L_29 | 0.014 |
| Shoe_L_29 | 0.133 |
| Track_pin_L_30 | 0.014 |
| Shoe_L_30 | 0.133 |
| Track_pin_L_31 | 0.014 |
| Shoe_L_31 | 0.133 |
| Track_pin_L_32 | 0.014 |
| Shoe_L_32 | 0.133 |
| Track_pin_L_33 | 0.014 |
| Shoe_L_33 | 0.133 |
| Track_pin_L_34 | 0.014 |
| Shoe_L_34 | 0.133 |
| Track_pin_L_35 | 0.014 |
| Shoe_L_35 | 0.133 |
| Track_pin_L_36 | 0.014 |
| Shoe_L_36 | 0.133 |
| Track_pin_L_37 | 0.014 |
| Shoe_L_37 | 0.133 |
| Track_pin_L_38 | 0.014 |
| Shoe_L_38 | 0.133 |
| Track_pin_L_39 | 0.014 |
| Shoe_L_39 | 0.133 |
| Track_pin_L_40 | 0.014 |
| Shoe_L_40 | 0.133 |
| Hoist_rope_1 | 0.011 |
| Hoist_rope_2 | 0.011 |
| Hoist_rope_3 | 0.011 |
| Hoist_rope_4 | 0.011 |
| Trip_rope | 0.004 |

## Files

- WK20_full_machine_v03.SLDASM (551 KB)
- WK20_full_machine_v03.STEP (4,256 KB)
- WK20_full_machine_v03_picture.png (304 KB)
- WK20_full_machine_v03_drawing.SLDDRW (863 KB)
- WK20_full_machine_v03_drawing.PDF (110 KB)
- 3_parts (folder)

Drawing: views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).
