function R = run_load_or_machine_condition(varargin)
%RUN_LOAD_OR_MACHINE_CONDITION  Run the 14 cases of the test "load or machine condition" and check the machine.
%
%   Plan: M2/experiments/11_load_or_machine_condition/test_plan.md. Runs in section 3, checks in section 7. The model
%   M2/model/rope_rack_shovel.slx is the audited one. Only the text of its load block is replaced, in memory; the file on
%   disk is never saved, and its MD5 is checked before and after. The limits below are those of the audited experiment and
%   must not be edited after results have been seen.
%   This script simulates, checks the machine and saves the signals. Changes and loads are read afterwards by
%   M2/experiments/11_load_or_machine_condition/compare_with_predictions.py from the saved signals.
%   The check functions are copies of those in run_known_weight_test.m, with the new runs.
%
%   USAGE (MATLAB Online, from an empty temporary folder):
%     run_load_or_machine_condition('ShortTrial', true)   % 12 s of four cases; saves nothing
%     run_load_or_machine_condition                       % the 14 cases, 72 s each; saves results/
%   Both need a clean repository and the file locked_files_md5.txt.

    p = inputParser;
    addParameter(p, 'ShortTrial', false, @islogical);
    parse(p, varargin{:});
    short = p.Results.ShortTrial;

    here = fileparts(mfilename('fullpath'));
    root = fileparts(fileparts(fileparts(here)));
    machine = fullfile(root, 'M2', 'scripts', 'rope_rack_shovel');
    mdl  = 'rope_rack_shovel';
    file = fullfile(root, 'M2', 'model', [mdl '.slx']);
    test = fullfile(root, 'M2', 'experiments', '11_load_or_machine_condition');
    outDir = fullfile(test, 'results');
    addpath(here, machine);
    LIMIT = struct('drum_travel_m',1e-4, 'pull_direction_deg',1e-3, 'crowd_travel_m',1e-5, ...
        'energy_relative',1e-4, 's_min',5.89, 's_max',10.79, 'force_N',0.1, 'point_m',1e-5);
    log_step = 1/300;
    if short, names = {'slide_friction_second_check','worn_hoist_drive_digging','stuck_rock_digging','healthy_twin_load'}; stop_time = 12;
    else,     names = condition_case_settings(); stop_time = 72; end

    % ---- clean repository, before anything is written
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root)); commit = strtrim(commit);
    [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
    clean = s1 == 0 && s2 == 0 && isempty(strtrim(st));
    if ~clean, error('run:dirty', 'The repository is not clean; the run needs the lock commit.\n%s', st); end
    if ~short
        if isfolder(outDir), error('run:exists', '%s exists. There is one run only.', outDir); end
        mkdir(outDir); diary(fullfile(outDir, 'run_log.txt')); stopDiary = onCleanup(@() diary('off')); %#ok<NASGU>
    end
    stamp = char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss'));
    fprintf('Load or machine condition. %s UTC, MATLAB %s\nCommit %s, clean %d, short trial %d\n', stamp, version, commit, clean, short);

    % ---- every locked file is the committed one
    lock = fullfile(test, 'locked_files_md5.txt'); same = false; listed = {};
    if isfile(lock)
        listed = regexp(fileread(lock), '([0-9a-f]{32})  (\S+)', 'tokens'); same = ~isempty(listed);
        for k = 1:numel(listed)
            ok = strcmp(file_md5(fullfile(root, listed{k}{2})), listed{k}{1}); same = same && ok;
            fprintf('%s  %s  %s\n', listed{k}{1}, listed{k}{2}, pf(ok));
        end
    end
    fprintf('Locked files: %d listed -> %s\n', numel(listed), pf(same));
    if ~same, error('run:lock', 'The locked files do not match or are not listed.'); end
    model_md5 = file_md5(file);

    % ---- the values the model will use, block by block, with the audited load block still in place
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(file); closeModel = onCleanup(@() close_system(mdl, 0)); %#ok<NASGU>
    values = true;
    for k = 1:numel(names), values = check_values_in_model(mdl, names{k}, machine, k == 1) && values; end
    fprintf('Values in the model equal the plan, %d runs -> %s\n', numel(names), pf(values));
    if ~values, error('run:values', 'The model does not hold the values of the plan.'); end

    % ---- the load block gets the function that reads a table, in memory only
    block = [mdl '/Load at contact point']; text = fileread(fullfile(here, 'load_from_table.m'));
    c = get_param(block, 'MATLABFunctionConfiguration'); c.FunctionScript = text;
    d = find(find(sfroot, '-isa','Stateflow.EMChart', 'Path',block), '-isa','Stateflow.Data', 'Name','settings');
    d.Scope = 'Parameter'; d.Tunable = false;
    c = get_param(block, 'MATLABFunctionConfiguration');
    changed = same_text(c.FunctionScript, text) && strcmp(d.Scope, 'Parameter');
    fprintf('The load block holds the function that reads a table, in memory -> %s\n', pf(changed));
    if ~changed, error('run:load', 'The load block was not replaced.'); end

    % ---- runs
    allPass = values; summary = struct();
    for k = 1:numel(names)
        [S, info] = condition_case_settings(names{k});
        fprintf('\n=== Run %d, %s: %s; %s; %s ===\n', k, names{k}, info.machine, info.motion, info.load);
        [L, seconds] = simulate(mdl, S, log_step, stop_time);
        fprintf('   simulated %g s in %.0f s\n', stop_time, seconds);
        G = check_plant(L, S, LIMIT);
        need = [G.rope_path G.rack_path G.pull_and_range G.load];
        if ~short, need(end+1) = G.energy; end %#ok<AGROW>
        allPass = allPass && all(need); summary.(names{k}) = G;
        if ~short
            run = struct('name',names{k}, 'info',info, 'settings',S, 'commit',commit, 'time_utc',stamp, ...
                'matlab',version, 'stop_time',stop_time, 'log_step',log_step, 'columns',column_names(), 'signals',L, 'gates',G); %#ok<NASGU>
            f = fullfile(outDir, sprintf('run_%02d_%s.mat', k, names{k}));
            save(f, '-struct', 'run', '-v7');
            fprintf('   saved %s\n', f);
        end
    end
    unchanged = strcmp(file_md5(file), model_md5);
    fprintf('\nThe model file on disk is unchanged -> %s\n', pf(unchanged));
    fprintf('MACHINE CHECKS: %s%s\n', pf(allPass && unchanged), ternary(short, '  (short trial: energy printed only, nothing saved)', ''));
    if ~short
        d = dir(fullfile(outDir, '*.mat'));
        for k = 1:numel(d), fprintf('%s  %s\n', file_md5(fullfile(outDir, d(k).name)), d(k).name); end
    end
    if nargout, R = summary; end
end

% =====================================================================================
function [L, seconds] = simulate(mdl, S, log_step, stop_time)
    in = Simulink.SimulationInput(mdl);
    in = in.setVariable('settings', S);
    in = in.setVariable('log_step', log_step);
    in = in.setVariable('stop_time', stop_time);
    t0 = tic; out = sim(in); seconds = toc(t0);
    if ~isempty(out.ErrorMessage), error('run:simulation', '%s', out.ErrorMessage); end
    c = column_names(); f = fieldnames(c); n = round(stop_time/log_step) + 1;
    L = struct('t', (0:n-1)'*log_step);
    for k = 1:numel(f)
        v = out.get(f{k}); x = squeeze(v.Data); if size(x,1) ~= n, x = x.'; end
        assert(isequal(size(x), [n numel(c.(f{k}))]), 'run:log', '%s has size %s', f{k}, mat2str(size(x)));
        assert(max(abs(v.Time(:) - L.t)) < 1e-9, 'run:log', '%s is not on the 300 Hz grid', f{k});
        L.(f{k}) = x;
    end
end

function c = column_names()
% Columns of each logged group, SI units, radians. The first row is t = 0.
    c = struct();
    c.handle_motion = {'q3','q3_rate','q3_acceleration','d4','d4_rate','d4_acceleration'};
    c.hoist_drive   = {'travel','speed','acceleration','commanded_force','force_after_losses'};
    c.crowd_drive   = {'travel','speed','acceleration','commanded_force','force_after_losses'};
    c.rope          = {'drum_travel','drum_speed','pull_on_bail_along_handle','pull_on_bail_normal_to_handle'};
    c.rack_force    = {'force_on_handle_along_handle'};
    c.load          = {'Fx','Fy','moment_about_bail','contact_ahead_of_bail','contact_above_bail'};
    c.references    = {'hoist_travel','hoist_speed','crowd_travel','crowd_speed'};
end

function G = check_plant(L, S, LIMIT)
% Machine checks of the plan (section 7, points 2 and 3), every sample from t = 0. Stuck rock is in S.dipper_mass.
    q = L.handle_motion(:,1); qd = L.handle_motion(:,2);
    d = L.handle_motion(:,4); dd = L.handle_motion(:,5);
    [lt, th, ex, ey] = rope_geometry(q, d, S);
    pull = L.rope(:,3:4); T = hypot(pull(:,1), pull(:,2));
    G = struct();

    % rope: drum travel against the hand formula, pull direction against e
    hand = S.sheave_radius*th - lt - S.hoist_travel_at_start;
    G.drum_travel_error_m = max(abs(L.rope(:,1) - hand));
    eu = ex.*cos(q) + ey.*sin(q); en = -ex.*sin(q) + ey.*cos(q);
    G.pull_direction_error_deg = max(abs(atan2(pull(:,1).*en - pull(:,2).*eu, pull(:,1).*eu + pull(:,2).*en)))*180/pi;
    G.rope_path = G.drum_travel_error_m <= LIMIT.drum_travel_m && G.pull_direction_error_deg <= LIMIT.pull_direction_deg;
    fprintf('   rope       drum travel error %.2e m, pull direction error %.2e deg -> %s\n', ...
        G.drum_travel_error_m, G.pull_direction_error_deg, pf(G.rope_path));

    % rack
    hand = (d - S.pinion_radius*q) - (S.d4_mid - S.pinion_radius*S.q3_mid);
    G.crowd_travel_error_m = max(abs(L.crowd_drive(:,1) - hand));
    G.rack_path = G.crowd_travel_error_m <= LIMIT.crowd_travel_m;
    fprintf('   rack       crowd travel error %.2e m -> %s\n', G.crowd_travel_error_m, pf(G.rack_path));

    % load of the run as generalised force about the shaft and along the handle
    Fx = L.load(:,1); Fy = L.load(:,2);
    along = Fx.*cos(q) + Fy.*sin(q); perp = -Fx.*sin(q) + Fy.*cos(q);
    s = d + S.bail_along;
    Q3 = s.*perp - S.bail_height*along + L.load(:,3); Q4 = along;

    % energy: put in = stored + lost
    vh = L.hoist_drive(:,2); vc = L.crowd_drive(:,2); Fh = L.hoist_drive(:,4); Fm = L.crowd_drive(:,4);
    M = S.dipper_mass; h = S.mass_height; r = d + S.mass_along; x = L.hoist_drive(:,1) - L.rope(:,1);
    stored = 0.5*(S.dipper_inertia + M*(r.^2 + h^2)).*qd.^2 - M*h*qd.*dd + 0.5*M*dd.^2 ...
        + M*S.gravity*(r.*sin(q) + h*cos(q)) + 0.5*S.hoist_drive_mass*vh.^2 + 0.5*S.crowd_drive_mass*vc.^2 ...
        + S.rope_force_at_start*x + 0.5*S.rope_stiffness*x.^2;
    v0 = S.friction_speed;
    lost = S.hoist_loss*abs(Fh).*tanh(vh/v0).*vh + S.crowd_loss*abs(Fm).*tanh(vc/v0).*vc ...
        + S.saddle_damping*qd.^2 + S.saddle_friction*tanh(qd/v0).*qd + S.crowd_damping*dd.^2 ...
        + S.crowd_friction*tanh(dd/v0).*dd + S.rope_damping*(vh - L.rope(:,2)).^2;
    power = Fh.*vh + Fm.*vc + Q3.*qd + Q4.*dd - lost;
    G.energy_error = max(abs(stored - stored(1) - cumtrapz(L.t, power)))/(max(stored) - min(stored));
    G.energy = G.energy_error <= LIMIT.energy_relative;
    fprintf('   energy     largest error %.2e of the swing of stored energy -> %s\n', G.energy_error, pf(G.energy));

    % the rope pulls and the handle stays inside its travel
    G.rope_force_kN = [min(pull(:,1).*eu + pull(:,2).*en) max(T)]/1e3; G.bail_station_m = [min(s) max(s)];
    G.pull_and_range = G.rope_force_kN(1) > 0 && min(s) >= LIMIT.s_min && max(s) <= LIMIT.s_max;
    fprintf('   range      rope force %.1f to %.1f kN, bail station %.4f to %.4f m -> %s\n', ...
        G.rope_force_kN, G.bail_station_m, pf(G.pull_and_range));

    % logged force and contact point against the locked table, written out again here in another way (Hermite form)
    u = min(max(L.t/10, 0), 1); a = u.^3.*(10 - 15*u + 6*u.^2);
    cx = 0*L.t; cy = cx; px = cx; py = cx;
    if S.load_kind == 3
        n = size(S.load_table, 1); x = (0:n)'*48/n; f = S.load_table([1:n 1], :); h = 48/n;
        slope = (S.load_table([2:n 1], :) - S.load_table([n 1:n-1], :))/(2*h); slope = slope([1:n 1], :);
        tt = L.t - 48*floor(L.t/48); i = min(max(floor(tt/h + 1e-9), 0), n - 1) + 1; v = (tt - x(i))/h;
        H = [(1 + 2*v).*(1 - v).^2, v.*(1 - v).^2*h, v.^2.*(3 - 2*v), v.^2.*(v - 1)*h];
        cx = a.*sum(H.*[f(i,1) slope(i,1) f(i+1,1) slope(i+1,1)], 2);
        cy = a.*sum(H.*[f(i,2) slope(i,2) f(i+1,2) slope(i+1,2)], 2);
        px = px + 2.318; py = py - 0.550 - 0.639;
    end
    G.load_error_N = max(abs([Fx - cx; Fy - cy])); G.point_error_m = max(max(abs(L.load(:,4:5) - [px py])));
    m = px.*perp - py.*along;
    G.moment_error_Nm = max(abs(L.load(:,3) - m));
    G.load = G.load_error_N <= LIMIT.force_N && G.point_error_m <= LIMIT.point_m && G.moment_error_Nm <= LIMIT.force_N;
    fprintf('   load       force error %.2e N, contact point error %.2e m, moment error %.2e N m -> %s\n', ...
        G.load_error_N, G.point_error_m, G.moment_error_Nm, pf(G.load));
end

function ok = check_values_in_model(mdl, name, machine, print)
% Reads the expression in each block, evaluates it with the settings of the run and compares it with the numbers
% of the plan, typed here again. The rock enters by the parallel-axis rule with the reduced mass.
    settings = condition_case_settings(name);
    is = @(word) ~isempty(strfind(name, word)); hb = 0.639; %#ok<STREMP>
    Mh = 57345; Mc = 302396; lh = 0.07 + 0.06*is('hoist'); lc = 0.08 + 0.08*is('crowd');
    saddle = 340 + 40000*is('saddle'); slide = 480 + 10000*is('slide');
    rock = 2000*is('rock'); share = rock/(54300 + rock);
    mass = 54300 + rock; centre = [0, 0.304 + share*(0.639 - 0.304), -1.32 + share*(1.5 + 1.32)];
    inertia = 287900 + share*54300*((1.5 + 1.32)^2 + (0.639 - 0.304)^2);
    kind = 1 + is('second') + 2*(is('digging') || is('twin')); digs = kind == 3;
    q0 = [-20 -17 -22]; q0 = q0(kind); d0 = [7.75 7.85 7.65]; d0 = d0(kind);
    half = [20 15 17; 0.75 0.65 0.6; 1 3 2; 3 2 5]; half = half(:,kind);
    m = [mdl '/Shovel mechanics/']; body = [m 'Handle and dipper/']; rope = [m 'Hoist rope/']; rack = [m 'Crowd rack/'];
    T = {'gravity [m/s^2]',              [m 'Gravity'], 'GravityVector', [0 -9.80665 0], 1e-9, 'GravityVectorUnits','m/s^2'
         'handle and dipper mass [kg]',  [body 'Rigid body'], 'Mass', mass, 1e-9, 'MassUnits','kg'
         'centre of mass [m]',           [body 'Rigid body'], 'CenterOfMass', centre, 1e-9, 'CenterOfMassUnits','m'
         'inertia [kg m^2]',             [body 'Rigid body'], 'MomentsOfInertia', inertia*[1 1 1], 1e-9, 'MomentsOfInertiaUnits','kg*m^2'
         'saddle damping [N m s/rad]',   [body 'Saddle'], 'DampingCoefficient', 3800, 1e-9, 'DampingCoefficientUnits','N*m/(rad/s)'
         'crowd damping [N s/m]',        [body 'Crowd slide'], 'DampingCoefficient', 1473, 1e-9, 'DampingCoefficientUnits','N/(m/s)'
         'saddle friction [N m]',        [body 'Saddle friction/Size'], 'Gain', -saddle, 1e-9, '',''
         'crowd friction [N]',           [body 'Crowd friction/Size'], 'Gain', -slide, 1e-9, '',''
         'saddle friction speed scale',  [body 'Saddle friction/Speed scale'], 'Gain', 1000, 1e-9, '',''
         'crowd friction speed scale',   [body 'Crowd friction/Speed scale'], 'Gain', 1000, 1e-9, '',''
         'sheave centre [m]',            [rope 'Boom point'], 'TranslationCartesianOffset', 9.21*[1 1 0]/sqrt(2), 1e-9, 'TranslationCartesianOffsetUnits','m'
         'sheave radius [m]',            [rope 'Rope on the sheave'], 'PitchRadius', 1.085, 1e-9, 'PitchRadiusUnits','m'
         'pinion radius [m]',            [rack 'Rack and pinion'], 'PinionRadius', 0.340, 1e-9, 'PinionRadiusUnits','m'
         'rack line above the shaft [m]',[rack 'Rack line'], 'TranslationCartesianOffset', [0 0.340 0.340*(180+q0)*pi/180-d0], 1e-9, 'TranslationCartesianOffsetUnits','m'
         'bail [m]',                     [body 'Bail position'], 'TranslationCartesianOffset', [0 hb 1.5], 1e-9, 'TranslationCartesianOffsetUnits','m'
         'hoist drive inertia [kg m^2]', [rope 'Hoist drive inertia'], 'MomentsOfInertia', Mh*0.985^2*[1 1 1], 1e-5, 'MomentsOfInertiaUnits','kg*m^2'
         'crowd drive inertia [kg m^2]', [rack 'Pinion and crowd drive inertia'], 'MomentsOfInertia', Mc*0.340^2*[1 1 1], 1e-5, 'MomentsOfInertiaUnits','kg*m^2'
         'hoist losses',                 [mdl '/Hoist drive/Loss share'], 'Gain', lh, 1e-9, '',''
         'crowd losses',                 [mdl '/Crowd drive/Loss share'], 'Gain', lc, 1e-9, '',''
         'drum radius on the cable [m]', [rope 'Rope on the drum'], 'PitchRadius', 0.985, 1e-9, 'PitchRadiusUnits','m'
         'force to drum torque [m]',     [rope 'Drum radius'], 'Gain', 0.985, 1e-9, '',''
         'force to pinion torque [m]',   [rack 'Minus pinion radius'], 'Gain', -0.340, 1e-9, '',''
         'start angle [rad]',            [body 'Saddle'], 'PositionTargetValue', q0*pi/180, 1e-9, 'PositionTargetValueUnits','rad'
         'start crowd position [m]',     [body 'Crowd slide'], 'PositionTargetValue', d0, 1e-9, 'PositionTargetValueUnits','m'};
    % rope stiffness: EA over the free rope at the start plus the rope along the boom
    lt = rope_geometry(q0*pi/180, d0, settings);
    T(end+1,:) = {'rope stiffness on the drum [N m/rad]', [rope 'Rope stretch'], 'SpringStiffness', 2.710e8/(lt + 14.5)*0.985^2, 1e-9, 'SpringStiffnessUnits','N*m/rad'};
    rows = [4800 2400]; big = max(sqrt(sum(settings.load_table.^2, 2)));
    ok = max(abs([settings.q3_half*180/pi; settings.d4_half; settings.q3_harmonic; settings.d4_harmonic] - half)) < 1e-12 && ...
        settings.load_kind == 3*digs && size(settings.load_table, 1) == rows(1 + is('twin')) && abs(big - 400e3) < 1 + 100e3*is('twin') && ...
        settings.ramp_time == 10 && abs(settings.base_speed - 2*pi/48) < 1e-15;
    if print || ~ok, fprintf('   values %s motion and load table, largest load %.1f kN -> %s\n', name, big/1e3, pf(ok)); end
    for k = 1:size(T,1)
        v = eval(get_param(T{k,2}, T{k,3}));
        good = isequal(size(v), size(T{k,4})) && all(abs(v - T{k,4}) <= T{k,5}*max(1, abs(T{k,4})));
        if ~isempty(T{k,6}), good = good && strcmp(get_param(T{k,2}, T{k,6}), T{k,7}); end
        ok = ok && good;
        if print || ~good, fprintf('   values %s %-38s %-32s -> %s\n', name, T{k,1}, mat2str(v,8), pf(good)); end
    end
    % contact point of the tooth tip, seen by the load function
    [~,~,~,ahead,above] = load_from_table(0, 0, settings);
    tip = digs;
    good = abs(ahead - tip*2.318) < 1e-12 && abs(above - tip*(-0.550 - hb)) < 1e-12;
    % the two function blocks hold the committed text; solver settings; empty model workspace
    a = get_param([mdl '/Drive references'], 'MATLABFunctionConfiguration'); b = get_param([mdl '/Load at contact point'], 'MATLABFunctionConfiguration');
    good = good && same_text(a.FunctionScript, [fileread(fullfile(machine,'drive_references.m')) newline fileread(fullfile(machine,'rope_geometry.m'))]) ...
        && same_text(b.FunctionScript, fileread(fullfile(machine,'load_at_contact_point.m')));
    good = good && strcmp(get_param(mdl,'Solver'),'ode15s') && str2double(get_param(mdl,'RelTol')) == 1e-8 && ...
        str2double(get_param(mdl,'AbsTol')) == 1e-9 && str2double(get_param(mdl,'MaxStep')) == 1e-3;
    w = get_param(mdl,'ModelWorkspace'); good = good && isempty(w.whos);
    if print || ~good, fprintf('   values %s tooth tip, function text, solver, empty model workspace -> %s\n', name, pf(good)); end
    ok = ok && good;
end

function same = same_text(a, b)
    f = @(s) strtrim(regexprep(strrep(char(s), char(13), ''), '[ \t]+\n', '\n')); same = strcmp(f(a), f(b));
end
function h = file_md5(f)
    fid = fopen(f,'r'); assert(fid > 0, 'Cannot open %s', f); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)', 1, []));
end
function s = pf(b), s = ternary(b, 'PASS', 'FAIL'); end
function s = ternary(c, a, b), if c, s = a; else, s = b; end, end
