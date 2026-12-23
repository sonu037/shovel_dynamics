function R = run_rope_rack_shovel_experiment(varargin)
%RUN_ROPE_RACK_SHOVEL_EXPERIMENT  Run the rope- and rack-driven shovel model and check the plant.
%
%   Spec: M2/experiments/09_rope_rack_plant/rev1/SPEC.md. Runs in section 5, gates in section 8. The limits
%   below are copied from the spec and must not be edited after results have been seen.
%   This script simulates, checks the plant (A0, A1, G0 to G6) and saves the signals. The comparison with the
%   Python prediction (G7) and all load estimates (P1 to P6) are made afterwards by
%   rev1/compare_simscape_with_python.py from the saved signals.
%
%   USAGE (MATLAB Online, from an empty temporary folder):
%     run_rope_rack_shovel_experiment('BuildCheck', true)   % 12 s of A5, B5 and Z; G0 to G3, G5, G6; saves nothing
%     run_rope_rack_shovel_experiment('SmokeTest',  true)   % 2 s of A5 and B5; saves nothing
%     run_rope_rack_shovel_experiment                       % the 13 runs, 72 s each; saves rev1/results/
%   The full run needs a clean repository and the file rev1/locked_files_md5.txt.

    p = inputParser;
    addParameter(p, 'BuildCheck', false, @islogical);
    addParameter(p, 'SmokeTest',  false, @islogical);
    parse(p, varargin{:});
    short = p.Results.BuildCheck || p.Results.SmokeTest;

    here = fileparts(mfilename('fullpath'));
    root = fileparts(fileparts(fileparts(here)));
    mdl  = 'rope_rack_shovel';
    file = fullfile(root, 'M2', 'model', [mdl '.slx']);
    rev  = fullfile(root, 'M2', 'experiments', '09_rope_rack_plant', 'rev1');
    outDir = fullfile(rev, 'results');
    addpath(here);
    LIMIT = struct('drum_travel_m',1e-4, 'pull_direction_deg',1e-3, 'crowd_travel_m',1e-5, 'M1_relative',1e-5, ...
        'energy_relative',1e-4, 's_min',5.89, 's_max',10.79, 'force_N',0.1, 'point_m',1e-5);
    log_step = 1/300;
    if p.Results.SmokeTest,      names = {'A5','B5'};      stop_time = 2;
    elseif p.Results.BuildCheck, names = {'A5','B5','Z'};  stop_time = 12;
    else,                        names = rope_rack_case_settings(); stop_time = 72; end

    % ---- A0: clean repository, before anything is written
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root)); commit = strtrim(commit);
    [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
    clean = s1 == 0 && s2 == 0 && isempty(strtrim(st));
    if ~short
        if ~clean, error('run:dirty', 'The repository is not clean; the full run needs the lock commit.\n%s', st); end
        if isfolder(outDir), error('run:exists', '%s exists. There is one run only.', outDir); end
        mkdir(outDir); diary(fullfile(outDir, 'run_log.txt')); stopDiary = onCleanup(@() diary('off')); %#ok<NASGU>
    end
    stamp = char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss'));
    fprintf('Rope- and rack-driven shovel. %s UTC, MATLAB %s\nCommit %s, clean %d, build check %d, smoke test %d\n', ...
        stamp, version, commit, clean, p.Results.BuildCheck, p.Results.SmokeTest);

    % ---- A1: every locked file is the committed one
    lock = fullfile(rev, 'locked_files_md5.txt'); A1 = false; listed = {};
    if isfile(lock)
        listed = regexp(fileread(lock), '([0-9a-f]{32})  (\S+)', 'tokens'); A1 = ~isempty(listed);
        for k = 1:numel(listed)
            ok = strcmp(file_md5(fullfile(root, listed{k}{2})), listed{k}{1}); A1 = A1 && ok;
            fprintf('A1 %s  %s  %s\n', listed{k}{1}, listed{k}{2}, pf(ok));
        end
    end
    fprintf('A1 locked files: %d listed -> %s\n', numel(listed), pf(A1));
    if ~A1 && ~p.Results.BuildCheck, error('run:lock', 'The locked files do not match or are not listed.'); end

    % ---- G0: the values the model will use, block by block
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(file); closeModel = onCleanup(@() close_system(mdl, 0)); %#ok<NASGU>
    G0 = true;
    for k = 1:numel(names), G0 = check_values_in_model(mdl, names{k}, here, k == 1) && G0; end
    fprintf('G0 values in the model equal the specification, %d runs -> %s\n', numel(names), pf(G0));
    if ~G0, error('run:values', 'The model does not hold the values of the specification.'); end

    % ---- runs
    allPass = G0; summary = struct();
    for k = 1:numel(names)
        [S, info] = rope_rack_case_settings(names{k});
        fprintf('\n=== Run %s: %s; %s; %s ===\n', names{k}, info.layer, info.motion, info.load);
        [L, seconds] = simulate(mdl, S, log_step, stop_time);
        fprintf('   simulated %g s in %.0f s\n', stop_time, seconds);
        G = check_plant(L, S, LIMIT, names{k});
        need = [G.rope_path G.rack_path G.M1_equations G.pull_and_range G.load];
        if ~short, need(end+1) = G.energy; end %#ok<AGROW>
        allPass = allPass && all(need); summary.(names{k}) = G;
        if ~short
            run = struct('name',names{k}, 'info',info, 'settings',S, 'commit',commit, 'time_utc',stamp, ...
                'matlab',version, 'stop_time',stop_time, 'log_step',log_step, 'columns',column_names(), 'signals',L, 'gates',G); %#ok<NASGU>
            f = fullfile(outDir, sprintf('run_%s_%s.mat', names{k}, regexprep(info.load, '\W+', '_')));
            save(f, '-struct', 'run', '-v7');
            fprintf('   saved %s\n', f);
        end
    end
    fprintf('\nPLANT GATES: %s%s\n', pf(allPass), ternary(short, '  (short run: energy printed only, nothing saved)', ''));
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

function G = check_plant(L, S, LIMIT, name)
% Gates G1 to G6 of the specification, every sample from t = 0.
    q = L.handle_motion(:,1); qd = L.handle_motion(:,2); qdd = L.handle_motion(:,3);
    d = L.handle_motion(:,4); dd = L.handle_motion(:,5); ddd = L.handle_motion(:,6);
    [lt, th, ex, ey, Jq, Jd] = rope_geometry(q, d, S);
    pull = L.rope(:,3:4); T = hypot(pull(:,1), pull(:,2)); Fr = L.rack_force;
    G = struct();

    % G1 rope: drum travel against the hand formula, pull direction against e
    hand = S.sheave_radius*th - lt - S.hoist_travel_at_start;
    G.drum_travel_error_m = max(abs(L.rope(:,1) - hand));
    eu = ex.*cos(q) + ey.*sin(q); en = -ex.*sin(q) + ey.*cos(q);
    G.pull_direction_error_deg = max(abs(atan2(pull(:,1).*en - pull(:,2).*eu, pull(:,1).*eu + pull(:,2).*en)))*180/pi;
    G.rope_path = G.drum_travel_error_m <= LIMIT.drum_travel_m && G.pull_direction_error_deg <= LIMIT.pull_direction_deg;
    fprintf('   G1 rope    drum travel error %.2e m, pull direction error %.2e deg -> %s\n', ...
        G.drum_travel_error_m, G.pull_direction_error_deg, pf(G.rope_path));

    % G2 rack
    hand = (d - S.pinion_radius*q) - (S.d4_mid - S.pinion_radius*S.q3_mid);
    G.crowd_travel_error_m = max(abs(L.crowd_drive(:,1) - hand));
    G.rack_path = G.crowd_travel_error_m <= LIMIT.crowd_travel_m;
    fprintf('   G2 rack    crowd travel error %.2e m -> %s\n', G.crowd_travel_error_m, pf(G.rack_path));

    % load of the run as generalised force about the shaft and along the handle
    Fx = L.load(:,1); Fy = L.load(:,2);
    along = Fx.*cos(q) + Fy.*sin(q); perp = -Fx.*sin(q) + Fy.*cos(q);
    s = d + S.bail_along;
    Q3 = s.*perp - S.bail_height*along + L.load(:,3); Q4 = along;

    % G3 bridge: with no offsets the M1 equations must give the rope, rack and load forces (run Z)
    G.M1_equations = true; G.M1_error = [NaN NaN];
    if strcmp(name, 'Z')
        P = struct('Md',S.dipper_mass, 'c',S.mass_along, 'Izz',S.dipper_inertia, 'fv3',S.saddle_damping, ...
            'fc3',S.saddle_friction, 'fv4',S.crowd_damping, 'fc4',S.crowd_friction, 'g',S.gravity, 'eps_c',S.friction_speed);
        [t3, f4] = local_model(P, q, qd, qdd, d, dd, ddd);
        G.M1_error = [max(abs(t3 - (Jq.*T - S.pinion_radius*Fr) - Q3))/max(abs(t3)), ...
                      max(abs(f4 - (Jd.*T + Fr) - Q4))/max(abs(f4))];
        G.M1_equations = all(G.M1_error <= LIMIT.M1_relative);
        fprintf('   G3 bridge  M1 equations: %.2e of the peak saddle torque, %.2e of the peak crowd force -> %s\n', ...
            G.M1_error, pf(G.M1_equations));
    end

    % G4 energy: put in = stored + lost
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
    fprintf('   G4 energy  largest error %.2e of the swing of stored energy -> %s\n', G.energy_error, pf(G.energy));

    % G5 the rope pulls and the handle stays inside its travel
    G.rope_force_kN = [min(pull(:,1).*eu + pull(:,2).*en) max(T)]/1e3; G.bail_station_m = [min(s) max(s)];
    G.pull_and_range = G.rope_force_kN(1) > 0 && min(s) >= LIMIT.s_min && max(s) <= LIMIT.s_max;
    fprintf('   G5 range   rope force %.1f to %.1f kN, bail station %.4f to %.4f m -> %s\n', ...
        G.rope_force_kN, G.bail_station_m, pf(G.pull_and_range));

    % G6 logged load and contact point against the commanded ones, written out again here
    u = min(max(L.t/10, 0), 1); a = u.^3.*(10 - 15*u + 6*u.^2); w = 2*pi/48;
    cx = 0*L.t; cy = cx; px = cx; py = cx;
    if any(strcmp(name, {'A2','B2'})), cy = -a*8420*9.80665; end
    if any(strcmp(name, {'A4','A5','A6','B4','B5','B6','Z'})), cx = 100e3*a.*cos(7*w*L.t); cy = 100e3*a.*sin(5*w*L.t); end
    if any(name(end) == '56'), px = px + 2.318; py = py - 0.550 - 0.639; end
    if name(end) == '6', px = px - (1 - cos(2*pi*L.t/12))/2; end
    G.load_error_N = max(abs([Fx - cx; Fy - cy])); G.point_error_m = max(max(abs(L.load(:,4:5) - [px py])));
    m = px.*perp - py.*along;
    G.moment_error_Nm = max(abs(L.load(:,3) - m));
    G.load = G.load_error_N <= LIMIT.force_N && G.point_error_m <= LIMIT.point_m && G.moment_error_Nm <= LIMIT.force_N;
    fprintf('   G6 load    force error %.2e N, contact point error %.2e m, moment error %.2e N m -> %s\n', ...
        G.load_error_N, G.point_error_m, G.moment_error_Nm, pf(G.load));
end

function [t3, f4] = local_model(P, q,qd,qdd,d,dd,ddd)
% Copy of run_MS02P08B_simscape.m local_model: M1 2-DOF inverse dynamics, r = d4 + c.
    r  = d + P.c;
    t3 = (P.Izz + P.Md*r.^2).*qdd + 2*P.Md*r.*dd.*qd + P.Md*P.g*r.*cos(q) ...
         + P.fv3*qd + P.fc3*tanh(qd/P.eps_c);
    f4 = P.Md*ddd - P.Md*r.*qd.^2 + P.Md*P.g*sin(q) + P.fv4*dd + P.fc4*tanh(dd/P.eps_c);
end

function ok = check_values_in_model(mdl, name, here, print)
% Reads the expression in each block, evaluates it with the settings of the run and compares it with the
% numbers of SPEC section 6, typed here again.
    settings = rope_rack_case_settings(name);
    B = name(1) == 'B'; Z = name(1) == 'Z';
    Mh = 1000; Mc = 1000; lh = 0; lc = 0; hb = 0.639; hM = 0.304;
    if B, Mh = 57345; Mc = 302396; lh = 0.07; lc = 0.08; end
    if Z, hb = 0; hM = 0; end
    m = [mdl '/Shovel mechanics/']; body = [m 'Handle and dipper/']; rope = [m 'Hoist rope/']; rack = [m 'Crowd rack/'];
    T = {'gravity [m/s^2]',              [m 'Gravity'], 'GravityVector', [0 -9.80665 0], 1e-9, 'GravityVectorUnits','m/s^2'
         'handle and dipper mass [kg]',  [body 'Rigid body'], 'Mass', 54300, 1e-9, 'MassUnits','kg'
         'centre of mass [m]',           [body 'Rigid body'], 'CenterOfMass', [0 hM -1.32], 1e-9, 'CenterOfMassUnits','m'
         'inertia [kg m^2]',             [body 'Rigid body'], 'MomentsOfInertia', 287900*[1 1 1], 1e-9, 'MomentsOfInertiaUnits','kg*m^2'
         'saddle damping [N m s/rad]',   [body 'Saddle'], 'DampingCoefficient', 3800, 1e-9, 'DampingCoefficientUnits','N*m/(rad/s)'
         'crowd damping [N s/m]',        [body 'Crowd slide'], 'DampingCoefficient', 1473, 1e-9, 'DampingCoefficientUnits','N/(m/s)'
         'saddle friction [N m]',        [body 'Saddle friction/Size'], 'Gain', -340, 1e-9, '',''
         'crowd friction [N]',           [body 'Crowd friction/Size'], 'Gain', -480, 1e-9, '',''
         'saddle friction speed scale',  [body 'Saddle friction/Speed scale'], 'Gain', 1000, 1e-9, '',''
         'crowd friction speed scale',   [body 'Crowd friction/Speed scale'], 'Gain', 1000, 1e-9, '',''
         'sheave centre [m]',            [rope 'Boom point'], 'TranslationCartesianOffset', 9.21*[1 1 0]/sqrt(2), 1e-9, 'TranslationCartesianOffsetUnits','m'
         'sheave radius [m]',            [rope 'Rope on the sheave'], 'PitchRadius', 1.085, 1e-9, 'PitchRadiusUnits','m'
         'pinion radius [m]',            [rack 'Rack and pinion'], 'PinionRadius', 0.340, 1e-9, 'PinionRadiusUnits','m'
         'rack line above the shaft [m]',[rack 'Rack line'], 'TranslationCartesianOffset', [0 0.340 0.340*160*pi/180-7.75], 1e-9, 'TranslationCartesianOffsetUnits','m'
         'bail [m]',                     [body 'Bail position'], 'TranslationCartesianOffset', [0 hb 1.5], 1e-9, 'TranslationCartesianOffsetUnits','m'
         'hoist drive inertia [kg m^2]', [rope 'Hoist drive inertia'], 'MomentsOfInertia', Mh*0.985^2*[1 1 1], 1e-5, 'MomentsOfInertiaUnits','kg*m^2'
         'crowd drive inertia [kg m^2]', [rack 'Pinion and crowd drive inertia'], 'MomentsOfInertia', Mc*0.340^2*[1 1 1], 1e-5, 'MomentsOfInertiaUnits','kg*m^2'
         'hoist losses',                 [mdl '/Hoist drive/Loss share'], 'Gain', lh, 1e-9, '',''
         'crowd losses',                 [mdl '/Crowd drive/Loss share'], 'Gain', lc, 1e-9, '',''
         'drum radius on the cable [m]', [rope 'Rope on the drum'], 'PitchRadius', 0.985, 1e-9, 'PitchRadiusUnits','m'
         'force to drum torque [m]',     [rope 'Drum radius'], 'Gain', 0.985, 1e-9, '',''
         'force to pinion torque [m]',   [rack 'Minus pinion radius'], 'Gain', -0.340, 1e-9, '',''
         'start angle [rad]',            [body 'Saddle'], 'PositionTargetValue', -20*pi/180, 1e-9, 'PositionTargetValueUnits','rad'
         'start crowd position [m]',     [body 'Crowd slide'], 'PositionTargetValue', 7.75, 1e-9, 'PositionTargetValueUnits','m'};
    % rope stiffness: EA over the free rope at the start plus the rope along the boom
    lt = rope_geometry(-20*pi/180, 7.75, settings);
    T(end+1,:) = {'rope stiffness on the drum [N m/rad]', [rope 'Rope stretch'], 'SpringStiffness', 2.710e8/(lt + 14.5)*0.985^2, 1e-9, 'SpringStiffnessUnits','N*m/rad'};
    ok = true;
    for k = 1:size(T,1)
        v = eval(get_param(T{k,2}, T{k,3}));
        good = isequal(size(v), size(T{k,4})) && all(abs(v - T{k,4}) <= T{k,5}*max(1, abs(T{k,4})));
        if ~isempty(T{k,6}), good = good && strcmp(get_param(T{k,2}, T{k,6}), T{k,7}); end
        ok = ok && good;
        if print || ~good, fprintf('   G0 %s %-38s %-32s -> %s\n', name, T{k,1}, mat2str(v,8), pf(good)); end
    end
    % contact point of the tooth tip, seen by the load function
    [~,~,~,ahead,above] = load_at_contact_point(0, 0, settings);
    tip = any(name(end) == '56');
    good = abs(ahead - tip*2.318) < 1e-12 && abs(above - tip*(-0.550 - hb)) < 1e-12;
    % the two function blocks hold the committed text; solver settings; empty model workspace
    a = get_param([mdl '/Drive references'], 'MATLABFunctionConfiguration'); b = get_param([mdl '/Load at contact point'], 'MATLABFunctionConfiguration');
    good = good && same_text(a.FunctionScript, [fileread(fullfile(here,'drive_references.m')) newline fileread(fullfile(here,'rope_geometry.m'))]) ...
        && same_text(b.FunctionScript, fileread(fullfile(here,'load_at_contact_point.m')));
    good = good && strcmp(get_param(mdl,'Solver'),'ode15s') && str2double(get_param(mdl,'RelTol')) == 1e-8 && ...
        str2double(get_param(mdl,'AbsTol')) == 1e-9 && str2double(get_param(mdl,'MaxStep')) == 1e-3;
    w = get_param(mdl,'ModelWorkspace'); good = good && isempty(w.whos);
    if print || ~good, fprintf('   G0 %s tooth tip, function text, solver, empty model workspace -> %s\n', name, pf(good)); end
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
