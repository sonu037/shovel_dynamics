function [passed_tests, total_tests, failures] = test_option_1c_transfer_tensor()
%TEST_OPTION_1C_TRANSFER_TENSOR Verification Suite for 3D Stress Transfer Tensor.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE 2/5: Option 1C 3D Dynamic Stress Transfer Tensor Operator  \n');
    fprintf('========================================================================\n\n');

    total_tests = 10;
    passed_tests = 0;
    failures = {};

    [tensor_data, P] = build_machine_c_transfer_tensor(100);

    %% TEST 1: Tensor Dimensional Integrity
    fprintf('--- TEST 1: Tensor Dimensional Integrity ---\n');
    try
        [N_stat, N_quad, N_chan] = size(tensor_data.Psi_xx);
        assert(N_stat == 100, 'Must have 100 stations');
        assert(N_quad == 4, 'Must have 4 quadrant fibers');
        assert(N_chan == 10, 'Must have 10 load channels');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Tensor dimensions verified: 100 stations x 4 fibers x 10 load channels.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2: Zero-Load State Identity
    fprintf('--- TEST 2: Zero-Load State Identity (F = 0 -> sigma = 0) ---\n');
    try
        F_zero = zeros(10, 1);
        res_zero = eval_dynamic_transfer_stress(tensor_data, F_zero);

        norm_s = norm(res_zero.sigma_vM(:));
        assert(norm_s < 1e-14, sprintf('Zero load must give zero stress (got %.2e)', norm_s));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Zero load yields zero stress identically: norm = %.2e < 1e-14.\n\n', norm_s);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3: Principle of Linear Superposition
    fprintf('--- TEST 3: Principle of Linear Superposition (f(2F) == 2f(F)) ---\n');
    try
        F1 = randn(10, 1) * 1e5;
        res1 = eval_dynamic_transfer_stress(tensor_data, F1);
        res2 = eval_dynamic_transfer_stress(tensor_data, 2.0 * F1);

        diff_lin = max(abs(res2.sigma_xx(:) - 2.0 * res1.sigma_xx(:))) / max(abs(res1.sigma_xx(:)));
        assert(diff_lin < 1e-12, sprintf('Superposition violated: err = %.2e', diff_lin));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Linear superposition verified: rel diff = %.2e < 1e-12.\n\n', diff_lin);
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4: Top vs Bottom Flange Bending Sign Inversion
    fprintf('--- TEST 4: Top vs Bottom Flange Bending Sign Inversion ---\n');
    try
        % Channel 4 is Fy cutting. In downward bending:
        % Top fibers (TL, TR: q=1,2) should be in compression (sigma < 0)
        % Bottom fibers (BL, BR: q=3,4) should be in tension (sigma > 0)
        s_top = tensor_data.Psi_xx(51, 1, 4); % Top-Left
        s_bot = tensor_data.Psi_xx(51, 3, 4); % Bottom-Left

        assert(s_top * s_bot < 0, 'Top and bottom flanges must have opposite signs under flexure');
        assert(s_bot > 0, 'Bottom flange must be in tension under downward cut');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Flange sign inversion confirmed: Top = %.2e Pa/N (comp), Bot = %.2e Pa/N (tens).\n\n', ...
                s_top, s_bot);
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5: Left vs Right Flange Symmetry under Symmetric Cut
    fprintf('--- TEST 5: Left vs Right Flange Symmetry under Symmetric Cut ---\n');
    try
        % Channel 4 (Fy_cut) is symmetric. Left flange (TL: q=1) must match Right flange (TR: q=2)
        s_left  = tensor_data.Psi_xx(:, 1, 4);
        s_right = tensor_data.Psi_xx(:, 2, 4);
        diff_sym = max(abs(s_left - s_right)) / max(abs(s_left));

        assert(diff_sym < 1e-12, 'Symmetric cut must yield identical stresses in left and right flanges');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Planar symmetry verified: rel diff = %.2e < 1e-12.\n\n', diff_sym);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6: Asymmetric Lateral Bite Differential Web Stresses
    fprintf('--- TEST 6: Asymmetric Lateral Bite Differential Web Stresses ---\n');
    try
        % Channel 5 (Fz_cut) is out-of-plane. Left flange (TL: q=1) and Right flange (TR: q=2)
        % must have opposite sign lateral bending contributions
        s_left_lat  = tensor_data.Psi_xx(51, 1, 5);
        s_right_lat = tensor_data.Psi_xx(51, 2, 5);

        assert(s_left_lat * s_right_lat < 0, 'Lateral cut must produce opposite signs across boom width');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Lateral bending confirmed: Left = %.2e, Right = %.2e Pa/N.\n\n', ...
                s_left_lat, s_right_lat);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7: Fast-Path vs Full Evaluator Parity
    fprintf('--- TEST 7: Fast-Path vs Full Evaluator Parity ---\n');
    try
        F_test = [1646.0e3; 480.0e3; 150.0e3; 1000.0e3; 280.0e3; P.payload_nom_kg*P.g; 0; 0; 0; 0];
        res_full = eval_dynamic_transfer_stress(tensor_data, F_test);
        [s_vM_fast, p_hot_fast] = eval_dynamic_transfer_stress_fast(tensor_data, F_test);

        diff_fast = max(abs(s_vM_fast(:) - res_full.sigma_vM(:))) / max(res_full.sigma_vM(:));
        assert(diff_fast < 1e-12, 'Fast evaluator must be mathematically identical to full evaluator');
        assert(abs(p_hot_fast - res_full.peak_hotspot) < 1e-6, 'Peak hotspot must match');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Fast-path exact parity confirmed: max diff = %.2e < 1e-12.\n\n', diff_fast);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8: Kinematic Sensitivity to Crowd Extension d_4
    fprintf('--- TEST 8: Kinematic Sensitivity to Crowd Extension d_4 ---\n');
    try
        q1 = struct('theta_3', deg2rad(-15.0), 'd_4', 5.0, 'theta_1', 0.0);
        q2 = struct('theta_3', deg2rad(-15.0), 'd_4', 12.0, 'theta_1', 0.0);

        t1 = build_3d_stress_transfer_tensor(P, q1, tensor_data.x_stations, tensor_data.props);
        t2 = build_3d_stress_transfer_tensor(P, q2, tensor_data.x_stations, tensor_data.props);

        % Higher extension d_4 should produce higher bending moments from dipper teeth
        M_saddle1 = abs(t1.Psi_xx(51, 3, 4));
        M_saddle2 = abs(t2.Psi_xx(51, 3, 4));

        assert(M_saddle2 > M_saddle1, 'Higher crowd extension must produce higher saddle bending stress');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Kinematic sensitivity verified: d4=5m (%.2e) < d4=12m (%.2e Pa/N).\n\n', ...
                M_saddle1, M_saddle2);
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9: Reciprocity and Channel Independence
    fprintf('--- TEST 9: Reciprocity and Channel Independence ---\n');
    try
        % Ensure channels produce linearly independent stress signatures
        M_all = tensor_data.M_xx;
        rank_M = rank(M_all);
        assert(rank_M >= 7, 'Load channels must provide linearly independent stress fields');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Channel rank verified: rank(Psi) = %d >= 7.\n\n', rank_M);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10: Hot-Spot Scaling Verification
    fprintf('--- TEST 10: Hot-Spot Scaling Verification (FAT 71 & FAT 80) ---\n');
    try
        F_nom = [1000.0e3; 0; 0; 0; 0; 0; 0; 0; 0; 0];
        res = eval_dynamic_transfer_stress(tensor_data, F_nom);

        % Station 1 Kt should be 2.85
        ratio_trunnion = res.sigma_hotspot(1, 1) / res.sigma_vM(1, 1);
        % Station 51 Kt should be 2.50
        ratio_saddle   = res.sigma_hotspot(51, 1) / res.sigma_vM(51, 1);

        assert(abs(ratio_trunnion - 2.85) < 1e-4, 'Trunnion Kt must be 2.85');
        assert(abs(ratio_saddle - 2.50) < 1e-4, 'Saddle Kt must be 2.50');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Hot-spot factors correctly localized: Trunnion Kt=%.2f, Saddle Kt=%.2f.\n\n', ...
                ratio_trunnion, ratio_saddle);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    fprintf('========================================================================\n');
    fprintf('  SUITE 2 RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n\n');
end
