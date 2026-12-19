% DIAGNOSE_TEST2_STORED_RESIDUALS  Read-only look at residuals already stored by Test2.
% Purpose: show where the residual in Test2_calibration_results.mat (18 Nov 2026, 23:48 run)
% comes from, for the "Physical reason" section of SPEC.md. Nothing is fitted or simulated.
% Symbols: res3 saddle residual [N m], res4 crowd residual [N], qd3, qd4 joint velocities
% [rad/s, m/s], SSE sum of squared residuals over both channels, 1-R2 unexplained fraction.
here = fileparts(mfilename('fullpath'));
S = load(fullfile(here, '..', 'Test2_calibration_results.mat')); R = S.RESULTS;
fprintf('source stamp %s, MATLAB %s\n', R.stamp, R.matlab_version);
for c = ["E0", "E1"]
    k = R.cases.(c); z = k.telemetry; r3 = z.res3; r4 = z.res4; n = numel(z.t);
    sse = sum(r3.^2) + sum(r4.^2);
    fprintf('\n== %s, %d samples per channel\n', c, n);
    fprintf('rms res3 %.3f N m, rms res4 %.3f N, saddle share of SSE %.4f\n', rms(r3), rms(r4), sum(r3.^2)/sse);
    fprintf('share of SSE in the last sample (t = %.4f s): %.4f\n', z.t(n), (r3(n)^2 + r4(n)^2)/sse);
    near3 = near_reversal(z.qd3); near4 = near_reversal(z.qd4);
    fprintf('crowd velocity reversals: %d rows within 3 samples, share of crowd SSE %.4f\n', nnz(near4), sum(r4(near4).^2)/sum(r4.^2));
    fprintf('saddle velocity reversals: %d rows within 3 samples, share of saddle SSE %.4f\n', nnz(near3), sum(r3(near3).^2)/sum(r3.^2));
    e = true(n, 1); e(n) = false;
    fprintf('without the last sample: reversal rows hold %.4f (crowd) and %.4f (saddle) of the SSE left\n', ...
        sum(r4(near4 & e).^2)/sum(r4(e).^2), sum(r3(near3 & e).^2)/sum(r3(e).^2));
    fprintf('largest friction: saddle viscous %.1f and Coulomb %.1f N m; crowd viscous %.1f and Coulomb %.1f N\n', ...
        R.truth.fv3*max(abs(z.qd3)), R.truth.fc3, R.truth.fv4*max(abs(z.qd4)), R.truth.fc4);
end
fprintf('\nResidual RMS at which gate G6 (R2 > 0.9999) would start to fail:\n');
for c = ["E0", "E1", "combined"]
    k = R.cases.(c); fprintf('%s: %.0f N/Nm (run gave %.2f)\n', c, k.res_rms*sqrt(1e-4/(1 - k.R2)), k.res_rms);
end

function near = near_reversal(v)
    n = numel(v); near = false(n, 1);
    for j = find(diff(sign(v)) ~= 0)', near(max(1, j-2):min(n, j+3)) = true; end
end
