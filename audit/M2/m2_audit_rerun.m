function m2_audit_rerun(root)
%M2_AUDIT_RERUN  Re-simulate selected M2 cases with the CURRENT committed model and compare
%   with the archived results. Every archived recover_load result carries a DIRTY flag, so this
%   checks that today's M2_LoadInjection.slx + recover_load.m reproduce them.
%   Nothing is saved: 'Save' is false and the model is closed without saving.
%   Audit date: 2026-11-19.
if nargin < 1, root = pwd; end
addpath(root, fullfile(root, 'M1', 'scripts'), fullfile(root, 'M2', 'scripts'), fullfile(root, 'M2', 'model'));
cases = { ...
  'M2/experiments/01_zero_force/M2_null.mat',                         {'Amplitude', 0}; ...
  'M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat',        {}; ...
  'M2/experiments/02_known_load/M2_100kN_0p1111Hz_s-1p32.mat',        {'Station', -1.32}; ...
  'M2/experiments/03_amplitude_sweep/M2_03_10kN.mat',                 {'Amplitude', 10e3}; ...
  'M2/experiments/03_amplitude_sweep/M2_03_1000kN.mat',               {'Amplitude', 1000e3}; ...
  'M2/experiments/00_design/M2_crowdparam_control.mat',               {'CrowdAmplitude', 1}};
for k = 1:size(cases, 1)
    S = load(fullfile(root, cases{k, 1}), 'R'); A = S.R;
    B = recover_load(cases{k, 2}{:}, 'Save', false, 'CaseName', 'audit_rerun');
    dsig = max(abs(B.sig.tau3_meas - A.sig.tau3_meas)) / max(abs(A.sig.tau3_meas));
    dq   = max(abs(B.sig.q3 - A.sig.q3));
    if A.isNull
        fprintf('AUDIT-RERUN %-34s floor q3 %.6e (archived %.6e)  d4 %.6e (archived %.6e)  max rel d(tau3_meas) %.2e  max |dq3| %.2e\n', ...
            cases{k, 1}(max(strfind(cases{k, 1}, '/')) + 1:end), B.q3.maxAbsResidual, A.q3.maxAbsResidual, B.d4.maxAbsResidual, A.d4.maxAbsResidual, dsig, dq);
    else
        fprintf('AUDIT-RERUN %-34s slope %.6f (archived %.6f)  1-R2 %.6e (archived %.6e)  max rel d(tau3_meas) %.2e  max |dq3| %.2e\n', ...
            cases{k, 1}(max(strfind(cases{k, 1}, '/')) + 1:end), B.q3.slope, A.q3.slope, B.q3.oneMinusR2, A.q3.oneMinusR2, dsig, dq);
    end
end
bdclose('all');
end
