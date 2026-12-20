function run_R0_batch(mode, startAt)
%RUN_R0_BATCH  R0 reproduction batch: M1 closure and MS02P01-P04 on MATLAB R2026b.
%
%   Spec (read it first): reproduction/R0_2026b_M1M2/SPEC.md
%   Experiment table:     reproduction/R0_2026b_M1M2/experiments.json
%
%   QUESTION: do the six committed run scripts, run unchanged on MATLAB Online
%   R2026b (Linux), give the results archived from R2025b Update 5 on the lab PC?
%
%   WHAT THIS DRIVER DOES: for each experiment it makes a fresh git worktree at
%   the commit the archived run was made from (only M1/ and M2/ checked out),
%   checks the model MD5s against the archived log, runs the committed script
%   there exactly as its job file did, copies every file the script wrote into
%   out/<ID>/ of this folder, checks each copy by MD5, and removes the worktree.
%   The archive files in this clone are never touched.
%   This driver does not compare results; compare_R0.py does that afterwards.
%
%   USAGE (in a fresh MATLAB session, with this folder as the current folder;
%   the driver then works from a new folder in tempdir)
%     run_R0_batch('smoke')        pre-flight only: platform, inputs, worktrees,
%                                  model loading and the copy step. Simulates
%                                  nothing; writes only to tempdir.
%     run_R0_batch('run')          the frozen run, all six experiments in order.
%     run_R0_batch('run', ID)      restart at experiment ID after a technical stop
%                                  (SPEC.md, "If the session stops").
%
%   AMENDMENT 1 (SPEC.md section 15, after the first run's technical stop on
%   20 Dec 2026): t0 is read from the file-system clock (r0_fsnow), and the
%   batch log and MANIFEST.csv are opened, appended and closed for every line
%   (r0_append). Nothing else changed.

arguments
    mode    (1,:) char {mustBeMember(mode, {'smoke','run'})}
    startAt char = ''
end

here  = fileparts(mfilename('fullpath'));
repo  = fileparts(fileparts(here));
relHere = 'reproduction/R0_2026b_M1M2';
C     = jsondecode(fileread(fullfile(here, 'experiments.json')));
E     = C.experiments;
stamp = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
names = {'run_M1_closure','run_MS02P01_rev2','run_MS02P02_rev2','run_MS02P02_rev3', ...
         'run_MS02P03_rev2','run_MS02P04_rev2','recover_load','shovel_params', ...
         'validate_and_identify','p04_sensitivity_summary'};
mdls  = {'ShovelSimulatorr2025b','ShovelSimulatorr2025b_M1C','M2_LoadInjection', ...
         'M2_LoadInjection_ExactDamping','M2_LoadInjection_Fxy','M2_LoadInjection_FxInd'};

if strcmp(mode, 'run'), outroot = fullfile(here, 'out');
else,                   outroot = fullfile(tempdir, ['R0_smoke_' stamp]); end
if ~isfolder(outroot), mkdir(outroot); end
blogf = fullfile(outroot, ['R0_batch_' mode '_log.txt']);   % appended and closed per line (amendment 1)
say  = @(varargin) r0_say(blogf, varargin{:});
cwd0 = pwd; p0 = path;
cleanup = onCleanup(@() r0_finish(cwd0, p0));
work = tempname; mkdir(work); cd(work);              % Simulink side files land in tempdir

%% R0-G0 pre-flight (both modes)
say('R0 batch (%s)  %s\n', mode, stamp);
say('MATLAB %s | computer %s | tempdir %s | working folder %s\n', version, computer, tempdir, work);
say('Clocks: datetime now %s | UTC %s | file-system clock %s (dir date of a new file; t0 uses it)\n', ...
    char(datetime('now')), char(datetime('now', 'TimeZone', 'UTC')), datestr(r0_fsnow(work), 'dd-mmm-yyyy HH:MM:SS'));
v = ver; vn = {v.Name};
need = {'Simulink','Simscape','Simscape Multibody'};
g0.release  = contains(version, 'R2026b');
g0.products = all(ismember(need, vn));
g0.licence  = license('test','Simulink') && license('test','Simscape') && license('test','SimMechanics');
g0.java     = usejava('jvm');
[st, gv]    = system('git --version'); gv = strtrim(gv);
g0.git      = st == 0 && r0_gitver(gv) >= 2.27;
head        = r0_git(repo, 'rev-parse HEAD');
dirty       = r0_git(repo, 'status --porcelain --untracked-files=all');
dl          = splitlines(dirty); dl = dl(~cellfun(@isempty, dl));
dl          = dl(~contains(dl, [relHere '/out/']));      % earlier outputs of this batch only
g0.clean    = isempty(dl);
g0.commits = true;                                       % every run commit is in this history
for i = 1:numel(E)
    [st1, ~] = system(sprintf('git -C "%s" merge-base --is-ancestor %s HEAD', repo, E(i).run_commit));
    [st2, ~] = system(sprintf('git -C "%s" merge-base --is-ancestor %s HEAD', repo, E(i).results_commit));
    ok = st1 == 0 && st2 == 0; g0.commits = g0.commits && ok;
    say('R0-G0 %-13s run commit %s, results commit %s, both in HEAD history -> %s\n', ...
        E(i).id, E(i).run_commit(1:7), E(i).results_commit(1:7), r0_pf(ok));
end
sh = cellfun(@(n) which(n), names, 'UniformOutput', false);
g0.noShadow = all(cellfun(@isempty, sh));
g0.noModels = ~any(cellfun(@(m) bdIsLoaded(m), mdls));
[st, df] = system(sprintf('df -Pk "%s"', tempdir));
kb = NaN; if st == 0, w = split(strtrim(df)); if numel(w) >= 11, kb = str2double(w{11}); end, end
g0.space = ~(kb < 2e6);                                   % >= 2 GB free, or not readable
if strcmp(mode, 'run')
    sp = fileread(fullfile(here, 'SPEC.md'));
    g0.frozen = startsWith(strtrim(sp), '# ') && contains(sp(1:min(end,600)), '**FROZEN');
else
    g0.frozen = true;
end
say('R0-G0 HEAD %s | git "%s" | products %s | free in tempdir %g kB\n', head, gv, strjoin(vn(ismember(vn,need)), ', '), kb);
if ~g0.clean, say('R0-G0 uncommitted:\n%s\n', strjoin(dl, newline)); end
if ~g0.noShadow, say('R0-G0 shadowing: %s\n', strjoin(sh(~cellfun(@isempty, sh)), ' | ')); end
fn = fieldnames(g0);
for i = 1:numel(fn), say('R0-G0 %-9s %s\n', fn{i}, r0_pf(g0.(fn{i}))); end
if ~all(cellfun(@(f) g0.(f), fn))
    say('R0-G0 FAIL: nothing was run.\n');
    error('R0:preflight', 'Pre-flight failed; see the log in %s.', outroot);
end

%% Experiments
k0 = 1;
if ~isempty(startAt)
    k0 = find(strcmp({E.id}, startAt));
    assert(isscalar(k0), 'R0:startAt', 'Unknown experiment %s.', startAt);
    assert(strcmp(mode, 'run'), 'R0:startAt', 'A restart point is only for the run.');
end
manf = fullfile(outroot, 'MANIFEST.csv');                 % appended and closed per row (amendment 1)
if ~isfile(manf)
    r0_append(manf, 'exp_id,file,kind,git_status,written_this_run,bytes,md5_worktree,md5_copy,copy_ok\n');
end
for k = k0:numel(E)
    e = E(k); files = cellstr(e.files); models = cellstr(e.models);
    dest = fullfile(outroot, e.id);
    assert(~isfolder(dest), 'R0:exists', 'Refusing to overwrite %s.', dest);
    mkdir(dest);
    diary(fullfile(dest, [e.id '_console.txt'])); diary on;
    say('\n==== %s  (%s)  %s\n', e.id, mode, char(datetime('now')));
    wt = r0_worktree(repo, e.run_commit, e, files, stamp, C.sparse);
    say('%s worktree %s at run commit %s: clean, none of the %d outputs present\n', e.id, wt, e.run_commit, numel(files));
    mok = true;                                           % R0-G1: models are the archived run's models
    for i = 1:numel(e.model_md5)
        h = r0_md5(fullfile(wt, e.model_md5(i).path)); okm = strcmp(h, e.model_md5(i).md5); mok = mok && okm;
        say('%s R0-G1 MD5 %-40s %s -> %s\n', e.id, e.model_md5(i).path, h, r0_pf(okm));
    end
    r0_reset(p0, mdls, names);
    t0 = r0_fsnow(work); tic; ok = mok;                  % file-system clock, as dir() dates the outputs (amendment 1)
    if ~mok
        say('%s R0-G1 FAIL: a model differs from the archived run; the script is not run.\n', e.id);
    elseif strcmp(mode, 'run')
        try
            r0_call(wt, e);                            % the committed script, unchanged
        catch ME
            ok = false;
            say('%s STOPPED: %s\n', e.id, getReport(ME, 'extended', 'hyperlinks', 'off'));
        end
    else
        ok = r0_smoke(wt, e, models, say);
        fid = fopen(fullfile(wt, e.outdir, 'R0_SMOKE_DUMMY.txt'), 'w');   % tests the copy step
        fprintf(fid, 'smoke %s\n', stamp); fclose(fid);
    end
    secs = toc;
    r0_reset(p0, mdls, names);
    [rows, allok] = r0_collect(wt, e, files, dest, t0, strcmp(mode, 'run'));
    for r = 1:size(rows, 1), r0_append(manf, '%s,%s,%s,%s,%d,%d,%s,%s,%d\n', e.id, rows{r,:}); end
    say('%s %s in %.1f s; %d files copied to %s; all copies verified: %s\n', e.id, ...
        r0_pf(ok), secs, size(rows, 1), dest, r0_pf(allok));
    diary off;
    if ok && allok
        r0_git(repo, sprintf('worktree remove --force "%s"', wt));
        say('%s worktree removed\n', e.id);
    else
        say('%s worktree KEPT for inspection: %s\n', e.id, wt);
    end
    if ~ok && strcmp(mode, 'run')                         % a stopped experiment is kept,
        movefile(dest, [dest '_STOPPED_' stamp]);         % renamed, so a restart cannot mix it in
        say('%s outputs of the stopped attempt moved to %s_STOPPED_%s\n', e.id, dest, stamp);
    end
end
r0_git(repo, 'worktree prune');
say('\nR0 batch (%s) finished %s. Outputs: %s\n', mode, char(datetime('now')), outroot);
end

%% ------------------------------------------------------------------------
function r0_call(wt, e)
% Runs one committed script exactly as its frozen spec and job file did:
% its folder on the path, then the script name (or the function with 'run').
addpath(fullfile(wt, e.dir));
if e.script
    eval(e.fn);
else
    feval(e.fn, e.arg);
end
end

function wt = r0_worktree(repo, commit, e, files, stamp, sparse)
wt = fullfile(tempdir, sprintf('r0wt_%s_%s', strrep(e.id, '-', '_'), stamp));
assert(~isfolder(wt), 'R0:wt', 'Worktree folder exists: %s', wt);
r0_git(repo, sprintf('worktree add --no-checkout --detach "%s" %s', wt, commit));
r0_git(wt, ['sparse-checkout set --no-cone ' strjoin(cellstr(sparse)', ' ')]);
r0_git(wt, 'checkout --detach');
assert(strcmp(r0_git(wt, 'rev-parse HEAD'), commit), 'R0:wt', 'Worktree is not at the run commit.');
assert(isempty(r0_git(wt, 'status --porcelain --untracked-files=all')), 'R0:wt', 'Worktree not clean.');
there = files(cellfun(@(f) isfile(fullfile(wt, e.outdir, f)), files));
assert(isempty(there), 'R0:wt', 'Outputs already present at the run commit: %s', strjoin(there, ', '));
end

function ok = r0_smoke(wt, e, models, say)
% Loads every model of the experiment from the worktree, records its solver
% settings, compiles it once (no simulation) and closes it without saving.
% For the M1 models it also opens the model and updates the diagram with the
% Mechanics Explorer setting the closure script uses.
ok = true;
for i = 1:numel(models)
    f = fullfile(wt, models{i}); [~, n] = fileparts(f);
    try
        lastwarn('');
        if startsWith(n, 'ShovelSimulator')
            open_system(f); set_param(n, 'SimMechanicsOpenEditorOnUpdate', 'on');
            set_param(n, 'SimulationCommand', 'update');
        else
            load_system(f);
        end
        inwt = startsWith(get_param(n, 'FileName'), wt);
        feval(n, [], [], [], 'compile');
        cs = get_param(n, 'CompiledSolverName');
        feval(n, [], [], [], 'term');
        [wmsg, ~] = lastwarn;
        say('%s smoke model %-30s from worktree %d | Solver %s, compiled %s | RelTol %s | StopTime %s | %s | warning: %s\n', ...
            e.id, n, inwt, get_param(n, 'SolverName'), cs, get_param(n, 'RelTol'), get_param(n, 'StopTime'), ...
            get_param(n, 'OutputOption'), r0_ifempty(wmsg, 'none'));
        ok = ok && inwt;
    catch ME
        ok = false;
        say('%s smoke model %s FAIL: %s\n', e.id, n, ME.message);
    end
    if bdIsLoaded(n), close_system(n, 0); end
end
st = r0_git(wt, 'status --porcelain --untracked-files=all');
say('%s smoke worktree after loading: %s\n', e.id, r0_ifempty(st, 'clean'));
ok = ok && isempty(st);
end

function [rows, allok] = r0_collect(wt, e, files, dest, t0, isRun)
% Copies every expected output and every other file git lists as changed in
% the worktree into dest, and checks each copy by MD5. Nothing is deleted.
st = r0_git(wt, 'status --porcelain --untracked-files=all');
L = splitlines(st); L = L(~cellfun(@isempty, L));
codes = containers.Map('KeyType', 'char', 'ValueType', 'char');
for i = 1:numel(L), codes(strtrim(L{i}(4:end))) = L{i}(1:2); end
rows = cell(0, 8); allok = true;
for i = 1:numel(files)
    rel = [e.outdir '/' files{i}];
    code = ''; if isKey(codes, rel), code = codes(rel); remove(codes, rel); end
    if ~isRun && ~isfile(fullfile(wt, rel)), continue, end   % smoke: nothing ran, outputs absent
    [r, okc] = r0_copy(fullfile(wt, rel), fullfile(dest, files{i}), files{i}, 'expected', code, t0);
    rows(end+1, :) = r; %#ok<AGROW>
    allok = allok && okc && (~isRun || r{4} == 1);       % in a run, every expected file is new
end
rest = keys(codes);
for i = 1:numel(rest)
    to = fullfile(dest, 'unexpected', strrep(rest{i}, '/', filesep));
    if ~isfolder(fileparts(to)), mkdir(fileparts(to)); end
    [r, okc] = r0_copy(fullfile(wt, rest{i}), to, rest{i}, 'unexpected', codes(rest{i}), t0);
    rows(end+1, :) = r; %#ok<AGROW>
    allok = allok && okc;
end
end

function [r, ok] = r0_copy(src, to, label, kind, code, t0)
if ~isfile(src)
    r = {label, kind, strtrim(code), 0, 0, 'missing', '', 0}; ok = false; return
end
d = dir(src); written = d.datenum >= t0 - 2/86400;
copyfile(src, to);
h1 = r0_md5(src); h2 = r0_md5(to); ok = strcmp(h1, h2);
r = {label, kind, strtrim(code), double(written), d.bytes, h1, h2, double(ok)};
end

function r0_reset(p0, mdls, names)
% Same starting state for every experiment, as each had in its own job:
% the path the session started with, no model or figure open, no cached copy
% of a script in memory, and Simulink's default cache folders (each script
% sets its own cache folder in tempdir; this undoes the previous script's).
path(p0);
for i = 1:numel(mdls), if bdIsLoaded(mdls{i}), close_system(mdls{i}, 0); end, end
Simulink.fileGenControl('reset');
close all force;
for i = 1:numel(names), clear(names{i}); end
rehash path;
end

function out = r0_git(dir, args)
[st, out] = system(sprintf('git -C "%s" %s', dir, args));
out = strtrim(out);
if st ~= 0, error('R0:git', 'git %s failed in %s:\n%s', args, dir, out); end
end

function v = r0_gitver(s)
tok = regexp(s, '(\d+)\.(\d+)', 'tokens', 'once');
if isempty(tok), v = 0; else, v = str2double(tok{1}) + str2double(tok{2})/100; end
end

function h = r0_md5(f)
fid = fopen(f, 'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end

function r0_say(f, varargin), fprintf(varargin{:}); r0_append(f, varargin{:}); end

function r0_append(f, varargin)
% Opens, appends one line and closes (amendment 1). On MATLAB Drive a file still
% open when the session ends was kept empty (first run, 20 Dec 2026); a closed
% file was kept whole.
fid = fopen(f, 'a');
if fid < 0, error('R0:log', 'Cannot open %s for appending.', f); end
fprintf(fid, varargin{:}); fclose(fid);
end

function t = r0_fsnow(folder)
% Now, on the clock dir() uses for file dates (amendment 1). MATLAB Online gives
% datetime('now') in the browser's time zone (IST) but dir() dates in the
% server's (UTC), so t0 is the dir() date of a file written here and deleted.
f = [tempname(folder) '.clk'];
fid = fopen(f, 'w'); fprintf(fid, 'clock'); fclose(fid);
d = dir(f); t = d.datenum; delete(f);
end
function s = r0_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function s = r0_ifempty(x, d), if isempty(x), s = d; else, s = x; end, end
function r0_finish(cwd0, p0)
diary off; fclose('all'); path(p0); cd(cwd0);
end
