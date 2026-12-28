function ok = check_shovels(shovels)
%CHECK_SHOVELS  Do the MATLAB functions give the same shovels as Python? Settings, wanted motion and digging force.
%   Compared with the values that write_shovels_for_matlab.py saved. Allowed: 1e-9 of the size of each value.
%   Needs M2/scripts/rope_rack_shovel and M2/scripts/load_or_machine_condition on the path. Also runs in Octave.
    field = {'rope_stiffness','rope_damping','rope_force_at_start','crowd_force_at_start','hoist_travel_at_start', ...
             'hoist_Kp','hoist_Kd','hoist_Ki','crowd_Kp','crowd_Kd','crowd_Ki'};
    n = size(shovels.sizes, 1); worst = zeros(1, 3);
    for k = 1:n
        S = random_shovel_settings(k, shovels);
        a = cellfun(@(f) S.(f), field); b = shovels.setup(k, :);
        worst(1) = max(worst(1), max(abs(a - b)./max(1, abs(b))));
        for j = 1:numel(shovels.times)
            t = shovels.times(j); r = zeros(1, 6);
            [r(1), r(2), r(3), r(4)] = drive_references_any_phase(t, S);
            [r(5), r(6)] = load_from_table(t, 0, S);
            c = squeeze(shovels.points(k, j, :))';
            worst(2) = max(worst(2), max(abs(r(1:4) - c(1:4))));
            worst(3) = max(worst(3), max(abs(r(5:6) - c(5:6)))/shovels.largest(k));
        end
    end
    ok = all(worst < 1e-9);
    fprintf('%d shovels, MATLAB functions against Python: settings %.1e, wanted motion %.1e m or m/s, digging force %.1e of the largest -> %s\n', ...
        n, worst, char('FAIL'*(~ok) + 'PASS'*ok));
end
