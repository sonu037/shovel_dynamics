# WK-20 v04 full machine: connection audit

Generated 2026-11-27 19:11 by `report/audit_connections.ps1` from `WK20_full_machine_v04.SLDASM` (read-only).
781 body instances, 1535 close pairs tested with SolidWorks' interference check (touching faces count as contact).

## 1. Bodies that touch nothing else in their own part (floating)

| Part | Floating bodies (not touching the part's main structure) | Touches in other parts |
|-|-|-|
| WK20_saddle_blocks_v04 | Saddle_R | WK20_upper_works_house_boom_v04/Shipper_shaft, WK20_dipper_and_handle_v04/Handle_R |

## 2. Equipment that only rests on a surface (no bolt, pin or keeper touching it)

In the real machine these are bolted (motor feet, gearcase and cabinet flanges) or welded. Contact inside one part is rigid in the CAD, but for stress analysis a face contact is not a joint.

| Part | Body | Rests on | Fasteners touching |
|-|-|-|-|
| WK20_upper_works_house_boom_v04 | Brake_caliper_hoist_1 | Brake_post_hoist_1 | **none** |
| WK20_upper_works_house_boom_v04 | Crowd_gearcase | Boom, Base_motor_crowd | **none** |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_8 | Deck | Flange_drive_cabinets_2, Flange_drive_cabinets_1 |
| WK20_upper_works_house_boom_v04 | Gantry_apex_box | Suspension_strand_2, Gantry, Suspension_strand_3, Suspension_strand_1, Suspension_strand_4 | Susp_pin_gantry |
| WK20_upper_works_house_boom_v04 | Motor_crowd | Base_motor_crowd | **none** |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_5 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_2 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Motor_swing_L | Gearcase_swing_L | Flange_motor_swing_L |
| WK20_upper_works_house_boom_v04 | Plinth_trip_winch | Drum_trip_winch, Motor_trip_winch, Deck | Flange_plinth_trip_winch_1, Flange_plinth_trip_winch_2, Flange_plinth_trip_winch_3, Flange_plinth_trip_winch_4 |
| WK20_upper_works_house_boom_v04 | Drum_trip_winch | Plinth_trip_winch, Motor_trip_winch | **none** |
| WK20_upper_works_house_boom_v04 | Brake_caliper_hoist_2 | Brake_post_hoist_2 | **none** |
| WK20_upper_works_house_boom_v04 | Gearcase_swing_R | Motor_swing_R, Deck | Swing_pinion_shaft_R, Flange_gearcase_swing_R, Flange_motor_swing_R |
| WK20_upper_works_house_boom_v04 | House_filter_L | House_roof | Flange_house_filter_L_1, Flange_house_filter_L_2, Flange_house_filter_L_3, Flange_house_filter_L_4 |
| WK20_upper_works_house_boom_v04 | Transformer_auxiliary | Deck | Flange_transformer_auxiliary_2, Flange_transformer_auxiliary_1 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_6 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Motor_hoist_1 | Plinth_hoist_motors, Gearcase_hoist | Brake_shaft_hoist_1 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_3 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Collector_housing | Deck, Collector_housing_lid | Flange_collector_housing |
| WK20_upper_works_house_boom_v04 | Motor_swing_R | Gearcase_swing_R | Flange_motor_swing_R |
| WK20_upper_works_house_boom_v04 | Drum_hoist_pedestal | Deck | Flange_drum_hoist_pedestal_2, Flange_drum_hoist_pedestal_3, Flange_drum_hoist_pedestal_4, Drum_hoist_shaft_2, Flange_drum_hoist_pedestal_1 |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_R | Boom, Deck | Keeper_boom_foot_R, Boom_foot_pin |
| WK20_upper_works_house_boom_v04 | Transformer_main_drive | Deck | Flange_transformer_main_drive_1, Flange_transformer_main_drive_2, Flange_transformer_main_drive_3 |
| WK20_upper_works_house_boom_v04 | Plinth_hoist_motors | Motor_hoist_1, Motor_hoist_2, Gearcase_hoist, Deck | Flange_plinth_hoist_motors_1, Flange_plinth_hoist_motors_2, Flange_plinth_hoist_motors_3 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_7 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_4 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Motor_hoist_2 | Plinth_hoist_motors, Gearcase_hoist | Brake_shaft_hoist_2 |
| WK20_upper_works_house_boom_v04 | Operator_cab | Cab_door, House, Cab_roof, Cab_window_front, Stairs_landing | **none** |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_1 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Motor_trip_winch | Plinth_trip_winch, Drum_trip_winch | **none** |
| WK20_upper_works_house_boom_v04 | Gearcase_hoist | Motor_hoist_1, Plinth_hoist_motors, Motor_hoist_2, Deck | Flange_gearcase_hoist_3, Flange_gearcase_hoist_1, Drum_hoist_shaft_1, Flange_gearcase_hoist_2 |
| WK20_upper_works_house_boom_v04 | Gearcase_swing_L | Motor_swing_L, Deck | Flange_gearcase_swing_L, Flange_motor_swing_L, Swing_pinion_shaft_L |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_L | Boom, Deck | Boom_foot_pin, Keeper_boom_foot_L |
| WK20_upper_works_house_boom_v04 | House_filter_R | House_roof | Flange_house_filter_R_2, Flange_house_filter_R_3, Flange_house_filter_R_4, Flange_house_filter_R_1 |
| WK20_upper_works_house_boom_v04 | Collector_housing_lid | Collector_housing | **none** |
| WK20_upper_works_house_boom_v04 | Switchgear_hv | Deck | Flange_switchgear_hv_2, Flange_switchgear_hv_3, Flange_switchgear_hv_1 |
| WK20_lower_works_v04 | Propel_gearcase_R | Wheel_axle_tumbler_R, Coupling_propel_R, Crawler_frame_end_tumbler_in_R | Bolt_gearcase_cover_R_8, Bolt_gearcase_cover_R_1, Bolt_gearcase_cover_R_2, Bolt_gearcase_cover_R_3, Bolt_gearcase_cover_R_4 |
| WK20_lower_works_v04 | Propel_gearcase_L | Wheel_axle_tumbler_L, Coupling_propel_L, Crawler_frame_end_tumbler_in_L | Bolt_gearcase_cover_L_8, Bolt_gearcase_cover_L_1, Bolt_gearcase_cover_L_2, Bolt_gearcase_cover_L_3, Bolt_gearcase_cover_L_4 |
| WK20_lower_works_v04 | Crawler_mount_R | Crawler_frame_R, Carbody | **none** |
| WK20_lower_works_v04 | Crawler_mount_L | Crawler_frame_L, Carbody | **none** |
| WK20_lower_works_v04 | Coupling_propel_R | Propel_gearcase_R, Motor_propel_R | **none** |
| WK20_lower_works_v04 | Motor_propel_R | Coupling_propel_R | **none** |
| WK20_lower_works_v04 | Coupling_propel_L | Propel_gearcase_L, Motor_propel_L | **none** |
| WK20_lower_works_v04 | Motor_propel_L | Coupling_propel_L | **none** |

## 3. Contacts between components (physical load paths) and the mates

| Components | Touching body pairs | Examples |
|-|-|-|
| WK20_crawler_drive_tumbler_v04 | WK20_lower_works_v04 | 6 | Tumbler / Wheel_axle_tumbler_R; Tumbler / Crawler_frame_end_tumbler_in_R; Tumbler / Crawler_frame_end_tumbler_out_R; Wheel_axle_tumbler_L / Tumbler |
| WK20_crawler_front_idler_v04 | WK20_lower_works_v04 | 6 | Wheel_axle_idler_R / Idler; Wheel_axle_idler_L / Idler; Crawler_frame_end_idler_in_R / Idler; Crawler_frame_end_idler_out_R / Idler |
| WK20_dipper_and_handle_v04 | WK20_dipper_door_v04 | 6 | Dipper / Dipper_door; Door_hinge_pin_R / Dipper_door; Door_hinge_pin_L / Dipper_door; Door_snubber_R / Dipper_door |
| WK20_dipper_and_handle_v04 | WK20_hoist_ropes_full_machine_v04 | 8 | Hoist_rope_wrap / Equalizer; Hoist_rope_wrap / Equalizer_pin |
| WK20_dipper_and_handle_v04 | WK20_saddle_blocks_v04 | 2 | Handle_R / Saddle_R; Handle_L / Saddle_L |
| WK20_dipper_door_v04 | WK20_dipper_latch_bar_v04 | 1 | Door_latch / Door_latch_bar |
| WK20_dipper_door_v04 | WK20_trip_rope_full_machine_v04 | 1 | Trip_rope / Door_latch |
| WK20_hoist_ropes_full_machine_v04 | WK20_upper_works_house_boom_v04 | 4 | Hoist_rope_wrap / Hoist_backfall_1; Hoist_rope_wrap / Hoist_backfall_2; Hoist_rope_wrap / Hoist_backfall_3; Hoist_rope_wrap / Hoist_backfall_4 |
| WK20_lower_works_v04 | WK20_upper_works_house_boom_v04 | 1 | Deck / Roller_circle |
| WK20_saddle_blocks_v04 | WK20_upper_works_house_boom_v04 | 2 | Shipper_shaft / Saddle_R; Shipper_shaft / Saddle_L |
| WK20_trip_rope_full_machine_v04 | WK20_upper_works_house_boom_v04 | 1 | Trip_rope / Boom |

Mates in the assembly: Mate_1_Swing_vertical_axis, Mate_2_Swing_deck_on_carbody, Mate_3_Pitch_shipper_shaft_axis, Mate_4_Pitch_machine_centre_plane, Mate_5_Crowd_handle_axis, Mate_6_Crowd_machine_centre_plane, Mate_7_Crowd_limit_d4, Mate_8_Pitch_limit_q3_point_1_m_along_handle, Mate_9_Door_hinge_axis, Mate_10_Door_centre_plane, Mate_11_Tumbler_right_axle, Mate_12_Tumbler_right_track_plane, Mate_13_Tumbler_left_axle, Mate_14_Tumbler_left_track_plane, Mate_15_Idler_right_axle, Mate_16_Idler_right_track_plane, Mate_17_Idler_left_axle, Mate_18_Idler_left_track_plane.
