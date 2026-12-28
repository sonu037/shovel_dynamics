function S = motor_driven_settings(k, shovels, drive_kind)
%MOTOR_DRIVEN_SETTINGS  All numbers of one motor-driven shovel for the audited model rope_rack_shovel.slx (SI units, radians).
%   S = motor_driven_settings(k, load('shovels_for_matlab.mat'), 1)     k = 1, 2, ... ; shovel number k - 1 of the Python test
%   drive_kind  1 plain drive, 2 drive that corrects for the heat of the rotor
%   Starts from the audited function random_shovel_settings.m (M4/experiments/sensor_and_filter_choice/matlab) and adds the ground, the push of the crowd and
%   the two motors. Needs that folder and M2/scripts/rope_rack_shovel on the path.
    empty = shovels; empty.load_x = 0*shovels.ground; empty.load_y = empty.load_x;
    S = random_shovel_settings(k, empty);
    S = rmfield(S, 'load_table');
    S.ground_strength = double(shovels.ground(:, k));
    S.crowd_push      = double(shovels.push(:, k));
    S.yield_speed     = shovels.yield_speed(k);
    % rated force, rated speed, field current, torque current, rate of the field, heat, limit, field curve; then start force, mass moved, largest speed
    S.hoist_motor = [shovels.motors(:, 1, drive_kind, k); S.rope_force_at_start;  S.hoist_Kp/25; 1.6];
    S.crowd_motor = [shovels.motors(:, 2, drive_kind, k); S.crowd_force_at_start; S.crowd_Kp/25; 0.7];
end
