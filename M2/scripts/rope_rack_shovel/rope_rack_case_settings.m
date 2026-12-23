function [S, info] = rope_rack_case_settings(case_name)
%ROPE_RACK_CASE_SETTINGS  All numbers of one run of the rope- and rack-driven shovel experiment.
%   [S, info] = rope_rack_case_settings('A5')   settings struct (numbers only, SI units, radians) and labels
%   names     = rope_rack_case_settings()       the 13 run names in the order of the specification
%   Spec: M2/experiments/09_rope_rack_plant/rev1/SPEC.md, sections 5 (runs) and 6 (values and sources).
%   Values marked "other machine", "estimate" or "placeholder" there are not data of Machine A.
    names = {'A1','A2','A3','A4','A5','A6','B1','B2','B3','B4','B5','B6','Z'};
    if nargin == 0, S = names; info = []; return; end
    assert(any(strcmp(case_name, names)), 'Unknown run name %s', case_name);
    g = 9.80665;

    % ---- Machine A (Rasuli thesis Table 6 and p. 70; IEEE 2014 Table II)
    S = struct();
    S.gravity        = g;
    S.dipper_mass    = 54300;             % handle and dipper [kg]
    S.mass_along     = -1.32;             % centre of mass, d4 + this along the handle [m]
    S.dipper_inertia = 287900;            % about the centre of mass [kg m^2]
    S.saddle_damping = 3800;              % [N m s/rad]
    S.saddle_friction = 340;              % [N m]
    S.crowd_damping  = 1473;              % [N s/m]
    S.crowd_friction = 480;               % [N]
    S.friction_speed = 1e-3;              % tanh(speed/this) [rad/s, m/s]
    S.bail_along     = 1.5;               % bail station, d4 + this along the handle [m]
    boom_length = 9.21; boom_angle = pi/4;
    S.sheave_x = boom_length*cos(boom_angle);
    S.sheave_y = boom_length*sin(boom_angle);

    % ---- other machine (WK-20), estimates and placeholders (SPEC section 6)
    S.sheave_radius = 1.085;              % [m]
    S.pinion_radius = 0.340;              % [m]
    S.drum_radius   = 0.985;              % [m] only turns torque into rope force; cancels from every result
    S.bail_height   = 0.639;              % bail above the line through the shaft, normal to the handle [m]
    S.mass_height   = 0.304;              % centre of mass, same direction [m]
    S.tip_ahead     = 2.318;              % tooth tip ahead of the bail, along the handle [m]
    S.tip_height    = -0.550;             % tooth tip, normal to the handle, from the line through the shaft [m]
    rope_EA = 2.710e8; damping_ratio = 0.035;
    S.boom_rope = 14.5;                   % rope along the boom, sheave to drum [m]
    S.hoist_drive_mass = 2*26.5*(32.4/0.985)^2;     % 57,345 kg felt at the rope
    S.crowd_drive_mass = 14.8*(48.6/0.340)^2;       % 302,396 kg felt at the rack
    S.hoist_loss = 0.07;                  % share of the drive force lost
    S.crowd_loss = 0.08;

    % ---- layer A (geometry only), layer B (with drives), run Z (bridge to the M1 equations)
    layer = case_name(1);
    if layer ~= 'B'
        S.hoist_drive_mass = 1000; S.crowd_drive_mass = 1000;
        S.hoist_loss = 0; S.crowd_loss = 0;
    end
    if layer == 'Z', S.bail_height = 0; S.mass_height = 0; number = 4; else, number = str2double(case_name(2)); end

    % ---- motion, load and contact point
    S.base_speed = 2*pi/48;               % everything repeats after 48 s [rad/s]
    S.ramp_time  = 10;                    % smooth start [s]
    S.q3_mid = -20*pi/180; S.q3_half = 20*pi/180;
    S.d4_mid = 7.75;       S.d4_half = 0.75;
    if number <= 2, S.q3_harmonic = 1; S.d4_harmonic = 4; motion = 'calibration motion';
    else,           S.q3_harmonic = 2; S.d4_harmonic = 3; motion = 'held-out motion'; end
    kinds    = [0 1 0 2 2 2];             % 0 none, 1 known weight, 2 test load in x and y
    contacts = [0 0 0 0 1 2];             % 0 bail, 1 tooth tip, 2 sliding
    S.load_kind = kinds(number); S.contact_kind = contacts(number);
    S.known_load_weight = 8420*g;         % Rasuli's known load [N]
    S.test_load     = 100e3;              % [N]
    S.contact_slide = 1.0;                % [m]

    % ---- values that follow: start in static balance, rope stiffness, controller (5 rad/s)
    [lt, th, ~, ~, per_q3, per_d4] = rope_geometry(S.q3_mid, S.d4_mid, S);
    S.hoist_travel_at_start = S.sheave_radius*th - lt;
    r0 = S.d4_mid + S.mass_along;
    need = [S.dipper_mass*g*(r0*cos(S.q3_mid) - S.mass_height*sin(S.q3_mid)); S.dipper_mass*g*sin(S.q3_mid)];
    x = [per_q3, -S.pinion_radius; per_d4, 1] \ need;
    S.rope_force_at_start  = x(1);
    S.crowd_force_at_start = x(2);
    S.rope_stiffness = rope_EA/(lt + S.boom_rope);
    felt_mass = (S.dipper_inertia + S.dipper_mass*r0^2)/per_q3^2;
    S.rope_damping = 2*damping_ratio*sqrt(S.rope_stiffness*felt_mass);
    wc = 5; mh = S.hoist_drive_mass + felt_mass; mc = S.crowd_drive_mass + S.dipper_mass;
    S.hoist_Kp = mh*wc^2; S.hoist_Kd = 2*mh*wc; S.hoist_Ki = mh*wc^3/4;
    S.crowd_Kp = mc*wc^2; S.crowd_Kd = 2*mc*wc; S.crowd_Ki = mc*wc^3/4;

    % ---- small numbers the solver needs: sheave, drum and rope tip cannot be massless
    S.idler_mass  = 1;                    % rim mass of the sheave and of the drum [kg]; below 2 N of rope force
    S.tip_inertia = 0.01;                 % rope end fitting [kg m^2]
    % pin angle at the bail at the start: the rope end points away from the sheave
    [~, ~, ex, ey] = rope_geometry(S.q3_mid, S.d4_mid, S);
    S.pin_angle_at_start = atan2(-ey, -ex) - S.q3_mid;

    loads = {'no load','known weight at the bail','no load','load in x and y at the bail', ...
             'load in x and y at the tooth tip','load in x and y, contact point sliding'};
    layers = struct('A','geometry only', 'B','with drive inertia and losses (placeholders)', 'Z','bridge to the M1 equations');
    info = struct('name',case_name, 'layer',layers.(layer), 'motion',motion, 'load',loads{number});
end
