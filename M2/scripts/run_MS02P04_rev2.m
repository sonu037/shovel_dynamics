function run_MS02P04_rev2(mode)
%RUN_MS02P04_REV2  Frequency sweep rev2: both crowd strokes, five trajectory
%   frequencies; vertical force on the original and exact-damping models,
%   horizontal and horizontal+vertical force on the Fxy model; omega_traj and the
%   crowd stroke set, read back and recorded in every result.
%
%   run_MS02P04_rev2('run')    the frozen run. Refuses a dirty repository,
%                              writes to M2/experiments/04_frequency_sweep/rev2/.
%   run_MS02P04_rev2('smoke')  same cases and settings, no git gate, writes
%                              nothing into the repository (tempdir only).
%
%   Frozen spec: M2/experiments/04_frequency_sweep/rev2/SPEC.md.
%   recover_load defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s,
%   100 kN vertical at the bail, omega_F = 2*pi/9). Models are loaded,
%   simulated and closed WITHOUT saving.

arguments
    mode (1,:) char {mustBeMember(mode, {'run','smoke'})} = 'run'
end
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(repo,'M2','scripts')); addpath(fullfile(repo,'M2','model')); addpath(fullfile(repo,'M1','scripts'));
cache = fullfile(tempdir,'m2_p04_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

[~, head] = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if strcmp(mode,'run')
    [~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
    if ~isempty(strtrim(dirty))
        fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
        error('run_MS02P04_rev2:dirty', 'Repository not clean; commit first.');
    end
    outdir = fullfile(repo,'M2','experiments','04_frequency_sweep','rev2');
else
    outdir = fullfile(tempdir,'MS02P04_rev2_smoke');
end
if ~isfolder(outdir), mkdir(outdir); end
logf = fopen(fullfile(outdir,'MS02P04_rev2_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('MS02P04 rev2 (%s)  %s\nMATLAB %s\nG0 commit %s\n', mode, char(datetime("now")), version, head);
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
W   = [pi/10 0.5 0.7 1.0 1.36];                 % omega_traj [rad/s]
wl  = {'0.314','0.500','0.700','1.000','1.360'}; % labels as in the 2026-09-04 files
FAM = struct('tag',{'W','N'}, 'name',{'WIDE','NARROW'}, 'A',{2, 0.27}, 'B',{8.75, 9.77}, ...
             'old',{'M2_04_w','M2_04n_w'});
% force cases per model: {tag, Fy0, Fx0}. ORIG/ED vertical only (as 4 Sep);
% FXY (MS02P02 rev2 copy, exact damping) horizontal alone and horizontal + vertical
MOD = struct('tag',{'ORIG','ED','FXY'}, 'model',{mO, mE, mF}, ...
             'force',{{'',100e3,0}, {'',100e3,0}, {'X',0,100e3; 'XY',100e3,100e3}});
tauF = 0.05; G = @(w) 1./(1+(w*tauF).^2);       % motion-input filter gain (log 2026-09-07)

g2 = true; RR = struct(); cwd = pwd; cd(tempdir); cleanup = onCleanup(@() cd(cwd));
for m = 1:3
    load_system(MOD(m).model); mw = get_param(MOD(m).model,'ModelWorkspace');
    w0 = mw.getVariable('omega_traj');
    for fc = 1:size(MOD(m).force,1)
    Fy0 = MOD(m).force{fc,2}; Fx0 = MOD(m).force{fc,3};
    pre = MOD(m).tag; if ~isempty(MOD(m).force{fc,1}), pre = [pre '_' MOD(m).force{fc,1}]; end
    for f = 1:2
        for j = 1:5
            mw.assignin('omega_traj', W(j));
            okW = mw.getVariable('omega_traj') == W(j);
            name = sprintf('%s_%s_w%s', pre, FAM(f).tag, wl{j});
            R = recover_load('Model',MOD(m).model,'Amplitude',Fy0,'Fx0',Fx0, ...
                             'CrowdAmplitude',FAM(f).A,'CrowdBias',FAM(f).B, ...
                             'Save',false,'CaseName',['MS02P04_rev2_' name]);
            % record what recover_load does not
            R.traj = struct('omega_traj',W(j),'omega_traj_readback',mw.getVariable('omega_traj'), ...
                'A_q3_deg',15,'B_q3_deg',45,'A_d4',FAM(f).A,'B_d4',FAM(f).B, 'family',FAM(f).name, ...
                'filter_tau',tauF,'filter_gain',G(W(j)));
            [wf, Aq, Bq, Ad, Bd] = local_fit(R);
            R.traj.realised = struct('omega_fit',wf,'A_q3_deg',Aq,'B_q3_deg',Bq,'A_d4',Ad,'B_d4',Bd, ...
                'A_q3_over_gain',Aq/G(wf),'A_d4_over_gain',Ad/G(wf));
            R.sens_legacy  = p04_sensitivity_summary(R, W(j), 'legacy');
            R.sens_periods = p04_sensitivity_summary(R, W(j), 'periods');
            R.run = struct('commit',head,'mode',mode,'model_md5',md.(MOD(m).tag),'Fy0',Fy0,'Fx0',Fx0);
            i = R.trimIdx; fx = max(abs(R.sig.Fx(i))); fy = max(abs(R.sig.Fy(i)));
            ok = okW && local_amp(fx, Fx0) && local_amp(fy, Fy0); g2 = g2 && ok;
            say('G2 %-18s omega_traj %.7f read back %s | max|Fy| %.4f kN max|Fx| %.4f kN (requested %g / %g) -> %s\n', ...
                name, W(j), local_pf(okW), fy/1e3, fx/1e3, Fy0/1e3, Fx0/1e3, local_pf(ok));
            RR.(strrep(name,'.','p')) = R;
        end
    end
    end
    mw.assignin('omega_traj', w0);
    close_system(MOD(m).model, 0);
end
clear cleanup; cd(cwd);

%% Predictions (SPEC.md)
P = struct();
% P1 ORIG reproduces the 2026-09-04 archives
P1 = true;
for f = 1:2, for j = 1:5
    R = RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p'));
    A = load(fullfile(repo,'M2','experiments','04_frequency_sweep',[FAM(f).old wl{j} '.mat'])); A = A.R;
    same = isequal(R.sig.tau3_meas,A.sig.tau3_meas) && isequal(R.sig.e_tau3,A.sig.e_tau3) && isequal(R.sig.q3,A.sig.q3) && isequal(R.sig.d4,A.sig.d4) ...
        && R.q3.slope == A.q3.slope && R.q3.oneMinusR2 == A.q3.oneMinusR2 && R.q3.maxAbsErr == A.q3.maxAbsErr;
    P1 = P1 && same;
    say('P1 %s %s vs archive %s%s: signals and q3 metrics identical -> %s\n', FAM(f).name, wl{j}, FAM(f).old, wl{j}, local_pf(same));
end, end
P.P1 = P1;
% P2 legacy-window summaries equal the stored D04 / D04n
sfile = {'M2_04_sweep_wide.mat','D04'; 'M2_04_sweep_narrow.mat','D04n'};
fl = {'R_dyn','R_dyn'; 'r_L_grav','r_L_grav'; 'r_L_inert','r_L_inert'; 'r_L_cor','r_L_cor'; 'r_L_full','r_L_full'; 'd4dot_max','d4dot_max'; 'd4ddot_ss','d4ddot_max'};
P2 = true;
for f = 1:2
    D = load(fullfile(repo,'M2','experiments','04_frequency_sweep',sfile{f,1})); D = D.(sfile{f,2});
    for k = 1:size(fl,1)
        v = arrayfun(@(j) RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p')).sens_legacy.(fl{k,2}), 1:5);
        d = max(abs(v - D.(fl{k,1}))); ok = d <= 1e-12; P2 = P2 && ok;
        say('P2 %s %-10s max|diff| vs stored %.2e -> %s\n', FAM(f).name, fl{k,1}, d, local_pf(ok));
    end
end
P.P2 = P2;
% P3 realised trajectory
P3 = true;
for n = fieldnames(RR)'
    t = RR.(n{1}).traj; r = t.realised;
    ok = abs(r.omega_fit - t.omega_traj) <= 1e-4 && abs(r.A_q3_over_gain/15 - 1) <= 1e-4 && abs(r.A_d4_over_gain/t.A_d4 - 1) <= 1e-4 ...
        && abs(r.B_q3_deg - 45) <= 1e-3 && abs(r.B_d4 - t.B_d4) <= 1e-4;
    P3 = P3 && ok;
    say('P3 %-15s omega fit %.6f | A_q3/G %.5f deg | A_d4/G %.6f m | bias %.4f deg %.5f m -> %s\n', n{1}, r.omega_fit, r.A_q3_over_gain, r.A_d4_over_gain, r.B_q3_deg, r.B_d4, local_pf(ok));
end
P.P3 = P3;
% P4-P6 whole-period statistics (ORIG; ED equal by P8)
pred = (W(5)/W(1))^2 * G(W(5))/G(W(1));
for f = 1:2
    s = arrayfun(@(j) RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p')).sens_periods, 1:5);
    sl = arrayfun(@(j) RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p')).sens_legacy, 1:5);
    rr = s(5).R_dyn/s(1).R_dyn; ok4 = abs(rr/pred - 1) <= 5e-3;
    io = [s.in_over_co]; spread = max(io)/min(io) - 1;
    if f == 1, band = [2.40 2.50]; else, band = [18.0 18.3]; end
    ok5 = all(io >= band(1) & io <= band(2)) && spread < 0.02;
    say('%s whole periods %s | 1-r %s | R_dyn %s | in/co %s\n', FAM(f).name, mat2str([s.nPeriods]), mat2str([s.one_minus_r_full],4), mat2str([s.R_dyn],5), mat2str(io,5));
    say('%s 25 s window       1-r %s | R_dyn %s | in/co %s\n', FAM(f).name, mat2str([sl.one_minus_r_full],4), mat2str([sl.R_dyn],5), mat2str([sl.in_over_co],5));
    say('P4 %s R_dyn(1.36)/R_dyn(pi/10) whole periods %.4f vs predicted %.4f (25 s window %.4f) -> %s\n', FAM(f).name, rr, pred, sl(5).R_dyn/sl(1).R_dyn, local_pf(ok4));
    say('P5 %s in/co in [%g %g], spread %.2f %% -> %s\n', FAM(f).name, band(1), band(2), 100*spread, local_pf(ok5));
    P.(['P4_' FAM(f).tag]) = ok4; P.(['P5_' FAM(f).tag]) = ok5;
    if f == 2
        om = [s.one_minus_r_full];
        ok6 = om(2) < om(1)/10 && om(2) < om(3)/10 && abs(om(5)/8.94e-05 - 1) <= 0.02;
        say('P6 NARROW 1-r dip at 0.5 rad/s (%.3e vs %.3e and %.3e); value at 1.36 %.4e (predicted 8.94e-05 +/- 2 %%) -> %s\n', om(2), om(1), om(3), om(5), local_pf(ok6));
        P.P6 = ok6;
    end
end
% P7 exact damping: recovery error does not grow with omega; P8 kinematics identical
P7 = true; P8 = true; kin = {'q3','q3d','q3dd','d4','d4d','d4dd'};
for f = 1:2
    eO = zeros(1,5); eE = eO;
    for j = 1:5
        O = RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p')); E = RR.(strrep(sprintf('ED_%s_w%s',FAM(f).tag,wl{j}),'.','p'));
        eO(j) = O.q3.maxAbsErr; eE(j) = E.q3.maxAbsErr;
        ok = abs(E.q3.slope+1) < 5e-7 && abs(E.d4.slope+1) < 5e-7 && E.q3.maxAbsErr <= 1e-8;
        P7 = P7 && ok;
        same = all(cellfun(@(k) isequal(O.sig.(k), E.sig.(k)), kin)); P8 = P8 && same;
        say('P7/P8 %s %s: ED slope %.7f %.7f max err %.3e N m %.3e N (ORIG %.3e N m) | kinematics identical %d\n', FAM(f).name, wl{j}, ...
            E.q3.slope, E.d4.slope, E.q3.maxAbsErr, E.d4.maxAbsErr, O.q3.maxAbsErr, same);
    end
    say('    %s max-error growth 1.36 vs pi/10: ORIG %.3f, ED %.3f\n', FAM(f).name, eO(5)/eO(1), eE(5)/eE(1));
    ok = eO(5)/eO(1) >= 4.2 && eO(5)/eO(1) <= 4.4 && eE(5)/eE(1) < 2; P7 = P7 && ok;
end
P.P7 = P7; P.P8 = P8;
say('P7 %s | P8 %s\n', local_pf(P7), local_pf(P8));

% P9 horizontal force recovered at every frequency, both strokes; kinematics as ORIG
P9 = true;
for fc = {'X','XY'}, for f = 1:2, for j = 1:5
    O = RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p'));
    X = RR.(strrep(sprintf('FXY_%s_%s_w%s',fc{1},FAM(f).tag,wl{j}),'.','p'));
    same = all(cellfun(@(k) isequal(O.sig.(k), X.sig.(k)), kin));
    ok = abs(X.q3.slope+1) < 5e-7 && abs(X.d4.slope+1) < 5e-7 && X.q3.maxAbsErr <= 1e-8 && X.d4.maxAbsErr <= 1e-8 && same;
    P9 = P9 && ok;
    say('P9 FXY %-2s %s %s: slope %.7f %.7f | max err %.3e N m %.3e N | kinematics = ORIG %d -> %s\n', fc{1}, FAM(f).name, wl{j}, ...
        X.q3.slope, X.d4.slope, X.q3.maxAbsErr, X.d4.maxAbsErr, same, local_pf(ok));
end, end, end
P.P9 = P9;

% P10 horizontal load is more separable from a mass error than a vertical one (whole periods)
P10 = true;
for f = 1:2
    s = arrayfun(@(j) RR.(strrep(sprintf('ORIG_%s_w%s',FAM(f).tag,wl{j}),'.','p')).sens_periods, 1:5);
    v = [s.one_minus_r_full]; h = [s.one_minus_abs_rx_full]; c = [s.one_minus_abs_rxy_full];
    if f == 1, k = 2.5; else, k = 50; end
    ok = all(h >= k*v) && all(c >= v);
    say('P10 %s 1-|r| vertical %s | horizontal %s | Fx=Fy %s | min ratio horizontal/vertical %.1f (>= %g) -> %s\n', FAM(f).name, ...
        mat2str(v,3), mat2str(h,3), mat2str(c,3), min(h./v), k, local_pf(ok));
    P10 = P10 && ok;
end
P.P10 = P10;

%% Save
for n = fieldnames(RR)', R = RR.(n{1}); save(fullfile(outdir,['MS02P04_rev2_' n{1} '.mat']),'R','-v7.3'); end
S = struct('date',char(datetime("now")),'commit',head,'mode',mode,'matlab',version,'md5',md, ...
    'G1',g1,'G2',g2,'pass',P,'omega_traj',W,'labels',{wl});
for pre = {'ORIG','ED','FXY_X','FXY_XY'}, for f = 1:2
    key = [pre{1} '_' FAM(f).tag];
    S.(key).legacy  = arrayfun(@(j) RR.(strrep(sprintf('%s_w%s',key,wl{j}),'.','p')).sens_legacy, 1:5);
    S.(key).periods = arrayfun(@(j) RR.(strrep(sprintf('%s_w%s',key,wl{j}),'.','p')).sens_periods, 1:5);
    S.(key).maxErr_q3 = arrayfun(@(j) RR.(strrep(sprintf('%s_w%s',key,wl{j}),'.','p')).q3.maxAbsErr, 1:5);
end, end
save(fullfile(outdir,'MS02P04_rev2_summary.mat'),'S');
pf = structfun(@local_pf, P, 'UniformOutput', false);
say('SUMMARY G1 %s G2 %s | %s\n', local_pf(g1), local_pf(g2), strjoin(cellfun(@(k) [k ' ' pf.(k)], fieldnames(pf)', 'UniformOutput', false), ' | '));
say('Outputs in %s\n', outdir);
fclose(logf);
end

%% ---------------------------------------------------------------------
function [w, Aq, Bq, Ad, Bd] = local_fit(R)
% least-squares sinusoid fit to the trimmed q3 (deg) and d4 (m): grid, then refine
i = R.trimIdx; t = R.t(i); q = rad2deg(R.sig.q3(i)); d = R.sig.d4(i);
cost = @(w) norm(q - [ones(size(t)) sin(w*t) cos(w*t)]*([ones(size(t)) sin(w*t) cos(w*t)]\q));
wg = 0.20:0.0005:1.60; c = arrayfun(cost, wg); [~,k] = min(c);
w = fminbnd(cost, wg(max(k-2,1)), wg(min(k+2,end)), optimset('TolX',1e-10));
X = [ones(size(t)) sin(w*t) cos(w*t)];
b = X\q; Aq = hypot(b(2),b(3)); Bq = b(1);
b = X\d; Ad = hypot(b(2),b(3)); Bd = b(1);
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
