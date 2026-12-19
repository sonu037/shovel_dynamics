function A = run_MS02P08B_addendum(varargin)
%RUN_MS02P08B_ADDENDUM  One-at-a-time split of the MS02P08B rev2 load error.
%
%   Spec: M2/experiments/08_held_out/rev2/P08B_addendum/SPEC.md
%
%   QUESTION: how much of the recovered-load error of MS02P08B rev2 comes from the wrong
%   mass, the wrong inertia and the wrong COG lever arm, each taken alone?
%
%   METHOD: the wrong values are used only by the estimator, never by the Simscape plant or
%   its controller. The same simulated signals therefore serve every error case.
%     Part A: signals recorded on 18 Nov 2026 (MS02P08B_simscape_20261118_130959.mat)
%     Part B: signals from a new simulation, made by the unchanged run_MS02P08B_simscape.m
%   On both parts the estimator is evaluated with: no error, Md alone, Izz alone, c alone, all.
%
%   SYMBOLS (units): q, d joint positions (rad, m); qd, dd velocities; qdd sensed saddle
%   acceleration (rad/s^2); t3 commanded saddle torque (N m); Fy applied vertical bail force (N);
%   s = d + x_ref pivot-to-bail distance (m); Fy_hat recovered force (N); e = Fy_hat - Fy.
%
%   USAGE
%     run_MS02P08B_addendum('SmokeTest', true)   % 2 s simulation, Part B only, saves nothing
%     A = run_MS02P08B_addendum;                 % full run; needs a clean repository
%
%   The console output is the log; it is captured by the caller outside the repository.

    ip = inputParser;
    addParameter(ip, 'SmokeTest', false, @islogical);
    parse(ip, varargin{:});
    smoke = ip.Results.SmokeTest;

    here   = fileparts(mfilename('fullpath'));
    root   = fileparts(fileparts(here));
    addpath(here);
    rev2   = fullfile(root, 'M2', 'experiments', '08_held_out', 'rev2');
    outMat = fullfile(rev2, 'P08B_addendum', 'MS02P08B_addendum_results.mat');

    % ---- A0 clean repository
    [s1, commit] = system(sprintf('git -C "%s" rev-parse HEAD', root));
    [s2, st]     = system(sprintf('git -C "%s" status --porcelain', root));
    assert(s1 == 0 && s2 == 0, 'P08Badd:git', 'git is not available');
    commit = strtrim(commit); clean = isempty(strtrim(st));
    if ~smoke
        assert(clean, 'P08Badd:dirty', 'Uncommitted changes:\n%s', st);
        assert(~isfile(outMat), 'P08Badd:exists', 'Refusing to overwrite %s', outMat);
    end
    fprintf('MS02P08B addendum  %s  commit %s  clean %d  MATLAB %s  smoke %d\n', ...
        char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')), commit, clean, version, smoke);

    % ---- A1 input files
    files = { fullfile(rev2, 'MS02P08B_simscape_20261118_130959.mat'),            '5eaa1131f51257e72b24b2596a83598d'
              fullfile(root, 'M2', 'model', 'M2_TorqueDriven_Validation.slx'),    '902455804eb0efb7f6f341e74b52bc7b'
              fullfile(here, 'run_MS02P08B_simscape.m'),                          'e50b035a4878d47d3436c286f1c3d1b1' };
    A1 = true;
    for i = 1:size(files, 1)
        h = local_md5(files{i,1}); ok = strcmp(h, files{i,2}); A1 = A1 && ok;
        [~, n, x] = fileparts(files{i,1}); fprintf('A1 %s%s  %s -> %s\n', n, x, h, pf(ok));
    end
    assert(A1, 'P08Badd:input', 'A1 FAIL: an input file is not the recorded one.');

    % ---- signals
    if smoke
        fprintf('\n--- Part B: 2 s smoke simulation by run_MS02P08B_simscape (unchanged)\n');
        parts.B = run_MS02P08B_simscape('SmokeTest', true);
    else
        D = load(files{1,1}, 'R'); parts.A = D.R;
        fprintf('\n--- Part B: new simulation by run_MS02P08B_simscape (unchanged, nothing saved by it)\n');
        parts.B = run_MS02P08B_simscape('Save', false, 'RequireClean', true);
    end
    runnerPass = parts.B.meta.allPass;
    fprintf('\nG0-G5 of run_MS02P08B_simscape in Part B -> %s\n', pf(runnerPass));

    % ---- predictions (SPEC.md): AUDIT.md finding 8, job 137; columns Md, Izz, c, all [kN]
    PRED.E0 = struct('bias', [19.128 -0.004 2.641 21.897], 'rms', [19.141 0.078 2.685 21.899]);
    PRED.E1 = struct('bias', [18.133  0.007 3.029 21.320], 'rms', [18.133 0.097 3.034 21.324]);
    TOL = struct('pred', 0.005, 'copy', 1e-9, 'sum', 1e-6, 'parts', 0.001);     % kN

    label = {'none', 'Md', 'Izz', 'c', 'all'};
    A = struct('commit', commit, 'clean', clean, 'matlab', version, 'smoke', smoke, ...
               'label', {label}, 'pred', PRED, 'tol', TOL, 'runner_pass', runnerPass);
    A2 = true; P1 = true; P2 = true; P3 = true; P4 = true;
    for pn = string(fieldnames(parts))'
        R = parts.(pn); T = R.truth; W = R.mismatch;
        P = {T, T, T, T, W};                       % none, Md, Izz, c, all
        P{2}.Md = W.Md;  P{3}.Izz = W.Izz;  P{4}.c = W.c;
        for cn = ["E0", "E1"]
            C = R.cases.(cn); S = C.signals; k = S.t >= R.meta.T_trim;
            q = S.q_3(k); d = S.d_4(k); s = d + T.x_ref;
            e = zeros(nnz(k), 5);                  % load error per case [N]
            for j = 1:5
                m = local_saddle_model(P{j}, q, S.q_3_dot(k), S.q_3_ddot(k), d, S.d_4_dot(k));
                e(:,j) = (m - S.tau3_cmd(k))./(s.*cos(q)) - S.outF(k);
            end
            bias = mean(e)/1e3; rmse = sqrt(mean(e.^2))/1e3;
            copyErr = max(abs([bias(5) - C.mismatch_bias_kN, rmse(5) - C.mismatch_rms_kN]));
            % all = Md + Izz + c + 0.05*c, because the c term is proportional to Md (SPEC.md)
            ratio = W.Md/T.Md - 1;
            cross = (e(:,5) - e(:,2) - e(:,3) - e(:,4) + 2*e(:,1))/1e3;
            sumErr = max(abs(cross - ratio*(e(:,4) - e(:,1))/1e3));
            A2 = A2 && copyErr <= TOL.copy; P2 = P2 && sumErr <= TOL.sum;

            fprintf('\n== Part %s, case %s, %d samples from t = %g s\n', pn, cn, nnz(k), R.meta.T_trim);
            fprintf('   %-5s %12s %12s\n', 'error', 'bias [kN]', 'RMS [kN]');
            for j = 1:5, fprintf('   %-5s %+12.4f %12.4f\n', label{j}, bias(j), rmse(j)); end
            fprintf('   interaction (all minus the three alone): bias %+.4f kN\n', mean(cross));
            fprintf('   A2 same as the P08B script, all together: largest difference %.2e kN\n', copyErr);
            fprintf('   P2 interaction = %.2f x (c alone), every sample: largest difference %.2e kN\n', ratio, sumErr);
            if ~smoke
                dB = max(abs(bias(2:5) - PRED.(cn).bias)); dR = max(abs(rmse(2:5) - PRED.(cn).rms));
                P1 = P1 && max(dB, dR) <= TOL.pred;
                fprintf('   P1 largest difference from prediction: bias %.4f, RMS %.4f kN\n', dB, dR);
            end
            A.(pn).(cn) = struct('bias_kN', bias, 'rms_kN', rmse, 'interaction_bias_kN', mean(cross), ...
                                 'copy_err_kN', copyErr, 'sum_err_kN', sumErr);
        end
    end
    if ~smoke
        rec = struct('E0', {{'+21.90', '21.90'}}, 'E1', {{'+21.32', '21.32'}});   % 18 Nov log
        for cn = ["E0", "E1"]
            b = A.B.(cn); a = A.A.(cn);
            P3 = P3 && strcmp(sprintf('%+.2f', b.bias_kN(5)), rec.(cn){1}) && strcmp(sprintf('%.2f', b.rms_kN(5)), rec.(cn){2});
            dP = max(abs([b.bias_kN - a.bias_kN, b.rms_kN - a.rms_kN])); P4 = P4 && dP <= TOL.parts;
            fprintf('\nPart B minus Part A, %s: largest difference %.3e kN\n', cn, dP);
        end
    end

    fprintf('\nA2 -> %s\n', pf(A2));
    if smoke
        fprintf('SMOKE: runner G3/G4 and A2 -> %s. P1, P3, P4 not evaluated. Nothing saved.\n', pf(runnerPass && A2));
        return
    end
    fprintf('P1 -> %s\nP2 -> %s\nP3 -> %s\nP4 -> %s\n', pf(P1), pf(P2), pf(P3), pf(P4));
    A.gates = struct('A0', clean, 'A1', A1, 'A2', A2, 'runner', runnerPass);
    A.predictions = struct('P1', P1, 'P2', P2, 'P3', P3, 'P4', P4);
    A.new_run = parts.B;
    save(outMat, 'A', '-v7.3');
    fprintf('Saved %s\n', outMat);
end

function t3 = local_saddle_model(P, q, qd, qdd, d, dd)
% Saddle torque of the M1 equations; same formula as local_model in run_MS02P08B_simscape.m:236-242.
    r  = d + P.c;                                   % pivot-to-COG lever arm [m]
    t3 = (P.Izz + P.Md*r.^2).*qdd + 2*P.Md*r.*dd.*qd + P.Md*P.g*r.*cos(q) ...
         + P.fv3*qd + P.fc3*tanh(qd/P.eps_c);
end

function h = local_md5(f)
    fid = fopen(f, 'r'); assert(fid > 0, 'P08Badd:file', 'Cannot open %s', f);
    b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end

function s = pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
