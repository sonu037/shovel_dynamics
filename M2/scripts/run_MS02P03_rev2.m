function run_MS02P03_rev2(mode)
%RUN_MS02P03_REV2  Amplitude sweep rev2 (10-1000 kN): vertical force on the
%   original and exact-damping models, horizontal and horizontal+vertical force
%   on the Fxy model; P03 trajectory set, read back and recorded; saddle- and
%   crowd-channel separability of each load direction from a dipper-mass error.
%
%   run_MS02P03_rev2('run')    the frozen run. Refuses a dirty repository,
%                              writes to M2/experiments/03_amplitude_sweep/rev2/.
%   run_MS02P03_rev2('smoke')  same cases and settings, no git gate, writes
%                              nothing into the repository (tempdir only).
%
%   Frozen spec: M2/experiments/03_amplitude_sweep/rev2/SPEC.md.
%   recover_load defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s,
%   omega_F = 2*pi/9, station s = d4 + 1.5). Models are loaded, simulated and
%   closed WITHOUT saving. Structure follows run_MS02P04_rev2.m.

arguments
    mode (1,:) char {mustBeMember(mode, {'run','smoke'})} = 'run'
end
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(repo,'M2','scripts')); addpath(fullfile(repo,'M2','model')); addpath(fullfile(repo,'M1','scripts'));
cache = fullfile(tempdir,'m2_p03_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

[~, head] = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if strcmp(mode,'run')
    [~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
    if ~isempty(strtrim(dirty))
        fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
        error('run_MS02P03_rev2:dirty', 'Repository not clean; commit first.');
    end
    outdir = fullfile(repo,'M2','experiments','03_amplitude_sweep','rev2');
else
    outdir = fullfile(tempdir,'MS02P03_rev2_smoke');
end
if ~isfolder(outdir), mkdir(outdir); end
logf = fopen(fullfile(outdir,'MS02P03_rev2_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('MS02P03 rev2 (%s)  %s\nMATLAB %s\nG0 commit %s\n', mode, char(datetime("now")), version, head);
if strcmp(mode,'run'), say('G0 PASS: repository clean\n'); else, say('G0 skipped (smoke)\n'); end

%% G1 model identity
mO = 'M2_LoadInjection'; mE = 'M2_LoadInjection_ExactDamping'; mF = 'M2_LoadInjection_Fxy';
md.ORIG = local_md5(fullfile(repo,'M2','model',[mO '.slx']));
md.ED   = local_md5(fullfile(repo,'M2','model',[mE '.slx']));
md.FXY  = local_md5(fullfile(repo,'M2','model',[mF '.slx']));
rE = fileread(fullfile(repo,'M2','model',[mE '_BUILD.txt']));
rF = fileread(fullfile(repo,'M2','model',[mF '_BUILD.txt']));
g1 = strcmp(md.ORIG,'f17dcb99da107e28bae416fc79d4f5ec') && strcmp(md.ED,'571cf954b3c76445b9fd5c36b7ced60c') ...
     && strcmp(md.FXY,'0f2f8a8b9ac527bfa58c28401acdb829') ...
     && contains(rE,['MD5 ' md.ORIG]) && contains(rE,['MD5 ' md.ED]) && contains(rF,['MD5 ' md.ORIG]) && contains(rF,['MD5 ' md.FXY]);
say('G1 MD5 ORIG %s | ED %s | FXY %s | receipts name them: %s\n', md.ORIG, md.ED, md.FXY, local_pf(g1));

%% Cases
AMP  = [10 50 100 200 500 1000]*1e3;          % amplitude per component [N], as 2026-09-02
WT   = pi/10; A_d4 = 2; B_d4 = 8.75;          % P03 trajectory (wide stroke, P02 baseline)
% {model tag, Simulink model, force tag, Fy on?, Fx on?}
CASES = {'ORIG',mO,'',1,0; 'ED',mE,'',1,0; 'FXY',mF,'X',0,1; 'FXY',mF,'XY',1,1};
db = 66.322512 - 3800*pi/180;                 % saddle damping rounding [N m/(deg/s)]

g2 = true; RR = struct(); cwd = pwd; cd(tempdir); cleanup = onCleanup(@() cd(cwd));
for k = 1:size(CASES,1)
    mdl = CASES{k,2}; load_system(mdl); mw = get_param(mdl,'ModelWorkspace');
    w0 = mw.getVariable('omega_traj');
    pre = CASES{k,1}; if ~isempty(CASES{k,3}), pre = [pre '_' CASES{k,3}]; end
    for a = 1:numel(AMP)
        Fy0 = CASES{k,4}*AMP(a); Fx0 = CASES{k,5}*AMP(a);
        mw.assignin('omega_traj', WT);
        name = sprintf('%s_%gkN', pre, AMP(a)/1e3);
        R = recover_load('Model',mdl,'Amplitude',Fy0,'Fx0',Fx0, ...
                         'CrowdAmplitude',A_d4,'CrowdBias',B_d4, ...
                         'Save',false,'CaseName',['MS02P03_rev2_' name]);
        R.traj = struct('omega_traj',WT,'omega_traj_readback',mw.getVariable('omega_traj'), ...
            'A_q3_deg',15,'B_q3_deg',45,'A_d4',A_d4,'B_d4',B_d4, ...
            'A_d4_readback',mw.getVariable('A_d4'),'B_d4_readback',mw.getVariable('B_d4'));
        okT = R.traj.omega_traj_readback == WT && R.traj.A_d4_readback == A_d4 && R.traj.B_d4_readback == B_d4;
        R.sep = struct('legacy', local_sep(R, R.trimIdx), ...
                       'periods', local_sep(R, R.t >= R.t(end) - floor((R.t(end)-R.opt.TrimStart)*WT/(2*pi)+1e-9)*2*pi/WT - 1e-9));
        R.run = struct('commit',head,'mode',mode,'model_md5',md.(CASES{k,1}),'Fy0',Fy0,'Fx0',Fx0);
        i = R.trimIdx; fx = max(abs(R.sig.Fx(i))); fy = max(abs(R.sig.Fy(i)));
        ok = okT && local_amp(fx, Fx0) && local_amp(fy, Fy0); g2 = g2 && ok;
        say('G2 %-14s omega_traj %.7f A_d4 %g B_d4 %g read back %s | max|Fy| %.4f kN max|Fx| %.4f kN (requested %g / %g) -> %s\n', ...
            name, R.traj.omega_traj_readback, R.traj.A_d4_readback, R.traj.B_d4_readback, local_pf(okT), ...
            fy/1e3, fx/1e3, Fy0/1e3, Fx0/1e3, local_pf(ok));
        RR.(name) = R;
    end
    mw.assignin('omega_traj', w0);
    close_system(mdl, 0);
end
clear cleanup; cd(cwd);
key = @(pre,a) sprintf('%s_%gkN', pre, AMP(a)/1e3);

%% Predictions (SPEC.md)
P = struct(); kin = {'q3','q3d','q3dd','d4','d4d','d4dd'};
% P1 ORIG reproduces the six 2026-09-02 archives
P1 = true;
for a = 1:numel(AMP)
    R = RR.(key('ORIG',a));
    A = load(fullfile(repo,'M2','experiments','03_amplitude_sweep',sprintf('M2_03_%gkN.mat',AMP(a)/1e3))); A = A.R;
    same = isequal(R.sig.tau3_meas,A.sig.tau3_meas) && isequal(R.sig.e_tau3,A.sig.e_tau3) && isequal(R.sig.q3,A.sig.q3) && isequal(R.sig.d4,A.sig.d4) ...
        && R.q3.slope == A.q3.slope && R.q3.intercept == A.q3.intercept && R.q3.oneMinusR2 == A.q3.oneMinusR2 && R.q3.maxAbsErr == A.q3.maxAbsErr;
    P1 = P1 && same;
    say('P1 %5g kN vs archive M2_03_%gkN: signals and q3 slope/intercept/1-R2/max err identical -> %s\n', AMP(a)/1e3, AMP(a)/1e3, local_pf(same));
end
P.P1 = P1;
% P2 ORIG error is the damping rounding; P4 ED error vs the remainder; ORIG 1/F
P2 = true; P4 = true; rem = zeros(size(AMP)); relO = rem;
for a = 1:numel(AMP)
    O = RR.(key('ORIG',a)); E = RR.(key('ED',a)); i = O.trimIdx;
    err = O.sig.e_tau3(i) - O.sig.ref3(i); dq = db*rad2deg(O.sig.q3d(i));
    chk = abs(max(abs(err)) - O.q3.maxAbsErr);
    rc = abs(corr(err, dq)); rem(a) = min(max(abs(err - dq)), max(abs(err + dq)));
    ok2 = rc >= 0.9999996 && abs(O.q3.intercept/-2.464e-07 - 1) <= 0.01; P2 = P2 && ok2;
    ok4 = E.q3.maxAbsErr <= 2*rem(a) && E.q3.maxAbsErr >= rem(a)/2; P4 = P4 && ok4;
    relO(a) = O.q3.relMaxErr;
    say('P2 %5g kN: corr(err, db*q3dot) %.8f | intercept %.4e N m (pred -2.464e-07 +/- 1 %%) | max err check %.1e -> %s\n', AMP(a)/1e3, rc, O.q3.intercept, chk, local_pf(ok2));
    say('P4 %5g kN: ORIG max err %.6e | remainder %.3e | ED max err %.3e (within x2 of remainder) -> %s\n', AMP(a)/1e3, O.q3.maxAbsErr, rem(a), E.q3.maxAbsErr, local_pf(ok4));
end
pl = polyfit(log(AMP), log(relO), 1); ok = abs(pl(1) + 1) <= 0.01; P4 = P4 && ok;
say('P4 ORIG relative error log-log slope %.5f (pred -1 +/- 0.01) -> %s\n', pl(1), local_pf(ok));
P.P2 = P2; P.P4 = P4;
% P3 linearity on ED, FXY X, FXY XY; P5 kinematics identical in all 24
P3 = true; P5 = true; K0 = RR.(key('ORIG',1));
for pre = {'ED','FXY_X','FXY_XY'}, for a = 1:numel(AMP)
    X = RR.(key(pre{1},a));
    ok = abs(X.q3.slope+1) < 5e-7 && abs(X.d4.slope+1) < 5e-7 && X.q3.maxAbsErr <= 1e-8 && X.d4.maxAbsErr <= 1e-8;
    P3 = P3 && ok;
    say('P3 %-6s %5g kN: slope %.7f %.7f | max err %.3e N m %.3e N | rel %.3e %.3e -> %s\n', pre{1}, AMP(a)/1e3, ...
        X.q3.slope, X.d4.slope, X.q3.maxAbsErr, X.d4.maxAbsErr, X.q3.relMaxErr, X.d4.relMaxErr, local_pf(ok));
end, end
for n = fieldnames(RR)'
    P5 = P5 && all(cellfun(@(k) isequal(RR.(n{1}).sig.(k), K0.sig.(k)), kin));
end
say('P5 kinematics identical in all %d cases -> %s\n', numel(fieldnames(RR)), local_pf(P5));
P.P3 = P3; P.P5 = P5;
% P6-P8 separability (whole period). By P5 every case gives the same values; checked on all.
sp = arrayfun(@(n) RR.(n{1}).sep.periods, fieldnames(RR)');
same = all(arrayfun(@(x) isequal(rmfield(x,'tStart'), rmfield(sp(1),'tStart')), sp));
s = sp(1); sl = K0.sep.legacy;
p4 = load(fullfile(repo,'M2','experiments','04_frequency_sweep','rev2','MS02P04_rev2_summary.mat')); p4 = p4.S.ORIG_W.periods(1);
d6 = max(abs([s.sad_V - p4.one_minus_r_full, s.sad_H - p4.one_minus_abs_rx_full, s.sad_XY - p4.one_minus_abs_rxy_full]));
ok6 = same && d6 <= 1e-12;
say('Separability (whole period, t >= %.1f s, %d samples; identical in all cases %d):\n', s.tStart, s.n, same);
say('   saddle 1-|r|: V %.6g  H %.6g  XY %.6g   (legacy window: %.6g %.6g %.6g)\n', s.sad_V, s.sad_H, s.sad_XY, sl.sad_V, sl.sad_H, sl.sad_XY);
say('   crowd  1-|r|: V %.6g  H %.6g  XY %.6g   (legacy window: %.6g %.6g %.6g)\n', s.crd_V, s.crd_H, s.crd_XY, sl.crd_V, sl.crd_H, sl.crd_XY);
say('P6 saddle equal to P04 rev2 ORIG_W pi/10: max|diff| %.2e (<= 1e-12) -> %s\n', d6, local_pf(ok6));
pc = [2.92629e-05 7.6392e-03 0.941889]; mc = [s.crd_V s.crd_H s.crd_XY];
ok7 = all(abs(mc./pc - 1) <= 2e-5) && s.crd_H >= 200*s.crd_V;
say('P7 crowd vs job 119 %s: max rel diff %.2e (<= 2e-5); H/V %.1f (>= 200) -> %s\n', mat2str(pc,6), max(abs(mc./pc-1)), s.crd_H/s.crd_V, local_pf(ok7));
ok8 = abs(s.detV_rng(1)/11.98-1) <= 1e-3 && abs(s.detV_rng(2)/13.83-1) <= 1e-3 && abs(s.detH_rng(1)/-113.2-1) <= 1e-3 ...
      && abs(s.detH_rng(2)/-60.17-1) <= 1e-3 && s.ratio_min >= 4.3;
say('P8 quasi-static det: V [%.4g %.4g]  H [%.4g %.4g] m^2/s^2 | min per-sample |det_H|/|det_V| %.3f (>= 4.3) | closed-form diff V %.1e H %.1e -> %s\n', ...
    s.detV_rng, s.detH_rng, s.ratio_min, s.cfV, s.cfH, local_pf(ok8));
P.P6 = ok6; P.P7 = ok7; P.P8 = ok8;
% P9 analytic P05 grid
g = K0.params.g; c = K0.params.c;
[Q, D] = ndgrid(deg2rad(-60:1:70), 4.0:0.1:11.0);
s3V = (D + 1.5).*cos(Q); s3H = -(D + 1.5).*sin(Q); sM3 = g*(D + c).*cos(Q); sM4 = g*sin(Q);
dVg = s3V.*sM4 - sM3.*sin(Q); dHg = s3H.*sM4 - sM3.*cos(Q);
cV = max(abs(dVg(:) - 2.82*g*sin(Q(:)).*cos(Q(:)))./max(abs(dVg(:))));
cH = max(abs(dHg(:) + g*((D(:) + c).*cos(Q(:)).^2 + (D(:) + 1.5).*sin(Q(:)).^2))./abs(dHg(:)));
i0 = abs(Q(:,1)) < 1e-12; z0 = max(max(abs(dVg(i0,:))));
[mH, iH] = min(abs(dHg(:)));
ok9 = z0 <= 1e-12 && abs(mH - g*(4 + c)) <= 1e-9 && abs(Q(iH)) < 1e-12 && abs(D(iH) - 4) < 1e-12 && cV <= 1e-12 && cH <= 1e-12;
say('P9 P05 grid: |det_V| on q3 = 0 max %.1e | min |det_H| %.4f at q3 %g deg, d4 %g m (pred g(4-1.32) = %.4f) | closed-form rel diff V %.1e H %.1e -> %s\n', ...
    z0, mH, rad2deg(Q(iH)), D(iH), g*(4 + c), cV, cH, local_pf(ok9));
P.P9 = ok9;

%% Save
for n = fieldnames(RR)', R = RR.(n{1}); save(fullfile(outdir,['MS02P03_rev2_' n{1} '.mat']),'R','-v7.3'); end
S = struct('date',char(datetime("now")),'commit',head,'mode',mode,'matlab',version,'md5',md, ...
    'G1',g1,'G2',g2,'pass',P,'amplitude_N',AMP,'omega_traj',WT,'A_d4',A_d4,'B_d4',B_d4, ...
    'sep_periods',s,'sep_legacy',sl,'remainder_ORIG',rem, ...
    'grid',struct('q3_deg',-60:1:70,'d4',4.0:0.1:11.0,'det_V',dVg,'det_H',dHg));
for pre = {'ORIG','ED','FXY_X','FXY_XY'}
    S.(pre{1}) = struct('maxErr_q3', arrayfun(@(a) RR.(key(pre{1},a)).q3.maxAbsErr, 1:numel(AMP)), ...
        'maxErr_d4', arrayfun(@(a) RR.(key(pre{1},a)).d4.maxAbsErr, 1:numel(AMP)), ...
        'slope_q3', arrayfun(@(a) RR.(key(pre{1},a)).q3.slope, 1:numel(AMP)), ...
        'slope_d4', arrayfun(@(a) RR.(key(pre{1},a)).d4.slope, 1:numel(AMP)), ...
        'relErr_q3', arrayfun(@(a) RR.(key(pre{1},a)).q3.relMaxErr, 1:numel(AMP)), ...
        'relErr_d4', arrayfun(@(a) RR.(key(pre{1},a)).d4.relMaxErr, 1:numel(AMP)), ...
        'intercept_q3', arrayfun(@(a) RR.(key(pre{1},a)).q3.intercept, 1:numel(AMP)));
end
save(fullfile(outdir,'MS02P03_rev2_summary.mat'),'S');
pf = structfun(@local_pf, P, 'UniformOutput', false);
say('SUMMARY G1 %s G2 %s | %s\n', local_pf(g1), local_pf(g2), strjoin(cellfun(@(k) [k ' ' pf.(k)], fieldnames(pf)', 'UniformOutput', false), ' | '));
say('Outputs in %s\n', outdir);
fclose(logf);
end

%% ---------------------------------------------------------------------
function o = local_sep(R, i)
% Load columns of J'F per unit force and dipper-mass columns per kg (SPEC.md table),
% saddle (3) and crowd (4); 1 - |r| (mean-removed Pearson) and quasi-static det.
x = R.sig; g = R.params.g; c = R.params.c;
q3 = x.q3(i); q3d = x.q3d(i); q3dd = x.q3dd(i); d4 = x.d4(i); d4d = x.d4d(i); d4dd = x.d4dd(i);
r = d4 + c; s = d4 + 1.5;
m3 = g*r.*cos(q3) + r.^2.*q3dd + 2*r.*d4d.*q3d;
m4 = d4dd - r.*q3d.^2 + g*sin(q3);
V3 = s.*cos(q3);  V4 = sin(q3);
H3 = -s.*sin(q3); H4 = cos(q3);
om = @(a,b) 1 - abs(corr(a,b));
o = struct('tStart', R.t(find(i,1)), 'n', nnz(i), ...
    'sad_V', om(V3,m3), 'sad_H', om(H3,m3), 'sad_XY', om(V3+H3,m3), ...
    'crd_V', om(V4,m4), 'crd_H', om(H4,m4), 'crd_XY', om(V4+H4,m4));
sM3 = g*r.*cos(q3); sM4 = g*sin(q3);
dV = V3.*sM4 - sM3.*V4; dH = H3.*sM4 - sM3.*H4;
o.detV_rng = [min(dV) max(dV)]; o.detH_rng = [min(dH) max(dH)];
o.ratio_min = min(abs(dH)./abs(dV));
o.cfV = max(abs(dV - 2.82*g*sin(q3).*cos(q3))./abs(dV));
o.cfH = max(abs(dH + g*(r.*cos(q3).^2 + s.*sin(q3).^2))./abs(dH));
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function ok = local_amp(meas, req)
if req == 0, ok = meas == 0; else, ok = abs(meas/req - 1) <= 1e-3; end
end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
