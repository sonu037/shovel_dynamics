function run_which_motor_signals(shovelFolder, varargin)
%RUN_WHICH_MOTOR_SIGNALS  Run the four motor cases: digging and empty dipper, motor cold and motor hot.
%
%   Plan: M5/experiments/01_which_motor_signals/test_plan.md, sections 3 and 7. The motors follow two saved runs of the audited rope and
%   rack shovel (run 1 and run 8 of M2/experiments/11_load_or_machine_condition), whose files are checked by their MD5.
%   This script simulates and saves the signals. The force is read from them afterwards, and every check is made, by
%   M5/experiments/01_which_motor_signals/compare_with_predictions.py.
%
%   USAGE
%     run_which_motor_signals(folder)                      % the four cases, 72 s each; saves to the results folder of the experiment
%     run_which_motor_signals(folder, 'Trial', f)          % tests the code: 12 s with a motor heat that is not in the plan; saves to folder f
%   folder: where run_01_healthy_first_check.mat and run_08_healthy_digging.mat are. The four cases need a clean repository and the
%   file locked_files_md5.txt; there is one run only.

    p = inputParser; addParameter(p, 'Trial', ''); parse(p, varargin{:}); trial = ~isempty(p.Results.Trial);
    here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(fileparts(here))); addpath(here);
    test = fullfile(root, 'M5', 'experiments', '01_which_motor_signals'); mdl = 'motor_and_drive'; file = fullfile(root, 'M5', 'model', [mdl '.slx']);
    saved = struct('digging','run_08_healthy_digging.mat', 'empty','run_01_healthy_first_check.mat');
    known = struct('digging','e35ead6e6388e68b5e2321ea212486bc', 'empty','5a7ee2b4d9ee63685b4835bf52877fdd');
    log_step = 1e-3;
    if trial, names = {'trial'}; stop_time = 12; outDir = char(p.Results.Trial); commit = 'trial';
    else,     names = motor_run_settings(); stop_time = 72; outDir = fullfile(test, 'results'); end

    if ~trial                                       % clean repository, before anything is written
        [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root)); commit = strtrim(commit);
        [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
        if s1 ~= 0 || s2 ~= 0 || ~isempty(strtrim(st)), error('run:dirty', 'The repository is not clean; the run needs the lock commit.\n%s', st); end
        if isfolder(outDir), error('run:exists', '%s exists. There is one run only.', outDir); end
    end
    if ~isfolder(outDir), mkdir(outDir); end
    diary(fullfile(outDir, 'run_log.txt')); stopDiary = onCleanup(@() diary('off')); %#ok<NASGU>
    stamp = char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss'));
    fprintf('Which motor signals are enough. %s UTC, MATLAB %s, commit %s\n', stamp, version, commit);

    if ~trial                                       % every locked file is the committed one
        listed = regexp(fileread(fullfile(test, 'locked_files_md5.txt')), '([0-9a-f]{32})  (\S+)', 'tokens'); same = ~isempty(listed);
        for k = 1:numel(listed)
            ok = strcmp(file_md5(fullfile(root, listed{k}{2})), listed{k}{1}); same = same && ok; fprintf('%s  %s  %s\n', listed{k}{1}, listed{k}{2}, pf(ok));
        end
        if ~same, error('run:lock', 'The locked files do not match or are not listed.'); end
    end
    for f = fieldnames(saved)'
        ok = strcmp(file_md5(fullfile(shovelFolder, saved.(f{1}))), known.(f{1})); fprintf('Saved shovel run %s is the right file -> %s\n', saved.(f{1}), pf(ok));
        if ~ok, error('run:shovel', 'Wrong file: %s', saved.(f{1})); end
    end

    if bdIsLoaded(mdl), close_system(mdl, 0); end
    before = file_md5(file); load_system(file); closeModel = onCleanup(@() close_system(mdl, 0)); %#ok<NASGU>
    groups = {'hoist','hoist_heat_corrected','crowd','crowd_heat_corrected'};
    columns = {'current_1','current_2','voltage_1','voltage_2','torque_value_of_drive','true_torque','speed','torque_needed'};
    for k = 1:numel(names)
        info = motor_run_settings(names{k}); shovel = load(fullfile(shovelFolder, saved.(info.shovel_run)), 'signals'); [S, info] = motor_run_settings(names{k}, shovel.signals);
        in = Simulink.SimulationInput(mdl); in = in.setVariable('settings', S); in = in.setVariable('log_step', log_step); in = in.setVariable('stop_time', stop_time);
        t0 = tic; out = sim(in); if ~isempty(out.ErrorMessage), error('run:simulation', '%s', out.ErrorMessage); end
        n = round(stop_time/log_step) + 1; L = struct('t', (0:n-1)'*log_step);
        for g = groups
            v = out.get(g{1}); x = squeeze(v.Data); if size(x,1) ~= n, x = x.'; end
            assert(isequal(size(x), [n 8]) && max(abs(v.Time(:) - L.t)) < 1e-9, 'run:log', 'Signals %s have size %s', g{1}, mat2str(size(x)));
            assert(all(isfinite(x(:))), 'run:log', 'Signals %s are not finite', g{1}); L.(g{1}) = x;
        end
        fprintf('Run %d, %s: %s, resistances %.2f of the values in the drive, %g s simulated in %.0f s; largest current %.3f, voltage %.3f\n', k, names{k}, info.shovel_run, info.heat, ...
            stop_time, toc(t0), max(max(hypot(L.hoist(:,1), L.hoist(:,2))), max(hypot(L.crowd(:,1), L.crowd(:,2)))), max(max(hypot(L.hoist(:,3), L.hoist(:,4))), max(hypot(L.crowd(:,3), L.crowd(:,4)))));
        run = struct('name',names{k}, 'info',info, 'commit',commit, 'time_utc',stamp, 'matlab',version, 'stop_time',stop_time, 'log_step',log_step, 'columns',{columns}, 'signals',L); %#ok<NASGU>
        run.settings = rmfield(S, {'hoist_wanted','crowd_wanted'});
        save(fullfile(outDir, sprintf('run_%02d_%s.mat', k, names{k})), '-struct', 'run', '-v7');
    end
    fprintf('The model file on disk is unchanged -> %s\n', pf(strcmp(file_md5(file), before)));
    d = dir(fullfile(outDir, '*.mat')); for k = 1:numel(d), fprintf('%s  %s\n', file_md5(fullfile(outDir, d(k).name)), d(k).name); end
end

function s = pf(ok)
    if ok, s = 'PASS'; else, s = 'FAIL'; end
end
function h = file_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)', 1, []));
end
