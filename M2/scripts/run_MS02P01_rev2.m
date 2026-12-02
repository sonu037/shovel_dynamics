%% RUN_MS02P01_REV2  Zero-force floor with original and exact damping.
%  Frozen spec: M2/experiments/01_zero_force/rev2/SPEC.md. Refuses to run from
%  a dirty repository. Models are loaded, simulated and closed WITHOUT saving.

repo   = fileparts(fileparts(fileparts(mfilename('fullpath'))));
outdir = fullfile(repo,'M2','experiments','01_zero_force','rev2');
addpath(fullfile(repo,'M2','scripts')); addpath(fullfile(repo,'M2','model'));
addpath(fullfile(repo,'M1','scripts'));
cache = fullfile(tempdir,'m2_p01_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

%% G0 clean repository - BEFORE any file is written
[~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
[~, head]  = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if ~isempty(strtrim(dirty))
    fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
    error('run_MS02P01_rev2:dirty', 'Repository not clean; commit first.');
end
logf = fopen(fullfile(outdir,'MS02P01_rev2_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('MS02P01 rev2  %s\nMATLAB %s\nG0 commit %s\nG0 PASS: repository clean\n', ...
    char(datetime("now")), version, head);

%% G1 MD5
mA = 'M2_LoadInjection'; mB = 'M2_LoadInjection_ExactDamping';
fA = fullfile(repo,'M2','model',[mA '.slx']); fB = fullfile(repo,'M2','model',[mB '.slx']);
md5A = local_md5(fA); md5B = local_md5(fB);
rc = fileread(fullfile(repo,'M2','model',[mB '_BUILD.txt']));
g1 = contains(rc, ['MD5 ' md5A]) && contains(rc, ['MD5 ' md5B]);
say('G1 MD5 %s = %s\nG1 MD5 %s = %s\nG1 receipt matches both: %s\n', mA, md5A, mB, md5B, local_pf(g1));

%% G2 damping read-back, other revolute parameters equal
load_system(fA); load_system(fB);
rjA = local_rev(mA); rjB = local_rev(mB);
dA = get_param(rjA,'DampingCoefficient'); dB = get_param(rjB,'DampingCoefficient');
dpA = get_param(rjA,'DialogParameters'); fn = fieldnames(dpA); same = true; diffs = {};
for k = 1:numel(fn)
    if strcmp(fn{k},'DampingCoefficient'), continue, end
    try
        if ~isequal(get_param(rjA,fn{k}), get_param(rjB,fn{k})), same = false; diffs{end+1} = fn{k}; end %#ok<AGROW>
    catch
    end
end
g2 = strcmp(dA,'66.322512') && strcmp(dB,'3800*pi/180') && same;
say('G2 damping A "%s", B "%s"; other revolute parameters equal: %d %s -> %s\n', ...
    dA, dB, same, strjoin(diffs,','), local_pf(g2));

%% Cases
db  = 66.322512 - 3800*pi/180;
ref = load(fullfile(repo,'M2','experiments','01_zero_force','M2_null.mat')); ref = ref.R;
cwd = pwd; cd(tempdir);                      % recover_load runs here; it saves nothing (Save=false)
RA = recover_load('Amplitude',0,'Model',mA,'Save',false,'CaseName','MS02P01_rev2_A');
RB = recover_load('Amplitude',0,'Model',mB,'Save',false,'CaseName','MS02P01_rev2_B');
cd(cwd); close_system(mA,0); close_system(mB,0);
[cA, eA] = local_sig(RA, db); [cB, eB] = local_sig(RB, db);

A1 = RA.q3.maxAbsResidual == ref.q3.maxAbsResidual && RA.d4.maxAbsResidual == ref.d4.maxAbsResidual;
A2 = cA > 0.99999 && eA <= 1e-8;
B1 = RB.q3.maxAbsResidual <= 1e-8;
B2 = cB < 0.5;
B3 = RB.d4.maxAbsResidual <= 10*RA.d4.maxAbsResidual && RB.d4.maxAbsResidual >= RA.d4.maxAbsResidual/10;

say('A  max|e3| %.6e (archive %.6e)  max|e4| %.6e (archive %.6e) -> A1 %s\n', ...
    RA.q3.maxAbsResidual, ref.q3.maxAbsResidual, RA.d4.maxAbsResidual, ref.d4.maxAbsResidual, local_pf(A1));
say('A  corr(e3,pred) %.8f  max|e3-pred| %.3e N m -> A2 %s\n', cA, eA, local_pf(A2));
say('B  max|e3| %.6e N m (rms %.3e; %.0fx below A) -> B1 %s\n', RB.q3.maxAbsResidual, ...
    RB.q3.rmsResidual, RA.q3.maxAbsResidual/RB.q3.maxAbsResidual, local_pf(B1));
say('B  corr(e3,pred) %.4f -> B2 %s\n', cB, local_pf(B2));
say('B  max|e4| %.6e N (A %.6e) -> B3 %s\n', RB.d4.maxAbsResidual, RA.d4.maxAbsResidual, local_pf(B3));
say('B  relative q3 floor %.3e (A %.3e)\n', RB.q3.relFloor, RA.q3.relFloor);

R = RA; save(fullfile(outdir,'MS02P01_rev2_A.mat'),'R','-v7.3');
R = RB; save(fullfile(outdir,'MS02P01_rev2_B.mat'),'R','-v7.3');
S = struct('date',char(datetime("now")),'commit',head,'matlab',version,'md5A',md5A,'md5B',md5B, ...
    'dampA',dA,'dampB',dB,'delta_b',db,'G1',g1,'G2',g2, ...
    'pass',struct('A1',A1,'A2',A2,'B1',B1,'B2',B2,'B3',B3), ...
    'corrA',cA,'corrB',cB,'maxPredErrA',eA, ...
    'floorA',[RA.q3.maxAbsResidual RA.d4.maxAbsResidual],'floorB',[RB.q3.maxAbsResidual RB.d4.maxAbsResidual]);
save(fullfile(outdir,'MS02P01_rev2_summary.mat'),'S');
say('SUMMARY G1 %s G2 %s | A1 %s A2 %s | B1 %s B2 %s B3 %s\n', local_pf(g1), local_pf(g2), ...
    local_pf(A1), local_pf(A2), local_pf(B1), local_pf(B2), local_pf(B3));
fclose(logf);

%% ---------------------------------------------------------------------
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function rj = local_rev(mdl)
rj = find_system(mdl,'LookUnderMasks','all','FollowLinks','on','Regexp','on','ReferenceBlock','Revolute Joint$');
assert(numel(rj)==1, 'expected one revolute joint in %s', mdl); rj = rj{1};
end
function [c, emax] = local_sig(R, db)
i = R.trimIdx; e = R.sig.e_tau3(i); pred = db * R.sig.q3d(i) * 180/pi;
c = corr(e, pred); emax = max(abs(e - pred));
end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
