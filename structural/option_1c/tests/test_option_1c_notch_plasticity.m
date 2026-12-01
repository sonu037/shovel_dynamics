function [passed_tests, total_tests, failures] = test_option_1c_notch_plasticity()
%TEST_OPTION_1C_NOTCH_PLASTICITY Verification Suite for Cyclic Notch Plasticity.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE 4/5: Option 1C Cyclic Notch Plasticity Engine (Neuber-R.O.)\n');
    fprintf('========================================================================\n\n');

    total_tests = 10;
    passed_tests = 0;
    failures = {};

    mat_params.E       = 205.0e9; % [Pa] Young's modulus
    mat_params.sigma_y = 345.0e6; % [Pa] ASTM A572 Gr 50 / Q345 yield
    mat_params.H_prime = 780.0e6; % [Pa] Cyclic strength coefficient
    mat_params.n_prime = 0.150;   % Cyclic strain hardening exponent

    %% TEST 1: Elastic Regime Identity (sigma <= sigma_y)
    fprintf('--- TEST 1: Elastic Regime Identity (sigma <= sigma_y) ---\n');
    try
        s_elastic = 250.0e6; % 250 MPa < 345 MPa
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        assert(~res.is_plastic, 'Should not yield in elastic regime');
        assert(abs(res.sigma_local - s_elastic) < 1e-6, 'Local stress must equal elastic stress');
        assert(abs(res.delta_eps_p) < 1e-15, 'Plastic strain must be zero');
        assert(abs(res.relax_ratio - 1.0) < 1e-6, 'Relaxation ratio must be exactly 1.0');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Elastic identity verified: sigma_local = %.2f MPa, eps_p = 0.0.\n\n', res.sigma_local * 1e-6);
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2: Plastic Yielding Trigger (sigma > sigma_y)
    fprintf('--- TEST 2: Plastic Yielding Trigger (sigma > sigma_y) ---\n');
    try
        s_elastic = 450.0e6; % 450 MPa > 345 MPa
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        assert(res.is_plastic, 'Must trigger plastic yielding');
        assert(res.sigma_local < s_elastic, 'True stress must be less than fictitious elastic stress');
        assert(res.sigma_local > 0.5 * mat_params.sigma_y, 'True stress must be substantial');
        assert(res.delta_eps_p > 0.0, 'Plastic strain must be positive');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Plastic trigger verified: elastic=%.2f MPa -> local=%.2f MPa, eps_p=%.4f%%.\n\n', ...
                s_elastic * 1e-6, res.sigma_local * 1e-6, res.delta_eps_p * 100.0);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3: Neuber Total Strain Energy Density Conservation
    fprintf('--- TEST 3: Neuber Total Strain Energy Density Conservation ---\n');
    try
        s_elastic = 500.0e6; % 500 MPa
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        % Neuber: sigma_local * eps_local == sigma_elastic^2 / E
        lhs_energy = res.sigma_local * res.eps_local;
        rhs_energy = (s_elastic^2) / mat_params.E;
        rel_energy_err = abs(lhs_energy - rhs_energy) / rhs_energy;

        assert(rel_energy_err < 1e-6, sprintf('Neuber energy conservation violated: err = %.2e', rel_energy_err));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Neuber energy density conserved: rel error = %.2e < 1e-6.\n\n', rel_energy_err);
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4: Ramberg-Osgood Cyclic Constitutive Consistency
    fprintf('--- TEST 4: Ramberg-Osgood Cyclic Constitutive Consistency ---\n');
    try
        s_elastic = 480.0e6;
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        % eps_expected = s_local/E + (s_local/H')^(1/n')
        eps_ro = (res.sigma_local / mat_params.E) + (res.sigma_local / mat_params.H_prime)^(1.0 / mat_params.n_prime);
        diff_eps = abs(res.eps_local - eps_ro) / res.eps_local;

        assert(diff_eps < 1e-8, 'Ramberg-Osgood constitutive curve must be satisfied');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Ramberg-Osgood curve satisfied: err = %.2e < 1e-8.\n\n', diff_eps);
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5: Monotonic Growth of Plastic Strain with Load
    fprintf('--- TEST 5: Monotonic Growth of Plastic Strain with Load ---\n');
    try
        s_test = linspace(360e6, 600e6, 6);
        eps_p_arr = zeros(1, 6);
        for k = 1:6
            r_k = solve_neuber_notch_plasticity(s_test(k), mat_params);
            eps_p_arr(k) = r_k.delta_eps_p;
        end

        assert(all(diff(eps_p_arr) > 0), 'Plastic strain must grow monotonically with increasing notch stress');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Plastic strain monotonicity verified: %.4f%% -> %.4f%%.\n\n', ...
                eps_p_arr(1)*100, eps_p_arr(end)*100);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6: Newton-Raphson Fast Convergence (< 10 Iterations)
    fprintf('--- TEST 6: Newton-Raphson Fast Convergence (< 10 Iterations) ---\n');
    try
        s_elastic = 550.0e6;
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        assert(res.iterations < 10, sprintf('Newton solver took too many iterations: %d', res.iterations));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Quadratic convergence verified: converged in %d iterations (< 10).\n\n', res.iterations);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7: Stress Relaxation Factor Range
    fprintf('--- TEST 7: Stress Relaxation Factor Range ---\n');
    try
        s_elastic = 480.0e6;
        res = solve_neuber_notch_plasticity(s_elastic, mat_params);

        assert(res.relax_ratio > 0.60 && res.relax_ratio < 0.98, ...
            sprintf('Relaxation factor out of realistic physical range: %.3f', res.relax_ratio));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Stress relaxation factor verified: kappa_relax = %.3f (in [0.60, 0.98]).\n\n', res.relax_ratio);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8: Zero Plastic Strain under ST-01 Nominal Digging
    fprintf('--- TEST 8: Zero Plastic Strain under ST-01 Nominal Digging ---\n');
    try
        [tensor_data, P] = build_machine_c_transfer_tensor(100);
        gauntlet = simulate_load_case_gauntlet(tensor_data, P);

        max_plast_st01 = max(gauntlet.st01.plastic.delta_eps_p(:));
        assert(max_plast_st01 == 0.0, 'Nominal continuous digging must produce zero plastic strain');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] ST-01 confirmed 100%% linear elastic: eps_p = 0.0000%%.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9: Sign Inversion Handling (Tension vs Compression Plasticity)
    fprintf('--- TEST 9: Sign Inversion Handling (Tension vs Compression) ---\n');
    try
        s_tens = +450.0e6;
        s_comp = -450.0e6;

        r_tens = solve_neuber_notch_plasticity(s_tens, mat_params);
        r_comp = solve_neuber_notch_plasticity(s_comp, mat_params);

        assert(r_tens.sigma_local > 0, 'Tensile stress must be positive');
        assert(r_comp.sigma_local < 0, 'Compressive stress must be negative');
        assert(abs(abs(r_tens.sigma_local) - abs(r_comp.sigma_local)) < 1e-6, 'Magnitudes must match');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Sign symmetry verified: tens = +%.2f MPa, comp = %.2f MPa.\n\n', ...
                r_tens.sigma_local*1e-6, r_comp.sigma_local*1e-6);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10: Array Vectorization Support
    fprintf('--- TEST 10: Array Vectorization Support ---\n');
    try
        s_arr = [200e6, 300e6, 400e6, 500e6];
        res_arr = solve_neuber_notch_plasticity(s_arr, mat_params);

        assert(length(res_arr.sigma_local) == 4, 'Must return 4 results');
        assert(~res_arr.is_plastic(1) && ~res_arr.is_plastic(2), 'First 2 must be elastic');
        assert(res_arr.is_plastic(3) && res_arr.is_plastic(4), 'Last 2 must be plastic');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Array vectorization verified across mixed elastic-plastic inputs.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    fprintf('========================================================================\n');
    fprintf('  SUITE 4 RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n\n');
end
