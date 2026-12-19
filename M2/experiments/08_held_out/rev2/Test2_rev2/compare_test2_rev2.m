% COMPARE_TEST2_REV2  Read-only comparison of the Test2 rev2 result with the recorded 18 Nov 2026 result.
% Compares every numeric field stored per case, beyond the printed digits. Nothing is fitted or simulated.
here = fileparts(mfilename('fullpath'));
A = load(fullfile(here, '..', 'Test2_calibration_results.mat')); A = A.RESULTS;
B = load(fullfile(here, 'Test2_rev2_results.mat')); B = B.RESULTS;
fprintf('old: stamp %s, commit %s, dirty %d, MATLAB %s\n', A.stamp, A.commit, A.dirty, A.matlab_version);
fprintf('new: stamp %s, commit %s, dirty %d, MATLAB %s\n', B.stamp, B.commit, B.dirty, B.matlab_version);
fprintf('input MD5 equal %d, truth equal %d, all_pass old %d new %d\n', strcmp(A.md5, B.md5), isequal(A.truth, B.truth), A.all_pass, B.all_pass);
for c = ["E0", "E1", "combined"]
    a = A.cases.(c); b = B.cases.(c);
    fprintf('\n== %s (pass old %d new %d, gates equal %d)\n', c, a.pass, b.pass, isequal(a.gates, b.gates));
    for f = string(fieldnames(a))'
        if ~isnumeric(a.(f)), continue, end
        x = a.(f)(:); y = b.(f)(:); d = max(abs(x - y)); s = max(abs(x));
        fprintf('%-12s largest |new - old| %.3e, relative to largest value %.3e\n', f, d, d/max(s, realmin));
    end
    if isfield(a, 'telemetry')
        for f = string(fieldnames(a.telemetry))'
            x = a.telemetry.(f); y = b.telemetry.(f); fprintf('signal %-9s identical %d, largest |new - old| %.3e\n', f, isequal(x, y), max(abs(x - y)));
        end
    end
end
