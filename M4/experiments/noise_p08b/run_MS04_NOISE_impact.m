function R = run_MS04_NOISE_impact(varargin)
%RUN_MS04_NOISE_IMPACT  MS04-NOISE, part 1: impact-load data from the MS02P08B Simscape plant.
%
%   Spec: M4/experiments/noise_p08b/SPEC.md. Makes data only; the study is run_MS04_NOISE.py (same folder).
%
%   Plant and controller: M2/model/M2_TorqueDriven_Validation.slx and the settings of run_MS02P08B_simscape.m, unchanged.
%   Load: the P08B sine (100 kN, 1/9 Hz) plus a From Workspace block "Impact pulses". The block and a Sum are added to the
%   model IN MEMORY; the .slx file is never saved, and its MD5 is checked before and after.
%   Runs (65 s each): motions E0, E1 x pulses off, on. Pulses off must give the saved P08B signals (gate H1).
%   Pulses: six 50 kN trapezoids, start 10:8:50 s, hold 2 s, ramps 0.05 and 0.5 s in turn.
%
%   USAGE (MATLAB Online, current folder = an empty temporary folder; spec section 8):
%     run_MS04_NOISE_impact('SmokeTest', true)     % 12 s of E0, pulses on; gates G0 I1 I2 G3 G4; saves nothing
%     R = run_MS04_NOISE_impact;                   % writes impact_data/MS04_NOISE_impact.mat
%
%   Project: IIT/SRIC/R/AEH/2026/104 (CMPDI MT-189). Drafted 2026-12-22 without MATLAB; the smoke test is its first run.

    p = inputParser; addParameter(p, 'SmokeTest', false, @islogical); parse(p, varargin{:});
    smoke = p.Results.SmokeTest;
    here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(fileparts(here)));
    mdl = 'M2_TorqueDriven_Validation'; mdlFile = fullfile(root, 'M2', 'model', [mdl '.slx']);
    refFile = fullfile(root, 'M2', 'experiments', '08_held_out', 'rev2', 'MS02P08B_simscape_20261118_130959.mat');
    outDir = fullfile(here, 'impact_data'); outFile = fullfile(outDir, 'MS04_NOISE_impact.mat');
    MD5 = struct('model','902455804eb0efb7f6f341e74b52bc7b', 'ref','5eaa1131f51257e72b24b2596a83598d');

    % ---------------- provenance, before anything is simulated
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root)); commit = strtrim(commit);
    [s2, st] = system(sprintf('git -C "%s" status --porcelain', root));
    clean = s1 == 0 && s2 == 0 && isempty(strtrim(st));
    stamp = char(datetime('now', 'TimeZone', 'UTC', 'Format', 'yyyyMMdd_HHmmss'));
    fprintf('MS04-NOISE impact data  %s UTC  commit %s  clean %d  smoke %d\nMATLAB %s\n', stamp, commit, clean, smoke, version);
    if ~smoke
        assert(clean, 'NOISE:dirty', 'Repository not clean; the run needs the lock commit.\n%s', st);
        txt = fileread(fullfile(here, 'SPEC.md'));
        assert(contains(txt(1:600), '**LOCKED'), 'NOISE:lock', 'SPEC.md is not locked.');
        assert(~isfile(outFile), 'NOISE:exists', 'Refusing to overwrite %s', outFile);
    end
    assert(strcmp(local_md5(mdlFile), MD5.model) && strcmp(local_md5(refFile), MD5.ref), 'NOISE:md5', 'Input MD5 check failed.');
    fprintf('Input MD5s match (model, P08B data)\n');

    % ---------------- constants (run_MS02P08B_simscape.m)
    T = struct('Md',54300, 'c',-1.32, 'Izz',287900, 'fv3',3800, 'fc3',340, 'fv4',1473, 'fc4',480, ...
               'g',9.80665, 'x_ref',1.5, 'eps_c',1e-3);
    CASES.E0 = struct('name','E0', 'q3B_deg',45,  'q3A_deg',15, 'd4B',8.75,  'd4A',2.0,   'w',pi/10);
    CASES.E1 = struct('name','E1', 'q3B_deg',-12, 'q3A_deg',9,  'd4B',7.325, 'd4A',0.275, 'w',0.51);
    T_stop = 65; if smoke, T_stop = 12; end
    PULSE = local_pulses();

    % ---------------- G0 plant read-back, then the load path in memory (I1)
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system(mdlFile); closer = onCleanup(@() close_system(mdl, 0));
    RB = local_readback(mdl);
    G0 = abs(RB.Md-T.Md) <= 1e-9*T.Md && abs(RB.c-T.c) <= 1e-9 && abs(RB.Izz-T.Izz) <= 1e-9*T.Izz && ...
         abs(RB.fv3-T.fv3) <= 1e-4*T.fv3 && abs(RB.fv4-T.fv4) <= 1e-9*T.fv4 && abs(RB.fc3-T.fc3) <= 1e-12 && ...
         abs(RB.fc4-T.fc4) <= 1e-12 && abs(RB.g-T.g) <= 1e-12 && RB.torqueInput && isempty(RB.wsVars);
    fprintf('G0 plant read-back -> %s\n', pf(G0));
    I1 = local_add_pulses(mdl);
    fprintf('I1 load path: Sine Wave2 + Impact pulses -> Sum -> Converter2 and outF -> %s\n', pf(I1));

    % ---------------- runs
    ref = load(refFile, 'R'); ref = ref.R;
    names = {'E0','E1'}; if smoke, names = {'E0'}; end
    pass = G0 && I1;
    R = struct('meta',[], 'readback',RB, 'truth',T, 'pulse',PULSE, 'cases',[]);
    for i = 1:numel(names)
        cs = CASES.(names{i});
        if ~smoke
            S = local_simulate(mdl, cs, T, [0 0; T_stop 0], T_stop);
            [H1, rel] = local_same(S, ref.cases.(cs.name).signals);
            fprintf('%s pulses off  H1 same as the saved P08B signals: largest relative difference %.2e (limit 1e-6) -> %s\n', cs.name, rel, pf(H1));
            R.cases.(cs.name).H1_rel = rel; pass = pass && H1;
        end
        S = local_simulate(mdl, cs, T, PULSE, T_stop);
        [ok, g] = local_gates(S, T, PULSE);
        fprintf('%s pulses on   I2 load %.2e N (limit 0.1)  G3 wiring %.2e, G4 load identity %.2e of peak (limit 1e-6) -> %s\n', cs.name, g, pf(ok));
        pass = pass && ok; R.cases.(cs.name).gates = g;
        n = 1:10:numel(S.t);  f = {'t','q_3','q_3_dot','d_4','d_4_dot','tau3_cmd','f4_cmd','outF'};
        for k = 1:numel(f), R.cases.(cs.name).S30.(f{k}) = S.(f{k})(n); end
    end
    clear closer
    M1 = strcmp(local_md5(mdlFile), MD5.model);
    fprintf('Model file unchanged on disk -> %s\nGATES OVERALL: %s\n', pf(M1), pf(pass && M1));
    R.meta = struct('stampUTC',stamp, 'commit',commit, 'clean',clean, 'matlab',version, 'smoke',smoke, ...
        'gatesPass',pass && M1, 'model_md5',MD5.model, 'spec','M4/experiments/noise_p08b/SPEC.md');
    if ~smoke
        if ~isfolder(outDir), mkdir(outDir); end
        save(outFile, 'R', '-v7.3');
        fprintf('Saved %s  (MD5 %s)\n', outFile, local_md5(outFile));
    end
end

% =====================================================================================
function A = local_pulses()
% Breakpoints [t F] of six trapezoids; From Workspace interpolates linearly, so the edges are exact.
    t0 = 10:8:50; r = [0.05 0.5 0.05 0.5 0.05 0.5]; A = [0 0];
    for i = 1:6
        A = [A; t0(i) 0; t0(i)+r(i) 50e3; t0(i)+r(i)+2 50e3; t0(i)+2*r(i)+2 0]; %#ok<AGROW>
    end
    A = [A; 65 0];
end

function ok = local_add_pulses(m)
% Same wiring steps as build_M2_TorqueDriven_Validation_Fx.m, in memory only.
    sy = getfullname(Simulink.ID.getHandle([m ':65']));  cv = getfullname(Simulink.ID.getHandle([m ':66']));
    lg = getfullname(Simulink.ID.getHandle([m ':67']));
    assert(strcmp(get_param(sy,'BlockType'),'Sin') && strcmp(get_param(sy,'Amplitude'),'F0_y') && ...
           strcmp(get_param(lg,'BlockType'),'ToWorkspace') && strcmp(get_param(lg,'VariableName'),'outF'), ...
           'NOISE:blocks', 'Load blocks are not the ones this script was written for');
    ph = get_param(sy,'PortHandles'); delete_line(get_param(ph.Outport(1),'Line'));
    add_block('simulink/Sources/From Workspace', [m '/Impact pulses'], 'VariableName','Fimp', 'SampleTime','0', ...
        'Interpolate','on', 'ZeroCross','on', 'OutputAfterFinalValue','Holding final value', ...
        'Position', get_param(sy,'Position') + [0 -120 40 -120]);
    add_block('simulink/Math Operations/Sum', [m '/Load sum'], 'Inputs','++', 'IconShape','rectangular', ...
        'Position', get_param(sy,'Position') + [120 -60 100 -60]);
    add_line(m, [get_param(sy,'Name') '/1'], 'Load sum/1', 'autorouting','on');
    add_line(m, 'Impact pulses/1', 'Load sum/2', 'autorouting','on');
    add_line(m, 'Load sum/1', [get_param(cv,'Name') '/1'], 'autorouting','on');
    add_line(m, 'Load sum/1', [get_param(lg,'Name') '/1'], 'autorouting','on');
    ok = strcmp(local_source(cv), 'Load sum') && strcmp(local_source(lg), 'Load sum') && strcmp(get_param([m '/Impact pulses'],'Interpolate'),'on');
end

function n = local_source(b)
% Name of the block that drives the first input of block b.
    ph = get_param(b,'PortHandles');
    n = get_param(get_param(get_param(ph.Inport(1),'Line'),'SrcBlockHandle'),'Name');
end

function S = local_simulate(mdl, cs, T, Fimp, T_stop)
% As run_MS02P08B_simscape.m local_simulate; only Fimp is new.
    q3B = deg2rad(cs.q3B_deg); q3A = deg2rad(cs.q3A_deg); wc = 15;
    J3 = T.Izz + T.Md*(cs.d4B + T.c)^2;
    Kp3 = J3*wc^2;   Kd3 = 2*J3*wc;   Ki3 = Kp3*wc/4;
    Kp4 = T.Md*wc^2; Kd4 = 2*T.Md*wc; Ki4 = Kp4*wc/4;
    I3_0 = T.Md*T.g*(cs.d4B + T.c)*cos(q3B)/Ki3;
    I4_0 = T.Md*T.g*sin(q3B)/Ki4;
    V = struct('q3_B',q3B, 'q3_A',q3A, 'd4_B',cs.d4B, 'd4_A',cs.d4A, 'omega_traj',cs.w, ...
        'F0_y',100e3, 'F0_x',0, 'omega_F',2*pi/9, 'Fimp',Fimp, ...
        'q3_0_deg',cs.q3B_deg, 'q3d_0_degps',cs.q3A_deg*cs.w, 'd4_0',cs.d4B, 'd4d_0',cs.d4A*cs.w, ...
        'Kp3',Kp3, 'Kd3',Kd3, 'Ki3',Ki3, 'Kp4',Kp4, 'Kd4',Kd4, 'Ki4',Ki4, ...
        'I3_0',I3_0, 'I4_0',I4_0, 'Ts_log',1/300, 'T_stop',T_stop);
    in = Simulink.SimulationInput(mdl); fn = fieldnames(V);
    for k = 1:numel(fn), in = in.setVariable(fn{k}, V.(fn{k})); end
    in = in.setModelParameter('StopTime', num2str(T_stop));
    t0 = tic; out = sim(in);
    if ~isempty(out.ErrorMessage), error('NOISE:sim', '%s', out.ErrorMessage); end
    fprintf('   simulated %.0f s in %.1f s wall time\n', T_stop, toc(t0));
    names = {'q_3','q_3_dot','q_3_ddot','d_4','d_4_dot','d_4_ddot','tau_3','f_4','outF','tau3_cmd','tau3_coul','f4_cmd','f4_coul'};
    for k = 1:numel(names)
        [t, x] = local_sig(out, names{k});
        if k == 1, S.t = t;
        elseif numel(t) ~= numel(S.t) || max(abs(t - S.t)) > 1e-9, error('NOISE:time', '%s is not on the common grid.', names{k});
        end
        S.(names{k}) = x;
    end
end

function [ok, rel] = local_same(S, B)
    f = {'q_3','q_3_dot','d_4','d_4_dot','tau3_cmd','f4_cmd','outF'}; rel = Inf;
    if numel(S.t) == numel(B.t) && max(abs(S.t - B.t(:))) <= 1e-9
        r = zeros(1, numel(f));
        for i = 1:numel(f), r(i) = max(abs(S.(f{i}) - B.(f{i})(:))) / max(abs(B.(f{i})(:))); end
        rel = max(r);
    end
    ok = rel <= 1e-6;
end

function [ok, g] = local_gates(S, T, PULSE)
% I2: logged load = sine + pulses. G3: joint torque = command - Coulomb friction. G4: with the true values and the sensed
% accelerations the torque balance gives back the load (P08B gate G4, t >= 5 s).
    want = 100e3*sin(2*pi/9*S.t) + interp1(PULSE(:,1), PULSE(:,2), S.t, 'linear', 0);
    k = S.t >= 5;
    [m3, ~] = local_model(T, S.q_3, S.q_3_dot, S.q_3_ddot, S.d_4, S.d_4_dot, S.d_4_ddot);
    Q3 = (S.d_4 + T.x_ref).*S.outF.*cos(S.q_3);
    g = [max(abs(S.outF - want)), max(abs(S.tau_3 - (S.tau3_cmd - S.tau3_coul)))/max(abs(S.tau3_cmd)), ...
         max(abs((m3(k) - S.tau3_cmd(k)) - Q3(k)))/max(abs(Q3))];
    ok = g(1) <= 0.1 && g(2) <= 1e-6 && g(3) <= 1e-6;
end

function [t3, f4] = local_model(P, q,qd,qdd,d,dd,ddd)
% M1 2-DOF inverse dynamics (claims.md Stage 1; r = d4 + c), tanh Coulomb with eps_c.
    r  = d + P.c;
    t3 = (P.Izz + P.Md*r.^2).*qdd + 2*P.Md*r.*dd.*qd + P.Md*P.g*r.*cos(q) ...
         + P.fv3*qd + P.fc3*tanh(qd/P.eps_c);
    f4 = P.Md*ddd - P.Md*r.*qd.^2 + P.Md*P.g*sin(q) + P.fv4*dd + P.fc4*tanh(dd/P.eps_c);
end

function [t, x] = local_sig(out, name)
    v = out.get(name);
    if isa(v, 'timeseries')
        t = v.Time(:); x = squeeze(v.Data); x = x(:);
    elseif isstruct(v) && isfield(v, 'signals')
        t = v.time(:); x = v.signals.values(:);
    else
        error('P08B:log', 'Signal %s not found or in an unexpected format.', name);
    end
end

function RB = local_readback(mdl)
    num = @(h, prm) str2num(get_param(h, prm)); %#ok<ST2NM>
    hBody = Simulink.ID.getHandle([mdl ':31']);
    hTf   = Simulink.ID.getHandle([mdl ':36']);
    hRev  = Simulink.ID.getHandle([mdl ':29']);
    hPri  = Simulink.ID.getHandle([mdl ':37']);
    hMech = Simulink.ID.getHandle([mdl ':21']);
    assert(strcmp(get_param(hBody,'MassUnits'),'kg') && strcmp(get_param(hBody,'CenterOfMassUnits'),'m') && ...
           strcmp(get_param(hBody,'MomentsOfInertiaUnits'),'kg*m^2'), 'P08B:units', 'Unexpected body units');
    RB.Md   = num(hBody,'Mass');
    com     = num(hBody,'CenterOfMass');
    I       = num(hBody,'MomentsOfInertia');
    RB.Izz  = I(1);                                  % body x maps to the revolute axis (90 deg about +Y)
    off     = num(hTf,'TranslationCartesianOffset');
    RB.x_ref = off(1);
    RB.c    = RB.x_ref + com(3);                     % COM 2.82 m behind the bail -> c = -1.32
    v = num(hRev,'DampingCoefficient'); u = get_param(hRev,'DampingCoefficientUnits');
    switch u
        case 'N*m/(deg/s)', RB.fv3 = v*180/pi;
        case 'N*m/(rad/s)', RB.fv3 = v;
        otherwise, error('P08B:units', 'Unexpected revolute damping unit %s', u);
    end
    assert(strcmp(get_param(hPri,'DampingCoefficientUnits'),'N/(m/s)'), 'P08B:units', 'Unexpected prismatic damping unit');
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
end

function h = local_md5(f)
    fid = fopen(f, 'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'))', 1, []));
end

function s = pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
