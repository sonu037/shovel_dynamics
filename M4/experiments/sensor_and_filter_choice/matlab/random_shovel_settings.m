function S = random_shovel_settings(k, shovels)
%RANDOM_SHOVEL_SETTINGS  All numbers of one random shovel for the audited model rope_rack_shovel.slx (SI units, radians).
%   S = random_shovel_settings(k, load('shovels_for_matlab.mat'))   k = 1, 2, ... ; shovel number k - 1 of the Python test
%   Starts from the audited settings (rope_rack_case_settings.m, run B1) and replaces what differs from shovel to shovel.
%   Needs M2/scripts/rope_rack_shovel on the path.
    P = cell2struct(num2cell(shovels.sizes(k, :)), shovels.size_names(:)', 2);
    S = rope_rack_case_settings('B1'); g = S.gravity;

    % ---- sizes, masses, friction
    S.dipper_mass    = P.Md;   S.mass_along      = P.c;    S.mass_height = P.hM;   S.dipper_inertia = P.Izz;
    S.saddle_damping = P.fv3;  S.saddle_friction = P.fc3;  S.crowd_damping = P.fv4; S.crowd_friction = P.fc4;
    S.friction_speed = P.eps;
    S.bail_along     = P.datum; S.bail_height    = P.hb;
    S.sheave_x       = P.LBS*cos(P.boom); S.sheave_y = P.LBS*sin(P.boom);
    S.sheave_radius  = P.Rs;   S.pinion_radius   = P.Rp;
    S.tip_ahead      = P.tip_ahead; S.tip_height = P.ht;
    S.boom_rope      = P.boom_span;
    S.hoist_drive_mass = P.Mh; S.crowd_drive_mass = P.Mc;
    S.hoist_loss     = P.muh;  S.crowd_loss      = P.muc;

    % ---- motion, repeats after 48 s; digging force at the tooth tip from its table
    m = shovels.motion(k, :);
    S.q3_mid = m(1)*pi/180; S.q3_half = m(2)*pi/180; S.q3_harmonic = m(3); S.q3_phase = m(4);
    S.d4_mid = m(5);        S.d4_half = m(6);        S.d4_harmonic = m(7); S.d4_phase = m(8);
    S.load_kind = 3; S.contact_kind = 1;
    S.load_table = double([shovels.load_x(:, k), shovels.load_y(:, k)]);

    % ---- values that follow, same formulas as rope_rack_case_settings.m
    [lt, th, ex, ey, per_q3, per_d4] = rope_geometry(S.q3_mid, S.d4_mid, S);
    S.hoist_travel_at_start = S.sheave_radius*th - lt;
    r0 = S.d4_mid + S.mass_along;
    need = [S.dipper_mass*g*(r0*cos(S.q3_mid) - S.mass_height*sin(S.q3_mid)); S.dipper_mass*g*sin(S.q3_mid)];
    x = [per_q3, -S.pinion_radius; per_d4, 1] \ need;
    S.rope_force_at_start  = x(1);
    S.crowd_force_at_start = x(2);
    S.rope_stiffness = P.EA/(lt + S.boom_rope);
    felt_mass = (S.dipper_inertia + S.dipper_mass*r0^2)/per_q3^2;
    S.rope_damping = 2*P.zeta*sqrt(S.rope_stiffness*felt_mass);
    wc = 5; mh = S.hoist_drive_mass + felt_mass; mc = S.crowd_drive_mass + S.dipper_mass;
    S.hoist_Kp = mh*wc^2; S.hoist_Kd = 2*mh*wc; S.hoist_Ki = mh*wc^3/4;
    S.crowd_Kp = mc*wc^2; S.crowd_Kd = 2*mc*wc; S.crowd_Ki = mc*wc^3/4;
    S.pin_angle_at_start = atan2(-ey, -ex) - S.q3_mid;
end
