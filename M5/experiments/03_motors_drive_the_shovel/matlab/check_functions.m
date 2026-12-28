function ok = check_functions(shovels)
%CHECK_FUNCTIONS  Do the MATLAB functions give the same drives, motors and ground as Python? For states taken out of the Python runs.
%   Compared with the values that write_shovels_for_matlab.py saved: settings, wanted motion through the drives, rates of the motor states, forces.
%   Needs M2/scripts/rope_rack_shovel and M4/experiments/sensor_and_filter_choice/matlab on the path. Also runs in Octave.
    field = {'rope_stiffness','rope_damping','rope_force_at_start','crowd_force_at_start','hoist_travel_at_start', ...
             'hoist_Kp','hoist_Kd','hoist_Ki','crowd_Kp','crowd_Kd','crowd_Ki'};
    n = size(shovels.sizes, 1); worst = zeros(1, 4);
    for k = 1:n
        for kind = 1:2
            S = motor_driven_settings(k, shovels, kind);
            assert(S.friction_speed == 1e-3, 'check:friction', 'The friction of shovel %d is smoothed in another way.', k);
            a = cellfun(@(f) S.(f), field); b = shovels.setup(k, :);
            worst(1) = max(worst(1), max(abs(a - b)./max(1, abs(b))));
            for j = 1:size(shovels.points, 3)
                p = squeeze(shovels.points(k, kind, j, :)); t = p(1); x = p(2:15); dx = p(16:29); y = p(30:44);
                [h, hv, c, cv] = what_the_operator_wants(t, S);
                travel = x(3) - S.pinion_radius*x(1) - (S.d4_mid - S.pinion_radius*S.q3_mid); speed = x(4) - S.pinion_radius*x(2);
                [ra, ~, ya] = motor_and_drive([h hv], [x(5) x(6)], [x(7); x(9:11)], S.hoist_motor, S.hoist_loss);
                [rb, ~, yb] = motor_and_drive([c cv], [travel speed], [x(8); x(12:14)], S.crowd_motor, S.crowd_loss);
                [Fx, Fy] = ground_pushes_back(t, x(1:4), S);
                worst(2) = max(worst(2), max(abs([ra(1) - dx(7), rb(1) - dx(8)]))/1e5);                       % speed control, share of 100 kN per second
                worst(3) = max(worst(3), max(abs([ra(2:4) - dx(9:11); rb(2:4) - dx(12:14); ya([3 8 9 10]) - y([6 8 9 12]); yb([3 8 9 10]) - y([7 10 11 13])])));
                worst(4) = max(worst(4), max(abs([ya(1) - y(2), yb(1) - y(3), Fx - y(4), Fy - y(5)]))/shovels.largest(k, kind));
            end
        end
    end
    ok = all(worst < 1e-7);
    fprintf('%d shovels, MATLAB functions against Python: settings %.1e, speed control %.1e, motor currents and fields %.1e, forces %.1e of the largest -> %s\n', ...
        n, worst, char('FAIL'*(~ok) + 'PASS'*ok));
end
