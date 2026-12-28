function [hoist_ref, hoist_rate_ref, crowd_ref, crowd_rate_ref] = drive_references_any_phase(t, settings)
%DRIVE_REFERENCES_ANY_PHASE  What the operator asks of the two drives at time t, for a random shovel.
%   The audited function drive_references.m (M2/scripts/rope_rack_shovel) with one addition: both waves may start at any
%   point (S.q3_phase, S.d4_phase [rad]). Same as reference() in ../design/digging_shovels.py. All outputs are zero at
%   t = 0. [m, m/s]. The run script puts this function and rope_geometry.m into the model, in memory only.
    S = settings;                         % numbers of this run, from random_shovel_settings.m
    [a, a_rate] = smooth_start(t, S.ramp_time);
    wq = S.q3_harmonic*S.base_speed;
    wd = S.d4_harmonic*S.base_speed;
    u = wq*t + S.q3_phase;
    v = wd*t + S.d4_phase;
    q3      = S.q3_mid + a*S.q3_half*sin(u);
    q3_rate = a_rate*S.q3_half*sin(u) + a*S.q3_half*wq*cos(u);
    d4      = S.d4_mid + a*S.d4_half*sin(v);
    d4_rate = a_rate*S.d4_half*sin(v) + a*S.d4_half*wd*cos(v);
    [tangent_length, sheave_angle, ~, ~, per_q3, per_d4] = rope_geometry(q3, d4, S);
    hoist_ref      = S.sheave_radius*sheave_angle - tangent_length - S.hoist_travel_at_start;
    hoist_rate_ref = per_q3*q3_rate + per_d4*d4_rate;
    crowd_ref      = (d4 - S.pinion_radius*q3) - (S.d4_mid - S.pinion_radius*S.q3_mid);
    crowd_rate_ref = d4_rate - S.pinion_radius*q3_rate;
end

function [a, a_rate] = smooth_start(t, T)
    x = min(max(t/T, 0), 1);
    a = x^3*(10 - 15*x + 6*x^2);
    a_rate = 30*x^2*(1 - x)^2/T;
end
