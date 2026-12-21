function R = run_MS02_HLOAD(varargin)
%RUN_MS02_HLOAD  MS02-HLOAD: the MS02P08B closed-loop plant with a horizontal bail force.
%
%   Spec: M2/experiments/08_held_out/hload/SPEC.md (gates, predictions and tolerances are fixed
%   there and copied here; do not edit after seeing results).
%
%   Plant:      M2/model/M2_TorqueDriven_Validation_Fx.slx (build_M2_TorqueDriven_Validation_Fx.m):
%               the P08B torque-driven plant with Fx added; truth = Rasuli 2014 Table II.
%   Baseline:   the unchanged run_MS02P08B_simscape.m on the unchanged P08B plant (Save false).
%   Measured:   drive torque/force (controller output), sensed q, qdot, qddot; logged [Fx Fy].
%   Estimators: S  saddle only (P08B):  Fy_S = (tau3_model - tau3_cmd) / (s cos q3)
%               T  two channels:        R3 = tau3_model - tau3_cmd, R4 = f4_model - f4_cmd,
%                                       Fy_T = cos q3 R3/s + sin q3 R4,  Fx_T = -sin q3 R3/s + cos q3 R4
%               each with the values none, Md +5 %, Izz +10 %, c +0.05 m, all (P08B sizes).
%   Runs:       motions E0, E1 (P08B) x loads V (P08B), XY (Fx shape of MS02P02 rev3 E4),
%               X (Fx shape of MS02P02 rev3 E1); 65 s, window t >= 5 s (18,001 samples at 300 Hz).
%
%   USAGE (MATLAB Online, from an empty temporary folder; spec "Steps after approval"):
%     run_MS02_HLOAD('SmokeTest', true)   % 2 s of E0 V and E0 XY; gates G0, H0, G3, G4, H1; saves nothing
%     R = run_MS02_HLOAD;                 % full run; writes MS02_HLOAD_results.mat in the spec folder
%
%   Project: IIT/SRIC/R/AEH/2026/104 (CMPDI MT-189). Drafted 2026-12-21 without MATLAB; the smoke
%   check on MATLAB Online is its first run.

    p = inputParser;
    addParameter(p, 'SmokeTest', false, @islogical);
    parse(p, varargin{:});
    o = p.Results;

    here    = fileparts(mfilename('fullpath'));
    root    = fileparts(fileparts(here));
    mdl     = 'M2_TorqueDriven_Validation_Fx';
    mdlFile = fullfile(root, 'M2', 'model', [mdl '.slx']);
    rcpt    = fullfile(root, 'M2', 'model', [mdl '_BUILD.txt']);
    srcFile = fullfile(root, 'M2', 'model', 'M2_TorqueDriven_Validation.slx');
    outDir  = fullfile(root, 'M2', 'experiments', '08_held_out', 'hload');
    outFile = fullfile(outDir, 'MS02_HLOAD_results.mat');
    stampUTC = char(datetime('now', 'TimeZone', 'UTC', 'Format', 'yyyyMMdd_HHmmss'));

    % ---------------- A0: provenance, before anything is simulated
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root));
    [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
    commit = strtrim(commit); if s1 ~= 0, commit = 'UNKNOWN'; end
    dirty  = (s2 ~= 0) || ~isempty(strtrim(st));
    fprintf('MS02-HLOAD  %s UTC  commit %s  clean %d  smoke %d\n', stampUTC, commit, ~dirty, o.SmokeTest);
    fprintf('MATLAB %s\n', version);
    A0 = ~dirty && s1 == 0;
    if ~A0 && ~o.SmokeTest
        error('HLOAD:dirty', 'Repository not clean at %s; the full run needs the clean lock commit.\n%s', commit, strtrim(st));
    end
    if ~o.SmokeTest && isfile(outFile)
        error('HLOAD:exists', 'Refusing to overwrite %s', outFile);
    end

    % ---------------- A1: input files
    EXP.src     = '902455804eb0efb7f6f341e74b52bc7b';   % M2_TorqueDriven_Validation.slx (P08B receipt)
    EXP.p08b    = '5149809b39da9edd274211bb7da5fa44';   % run_MS02P08B_simscape.m, git blob (LF)
    EXP.builder = 'f038da04baf803d166306d88dd7ef350';   % build_M2_TorqueDriven_Validation_Fx.m, git blob (LF)
    rc = fileread(rcpt);
    tokS = regexp(rc, 'Source:\s+M2/model/M2_TorqueDriven_Validation\.slx\s+MD5 ([0-9a-f]{32})', 'tokens', 'once');
    tokO = regexp(rc, 'Output:\s+M2/model/M2_TorqueDriven_Validation_Fx\.slx\s+MD5 ([0-9a-f]{32})', 'tokens', 'once');
    assert(~isempty(tokS) && ~isempty(tokO), 'HLOAD:receipt', 'Build receipt does not name source and output MD5s.');
    md = struct('src', local_md5(srcFile), 'copy', local_md5(mdlFile), ...
        'p08b', local_md5(fullfile(here, 'run_MS02P08B_simscape.m')), ...
        'builder', local_md5(fullfile(here, 'build_M2_TorqueDriven_Validation_Fx.m')), ...
        'receipt_src', tokS{1}, 'receipt_copy', tokO{1});
    A1 = strcmp(md.src, EXP.src) && strcmp(md.receipt_src, EXP.src) && strcmp(md.copy, md.receipt_copy) && ...
         strcmp(md.p08b, EXP.p08b) && strcmp(md.builder, EXP.builder);
    fprintf('A1 MD5: source %s, copy %s (receipt %s), P08B script %s, builder %s -> %s\n', ...
        md.src, md.copy, md.receipt_copy, md.p08b, md.builder, pf(A1));
    if ~A1, error('HLOAD:A1', 'Input MD5 check failed; nothing simulated.'); end

    % ---------------- constants (MS02P08B_SPEC.md; run_MS02P08B_simscape.m lines 84 to 97)
    T = struct('Md',54300, 'c',-1.32, 'Izz',287900, 'fv3',3800, 'fc3',340, ...
               'fv4',1473, 'fc4',480, 'g',9.80665, 'x_ref',1.5, 'eps_c',1e-3);
    PN = {'none','Md','Izz','c','all'};
    for i = 1:numel(PN), P.(PN{i}) = T; end
    P.Md.Md = 1.05*T.Md; P.Izz.Izz = 1.10*T.Izz; P.c.c = T.c + 0.05;
    P.all.Md = 1.05*T.Md; P.all.Izz = 1.10*T.Izz; P.all.c = T.c + 0.05;
    F0 = 100e3; omega_F = 2*pi/9;
    T_stop = 65; T_trim = 5; Ts_log = 1/300;
    if o.SmokeTest, T_stop = 2; T_trim = 0.5; end
    CASES.E0 = struct('name','E0', 'q3B_deg',45,  'q3A_deg',15, 'd4B',8.75,  'd4A',2.0,   'w',pi/10);
    CASES.E1 = struct('name','E1', 'q3B_deg',-12, 'q3A_deg',9,  'd4B',7.325, 'd4A',0.275, 'w',0.51);
    LOADS.V  = struct('name','V',  'F0_y',F0, 'F0_x',0,  'omega_Fx',pi/9, 'phi_Fx',0);
    LOADS.XY = struct('name','XY', 'F0_y',F0, 'F0_x',F0, 'omega_Fx',pi/9, 'phi_Fx',pi/2);
    LOADS.X  = struct('name','X',  'F0_y',0,  'F0_x',F0, 'omega_Fx',pi/9, 'phi_Fx',0);
    TOL = struct('force',5e-3, 'q3mid_deg',0.5, 'd4mid_m',0.02, 'halfrange',0.05, ...
                 'wiring',1e-6, 'identity',1e-6, 'forcelog',1e-6, 'equiv',1e-6, 'grid',1e-9, ...
                 'S_identity_N',1, 'pred_kN',5e-3, 'loadfree_kN',2e-3, 'addendum_kN',1e-3);
    PRED = local_predictions();

    % ---------------- G0 and H0: read back the copy
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(mdlFile);
    RB = local_readback(mdl);
    G0 = abs(RB.Md-T.Md) <= 1e-9*T.Md && abs(RB.c-T.c) <= 1e-9 && abs(RB.Izz-T.Izz) <= 1e-9*T.Izz && ...
         abs(RB.fv3-T.fv3) <= 1e-4*T.fv3 && abs(RB.fv4-T.fv4) <= 1e-9*T.fv4 && ...
         abs(RB.fc3-T.fc3) <= 1e-12 && abs(RB.fc4-T.fc4) <= 1e-12 && ...
         abs(RB.g-T.g) <= 1e-12 && abs(RB.eps3-T.eps_c) <= 1e-15 && abs(RB.eps4-T.eps_c) <= 1e-15 && ...
         RB.torqueInput && isempty(RB.wsVars);
    fprintf('G0 plant read-back: Md %.1f  c %.4f  Izz %.1f  fv3 %.4f  fv4 %.1f  fc3 %.1f  fc4 %.1f  g %.5f  -> %s\n', ...
        RB.Md, RB.c, RB.Izz, RB.fv3, RB.fv4, RB.fc3, RB.fc4, RB.g, pf(G0));
    H0 = RB.forceVector && RB.fxSine && RB.outF2;
    fprintf('H0 force path: EnableForce on, EnableForceY off, World %d | Sine Wave Fx F0_x, omega_Fx, phi_Fx %d | outF <- outF Mux %d -> %s\n', ...
        RB.forceVector, RB.fxSine, RB.outF2, pf(H0));

    % ---------------- baseline: unchanged P08B script on the unchanged P08B plant
    fprintf('\n--- Baseline: run_MS02P08B_simscape (unchanged), Save false ---\n');
    if o.SmokeTest
        B = run_MS02P08B_simscape('SmokeTest', true, 'Save', false, 'Cases', {'E0'});
    else
        B = run_MS02P08B_simscape('Save', false, 'RequireClean', true);
    end
    B0 = B.meta.allPass;
    fprintf('B0 baseline P08B gates (its own OVERALL) -> %s\n', pf(B0));

    % ---------------- runs on the copy
    if o.SmokeTest
        RUNS = {'E0','V'; 'E0','XY'};
    else
        RUNS = {'E0','V'; 'E0','XY'; 'E0','X'; 'E1','V'; 'E1','XY'; 'E1','X'};
    end
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(mdlFile);
    R = struct('meta',[], 'md5',md, 'readback',RB, 'truth',T, 'params',P, 'tol',TOL, 'pred',PRED, 'runs',[]);
    allPass = A0 && A1 && G0 && H0 && B0;
    for i = 1:size(RUNS,1)
        cs = CASES.(RUNS{i,1}); L = LOADS.(RUNS{i,2}); id = [cs.name '_' L.name];
        fprintf('\n=== %s: motion %s (q3 %+g +/- %g deg, d4 %g +/- %g m, omega %.3f rad/s); load %s (Fy %g kN, Fx %g kN at %.4f rad/s, phase %.4f) ===\n', ...
            id, cs.name, cs.q3B_deg, cs.q3A_deg, cs.d4B, cs.d4A, cs.w, L.name, L.F0_y/1e3, L.F0_x/1e3, L.omega_Fx, L.phi_Fx);
        S = local_simulate(mdl, cs, T, L, omega_F, T_stop, Ts_log);
        C = local_evaluate(S, cs, L, T, P, PN, omega_F, T_trim, TOL, o.SmokeTest);
        if strcmp(L.name, 'V')
            C.H1 = local_equivalence(S, B.cases.(cs.name).signals, TOL);
            C.pass = C.pass && C.H1.pass;
        end
        if ~o.SmokeTest
            C.pred = local_check_predictions(C, id, PRED, TOL, PN);
            if strcmp(L.name, 'V')
                C.addendum = local_check_addendum(C, cs.name, PRED, TOL, PN);
            end
        end
        R.runs.(id) = C;
        allPass = allPass && C.pass;
    end
    close_system(mdl, 0);
    if ~o.SmokeTest
        R.loadfree = local_check_loadfree(R.runs, PN, TOL);
    end

    fprintf('\nGATES OVERALL: %s%s\n', pf(allPass), ternary(o.SmokeTest, '  (smoke test: G1, G2 and predictions not evaluated)', ''));
    R.meta = struct('stampUTC',stampUTC, 'commit',commit, 'dirty',dirty, 'matlab',version, ...
        'smoke',o.SmokeTest, 'F0',F0, 'omega_F',omega_F, 'T_stop',T_stop, 'T_trim',T_trim, 'Ts_log',Ts_log, ...
        'gatesPass',allPass, 'spec','M2/experiments/08_held_out/hload/SPEC.md', ...
        'baseline_meta',B.meta);
    if ~o.SmokeTest
        if ~isfolder(outDir), mkdir(outDir); end
        if isfile(outFile), error('HLOAD:exists', 'Refusing to overwrite %s', outFile); end
        save(outFile, 'R', '-v7.3');
        fprintf('Saved %s  (MD5 %s)\n', outFile, local_md5(outFile));
    end
end

% =====================================================================================
function S = local_simulate(mdl, cs, T, L, omega_F, T_stop, Ts_log)
% As run_MS02P08B_simscape.m local_simulate, with the horizontal-force variables added.
    q3B = deg2rad(cs.q3B_deg); q3A = deg2rad(cs.q3A_deg);
    wc = 15;
    J3 = T.Izz + T.Md*(cs.d4B + T.c)^2;
    Kp3 = J3*wc^2;   Kd3 = 2*J3*wc;   Ki3 = Kp3*wc/4;
    Kp4 = T.Md*wc^2; Kd4 = 2*T.Md*wc; Ki4 = Kp4*wc/4;
    I3_0 = T.Md*T.g*(cs.d4B + T.c)*cos(q3B)/Ki3;
    I4_0 = T.Md*T.g*sin(q3B)/Ki4;
    V = struct('q3_B',q3B, 'q3_A',q3A, 'd4_B',cs.d4B, 'd4_A',cs.d4A, 'omega_traj',cs.w, ...
        'F0_y',L.F0_y, 'F0_x',L.F0_x, 'omega_F',omega_F, 'omega_Fx',L.omega_Fx, 'phi_Fx',L.phi_Fx, ...
        'q3_0_deg',cs.q3B_deg, 'q3d_0_degps',cs.q3A_deg*cs.w, 'd4_0',cs.d4B, 'd4d_0',cs.d4A*cs.w, ...
        'Kp3',Kp3, 'Kd3',Kd3, 'Ki3',Ki3, 'Kp4',Kp4, 'Kd4',Kd4, 'Ki4',Ki4, ...
        'I3_0',I3_0, 'I4_0',I4_0, 'Ts_log',Ts_log, 'T_stop',T_stop);
    in = Simulink.SimulationInput(mdl);
    fn = fieldnames(V);
    for k = 1:numel(fn), in = in.setVariable(fn{k}, V.(fn{k})); end
    in = in.setModelParameter('StopTime', num2str(T_stop));
    t0 = tic;
    out = sim(in);
    if ~isempty(out.ErrorMessage), error('HLOAD:sim', '%s', out.ErrorMessage); end
    fprintf('   simulated %.1f s in %.1f s wall time\n', T_stop, toc(t0));
    names = {'q_3','q_3_dot','q_3_ddot','d_4','d_4_dot','d_4_ddot','tau_3','f_4', ...
             'tau3_cmd','tau3_coul','f4_cmd','f4_coul','q3_ref','d4_ref'};
    for k = 1:numel(names)
        [t, x] = local_sig(out, names{k}, 1);
        if k == 1
            S.t = t;
        elseif numel(t) ~= numel(S.t) || max(abs(t - S.t)) > 1e-9
            error('HLOAD:time', 'Signal %s is not on the common Ts_log grid.', names{k});
        end
        S.(names{k}) = x;
    end
    [t, F] = local_sig(out, 'outF', 2);
    if numel(t) ~= numel(S.t) || max(abs(t - S.t)) > 1e-9
        error('HLOAD:time', 'outF is not on the common Ts_log grid.');
    end
    S.Fx = F(:,1); S.Fy = F(:,2);
    S.vars = V;
end

function C = local_evaluate(S, cs, L, T, P, PN, omega_F, T_trim, TOL, smoke)
    k  = S.t >= T_trim;
    t  = S.t(k);
    q  = S.q_3(k);  qd = S.q_3_dot(k);  qdd = S.q_3_ddot(k);
    d  = S.d_4(k);  dd = S.d_4_dot(k);  ddd = S.d_4_ddot(k);
    t3 = S.tau3_cmd(k); f4 = S.f4_cmd(k);
    Fx = S.Fx(k); Fy = S.Fy(k);
    s  = d + T.x_ref;
    Q3 = s.*(Fy.*cos(q) - Fx.*sin(q));                  % recover_load.m:211, M2_README
    Q4 = Fx.*cos(q) + Fy.*sin(q);

    % G1: logged forces equal the commanded sines; peak of each component that is on
    eFx = max(abs(Fx - L.F0_x*sin(L.omega_Fx*t + L.phi_Fx)));
    eFy = max(abs(Fy - L.F0_y*sin(omega_F*t)));
    G1 = eFx <= TOL.forcelog*1e5 && eFy <= TOL.forcelog*1e5;
    if ~smoke
        if L.F0_x > 0, G1 = G1 && abs(max(abs(Fx)) - L.F0_x)/L.F0_x <= TOL.force; end
        if L.F0_y > 0, G1 = G1 && abs(max(abs(Fy)) - L.F0_y)/L.F0_y <= TOL.force; end
    end
    % G2 trajectory (P08B G2)
    q3mid = rad2deg((max(q)+min(q))/2); q3half = rad2deg((max(q)-min(q))/2);
    d4mid = (max(d)+min(d))/2;          d4half = (max(d)-min(d))/2;
    G2 = abs(q3mid - cs.q3B_deg) <= TOL.q3mid_deg && abs(d4mid - cs.d4B) <= TOL.d4mid_m && ...
         abs(q3half/cs.q3A_deg - 1) <= TOL.halfrange && abs(d4half/cs.d4A - 1) <= TOL.halfrange;
    % G3 wiring (P08B G3)
    w3 = max(abs(S.tau_3(k) - (t3 - S.tau3_coul(k)))) / max(abs(t3));
    w4 = max(abs(S.f_4(k)   - (f4 - S.f4_coul(k))))   / max(abs(f4));
    G3 = w3 <= TOL.wiring && w4 <= TOL.wiring;

    % estimators
    E = struct();
    for i = 1:numel(PN)
        [m3, m4] = local_model(P.(PN{i}), q,qd,qdd,d,dd,ddd);
        R3 = m3 - t3; R4 = m4 - f4;
        if i == 1, R3t = R3; R4t = R4; end
        eS  = R3./(s.*cos(q)) - Fy;
        eTy = cos(q).*R3./s + sin(q).*R4 - Fy;
        eTx = -sin(q).*R3./s + cos(q).*R4 - Fx;
        E.(PN{i}) = struct('S', local_br(eS), 'Ty', local_br(eTy), 'Tx', local_br(eTx));
    end
    % G4 identity with true values on both channels (P08B G4 form), T identity reported
    e3 = max(abs(R3t - Q3)) / max(abs(Q3));
    e4 = max(abs(R4t - Q4)) / 1e5;
    G4 = e3 <= TOL.identity && e4 <= TOL.identity;
    % S identity under Fx: error of S with true values equals -Fx tan q3 (prediction P1)
    eSid = max(abs((R3t./(s.*cos(q)) - Fy) + Fx.*tan(q)));

    fprintf('   G1 force log       max|Fx - cmd| %.2e N, max|Fy - cmd| %.2e N; peaks %.1f / %.1f kN -> %s\n', ...
        eFx, eFy, max(abs(Fx))/1e3, max(abs(Fy))/1e3, pf(G1));
    fprintf('   G2 trajectory      q3 mid %+.3f deg, half %.3f; d4 mid %.4f m, half %.4f -> %s\n', q3mid, q3half, d4mid, d4half, pf(G2));
    fprintf('   G3 wiring          %.2e (q3), %.2e (d4) -> %s\n', w3, w4, pf(G3));
    fprintf('   G4 identity        max err %.2e of peak Q3, %.2e of 100 kN (Q4) -> %s\n', e3, e4, pf(G4));
    fprintf('   T identity         max|Fy_T - Fy| %.3e N, max|Fx_T - Fx| %.3e N\n', E.none.Ty(3)*1e3, E.none.Tx(3)*1e3);
    fprintf('   S identity         max|e_S + Fx tan q3| %.3e N\n', eSid);
    fprintf('   errors in kN, bias / RMS / max|e|:\n');
    for i = 1:numel(PN)
        x = E.(PN{i});
        fprintf('   %-4s S Fy %+10.4f / %9.4f / %9.4f | T Fy %+10.4f / %9.4f / %9.4f | T Fx %+10.4f / %9.4f / %9.4f\n', ...
            PN{i}, x.S, x.Ty, x.Tx);
    end
    if smoke
        pass = G3 && G4;
    else
        pass = G1 && G2 && G3 && G4;
    end
    C = struct('motion',cs, 'load',L, 'pass',pass, 'G1',G1, 'G2',G2, 'G3',G3, 'G4',G4, ...
        'forcelog',[eFx eFy], 'q3mid_deg',q3mid, 'q3half_deg',q3half, 'd4mid',d4mid, 'd4half',d4half, ...
        'wiring',[w3 w4], 'identity',[e3 e4], 'S_identity_N',eSid, 'err',E, 'signals',S);
end

function H = local_equivalence(S, B, TOL)
% H1: with F0_x = 0 the copy gives the signals of the unchanged P08B plant.
    H.grid = numel(S.t) == numel(B.t) && max(abs(S.t - B.t)) <= TOL.grid;
    f = {'q_3','d_4','q_3_ddot','d_4_ddot','tau3_cmd','f4_cmd'};
    H.rel = zeros(1, numel(f) + 1);
    if H.grid
        for i = 1:numel(f)
            H.rel(i) = max(abs(S.(f{i}) - B.(f{i}))) / max(abs(B.(f{i})));
        end
        H.rel(end) = max(abs(S.Fy - B.outF)) / max(abs(B.outF));
        H.maxFx = max(abs(S.Fx));
    else
        H.rel(:) = Inf; H.maxFx = Inf;
    end
    H.pass = H.grid && all(H.rel <= TOL.equiv) && H.maxFx == 0;
    fprintf('   H1 copy = P08B plant: grid %d, max rel diff q3 %.2e d4 %.2e q3dd %.2e d4dd %.2e tau3 %.2e f4 %.2e Fy %.2e, max|Fx| %g -> %s\n', ...
        H.grid, H.rel, H.maxFx, pf(H.pass));
end

function Pc = local_check_predictions(C, id, PRED, TOL, PN)
% P1 (S under Fx with true values), P2 (T exact), P3 (all table values within 0.005 kN).
    Pc.P1 = C.S_identity_N <= TOL.S_identity_N;
    Pc.P2 = C.err.none.Ty(3) <= 1e-6*1e5/1e3 && C.err.none.Tx(3) <= 1e-6*1e5/1e3;   % kN: 0.1 N
    tab = PRED.(id);   % rows PN, columns S bias, S RMS, Ty bias, Ty RMS, Tx bias, Tx RMS (kN)
    got = zeros(size(tab));
    for i = 1:numel(PN)
        x = C.err.(PN{i});
        got(i,:) = [x.S(1) x.S(2) x.Ty(1) x.Ty(2) x.Tx(1) x.Tx(2)];
    end
    Pc.P3_maxdiff = max(abs(got(:) - tab(:)));
    Pc.P3 = Pc.P3_maxdiff <= TOL.pred_kN;
    Pc.got = got;
    fprintf('   P1 S error = -Fx tan q3 within %g N: %s | P2 T exact within 0.1 N: %s | P3 table within %.3f kN (max diff %.5f kN): %s\n', ...
        TOL.S_identity_N, pf(Pc.P1), pf(Pc.P2), TOL.pred_kN, Pc.P3_maxdiff, pf(Pc.P3));
end

function A = local_check_addendum(C, motion, PRED, TOL, PN)
% P5: the V runs on the copy give the S values printed by the P08B addendum run (Part B, 19 Dec).
    tab = PRED.addendum.(motion);   % rows PN, columns S bias, S RMS (kN, four decimals)
    got = zeros(size(tab));
    for i = 1:numel(PN), got(i,:) = C.err.(PN{i}).S(1:2); end
    A.maxdiff = max(abs(got(:) - tab(:)));
    A.pass = A.maxdiff <= TOL.addendum_kN;
    fprintf('   P5 V on the copy = P08B addendum Part B within %.3f kN (max diff %.5f kN): %s\n', ...
        TOL.addendum_kN, A.maxdiff, pf(A.pass));
end

function Lf = local_check_loadfree(runs, PN, TOL)
% P4: for each motion and wrong value, T errors (bias and RMS of Fy and Fx) differ between the
% loads V, XY and X by at most 0.002 kN.
    Lf.pass = true; Lf.maxspread = struct();
    for m = {'E0','E1'}
        G = zeros(3, 4*(numel(PN)-1)); j = 0;
        for ld = {'V','XY','X'}
            j = j + 1; x = runs.([m{1} '_' ld{1}]).err; row = [];
            for i = 2:numel(PN), row = [row, x.(PN{i}).Ty(1:2), x.(PN{i}).Tx(1:2)]; end %#ok<AGROW>
            G(j, 1:numel(row)) = row;
        end
        sp = max(max(G) - min(G));
        Lf.maxspread.(m{1}) = sp;
        Lf.pass = Lf.pass && sp <= TOL.loadfree_kN;
        fprintf('P4 %s: T errors with wrong values, largest spread over V, XY, X %.5f kN (limit %.3f) -> %s\n', ...
            m{1}, sp, TOL.loadfree_kN, pf(sp <= TOL.loadfree_kN));
    end
end

function PRED = local_predictions()
% From M2/experiments/08_held_out/hload/hload_predict.py (closed-loop analytic plant), 21 Dec 2026.
% Rows: none, Md, Izz, c, all. Columns: S bias, S RMS, T Fy bias, T Fy RMS, T Fx bias, T Fx RMS (kN).
    PRED = struct();
    PRED.E0_V = [0.000000 0.000000 0.000000 0.000000 0.000000 0.000000; ...
        19.127458 19.140377 22.667783 22.713609 3.490473 3.532375; ...
        -0.004108 0.078084 0.011874 0.040521 0.001840 0.035064; ...
        2.641698 2.684902 1.400144 1.572798 -1.238216 1.258664; ...
        21.897133 21.899732 24.149808 24.158709 2.192187 2.212902];
    PRED.E0_XY = [31.109297 85.494976 0.000000 0.000000 0.000000 0.000000; ...
        50.236715 94.551680 22.667808 22.713639 3.490412 3.532297; ...
        31.105180 85.432903 0.011875 0.040523 0.001843 0.035072; ...
        33.750975 86.126010 1.400131 1.572804 -1.238187 1.258638; ...
        53.006359 95.649317 24.149820 24.158722 2.192159 2.212862];
    PRED.E0_X = [-11.320980 76.604177 0.000000 0.000000 0.000000 0.000000; ...
        7.806481 75.989982 22.667882 22.713725 3.490344 3.532202; ...
        -11.325093 76.629406 0.011878 0.040537 0.001843 0.035070; ...
        -8.679296 76.410752 1.400126 1.572823 -1.238166 1.258608; ...
        10.576135 76.504477 24.149892 24.158796 2.192113 2.212797];
    PRED.E1_V = [0.000000 0.000000 0.000000 0.000000 0.000000 0.000000; ...
        18.132629 18.133199 18.594787 18.601169 -1.747602 1.878593; ...
        0.007399 0.097363 0.002641 0.090887 0.011145 0.023947; ...
        3.028959 3.034082 2.854271 2.854615 0.619348 0.704733; ...
        21.320436 21.324663 21.594413 21.603042 -1.086141 1.133563];
    PRED.E1_XY = [-2.515792 17.514537 0.000000 0.000000 0.000000 0.000000; ...
        15.616810 23.317027 18.594769 18.601150 -1.747608 1.878608; ...
        -2.508390 17.500338 0.002642 0.090891 0.011147 0.023950; ...
        0.513179 17.316926 2.854277 2.854621 0.619354 0.704748; ...
        18.804631 25.538453 21.594402 21.603031 -1.086141 1.133562];
    PRED.E1_X = [1.997549 17.532465 0.000000 0.000000 0.000000 0.000000; ...
        20.130176 26.633854 18.594808 18.601188 -1.747670 1.878636; ...
        2.004963 17.547834 0.002655 0.090876 0.011147 0.023950; ...
        5.026544 18.154834 2.854297 2.854641 0.619381 0.704756; ...
        23.318036 29.145796 21.594476 21.603102 -1.086173 1.133580];
    PRED.addendum.E0 = [0 0; 19.1275 19.1404; -0.0041 0.0781; 2.6417 2.6849; 21.8971 21.8997];
    PRED.addendum.E1 = [0 0; 18.1326 18.1332; 0.0074 0.0974; 3.0290 3.0341; 21.3204 21.3247];
end

function [t3, f4] = local_model(P, q,qd,qdd,d,dd,ddd)
% Copy of run_MS02P08B_simscape.m local_model (M1 2-DOF inverse dynamics, r = d4 + c).
    r  = d + P.c;
    t3 = (P.Izz + P.Md*r.^2).*qdd + 2*P.Md*r.*dd.*qd + P.Md*P.g*r.*cos(q) ...
         + P.fv3*qd + P.fc3*tanh(qd/P.eps_c);
    f4 = P.Md*ddd - P.Md*r.*qd.^2 + P.Md*P.g*sin(q) + P.fv4*dd + P.fc4*tanh(dd/P.eps_c);
end

function v = local_br(e)
    v = [mean(e), sqrt(mean(e.^2)), max(abs(e))] / 1e3;      % kN
end

function RB = local_readback(mdl)
% Copy of run_MS02P08B_simscape.m local_readback, plus the force-path checks (H0).
    num = @(h, prm) str2num(get_param(h, prm)); %#ok<ST2NM>
    hBody = Simulink.ID.getHandle([mdl ':31']);
    hTf   = Simulink.ID.getHandle([mdl ':36']);
    hRev  = Simulink.ID.getHandle([mdl ':29']);
    hPri  = Simulink.ID.getHandle([mdl ':37']);
    hMech = Simulink.ID.getHandle([mdl ':21']);
    assert(strcmp(get_param(hBody,'MassUnits'),'kg') && strcmp(get_param(hBody,'CenterOfMassUnits'),'m') && ...
           strcmp(get_param(hBody,'MomentsOfInertiaUnits'),'kg*m^2'), 'HLOAD:units', 'Unexpected body units');
    RB.Md   = num(hBody,'Mass');
    com     = num(hBody,'CenterOfMass');
    I       = num(hBody,'MomentsOfInertia');
    RB.Izz  = I(1);
    off     = num(hTf,'TranslationCartesianOffset');
    RB.x_ref = off(1);
    RB.c    = RB.x_ref + com(3);
    v = num(hRev,'DampingCoefficient'); u = get_param(hRev,'DampingCoefficientUnits');
    switch u
        case 'N*m/(deg/s)', RB.fv3 = v*180/pi;
        case 'N*m/(rad/s)', RB.fv3 = v;
        otherwise, error('HLOAD:units', 'Unexpected revolute damping unit %s', u);
    end
    assert(strcmp(get_param(hPri,'DampingCoefficientUnits'),'N/(m/s)'), 'HLOAD:units', 'Unexpected prismatic damping unit');
    RB.fv4  = num(hPri,'DampingCoefficient');
    RB.fc3  = str2double(get_param([mdl '/fc3 plant (Rasuli 2014 Tab II)'], 'Gain'));
    RB.fc4  = str2double(get_param([mdl '/fc4 plant (Rasuli 2014 Tab II)'], 'Gain'));
    RB.eps3 = 1/str2double(get_param([mdl '/q3 inv eps_c (plant)'], 'Gain'));
    RB.eps4 = 1/str2double(get_param([mdl '/d4 inv eps_c (plant)'], 'Gain'));
    gv      = num(hMech,'GravityVector');
    RB.g    = -gv(2);
    RB.torqueInput = strcmp(get_param(hRev,'TorqueActuationMode'),'InputTorque') && ...
                     strcmp(get_param(hPri,'TorqueActuationMode'),'InputTorque') && ...
                     strcmp(get_param(hRev,'MotionActuationMode'),'ComputedMotion') && ...
                     strcmp(get_param(hPri,'MotionActuationMode'),'ComputedMotion');
    hws = get_param(mdl,'ModelWorkspace');
    w = hws.whos;
    RB.wsVars = {w.name};
    eft = Simulink.ID.getHandle([mdl ':62']);
    RB.forceVector = strcmp(get_param(eft,'EnableForce'),'on') && strcmp(get_param(eft,'EnableForceY'),'off') && ...
                     strcmp(get_param(eft,'EnableForceX'),'off') && strcmp(get_param(eft,'ForceResolutionFrame'),'World');
    sx = [mdl '/Sine Wave Fx'];
    RB.fxSine = strcmp(get_param(sx,'Amplitude'),'F0_x') && strcmp(get_param(sx,'Frequency'),'omega_Fx') && ...
                strcmp(get_param(sx,'Phase'),'phi_Fx') && strcmp(strtrim(get_param(sx,'Bias')),'0');
    hO = Simulink.ID.getHandle([mdl ':67']);
    pO = get_param(hO,'PortConnectivity');
    RB.outF2 = strcmp(get_param(pO(1).SrcBlock,'Name'),'outF Mux');
end

function [t, x] = local_sig(out, name, ncol)
    v = out.get(name);
    if isa(v, 'timeseries')
        t = v.Time(:); x = squeeze(v.Data);
    elseif isstruct(v) && isfield(v, 'signals')
        t = v.time(:); x = squeeze(v.signals.values);
    else
        error('HLOAD:log', 'Signal %s not found or in an unexpected format.', name);
    end
    if ncol == 1
        x = x(:);
    else
        if size(x,1) == ncol && size(x,2) == numel(t), x = x.'; end
        assert(size(x,1) == numel(t) && size(x,2) == ncol, 'HLOAD:log', 'Signal %s has size %s, expected %d x %d.', ...
            name, mat2str(size(x)), numel(t), ncol);
    end
end

function h = local_md5(f)
    fid = fopen(f, 'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end

function s = pf(b), s = ternary(b, 'PASS', 'FAIL'); end
function s = ternary(c, a, b), if c, s = a; else, s = b; end, end
