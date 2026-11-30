# WK-20 v04 full machine: connection audit

Generated 2026-11-30 17:35 by `report/audit_connections.ps1` from `WK20_full_machine_v04.SLDASM` (read-only).
984 body instances, 2158 close pairs tested with SolidWorks' interference check (touching faces count as contact).

## 1. Bodies that touch nothing else in their own part (floating)

| Part | Floating bodies (not touching the part's main structure) | Touches in other parts |
|-|-|-|
| WK20_saddle_blocks_v04 | Saddle_R | WK20_upper_works_house_boom_v04/Shipper_shaft, WK20_handle_v04/Handle_R |
| WK20_pitch_braces_v04 | Brace_pin_R_2, Pitch_brace_adjuster_R, Brace_pin_R_1, Pitch_brace_R | WK20_dipper_v04/Dipper_brace_lug_R_1, WK20_dipper_v04/Dipper_brace_lug_R_2, WK20_handle_v04/Handle_brace_lug_R_1, WK20_handle_v04/Handle_brace_lug_R_2 |

## 2. Equipment that only rests on a surface (no bolt, pin or keeper touching it)

In the real machine these are bolted (motor feet, gearcase and cabinet flanges) or welded. Contact inside one part is rigid in the CAD, but for stress analysis a face contact is not a joint.

| Part | Body | Rests on | Fasteners touching |
|-|-|-|-|
| WK20_lower_works_v04 | Motor_propel_R | **nothing** | Flange_adapter_propel_R, Flange_motor_propel_R |
| WK20_lower_works_v04 | Propel_gearcase_R | Wheel_axle_tumbler_R, Crawler_frame_end_tumbler_in_R | Bolt_gearcase_cover_R_6, Flange_adapter_propel_R, Bolt_gearcase_cover_R_7, Bolt_gearcase_cover_R_8, Bolt_gearcase_cover_R_1 |
| WK20_lower_works_v04 | Crawler_mount_L | Carbody, Crawler_frame_L | Bolt_joint_crawler_shank_L_9, Bolt_joint_crawler_shank_L_1, Bolt_joint_crawler_shank_L_12, Bolt_joint_crawler_shank_L_4, Bolt_joint_crawler_shank_L_7 |
| WK20_lower_works_v04 | Crawler_mount_R | Carbody, Crawler_frame_R | Bolt_joint_crawler_shank_R_11, Bolt_joint_crawler_shank_R_3, Bolt_joint_crawler_shank_R_6, Bolt_joint_crawler_shank_R_9, Bolt_joint_crawler_shank_R_1 |
| WK20_lower_works_v04 | Motor_propel_L | **nothing** | Flange_motor_propel_L, Flange_adapter_propel_L |
| WK20_lower_works_v04 | Propel_gearcase_L | Crawler_frame_end_tumbler_in_L, Wheel_axle_tumbler_L | Bolt_gearcase_cover_L_3, Bolt_gearcase_cover_L_2, Bolt_gearcase_cover_L_4, Bolt_gearcase_cover_L_5, Bolt_gearcase_cover_L_6 |
| WK20_upper_works_house_boom_v04 | Gearcase_trip_winch | Trip_winch_plate_1, Motor_trip_winch | Trip_drum_shaft, Trip_motor_shaft |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_5 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Brake_caliper_hoist_2 | Brake_post_hoist_2 | Bolt_joint_caliper_hoist_2_1, Bolt_joint_caliper_hoist_2_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_2 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | House_filter_L | House_roof | Flange_house_filter_L_4, Flange_house_filter_L_1, Flange_house_filter_L_2, Flange_house_filter_L_3 |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_L_in | Deck | Boom_foot_pin_L |
| WK20_upper_works_house_boom_v04 | Drum_trip_boom_flange_1 | Drum_trip_boom | Trip_drum_shaft |
| WK20_upper_works_house_boom_v04 | Motor_hoist_1 | Plinth_hoist_motors, Coupling_hoist_1 | Flange_motor_hoist_1_1, Flange_motor_hoist_1_2, Hoist_motor_shaft_1, Brake_shaft_hoist_1 |
| WK20_upper_works_house_boom_v04 | Motor_swing_R | Gearcase_swing_R | Flange_motor_swing_R |
| WK20_upper_works_house_boom_v04 | Gearcase_swing_L | Deck, Motor_swing_L | Flange_gearcase_swing_L, Flange_motor_swing_L, Swing_pinion_shaft_L |
| WK20_upper_works_house_boom_v04 | Coupling_hoist_2 | Gearcase_hoist, Motor_hoist_2 | Hoist_motor_shaft_2 |
| WK20_upper_works_house_boom_v04 | Transformer_auxiliary | Deck | Flange_transformer_auxiliary_2, Flange_transformer_auxiliary_1 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_6 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_3 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Collector_housing | Collector_housing_lid, Deck | Flange_collector_housing |
| WK20_upper_works_house_boom_v04 | Drum_hoist_pedestal | Bearing_drum_hoist, Deck | Flange_drum_hoist_pedestal_1, Flange_drum_hoist_pedestal_2, Flange_drum_hoist_pedestal_3, Flange_drum_hoist_pedestal_4 |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_R_in | Deck | Boom_foot_pin_R |
| WK20_upper_works_house_boom_v04 | Motor_aux_winch | Drum_aux_winch, Plinth_aux_winch | Aux_winch_shaft, Flange_aux_winch_2, Flange_aux_winch_1 |
| WK20_upper_works_house_boom_v04 | Drum_trip_boom_flange_2 | Drum_trip_boom | Trip_drum_shaft |
| WK20_upper_works_house_boom_v04 | Gearcase_hoist | Coupling_hoist_2, Deck, Plinth_hoist_motors, Coupling_hoist_1 | Flange_gearcase_hoist_3, Drum_hoist_shaft_1, Hoist_motor_shaft_2, Flange_gearcase_hoist_1, Flange_gearcase_hoist_2 |
| WK20_upper_works_house_boom_v04 | Motor_hoist_2 | Coupling_hoist_2, Plinth_hoist_motors | Hoist_motor_shaft_2, Brake_shaft_hoist_2, Flange_motor_hoist_2_2, Flange_motor_hoist_2_1 |
| WK20_upper_works_house_boom_v04 | Operator_cab | Cab_door, House, Cab_roof, Cab_window_front, Stairs_landing | Flange_operator_cab_1, Flange_operator_cab_2 |
| WK20_upper_works_house_boom_v04 | Collector_housing_lid | Collector_housing | Bolt_joint_collector_lid_1, Bolt_joint_collector_lid_2, Bolt_joint_collector_lid_3, Bolt_joint_collector_lid_4, Bolt_joint_collector_lid_5 |
| WK20_upper_works_house_boom_v04 | Motor_trip_winch | Gearcase_trip_winch | Trip_motor_shaft |
| WK20_upper_works_house_boom_v04 | Transformer_main_drive | Deck | Flange_transformer_main_drive_3, Flange_transformer_main_drive_1, Flange_transformer_main_drive_2 |
| WK20_upper_works_house_boom_v04 | Gearcase_swing_R | Motor_swing_R, Deck | Flange_motor_swing_R, Flange_gearcase_swing_R, Swing_pinion_shaft_R |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_7 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Crowd_gearcase | Boom, Base_motor_crowd | Flange_crowd_gearcase_R, Flange_crowd_gearcase_L |
| WK20_upper_works_house_boom_v04 | Plinth_aux_winch | Motor_aux_winch, Drum_aux_winch, Deck | Flange_aux_winch_2, Flange_plinth_aux_winch_4, Flange_aux_winch_1, Flange_plinth_aux_winch_1, Flange_plinth_aux_winch_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_4 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_1 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_L_out | Deck | Boom_foot_pin_L, Keeper_boom_foot_L |
| WK20_upper_works_house_boom_v04 | House_filter_R | House_roof | Flange_house_filter_R_3, Flange_house_filter_R_4, Flange_house_filter_R_1, Flange_house_filter_R_2 |
| WK20_upper_works_house_boom_v04 | Brake_caliper_hoist_1 | Brake_post_hoist_1 | Bolt_joint_caliper_hoist_1_2, Bolt_joint_caliper_hoist_1_1 |
| WK20_upper_works_house_boom_v04 | Drum_trip_boom | Trip_rope_back, Drum_trip_boom_flange_1, Trip_rope_drum_wrap_2, Drum_trip_boom_flange_2, Trip_rope_drum_wrap_1 | Trip_drum_shaft |
| WK20_upper_works_house_boom_v04 | Boom_foot_lug_R_out | Deck | Keeper_boom_foot_R, Boom_foot_pin_R |
| WK20_upper_works_house_boom_v04 | Gantry_apex_box | Suspension_strand_3, Suspension_strand_1, Suspension_strand_4, Suspension_strand_2, Gantry | Susp_pin_gantry |
| WK20_upper_works_house_boom_v04 | Plinth_hoist_motors | Motor_hoist_1, Gearcase_hoist, Motor_hoist_2, Deck | Flange_plinth_hoist_motors_3, Flange_motor_hoist_1_1, Flange_motor_hoist_1_2, Flange_plinth_hoist_motors_1, Flange_motor_hoist_2_2 |
| WK20_upper_works_house_boom_v04 | Motor_crowd | Base_motor_crowd | Flange_motor_crowd_1, Flange_motor_crowd_2 |
| WK20_upper_works_house_boom_v04 | Motor_swing_L | Gearcase_swing_L | Flange_motor_swing_L |
| WK20_upper_works_house_boom_v04 | Coupling_hoist_1 | Motor_hoist_1, Gearcase_hoist | Hoist_motor_shaft_1 |
| WK20_upper_works_house_boom_v04 | Switchgear_hv | Deck | Flange_switchgear_hv_2, Flange_switchgear_hv_3, Flange_switchgear_hv_1 |
| WK20_upper_works_house_boom_v04 | Cabinet_drive_8 | Deck | Flange_drive_cabinets_2, Flange_drive_cabinets_1 |

## 3. Contacts between components (physical load paths) and the mates

| Components | Touching body pairs | Examples |
|-|-|-|
| WK20_crawler_drive_tumbler_v04 | WK20_lower_works_v04 | 6 | Crawler_frame_end_tumbler_in_L / Tumbler; Wheel_axle_tumbler_R / Tumbler; Crawler_frame_end_tumbler_in_R / Tumbler; Crawler_frame_end_tumbler_out_L / Tumbler |
| WK20_crawler_front_idler_v04 | WK20_lower_works_v04 | 6 | Crawler_frame_end_idler_out_L / Idler; Wheel_axle_idler_L / Idler; Crawler_frame_end_idler_out_R / Idler; Wheel_axle_idler_R / Idler |
| WK20_dipper_door_v04 | WK20_dipper_latch_bar_v04 | 1 | Door_latch / Door_latch_bar |
| WK20_dipper_door_v04 | WK20_dipper_trip_lever_v04 | 4 | Door_lever_lug_1 / Trip_lever_plate_1; Door_lever_pin / Trip_lever_plate_2; Door_lever_pin / Trip_lever_plate_1; Door_lever_lug_2 / Trip_lever_plate_2 |
| WK20_dipper_door_v04 | WK20_dipper_v04 | 6 | Dipper_door / Door_snubber_L; Dipper_door / Latch_keeper; Dipper_door / Dipper; Dipper_door / Door_hinge_pin_R |
| WK20_dipper_latch_bar_v04 | WK20_dipper_trip_lever_v04 | 1 | Door_latch_bar / Trip_lever_link_pin |
| WK20_dipper_trip_lever_v04 | WK20_trip_rope_full_machine_v04 | 2 | Trip_rope_socket / Trip_rope_wrap; Trip_lever_eye_pin / Trip_rope_wrap |
| WK20_dipper_v04 | WK20_handle_v04 | 6 | Handle_L / Dipper_lug_L_out; Handle_L / Dipper_lug_L_in; Handle_L / Handle_pin_L; Handle_R / Dipper_lug_R_in |
| WK20_dipper_v04 | WK20_hoist_ropes_full_machine_v04 | 8 | Equalizer / Hoist_rope_wrap; Equalizer_pin / Hoist_rope_wrap |
| WK20_dipper_v04 | WK20_pitch_braces_v04 | 4 | Brace_pin_L_2 / Dipper_brace_lug_L_2; Brace_pin_L_2 / Dipper_brace_lug_L_1; Brace_pin_R_2 / Dipper_brace_lug_R_1; Brace_pin_R_2 / Dipper_brace_lug_R_2 |
| WK20_handle_v04 | WK20_pitch_braces_v04 | 4 | Handle_brace_lug_L_2 / Brace_pin_L_1; Handle_brace_lug_L_1 / Brace_pin_L_1; Handle_brace_lug_R_1 / Brace_pin_R_1; Handle_brace_lug_R_2 / Brace_pin_R_1 |
| WK20_handle_v04 | WK20_saddle_blocks_v04 | 2 | Saddle_L / Handle_L; Saddle_R / Handle_R |
| WK20_hoist_ropes_full_machine_v04 | WK20_upper_works_house_boom_v04 | 4 | Hoist_backfall_3 / Hoist_rope_wrap; Hoist_backfall_1 / Hoist_rope_wrap; Hoist_backfall_4 / Hoist_rope_wrap; Hoist_backfall_2 / Hoist_rope_wrap |
| WK20_lower_works_v04 | WK20_upper_works_house_boom_v04 | 1 | Roller_circle / Deck |
| WK20_saddle_blocks_v04 | WK20_upper_works_house_boom_v04 | 2 | Saddle_L / Shipper_shaft; Saddle_R / Shipper_shaft |
| WK20_trip_rope_full_machine_v04 | WK20_upper_works_house_boom_v04 | 2 | Trip_rope_back / Trip_rope_wrap; Trip_sheave / Trip_rope_wrap |

Mates in the assembly: Mate_1_Swing_vertical_axis, Mate_2_Swing_deck_on_carbody, Mate_3_Pitch_shipper_shaft_axis, Mate_4_Pitch_machine_centre_plane, Mate_5_Crowd_handle_axis, Mate_6_Crowd_machine_centre_plane, Mate_7_Crowd_limit_d4, Mate_8_Pitch_limit_q3_point_1_m_along_handle, Mate_9_Dipper_handle_to_dipper_pins, Mate_10_Dipper_centre_plane, Mate_11_Pitch_braces_handle_end_pins, Mate_12_Pitch_braces_centre_plane, Mate_13_Pitch_braces_dipper_end_pins_brace_length_sets_the_pitch, Mate_14_Door_hinge_axis, Mate_15_Door_centre_plane, Mate_16_Door_opens_outwards_to_its_stop, Mate_17_Latch_bar_centre_plane, Mate_18_Latch_bar_slides_in_its_guide, Mate_19_Latch_bar_travel_limit, Mate_20_Trip_bell_crank_pivot, Mate_21_Trip_bell_crank_centre_plane, Mate_22_Trip_bell_crank_turn_limit, Mate_23_Tumbler_right_axle, Mate_24_Tumbler_right_track_plane, Mate_25_Tumbler_left_axle, Mate_26_Tumbler_left_track_plane, Mate_27_Idler_right_axle, Mate_28_Idler_right_track_plane, Mate_29_Idler_left_axle, Mate_30_Idler_left_track_plane.
