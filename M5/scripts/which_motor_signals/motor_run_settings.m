function [S, info] = motor_run_settings(run, shovel)
%MOTOR_RUN_SETTINGS  All numbers of the four motor runs. Plan: M5/experiments/01_which_motor_signals/test_plan.md, section 3.
%   names = motor_run_settings()              names of the runs
%   [S, info] = motor_run_settings(run, L)    settings for the model; L: signals of the saved shovel run
%   info = motor_run_settings(run)            saved shovel run that belongs to it, and the heat of the motor
%   Currents, voltages, fields, resistances and speeds are shares of the rated ones (nameplate: 25.4 Hz). The motor fits the
%   nameplate; its inner values are invented. The same numbers stand in design/four_runs.py; the comparison checks that.
    runs = {'digging_cold','digging',0.8; 'digging_hot','digging',1.2; 'empty_cold','empty',0.8; 'empty_hot','empty',1.2; ...
            'trial','digging',1.1};                     % the last one only tests the code
    if nargin == 0, S = runs(1:4,1)'; return; end
    k = find(strcmp(runs(:,1), run), 1);
    if isempty(k), error('settings:run', 'No run "%s".', run); end
    heat = runs{k,3}; info = struct('shovel_run',runs{k,2}, 'heat',heat);
    if nargin == 1, S = info; return; end

    im = 0.42; rated_slip = 0.01; stator_resistance = 0.014; leak = 0.2;      % im: part of the current that makes the field
    sensor = 1.03;                                                            % the measured rotor temperature reads 3 % high
    iq = sqrt(1 - im^2); vd = stator_resistance*im - leak*iq;
    Ls = (sqrt(1 - vd^2) - stator_resistance*iq)/im; Lm = sqrt(Ls*(Ls - leak));
    rotor_resistance = rated_slip*Ls*im/iq; rated_torque = Lm^2/Ls*im*iq;
    motor = @(rotor_in_drive) [Ls Lm leak rated_torque im heat*stator_resistance heat*rotor_resistance stator_resistance rotor_in_drive];
    S.without_heat_correction = motor(rotor_resistance);
    S.with_heat_correction    = motor(rotor_resistance*heat/sensor);
    S.field_at_start = [Ls*im 0 Lm*im 0];
    S.drive_at_start = [0 0 Lm*im 0 0];
    % force at rated torque [N] and speed at rated frequency [m/s]
    S.hoist = [1432e3 0.887]; S.crowd = [650e3 0.544];
    S.hoist_wanted = [shovel.t shovel.hoist_drive(:,4)/S.hoist(1) shovel.hoist_drive(:,2)/S.hoist(2)];
    S.crowd_wanted = [shovel.t shovel.crowd_drive(:,4)/S.crowd(1) shovel.crowd_drive(:,2)/S.crowd(2)];
end
