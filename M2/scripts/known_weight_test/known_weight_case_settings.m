function [S, info] = known_weight_case_settings(case_name)
%KNOWN_WEIGHT_CASE_SETTINGS  All numbers of one run of the known-weight test.
%   [S, info] = known_weight_case_settings('geometry_only_4')   settings struct (SI units, radians) and labels
%   names     = known_weight_case_settings()                    the 16 run names in the order of the plan
%   Plan: M2/experiments/10_known_weight_test/test_plan.md, sections 3 (runs) and 10 (values).
%
%   The machine is the one of rope_rack_case_settings.m (audited experiment, not edited). New here: three
%   motions, and a payload that moves with the dipper. Payload and dipper are one rigid body for the model, so
%   the payload only changes the mass, the centre of mass and the inertia of "Handle and dipper".
%   Needs M2/scripts/rope_rack_shovel on the path.
    sets = {'geometry_only','with_drives'}; names = cell(1,16);
    for k = 1:16, names{k} = sprintf('%s_%d', sets{1 + (k > 8)}, mod(k-1,8) + 1); end
    if nargin == 0, S = names; info = []; return; end
    assert(any(strcmp(case_name, names)), 'Unknown run name %s', case_name);
    number = str2double(case_name(end)); drives = strncmp(case_name, 'with', 4);

    % ---- the audited machine: layer A = geometry only, layer B = with drive inertia and losses (placeholders)
    if drives, S = rope_rack_case_settings('B1'); else, S = rope_rack_case_settings('A1'); end
    g = S.gravity;

    % ---- payload, fixed to the dipper at the bail
    payloads = [0 8420 0 8420 35000 0 0 0];              % [kg]
    m = payloads(number); M = S.dipper_mass; total = M + m;
    along  = (M*S.mass_along  + m*S.bail_along)/total;   % common centre of mass, d4 + this along the handle [m]
    height = (M*S.mass_height + m*S.bail_height)/total;  % the same, normal to the handle [m]
    S.dipper_inertia = S.dipper_inertia + M*((S.mass_along - along)^2 + (S.mass_height - height)^2) ...
                                        + m*((S.bail_along - along)^2 + (S.bail_height - height)^2);
    S.dipper_mass = total; S.mass_along = along; S.mass_height = height;

    % ---- motion, repeats after 48 s
    if number <= 2,     motion = 'calibration motion'; p = [-20 20 1 7.75 0.75 3];
    elseif number <= 5, motion = 'check motion';       p = [-17 15 3 7.85 0.65 2];
    else,               motion = 'work motion';        p = [-22 17 2 7.65 0.60 5]; end
    S.q3_mid = p(1)*pi/180; S.q3_half = p(2)*pi/180; S.q3_harmonic = p(3);
    S.d4_mid = p(4);        S.d4_half = p(5);        S.d4_harmonic = p(6);

    % ---- external force: none, or the test force of 100 kN in x and y at the bail (run 7) or tooth tip (run 8)
    S.load_kind = 2*(number >= 7); S.contact_kind = double(number == 8);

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

    inside = {'empty dipper','known weight','empty dipper','known weight','full dipper','empty dipper','empty dipper','empty dipper'};
    loads  = {'no force','no force','no force','no force','no force','no force','test force at the bail','test force at the tooth tip'};
    layers = {'geometry only','with drive inertia and losses (placeholders)'};
    info = struct('name',case_name, 'layer',layers{1 + drives}, 'motion',motion, 'inside',inside{number}, ...
                  'load',loads{number}, 'payload_kg',m);
end
