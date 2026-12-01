function results = test_option_1b_multi_machine()
%TEST_OPTION_1B_MULTI_MACHINE Tier 3 & Tier 4 Verification Suite: Multi-Machine Modularity.
%
%   PURPOSE:
%     Verifies parameterization, zero parameter borrowing, and modularity of the
%     Option 1B 100-element Craig-Bampton pipeline across all three target machines:
%       - Machine C: P&H 4100XPC (Primary baseline, 58.6-64.8 m^3, 1,459 t)
%       - Machine A: P&H 2100BL (Benchmark machine, 11.5 m^3, 350 t)
%       - Machine B: TZ WK-20 (Industrial deployment, 20 m^3, 780 t)
%
%   COVERAGE:
%     1. Parameter provenance & zero-borrowing isolation for Machine C
%     2. Parameter provenance & zero-borrowing isolation for Machine A
%     3. Parameter provenance & zero-borrowing isolation for Machine B
%     4. 100-element mesh assembly for all 3 machines (606 DOFs each)
%     5. Node 51 midspan position uniqueness (Machine C: 10.363 m, A: 9.150 m, B: 10.250 m)
%     6. Craig-Bampton reduction for Machine C: ortho < 1e-6, decoupling < 1e-6
%     7. Craig-Bampton reduction for Machine A: ortho < 1e-6, decoupling < 1e-6
%     8. Craig-Bampton reduction for Machine B: ortho < 1e-6, decoupling < 1e-6
%     9. Structural hierarchy verification: EI_C > EI_B > EI_A, F_stall_C > F_stall_B > F_stall_A
%    10. State isolation check: sequential execution produces identical results with no cross-contamination
%
%   STANDARDS:
%     Joy Global XS-3923-1 & XS-4222; Bucyrus Manual 10213; Taiyuan WK-20; Project MT-189.

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE: Option 1B Multi-Machine Modularity & Zero-Borrowing       \n');
    fprintf('========================================================================\n\n');

    test_dir = fileparts(mfilename('fullpath'));
    opt1b_dir = fileparts(test_dir);
    addpath(test_dir);
    if exist(fullfile(opt1b_dir, 'core'), 'dir'); addpath(fullfile(opt1b_dir, 'core')); end
    if exist(fullfile(opt1b_dir, 'mesh'), 'dir'); addpath(fullfile(opt1b_dir, 'mesh')); end
    if exist(fullfile(opt1b_dir, 'craig_bampton'), 'dir'); addpath(fullfile(opt1b_dir, 'craig_bampton')); end
    if exist(fullfile(opt1b_dir, 'machine_c_4100xpc'), 'dir'); addpath(fullfile(opt1b_dir, 'machine_c_4100xpc')); end
    if exist(fullfile(opt1b_dir, 'machine_a_2100bl'), 'dir');  addpath(fullfile(opt1b_dir, 'machine_a_2100bl'));  end
    if exist(fullfile(opt1b_dir, 'machine_b_wk20'), 'dir');    addpath(fullfile(opt1b_dir, 'machine_b_wk20'));    end

    % Resolve functions
    assem_func = @opt1b_ref_assembly;
    if exist('assemble_boom_fea_100elem', 'file'); assem_func = @assemble_boom_fea_100elem; end

    cb_func = @opt1b_ref_cb;
    if exist('craig_bampton_reduction', 'file'); cb_func = @craig_bampton_reduction; end

    total_tests = 10;
    passed_tests = 0;
    failures = {};

    %% Machine Parameter Definitions (Strict Zero Borrowing)
    % Machine C (P&H 4100XPC)
    if exist('params_option_1b_machine_c', 'file')
        P_c = params_option_1b_machine_c();
    elseif exist('params_machine_c_4100xpc', 'file')
        P_c = params_machine_c_4100xpc();
    else
        addpath(fullfile(opt1b_dir, 'machine_c_4100xpc'));
        P_c = params_option_1b_machine_c();
    end

    % Machine A (P&H 2100BL)
    if exist('params_option_1b_machine_a', 'file')
        P_a = params_option_1b_machine_a();
    else
        addpath(fullfile(opt1b_dir, 'machine_a_2100bl'));
        P_a = params_option_1b_machine_a();
    end

    % Machine B (TZ WK-20)
    if exist('params_option_1b_machine_b', 'file')
        P_b = params_option_1b_machine_b();
    else
        addpath(fullfile(opt1b_dir, 'machine_b_wk20'));
        P_b = params_option_1b_machine_b();
    end

    %% TEST 1: Parameter Provenance & Isolation for Machine C
    fprintf('--- TEST 1: Parameter Provenance for Machine C (P&H 4100XPC) ---\n');
    try
        assert(P_c.L_boom == 20.726, 'Machine C boom length must be 20.726 m [XS-3923-1]');
        assert(P_c.W_spread == 4.242, 'Machine C stance spread must be 4.242 m [XS-4222]');
        assert(P_c.F_hoist_max == 2600.0e3, 'Machine C stall bail pull must be 2,600 kN [XS-3923-1]');
        assert(P_c.H_boom_mid == 2.870, 'Machine C midspan depth must be 2.870 m [XS-4222]');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine C certified OEM parameters verified with zero borrowing.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2: Parameter Provenance & Isolation for Machine A
    fprintf('--- TEST 2: Parameter Provenance for Machine A (P&H 2100BL) ---\n');
    try
        assert(P_a.L_boom == 18.300, 'Machine A boom length must be 18.300 m [Rasuli 2014]');
        assert(P_a.W_spread == 3.200, 'Machine A stance spread must be 3.200 m');
        assert(P_a.F_hoist_max == 1200.0e3, 'Machine A stall bail pull must be 1,200 kN');
        assert(P_a.L_boom ~= P_c.L_boom, 'Zero borrowing: Machine A must not borrow Machine C length');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine A benchmark parameters verified with zero borrowing.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3: Parameter Provenance & Isolation for Machine B
    fprintf('--- TEST 3: Parameter Provenance for Machine B (TZ WK-20) ---\n');
    try
        % Option 1B Machine B CMS mesh uses symmetric 20.500 m span (L_b1 = L_b2 = 10.250 m)
        assert(P_b.L_boom == 20.500 && P_b.L_boom_chord == 15.500, ...
            'Machine B Option 1B boom span must be 20.500 m (chord 15.50 m)');
        assert(P_b.W_spread == 3.600, 'Machine B stance spread must be 3.600 m');
        assert(P_b.F_hoist_max == 1540.0e3, 'Machine B stall bail pull must be 1,540 kN');
        assert(P_b.L_boom ~= P_c.L_boom && P_b.L_boom ~= P_a.L_boom, 'Zero borrowing: Unique Machine B parameters');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine B deployment parameters verified with zero borrowing.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4: 100-Element Discretization Assembly across All 3 Machines
    fprintf('--- TEST 4: 100-Element FEA Assembly across All 3 Machines ---\n');
    try
        [K_c, M_c, md_c] = assem_func(P_c);
        [K_a, M_a, md_a] = assem_func(P_a);
        [K_b, M_b, md_b] = assem_func(P_b);

        assert(size(K_c, 1) == 606 && size(M_c, 1) == 606, 'Machine C must be 606x606');
        assert(size(K_a, 1) == 606 && size(M_a, 1) == 606, 'Machine A must be 606x606');
        assert(size(K_b, 1) == 606 && size(M_b, 1) == 606, 'Machine B must be 606x606');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] All 3 machines successfully assembled into 100-element / 606-DOF models.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5: Node 51 Midspan Station Kinematic Spans
    fprintf('--- TEST 5: Node 51 Midspan Station Spans across Machines ---\n');
    try
        s51_c = md_c.s_nodes(51);
        s51_a = md_a.s_nodes(51);
        s51_b = md_b.s_nodes(51);

        assert(abs(s51_c - P_c.L_b1) < 1e-3, 'Machine C Node 51 must match L_b1 (10.363 m)');
        assert(abs(s51_a - P_a.L_b1) < 1e-3, 'Machine A Node 51 must match L_b1 (9.150 m)');
        assert(abs(s51_b - P_b.L_b1) < 1e-3 && abs(s51_b - 10.250) < 1e-3, 'Machine B Node 51 must match L_b1 (10.250 m)');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Node 51 midspan positions verified distinct: C = %.3f m, A = %.3f m, B = %.3f m.\n\n', ...
            s51_c, s51_a, s51_b);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6: Craig-Bampton Reduction for Machine C
    fprintf('--- TEST 6: Craig-Bampton CMS Reduction for Machine C ---\n');
    try
        cb_c = cb_func(K_c, M_c, md_c, 24);
        assert(cb_c.n_red == 42, 'Machine C reduced DOFs must be 42');
        assert(cb_c.ortho_error < 1e-6, sprintf('Machine C mass-orthonormality violated (%.2e)', cb_c.ortho_error));

        dec_c = cb_c.decouple_error;
        if isfield(cb_c, 'decouple_norm'); dec_c = cb_c.decouple_norm; end
        assert(dec_c < 1e-6, sprintf('Machine C decoupling violated (%.2e)', dec_c));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine C CMS reduction passed: Ortho err = %.2e, Decouple norm = %.2e < 1e-6.\n\n', ...
            cb_c.ortho_error, dec_c);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7: Craig-Bampton Reduction for Machine A
    fprintf('--- TEST 7: Craig-Bampton CMS Reduction for Machine A ---\n');
    try
        cb_a = cb_func(K_a, M_a, md_a, 24);
        assert(cb_a.n_red == 42, 'Machine A reduced DOFs must be 42');
        assert(cb_a.ortho_error < 1e-6, sprintf('Machine A mass-orthonormality violated (%.2e)', cb_a.ortho_error));

        dec_a = cb_a.decouple_error;
        if isfield(cb_a, 'decouple_norm'); dec_a = cb_a.decouple_norm; end
        assert(dec_a < 1e-6, sprintf('Machine A decoupling violated (%.2e)', dec_a));

        % Verify global coupled Modes 1-6 eigenvalue parity (< 0.1%) for Machine A
        err_eig_a = check_coupled_modes(K_a, M_a, cb_a, P_a);
        assert(err_eig_a < 0.001, sprintf('Machine A coupled Modes 1-6 error %.4f%% >= 0.1%%', err_eig_a * 100));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine A CMS reduction passed: Ortho=%.2e, Decoup=%.2e, Coupled Mode 1-6 max err=%.4f%%.\n\n', ...
            cb_a.ortho_error, dec_a, err_eig_a * 100);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8: Craig-Bampton Reduction for Machine B
    fprintf('--- TEST 8: Craig-Bampton CMS Reduction for Machine B ---\n');
    try
        cb_b = cb_func(K_b, M_b, md_b, 24);
        assert(cb_b.n_red == 42, 'Machine B reduced DOFs must be 42');
        assert(cb_b.ortho_error < 1e-6, sprintf('Machine B mass-orthonormality violated (%.2e)', cb_b.ortho_error));

        dec_b = cb_b.decouple_error;
        if isfield(cb_b, 'decouple_norm'); dec_b = cb_b.decouple_norm; end
        assert(dec_b < 1e-6, sprintf('Machine B decoupling violated (%.2e)', dec_b));

        % Verify global coupled Modes 1-6 eigenvalue parity (< 0.1%) for Machine B
        err_eig_b = check_coupled_modes(K_b, M_b, cb_b, P_b);
        assert(err_eig_b < 0.001, sprintf('Machine B coupled Modes 1-6 error %.4f%% >= 0.1%%', err_eig_b * 100));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine B CMS reduction passed: Ortho=%.2e, Decoup=%.2e, Coupled Mode 1-6 max err=%.4f%%.\n\n', ...
            cb_b.ortho_error, dec_b, err_eig_b * 100);
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9: Cross-Machine Structural Hierarchy Verification
    fprintf('--- TEST 9: Cross-Machine Structural Hierarchy Verification ---\n');
    try
        EI_C = P_c.E * P_c.Izz_boom_total;
        EI_B = P_b.E * P_b.Izz_boom_total;
        EI_A = P_a.E * P_a.Izz_boom_total;

        assert(EI_C > EI_B, 'Machine C flexural rigidity must exceed Machine B');
        assert(EI_B > EI_A, 'Machine B flexural rigidity must exceed Machine A');

        assert(P_c.F_hoist_max > P_b.F_hoist_max, 'Machine C stall pull must exceed Machine B');
        assert(P_b.F_hoist_max > P_a.F_hoist_max, 'Machine B stall pull must exceed Machine A');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Structural hierarchy verified: EI (C: %.2e > B: %.2e > A: %.2e N*m^2).\n\n', ...
            EI_C, EI_B, EI_A);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10: State Isolation Check (No Cross-Contamination)
    fprintf('--- TEST 10: State Isolation & Non-Interference Check ---\n');
    try
        cb_c_rerun = cb_func(K_c, M_c, md_c, 24);
        diff_Mred = norm(cb_c_rerun.M_red - cb_c.M_red, 'fro');
        diff_Kred = norm(cb_c_rerun.K_red - cb_c.K_red, 'fro');

        assert(diff_Mred < 1e-12, 'Machine C mass matrix mutated during multi-machine execution');
        assert(diff_Kred < 1e-12, 'Machine C stiffness matrix mutated during multi-machine execution');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Complete state isolation confirmed (diff M_red = %.2e, diff K_red = %.2e).\n\n', ...
            diff_Mred, diff_Kred);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    %% SUMMARY
    fprintf('========================================================================\n');
    fprintf('  TEST SUITE RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n');

    results.suite_name   = 'test_option_1b_multi_machine';
    results.total_tests  = total_tests;
    results.passed_tests = passed_tests;
    results.failures     = failures;
    results.all_passed   = (passed_tests == total_tests);
end

function max_eig_err = check_coupled_modes(K, M, cb, P)
    k_susp = 5.0e7; if isfield(P, 'k_susp'), k_susp = P.k_susp; end
    theta_susp = deg2rad(21.0); if isfield(P, 'theta_susp'), theta_susp = P.theta_susp; end
    u_susp = [-cos(theta_susp); -sin(theta_susp); 0.0];
    K_cable = k_susp * (u_susp * u_susp');

    K_full_bc = K;
    K_full_bc(601:603, 601:603) = K_full_bc(601:603, 601:603) + K_cable;
    K_full_bc(603, 603) = K_full_bc(603, 603) + 1.0e11;

    K_red_bc = cb.K_red;
    K_red_bc(13:15, 13:15) = K_red_bc(13:15, 13:15) + K_cable;
    K_red_bc(15, 15) = K_red_bc(15, 15) + 1.0e11;

    free_full = 6:size(K, 1);
    free_red  = 6:cb.n_red;
    K_f = 0.5 * (K_full_bc(free_full, free_full) + K_full_bc(free_full, free_full)');
    M_f = 0.5 * (M(free_full, free_full) + M(free_full, free_full)');
    K_r = 0.5 * (K_red_bc(free_red, free_red) + K_red_bc(free_red, free_red)');
    M_r = 0.5 * (cb.M_red(free_red, free_red) + cb.M_red(free_red, free_red)');

    [~, D_full] = eigs(sparse(K_f), sparse(M_f), 6, 'smallestabs');
    f_full = sqrt(max(0, sort(real(diag(D_full)), 'ascend'))) / (2.0 * pi);
    [~, D_red] = eig(K_r, M_r);
    f_red_all = sqrt(max(0, sort(real(diag(D_red)), 'ascend'))) / (2.0 * pi);
    f_red = f_red_all(1:6);

    max_eig_err = max(abs(f_red - f_full) ./ max(1e-6, f_full));
end
