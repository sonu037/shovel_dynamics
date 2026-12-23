function [hoist_ref, hoist_rate_ref, crowd_ref, crowd_rate_ref] = drive_references(t, settings)
%DRIVE_REFERENCES  What the operator asks of the two drives at time t.
%   The wanted handle motion is q3 = q3_mid + q3_half*sin(n w0 t), d4 = d4_mid + d4_half*sin(m w0 t),
%   started smoothly over S.ramp_time. It is turned into rope travel and crowd travel with the geometry
%   of a rope that does not stretch. All four outputs are zero at t = 0. [m, m/s]
%   The builder copies this function and rope_geometry.m into the model.
    S = settings;                         % numbers of this run, from rope_rack_case_settings.m
    [a, a_rate] = smooth_start(t, S.ramp_time);
    wq = S.q3_harmonic*S.base_speed;
    wd = S.d4_harmonic*S.base_speed;
    q3      = S.q3_mid + a*S.q3_half*sin(wq*t);
    q3_rate = a_rate*S.q3_half*sin(wq*t) + a*S.q3_half*wq*cos(wq*t);
    d4      = S.d4_mid + a*S.d4_half*sin(wd*t);
    d4_rate = a_rate*S.d4_half*sin(wd*t) + a*S.d4_half*wd*cos(wd*t);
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
