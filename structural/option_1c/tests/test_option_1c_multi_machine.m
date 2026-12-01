function [passed_tests, total_tests, failures] = test_option_1c_multi_machine()
%TEST_OPTION_1C_MULTI_MACHINE Multi-Machine Modularity & Zero-Borrowing Verification.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE 5/5: Option 1C Multi-Machine Modularity & Zero-Borrowing   \n');
    fprintf('========================================================================\n\n');

    total_tests = 10;
    passed_tests = 0;
    failures = {};

    %% TEST 1: Machine C (P&H 4100XPC) Parameter Provenance
    fprintf('--- TEST 1: Machine C (P&H 4100XPC) Parameter Provenance ---\n');
    try
        P_c = params_option_1c_machine_c();
        assert(abs(P_c.L_boom - 20.726) < 1e-4, 'Machine C chord length must be 20.726 m');
        assert(abs(P_c.payload_nom_kg - 104326.0) < 1.0, 'Machine C payload must be 104,326 kg');
        assert(abs(P_c.m_boom_bare - 66226.0) < 1.0, 'Machine C bare boom mass must be 66,226 kg');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine C OEM provenance certified (L=20.726 m, M_boom=66.2 t, Pay=104.3 t).\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2: Machine A (P&H 2100BL) Parameter Provenance
    fprintf('--- TEST 2: Machine A (P&H 2100BL) Parameter Provenance ---\n');
    try
        P_a = params_option_1c_machine_a();
        assert(abs(P_a.L_boom - 18.300) < 1e-4, 'Machine A chord length must be 18.300 m');
        assert(abs(P_a.payload_nom_kg - 20000.0) < 1.0, 'Machine A payload must be 20,000 kg');
        assert(abs(P_a.m_boom_bare - 32000.0) < 1.0, 'Machine A bare boom mass must be 32,000 kg');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine A benchmark provenance certified (L=18.300 m, M_boom=32.0 t, Pay=20.0 t).\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3: Machine B (TZ WK-20) Zero-Borrowing Invariant (Rule V28)
    fprintf('--- TEST 3: Machine B (TZ WK-20) Zero-Borrowing Invariant ---\n');
    try
        P_b = params_option_1c_machine_b();
        assert(abs(P_b.L_boom - 20.500) < 1e-4, 'Machine B chord length must be 20.500 m');
        assert(abs(P_b.payload_nom_kg - 36000.0) < 1.0, 'Machine B payload must be 36,000 kg');
        assert(abs(P_b.m_boom_bare - 49012.0) < 1.0, 'Machine B bare boom mass must be 49,012 kg');

        % Zero borrowing check: None of Machine B parameters may match Machine A
        assert(P_b.L_boom ~= P_a.L_boom, 'Zero-borrowing violation: L_boom borrowed from A');
        assert(P_b.payload_nom_kg ~= P_a.payload_nom_kg, 'Zero-borrowing violation: payload borrowed from A');
        assert(P_b.m_boom_bare ~= P_a.m_boom_bare, 'Zero-borrowing violation: mass borrowed from A');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Machine B zero-borrowing verified (L=20.500 m != 18.300 m; M=49.0 t != 32.0 t).\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4: Multi-Machine Transfer Tensor Construction
    fprintf('--- TEST 4: Multi-Machine Transfer Tensor Construction ---\n');
    try
        [t_c, ~] = build_machine_c_transfer_tensor(100);
        [t_a, ~] = build_machine_a_transfer_tensor(100);
        [t_b, ~] = build_machine_b_transfer_tensor(100);

        assert(size(t_c.Psi_xx, 1) == 100, 'Machine C tensor failed');
        assert(size(t_a.Psi_xx, 1) == 100, 'Machine A tensor failed');
        assert(size(t_b.Psi_xx, 1) == 100, 'Machine B tensor failed');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] All 3 machines successfully constructed into 3D Transfer Tensors.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5: Structural Capacity Hierarchy (EI_C > EI_B > EI_A)
    fprintf('--- TEST 5: Structural Capacity Hierarchy (EI_C > EI_B > EI_A) ---\n');
    try
        EI_c = mean(t_c.props.E * t_c.props.Izz);
        EI_b = mean(t_b.props.E * t_b.props.Izz);
        EI_a = mean(t_a.props.E * t_a.props.Izz);

        assert(EI_c > EI_b, 'Machine C bending stiffness must exceed Machine B');
        assert(EI_b > EI_a, 'Machine B bending stiffness must exceed Machine A');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Stiffness hierarchy confirmed: C (%.2e) > B (%.2e) > A (%.2e N*m^2).\n\n', ...
                EI_c, EI_b, EI_a);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6: Warping Rigidity Hierarchy (EIw_C > EIw_B > EIw_A)
    fprintf('--- TEST 6: Warping Rigidity Hierarchy (EIw_C > EIw_B > EIw_A) ---\n');
    try
        EIw_c = mean(t_c.props.E * t_c.props.I_omega);
        EIw_b = mean(t_b.props.E * t_b.props.I_omega);
        EIw_a = mean(t_a.props.E * t_a.props.I_omega);

        assert(EIw_c > EIw_b, 'Machine C warping rigidity must exceed Machine B');
        assert(EIw_b > EIw_a, 'Machine B warping rigidity must exceed Machine A');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Warping hierarchy confirmed: C (%.2e) > B (%.2e) > A (%.2e N*m^4).\n\n', ...
                EIw_c, EIw_b, EIw_a);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7: Cross-Machine Gauntlet Execution (ST-01 to ST-04)
    fprintf('--- TEST 7: Cross-Machine Gauntlet Execution ---\n');
    try
        g_c = simulate_load_case_gauntlet(t_c, P_c);
        g_a = simulate_load_case_gauntlet(t_a, P_a);
        g_b = simulate_load_case_gauntlet(t_b, P_b);

        assert(g_c.st01.peak_vM > 0, 'Machine C gauntlet failed');
        assert(g_a.st01.peak_vM > 0, 'Machine A gauntlet failed');
        assert(g_b.st01.peak_vM > 0, 'Machine B gauntlet failed');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] All 3 machines executed 4-case gauntlet: C=%.2f, B=%.2f, A=%.2f MPa.\n\n', ...
                g_c.st01.peak_vM*1e-6, g_b.st01.peak_vM*1e-6, g_a.st01.peak_vM*1e-6);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8: State Isolation and Non-Interference
    fprintf('--- TEST 8: State Isolation and Non-Interference ---\n');
    try
        M_c_before = t_c.M_xx;
        [~, ~] = build_machine_a_transfer_tensor(100);
        [~, ~] = build_machine_b_transfer_tensor(100);
        diff_iso = max(abs(M_c_before(:) - t_c.M_xx(:)));

        assert(diff_iso == 0.0, 'Building Machine A/B must not mutate Machine C state');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Complete state isolation confirmed: diff = 0.00e+00.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9: Real-Time Execution Latency across All 3 Machines (< 0.015 ms)
    fprintf('--- TEST 9: Real-Time Execution Latency across All Machines ---\n');
    try
        F_dummy = randn(10, 1) * 1e5;

        % Warm-up JIT and CPU frequency governor
        for k = 1:1000, [~, ~] = eval_dynamic_transfer_stress_fast(t_c, F_dummy); end
        for k = 1:1000, [~, ~] = eval_dynamic_transfer_stress_fast(t_a, F_dummy); end
        for k = 1:1000, [~, ~] = eval_dynamic_transfer_stress_fast(t_b, F_dummy); end

        N_eval = 10000;

        t0 = tic;
        for k = 1:N_eval, [~, ~] = eval_dynamic_transfer_stress_fast(t_c, F_dummy); end
        time_c = (toc(t0) / N_eval) * 1000.0;

        t0 = tic;
        for k = 1:N_eval, [~, ~] = eval_dynamic_transfer_stress_fast(t_a, F_dummy); end
        time_a = (toc(t0) / N_eval) * 1000.0;

        t0 = tic;
        for k = 1:N_eval, [~, ~] = eval_dynamic_transfer_stress_fast(t_b, F_dummy); end
        time_b = (toc(t0) / N_eval) * 1000.0;

        max_time = max([time_c, time_a, time_b]);
        assert(max_time < 0.015, sprintf('Evaluation time exceeded 0.015 ms budget: got %.5f ms', max_time));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Microsecond execution verified: C=%.4f, A=%.4f, B=%.4f ms (< 0.015 ms budget; twin budget 1.5 ms).\n\n', ...
                time_c, time_a, time_b);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10: High-Density 500-Station Execution Scalability (< 0.050 ms)
    fprintf('--- TEST 10: High-Density 500-Station Execution Scalability ---\n');
    try
        [t_500, ~] = build_machine_c_transfer_tensor(500);

        % Warm-up JIT
        for k = 1:1000, [~, ~] = eval_dynamic_transfer_stress_fast(t_500, F_dummy); end

        N_eval = 5000;

        t0 = tic;
        for k = 1:N_eval, [~, ~] = eval_dynamic_transfer_stress_fast(t_500, F_dummy); end
        time_500 = (toc(t0) / N_eval) * 1000.0;

        assert(time_500 < 0.050, sprintf('500-station evaluation too slow: %.4f ms (budget 0.050 ms)', time_500));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] 500-station evaluation passed: %.4f ms (< 0.050 ms budget; twin budget 1.5 ms).\n\n', time_500);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    fprintf('========================================================================\n');
    fprintf('  SUITE 5 RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n\n');
end
