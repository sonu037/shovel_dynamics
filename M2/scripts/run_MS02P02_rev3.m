function run_MS02P02_rev3(mode)
%RUN_MS02P02_REV3  Known load rev3: horizontal force with its own frequency and
%   phase (M2_LoadInjection_FxInd), alone and with the vertical force, on the wide
%   and narrow strokes; same-shape negative control; separability of the actual
%   load contribution from a dipper-mass error (reported, not predicted).
%
%   run_MS02P02_rev3('run')    the frozen run. Refuses a dirty repository,
%                              writes to M2/experiments/02_known_load/rev3/.
%   run_MS02P02_rev3('smoke')  same cases and settings, no git gate, writes
%                              nothing into the repository (tempdir only).
%
%   Frozen spec: M2/experiments/02_known_load/rev3/SPEC.md (commit 43b8592).
%   recover_load defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s,
%   omega_F = 2*pi/9, station s = d4 + 1.5). Models are loaded, simulated and
%   closed WITHOUT saving. Structure follows run_MS02P03_rev2.m.

arguments
    mode (1,:) char {mustBeMember(mode, {'run','smoke'})} = 'run'
end
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(repo,'M2','scripts')); addpath(fullfile(repo,'M2','model')); addpath(fullfile(repo,'M1','scripts'));
cache = fullfile(tempdir,'m2_p02r3_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

[~, head] = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if strcmp(mode,'run')
    [~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
    if ~isempty(strtrim(dirty))
        fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
        error('run_MS02P02_rev3:dirty', 'Repository not clean; commit first.');
    end
    outdir = fullfile(repo,'M2','experiments','02_known_load','rev3');
else
    outdir = fullfile(tempdir,'MS02P02_rev3_smoke');
end
if ~isfolder(outdir), mkdir(outdir); end
logf = fopen(fullfile(outdir,'MS02P02_rev3_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('MS02P02 rev3 (%s)  %s\nMATLAB %s\nG0 commit %s\n', mode, char(datetime("now")), version, head);
if strcmp(mode,'run'), say('G0 PASS: repository clean\n'); else, say('G0 skipped (smoke)\n'); end

%% G1 model identity
mI = 'M2_LoadInjection_FxInd'; mF = 'M2_LoadInjection_Fxy';
md.FXIND = local_md5(fullfile(repo,'M2','model',[mI '.slx']));
md.FXY   = local_md5(fullfile(repo,'M2','model',[mF '.slx']));
rI = fileread(fullfile(repo,'M2','model',[mI '_BUILD.txt']));
g1 = strcmp(md.FXIND,'82a781c43d406676067c98714d78d511') && strcmp(md.FXY,'0f2f8a8b9ac527bfa58c28401acdb829') ...
     && contains(rI,['MD5 ' md.FXY]) && contains(rI,['MD5 ' md.FXIND]);
say('G1 MD5 FXIND %s | FXY %s | FXIND receipt names both: %s\n', md.FXIND, md.FXY, local_pf(g1));

%% Cases (SPEC.md table)
F0 = 100e3; wF = 2*pi/9; WT = pi/10;
ST.W = [2 8.75]; ST.N = [0.27 9.77];             % [A_d4 B_d4] wide / narrow
% {name, stroke, Fy on, Fx on, omega_Fx, phi_Fx}
CASES = {'E0','W',1,1,2*pi/9,0;   'E1','W',0,1,pi/9,0;   'E2','W',0,1,2*pi/5,0; ...
         'E3','W',1,1,2*pi/9,pi/2; 'E4','W',1,1,pi/9,pi/2; 'E5','W',1,1,2*pi/5,0; ...
         'N3','N',1,1,2*pi/9,pi/2; 'N4','N',1,1,pi/9,pi/2; 'N5','N',1,1,2*pi/5,0};

g2 = true; RR = struct(); cwd = pwd; cd(tempdir); cleanup = onCleanup(@() cd(cwd));
load_system(mI); mw = get_param(mI,'ModelWorkspace'); w0 = mw.getVariable('omega_traj');
for k = 1:size(CASES,1)
    [name, st, yOn, xOn, wx, px] = CASES{k,:};
    A_d4 = ST.(st)(1); B_d4 = ST.(st)(2); Fy0 = yOn*F0; Fx0 = xOn*F0;
    mw.assignin('omega_traj', WT);
    R = recover_load('Model',mI,'Amplitude',Fy0,'Fx0',Fx0,'Frequency',wF, ...
                     'FxFrequency',wx,'FxPhase',px, ...
                     'CrowdAmplitude',A_d4,'CrowdBias',B_d4, ...
                     'Save',false,'CaseName',['MS02P02_rev3_' name]);
    R.traj = struct('stroke',st,'omega_traj',WT,'omega_traj_readback',mw.getVariable('omega_traj'), ...
        'A_q3_deg',15,'B_q3_deg',45,'A_d4',A_d4,'B_d4',B_d4, ...
        'A_d4_readback',mw.getVariable('A_d4'),'B_d4_readback',mw.getVariable('B_d4'), ...
        'omega_Fx',wx,'omega_Fx_readback',mw.getVariable('omega_Fx'), ...
        'phi_Fx',px,'phi_Fx_readback',mw.getVariable('phi_Fx'));
    T = R.traj;
    okT = T.omega_traj_readback == WT && T.A_d4_readback == A_d4 && T.B_d4_readback == B_d4 ...
          && T.omega_Fx_readback == wx && T.phi_Fx_readback == px;
    t = R.t;
    dFx = local_dev(R.sig.Fx, Fx0, Fx0*sin(wx*t + px)); dFy = local_dev(R.sig.Fy, Fy0, Fy0*sin(wF*t));
    ok = okT && dFx <= 1e-6 && dFy <= 1e-6; g2 = g2 && ok;
    say('G2 %s %s omega_traj %.7f A_d4 %g B_d4 %g omega_Fx %.7f phi_Fx %.7f read back %s | max|Fx - cmd| %.3g N max|Fy - cmd| %.3g N (off: exactly 0) -> %s\n', ...
        name, st, T.omega_traj_readback, T.A_d4_readback, T.B_d4_readback, T.omega_Fx_readback, T.phi_Fx_readback, ...
        local_pf(okT), dFx, dFy, local_pf(ok));
    % Negative control (both components on): Fx replaced by (Fx0/Fy0)*Fy
    if yOn && xOn
        x = R.sig; i = R.trimIdx; Fxn = (Fx0/Fy0)*x.Fy;
        Qt3 = x.s.*(x.Fy.*cos(x.q3) - x.Fx.*sin(x.q3)); Qt4 = x.Fx.*cos(x.q3) + x.Fy.*sin(x.q3);
        Qn3 = x.s.*(x.Fy.*cos(x.q3) - Fxn.*sin(x.q3));  Qn4 = Fxn.*cos(x.q3) + x.Fy.*sin(x.q3);
        R.neg = struct('recompute_diff', max([abs(Qt3 - x.Qq3_pred); abs(Qt4 - x.Qd4_pred)]), ...
            'q3', local_reg(Qn3(i), x.e_tau3(i)), 'd4', local_reg(Qn4(i), x.e_f4(i)), ...
            'q3_true', local_reg(Qt3(i), x.e_tau3(i)), 'd4_true', local_reg(Qt4(i), x.e_f4(i)));
    end
    % Separability of the actual load contribution from a dipper-mass error (reported only)
    nP = floor((t(end) - R.opt.TrimStart)*WT/(2*pi) + 1e-9);
    R.sepQ = local_sepQ(R, t >= t(end) - nP*2*pi/WT - 1e-9);
    R.run = struct('commit',head,'mode',mode,'model_md5',md.FXIND,'Fy0',Fy0,'Fx0',Fx0,'omega_Fx',wx,'phi_Fx',px);
    RR.(name) = R;
end
mw.assignin('omega_traj', w0);
close_system(mI, 0);
clear cleanup; cd(cwd);

%% Predictions (SPEC.md)
P = struct();
% P1 E0 reproduces P02 rev2 case D
D = load(fullfile(repo,'M2','experiments','02_known_load','rev2','MS02P02_rev2_D.mat')); D = D.R; E0 = RR.E0;
fl = {'tau3_meas','e_tau3','f4_meas','e_f4','q3','d4','Fx','Fy'};
dd = cellfun(@(f) max(abs(E0.sig.(f)(:) - D.sig.(f)(:))), fl);
P.P1 = all(cellfun(@(f) isequal(E0.sig.(f), D.sig.(f)), fl));
say('P1 E0 vs rev2/MS02P02_rev2_D.mat: max diff %s (%s) -> %s\n', mat2str(dd,3), strjoin(fl,' '), local_pf(P.P1));
% P2 slope -1, max error; P3 lag
P2 = true; P3 = true; nanCases = {'E4','E5','N4','N5'};
for k = 1:size(CASES,1)
    X = RR.(CASES{k,1});
    ok = abs(X.q3.slope+1) < 5e-7 && abs(X.d4.slope+1) < 5e-7 && X.q3.maxAbsErr <= 1e-8 && X.d4.maxAbsErr <= 1e-8;
    P2 = P2 && ok;
    wantNaN = ismember(CASES{k,1}, nanCases);
    isN = isnan(X.q3.impliedLag_s) && isnan(X.d4.impliedLag_s);
    isF = isfinite(X.q3.impliedLag_s) && isfinite(X.d4.impliedLag_s);
    ok3 = (wantNaN && isN) || (~wantNaN && isF); P3 = P3 && ok3;
    say('P2 %s: slope %.7f %.7f | max err %.3e N m %.3e N | rel %.3e %.3e -> %s\n', CASES{k,1}, ...
        X.q3.slope, X.d4.slope, X.q3.maxAbsErr, X.d4.maxAbsErr, X.q3.relMaxErr, X.d4.relMaxErr, local_pf(ok));
    say('P3 %s: implied lag %g %g s (expect %s) -> %s\n', CASES{k,1}, X.q3.impliedLag_s, X.d4.impliedLag_s, ...
        local_ifelse(wantNaN,'NaN','a number'), local_pf(ok3));
end
P.P2 = P2; P.P3 = P3;
% P4 negative control
P4 = true;
for c = {'E0','E3','E4','E5','N3','N4','N5'}
    G = RR.(c{1}).neg;
    if strcmp(c{1},'E0')
        ok = abs(G.q3.oneMinusR2 - G.q3_true.oneMinusR2) <= 1e-15 && abs(G.d4.oneMinusR2 - G.d4_true.oneMinusR2) <= 1e-15;
        crit = 'same-shape = true reference (|diff| <= 1e-15)';
    else
        ok = G.q3.oneMinusR2 > 1e-2; crit = 'saddle 1-R2 > 1e-2';
    end
    P4 = P4 && ok;
    say('P4 %s: same-shape reference 1-R2 saddle %.4g crowd %.4g slope %.4f %.4f | true reference 1-R2 %.3g %.3g | recompute diff %.1e | %s -> %s\n', ...
        c{1}, G.q3.oneMinusR2, G.d4.oneMinusR2, G.q3.slope, G.d4.slope, G.q3_true.oneMinusR2, G.d4_true.oneMinusR2, ...
        G.recompute_diff, crit, local_pf(ok));
end
P.P4 = P4;
% P5 kinematics identical within each stroke
kin = {'q3','q3d','q3dd','d4','d4d','d4dd'}; P5 = true;
for st = {'W','N'}
    nm = CASES(strcmp(CASES(:,2),st{1}),1); K0 = RR.(nm{1});
    okS = all(cellfun(@(n) all(cellfun(@(f) isequal(RR.(n).sig.(f), K0.sig.(f)), kin)), nm));
    P5 = P5 && okS;
    say('P5 stroke %s: kinematics identical in %d cases -> %s\n', st{1}, numel(nm), local_pf(okS));
end
P.P5 = P5;
% Reported: separability of the actual load contribution
say('Reported (no prediction): 1-|r| of J''F(t) with the dipper-mass column, last whole trajectory period\n');
for k = 1:size(CASES,1)
    q = RR.(CASES{k,1}).sepQ;
    say('   %s: saddle %.6g  crowd %.6g  (t >= %.2f s, %d samples)\n', CASES{k,1}, q.sad, q.crd, q.tStart, q.n);
end

%% Save
for n = fieldnames(RR)', R = RR.(n{1}); save(fullfile(outdir,['MS02P02_rev3_' n{1} '.mat']),'R','-v7.3'); end
S = struct('date',char(datetime("now")),'commit',head,'mode',mode,'matlab',version,'md5',md, ...
    'G1',g1,'G2',g2,'pass',P,'cases',{CASES},'F0',F0,'omega_F',wF,'omega_traj',WT,'strokes',ST, ...
    'P1_maxdiff',dd);
for k = 1:size(CASES,1)
    X = RR.(CASES{k,1});
    S.(CASES{k,1}) = struct('maxErr_q3',X.q3.maxAbsErr,'maxErr_d4',X.d4.maxAbsErr, ...
        'slope_q3',X.q3.slope,'slope_d4',X.d4.slope,'relErr_q3',X.q3.relMaxErr,'relErr_d4',X.d4.relMaxErr, ...
        'lag_q3',X.q3.impliedLag_s,'lag_d4',X.d4.impliedLag_s,'sepQ',X.sepQ);
    if isfield(X,'neg'), S.(CASES{k,1}).neg = X.neg; end
end
save(fullfile(outdir,'MS02P02_rev3_summary.mat'),'S');
pf = structfun(@local_pf, P, 'UniformOutput', false);
say('SUMMARY G1 %s G2 %s | %s\n', local_pf(g1), local_pf(g2), strjoin(cellfun(@(k) [k ' ' pf.(k)], fieldnames(pf)', 'UniformOutput', false), ' | '));
say('Outputs in %s\n', outdir);
fclose(logf);
end

%% ---------------------------------------------------------------------
function d = local_dev(meas, amp, cmd)
% Max |logged - commanded| over all samples; an "off" component must be exactly 0.
if amp == 0, if all(meas == 0), d = 0; else, d = Inf; end
else, d = max(abs(meas(:) - cmd(:)));
end
end
function m = local_reg(Q, e)
% Same regression as recover_load local_metrics.
pf = polyfit(Q, e, 1); fit = polyval(pf, Q);
m = struct('slope',pf(1),'intercept',pf(2),'oneMinusR2',sum((e - fit).^2)/sum((e - mean(e)).^2));
end
function o = local_sepQ(R, i)
% 1 - |r| between the actual load contribution J'F(t) and the dipper-mass column
% (m3, m4 as in run_MS02P03_rev2 local_sep), mean-removed Pearson.
x = R.sig; g = R.params.g; c = R.params.c;
q3 = x.q3(i); q3d = x.q3d(i); q3dd = x.q3dd(i); d4 = x.d4(i); d4d = x.d4d(i); d4dd = x.d4dd(i);
r = d4 + c;
m3 = g*r.*cos(q3) + r.^2.*q3dd + 2*r.*d4d.*q3d;
m4 = d4dd - r.*q3d.^2 + g*sin(q3);
o = struct('tStart', R.t(find(i,1)), 'n', nnz(i), ...
    'sad', 1 - abs(corr(x.Qq3_pred(i), m3)), 'crd', 1 - abs(corr(x.Qd4_pred(i), m4)));
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function s = local_ifelse(b, a, c), if b, s = a; else, s = c; end, end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
