function T = test2_discriminator(dataFile, outCsv)
%TEST2_DISCRIMINATOR  Phase 8 run C02 (offline hypothesis test). NOT YET EXECUTED.
%   Rebuilds the Test2 regression of run_Test2_simscape_calibration.m (as committed in 202ce39)
%   on the preserved MS02P08B rev2 data under alternative choices, and reports which variants
%   reproduce the PRINTED fingerprint of the failing run 20261118_215547:
%       cond(Y_scaled) E0 16.93, E1 61.29, combined 15.95
%       E0: Izz -17.7511 %, fv3 +199.7772 %, residual RMS 4400.91
%   A match supports a hypothesis about what the pre-change code did; it does NOT prove it.
%   The variant equal to the committed code must reproduce the PASSING logs
%   (cond 16.98 / 61.37 / 15.96, E0 Izz +0.0008 %, RMS 10.96); that is the control.
%
%   dataFile: sandbox path of M2/experiments/08_held_out/rev2/MS02P08B_simscape_20261118_130959.mat
%             (MD5 must be 5eaa1131f51257e72b24b2596a83598d; checked here)

h = java.security.MessageDigest.getInstance('MD5');
fid = fopen(dataFile, 'r'); h.update(fread(fid, inf, '*uint8')); fclose(fid);
md5 = sprintf('%02x', typecast(h.digest(), 'uint8'));
assert(strcmp(md5, '5eaa1131f51257e72b24b2596a83598d'), 'input MD5 mismatch: %s', md5);
Rs = load(dataFile, 'R'); R = Rs.R; Tr = R.truth;
theta_true = [Tr.Md; Tr.Md*Tr.c; Tr.Md*Tr.c^2 + Tr.Izz; Tr.fv3; Tr.fc3; Tr.fv4; Tr.fc4];

deriv = {'diff4', 'gradient', 'backward', 'forward', 'true_ddot_if_logged'};
epsv  = [1e-3, 3e-4, 1e-4, 2e-3];
wins  = {[5 65], [0 65], [5 60]};
lsign = [+1, -1];
rows = {};
for a = 1:numel(deriv)
  for b = 1:numel(epsv)
    for c = 1:numel(wins)
      for d = 1:numel(lsign)
        try
          [condv, E0] = run_variant(R, Tr, theta_true, deriv{a}, epsv(b), wins{c}, lsign(d));
        catch e
          rows(end+1, :) = {deriv{a}, epsv(b), mat2str(wins{c}), lsign(d), NaN, NaN, NaN, NaN, NaN, NaN, false, false, e.message}; %#ok<AGROW>
          continue
        end
        fail_match = all(abs(round(condv, 2) - [16.93 61.29 15.95]) < 1e-9) && abs(round(E0.Izz_pct, 4) + 17.7511) < 1e-9;
        pass_match = all(abs(round(condv, 2) - [16.98 61.37 15.96]) < 1e-9) && abs(round(E0.Izz_pct, 4) - 0.0008) < 1e-9;
        rows(end+1, :) = {deriv{a}, epsv(b), mat2str(wins{c}), lsign(d), condv(1), condv(2), condv(3), ...
                          E0.Izz_pct, E0.fv3_pct, E0.res_rms, fail_match, pass_match, ''}; %#ok<AGROW>
      end
    end
  end
end
T = cell2table(rows, 'VariableNames', {'derivative', 'eps_c', 'window_s', 'load_sign', 'cond_E0', 'cond_E1', ...
    'cond_comb', 'E0_Izz_pct', 'E0_fv3_pct', 'E0_res_rms', 'matches_FAIL_run1', 'matches_PASS_runs', 'error'});
writetable(T, outCsv);
fprintf('variants: %d | match FAIL fingerprint: %d | match PASS fingerprint (control): %d\n', ...
    height(T), sum(T.matches_FAIL_run1), sum(T.matches_PASS_runs));
end

function [condv, E0] = run_variant(R, Tr, theta_true, deriv, eps_c, win, lsign)
Yall = []; tall = []; condv = zeros(1, 3);
cs = {'E0', 'E1'};
for i = 1:2
    S = R.cases.(cs{i}).S30; t = S.t(:); dt = 1/30;
    qd3 = S.q_3_dot(:); qd4 = S.d_4_dot(:);
    switch deriv
        case 'diff4',    qdd3 = diff4(qd3, dt); qdd4 = diff4(qd4, dt);
        case 'gradient', qdd3 = gradient(qd3, dt); qdd4 = gradient(qd4, dt);
        case 'backward', qdd3 = [0; diff(qd3)] / dt; qdd4 = [0; diff(qd4)] / dt;
        case 'forward',  qdd3 = [diff(qd3); 0] / dt; qdd4 = [diff(qd4); 0] / dt;
        case 'true_ddot_if_logged'
            assert(isfield(S, 'q_3_ddot'), 'S30 has no logged acceleration');
            qdd3 = S.q_3_ddot(:); qdd4 = S.d_4_ddot(:);
    end
    k = t >= win(1) & t <= win(2);
    q3 = S.q_3(k); d4 = S.d_4(k); w3 = qd3(k); w4 = qd4(k); a3 = qdd3(k); a4 = qdd4(k);
    F = S.outF(k); s = d4 + Tr.x_ref;
    tau3 = S.tau3_cmd(k) + lsign * s .* F .* cos(q3);
    f4   = S.f4_cmd(k)   + lsign * F .* sin(q3);
    n = sum(k); z = zeros(n, 1);
    Y3 = [d4.^2.*a3 + 2*d4.*w4.*w3 + Tr.g*d4.*cos(q3), 2*d4.*a3 + 2*w4.*w3 + Tr.g*cos(q3), a3, w3, tanh(w3/eps_c), z, z];
    Y4 = [a4 - d4.*w3.^2 + Tr.g*sin(q3), -w3.^2, z, z, z, w4, tanh(w4/eps_c)];
    Y = [Y3; Y4]; tv = [tau3; f4];
    condv(i) = cond(Y ./ sqrt(sum(Y.^2, 1)));
    if i == 1, E0 = ungroup(Y, tv, theta_true, Tr); end
    Yall = [Yall; Y]; tall = [tall; tv]; %#ok<AGROW>
end
condv(3) = cond(Yall ./ sqrt(sum(Yall.^2, 1)));
end

function E = ungroup(Y, tv, ~, Tr)
th = (Y'*Y) \ (Y'*tv);
res = tv - Y*th;
Izz = th(3) - th(2)^2/th(1);
E.Izz_pct = 100*(Izz/Tr.Izz - 1);
E.fv3_pct = 100*(th(4)/Tr.fv3 - 1);
E.res_rms = sqrt(mean(res.^2));
end

function xdd = diff4(xd, dt)
% identical to local_diff4 in run_Test2_simscape_calibration.m (202ce39)
N = numel(xd); xdd = zeros(size(xd));
for i = 3:N-2
    xdd(i) = (-xd(i+2) + 8*xd(i+1) - 8*xd(i-1) + xd(i-2)) / (12*dt);
end
g = gradient(xd(1:4), dt);    xdd(1:2) = g(1:2);
g = gradient(xd(N-3:N), dt);  xdd(N-1:N) = g(3:4);
end
