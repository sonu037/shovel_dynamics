function [S, info] = condition_case_settings(case_name)
%CONDITION_CASE_SETTINGS  All numbers of one run of the test "load or machine condition".
%   [S, info] = condition_case_settings('worn_hoist_drive_digging')   settings struct (SI units, radians) and labels
%   names     = condition_case_settings()                             the 14 run names in the order of the plan
%   Plan: M2/experiments/11_load_or_machine_condition/test_plan.md, sections 3 (runs) and 10 (values).
%
%   The machine is the one of rope_rack_case_settings.m with drives (audited experiment, not edited). New here: five
%   changes of the machine, three motions and a load read from a table. Stuck rock and dipper are one rigid body for the
%   model, so the rock only changes the mass, the centre of mass and the inertia of "Handle and dipper".
%   Needs M2/scripts/rope_rack_shovel on the path.
    states = {'healthy','worn_hoist_drive','worn_crowd_drive','saddle_friction','slide_friction','stuck_rock'};
    names = [{'healthy_first_check'}, strcat(states, '_second_check'), strcat(states, '_digging'), {'healthy_twin_load'}];
    if nargin == 0, S = names; info = []; return; end
    assert(any(strcmp(case_name, names)), 'Unknown run name %s', case_name);

    % ---- the audited machine with drive inertia and losses (placeholders)
    S = rope_rack_case_settings('B1'); g = S.gravity;

    % ---- what has changed in the machine
    rock = 0; changed = 'healthy';
    if     startsWith(case_name, 'worn_hoist_drive'), S.hoist_loss = 0.13;                     changed = 'hoist loss 7 to 13 %';
    elseif startsWith(case_name, 'worn_crowd_drive'), S.crowd_loss = 0.16;                     changed = 'crowd loss 8 to 16 %';
    elseif startsWith(case_name, 'saddle_friction'),  S.saddle_friction = S.saddle_friction + 40e3; changed = 'saddle friction +40 kN m';
    elseif startsWith(case_name, 'slide_friction'),   S.crowd_friction  = S.crowd_friction + 10e3;  changed = 'slide friction +10 kN';
    elseif startsWith(case_name, 'stuck_rock'),       rock = 2000;                             changed = '2 t of rock stuck in the dipper';
    end
    M = S.dipper_mass; total = M + rock;                    % the rock sits at the bail
    along  = (M*S.mass_along  + rock*S.bail_along)/total;   % common centre of mass, d4 + this along the handle [m]
    height = (M*S.mass_height + rock*S.bail_height)/total;  % the same, normal to the handle [m]
    S.dipper_inertia = S.dipper_inertia + M*((S.mass_along - along)^2 + (S.mass_height - height)^2) ...
                                        + rock*((S.bail_along - along)^2 + (S.bail_height - height)^2);
    S.dipper_mass = total; S.mass_along = along; S.mass_height = height;

    % ---- motion, repeats after 48 s
    if endsWith(case_name, 'first_check'),      motion = 'first check motion';  p = [-20 20 1 7.75 0.75 3];
    elseif endsWith(case_name, 'second_check'), motion = 'second check motion'; p = [-17 15 3 7.85 0.65 2];
    else,                                       motion = 'digging motion';      p = [-22 17 2 7.65 0.60 5]; end
    S.q3_mid = p(1)*pi/180; S.q3_half = p(2)*pi/180; S.q3_harmonic = p(3);
    S.d4_mid = p(4);        S.d4_half = p(5);        S.d4_harmonic = p(6);

    % ---- load at the tooth tip, from the locked tables; the check motions have none
    here = fileparts(mfilename('fullpath'));
    T = load(fullfile(here, '..', '..', 'experiments', '11_load_or_machine_condition', 'design', 'load_tables.mat'));
    S.load_kind = 0; S.contact_kind = 0; S.load_table = T.digging; what = 'no load';
    if endsWith(case_name, 'digging'),       S.load_kind = 3; S.contact_kind = 1; what = 'digging load';
    elseif endsWith(case_name, 'twin_load'), S.load_kind = 3; S.contact_kind = 1; S.load_table = T.twin; what = 'twin of the digging load'; end

    % ---- values that follow, same formulas as rope_rack_case_settings.m
    [lt, th, ex, ey, per_q3, per_d4] = rope_geometry(S.q3_mid, S.d4_mid, S);
    S.hoist_travel_at_start = S.sheave_radius*th - lt;
    r0 = S.d4_mid + S.mass_along;
    need = [S.dipper_mass*g*(r0*cos(S.q3_mid) - S.mass_height*sin(S.q3_mid)); S.dipper_mass*g*sin(S.q3_mid)];
    x = [per_q3, -S.pinion_radius; per_d4, 1] \ need;
    S.rope_force_at_start  = x(1);
    S.crowd_force_at_start = x(2);
    rope_EA = 2.710e8; damping_ratio = 0.035;
    S.rope_stiffness = rope_EA/(lt + S.boom_rope);
    felt_mass = (S.dipper_inertia + S.dipper_mass*r0^2)/per_q3^2;
    S.rope_damping = 2*damping_ratio*sqrt(S.rope_stiffness*felt_mass);
    wc = 5; mh = S.hoist_drive_mass + felt_mass; mc = S.crowd_drive_mass + S.dipper_mass;
    S.hoist_Kp = mh*wc^2; S.hoist_Kd = 2*mh*wc; S.hoist_Ki = mh*wc^3/4;
    S.crowd_Kp = mc*wc^2; S.crowd_Kd = 2*mc*wc; S.crowd_Ki = mc*wc^3/4;
    S.pin_angle_at_start = atan2(-ey, -ex) - S.q3_mid;

    info = struct('name',case_name, 'layer','with drive inertia and losses (placeholders)', 'motion',motion, 'machine',changed, 'load',what);
end
