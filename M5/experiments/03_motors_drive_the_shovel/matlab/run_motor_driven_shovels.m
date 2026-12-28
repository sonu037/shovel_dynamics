function run_motor_driven_shovels(varargin)
%RUN_MOTOR_DRIVEN_SHOVELS  Runs the 59 shovels of the plan in Simscape, driven by their motors, and checks the machine. Reads no digging force.
%
%   Plan: M5/experiments/03_motors_drive_the_shovel/test_plan.md. Rule in section 5, checks in section 7. The model M2/model/rope_rack_shovel.slx is the
%   audited one. In memory only, three things are replaced: the content of the two drive blocks (now speed control, torque limit and motor), the load (now the
%   ground that pushes against the motion of the tooth) and the wanted motion (now with the push of the crowd). The file on disk is never saved, and its MD5 is
%   checked before and after. The machine limits are those of the audited experiments.
%   The error of the digging force is worked out afterwards by compare_matlab_with_python.py from the saved signals.
%   Written from the audited script M4/experiments/sensor_and_filter_choice/matlab/run_random_shovels.m.
%
%   USAGE (from an empty folder outside the repository, one for each MATLAB that works at the same time):
%     run_motor_driven_shovels('ShortTrial', true)                       14 s of two shovels; saves nothing
%     run_motor_driven_shovels('Folder', 'D:\runs', 'Shovels', 1:59)     74 s each, plain drives; saves shovel_001_plain.mat and so on
%     run_motor_driven_shovels('Folder', 'D:\runs', 'Shovels', 1:10, 'CorrectsForHeat', true)     drives that correct for heat; shovel_001_corrected.mat
%     run_motor_driven_shovels('Folder', 'D:\runs', 'Collect', true)     puts 60 values per second of all runs into one file
%   A shovel that is already saved is left out, so a run that was interrupted can be started again without any change.
%   Needs a clean repository and locked_files_md5.txt.

    p = inputParser;
    addParameter(p, 'ShortTrial', false, @islogical);
    addParameter(p, 'Shovels', 1:59, @isnumeric);
    addParameter(p, 'Folder', '', @ischar);
    addParameter(p, 'Collect', false, @islogical);
    addParameter(p, 'CorrectsForHeat', false, @islogical);
    addParameter(p, 'BeforeTheLock', '', @ischar);             % a file with trial shovels: one trial before the lock, never used for the result
    parse(p, varargin{:});
    short = p.Results.ShortTrial; outDir = p.Results.Folder; list = p.Results.Shovels(:)';
    kinds = {'plain','corrected'}; kind = 1 + p.Results.CorrectsForHeat; trial = p.Results.BeforeTheLock;

    here = fileparts(mfilename('fullpath'));
    test = fileparts(here);
    root = fileparts(fileparts(fileparts(test)));
    machine = fullfile(root, 'M2', 'scripts', 'rope_rack_shovel');
    mdl  = 'rope_rack_shovel';
    file = fullfile(root, 'M2', 'model', [mdl '.slx']);
    addpath(here, machine, fullfile(root, 'M4', 'experiments', 'sensor_and_filter_choice', 'matlab'));
    LIMIT = struct('drum_travel_m',1e-4, 'pull_direction_deg',1e-3, 'crowd_travel_m',1e-5, ...
        'energy_relative',1e-4, 's_min',5.89, 's_max',10.79, 'force_N',0.1, 'point_m',1e-5);
    log_step = 1/300;
    if ~short, assert(isfolder(outDir), 'run:folder', 'The folder for the results does not exist: %s', outDir); end

    % ---- clean repository
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root)); commit = strtrim(commit);
    [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
    clean = s1 == 0 && s2 == 0 && isempty(strtrim(st));
    if ~clean && isempty(trial), error('run:dirty', 'The repository is not clean; the run needs the lock commit.\n%s', st); end
    stamp = char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss'));
    fprintf('Motor-driven shovels in Simscape. %s UTC, MATLAB %s\nCommit %s, clean %d, short trial %d\n', stamp, version, commit, clean, short);

    % ---- every locked file is the committed one
    lock = fullfile(test, 'locked_files_md5.txt'); same = false; listed = {};
    if isfile(lock)
        listed = regexp(fileread(lock), '([0-9a-f]{32})  (\S+)', 'tokens'); same = ~isempty(listed);
        for k = 1:numel(listed)
            ok = strcmp(file_md5(fullfile(root, listed{k}{2})), listed{k}{1}); same = same && ok;
            if ~ok, fprintf('CHANGED  %s\n', listed{k}{2}); end
        end
    end
    fprintf('Locked files: %d listed -> %s\n', numel(listed), pf(same));
    if ~same && isempty(trial), error('run:lock', 'The locked files do not match or are not listed.'); end

    if isempty(trial), shovels = load(fullfile(here, 'shovels_for_matlab.mat')); else, shovels = load(trial); end
    N = size(shovels.sizes, 1); assert((N == 59 || ~isempty(trial)) && all(ismember(list, 1:N)), 'run:list', 'Wrong list of shovels.');
    if p.Results.Collect, collect(outDir, commit, shovels, kinds); return; end
    if short, list = [1 2]; stop_time = 14; else, stop_time = shovels.end_time; end
    if ~check_functions(shovels), error('run:shovels', 'MATLAB and Python do not have the same shovels.'); end
    model_md5 = file_md5(file);

    % ---- the values the model will use, block by block, with the audited function blocks still in place
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(file); closeModel = onCleanup(@() close_system(mdl, 0)); %#ok<NASGU>
    values = check_text_and_solver(mdl, machine);
    for k = list, values = check_values_in_model(mdl, k, shovels, k == list(1)) && values; end
    fprintf('Values in the model equal the drawn shovels, %d shovels -> %s\n', numel(list), pf(values));
    if ~values, error('run:values', 'The model does not hold the values of the plan.'); end

    % ---- ground, wanted motion and motors, in memory only
    replace_function([mdl '/Load at contact point'], fileread(fullfile(here,'ground_pushes_back.m')));
    set_param([mdl '/Handle angle'], 'Indices', '[1 2 4 5]');              % the ground needs the handle angle, the crowd travel and their rates
    replace_function([mdl '/Drive references'], [fileread(fullfile(here,'what_the_operator_wants.m')) newline fileread(fullfile(machine,'rope_geometry.m'))]);
    put_motor_in(mdl, 'Hoist drive', 'hoist', '1:2', fileread(fullfile(here,'motor_and_drive.m')));
    put_motor_in(mdl, 'Crowd drive', 'crowd', '3:4', fileread(fullfile(here,'motor_and_drive.m')));
    all_connected([strcat([mdl '/'], {'Load at contact point','Drive references','Handle angle','Hoist drive','Crowd drive'}), ...
        strcat([mdl '/Hoist drive/'], {'Motor and drive','States'}), strcat([mdl '/Crowd drive/'], {'Motor and drive','States'})]);

    % ---- runs
    allPass = true;
    for k = list
        f = fullfile(outDir, sprintf('shovel_%03d_%s.mat', k, kinds{kind}));
        if ~short && isfile(f), fprintf('\n=== Shovel %d is already saved ===\n', k); continue; end
        S = motor_driven_settings(k, shovels, kind);
        fprintf('\n=== Shovel %d (number %d of the Python test), %s drives, largest digging force in Python %.0f kN ===\n', k, shovels.number(k), kinds{kind}, shovels.largest(k, kind)/1e3);
        [L, seconds] = simulate(mdl, S, log_step, stop_time);
        fprintf('   simulated %g s in %.0f s\n', stop_time, seconds);
        G = check_plant(L, S, LIMIT);
        good = G.rope_path && G.rack_path && G.pull_and_range && G.load && (short || G.energy); allPass = allPass && good;
        if ~short
            run = struct('shovel',k, 'drives',kinds{kind}, 'number',shovels.number(k), 'start',shovels.start, 'settings',S, 'commit',commit, 'time_utc',stamp, 'matlab',version, ...
                'stop_time',stop_time, 'log_step',log_step, 'columns',column_names(), 'signals',L, 'gates',G, 'machine_checks_pass',good); %#ok<NASGU>
            save([f '.part'], '-struct', 'run', '-v7', '-mat'); movefile([f '.part'], f);
            fprintf('   saved %s\n', f);
        end
    end
    unchanged = strcmp(file_md5(file), model_md5);
    fprintf('\nThe model file on disk is unchanged -> %s\n', pf(unchanged));
    fprintf('MACHINE CHECKS: %s%s\n', pf(allPass && unchanged), ternary(short, '  (short trial: energy printed only, nothing saved)', ''));
end

% =====================================================================================
function collect(outDir, commit, shovels, kinds)
% 60 values per second of every run, in one small file for compare_matlab_with_python.py.
    names = {'t','q','qd','d','dd','xh','vh','T','Fh','Fm','Fx','Fy','xc','vc','uh','rrh','rih','idh','iqh','slip_h','uc','rrc','ric','idc','iqc','slip_c'};
    files = {}; number = []; corrected = [];
    for kind = 1:2
        for k = 1:numel(shovels.number)
            f = fullfile(outDir, sprintf('shovel_%03d_%s.mat', k, kinds{kind}));
            if isfile(f), files{end+1} = f; number(end+1) = shovels.number(k); corrected(end+1) = kind - 1; end %#ok<AGROW>
        end
    end
    n = numel(files); md5 = cell(n, 1); pass = false(n, 1);
    for k = 1:n
        R = load(files{k}); L = R.signals; i = 1:5:numel(L.t);
        assert(strcmp(R.commit, commit) && R.start == shovels.start && R.number == number(k), 'run:mixed', '%s is from another run', files{k});
        if k == 1, signals = zeros(numel(i), numel(names), n); end
        signals(:,:,k) = [L.t(i), L.handle_motion(i,[1 2 4 5]), L.hoist_drive(i,1:2), hypot(L.rope(i,3), L.rope(i,4)), L.hoist_drive(i,4), L.crowd_drive(i,4), ...
            L.load(i,1:2), L.crowd_drive(i,1:2), L.hoist_drive(i,[6 8 9 11 12 13]), L.crowd_drive(i,[6 8 9 11 12 13])];
        md5{k} = file_md5(files{k}); pass(k) = R.machine_checks_pass;
    end
    out = struct('signals',single(signals), 'names',{names}, 'number',number, 'corrected',corrected, 'start',shovels.start, 'commit',commit, 'raw_md5',{md5}, 'machine_checks_pass',pass); %#ok<NASGU>
    f = fullfile(outDir, 'matlab_shovels_60_per_second.mat'); save(f, '-struct', 'out', '-v7');
    fprintf('%d runs (%d with plain drives), machine checks pass in %d. Saved %s\nMD5 %s\n', n, sum(corrected == 0), sum(pass), f, file_md5(f));
end

function put_motor_in(mdl, block, drive, wanted, text)
% The content of one drive block is taken out and replaced by the motor with its drive (motor_and_drive.m) and an integrator for its four states.
    s = [mdl '/' block];
    lines = find_system(s, 'FindAll','on', 'SearchDepth',1, 'Type','line');
    for k = 1:numel(lines), if ishandle(lines(k)), delete_line(lines(k)); end, end
    inside = setdiff(find_system(s, 'SearchDepth',1, 'Type','Block'), {s});
    for k = 1:numel(inside)
        if ~any(strcmp(get_param(inside{k},'BlockType'), {'Inport','Outport'})), delete_block(inside{k}); end
    end
    first = sprintf(['function [rates, force, report] = drive(wanted, measured, x, settings)\n%% %s: wanted travel and speed, measured travel and speed, states of control and motor.\n' ...
        '    [rates, force, report] = motor_and_drive(wanted(%s), measured(1:2), x, settings.%s_motor, settings.%s_loss);\nend\n\n'], block, wanted, drive, drive);
    add_block('simulink/User-Defined Functions/MATLAB Function', [s '/Motor and drive'], 'Position',[260 60 440 280]);
    replace_function([s '/Motor and drive'], [first text]);
    add_block('simulink/Math Operations/Reshape', [s '/Rates in a row'],  'Position',[520 80 550 110],  'OutputDimensionality','1-D array');
    add_block('simulink/Math Operations/Reshape', [s '/Report in a row'], 'Position',[520 230 550 260], 'OutputDimensionality','1-D array');
    start = sprintf('[0 settings.%s_motor(3) 0 settings.%s_motor(3)]', drive, drive);
    add_block('simulink/Continuous/Integrator', [s '/States'], 'Position',[610 80 640 110], 'InitialCondition',start, 'AbsoluteTolerance','[1e-2 1e-9 1e-9 1e-9]');
    link = {'Wanted/1','Motor and drive/1'; 'Measured/1','Motor and drive/2'; 'States/1','Motor and drive/3'; 'Motor and drive/1','Rates in a row/1'; 'Rates in a row/1','States/1'; ...
            'Motor and drive/2','Force after losses/1'; 'Motor and drive/3','Report in a row/1'; 'Report in a row/1','Both forces/1'};
    for k = 1:size(link,1), add_line(s, link{k,1}, link{k,2}, 'autorouting','on'); end
    fprintf('%s holds the motor and its drive, in memory -> PASS\n', s);
end

function replace_function(block, text)
    c = get_param(block, 'MATLABFunctionConfiguration'); c.FunctionScript = text;
    d = find(find(sfroot, '-isa','Stateflow.EMChart', 'Path',block), '-isa','Stateflow.Data', 'Name','settings');
    d.Scope = 'Parameter'; d.Tunable = false;
    c = get_param(block, 'MATLABFunctionConfiguration'); changed = same_text(c.FunctionScript, text) && strcmp(d.Scope, 'Parameter');
    fprintf('%s holds its new function, in memory -> %s\n', block, pf(changed));
    if ~changed, error('run:function', '%s was not replaced.', block); end
end

function all_connected(blocks)
% No port of a changed block may be left open.
    for k = 1:numel(blocks)
        p = get_param(blocks{k}, 'PortHandles'); h = [p.Inport p.Outport]; open_ports = 0;
        for j = 1:numel(h), open_ports = open_ports + (get_param(h(j), 'Line') == -1); end
        if open_ports > 0, error('run:lines', '%s has %d open ports.', blocks{k}, open_ports); end
    end
    fprintf('Every port of the changed blocks is connected -> PASS\n');
end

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
    motor = {'travel','speed','acceleration','motor_force','force_after_losses','torque_aimed_at','control_sum','field_1','field_2','field_believed','current_field','current_torque','slip'};
    c.hoist_drive   = motor;
    c.crowd_drive   = motor;
    c.rope          = {'drum_travel','drum_speed','pull_on_bail_along_handle','pull_on_bail_normal_to_handle'};
    c.rack_force    = {'force_on_handle_along_handle'};
    c.load          = {'Fx','Fy','moment_about_bail','contact_ahead_of_bail','contact_above_bail'};
    c.references    = {'hoist_travel','hoist_speed','crowd_travel','crowd_speed'};
end

function G = check_plant(L, S, LIMIT)
% Machine checks of the plan (section 7), every sample from t = 0.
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

    % logged force of the ground against the law of the plan, written out again here from the logged motion: size from the table, direction against the tooth
    u = min(max(L.t/10, 0), 1); a = u.^3.*(10 - 15*u + 6*u.^2); n = numel(S.ground_strength);
    strength = a.*interp1((0:n)'*48/n, S.ground_strength([1:n 1]), L.t - 48*floor(L.t/48));
    arm = d + S.bail_along + S.tip_ahead; high = S.tip_height;                  % place of the tooth: along the handle and across it, from the shaft
    tx = dd.*cos(q) - arm.*sin(q).*qd - high*cos(q).*qd; ty = dd.*sin(q) + arm.*cos(q).*qd - high*sin(q).*qd;      % its speed in the world
    f = strength./sqrt(tx.^2 + ty.^2 + S.yield_speed^2); cx = -f.*tx; cy = -f.*ty;
    px = S.tip_ahead + 0*L.t; py = S.tip_height - S.bail_height + 0*L.t;
    G.load_error_N = max(abs([Fx - cx; Fy - cy])); G.point_error_m = max(max(abs(L.load(:,4:5) - [px py])));
    m = px.*perp - py.*along;
    G.moment_error_Nm = max(abs(L.load(:,3) - m));
    G.load = G.load_error_N <= LIMIT.force_N && G.point_error_m <= LIMIT.point_m && G.moment_error_Nm <= LIMIT.force_N;
    fprintf('   load       force error %.2e N, contact point error %.2e m, moment error %.2e N m -> %s\n', ...
        G.load_error_N, G.point_error_m, G.moment_error_Nm, pf(G.load));
end

function ok = check_values_in_model(mdl, k, shovels, print)
% Reads the expression in each block, evaluates it with the settings of the shovel and compares it with the numbers
% that Python drew (sizes) or worked out (setup), without motor_driven_settings.m.
    settings = motor_driven_settings(k, shovels, 1); %#ok<NASGU> used by eval
    P = cell2struct(num2cell(shovels.sizes(k,:)), shovels.size_names(:)', 2); C = cell2struct(num2cell(shovels.setup(k,:)), shovels.setup_names(:)', 2);
    q0 = shovels.motion(k,1)*pi/180; d0 = shovels.motion(k,5); drum = 0.985;
    m = [mdl '/Shovel mechanics/']; body = [m 'Handle and dipper/']; rope = [m 'Hoist rope/']; rack = [m 'Crowd rack/'];
    T = {'gravity [m/s^2]',              [m 'Gravity'], 'GravityVector', [0 -9.80665 0], 'GravityVectorUnits','m/s^2'
         'handle and dipper mass [kg]',  [body 'Rigid body'], 'Mass', P.Md, 'MassUnits','kg'
         'centre of mass [m]',           [body 'Rigid body'], 'CenterOfMass', [0 P.hM P.c], 'CenterOfMassUnits','m'
         'inertia [kg m^2]',             [body 'Rigid body'], 'MomentsOfInertia', P.Izz*[1 1 1], 'MomentsOfInertiaUnits','kg*m^2'
         'saddle damping [N m s/rad]',   [body 'Saddle'], 'DampingCoefficient', P.fv3, 'DampingCoefficientUnits','N*m/(rad/s)'
         'crowd damping [N s/m]',        [body 'Crowd slide'], 'DampingCoefficient', P.fv4, 'DampingCoefficientUnits','N/(m/s)'
         'saddle friction [N m]',        [body 'Saddle friction/Size'], 'Gain', -P.fc3, '',''
         'crowd friction [N]',           [body 'Crowd friction/Size'], 'Gain', -P.fc4, '',''
         'saddle friction speed scale',  [body 'Saddle friction/Speed scale'], 'Gain', 1/P.eps, '',''
         'crowd friction speed scale',   [body 'Crowd friction/Speed scale'], 'Gain', 1/P.eps, '',''
         'sheave centre [m]',            [rope 'Boom point'], 'TranslationCartesianOffset', P.LBS*[cos(P.boom) sin(P.boom) 0], 'TranslationCartesianOffsetUnits','m'
         'sheave radius [m]',            [rope 'Rope on the sheave'], 'PitchRadius', P.Rs, 'PitchRadiusUnits','m'
         'pinion radius [m]',            [rack 'Rack and pinion'], 'PinionRadius', P.Rp, 'PinionRadiusUnits','m'
         'rack line above the shaft [m]',[rack 'Rack line'], 'TranslationCartesianOffset', [0 P.Rp P.Rp*(pi + q0) - d0], 'TranslationCartesianOffsetUnits','m'
         'bail [m]',                     [body 'Bail position'], 'TranslationCartesianOffset', [0 P.hb P.datum], 'TranslationCartesianOffsetUnits','m'
         'hoist drive inertia [kg m^2]', [rope 'Hoist drive inertia'], 'MomentsOfInertia', P.Mh*drum^2*[1 1 1], 'MomentsOfInertiaUnits','kg*m^2'
         'crowd drive inertia [kg m^2]', [rack 'Pinion and crowd drive inertia'], 'MomentsOfInertia', P.Mc*P.Rp^2*[1 1 1], 'MomentsOfInertiaUnits','kg*m^2'
         'hoist losses',                 [mdl '/Hoist drive/Loss share'], 'Gain', P.muh, '',''
         'crowd losses',                 [mdl '/Crowd drive/Loss share'], 'Gain', P.muc, '',''
         'hoist control, position',      [mdl '/Hoist drive/Kp'], 'Gain', C.Kph, '',''
         'crowd control, position',      [mdl '/Crowd drive/Kp'], 'Gain', C.Kpc, '',''
         'hoist control, speed',         [mdl '/Hoist drive/Kd'], 'Gain', C.Kdh, '',''
         'crowd control, speed',         [mdl '/Crowd drive/Kd'], 'Gain', C.Kdc, '',''
         'hoist control, sum',           [mdl '/Hoist drive/Ki'], 'Gain', C.Kih, '',''
         'crowd control, sum',           [mdl '/Crowd drive/Ki'], 'Gain', C.Kic, '',''
         'drum radius on the cable [m]', [rope 'Rope on the drum'], 'PitchRadius', drum, 'PitchRadiusUnits','m'
         'force to drum torque [m]',     [rope 'Drum radius'], 'Gain', drum, '',''
         'force to pinion torque [m]',   [rack 'Minus pinion radius'], 'Gain', -P.Rp, '',''
         'rope stiffness [N m/rad]',     [rope 'Rope stretch'], 'SpringStiffness', C.K*drum^2, 'SpringStiffnessUnits','N*m/rad'
         'rope damping [N m s/rad]',     [rope 'Rope stretch'], 'DampingCoefficient', C.C*drum^2, 'DampingCoefficientUnits','N*m/(rad/s)'
         'start angle [rad]',            [body 'Saddle'], 'PositionTargetValue', q0, 'PositionTargetValueUnits','rad'
         'start crowd position [m]',     [body 'Crowd slide'], 'PositionTargetValue', d0, 'PositionTargetValueUnits','m'};
    ok = true;
    for j = 1:size(T,1)
        v = eval(get_param(T{j,2}, T{j,3}));
        good = isequal(size(v), size(T{j,4})) && all(abs(v - T{j,4}) <= 1e-9*max(1, abs(T{j,4})));
        if ~isempty(T{j,5}), good = good && strcmp(get_param(T{j,2}, T{j,5}), T{j,6}); end
        ok = ok && good;
        if print || ~good, fprintf('   shovel %d  %-32s %-36s -> %s\n', k, T{j,1}, mat2str(v,8), pf(good)); end
    end
end

function good = check_text_and_solver(mdl, machine)
% The two function blocks hold the committed text; solver settings; empty model workspace.
    a = get_param([mdl '/Drive references'], 'MATLABFunctionConfiguration'); b = get_param([mdl '/Load at contact point'], 'MATLABFunctionConfiguration');
    good = same_text(a.FunctionScript, [fileread(fullfile(machine,'drive_references.m')) newline fileread(fullfile(machine,'rope_geometry.m'))]) ...
        && same_text(b.FunctionScript, fileread(fullfile(machine,'load_at_contact_point.m')));
    good = good && strcmp(get_param(mdl,'Solver'),'ode15s') && str2double(get_param(mdl,'RelTol')) == 1e-8 && ...
        str2double(get_param(mdl,'AbsTol')) == 1e-9 && str2double(get_param(mdl,'MaxStep')) == 1e-3;
    w = get_param(mdl,'ModelWorkspace'); good = good && isempty(w.whos);
    fprintf('Function text, solver and empty model workspace -> %s\n', pf(good));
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
