# WK-20 GA assembly - build report (v06)

Built 2026-12-02 12:32 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1` from `params/wk20_envelope_params_v06.json`.
Pose: P_q3 = 0 deg, P_d4 = 6500 mm. **NOT FOR PUBLICATION**: the model contains assumed (A_) dimensions.

Assembly of 99 components from the part library `models/v06_continuous_ropes/3_parts` (reused unchanged: WK20_lower_works_v06, WK20_track_shoe_v06, WK20_crawler_drive_tumbler_v06, WK20_crawler_front_idler_v06, WK20_saddle_blocks_v06, WK20_handle_v06, WK20_dipper_v06, WK20_pitch_brace_rods_v06, WK20_pitch_brace_tubes_v06, WK20_bail_v06, WK20_dipper_door_v06, WK20_dipper_latch_bar_v06, WK20_dipper_trip_lever_v06; built: WK20_upper_works_house_boom_v06, WK20_hoist_drum_v06, WK20_trip_drum_v06): lower works, upper works, saddle, handle, dipper, pitch braces, door, 80 track shoes, 4 wheels, 5 ropes. Each part is rebuilt only when its own parameters or code change. v06 (user request 2026-12-02): each hoist rope line and the trip rope is one body from its far end over its sheave and round its drum to the clamp; the hoist and trip drums are their own turning parts. At the design pose: hoist 4.59 turns on the drum per line (1.59 live), trip 6.45 turns (3.45 live). Over the working range: hoist rope paid out (drum departure to the equalizer pin) 21237-32906 mm over the working range, so 3.25-5.14 turns on the drum per line (3 dead + 0.25-2.14 live); least gap between two lines' turns 10 mm; largest fleet angle of a back fall 0.80 deg. Trip rope paid out 4868-14240 mm, 3.25-8.22 turns on its drum (3 dead); largest fleet angle of the back run 2.4 deg.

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
| Boarding ladder outside the crawler plan at every swing angle (1 = yes; ladder 7004 mm, crawler corner 6696 mm from the swing axis) | 1 | 1 | +/-0  | PASS |
| Boarding ladder top rung level with the walkway (measured) | 3800 | 3800 | +/-0.5 mm | PASS |
| Carbody ground clearance | 670 | 670 | +/-0.5 mm | PASS |
| House width | 8530 | 8530 | +/-0.5 mm | PASS |
| House top | 7300 | 7300 | +/-0.5 mm | PASS |
| Rear end radius (upper works, plan) | 9340 | 9340 | +/-1 mm | PASS |
| Eye point (8450 up) inside operator cab (1 = yes) | 1 | 1 | +/-0  | PASS |
| Top of sheave | 16000 | 16000 | +/-0.5 mm | PASS |
| Front of sheave from swing axis | 15460 | 15460 | +/-0.5 mm | PASS |
| Boom foot pins share one axis (centre offset in the side view, measured) | 0 | 0 | +/-0.5 mm | PASS |
| Foot pin to sheave centre | 15500 | 15500 | +/-0.5 mm | PASS |
| Boom angle | 45 | 45 | +/-0.01 deg | PASS |
| Handle leg length | 9700 | 9700 | +/-0.5 mm | PASS |
| Handle angle (top edge of the leg) | 0 | 0 | +/-0.01 deg | PASS |
| Handle leg clearance to boom side | 100 | 100 | +/-0.5 mm | PASS |
| Tooth tip fwd | 18247.725 | 18247.725 | +/-0.5 mm | PASS |
| Tooth tip up | 8002.453 | 8002.453 | +/-0.5 mm | PASS |
| Bail pin centre fwd | 15725.228 | 15725.228 | +/-0.5 mm | PASS |
| Bail pin centre up | 11432.093 | 11432.093 | +/-0.5 mm | PASS |
| Dipper cavity volume (struck) | 20 | 20.453 | +/-2 m3 | PASS |
| Unintended body overlaps | 0 | 0 | +/-0 pairs | PASS |
| Hoist ropes: one continuous body per line from the equalizer pin round the drum to its clamp (bodies with two end faces) | 4 | 4 | +/-0 ropes | PASS |
| Hoist ropes: one end at the equalizer pin (worst, measured) | 0 | 0 | +/-2 mm | PASS |
| Hoist ropes: straight run tangent to the sheave (worst, measured from the equalizer end face) | 0 | 0 | +/-2 mm | PASS |
| Hoist rope in line with the bail: bail pins, equalizer pin and rope (worst angle, measured) | 0 | 0 | +/-0.1 deg | PASS |
| Hoist ropes: other end on the drum pitch circle at its clamp, after 4.59 turns (worst, measured) | 0 | 0 | +/-2 mm | PASS |
| Hoist drum turned so each clamp sits where its rope ends (worst angle, measured) | 0 | 0 | +/-0.5 deg | PASS |
| Trip rope: one continuous body from the bell crank eye over the guide sheave to its winch drum clamp (body with two end faces) | 1 | 1 | +/-0 ropes | PASS |
| Trip rope: one end at the bell crank eye (measured) | 0 | 0 | +/-2 mm | PASS |
| Trip rope: other end on the winch drum at its clamp, after 6.45 turns (measured) | 0 | 0 | +/-2 mm | PASS |
| Trip winch drum turned so its clamp sits where the rope ends (angle, measured) | 0 | 0 | +/-0.5 deg | PASS |
| Hoist back falls: largest fleet angle over the working range (from the winding layout) | 0 | 0.801 | +/-1.5 deg | PASS |
| Trip back run: largest fleet angle over the working range (guide sheave with a wide groove) | 0 | 2.352 | +/-2.5 deg | PASS |
| Pitch adjustment +/-5 deg about the handle pins: dipper clear of the handle (pairs) | 0 | 0 | +/-0 pairs | PASS |
| Pitch adjustment +/-5 deg: brace length change 52 mm inside the adjuster sleeve (1 = yes) | 1 | 1 | +/-0  | PASS |
| Saved hoist rope file: rope bodies on disk = design pose (volume) | 450.387 | 450.387 | +/-0.01 litre | PASS |
| Saved trip rope file: rope body on disk = design pose (volume) | 16.377 | 16.377 | +/-0.01 litre | PASS |
| Bolt heads in place (ring gear, roller path, crawler frames, gearcase covers, keepers) | 160 | 160 | +/-0 bolts | PASS |
| Keeper plates on pin ends (sheave shaft, boom foot, equalizer, bail and handle pins) | 10 | 10 | +/-0 plates | PASS |
| Pins added in v04 (sheave shaft, 4 gantry feet, 3 suspension, 4 wheel axles) | 12 | 12 | +/-0 pins | PASS |
| Drive motors (2 hoist, 2 swing, 1 crowd, 2 propel: M1 counts) | 7 | 7 | +/-0 motors | PASS |
| Swing pinions found | 2 | 2 | +/-0 pinions | PASS |
| Swing pinion root circle clear of the rack tooth tips by A_swing_mesh_clear (worst error) | 0 | 0 | +/-0.5 mm | PASS |
| Shipper pinions under the handle legs | 2 | 2 | +/-0 pinions | PASS |
| Rack teeth clear the pinion root circle by A_pinion_clear (worst error, measured) | 0 | 0 | +/-0.5 mm | PASS |
| Bodies with a material assigned (read back, every component instance) | 968 | 968 | +/-0 bodies | PASS |
| STEP export holds every component body (unique or per instance) | 1 | 1 | +/-0  | PASS |

56 passed, 0 failed.

## Overlaps

Intended (pins through their bores, ropes seated in the sheave or anchored); bores are not modelled:

| Body | Body | Overlap |
|-|-|-|
| Roller_L_6 | Crawler_roller_shaft_L_6 | 15.9 litre |
| Bolt_joint_crawler_shank_L_4 | Crawler_mount_L | 0.4 litre |
| Bolt_joint_crawler_shank_L_4 | Crawler_frame_L | 1.8 litre |
| Crawler_roller_bracket_in_R_3 | Crawler_roller_shaft_R_3 | 1.1 litre |
| Carbody | Trailing_cable_1 | 0.2 litre |
| Crawler_roller_shaft_R_6 | Crawler_roller_bracket_out_R_6 | 1.1 litre |
| Crawler_roller_shaft_R_6 | Roller_R_6 | 15.9 litre |
| Crawler_roller_shaft_R_6 | Crawler_roller_bracket_in_R_6 | 1.1 litre |
| Crawler_frame_end_idler_out_R | Wheel_axle_idler_R | 9.6 litre |
| Bolt_joint_crawler_shank_R_9 | Crawler_frame_R | 1.8 litre |
| Bolt_joint_crawler_shank_R_9 | Crawler_mount_R | 0.4 litre |
| Wheel_axle_tumbler_R | Crawler_frame_end_tumbler_in_R | 9.6 litre |
| Wheel_axle_tumbler_R | Crawler_frame_end_tumbler_out_R | 9.6 litre |
| Wheel_axle_tumbler_R | Tumbler_R | 98.2 litre |
| Crawler_roller_bracket_out_L_6 | Crawler_roller_shaft_L_6 | 1.1 litre |
| Bolt_joint_crawler_shank_L_7 | Crawler_mount_L | 0.4 litre |
| Bolt_joint_crawler_shank_L_7 | Crawler_frame_L | 1.8 litre |
| Roller_R_2 | Crawler_roller_shaft_R_2 | 15.9 litre |
| Crawler_roller_bracket_out_L_3 | Crawler_roller_shaft_L_3 | 1.1 litre |
| Crawler_roller_shaft_L_2 | Crawler_roller_bracket_in_L_2 | 1.1 litre |
| Crawler_roller_shaft_L_2 | Roller_L_2 | 15.9 litre |
| Crawler_roller_shaft_L_2 | Crawler_roller_bracket_out_L_2 | 1.1 litre |
| Crawler_roller_bracket_in_L_7 | Crawler_roller_shaft_L_7 | 1.1 litre |
| Bolt_joint_crawler_shank_R_1 | Crawler_frame_R | 1.8 litre |
| Bolt_joint_crawler_shank_R_1 | Crawler_mount_R | 0.4 litre |
| Crawler_roller_bracket_in_L_4 | Crawler_roller_shaft_L_4 | 1.1 litre |
| Roller_R_5 | Crawler_roller_shaft_R_5 | 15.9 litre |
| Crawler_roller_shaft_L_5 | Crawler_roller_bracket_in_L_5 | 1.1 litre |
| Crawler_roller_shaft_L_5 | Roller_L_5 | 15.9 litre |
| Crawler_roller_shaft_L_5 | Crawler_roller_bracket_out_L_5 | 1.1 litre |
| Crawler_roller_bracket_in_L_1 | Crawler_roller_shaft_L_1 | 1.1 litre |
| Bolt_joint_crawler_shank_R_12 | Crawler_frame_R | 1.8 litre |
| Bolt_joint_crawler_shank_R_12 | Crawler_mount_R | 0.4 litre |
| Crawler_frame_end_tumbler_out_L | Wheel_axle_tumbler_L | 9.6 litre |
| Roller_L_1 | Crawler_roller_shaft_L_1 | 15.9 litre |
| Bolt_joint_crawler_shank_L_10 | Crawler_mount_L | 0.4 litre |
| Bolt_joint_crawler_shank_L_10 | Crawler_frame_L | 1.8 litre |
| Crawler_roller_shaft_R_1 | Crawler_roller_bracket_in_R_1 | 1.1 litre |
| Crawler_roller_shaft_R_1 | Crawler_roller_bracket_out_R_1 | 1.1 litre |
| Crawler_roller_shaft_R_1 | Roller_R_1 | 15.9 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_2 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_5 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_8 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_11 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_3 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_6 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_9 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_1 | 0.4 litre |
| Crawler_mount_L | Bolt_joint_crawler_shank_L_12 | 0.4 litre |
| Crawler_roller_bracket_out_R_3 | Crawler_roller_shaft_R_3 | 1.1 litre |
| Bolt_joint_crawler_shank_R_4 | Crawler_frame_R | 1.8 litre |
| Bolt_joint_crawler_shank_R_4 | Crawler_mount_R | 0.4 litre |
| Trailing_cable_1 | Trailing_cable_2 | 0.1 litre |
| Roller_L_4 | Crawler_roller_shaft_L_4 | 15.9 litre |
| Bolt_joint_crawler_shank_L_2 | Crawler_frame_L | 1.8 litre |
| Crawler_roller_bracket_in_R_7 | Crawler_roller_shaft_R_7 | 1.1 litre |
| Crawler_roller_shaft_R_4 | Crawler_roller_bracket_in_R_4 | 1.1 litre |
| Crawler_roller_shaft_R_4 | Crawler_roller_bracket_out_R_4 | 1.1 litre |
| Crawler_roller_shaft_R_4 | Roller_R_4 | 15.9 litre |
| Bolt_joint_crawler_shank_R_7 | Crawler_frame_R | 1.8 litre |
| Bolt_joint_crawler_shank_R_7 | Crawler_mount_R | 0.4 litre |
| Wheel_axle_idler_R | Crawler_frame_end_idler_in_R | 9.6 litre |
| Wheel_axle_idler_R | Idler_R | 98.2 litre |
| Roller_L_7 | Crawler_roller_shaft_L_7 | 15.9 litre |
| Bolt_joint_crawler_shank_L_5 | Crawler_frame_L | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_10 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_2 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_5 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_8 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_11 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_3 | 1.8 litre |
| Crawler_frame_R | Bolt_joint_crawler_shank_R_6 | 1.8 litre |
| Crawler_roller_shaft_R_7 | Crawler_roller_bracket_out_R_7 | 1.1 litre |
| Crawler_roller_shaft_R_7 | Roller_R_7 | 15.9 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_10 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_2 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_5 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_8 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_11 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_3 | 0.4 litre |
| Crawler_mount_R | Bolt_joint_crawler_shank_R_6 | 0.4 litre |
| Crawler_roller_bracket_out_L_4 | Crawler_roller_shaft_L_4 | 1.1 litre |
| Bolt_joint_crawler_shank_L_8 | Crawler_frame_L | 1.8 litre |
| Crawler_roller_bracket_out_L_1 | Crawler_roller_shaft_L_1 | 1.1 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_11 | 1.8 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_3 | 1.8 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_6 | 1.8 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_9 | 1.8 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_1 | 1.8 litre |
| Crawler_frame_L | Bolt_joint_crawler_shank_L_12 | 1.8 litre |
| Roller_R_3 | Crawler_roller_shaft_R_3 | 15.9 litre |
| Crawler_roller_shaft_L_3 | Crawler_roller_bracket_in_L_3 | 1.1 litre |
| Crawler_roller_shaft_L_3 | Roller_L_3 | 15.9 litre |
| Crawler_roller_shaft_L_6 | Crawler_roller_bracket_in_L_6 | 1.1 litre |
| Crawler_frame_end_idler_in_L | Wheel_axle_idler_L | 9.6 litre |
| Crawler_roller_shaft_R_2 | Crawler_roller_bracket_in_R_2 | 1.1 litre |
| Crawler_roller_shaft_R_2 | Crawler_roller_bracket_out_R_2 | 1.1 litre |
| Crawler_roller_bracket_in_R_5 | Crawler_roller_shaft_R_5 | 1.1 litre |
| Crawler_roller_shaft_R_5 | Crawler_roller_bracket_out_R_5 | 1.1 litre |
| Crawler_roller_bracket_out_L_7 | Crawler_roller_shaft_L_7 | 1.1 litre |
| Wheel_axle_tumbler_L | Crawler_frame_end_tumbler_in_L | 9.6 litre |
| Wheel_axle_tumbler_L | Tumbler_L | 98.2 litre |
| Crawler_frame_end_idler_out_L | Wheel_axle_idler_L | 9.6 litre |
| Wheel_axle_idler_L | Idler_L | 98.2 litre |
| Sheave_shaft | Boom | 49.5 litre |
| Coupling_hoist_2 | Hoist_motor_shaft_2 | 11.4 litre |
| Boom_foot_pin_L | Boom_foot_lug_L_in | 8.5 litre |
| Boom_foot_pin_L | Boom_foot_lug_L_out | 8.5 litre |
| Boom_foot_pin_L | Boom | 14.1 litre |
| Motor_crowd | Base_motor_crowd | 1.8 litre |
| Motor_crowd | Flange_motor_crowd_2 | 1.6 litre |
| Motor_crowd | Flange_motor_crowd_1 | 1.0 litre |
| Coupling_hoist_1 | Hoist_motor_shaft_1 | 11.4 litre |
| Suspension_strand_4 | Susp_pin_gantry | 0.6 litre |
| Suspension_strand_4 | Susp_pin_boom_L | 0.6 litre |
| Suspension_strand_4 | Gantry | 1.9 litre |
| Suspension_strand_4 | Gantry_apex_box | 2.9 litre |
| Flange_aux_winch_2 | Drum_aux_winch | 0.2 litre |
| Flange_aux_winch_2 | Motor_aux_winch | 0.4 litre |
| Gantry_foot_pin_3 | Gantry | 22.8 litre |
| Trip_sheave_bracket_2 | Trip_sheave_pin | 0.2 litre |
| Drum_aux_winch | Flange_aux_winch_1 | 0.2 litre |
| Drum_aux_winch | Aux_winch_shaft | 0.5 litre |
| Boom_foot_lug_L_in | Deck | 33.6 litre |
| Bearing_shipper_R | Shipper_shaft | 31.4 litre |
| Bearing_shipper_R | Boom | 6.4 litre |
| Suspension_strand_3 | Susp_pin_gantry | 0.6 litre |
| Suspension_strand_3 | Susp_pin_boom_L | 0.6 litre |
| Suspension_strand_3 | Gantry | 1.9 litre |
| Suspension_strand_3 | Gantry_apex_box | 2.9 litre |
| Bolt_flange_motor_crowd_3 | Flange_motor_crowd_1 | 0.0 litre |
| Gearcase_trip_winch | Trip_motor_shaft | 0.2 litre |
| Gearcase_trip_winch | Trip_drum_shaft | 0.3 litre |
| Suspension_strand_2 | Susp_pin_gantry | 0.6 litre |
| Suspension_strand_2 | Gantry | 1.9 litre |
| Suspension_strand_2 | Gantry_apex_box | 2.9 litre |
| Suspension_strand_2 | Susp_pin_boom_R | 0.6 litre |
| Trip_sheave_flange_2 | Trip_sheave_pin | 0.1 litre |
| Flange_aux_winch_1 | Motor_aux_winch | 0.4 litre |
| Flange_motor_hoist_2_1 | Motor_hoist_2 | 1.9 litre |
| Hoist_motor_shaft_2 | Gearcase_hoist | 5.7 litre |
| Hoist_motor_shaft_2 | Motor_hoist_2 | 5.7 litre |
| Susp_pin_gantry | Suspension_strand_1 | 0.6 litre |
| Susp_pin_gantry | Gantry | 51.8 litre |
| Susp_pin_gantry | Gantry_apex_box | 50.3 litre |
| Suspension_strand_1 | Gantry | 1.9 litre |
| Suspension_strand_1 | Gantry_apex_box | 2.9 litre |
| Suspension_strand_1 | Susp_pin_boom_R | 0.6 litre |
| Shipper_pinion_L | Shipper_shaft | 98.2 litre |
| Gearcase_hoist | Hoist_motor_shaft_1 | 5.7 litre |
| Flange_motor_hoist_2_2 | Motor_hoist_2 | 1.9 litre |
| Shipper_shaft | Shipper_pinion_R | 98.2 litre |
| Shipper_shaft | Boom | 15.7 litre |
| Shipper_shaft | Bearing_shipper_L | 31.4 litre |
| Shipper_shaft | Saddle_L | 31.4 litre |
| Shipper_shaft | Saddle_R | 31.4 litre |
| Motor_trip_winch | Trip_motor_shaft | 0.2 litre |
| Boom_foot_pin_R | Boom | 14.1 litre |
| Boom_foot_pin_R | Boom_foot_lug_R_in | 8.5 litre |
| Boom_foot_pin_R | Boom_foot_lug_R_out | 8.5 litre |
| Trip_sheave | Trip_sheave_pin | 0.4 litre |
| Boom_foot_lug_L_out | Deck | 33.6 litre |
| Boom | Susp_pin_boom_L | 2.1 litre |
| Boom | Bearing_shipper_L | 6.4 litre |
| Boom | Susp_pin_boom_R | 2.1 litre |
| Gantry_foot_pin_2 | Gantry | 22.8 litre |
| Aux_winch_shaft | Motor_aux_winch | 0.5 litre |
| Gantry | Gantry_apex_box | 576.0 litre |
| Gantry | Gantry_foot_pin_4 | 22.8 litre |
| Gantry | Gantry_foot_pin_1 | 22.8 litre |
| Bolt_flange_motor_crowd_2 | Flange_motor_crowd_2 | 0.0 litre |
| Flange_motor_hoist_1_2 | Motor_hoist_1 | 1.9 litre |
| Boom_foot_lug_R_in | Deck | 33.6 litre |
| Motor_hoist_1 | Flange_motor_hoist_1_1 | 1.9 litre |
| Motor_hoist_1 | Hoist_motor_shaft_1 | 5.7 litre |
| Trip_sheave_pin | Trip_sheave_flange_1 | 0.1 litre |
| Trip_sheave_pin | Trip_sheave_bracket_1 | 0.2 litre |
| Sheave_L | Hoist_rope_3 | 0.0 litre |
| Sheave_R | Hoist_rope_2 | 0.0 litre |
| Deck | Boom_foot_lug_R_out | 33.6 litre |
| Flange_motor_crowd_2 | Bolt_flange_motor_crowd_1 | 0.0 litre |
| Bolt_flange_motor_crowd_4 | Flange_motor_crowd_1 | 0.0 litre |
| Trip_winch_plate_1 | Trip_drum_shaft | 0.2 litre |
| Trip_winch_plate_2 | Trip_drum_shaft | 0.2 litre |
| Handle_brace_lug_R_1 | Handle_R | 0.5 litre |
| Handle_brace_lug_R_1 | Brace_pin_R_1 | 0.7 litre |
| Handle_R | Handle_brace_lug_R_2 | 0.5 litre |
| Handle_R | Handle_pin_R | 15.7 litre |
| Handle_brace_lug_R_2 | Brace_pin_R_1 | 0.7 litre |
| Handle_L | Handle_brace_lug_L_2 | 0.5 litre |
| Handle_L | Handle_brace_lug_L_1 | 0.5 litre |
| Handle_L | Handle_pin_L | 15.7 litre |
| Handle_brace_lug_L_2 | Brace_pin_L_1 | 0.7 litre |
| Handle_brace_lug_L_1 | Brace_pin_L_1 | 0.7 litre |
| Door_lever_lug_1 | Door_lever_pin | 0.1 litre |
| Door_lever_pin | Door_lever_lug_2 | 0.1 litre |
| Door_lever_pin | Trip_lever_plate_2 | 0.1 litre |
| Door_lever_pin | Trip_lever_plate_1 | 0.1 litre |
| Dipper_door | Door_hinge_pin_R | 1.5 litre |
| Dipper_door | Door_hinge_pin_L | 1.5 litre |
| Door_latch | Door_latch_bar | 1.8 litre |
| Door_latch_bar | Trip_lever_link_pin | 0.4 litre |
| Trip_lever_link_pin | Trip_lever_plate_2 | 0.0 litre |
| Trip_lever_link_pin | Trip_lever_plate_1 | 0.0 litre |
| Trip_rope_socket | Trip_lever_eye_pin | 0.1 litre |
| Trip_rope_socket | Trip_rope | 0.0 litre |
| Trip_lever_eye_pin | Trip_lever_plate_2 | 0.0 litre |
| Trip_lever_eye_pin | Trip_lever_plate_1 | 0.0 litre |
| Trip_lever_eye_pin | Trip_rope | 0.0 litre |
| Lip_shroud_5 | Dipper | 3.3 litre |
| Lip_shroud_5 | Dipper_lip | 3.3 litre |
| Tooth_pin_1 | Tooth_1 | 0.7 litre |
| Lip_shroud_2 | Dipper | 3.3 litre |
| Lip_shroud_2 | Dipper_lip | 3.3 litre |
| Dipper_brace_lug_R_2 | Dipper | 0.5 litre |
| Dipper_brace_lug_R_2 | Brace_pin_R_2 | 0.7 litre |
| Tooth_4 | Tooth_pin_4 | 0.7 litre |
| Adapter_7 | Dipper | 7.4 litre |
| Adapter_7 | Dipper_lip | 7.3 litre |
| Dipper_lug_L_in | Handle_pin_L | 1.9 litre |
| Tooth_pin_7 | Tooth_7 | 0.7 litre |
| Adapter_2 | Dipper | 7.4 litre |
| Adapter_2 | Dipper_lip | 7.3 litre |
| Bail_pin_L | Dipper | 3.9 litre |
| Bail_pin_L | Bail | 4.9 litre |
| Door_hinge_pin_R | Dipper | 0.9 litre |
| Tooth_3 | Tooth_pin_3 | 0.7 litre |
| Adapter_6 | Dipper | 7.4 litre |
| Adapter_6 | Dipper_lip | 7.3 litre |
| Handle_pin_L | Dipper_lug_L_out | 1.9 litre |
| Lip_shroud_3 | Dipper | 3.3 litre |
| Lip_shroud_3 | Dipper_lip | 3.3 litre |
| Dipper_brace_lug_L_1 | Dipper | 0.5 litre |
| Dipper_brace_lug_L_1 | Brace_pin_L_2 | 0.7 litre |
| Tooth_pin_2 | Tooth_2 | 0.7 litre |
| Adapter_1 | Dipper | 7.4 litre |
| Adapter_1 | Dipper_lip | 7.3 litre |
| Dipper_lug_R_in | Handle_pin_R | 1.9 litre |
| Tooth_pin_5 | Tooth_5 | 0.7 litre |
| Lip_shroud_6 | Dipper | 3.3 litre |
| Lip_shroud_6 | Dipper_lip | 3.3 litre |
| Adapter_5 | Dipper | 7.4 litre |
| Adapter_5 | Dipper_lip | 7.3 litre |
| Bail_pin_R | Dipper | 3.9 litre |
| Bail_pin_R | Bail | 4.9 litre |
| Door_snubber_L | Dipper | 1.2 litre |
| Tooth_6 | Tooth_pin_6 | 0.7 litre |
| Dipper | Lip_shroud_4 | 3.3 litre |
| Dipper | Dipper_brace_lug_L_2 | 0.5 litre |
| Dipper | Lip_shroud_1 | 3.3 litre |
| Dipper | Dipper_brace_lug_R_1 | 0.5 litre |
| Dipper | Adapter_4 | 7.4 litre |
| Dipper | Door_hinge_pin_L | 0.9 litre |
| Dipper | Adapter_3 | 7.4 litre |
| Dipper | Door_snubber_R | 1.2 litre |
| Handle_pin_R | Dipper_lug_R_out | 1.9 litre |
| Lip_shroud_4 | Dipper_lip | 3.3 litre |
| Dipper_brace_lug_L_2 | Brace_pin_L_2 | 0.7 litre |
| Lip_shroud_1 | Dipper_lip | 3.3 litre |
| Dipper_brace_lug_R_1 | Brace_pin_R_2 | 0.7 litre |
| Adapter_4 | Dipper_lip | 7.3 litre |
| Dipper_lip | Adapter_3 | 7.3 litre |
| Pitch_brace_rod_R | Brace_pin_R_1 | 1.6 litre |
| Pitch_brace_rod_R | Pitch_brace_adjuster_R | 9.4 litre |
| Pitch_brace_rod_L | Brace_pin_L_1 | 1.6 litre |
| Pitch_brace_rod_L | Pitch_brace_adjuster_L | 9.4 litre |
| Pitch_brace_adjuster_L | Pitch_brace_tube_L | 14.7 litre |
| Pitch_brace_tube_R | Pitch_brace_adjuster_R | 14.7 litre |
| Pitch_brace_tube_R | Brace_pin_R_2 | 2.1 litre |
| Brace_pin_L_2 | Pitch_brace_tube_L | 2.1 litre |
| Bail | Equalizer | 3.0 litre |
| Equalizer | Equalizer_pin | 49.1 litre |
| Equalizer | Hoist_rope_1 | 0.5 litre |
| Equalizer | Hoist_rope_4 | 0.5 litre |
| Equalizer | Hoist_rope_3 | 0.5 litre |
| Equalizer | Hoist_rope_2 | 0.5 litre |
| Equalizer_pin | Hoist_rope_1 | 0.3 litre |
| Equalizer_pin | Hoist_rope_4 | 0.3 litre |
| Equalizer_pin | Hoist_rope_3 | 0.3 litre |
| Equalizer_pin | Hoist_rope_2 | 0.3 litre |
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
| Hoist_rope_1 | Rope_clamp_drum_1 | 0.5 litre |
| Hoist_rope_1 | Drum_hoist | 0.0 litre |
| Hoist_rope_4 | Rope_clamp_drum_4 | 0.5 litre |
| Hoist_rope_4 | Drum_hoist | 0.0 litre |
| Hoist_rope_3 | Rope_clamp_drum_3 | 0.5 litre |
| Hoist_rope_2 | Rope_clamp_drum_2 | 0.5 litre |
| Hoist_rope_2 | Drum_hoist | 0.0 litre |
| Trip_rope | Rope_clamp_trip | 0.1 litre |
| Trip_rope | Drum_trip_boom | 0.0 litre |
| Trip_drum_shaft | Drum_trip_boom_flange_1 | 0.1 litre |
| Trip_drum_shaft | Drum_trip_boom_flange_2 | 0.1 litre |
| Trip_drum_shaft | Drum_trip_boom | 2.7 litre |

Unintended: none.

## Working ranges (report only)

Handle angle q3 -51.2..22.9 deg, crowd d4 4200..8900 mm (A_q3_min/max, A_d4_min/max); shipper shaft 6502 mm along the boom, 0 mm off its centre line. Dumping radius to the centre of the rear opening, dumping height to the lower edge of the door opened 55 deg.

| Quantity | Model | OEM spec sheet (V) | Difference |
|-|-|-|-|
| Maximum digging radius | 20660 mm at q3 = 2.5 deg, full crowd | 21020 mm | -360 mm |
| Maximum height of cut | 12962 mm at q3 = 22.9 deg, d4 = 8900 | 13540 mm | -578 mm |
| Floor-level radius | 17330 mm (tip on the floor at full crowd, q3 = -40.1 deg) | 13770 mm | +3560 mm |
| Maximum dumping radius | 17655 mm at q3 = 6.1 deg, full crowd | 17500 mm | +155 mm |
| Maximum dumping height (door open) | 9904 mm at q3 = 22.9 deg, d4 = 8900 | 9070 mm | +834 mm |
| Dumping radius at maximum height | 17241 mm | 17300 mm | -59 mm |
| Dig depth below floor | 1639 mm | 1640 mm (TYHI list, secondary source) | -1 mm |

Checks: least straight hoist rope run at the highest handle angle 298 mm (at d4 = 6959; below 0 the equalizer would reach the sheave); handle legs' rear end 100 mm behind the saddle at full crowd.

Branding: name plate **SONU** with raised letters on the right-hand house wall; Author property = SONU.

## v03: what changed and where it came from

Evidence and scope: `notes/v03_scope_notes.md`. Field video VID20261008125835.mp4 (front view): 7 teeth with 6 lip shrouds between them, U-yoke bail pinned to both side walls, hoist ropes ending in a central equalizer, cab on the machine's right. Site photo IMG20261008125059: 4 hoist rope lines bail-to-sheave, handle running into the dipper's top-back, nothing crossing the dipper top (pitch braces end at the top-back corner). Photo 1 (left side): raised rear house section, blue box at the gantry apex. No video shows propel or the door opening: those motions are kinematic assumptions.

Side names: +Z is the machine's right side (operator facing the dipper). v01/v02 called it `_L`; v03 names follow the machine's own left and right.

## Materials (one per body, read back from SolidWorks)

SolidWorks library names stand in for the real material classes (general engineering practice for rope-shovel parts, not WK-20 OEM data; confirm against the TZ parts book). **Mass is not reported**: house, boom, counterweight and similar parts are solid envelopes, so a SolidWorks mass would be far from the OEM 779/792 t.

| Bodies (name starts with) | Count | SolidWorks material | Real material class |
|-|-|-|-|
| `Trip_rope_socket` | 1 | Cast Alloy Steel | cast steel rope socket |
| `Rope_clamp` | 5 | Plain Carbon Steel | rope clamp plate (steel) |
| `Bearing_` | 3 | Gray Cast Iron | cast-iron bearing housing; rolling bearing not modelled |
| `Hoist_motor_shaft` | 2 | AISI 4340 Steel, normalized | forged alloy-steel drive shaft |
| `Trip_drum_shaft` | 1 | AISI 4340 Steel, normalized | alloy-steel shaft |
| `Trip_motor_shaft` | 1 | AISI 4340 Steel, normalized | alloy-steel shaft |
| `Aux_winch_shaft` | 1 | AISI 4340 Steel, normalized | alloy-steel shaft |
| `Trip_sheave_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Trip_sheave` | 6 | Cast Carbon Steel | cast steel guide sheave |
| `Trip_winch` | 3 | Plain Carbon Steel | fabricated winch frame (steel plate) |
| `Trip_lever_eye_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Trip_lever_link_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Trip_lever` | 2 | Cast Alloy Steel | cast steel bell crank |
| `Door_lever_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pivot pin |
| `Door_lever_lug` | 2 | Cast Alloy Steel | steel lug welded to the door |
| `Latch_return_spring` | 1 | Alloy Steel | spring steel torsion spring |
| `Shipper_pinion` | 2 | AISI 4340 Steel, normalized | forged alloy-steel crowd pinion |
| `Crawler_roller_shaft` | 14 | AISI 4340 Steel, normalized | alloy-steel roller shaft |
| `Door_latch_bar` | 1 | AISI 4340 Steel, normalized | alloy-steel latch bar |
| `Latch_keeper` | 1 | Cast Alloy Steel | cast steel latch catch |
| `Flange_` | 53 | Plain Carbon Steel | bolted base flange (steel plate) |
| `Base_motor` | 1 | Plain Carbon Steel | fabricated motor cradle |
| `Motor_` | 9 | Gray Cast Iron | induction motor frame (cast iron or fabricated steel); stator, rotor and windings not modelled |
| `Brake_` | 8 | Alloy Steel | brake disc, shaft and caliper (steel) |
| `Drum_` | 10 | Cast Carbon Steel | rope drum, flanges, shafts and pedestal (cast or fabricated steel) |
| `Gearcase_` | 4 | Cast Carbon Steel | cast steel gearcase; gears not modelled |
| `Swing_pinion` | 4 | AISI 4340 Steel, normalized | forged alloy-steel pinion and shaft |
| `Collector_ring` | 6 | Copper | copper slip ring |
| `Collector_` | 3 | Plain Carbon Steel | collector core and brush housing (steel) |
| `Cabinet_` | 8 | Plain Carbon Steel | sheet-steel drive cabinet; power electronics not modelled |
| `Transformer_` | 2 | Plain Carbon Steel | sheet-steel enclosure; cast-resin coils and core not modelled |
| `Switchgear` | 1 | Plain Carbon Steel | sheet-steel switchgear cabinet |
| `Plinth_` | 2 | Plain Carbon Steel | fabricated steel machinery base |
| `Coupling_` | 2 | Cast Carbon Steel | motor-to-gearcase adapter |
| `Bolt_` | 413 | Alloy Steel | high-strength bolt, property class 10.9 (quenched and tempered alloy steel); head only |
| `Keeper_` | 10 | Plain Carbon Steel | pin keeper plate (mild steel) |
| `Sheave_shaft` | 1 | AISI 4340 Steel, normalized | forged alloy-steel shaft |
| `Gantry_foot_pin` | 4 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Susp_pin` | 3 | AISI 4340 Steel, normalized | alloy-steel pin (rope sockets) |
| `Wheel_axle` | 4 | AISI 4340 Steel, normalized | alloy-steel axle |
| `Shoe_` | 80 | Cast Alloy Steel | cast manganese or low-alloy steel track shoe |
| `Track_pin` | 80 | AISI 4340 Steel, normalized | hardened alloy-steel pin |
| `Tooth_pin` | 7 | AISI 4340 Steel, normalized | alloy-steel retaining pin |
| `Bail_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Equalizer_pin` | 1 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Handle_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Brace_pin` | 4 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Door_hinge_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
| `Boom_foot_pin` | 2 | AISI 4340 Steel, normalized | alloy-steel pin |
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
| `Hoist_` | 4 | Alloy Steel | steel wire rope (no wire-rope material in the library) |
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
| `Stairs` | 17 | Galvanized Steel | galvanised steel |
| `Railing` | 9 | Galvanized Steel | galvanised tube |
| `Boarding_ladder` | 3 | Galvanized Steel | galvanised steel |
| all other (structure) | 79 | ASTM A36 Steel | welded structural steel plate (high-strength low-alloy grade in practice) |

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
| Boom foot pin | 2 | 300 mm | one per side, each in double shear between two clevis lugs welded into the revolving frame |
| Shipper shaft | 1 | 500 mm | handle pitch axis, carries the crowd pinions |
| Centre pintle | 1 | 600 mm | swing centre |
| Hoist rope lines (bail to sheave) | 4 | 52 mm | 4 red lines in photo IMG20261008125059 (2 per sheave) |
| Hoist back falls (sheave to drum) | 0 | 52 mm | one per front line, in the same sheave groove: each rope runs dipper - over its groove - drum (photo IMG20261008125059: 2 ropes over each spoked sheave) |
| Boom point sheaves | 2 | outer 2170 mm (V), rope pitch 2050 mm | spoked pulleys (8 lightening holes), one groove per rope with 3 mm clearance; the rope wrap over the top is part of each hoist rope |
| Suspension strands | 4 | 90 mm | about 4 visible in photo 1 |
| Dipper trip rope | 1 | 32 mm | anchored on the trip winch drum under the boom (dead wraps and clamp), over the guide sheave, down to the bell crank on the door that pulls the latch bar |
| Trailing cable | 1 | 65 mm | OEM sheet: 300 m, 6.6 kV, 6-core 3x70 mm2 power + 2x35 earth + 1x35 pilot (2 bodies for the first metres) |
| Sheave shaft (boom point pin) | 1 | 300 mm | through both sheaves and the boom cheek plates; keeper plates both ends |
| Gantry foot pins | 4 | 220 mm | compression and tension members to the house roof |
| Suspension rope pins | 3 | 200 mm | rope sockets at the gantry top and at the boom point |
| Tumbler and idler axles | 4 | 350 mm | the wheels turn on these |

## Drives and electrical (v04 step 3)

Counts and ratings are V values from `M1/scripts/shovel_params_wk20.m` (OEM sheet and the October 2026 nameplate photos); the auxiliary transformer was read from its nameplate. Every size and position is an assumed (A) value: the layout follows the drum video VID20261009112113 (drum inside the house, two ropes rising through a roof opening, a small winch beside the drum) and the usual rope-shovel arrangement. The house is now walls and a roof, so the machinery stands inside it.

| Item | In model | Rating (source) | Where (A) |
|-|-|-|-|
| Hoist motors | 2 | 2 x 600 kW, 690 V, CRRC Yongji YJ56B1 (V, nameplate) | behind the drum on a plinth, coupled to the gearcase on the machine's left; disc brake on each free end |
| Hoist drum | 1 | pitch diameter 1970 mm (M1 R_drum = 0.985 m, Table II prior) | across the house, axis -2000 fwd, 5300 up; ropes leave over the top |
| Swing motors | 2 | 2 x 260 kW, 690 V, CRRC Yongji YJ80A1 (V, nameplate) | vertical, on planetary gearcases; pinions under the deck at the meshing distance from the swing rack |
| Crowd motor | 1 | 1 x 350 kW, 690 V (V, OEM sheet via M1) | on the crowd gearcase on the boom |
| Propel motors | 2 | 2 x 450 kW (V, OEM sheet via M1) | inboard of each propel gearcase |
| Dipper trip winch motor | 1 | not known (A) | with its gearbox on a frame bolted under the boom (boom-mounted trip motors: topology of other electric shovels) |
| Auxiliary winch | 1 | not known | small winch beside the hoist drum (drum video); purpose and rope not known, so its rope is not drawn |
| Collector rings | 6 | 6.6 kV supply (V) | on the swing axis, rising through the deck into a housing in the house |
| Drive cabinets | 8 | Siemens SINAMICS S120 line and motor modules (M1; cabinets seen in IMG20261008113841) | line-up on the machine's right wall |
| Auxiliary transformer | 1 | 300 kVA, 6600 / 690 / 415 V, Hainan Jinpan ZLSC-300/6.6 (V, nameplate) | left wall, rear |
| Main drive transformer | 1 | rating not known: assumed, not photographed (A) | left wall |
| 6.6 kV switchgear | 1 | not photographed (A) | left wall, front of the transformers |

Not modelled yet: gears inside the gearcases, cables and bus bars, the braking resistors, lubrication and air systems, the operator's console. Motion is still scripted (step 4 drives it from the motors).

## Bolts (v04; heads modelled, sizes and counts are A values)

No source we hold gives WK-20 bolt sizes or counts, so these are engineering assumptions (A) placed at the real bolted joints, to be replaced from the TZ parts book. Heads only: hexagon across flats 1.5 d, height 0.62 d; shanks, nuts and holes are not modelled.

| Joint | Bolts | Size (A) | Note |
|-|-|-|-|
| Ring gear (swing rack) to carbody | 48 | M36 | one ring on the rack flange |
| Lower roller path to carbody | 36 | M30 | inside the roller circle |
| Crawler frames to carbody | 24 | M48 | through the frame into a mounting pad on each carbody side (2 rows per side) |
| Propel gearcase covers | 16 | M30 | inner end of each gearcase |
| Pin keeper plates | 36 | M24 | 10 plates: sheave shaft, boom foot pin, equalizer pin, bail pins, handle pins |
| Total bolt heads | 413 |  |  |

Not yet bolted in the model: boom point cheek plates, crowd gearcase, cab, walkways, railings and stairs, dipper lip and wear liners.

## Bodies

| Body | Volume (m3) |
|-|-|
| Bolt_roller_path_31 | 0.000 |
| Roller_L_6 | 0.177 |
| Bolt_joint_crawler_shank_L_4 | 0.002 |
| Bolt_crawler_frame_L_9 | 0.000 |
| Crawler_roller_bracket_in_R_3 | 0.007 |
| Bolt_crawler_frame_R_8 | 0.000 |
| Bolt_ring_gear_15 | 0.000 |
| Carbody | 49.500 |
| Bolt_roller_path_32 | 0.000 |
| Crawler_roller_shaft_R_6 | 0.018 |
| Bolt_roller_path_33 | 0.000 |
| Crawler_frame_end_idler_out_R | 0.074 |
| Bolt_ring_gear_16 | 0.000 |
| Bolt_joint_crawler_shank_R_9 | 0.002 |
| Wheel_axle_tumbler_R | 0.117 |
| Bolt_flange_motor_propel_L_8 | 0.000 |
| Bolt_flange_motor_propel_R_3 | 0.000 |
| Crawler_roller_bracket_out_L_6 | 0.007 |
| Bolt_ring_gear_17 | 0.000 |
| Crawler_frame_end_tumbler_in_R | 0.074 |
| Bolt_joint_crawler_shank_L_7 | 0.002 |
| Bolt_ring_gear_18 | 0.000 |
| Bolt_crawler_frame_L_10 | 0.000 |
| Roller_R_2 | 0.177 |
| Crawler_roller_bracket_out_L_3 | 0.007 |
| Bolt_crawler_frame_R_9 | 0.000 |
| Bolt_ring_gear_19 | 0.000 |
| Flange_adapter_propel_R | 0.008 |
| Bolt_roller_path_35 | 0.000 |
| Bolt_roller_path_36 | 0.000 |
| Crawler_roller_shaft_L_2 | 0.018 |
| Crawler_roller_bracket_in_L_7 | 0.007 |
| Bolt_ring_gear_20 | 0.000 |
| Bolt_flange_motor_propel_L_1 | 0.000 |
| Bolt_flange_motor_propel_R_4 | 0.000 |
| Bolt_ring_gear_21 | 0.000 |
| Bolt_joint_crawler_shank_R_1 | 0.002 |
| Bolt_ring_gear_22 | 0.000 |
| Crawler_roller_bracket_in_L_4 | 0.007 |
| Bolt_crawler_frame_L_11 | 0.000 |
| Pintle | 0.113 |
| Bolt_crawler_frame_R_10 | 0.000 |
| Bolt_ring_gear_23 | 0.000 |
| Bolt_roller_path_1 | 0.000 |
| Collector_ring_3 | 0.013 |
| Bolt_gearcase_cover_R_7 | 0.000 |
| Roller_R_5 | 0.177 |
| Crawler_roller_shaft_L_5 | 0.018 |
| Bolt_roller_path_2 | 0.000 |
| Crawler_roller_bracket_in_L_1 | 0.007 |
| Bolt_ring_gear_24 | 0.000 |
| Bolt_flange_motor_propel_L_2 | 0.000 |
| Bolt_flange_motor_propel_R_5 | 0.000 |
| Bolt_joint_crawler_shank_R_12 | 0.002 |
| Bolt_ring_gear_25 | 0.000 |
| Crawler_frame_end_tumbler_out_L | 0.074 |
| Bolt_ring_gear_26 | 0.000 |
| Roller_L_1 | 0.177 |
| Bolt_joint_crawler_shank_L_10 | 0.002 |
| Crawler_roller_bracket_out_R_6 | 0.007 |
| Bolt_gearcase_cover_L_8 | 0.000 |
| Bolt_crawler_frame_R_11 | 0.000 |
| Bolt_ring_gear_27 | 0.000 |
| Bolt_roller_path_3 | 0.000 |
| Crawler_roller_shaft_R_1 | 0.018 |
| Crawler_mount_L | 0.640 |
| Bolt_roller_path_4 | 0.000 |
| Crawler_roller_bracket_out_R_3 | 0.007 |
| Bolt_joint_crawler_shank_R_4 | 0.002 |
| Bolt_ring_gear_28 | 0.000 |
| Trailing_cable_1 | 0.005 |
| Bolt_flange_motor_propel_L_3 | 0.000 |
| Bolt_flange_motor_propel_R_6 | 0.000 |
| Bolt_ring_gear_30 | 0.000 |
| Roller_L_4 | 0.177 |
| Bolt_joint_crawler_shank_L_2 | 0.002 |
| Crawler_roller_bracket_in_R_7 | 0.007 |
| Bolt_ring_gear_31 | 0.000 |
| Bolt_gearcase_cover_L_7 | 0.000 |
| Bolt_gearcase_cover_L_1 | 0.000 |
| Crawler_roller_shaft_R_4 | 0.018 |
| Bolt_crawler_frame_R_12 | 0.000 |
| Bolt_ring_gear_32 | 0.000 |
| Bolt_roller_path_6 | 0.000 |
| Bolt_crawler_frame_L_12 | 0.000 |
| Bolt_roller_path_34 | 0.000 |
| Crawler_roller_bracket_in_R_4 | 0.007 |
| Bolt_roller_path_7 | 0.000 |
| Bolt_joint_crawler_shank_R_7 | 0.002 |
| Wheel_axle_idler_R | 0.117 |
| Bolt_ring_gear_33 | 0.000 |
| Bolt_flange_motor_propel_L_4 | 0.000 |
| Roller_L_7 | 0.177 |
| Bolt_joint_crawler_shank_L_5 | 0.002 |
| Bolt_ring_gear_34 | 0.000 |
| Crawler_frame_R | 6.870 |
| Crawler_roller_bracket_in_R_1 | 0.007 |
| Bolt_ring_gear_35 | 0.000 |
| Crawler_roller_shaft_R_7 | 0.018 |
| Bolt_gearcase_cover_L_2 | 0.000 |
| Bolt_gearcase_cover_R_8 | 0.000 |
| Bolt_ring_gear_36 | 0.000 |
| Crawler_frame_end_tumbler_out_R | 0.074 |
| Bolt_roller_path_8 | 0.000 |
| Bolt_crawler_frame_L_1 | 0.000 |
| Bolt_flange_motor_propel_L_7 | 0.000 |
| Collector_core | 0.134 |
| Crawler_mount_R | 0.640 |
| Crawler_roller_bracket_out_L_4 | 0.007 |
| Bolt_roller_path_9 | 0.000 |
| Collector_ring_5 | 0.013 |
| Bolt_roller_path_5 | 0.000 |
| Bolt_joint_crawler_shank_L_8 | 0.002 |
| Bolt_flange_motor_propel_L_5 | 0.000 |
| Bolt_ring_gear_37 | 0.000 |
| Crawler_roller_bracket_out_L_1 | 0.007 |
| Crawler_frame_L | 6.870 |
| Motor_propel_L | 1.018 |
| Bolt_ring_gear_38 | 0.000 |
| Roller_R_3 | 0.177 |
| Bolt_gearcase_cover_L_3 | 0.000 |
| Bolt_gearcase_cover_R_1 | 0.000 |
| Bolt_ring_gear_39 | 0.000 |
| Crawler_roller_shaft_L_3 | 0.018 |
| Bolt_roller_path_10 | 0.000 |
| Crawler_roller_bracket_in_L_5 | 0.007 |
| Bolt_crawler_frame_L_2 | 0.000 |
| Bolt_crawler_frame_R_1 | 0.000 |
| Bolt_roller_path_11 | 0.000 |
| Bolt_joint_crawler_shank_R_10 | 0.002 |
| Bolt_roller_path_12 | 0.000 |
| Bolt_flange_motor_propel_L_6 | 0.000 |
| Crawler_roller_bracket_in_L_2 | 0.007 |
| Bolt_ring_gear_40 | 0.000 |
| Propel_gearcase_L | 0.995 |
| Bolt_ring_gear_41 | 0.000 |
| Crawler_roller_shaft_L_6 | 0.018 |
| Bolt_gearcase_cover_L_4 | 0.000 |
| Crawler_frame_end_idler_in_L | 0.074 |
| Bolt_gearcase_cover_R_2 | 0.000 |
| Bolt_ring_gear_42 | 0.000 |
| Bolt_roller_path_13 | 0.000 |
| Roller_R_6 | 0.177 |
| Collector_ring_2 | 0.013 |
| Bolt_crawler_frame_L_3 | 0.000 |
| Bolt_crawler_frame_R_2 | 0.000 |
| Bolt_joint_crawler_shank_R_2 | 0.002 |
| Crawler_roller_bracket_out_R_7 | 0.007 |
| Bolt_roller_path_14 | 0.000 |
| Bolt_roller_path_15 | 0.000 |
| Roller_L_2 | 0.177 |
| Bolt_joint_crawler_shank_L_11 | 0.002 |
| Crawler_roller_bracket_out_R_4 | 0.007 |
| Bolt_ring_gear_43 | 0.000 |
| Crawler_roller_shaft_R_2 | 0.018 |
| Bolt_ring_gear_44 | 0.000 |
| Bolt_gearcase_cover_L_5 | 0.000 |
| Bolt_gearcase_cover_R_3 | 0.000 |
| Bolt_ring_gear_45 | 0.000 |
| Crawler_roller_bracket_out_R_1 | 0.007 |
| Bolt_roller_path_16 | 0.000 |
| Bolt_joint_crawler_shank_R_5 | 0.002 |
| Bolt_crawler_frame_L_4 | 0.000 |
| Trailing_cable_2 | 0.020 |
| Bolt_crawler_frame_R_3 | 0.000 |
| Swing_rack | 0.939 |
| Bolt_roller_path_17 | 0.000 |
| Roller_L_5 | 0.177 |
| Bolt_joint_crawler_shank_L_3 | 0.002 |
| Bolt_roller_path_18 | 0.000 |
| Crawler_roller_bracket_in_R_5 | 0.007 |
| Bolt_ring_gear_46 | 0.000 |
| Crawler_roller_shaft_R_5 | 0.018 |
| Crawler_roller_bracket_out_L_7 | 0.007 |
| Bolt_ring_gear_47 | 0.000 |
| Crawler_roller_bracket_in_R_2 | 0.007 |
| Bolt_gearcase_cover_L_6 | 0.000 |
| Bolt_joint_crawler_shank_R_8 | 0.002 |
| Wheel_axle_tumbler_L | 0.117 |
| Bolt_gearcase_cover_R_4 | 0.000 |
| Bolt_ring_gear_48 | 0.000 |
| Bolt_roller_path_19 | 0.000 |
| Bolt_crawler_frame_L_5 | 0.000 |
| Bolt_crawler_frame_R_4 | 0.000 |
| Roller_circle | 1.433 |
| Bolt_roller_path_20 | 0.000 |
| Roller_R_1 | 0.177 |
| Bolt_joint_crawler_shank_L_6 | 0.002 |
| Crawler_frame_end_idler_in_R | 0.074 |
| Bolt_roller_path_21 | 0.000 |
| Crawler_roller_bracket_out_L_5 | 0.007 |
| Flange_adapter_propel_L | 0.008 |
| Collector_ring_6 | 0.013 |
| Bolt_ring_gear_1 | 0.000 |
| Flange_motor_propel_R | 0.010 |
| Bolt_ring_gear_2 | 0.000 |
| Crawler_roller_shaft_L_1 | 0.018 |
| Crawler_roller_bracket_out_L_2 | 0.007 |
| Bolt_gearcase_cover_R_5 | 0.000 |
| Bolt_ring_gear_3 | 0.000 |
| Bolt_roller_path_22 | 0.000 |
| Bolt_crawler_frame_L_6 | 0.000 |
| Bolt_joint_crawler_shank_L_9 | 0.002 |
| Bolt_crawler_frame_R_5 | 0.000 |
| Bolt_ring_gear_29 | 0.000 |
| Bolt_roller_path_23 | 0.000 |
| Collector_ring_4 | 0.013 |
| Crawler_roller_bracket_in_L_6 | 0.007 |
| Motor_propel_R | 1.018 |
| Bolt_roller_path_24 | 0.000 |
| Roller_R_4 | 0.177 |
| Bolt_ring_gear_4 | 0.000 |
| Bolt_flange_motor_propel_R_8 | 0.000 |
| Crawler_roller_shaft_L_4 | 0.018 |
| Crawler_roller_bracket_in_L_3 | 0.007 |
| Bolt_ring_gear_5 | 0.000 |
| Bolt_gearcase_cover_R_6 | 0.000 |
| Bolt_ring_gear_6 | 0.000 |
| Bolt_joint_crawler_shank_R_11 | 0.002 |
| Bolt_roller_path_25 | 0.000 |
| Bolt_crawler_frame_L_7 | 0.000 |
| Bolt_crawler_frame_R_6 | 0.000 |
| Bolt_ring_gear_7 | 0.000 |
| Crawler_frame_end_idler_out_L | 0.074 |
| Bolt_roller_path_26 | 0.000 |
| Propel_gearcase_R | 0.995 |
| Bolt_joint_crawler_shank_L_1 | 0.002 |
| Bolt_roller_path_27 | 0.000 |
| Crawler_frame_end_tumbler_in_L | 0.074 |
| Crawler_roller_shaft_L_7 | 0.018 |
| Bolt_ring_gear_8 | 0.000 |
| Bolt_flange_motor_propel_R_7 | 0.000 |
| Bolt_flange_motor_propel_R_1 | 0.000 |
| Roller_R_7 | 0.177 |
| Bolt_ring_gear_9 | 0.000 |
| Crawler_roller_bracket_out_R_5 | 0.007 |
| Bolt_joint_crawler_shank_R_3 | 0.002 |
| Bolt_ring_gear_10 | 0.000 |
| Bolt_roller_path_28 | 0.000 |
| Collector_ring_1 | 0.013 |
| Bolt_crawler_frame_L_8 | 0.000 |
| Bolt_crawler_frame_R_7 | 0.000 |
| Bolt_ring_gear_11 | 0.000 |
| Roller_L_3 | 0.177 |
| Bolt_joint_crawler_shank_L_12 | 0.002 |
| Bolt_roller_path_29 | 0.000 |
| Crawler_roller_bracket_out_R_2 | 0.007 |
| Bolt_roller_path_30 | 0.000 |
| Crawler_roller_shaft_R_3 | 0.018 |
| Bolt_ring_gear_12 | 0.000 |
| Flange_motor_propel_L | 0.010 |
| Bolt_flange_motor_propel_R_2 | 0.000 |
| Crawler_roller_bracket_in_R_6 | 0.007 |
| Bolt_joint_crawler_shank_R_6 | 0.002 |
| Wheel_axle_idler_L | 0.117 |
| Bolt_ring_gear_13 | 0.000 |
| Bolt_ring_gear_14 | 0.000 |
| Bolt_keeper_boom_foot_R_2 | 0.000 |
| Bolt_flange_collector_housing_3 | 0.000 |
| Cab_window_front | 0.077 |
| Bolt_keeper_boom_foot_R_3 | 0.000 |
| Bolt_flange_collector_housing_4 | 0.000 |
| Bolt_flange_collector_housing_5 | 0.000 |
| Bolt_flange_collector_housing_6 | 0.000 |
| Bolt_flange_collector_housing_7 | 0.000 |
| Collector_housing | 0.216 |
| Bolt_flange_crowd_gearcase_L_1 | 0.000 |
| Brake_post_hoist_2 | 0.008 |
| Bolt_flange_collector_housing_8 | 0.000 |
| Bolt_flange_gearcase_swing_R_1 | 0.000 |
| Bolt_joint_trip_winch_1 | 0.000 |
| Sheave_shaft | 0.106 |
| Bolt_flange_gearcase_swing_L_2 | 0.000 |
| Bolt_flange_gearcase_swing_L_3 | 0.000 |
| Boom_walkway_1 | 0.115 |
| Railing_R | 0.078 |
| Bolt_flange_gearcase_swing_L_4 | 0.000 |
| Coupling_hoist_2 | 0.085 |
| Drum_hoist_pedestal | 0.288 |
| Bolt_flange_gearcase_swing_L_5 | 0.000 |
| Bolt_joint_drum_bearing_1 | 0.000 |
| House_raised | 49.368 |
| Boom_foot_pin_L | 0.033 |
| Bolt_flange_gearcase_swing_L_6 | 0.000 |
| Bolt_joint_drum_bearing_2 | 0.000 |
| Bolt_flange_gearcase_swing_L_7 | 0.000 |
| Bolt_joint_drum_bearing_3 | 0.000 |
| Boarding_ladder | 0.029 |
| Motor_crowd | 0.891 |
| Coupling_hoist_1 | 0.085 |
| Bolt_joint_trip_winch_4 | 0.000 |
| Bolt_flange_gearcase_swing_L_8 | 0.000 |
| Suspension_strand_4 | 0.096 |
| Flange_aux_winch_2 | 0.007 |
| Gearcase_swing_R | 0.942 |
| Bolt_joint_collector_lid_1 | 0.000 |
| Gantry_foot_pin_3 | 0.029 |
| Bolt_flange_operator_cab_1 | 0.000 |
| Bolt_flange_crowd_gearcase_L_3 | 0.000 |
| Brake_caliper_hoist_1 | 0.018 |
| Bolt_flange_operator_cab_2 | 0.000 |
| Bolt_flange_operator_cab_3 | 0.000 |
| Bolt_joint_trip_sheave_2 | 0.000 |
| Boarding_ladder_grab_2 | 0.003 |
| Bolt_flange_operator_cab_4 | 0.000 |
| Trip_sheave_bracket_2 | 0.008 |
| Bolt_flange_operator_cab_5 | 0.000 |
| Flange_crowd_gearcase_L | 0.004 |
| Brand_text_2 | 0.001 |
| Drum_aux_winch | 0.079 |
| Bolt_flange_operator_cab_6 | 0.000 |
| Boom_foot_lug_L_in | 0.070 |
| Bolt_joint_trip_sheave_4 | 0.000 |
| Bearing_shipper_R | 0.102 |
| Cab_roof | 0.853 |
| Bolt_flange_operator_cab_7 | 0.000 |
| Suspension_strand_3 | 0.096 |
| Bolt_flange_house_filter_R_1 | 0.000 |
| Bolt_flange_operator_cab_8 | 0.000 |
| Flange_house_filter_L_4 | 0.005 |
| Railing_front | 0.082 |
| Flange_house_filter_R_1 | 0.005 |
| Brake_caliper_hoist_2 | 0.018 |
| Bolt_flange_drum_hoist_pedestal_2 | 0.000 |
| Bolt_flange_motor_crowd_3 | 0.000 |
| Bolt_flange_drum_hoist_pedestal_3 | 0.000 |
| Flange_drive_cabinets_1 | 0.016 |
| Bolt_flange_drum_hoist_pedestal_4 | 0.000 |
| Stairs_stringer_inner | 0.020 |
| Bolt_joint_caliper_hoist_2_2 | 0.000 |
| Bolt_flange_drum_hoist_pedestal_5 | 0.000 |
| Crowd_gearcase | 0.980 |
| Railing_L | 0.123 |
| Bolt_flange_drum_hoist_pedestal_6 | 0.000 |
| Gearcase_trip_winch | 0.017 |
| Bolt_flange_aux_winch_6 | 0.000 |
| Bolt_flange_drum_hoist_pedestal_7 | 0.000 |
| Bolt_flange_drum_hoist_pedestal_8 | 0.000 |
| Suspension_strand_2 | 0.096 |
| Trip_sheave_flange_2 | 0.008 |
| Flange_gearcase_swing_R | 0.011 |
| Swing_pinion_shaft_R | 0.085 |
| Bolt_flange_motor_hoist_1_1 | 0.000 |
| Bolt_flange_motor_hoist_1_2 | 0.000 |
| Bolt_flange_motor_hoist_1_4 | 0.000 |
| Railing_walkway_L | 0.144 |
| Flange_aux_winch_1 | 0.007 |
| Flange_motor_hoist_2_1 | 0.055 |
| Bolt_flange_motor_hoist_1_5 | 0.000 |
| Bolt_flange_gearcase_swing_R_2 | 0.000 |
| Bolt_flange_motor_hoist_1_6 | 0.000 |
| Bolt_flange_gearcase_swing_R_3 | 0.000 |
| Bolt_flange_motor_hoist_2_1 | 0.000 |
| Bolt_flange_gearcase_swing_R_4 | 0.000 |
| Bolt_flange_motor_hoist_2_2 | 0.000 |
| Counterweight | 90.257 |
| Hoist_motor_shaft_2 | 0.023 |
| Bolt_flange_gearcase_swing_R_5 | 0.000 |
| Bolt_flange_motor_hoist_2_3 | 0.000 |
| Susp_pin_gantry | 0.052 |
| Bolt_flange_gearcase_swing_R_6 | 0.000 |
| Bolt_flange_motor_hoist_2_4 | 0.000 |
| Suspension_strand_1 | 0.096 |
| Bolt_flange_gearcase_swing_R_7 | 0.000 |
| Bolt_flange_motor_hoist_2_5 | 0.000 |
| Flange_switchgear_hv_2 | 0.003 |
| Bolt_flange_gearcase_swing_R_8 | 0.000 |
| Flange_switchgear_hv_3 | 0.003 |
| Bolt_joint_collector_lid_2 | 0.000 |
| Bolt_flange_gearcase_hoist_5 | 0.000 |
| Bolt_keeper_boom_foot_L_2 | 0.000 |
| Bolt_joint_collector_lid_3 | 0.000 |
| Plinth_aux_winch | 0.165 |
| Bolt_keeper_boom_foot_L_3 | 0.000 |
| Trip_sheave_base | 0.010 |
| Bolt_joint_collector_lid_4 | 0.000 |
| Flange_drive_cabinets_2 | 0.002 |
| Bolt_keeper_boom_foot_L_4 | 0.000 |
| Bolt_joint_collector_lid_5 | 0.000 |
| Collector_housing_lid | 0.066 |
| House_filter_R | 2.352 |
| Keeper_sheave_L | 0.014 |
| Bolt_joint_collector_lid_6 | 0.000 |
| Bolt_joint_caliper_hoist_1_2 | 0.000 |
| Bolt_keeper_sheave_R_1 | 0.000 |
| Railing_landing_outer | 0.034 |
| Bolt_joint_collector_lid_7 | 0.000 |
| Cab_window_side | 0.057 |
| Bolt_joint_collector_lid_8 | 0.000 |
| Stairs_tread_2 | 0.008 |
| Walkway_R | 0.927 |
| Bolt_flange_house_filter_R_2 | 0.000 |
| Swing_pinion_R | 0.051 |
| Stairs_tread_5 | 0.008 |
| Flange_operator_cab_1 | 0.009 |
| Bolt_flange_house_filter_R_3 | 0.000 |
| Stairs_tread_8 | 0.008 |
| Shipper_pinion_L | 0.132 |
| Bolt_joint_trip_winch_2 | 0.000 |
| Brand_plate | 0.062 |
| Bolt_flange_house_filter_R_4 | 0.000 |
| Gearcase_hoist | 11.072 |
| Stairs_tread_12 | 0.008 |
| Bolt_flange_house_filter_R_5 | 0.000 |
| Stairs_tread_1 | 0.008 |
| Flange_motor_hoist_2_2 | 0.055 |
| Shipper_shaft | 0.589 |
| Bolt_flange_house_filter_R_6 | 0.000 |
| Stairs_tread_4 | 0.008 |
| Flange_gearcase_hoist_1 | 0.002 |
| Flange_drum_hoist_pedestal_4 | 0.003 |
| Keeper_sheave_R | 0.014 |
| Bolt_flange_house_filter_R_7 | 0.000 |
| Stairs_tread_7 | 0.008 |
| Flange_gearcase_hoist_2 | 0.002 |
| Bolt_flange_house_filter_R_8 | 0.000 |
| Stairs_tread_11 | 0.008 |
| Brake_shaft_hoist_2 | 0.005 |
| Bolt_flange_house_filter_R_9 | 0.000 |
| Stairs_tread_14 | 0.008 |
| Bolt_flange_house_filter_R_10 | 0.000 |
| Stairs_tread_3 | 0.008 |
| Motor_trip_winch | 0.028 |
| Boom_foot_pin_R | 0.033 |
| Stairs_tread_6 | 0.008 |
| Stairs_tread_9 | 0.008 |
| Stairs_tread_13 | 0.008 |
| Trip_sheave | 0.018 |
| Boom_foot_lug_L_out | 0.070 |
| Bolt_flange_drive_cabinets_10 | 0.000 |
| Shipper_pinion_R | 0.132 |
| Flange_gearcase_swing_L | 0.011 |
| Bolt_flange_crowd_gearcase_R_1 | 0.000 |
| Bolt_flange_aux_winch_1 | 0.000 |
| Boom | 5.827 |
| Bolt_flange_transformer_auxiliary_5 | 0.000 |
| Bolt_flange_aux_winch_2 | 0.000 |
| Bolt_flange_crowd_gearcase_R_3 | 0.000 |
| Flange_plinth_hoist_motors_2 | 0.007 |
| Bolt_flange_aux_winch_3 | 0.000 |
| Flange_plinth_hoist_motors_3 | 0.007 |
| Bolt_flange_aux_winch_4 | 0.000 |
| Susp_pin_boom_L | 0.014 |
| Flange_switchgear_hv_1 | 0.004 |
| Flange_plinth_aux_winch_4 | 0.002 |
| Bolt_flange_aux_winch_5 | 0.000 |
| Gantry_foot_pin_2 | 0.029 |
| Aux_winch_shaft | 0.001 |
| Gantry | 10.410 |
| Flange_operator_cab_2 | 0.007 |
| Bolt_flange_motor_swing_L_1 | 0.000 |
| Bolt_flange_motor_crowd_2 | 0.000 |
| Railing_stair | 0.045 |
| Bolt_flange_plinth_hoist_motors_1 | 0.000 |
| Railing_walkway_R_front | 0.068 |
| Flange_motor_hoist_1_2 | 0.055 |
| Keeper_boom_foot_L | 0.007 |
| Bolt_flange_crowd_gearcase_L_2 | 0.000 |
| Bolt_keeper_sheave_L_2 | 0.000 |
| Bolt_joint_caliper_hoist_2_1 | 0.000 |
| Bolt_flange_house_filter_L_10 | 0.000 |
| Boom_foot_lug_R_in | 0.070 |
| Gantry_apex_box | 1.152 |
| Motor_swing_L | 0.653 |
| Motor_hoist_1 | 1.901 |
| Flange_motor_swing_R | 0.009 |
| Flange_house_filter_L_1 | 0.005 |
| Flange_house_filter_R_2 | 0.005 |
| Bearing_drum_hoist | 0.087 |
| Flange_house_filter_L_2 | 0.004 |
| House_rear | 18.804 |
| Flange_house_filter_R_3 | 0.004 |
| Brake_post_hoist_1 | 0.008 |
| Flange_house_filter_L_3 | 0.004 |
| Flange_house_filter_R_4 | 0.004 |
| Bolt_keeper_boom_foot_R_4 | 0.000 |
| Boom_walkway_2 | 0.245 |
| Flange_transformer_main_drive_2 | 0.004 |
| Base_motor_crowd | 0.189 |
| Flange_transformer_main_drive_3 | 0.004 |
| Flange_gearcase_hoist_3 | 0.018 |
| Bolt_joint_trip_sheave_1 | 0.000 |
| Trip_sheave_pin | 0.001 |
| Bolt_joint_trip_sheave_3 | 0.000 |
| Cabinet_drive_1 | 0.792 |
| Switchgear_hv | 2.640 |
| Bolt_joint_drum_bearing_4 | 0.000 |
| Sheave_L | 0.472 |
| House_filter_L | 2.352 |
| Bolt_flange_switchgear_hv_6 | 0.000 |
| Bearing_shipper_L | 0.102 |
| Sheave_R | 0.472 |
| Gearcase_swing_L | 0.942 |
| Bolt_flange_motor_swing_R_1 | 0.000 |
| Transformer_main_drive | 7.084 |
| Trip_motor_shaft | 0.000 |
| Bolt_flange_transformer_main_drive_3 | 0.000 |
| Gantry_foot_pin_4 | 0.029 |
| House | 12.411 |
| Walkway_L | 0.927 |
| Bolt_flange_drive_cabinets_1 | 0.000 |
| Bolt_flange_drive_cabinets_2 | 0.000 |
| Keeper_boom_foot_R | 0.007 |
| Flange_transformer_auxiliary_2 | 0.005 |
| Bolt_flange_drive_cabinets_3 | 0.000 |
| Brake_shaft_hoist_1 | 0.005 |
| Flange_motor_hoist_1_1 | 0.055 |
| Bolt_flange_plinth_aux_winch_1 | 0.000 |
| Deck | 93.470 |
| Stairs_landing | 0.170 |
| Bolt_flange_drive_cabinets_4 | 0.000 |
| Bolt_keeper_sheave_R_2 | 0.000 |
| Flange_plinth_hoist_motors_1 | 0.009 |
| Bolt_joint_caliper_hoist_1_1 | 0.000 |
| Bolt_flange_drive_cabinets_5 | 0.000 |
| Bolt_keeper_sheave_R_3 | 0.000 |
| Railing_landing_front | 0.015 |
| Transformer_auxiliary | 3.344 |
| Bolt_flange_drive_cabinets_6 | 0.000 |
| Motor_aux_winch | 0.137 |
| Cab_door | 0.057 |
| Bolt_joint_trip_winch_3 | 0.000 |
| Bolt_keeper_sheave_R_4 | 0.000 |
| Bolt_flange_drive_cabinets_7 | 0.000 |
| Bolt_flange_gearcase_hoist_1 | 0.000 |
| Bolt_flange_motor_swing_L_2 | 0.000 |
| Bolt_flange_drive_cabinets_8 | 0.000 |
| Bolt_flange_gearcase_hoist_2 | 0.000 |
| Bolt_flange_motor_swing_L_3 | 0.000 |
| Bolt_flange_drive_cabinets_9 | 0.000 |
| Swing_pinion_shaft_L | 0.085 |
| Bolt_flange_gearcase_hoist_3 | 0.000 |
| Bolt_flange_motor_swing_L_4 | 0.000 |
| Bolt_flange_gearcase_hoist_4 | 0.000 |
| Bolt_flange_collector_housing_1 | 0.000 |
| Bolt_flange_motor_swing_L_5 | 0.000 |
| Cabinet_drive_2 | 0.792 |
| Bolt_flange_gearcase_hoist_6 | 0.000 |
| Bolt_flange_motor_swing_L_6 | 0.000 |
| Cabinet_drive_3 | 0.792 |
| Flange_motor_crowd_2 | 0.025 |
| Bolt_flange_house_filter_L_1 | 0.000 |
| Bolt_flange_gearcase_hoist_7 | 0.000 |
| Bolt_flange_motor_swing_L_7 | 0.000 |
| Cabinet_drive_4 | 0.792 |
| Bolt_flange_house_filter_L_2 | 0.000 |
| Bolt_flange_gearcase_hoist_8 | 0.000 |
| Bolt_flange_motor_swing_L_8 | 0.000 |
| Cabinet_drive_5 | 0.792 |
| Bolt_flange_house_filter_L_3 | 0.000 |
| Bolt_flange_gearcase_hoist_9 | 0.000 |
| Cabinet_drive_6 | 0.792 |
| Bolt_flange_house_filter_L_4 | 0.000 |
| Bolt_flange_gearcase_hoist_10 | 0.000 |
| Bolt_flange_motor_crowd_4 | 0.000 |
| Cabinet_drive_7 | 0.792 |
| Bolt_flange_house_filter_L_5 | 0.000 |
| Bolt_flange_gearcase_hoist_11 | 0.000 |
| Cabinet_drive_8 | 0.792 |
| Bolt_flange_house_filter_L_6 | 0.000 |
| Bolt_flange_gearcase_hoist_12 | 0.000 |
| Bolt_flange_house_filter_L_7 | 0.000 |
| Bolt_flange_gearcase_hoist_13 | 0.000 |
| Flange_transformer_main_drive_1 | 0.008 |
| Bolt_flange_gearcase_swing_L_1 | 0.000 |
| Bolt_flange_house_filter_L_8 | 0.000 |
| Flange_drum_hoist_pedestal_1 | 0.003 |
| Operator_cab | 17.123 |
| Bolt_flange_gearcase_hoist_14 | 0.000 |
| Bolt_flange_transformer_auxiliary_1 | 0.000 |
| Trip_sheave_flange_1 | 0.008 |
| Boom_foot_lug_R_out | 0.070 |
| Trip_winch_plate_1 | 0.008 |
| Bolt_flange_house_filter_L_9 | 0.000 |
| Flange_drum_hoist_pedestal_2 | 0.001 |
| Bolt_flange_transformer_auxiliary_2 | 0.000 |
| Brake_disc_hoist_1 | 0.106 |
| Flange_drum_hoist_pedestal_3 | 0.001 |
| Bolt_flange_transformer_auxiliary_3 | 0.000 |
| Brand_text_1 | 0.002 |
| Stairs_tread_10 | 0.008 |
| Trip_winch_plate_2 | 0.008 |
| Bolt_flange_transformer_auxiliary_4 | 0.000 |
| Flange_transformer_auxiliary_1 | 0.004 |
| Swing_pinion_L | 0.051 |
| Brand_text_3 | 0.002 |
| Railing_walkway_R_rear | 0.021 |
| Brand_text_4 | 0.002 |
| House_roof | 11.346 |
| Flange_collector_housing | 0.014 |
| Bolt_flange_motor_swing_R_2 | 0.000 |
| Bolt_flange_motor_swing_R_3 | 0.000 |
| Susp_pin_boom_R | 0.014 |
| Bolt_flange_operator_cab_9 | 0.000 |
| Bolt_flange_motor_swing_R_4 | 0.000 |
| Trip_winch_base | 0.024 |
| Bolt_flange_plinth_hoist_motors_2 | 0.000 |
| Bolt_flange_transformer_main_drive_4 | 0.000 |
| Brake_disc_hoist_2 | 0.106 |
| Bolt_flange_motor_swing_R_5 | 0.000 |
| Flange_motor_swing_L | 0.009 |
| Bolt_flange_plinth_hoist_motors_3 | 0.000 |
| Bolt_flange_transformer_main_drive_5 | 0.000 |
| Bolt_flange_motor_swing_R_6 | 0.000 |
| Flange_motor_crowd_1 | 0.025 |
| Bolt_flange_plinth_hoist_motors_4 | 0.000 |
| Bolt_flange_transformer_main_drive_6 | 0.000 |
| Bolt_flange_motor_swing_R_7 | 0.000 |
| Bolt_flange_plinth_hoist_motors_5 | 0.000 |
| Bolt_flange_transformer_main_drive_7 | 0.000 |
| Bolt_flange_plinth_aux_winch_2 | 0.000 |
| Bolt_flange_motor_swing_R_8 | 0.000 |
| Bolt_flange_motor_crowd_1 | 0.000 |
| Bolt_flange_plinth_hoist_motors_6 | 0.000 |
| Bolt_flange_transformer_main_drive_8 | 0.000 |
| Bolt_flange_plinth_aux_winch_3 | 0.000 |
| Bolt_keeper_sheave_L_3 | 0.000 |
| Stairs_stringer_outer | 0.020 |
| Bolt_flange_plinth_hoist_motors_7 | 0.000 |
| Bolt_flange_switchgear_hv_1 | 0.000 |
| Bolt_flange_transformer_main_drive_1 | 0.000 |
| Bolt_flange_plinth_aux_winch_4 | 0.000 |
| Bolt_keeper_sheave_L_4 | 0.000 |
| Flange_crowd_gearcase_R | 0.004 |
| Bolt_keeper_boom_foot_L_1 | 0.000 |
| Flange_plinth_aux_winch_1 | 0.002 |
| Motor_hoist_2 | 1.901 |
| Bolt_flange_motor_hoist_1_3 | 0.000 |
| Bolt_flange_plinth_hoist_motors_8 | 0.000 |
| Bolt_flange_switchgear_hv_2 | 0.000 |
| Bolt_flange_transformer_main_drive_2 | 0.000 |
| Gantry_foot_pin_1 | 0.029 |
| Bolt_flange_plinth_aux_winch_5 | 0.000 |
| Plinth_hoist_motors | 1.466 |
| Bolt_keeper_sheave_L_1 | 0.000 |
| Bolt_flange_drum_hoist_pedestal_1 | 0.000 |
| Flange_plinth_aux_winch_2 | 0.004 |
| Trip_sheave_bracket_1 | 0.008 |
| Bolt_flange_plinth_hoist_motors_9 | 0.000 |
| Bolt_flange_switchgear_hv_3 | 0.000 |
| Hoist_motor_shaft_1 | 0.023 |
| Bolt_flange_plinth_aux_winch_6 | 0.000 |
| Flange_plinth_aux_winch_3 | 0.004 |
| Bolt_flange_plinth_hoist_motors_10 | 0.000 |
| Bolt_flange_switchgear_hv_4 | 0.000 |
| Bolt_flange_plinth_aux_winch_7 | 0.000 |
| Bolt_flange_plinth_hoist_motors_11 | 0.000 |
| Bolt_flange_switchgear_hv_5 | 0.000 |
| Bolt_flange_plinth_aux_winch_8 | 0.000 |
| Motor_swing_R | 0.653 |
| Bolt_flange_plinth_hoist_motors_12 | 0.000 |
| Bolt_flange_motor_hoist_2_6 | 0.000 |
| Bolt_keeper_boom_foot_R_1 | 0.000 |
| Bolt_flange_collector_housing_2 | 0.000 |
| Boarding_ladder_grab_1 | 0.002 |
| Bolt_flange_plinth_hoist_motors_13 | 0.000 |
| Bolt_flange_crowd_gearcase_R_2 | 0.000 |
| Saddle_L | 0.350 |
| Saddle_R | 0.350 |
| Handle_brace_lug_R_1 | 0.006 |
| Handle_R | 3.251 |
| Handle_brace_lug_R_2 | 0.006 |
| Handle_L | 3.251 |
| Handle_brace_lug_L_2 | 0.006 |
| Handle_brace_lug_L_1 | 0.006 |
| Handle_tie | 0.714 |
| Door_lever_lug_1 | 0.001 |
| Door_lever_pin | 0.001 |
| Dipper_door | 0.620 |
| Latch_return_spring | 0.003 |
| Door_lever_lug_2 | 0.001 |
| Door_latch | 0.026 |
| Door_latch_bar | 0.010 |
| Trip_lever_link_pin | 0.000 |
| Trip_rope_socket | 0.001 |
| Trip_lever_eye_pin | 0.000 |
| Trip_lever_plate_2 | 0.002 |
| Trip_lever_plate_1 | 0.002 |
| Bolt_keeper_bail_pin_R_3 | 0.000 |
| Lip_shroud_5 | 0.015 |
| Tooth_pin_1 | 0.001 |
| Keeper_handle_pin_R | 0.003 |
| Lip_shroud_2 | 0.015 |
| Dipper_brace_lug_R_2 | 0.006 |
| Tooth_4 | 0.010 |
| Adapter_7 | 0.047 |
| Dipper_lug_L_in | 0.037 |
| Latch_keeper | 0.007 |
| Tooth_pin_4 | 0.001 |
| Bolt_keeper_handle_pin_R_1 | 0.000 |
| Tooth_pin_7 | 0.001 |
| Adapter_2 | 0.047 |
| Bail_pin_L | 0.012 |
| Bolt_keeper_handle_pin_R_2 | 0.000 |
| Door_hinge_pin_R | 0.005 |
| Bolt_keeper_handle_pin_R_3 | 0.000 |
| Tooth_3 | 0.010 |
| Adapter_6 | 0.047 |
| Handle_pin_L | 0.019 |
| Bolt_keeper_bail_pin_R_4 | 0.000 |
| Lip_shroud_3 | 0.015 |
| Dipper_brace_lug_L_1 | 0.006 |
| Tooth_pin_2 | 0.001 |
| Tooth_7 | 0.010 |
| Dipper_lug_L_out | 0.037 |
| Adapter_1 | 0.047 |
| Keeper_bail_pin_L | 0.006 |
| Dipper_lug_R_in | 0.037 |
| Tooth_pin_5 | 0.001 |
| Lip_shroud_6 | 0.015 |
| Bolt_keeper_bail_pin_L_1 | 0.000 |
| Tooth_2 | 0.010 |
| Adapter_5 | 0.047 |
| Bail_pin_R | 0.012 |
| Bolt_keeper_bail_pin_L_2 | 0.000 |
| Bolt_keeper_handle_pin_R_4 | 0.000 |
| Door_snubber_L | 0.003 |
| Tooth_6 | 0.010 |
| Dipper | 2.890 |
| Bolt_keeper_bail_pin_L_3 | 0.000 |
| Keeper_handle_pin_L | 0.003 |
| Handle_pin_R | 0.019 |
| Lip_shroud_4 | 0.015 |
| Dipper_brace_lug_L_2 | 0.006 |
| Lip_shroud_1 | 0.015 |
| Dipper_brace_lug_R_1 | 0.006 |
| Tooth_1 | 0.010 |
| Adapter_4 | 0.047 |
| Dipper_lug_R_out | 0.037 |
| Tooth_pin_3 | 0.001 |
| Bolt_keeper_handle_pin_L_3 | 0.000 |
| Shroud_L | 0.004 |
| Keeper_bail_pin_R | 0.006 |
| Bolt_keeper_handle_pin_L_2 | 0.000 |
| Tooth_pin_6 | 0.001 |
| Bolt_keeper_handle_pin_L_4 | 0.000 |
| Tooth_5 | 0.010 |
| Bolt_keeper_bail_pin_R_1 | 0.000 |
| Bolt_keeper_handle_pin_L_1 | 0.000 |
| Door_hinge_pin_L | 0.005 |
| Shroud_R | 0.004 |
| Bolt_keeper_bail_pin_R_2 | 0.000 |
| Dipper_lip | 0.146 |
| Adapter_3 | 0.047 |
| Bolt_keeper_bail_pin_L_4 | 0.000 |
| Door_snubber_R | 0.003 |
| Pitch_brace_rod_R | 0.035 |
| Brace_pin_R_1 | 0.006 |
| Pitch_brace_rod_L | 0.035 |
| Brace_pin_L_1 | 0.006 |
| Pitch_brace_adjuster_L | 0.051 |
| Pitch_brace_tube_R | 0.055 |
| Brace_pin_L_2 | 0.006 |
| Pitch_brace_adjuster_R | 0.051 |
| Brace_pin_R_2 | 0.006 |
| Pitch_brace_tube_L | 0.055 |
| Bolt_keeper_equalizer_L_1 | 0.000 |
| Bail | 0.415 |
| Equalizer | 0.265 |
| Keeper_equalizer_R | 0.005 |
| Equalizer_pin | 0.054 |
| Bolt_keeper_equalizer_R_1 | 0.000 |
| Bolt_keeper_equalizer_R_2 | 0.000 |
| Bolt_keeper_equalizer_L_2 | 0.000 |
| Keeper_equalizer_L | 0.005 |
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
| Hoist_rope_1 | 0.113 |
| Hoist_rope_4 | 0.113 |
| Hoist_rope_3 | 0.113 |
| Hoist_rope_2 | 0.113 |
| Trip_rope | 0.016 |
| Rope_clamp_drum_4 | 0.003 |
| Bolt_joint_rope_clamp_2_1 | 0.000 |
| Bolt_joint_rope_clamp_3_1 | 0.000 |
| Bolt_joint_rope_clamp_3_2 | 0.000 |
| Bolt_joint_rope_clamp_4_1 | 0.000 |
| Rope_clamp_drum_1 | 0.003 |
| Bolt_joint_rope_clamp_1_2 | 0.000 |
| Bolt_joint_rope_clamp_3_3 | 0.000 |
| Bolt_joint_rope_clamp_4_2 | 0.000 |
| Bolt_joint_rope_clamp_4_3 | 0.000 |
| Rope_clamp_drum_2 | 0.003 |
| Bolt_joint_rope_clamp_1_3 | 0.000 |
| Bolt_joint_rope_clamp_1_4 | 0.000 |
| Drum_hoist_shaft_1 | 0.013 |
| Drum_hoist_flange_1 | 0.415 |
| Bolt_joint_rope_clamp_2_2 | 0.000 |
| Bolt_joint_rope_clamp_4_4 | 0.000 |
| Drum_hoist_flange_2 | 0.415 |
| Drum_hoist_shaft_2 | 0.050 |
| Drum_hoist | 4.623 |
| Rope_clamp_drum_3 | 0.003 |
| Bolt_joint_rope_clamp_1_1 | 0.000 |
| Bolt_joint_rope_clamp_2_3 | 0.000 |
| Bolt_joint_rope_clamp_2_4 | 0.000 |
| Bolt_joint_rope_clamp_3_4 | 0.000 |
| Bolt_joint_rope_clamp_trip_2 | 0.000 |
| Bolt_joint_rope_clamp_trip_3 | 0.000 |
| Bolt_joint_rope_clamp_trip_4 | 0.000 |
| Rope_clamp_trip | 0.001 |
| Trip_drum_shaft | 0.004 |
| Drum_trip_boom_flange_1 | 0.008 |
| Bolt_joint_rope_clamp_trip_1 | 0.000 |
| Drum_trip_boom_flange_2 | 0.008 |
| Drum_trip_boom | 0.134 |

## Files

- WK20_full_machine_v06.SLDASM (2,728 KB)
- WK20_full_machine_v06.STEP (18,172 KB)
- WK20_full_machine_v06_picture.png (320 KB)
- WK20_full_machine_v06_drawing.SLDDRW (3,340 KB)
- WK20_full_machine_v06_drawing.PDF (179 KB)
- 3_parts (folder)

Drawing: views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).
