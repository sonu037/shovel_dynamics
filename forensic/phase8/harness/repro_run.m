function M = repro_run(runId, commit, entry, refs, opts)
%REPRO_RUN  Phase 8 controlled reproducibility run (MATLAB entry points). NOT YET EXECUTED.
%
%   M = repro_run(runId, commit, entry, refs, opts)
%     runId  : catalogue ID, e.g. 'A02_P02_bail_at_01c2a44'
%     commit : full or short hash to check out IN THE SANDBOX (whole tree)
%     entry  : MATLAB statement(s) evaluated in the sandbox root, e.g.
%              'recover_load(''Save'',true,''OutDir'',''repro_out'')'
%              or '' when opts.pythonScript is given
%     refs   : n-by-3 cell {refCommit, refPathInRepo, newPathInSandbox}; reference archives are
%              taken from Git objects (git show), never from a working tree
%     opts   : struct with optional fields
%       .paths        cellstr of sandbox-relative folders added to the path of the CHILD process
%       .timeout_s    per-attempt time limit of the child process (default 600 s; one retry)
%       .models       cellstr of model names whose solver settings are recorded
%       .inputs       cellstr of sandbox-relative input files to hash
%       .seeds        free text recorded in the manifest (seed policy of the script)
%       .tol          relative tolerance for numeric leaves (default 0 = bit-identical required)
%       .pythonScript sandbox-relative .py to run with "python -I" instead of a MATLAB entry
%
%   Rules enforced:
%     - sandbox must be outside MATLAB Drive; the original repository is checked before and after
%       (check_original_unchanged.ps1) and the run is marked INVALID if it changed;
%     - each run gets a NEW folder results/reproducibility/<yyyymmdd_HHMMSS>_<runId>/ and never
%       overwrites; the sandbox is reset (checkout --force + clean -fdx) before and after;
%     - the project command runs in a fresh, plain MATLAB (or Python) process started from the
%       sandbox root after checkout --force + clean -fdx, so no stale functions or slprj exist;
%       (rev 1 used restoredefaultpath + a private cache in-process; see the execution block)
%     - nothing is pushed; the sandbox has no remote.

if nargin < 5, opts = struct(); end
def = struct('paths', {{}}, 'models', {{}}, 'inputs', {{}}, 'seeds', '', 'tol', 0, 'pythonScript', '');
fn = fieldnames(def);
for k = 1:numel(fn), if ~isfield(opts, fn{k}), opts.(fn{k}) = def.(fn{k}); end, end

REPRO    = 'C:\Users\IIT KGP\shovel-dynamics-repro';
SANDBOX  = fullfile(REPRO, 'sandbox');
RESULTS  = fullfile(REPRO, 'results', 'reproducibility');
HARNESS  = fileparts(mfilename('fullpath'));
assert(~contains(lower(SANDBOX), 'matlab drive'), 'sandbox inside MATLAB Drive');
assert(isfolder(fullfile(SANDBOX, '.git')), 'run setup_sandbox.ps1 first');

stamp  = datestr(now, 'yyyymmdd_HHMMSS'); %#ok<TNOW1,DATST>
runDir = fullfile(RESULTS, [stamp '_' runId]);
assert(~isfolder(runDir), 'run folder exists; never overwrite');
mkdir(runDir); mkdir(fullfile(runDir, 'raw')); mkdir(fullfile(runDir, 'ref')); mkdir(fullfile(runDir, 'cache'));

M = struct('runId', runId, 'stamp', stamp, 'commit_requested', commit, 'entry', entry, ...
           'pythonScript', opts.pythonScript, 'seeds', opts.seeds, 'tol', opts.tol);

% ---------------- guard (before)
[g0, gtxt0] = system(sprintf('powershell -NoProfile -File "%s"', fullfile(HARNESS, 'check_original_unchanged.ps1')));
M.guard_before = strtrim(gtxt0);
assert(g0 == 0, 'original repository differs from baseline BEFORE the run; stop');

% ---------------- sandbox reset and checkout
sh(sprintf('git -C "%s" checkout --force %s', SANDBOX, commit));
sh(sprintf('git -C "%s" clean -fdxq', SANDBOX));
M.commit = strtrim(sh(sprintf('git -C "%s" rev-parse HEAD', SANDBOX)));
M.worktree_status_before = sh(sprintf('git -C "%s" status --porcelain --untracked-files=all', SANDBOX));
assert(isempty(strtrim(M.worktree_status_before)), 'sandbox not clean after reset');

% ---------------- environment
v = ver; M.software = arrayfun(@(x) sprintf('%s %s %s', x.Name, x.Version, x.Release), v, 'UniformOutput', false);
M.matlab_version = version;
[~, py] = system('python --version'); M.python_version = strtrim(py);
[~, pk] = system('python -I -c "import numpy,scipy;print(numpy.__version__,scipy.__version__)"'); M.numpy_scipy = strtrim(pk);
M.host = getenv('COMPUTERNAME');

% ---------------- inputs and parameter snapshot
M.inputs = cellfun(@(p) struct('path', p, 'sha256', sha256file(fullfile(SANDBOX, p))), opts.inputs, 'UniformOutput', false);
M.param_files = {struct('path', 'M1/scripts/shovel_params.m', 'sha256', sha256file(fullfile(SANDBOX, 'M1/scripts/shovel_params.m'))), ...
                 struct('path', 'M1/scripts/shovel_params_wk20.m', 'sha256', sha256file(fullfile(SANDBOX, 'M1/scripts/shovel_params_wk20.m')))};

% ---------------- execution (rev 2, 2026-11-19): the project command runs in a SEPARATE, PLAIN
% process (no restoredefaultpath, no cache redirection, no diary, no evalin in the harness process).
% Rev 1 ran it in-process; 3 of ~10 Simulink runs then hung inside sim() while the same commands ran
% normally in a plain process. The executable is called directly (not the matlab.exe launcher) so the
% timeout kills the process that actually runs. One retry after a timeout, with a sandbox reset.
if ~isfield(opts, 'timeout_s') || isempty(opts.timeout_s), opts.timeout_s = 600; end
TIMEOUT = 'C:\Program Files\Git\usr\bin\timeout.exe';
MATLABX = fullfile(matlabroot, 'bin', 'win64', 'MATLAB.exe');
M.solver = cellfun(@(m) solver_settings(m), opts.models, 'UniformOutput', false);
M.execution_mode = 'separate plain process (harness rev 2)';
M.timeout_s = opts.timeout_s;
if isempty(opts.pythonScript)
    ef = fullfile(runDir, 'repro_entry.m');          % a SCRIPT: runs in the base workspace of the child
    fid = fopen(ef, 'w');
    fprintf(fid, 'cd(''%s'');\naddpath(''%s'');\n', SANDBOX, HARNESS);
    for k = 1:numel(opts.paths), fprintf(fid, 'addpath(''%s'');\n', fullfile(SANDBOX, opts.paths{k})); end
    fprintf(fid, '%s\n', entry);
    fclose(fid);
    childCmd = sprintf('"%s" -batch "addpath(''%s''); repro_entry"', MATLABX, runDir);
else
    childCmd = sprintf('cd /d "%s" && python -I "%s"', SANDBOX, fullfile(SANDBOX, opts.pythonScript));
end
M.child_command = childCmd;
if ~isfield(opts, 'max_attempts') || isempty(opts.max_attempts), opts.max_attempts = 3; end
M.attempts = {}; M.error = ''; t0 = tic;
for attempt = 1:opts.max_attempts
    logk = fullfile(runDir, sprintf('execution_log_attempt%d.txt', attempt));
    ta = tic;
    bat = fullfile(runDir, sprintf('run_attempt%d.bat', attempt));   % avoids cmd.exe quote mangling
    fid = fopen(bat, 'w');
    fprintf(fid, '@echo off\r\ncd /d "%s"\r\n', SANDBOX);
    if isempty(opts.pythonScript)
        fprintf(fid, '"%s" -k 30 %d %s > "%s" 2>&1\r\n', TIMEOUT, opts.timeout_s, childCmd, logk);
    else
        fprintf(fid, '"%s" -k 30 %d python -I "%s" > "%s" 2>&1\r\n', TIMEOUT, opts.timeout_s, fullfile(SANDBOX, opts.pythonScript), logk);
    end
    fprintf(fid, 'exit /b %%ERRORLEVEL%%\r\n');
    fclose(fid);
    rc = system(['"' bat '"']);
    M.attempts{end+1} = struct('attempt', attempt, 'exit_code', rc, 'wall_s', toc(ta), 'log', logk);
    if ~ismember(rc, [124 137]), break; end           % 124 = timed out (TERM), 137 = killed after -k 30
    fprintf(2, '[%s] attempt %d timed out after %d s; resetting sandbox and retrying once\n', runId, attempt, opts.timeout_s);
    sh(sprintf('git -C "%s" checkout --force %s', SANDBOX, M.commit));
    sh(sprintf('git -C "%s" clean -fdxq', SANDBOX));
end
M.elapsed_s = toc(t0);
copyfile(logk, fullfile(runDir, 'execution_log.txt'));
if ismember(rc, [124 137])
    M.error = sprintf('TIMED OUT on all %d attempts (%d s each)', numel(M.attempts), opts.timeout_s);
elseif rc ~= 0
    M.error = sprintf('child process exited with code %d (see execution_log.txt)', rc);
end

% ---------------- collect every file the run created or modified in the sandbox
st = splitlines(sh(sprintf('git -C "%s" status --porcelain --untracked-files=all', SANDBOX)));
M.outputs = {};
for k = 1:numel(st)
    tok = regexp(st{k}, '^(..) (.+)$', 'tokens', 'once');   % do NOT trim: column 1 may be a space
    if isempty(tok), continue; end
    p = strrep(strtrim(tok{2}), '"', '');
    if startsWith(p, 'slprj/') || endsWith(p, '.slxc'), continue; end   % Simulink build cache, not a result
    src = fullfile(SANDBOX, p); dst = fullfile(runDir, 'raw', p);
    if isfile(src)
        if ~isfolder(fileparts(dst)), mkdir(fileparts(dst)); end
        copyfile(src, dst);
        M.outputs{end+1} = struct('path', p, 'git_status', tok{1}, 'sha256', sha256file(dst)); %#ok<AGROW>
    end
end

% ---------------- compare with references taken from Git objects
M.comparisons = {};
for k = 1:size(refs, 1)
    [rc, rp, np] = refs{k, :};
    refFile = fullfile(runDir, 'ref', [rc '__' strrep(rp, '/', '__')]);
    sh(sprintf('git -C "%s" show %s:%s > "%s"', SANDBOX, rc, rp, refFile));
    newFile = fullfile(runDir, 'raw', np);
    if startsWith(np, 're:')                   % 're:<folder>/<regex on file name>': exactly one match
        spec = np(4:end); slash = find(spec == '/', 1, 'last');
        fold = fullfile(runDir, 'raw', spec(1:slash-1)); rx = spec(slash+1:end);
        dd = dir(fold); dd = dd(~[dd.isdir]);
        hit = dd(~cellfun(@isempty, regexp({dd.name}, ['^' rx '$'], 'once')));
        if numel(hit) == 1, newFile = fullfile(hit.folder, hit.name); np = [spec(1:slash) hit.name];
        else, newFile = ''; end
    elseif contains(np, '*')                   % stamped output names: exactly one match required
        dd = dir(newFile); dd = dd(~[dd.isdir]);
        if numel(dd) == 1, newFile = fullfile(dd.folder, dd.name); np = strrep(fullfile(dd.folder, dd.name), [fullfile(runDir, 'raw') filesep], '');
        else, newFile = ''; end
    end
    if ~isfile(newFile)
        M.comparisons{end+1} = struct('ref', [rc ':' rp], 'new', np, 'verdict', 'NOT PRODUCED'); %#ok<AGROW>
        continue
    end
    C = compare_to_reference(newFile, refFile, opts.tol, fullfile(runDir, sprintf('diff_%02d.csv', k)));
    C.ref = [rc ':' rp]; C.new = np;
    M.comparisons{end+1} = C; %#ok<AGROW>
end

% ---------------- sandbox reset and guard (after)
sh(sprintf('git -C "%s" checkout --force %s', SANDBOX, M.commit));
sh(sprintf('git -C "%s" clean -fdxq', SANDBOX));
[g1, gtxt1] = system(sprintf('powershell -NoProfile -File "%s"', fullfile(HARNESS, 'check_original_unchanged.ps1')));
M.guard_after = strtrim(gtxt1);
M.valid = (g1 == 0) && isempty(M.error);
if g1 ~= 0, M.validity_note = 'INVALID: original repository changed during the run'; end

fid = fopen(fullfile(runDir, 'run_manifest.json'), 'w');
fprintf(fid, '%s', jsonencode(M, 'PrettyPrint', true)); fclose(fid);
fprintf('\n[%s] valid=%d  comparisons: ', runId, M.valid);
for k = 1:numel(M.comparisons), fprintf('%s=%s  ', M.comparisons{k}.new, M.comparisons{k}.verdict); end
fprintf('\nmanifest: %s\n', fullfile(runDir, 'run_manifest.json'));
end

function out = sh(cmd)
[s, out] = system(cmd);
if s ~= 0, error('repro:sh', 'command failed (%d): %s\n%s', s, cmd, out); end
end

function h = sha256file(p)
if ~isfile(p), h = 'MISSING'; return; end
md = java.security.MessageDigest.getInstance('SHA-256');
fid = fopen(p, 'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md.update(b); h = sprintf('%02x', typecast(md.digest(), 'uint8'));
end

function s = solver_settings(m)
load_system(m);
names = {'SolverType', 'Solver', 'RelTol', 'AbsTol', 'MaxStep', 'FixedStep', 'StopTime', 'OutputOption', 'OutputTimes', 'Refine'};
s = struct('model', m);
for k = 1:numel(names)
    try, s.(names{k}) = get_param(m, names{k}); catch, s.(names{k}) = 'n/a'; end
end
close_system(m, 0);
end
