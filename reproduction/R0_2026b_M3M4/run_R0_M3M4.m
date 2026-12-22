function run_R0_M3M4(mode, startAt)
%RUN_R0_M3M4  R0 reproduction batch: M3 suite, MS03-IND1 and MS04-IND1 on MATLAB R2026b.
%
%   Spec (read it first): reproduction/R0_2026b_M3M4/SPEC.md
%   Experiment table:     reproduction/R0_2026b_M3M4/experiments.json
%
%   QUESTION: do the three committed scripts, run unchanged on MATLAB Online
%   R2026b (Linux), give the results archived from R2025b Update 5 on the lab PC?
%
%   WHAT THIS DRIVER DOES: for each experiment it makes a fresh git worktree in
%   tempdir at the commit the script is run from, checks the MD5 of every input
%   the script reads, runs the committed script there, copies every file the
%   script wrote into out/<ID>/ (same relative path), checks each copy by MD5
%   and removes the worktree. The archive files in this clone are never touched.
%   This driver does not compare results; compare_R0_M3M4.py does that afterwards.
%
%   USAGE (fresh MATLAB session, this folder as the current folder)
%     run_R0_M3M4('smoke')       pre-flight: platform, inputs, worktrees, figure
%                                export, the Simulink copy step on a scratch model.
%                                Runs none of the three scripts; writes to tempdir.
%     run_R0_M3M4('run')         the locked run, all three experiments in order.
%     run_R0_M3M4('run', ID)     restart at experiment ID after a technical stop
%                                (SPEC.md, section 9).
%
%   Derived from reproduction/R0_2026b_M1M2/run_R0_batch.m (as amended there).
%   Differences: outputs are found by name pattern, because the IND1 scripts put
%   the time in the file name; the M3 suite's archived outputs, which are part of
%   its commit, are deleted from the temporary worktree before the script runs;
%   every input is checked by MD5, not only the models.

if nargin < 2, startAt = ''; end
assert(ischar(mode) && any(strcmp(mode, {'smoke', 'run'})), 'R0:mode', 'Mode must be ''smoke'' or ''run''.');

here    = fileparts(mfilename('fullpath'));
repo    = fileparts(fileparts(here));
relHere = 'reproduction/R0_2026b_M3M4';
C       = jsondecode(fileread(fullfile(here, 'experiments.json')));
E       = C.experiments;
stamp   = datestr(now, 'yyyymmdd_HHMMSS');
names   = {'build_M3_DiscreteObserver_30Hz', 'run_MS03_IND1_on_P08B', 'run_MS04_IND1_noise_on_P08B', ...
           'm3_observer_30Hz', 'shovel_params'};
mdls    = {'M2_TorqueDriven', 'M3_DiscreteObserver_30Hz', 'R0_smoke_copy'};

if strcmp(mode, 'run'), outroot = fullfile(here, 'out');
else,                   outroot = fullfile(tempdir, ['R0_M3M4_smoke_' stamp]); end
if ~isfolder(outroot), mkdir(outroot); end
blogf = fullfile(outroot, ['R0_batch_' mode '_log.txt']);    % opened, appended and closed per line
say   = @(varargin) r0_say(blogf, varargin{:});
cwd0 = pwd; p0 = path;
cleanup = onCleanup(@() r0_finish(cwd0, p0)); %#ok<NASGU>
work = tempname; mkdir(work); cd(work);                      % side files land in tempdir

%% R0-G0 pre-flight (both modes)
say('R0-M3M4-26b (%s)  %s\n', mode, stamp);
say('MATLAB %s | computer %s | tempdir %s | working folder %s\n', version, computer, tempdir, work);
say('Clocks: session %s | file system %s (outputs are dated by the file system, and so is t0)\n', ...
    datestr(now, 'dd-mmm-yyyy HH:MM:SS'), datestr(r0_fsnow(work), 'dd-mmm-yyyy HH:MM:SS'));
v = ver; vn = {v.Name};
need = {'Simulink', 'Simscape', 'Simscape Multibody'};       % the M3 suite copies and saves one Simulink model
g0.release  = ~isempty(strfind(version, 'R2026b'));
g0.products = all(ismember(need, vn));
g0.licence  = license('test', 'Simulink') && license('test', 'Simscape') && license('test', 'SimMechanics');
g0.java     = usejava('jvm');                                % MD5 here and in both IND1 scripts
[st, gv]    = system('git --version'); gv = strtrim(gv);
g0.git      = st == 0 && r0_gitver(gv) >= 2.27;
head        = r0_git(repo, 'rev-parse HEAD');
dl          = r0_lines(r0_git(repo, 'status --porcelain --untracked-files=all'));
dl          = dl(cellfun(@isempty, strfind(dl, [relHere '/out/'])));     % earlier outputs of this batch only
g0.clean    = isempty(dl);
g0.commits  = true;
for i = 1:numel(E)
    ok = r0_isanc(repo, E(i).run_commit) && r0_isanc(repo, E(i).results_commit);
    g0.commits = g0.commits && ok;
    say('R0-G0 %-10s run commit %s, results commit %s, both in HEAD history -> %s\n', ...
        E(i).id, E(i).run_commit(1:7), E(i).results_commit(1:7), r0_pf(ok));
end
sh = cellfun(@(n) which(n), names, 'UniformOutput', false);
g0.noShadow = all(cellfun(@isempty, sh));
g0.noModels = ~any(cellfun(@(m) bdIsLoaded(m), mdls));
g0.locked   = true;
if strcmp(mode, 'run')
    sp = fileread(fullfile(here, 'SPEC.md'));
    g0.locked = ~isempty(strfind(sp(1:min(end, 600)), '**LOCKED'));
end
say('R0-G0 HEAD %s | git "%s" | products %s\n', head, gv, strjoin(vn(ismember(vn, need)), ', '));
if ~g0.clean, say('R0-G0 uncommitted:\n%s\n', strjoin(dl(:)', sprintf('\n'))); end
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
    assert(numel(k0) == 1, 'R0:startAt', 'Unknown experiment %s.', startAt);
    assert(strcmp(mode, 'run'), 'R0:startAt', 'A restart point is only for the run.');
end
manf = fullfile(outroot, 'MANIFEST.csv');
if ~isfile(manf), r0_append(manf, 'exp_id,file,kind,written_this_run,bytes,md5_worktree,md5_copy,copy_ok\n'); end
allpass = true;
if strcmp(mode, 'smoke'), allpass = r0_figtest(work, say); end
for k = k0:numel(E)
    e = E(k);
    dest = fullfile(outroot, e.id);
    assert(~isfolder(dest), 'R0:exists', 'Refusing to overwrite %s.', dest);
    mkdir(dest);
    cons = fullfile(dest, [e.id '_console.txt']);
    diary(cons); diary on;
    say('\n==== %s  (%s)  %s\n', e.id, mode, datestr(now, 'dd-mmm-yyyy HH:MM:SS'));
    [wt, before] = r0_worktree(repo, e, stamp, C.sparse);
    say('%s worktree %s at run commit %s: clean; %d archived output(s) deleted from the worktree; none of the outputs present\n', ...
        e.id, wt, e.run_commit, numel(r0_cell(e.clear_first)));
    mok = true;                                              % R0-G1: the inputs are the archived run's inputs
    for i = 1:numel(e.inputs)
        h = r0_md5(fullfile(wt, e.inputs(i).path)); okm = strcmp(h, e.inputs(i).md5); mok = mok && okm;
        say('%s R0-G1 MD5 %s %s -> %s\n', e.id, h, e.inputs(i).path, r0_pf(okm));
    end
    r0_reset(p0, mdls, names);
    t0 = r0_fsnow(work); tic; ok = mok;
    if ~mok
        say('%s R0-G1 FAIL: an input differs from the archived run; the script is not run.\n', e.id);
    elseif strcmp(mode, 'run')
        try
            r0_call(wt, e);                                  % the committed script, unchanged
        catch ME
            ok = false;
            say('%s STOPPED: %s\n', e.id, r0_report(ME));
        end
        diary(cons); diary on;                               % the IND1 scripts switch the diary to their own log
    else
        ok = r0_smoke(wt, e, work, say);
    end
    secs = toc;
    r0_reset(p0, mdls, names);
    [rows, allok] = r0_collect(wt, e, dest, before, t0, strcmp(mode, 'run'));
    for r = 1:size(rows, 1), r0_append(manf, '%s,%s,%s,%d,%d,%s,%s,%d\n', e.id, rows{r,:}); end
    say('%s %s in %.1f s; %d file(s) copied to %s; outputs complete and copies verified: %s\n', e.id, ...
        r0_pf(ok), secs, size(rows, 1), dest, r0_pf(allok));
    allpass = allpass && ok && allok;
    if ok && allok
        r0_git(repo, sprintf('worktree remove --force "%s"', wt));
        say('%s worktree removed\n', e.id);
    else
        say('%s worktree KEPT for inspection: %s\n', e.id, wt);
    end
    diary off;
    if ~ok && strcmp(mode, 'run')                            % a stopped experiment is kept under
        movefile(dest, [dest '_STOPPED_' stamp]);            % another name, so a restart cannot mix it in
        say('%s outputs of the stopped attempt moved to %s_STOPPED_%s\n', e.id, dest, stamp);
    end
end
r0_git(repo, 'worktree prune');
say('\nR0-M3M4-26b (%s) finished %s. Overall: %s. Outputs: %s\n', mode, ...
    datestr(now, 'dd-mmm-yyyy HH:MM:SS'), r0_pf(allpass), outroot);
end

%% ------------------------------------------------------------------------
function r0_call(wt, e)
% Runs one committed script as its own help text says: its folder on the
% path, then the function without arguments (all defaults).
a = r0_cell(e.addpath);
for i = 1:numel(a), addpath(fullfile(wt, a{i})); end
w = which(e.fn);
assert(strncmp(w, wt, numel(wt)), 'R0:which', '%s resolves to %s, not to the worktree.', e.fn, w);
feval(e.fn);
end

function [wt, before] = r0_worktree(repo, e, stamp, sparse)
% A clean checkout of the run commit. before: files already present that match an
% output pattern after clear_first is applied (must be none).
wt = fullfile(tempdir, sprintf('r0wt_%s_%s', strrep(e.id, '-', '_'), stamp));
assert(~isfolder(wt), 'R0:wt', 'Worktree folder exists: %s', wt);
r0_git(repo, sprintf('worktree add --no-checkout --detach "%s" %s', wt, e.run_commit));
r0_git(wt, ['sparse-checkout set --no-cone ' strjoin(r0_cell(sparse)', ' ')]);
r0_git(wt, 'checkout --detach');
assert(strcmp(r0_git(wt, 'rev-parse HEAD'), e.run_commit), 'R0:wt', 'Worktree is not at the run commit.');
assert(isempty(r0_git(wt, 'status --porcelain --untracked-files=all')), 'R0:wt', 'Worktree not clean.');
c = r0_cell(e.clear_first);
for i = 1:numel(c)
    f = fullfile(wt, c{i});
    assert(isfile(f), 'R0:wt', 'Archived output to clear is missing: %s', c{i});
    delete(f);
end
before = r0_find(wt, e);
assert(isempty(before), 'R0:wt', 'Outputs already present before the run: %s', strjoin(before, ', '));
end

function L = r0_find(wt, e)
% Relative paths of the files that match an output pattern of the experiment.
L = {};
for i = 1:numel(e.outputs)
    d = dir(fullfile(wt, e.outputs(i).dir)); d = d(~[d.isdir]);
    for j = 1:numel(d)
        if ~isempty(regexp(d(j).name, ['^' e.outputs(i).name '$'], 'once'))
            L{end+1} = [e.outputs(i).dir '/' d(j).name]; %#ok<AGROW>
        end
    end
end
end

function ok = r0_smoke(wt, e, work, say)
% Tests what the experiment needs from the platform, without running its script.
ok = true;
if ~isempty(e.model)                                         % M3 suite: the Simulink steps of its builder, on a scratch copy
    f = fullfile(work, 'R0_smoke_copy.slx'); n = 'R0_smoke_copy';
    try
        copyfile(fullfile(wt, e.model), f, 'f');
        load_system(f);
        add_block('simulink/Ports & Subsystems/Atomic Subsystem', [n '/R0_smoke_block'], 'Position', [650, 220, 860, 420]);
        set_param([n '/R0_smoke_block'], 'SystemSampleTime', sprintf('%.12g', 1/30));
        mw = get_param(n, 'ModelWorkspace'); mw.assignin('R0_smoke', 1);
        save_system(n, f); close_system(n, 0);
        say('%s smoke: copy, load, add block, save and close of %s: PASS\n', e.id, e.model);
    catch ME
        ok = false; say('%s smoke: Simulink steps FAIL: %s\n', e.id, r0_report(ME));
    end
    if bdIsLoaded(n), close_system(n, 0); end
end
for i = 1:numel(e.inputs)                                    % every .mat input opens
    [~, ~, x] = fileparts(e.inputs(i).path);
    if ~strcmp(x, '.mat'), continue, end
    try
        w = whos('-file', fullfile(wt, e.inputs(i).path));
        say('%s smoke: %s opens, variables %s\n', e.id, e.inputs(i).path, strjoin({w.name}, ', '));
    catch ME
        ok = false; say('%s smoke: %s does not open: %s\n', e.id, e.inputs(i).path, r0_report(ME));
    end
end
a = r0_cell(e.addpath);
for i = 1:numel(a), addpath(fullfile(wt, a{i})); end
w = which(e.fn); in = strncmp(w, wt, numel(wt)); ok = ok && in;
say('%s smoke: %s resolves to %s -> %s\n', e.id, e.fn, w, r0_pf(in));
L = r0_lines(r0_git(wt, 'status --porcelain --untracked-files=all'));
nDel = numel(r0_cell(e.clear_first));                         % only the deliberate deletions may show
okc = numel(L) == nDel && all(cellfun(@(s) any(s(1:2) == 'D'), L));
say('%s smoke: worktree shows %d change(s), %d deliberate deletion(s) -> %s\n', e.id, numel(L), nDel, r0_pf(okc));
ok = ok && okc;
fid = fopen(fullfile(wt, e.outputs(1).dir, 'R0_SMOKE_DUMMY.txt'), 'w');  % tests the copy step
fprintf(fid, 'smoke %s\n', e.id); fclose(fid);
end

function ok = r0_figtest(work, say)
% The forensic reruns of both IND1 scripts (20 Nov 2026) stopped at figure('Visible','off').
% The same calls as in the two scripts, on dummy data.
f = fullfile(work, 'R0_smoke_figure.png'); ok = false; tic;
try
    fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1200 700]);
    subplot(2, 2, 1); plot(0:10, 0:10, 'k', 'LineWidth', 1.4); hold on; xline(5, ':'); grid on;
    title('dummy'); legend('dummy', 'Location', 'southwest');
    subplot(2, 2, 2); semilogy(1:5, 1:5, 'bo', 'MarkerFaceColor', 'b');
    set(gca, 'XTick', 1:5, 'XTickLabel', {'N1','N2','N3','N4','N5'}, 'XLim', [0.5 5.5], 'YLim', [1e-2 1e3]);
    sgtitle('smoke', 'Interpreter', 'none');
    exportgraphics(fig, f, 'Resolution', 150); close(fig);
    d = dir(f); m = imfinfo(f); ok = d.bytes > 5000 && m.Width > 1000;
    say('smoke: invisible figure exported, %d x %d px, %d bytes, %.1f s -> %s\n', m.Width, m.Height, d.bytes, toc, r0_pf(ok));
catch ME
    say('smoke: figure export FAIL: %s\n', r0_report(ME));
end
end

function [rows, allok] = r0_collect(wt, e, dest, before, t0, isRun)
% Copies every output and every other file git lists as changed into dest, and
% checks each copy by MD5. In a run each output pattern must match exactly one
% file, written after t0. Nothing is deleted.
rows = cell(0, 7); allok = true; done = {};
if isRun
    for i = 1:numel(e.outputs)
        one = e; one.outputs = e.outputs(i);
        L = setdiff(r0_find(wt, one), before);
        if numel(L) ~= 1
            rows(end+1, :) = {[e.outputs(i).dir '/' e.outputs(i).name], sprintf('expected_%d_found', numel(L)), 0, 0, 'missing', '', 0}; %#ok<AGROW>
            allok = false; done = [done, L]; %#ok<AGROW>
            continue
        end
        [r, okc] = r0_copy(wt, dest, L{1}, 'expected', t0);
        rows(end+1, :) = r; %#ok<AGROW>
        allok = allok && okc && r{3} == 1; done{end+1} = L{1}; %#ok<AGROW>
    end
end
S = r0_lines(r0_git(wt, 'status --porcelain --untracked-files=all'));
for i = 1:numel(S)
    p = strtrim(S{i}(3:end));
    if ~isfile(fullfile(wt, p)) || any(strcmp(p, done)), continue, end   % a deliberate deletion, or already copied
    [r, okc] = r0_copy(wt, fullfile(dest, 'unexpected'), p, 'unexpected', t0);
    rows(end+1, :) = r; %#ok<AGROW>
    allok = allok && okc && (isRun || r{3} == 1);            % smoke: the dummy must read as written now
end
end

function [r, ok] = r0_copy(wt, dest, rel, kind, t0)
src = fullfile(wt, rel); to = fullfile(dest, rel);
if ~isfolder(fileparts(to)), mkdir(fileparts(to)); end
d = dir(src); written = d.datenum >= t0 - 2/86400;           % dir dates are whole seconds
copyfile(src, to);
h1 = r0_md5(src); h2 = r0_md5(to); ok = strcmp(h1, h2);
r = {rel, kind, double(written), d.bytes, h1, h2, double(ok)};
end

function r0_reset(p0, mdls, names)
% Same starting state for every experiment: the session's path, no model or
% figure open, no cached copy of a script (the three commits differ).
path(p0);
for i = 1:numel(mdls), if bdIsLoaded(mdls{i}), close_system(mdls{i}, 0); end, end
close all force;
for i = 1:numel(names), clear(names{i}); end
rehash path;
end

function out = r0_git(d, args)
[st, out] = system(sprintf('git -C "%s" %s', d, args));
out = regexprep(out, '\s+$', '');                            % keep the leading blank of a status line
if st ~= 0, error('R0:git', 'git %s failed in %s:\n%s', args, d, out); end
end

function b = r0_isanc(repo, c)
[st, ~] = system(sprintf('git -C "%s" merge-base --is-ancestor %s HEAD', repo, c)); b = st == 0;
end

function L = r0_lines(s)
L = strsplit(s, sprintf('\n')); L = L(~cellfun(@isempty, L));
end

function c = r0_cell(x)
% jsondecode gives [] for an empty list and a cell for a list of strings.
if isempty(x), c = {}; else, c = cellstr(x); end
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

function s = r0_report(ME)
try s = getReport(ME, 'extended', 'hyperlinks', 'off'); catch, s = ME.message; end
end

function r0_say(f, varargin), fprintf(varargin{:}); r0_append(f, varargin{:}); end

function r0_append(f, varargin)
% Opens, appends and closes: on MATLAB Drive a file still open when a session ends is
% kept empty (batch 1, 20 Dec 2026).
fid = fopen(f, 'a');
if fid < 0, error('R0:log', 'Cannot open %s for appending.', f); end
fprintf(fid, varargin{:}); fclose(fid);
end

function t = r0_fsnow(folder)
% Now, on the clock dir() uses for file dates (batch 1, amendment 1).
f = [tempname(folder) '.clk'];
fid = fopen(f, 'w'); fprintf(fid, 'clock'); fclose(fid);
d = dir(f); t = d.datenum; delete(f);
end

function s = r0_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end

function r0_finish(cwd0, p0)
diary off; path(p0); cd(cwd0);
end
