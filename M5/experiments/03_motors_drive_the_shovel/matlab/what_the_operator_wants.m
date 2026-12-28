function [hoist_ref, hoist_rate_ref, crowd_ref, crowd_rate_ref] = what_the_operator_wants(t, settings)
%WHAT_THE_OPERATOR_WANTS  Travel and speed that the operator asks of the two drives at time t.
%   The audited function drive_references_any_phase.m (M4/experiments/sensor_and_filter_choice/matlab) with one addition: while digging the crowd is asked to
%   go further out, by settings.crowd_push [m] (one period of 48 s, evenly spaced, straight lines between the points).
%   Same as wanted() and rope() in ../design/motor_driven_shovel.py. All outputs are zero at t = 0. [m, m/s]
    S = settings;                         % numbers of this run, from motor_driven_settings.m
    [a, a_rate] = smooth_start(t, S.ramp_time);
    wq = S.q3_harmonic*S.base_speed;
    wd = S.d4_harmonic*S.base_speed;
    u = wq*t + S.q3_phase;
    v = wd*t + S.d4_phase;
    n = numel(S.crowd_push);
    p = mod(t*S.base_speed/(2*pi), 1)*n;  % place in the table, 0 to n
    i = min(floor(p), n - 1);
    push = S.crowd_push(i + 1)*(1 - (p - i)) + S.crowd_push(mod(i + 1, n) + 1)*(p - i);
    q3      = S.q3_mid + a*S.q3_half*sin(u);
    q3_rate = a_rate*S.q3_half*sin(u) + a*S.q3_half*wq*cos(u);
    d4      = S.d4_mid + a*S.d4_half*sin(v) + a*push;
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
