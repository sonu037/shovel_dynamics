# WK-20 v04 full machine: connection audit

Generated 2026-12-01 13:45 by `report/audit_connections.ps1` from `WK20_full_machine_v05.SLDASM` (read-only).
982 body instances, 2164 close pairs tested with SolidWorks' interference check (touching faces count as contact).

## 1. Bodies that touch nothing else in their own part (floating)

| Part | Floating bodies (not touching the part's main structure) | Touches in other parts |
|-|-|-|
| WK20_pitch_brace_rods_v05 | Pitch_brace_rod_L, Brace_pin_L_1 | WK20_pitch_brace_tubes_v05/Pitch_brace_tube_L, WK20_pitch_brace_tubes_v05/Pitch_brace_adjuster_L, WK20_handle_v05/Handle_brace_lug_L_2, WK20_handle_v05/Handle_brace_lug_L_1 |
| WK20_saddle_blocks_v05 | Saddle_R | WK20_handle_v05/Handle_R, WK20_upper_works_house_boom_v05/Shipper_shaft |
| WK20_pitch_brace_tubes_v05 | Pitch_brace_adjuster_R, Brace_pin_R_2, Pitch_brace_tube_R | WK20_pitch_brace_rods_v05/Pitch_brace_rod_R, WK20_dipper_v05/Dipper_brace_lug_R_2, WK20_dipper_v05/Dipper_brace_lug_R_1 |

## 2. Equipment that only rests on a surface (no bolt, pin or keeper touching it)

In the real machine these are bolted (motor feet, gearcase and cabinet flanges) or welded. Contact inside one part is rigid in the CAD, but for stress analysis a face contact is not a joint.

| Part | Body | Rests on | Fasteners touching |
|-|-|-|-|
| WK20_lower_works_v05 | Crawler_mount_L | Carbody, Crawler_frame_L | Bolt_joint_crawler_shank_L_4, Bolt_joint_crawler_shank_L_10, Bolt_joint_crawler_shank_L_9, Bolt_joint_crawler_shank_L_8, Bolt_joint_crawler_shank_L_3 |
| WK20_lower_works_v05 | Motor_propel_L | **nothing** | Flange_adapter_propel_L, Flange_motor_propel_L |
| WK20_lower_works_v05 | Crawler_mount_R | Carbody, Crawler_frame_R | Bolt_joint_crawler_shank_R_3, Bolt_joint_crawler_shank_R_5, Bolt_joint_crawler_shank_R_1, Bolt_joint_crawler_shank_R_10, Bolt_joint_crawler_shank_R_7 |
| WK20_lower_works_v05 | Propel_gearcase_R | Crawler_frame_end_tumbler_in_R, Wheel_axle_tumbler_R | Bolt_gearcase_cover_R_1, Bolt_gearcase_cover_R_2, Bolt_gearcase_cover_R_3, Bolt_gearcase_cover_R_4, Bolt_gearcase_cover_R_5 |
| WK20_lower_works_v05 | Propel_gearcase_L | Wheel_axle_tumbler_L, Crawler_frame_end_tumbler_in_L | Bolt_gearcase_cover_L_1, Bolt_gearcase_cover_L_2, Bolt_gearcase_cover_L_3, Bolt_gearcase_cover_L_4, Bolt_gearcase_cover_L_5 |
| WK20_lower_works_v05 | Motor_propel_R | **nothing** | Flange_motor_propel_R, Flange_adapter_propel_R |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_8 | Deck | Flange_drive_cabinets_2, Flange_drive_cabinets_1 |
| WK20_upper_works_house_boom_v05 | Motor_hoist_2 | Plinth_hoist_motors, Coupling_hoist_2 | Brake_shaft_hoist_2, Flange_motor_hoist_2_1, Flange_motor_hoist_2_2, Hoist_motor_shaft_2 |
| WK20_upper_works_house_boom_v05 | Boom_foot_lug_R_out | Deck | Keeper_boom_foot_R, Boom_foot_pin_R |
| WK20_upper_works_house_boom_v05 | House_filter_L | House_roof | Flange_house_filter_L_1, Flange_house_filter_L_2, Flange_house_filter_L_3, Flange_house_filter_L_4 |
| WK20_upper_works_house_boom_v05 | Plinth_hoist_motors | Motor_hoist_2, Deck, Gearcase_hoist, Motor_hoist_1 | Flange_plinth_hoist_motors_2, Flange_plinth_hoist_motors_3, Flange_motor_hoist_1_2, Flange_motor_hoist_1_1, Flange_plinth_hoist_motors_1 |
| WK20_upper_works_house_boom_v05 | Drum_trip_boom | Drum_trip_boom_flange_1, Drum_trip_boom_flange_2, Trip_rope_back, Rope_clamp_trip, Trip_rope_drum_wrap_1 | Trip_drum_shaft |
| WK20_upper_works_house_boom_v05 | Drum_trip_boom_flange_1 | Drum_trip_boom | Trip_drum_shaft |
| WK20_upper_works_house_boom_v05 | Drum_trip_boom_flange_2 | Drum_trip_boom | Trip_drum_shaft |
| WK20_upper_works_house_boom_v05 | Operator_cab | House, Stairs_landing, Cab_door, House_roof, Cab_window_front | Flange_operator_cab_1, Flange_operator_cab_2 |
| WK20_upper_works_house_boom_v05 | Motor_swing_L | Gearcase_swing_L | Flange_motor_swing_L |
| WK20_upper_works_house_boom_v05 | Switchgear_hv | Deck | Flange_switchgear_hv_1, Flange_switchgear_hv_2, Flange_switchgear_hv_3 |
| WK20_upper_works_house_boom_v05 | Motor_crowd | Base_motor_crowd | Flange_motor_crowd_1, Flange_motor_crowd_2 |
| WK20_upper_works_house_boom_v05 | Boom_foot_lug_L_in | Deck | Boom_foot_pin_L |
| WK20_upper_works_house_boom_v05 | Gearcase_trip_winch | Motor_trip_winch, Trip_winch_plate_1 | Trip_drum_shaft, Trip_motor_shaft |
| WK20_upper_works_house_boom_v05 | Motor_swing_R | Gearcase_swing_R | Flange_motor_swing_R |
| WK20_upper_works_house_boom_v05 | Crowd_gearcase | Base_motor_crowd, Boom | Flange_crowd_gearcase_R, Flange_crowd_gearcase_L |
| WK20_upper_works_house_boom_v05 | Motor_aux_winch | Plinth_aux_winch, Drum_aux_winch | Flange_aux_winch_2, Aux_winch_shaft, Flange_aux_winch_1 |
| WK20_upper_works_house_boom_v05 | Plinth_aux_winch | Deck, Motor_aux_winch, Drum_aux_winch | Flange_plinth_aux_winch_1, Flange_plinth_aux_winch_2, Flange_plinth_aux_winch_3, Flange_aux_winch_2, Flange_plinth_aux_winch_4 |
| WK20_upper_works_house_boom_v05 | Drum_hoist_pedestal | Deck, Bearing_drum_hoist | Flange_drum_hoist_pedestal_4, Flange_drum_hoist_pedestal_1, Flange_drum_hoist_pedestal_2, Flange_drum_hoist_pedestal_3 |
| WK20_upper_works_house_boom_v05 | Brake_caliper_hoist_1 | Brake_post_hoist_1 | Bolt_joint_caliper_hoist_1_1, Bolt_joint_caliper_hoist_1_2 |
| WK20_upper_works_house_boom_v05 | Motor_trip_winch | Gearcase_trip_winch | Trip_motor_shaft |
| WK20_upper_works_house_boom_v05 | Transformer_main_drive | Deck | Flange_transformer_main_drive_3, Flange_transformer_main_drive_1, Flange_transformer_main_drive_2 |
| WK20_upper_works_house_boom_v05 | Gearcase_swing_L | Deck, Motor_swing_L | Flange_gearcase_swing_L, Flange_motor_swing_L, Swing_pinion_shaft_L |
| WK20_upper_works_house_boom_v05 | Collector_housing | Deck, Collector_housing_lid | Flange_collector_housing |
| WK20_upper_works_house_boom_v05 | Collector_housing_lid | Collector_housing | Bolt_joint_collector_lid_1, Bolt_joint_collector_lid_2, Bolt_joint_collector_lid_3, Bolt_joint_collector_lid_4, Bolt_joint_collector_lid_5 |
| WK20_upper_works_house_boom_v05 | Boom_foot_lug_L_out | Deck | Keeper_boom_foot_L, Boom_foot_pin_L |
| WK20_upper_works_house_boom_v05 | Gearcase_swing_R | Deck, Motor_swing_R | Flange_motor_swing_R, Flange_gearcase_swing_R, Swing_pinion_shaft_R |
| WK20_upper_works_house_boom_v05 | Gearcase_hoist | Plinth_hoist_motors, Deck, Coupling_hoist_2, Coupling_hoist_1 | Flange_gearcase_hoist_1, Flange_gearcase_hoist_2, Flange_gearcase_hoist_3, Drum_hoist_shaft_1, Hoist_motor_shaft_1 |
| WK20_upper_works_house_boom_v05 | Transformer_auxiliary | Deck | Flange_transformer_auxiliary_2, Flange_transformer_auxiliary_1 |
| WK20_upper_works_house_boom_v05 | Boom_foot_lug_R_in | Deck | Boom_foot_pin_R |
| WK20_upper_works_house_boom_v05 | Brake_caliper_hoist_2 | Brake_post_hoist_2 | Bolt_joint_caliper_hoist_2_1, Bolt_joint_caliper_hoist_2_2 |
| WK20_upper_works_house_boom_v05 | House_filter_R | House_roof | Flange_house_filter_R_1, Flange_house_filter_R_2, Flange_house_filter_R_3, Flange_house_filter_R_4 |
| WK20_upper_works_house_boom_v05 | Motor_hoist_1 | Plinth_hoist_motors, Coupling_hoist_1 | Flange_motor_hoist_1_2, Flange_motor_hoist_1_1, Hoist_motor_shaft_1, Brake_shaft_hoist_1 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_1 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Coupling_hoist_2 | Motor_hoist_2, Gearcase_hoist | Hoist_motor_shaft_2 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_2 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_3 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_4 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Gantry_apex_box | Suspension_strand_4, Suspension_strand_3, Suspension_strand_2, Suspension_strand_1, Gantry | Susp_pin_gantry |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_5 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Coupling_hoist_1 | Gearcase_hoist, Motor_hoist_1 | Hoist_motor_shaft_1 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_6 | Deck | Flange_drive_cabinets_2 |
| WK20_upper_works_house_boom_v05 | Cabinet_drive_7 | Deck | Flange_drive_cabinets_2 |

## 3. Contacts between components (physical load paths) and the mates

| Components | Touching body pairs | Examples |
|-|-|-|
| WK20_bail_v05 | WK20_dipper_v05 | 2 | Bail / Bail_pin_R; Bail / Bail_pin_L |
| WK20_bail_v05 | WK20_hoist_ropes_full_machine_v05 | 8 | Equalizer / Hoist_rope; Equalizer_pin / Hoist_rope |
| WK20_crawler_drive_tumbler_v05 | WK20_lower_works_v05 | 6 | Crawler_frame_end_tumbler_out_R / Tumbler; Crawler_frame_end_tumbler_in_R / Tumbler; Wheel_axle_tumbler_L / Tumbler; Crawler_frame_end_tumbler_out_L / Tumbler |
| WK20_crawler_front_idler_v05 | WK20_lower_works_v05 | 6 | Wheel_axle_idler_R / Idler; Crawler_frame_end_idler_in_R / Idler; Crawler_frame_end_idler_out_L / Idler; Crawler_frame_end_idler_in_L / Idler |
| WK20_dipper_door_v05 | WK20_dipper_latch_bar_v05 | 1 | Door_latch / Door_latch_bar |
| WK20_dipper_door_v05 | WK20_dipper_trip_lever_v05 | 4 | Door_lever_lug_2 / Trip_lever_plate_2; Door_lever_lug_1 / Trip_lever_plate_1; Door_lever_pin / Trip_lever_plate_2; Door_lever_pin / Trip_lever_plate_1 |
| WK20_dipper_door_v05 | WK20_dipper_v05 | 6 | Dipper_door / Latch_keeper; Dipper_door / Dipper; Dipper_door / Door_hinge_pin_R; Dipper_door / Door_hinge_pin_L |
| WK20_dipper_latch_bar_v05 | WK20_dipper_trip_lever_v05 | 1 | Trip_lever_link_pin / Door_latch_bar |
| WK20_dipper_trip_lever_v05 | WK20_trip_rope_full_machine_v05 | 2 | Trip_lever_eye_pin / Trip_rope_wrap; Trip_rope_socket / Trip_rope_wrap |
| WK20_dipper_v05 | WK20_handle_v05 | 6 | Handle_L / Dipper_lug_L_out; Handle_L / Dipper_lug_L_in; Handle_L / Handle_pin_L; Handle_R / Dipper_lug_R_in |
| WK20_dipper_v05 | WK20_pitch_brace_tubes_v05 | 4 | Brace_pin_R_2 / Dipper_brace_lug_R_2; Brace_pin_R_2 / Dipper_brace_lug_R_1; Brace_pin_L_2 / Dipper_brace_lug_L_2; Brace_pin_L_2 / Dipper_brace_lug_L_1 |
| WK20_handle_v05 | WK20_pitch_brace_rods_v05 | 4 | Brace_pin_R_1 / Handle_brace_lug_R_1; Brace_pin_R_1 / Handle_brace_lug_R_2; Brace_pin_L_1 / Handle_brace_lug_L_2; Brace_pin_L_1 / Handle_brace_lug_L_1 |
| WK20_handle_v05 | WK20_saddle_blocks_v05 | 2 | Saddle_L / Handle_L; Saddle_R / Handle_R |
| WK20_hoist_ropes_full_machine_v05 | WK20_upper_works_house_boom_v05 | 8 | Drum_rope_wrap_8 / Hoist_rope; Drum_rope_wrap_6 / Hoist_rope; Drum_rope_wrap_7 / Hoist_rope; Drum_hoist / Hoist_rope |
| WK20_lower_works_v05 | WK20_upper_works_house_boom_v05 | 1 | Roller_circle / Deck |
| WK20_pitch_brace_rods_v05 | WK20_pitch_brace_tubes_v05 | 4 | Pitch_brace_rod_L / Pitch_brace_tube_L; Pitch_brace_rod_L / Pitch_brace_adjuster_L; Pitch_brace_rod_R / Pitch_brace_adjuster_R; Pitch_brace_rod_R / Pitch_brace_tube_R |
| WK20_saddle_blocks_v05 | WK20_upper_works_house_boom_v05 | 2 | Saddle_L / Shipper_shaft; Saddle_R / Shipper_shaft |
| WK20_trip_rope_full_machine_v05 | WK20_upper_works_house_boom_v05 | 2 | Trip_rope_back / Trip_rope_wrap; Trip_sheave / Trip_rope_wrap |

Mates in the assembly: Mate_1_Swing_vertical_axis, Mate_2_Swing_deck_on_carbody, Mate_3_Pitch_shipper_shaft_axis, Mate_4_Pitch_machine_centre_plane, Mate_5_Crowd_handle_axis, Mate_6_Crowd_machine_centre_plane, Mate_7_Crowd_limit_d4, Mate_8_Pitch_limit_q3_point_1_m_along_handle, Mate_9_Dipper_handle_to_dipper_pins, Mate_10_Dipper_centre_plane, Mate_11_Pitch_braces_handle_end_pins, Mate_12_Pitch_braces_centre_plane, Mate_13_Pitch_brace_tubes_dipper_end_pins, Mate_14_Pitch_braces_rod_slides_in_its_tube, Mate_15_Pitch_braces_length_between_pins_sets_the_pitch_change_it_to_re_pitch_the_dipper, Mate_16_Bail_turns_on_its_side_pins, Mate_17_Bail_centre_plane, Mate_18_Door_hinge_axis, Mate_19_Door_centre_plane, Mate_20_Door_opens_outwards_to_its_stop, Mate_21_Latch_bar_centre_plane, Mate_22_Latch_bar_slides_in_its_guide, Mate_23_Latch_bar_travel_limit, Mate_24_Trip_bell_crank_pivot, Mate_25_Trip_bell_crank_centre_plane, Mate_26_Trip_bell_crank_turn_limit, Mate_27_Tumbler_right_axle, Mate_28_Tumbler_right_track_plane, Mate_29_Tumbler_left_axle, Mate_30_Tumbler_left_track_plane, Mate_31_Idler_right_axle, Mate_32_Idler_right_track_plane, Mate_33_Idler_left_axle, Mate_34_Idler_left_track_plane.
