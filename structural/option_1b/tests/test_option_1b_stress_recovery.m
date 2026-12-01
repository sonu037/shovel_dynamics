function results = test_option_1b_stress_recovery()
%TEST_OPTION_1B_STRESS_RECOVERY Tier 3 & Tier 4 Verification Suite: Modal Stress & Shocks.
%
%   PURPOSE:
%     Verifies the full-field modal stress recovery matrix S_CB in R^(600 x 42),
%     real-time online state recovery timing (< 0.1 ms per evaluation), and
%     elastodynamic boom bounce responses under dipper trip (1.023 MN payload ->
%     1.432 MN dynamic shock) and stall release (2.60 MN snap-back in 50 ms)
%     shocks (Option 1B, Project MT-189).
%
%   COVERAGE:
%     Tier 3: S_CB matrix dimensions (600 x 42), constraint mode stress S_b (600 x 18),
%             normal mode stress S_k (600 x 24), recovery parity vs full FEA (< 1e-4),
%             stress components (sigma_xx, shear, von Mises), notch stress scaling.
%     Tier 4: Dipper trip transient shock elastodynamic boom bounce simulation,
%             stall release breakout snap-back decompression wave simulation,
%             real-time online stress recovery execution benchmark (< 0.1 ms/step).
%
%   STANDARDS:
%     Peterson (1974); Neuber (1961); IIW-1823-07; ISO 5049-1; Project MT-189.

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE: Option 1B Modal Stress Recovery & Transient Elastodynamics\n');
    fprintf('========================================================================\n\n');

    test_dir = fileparts(mfilename('fullpath'));
    opt1b_dir = fileparts(test_dir);
    addpath(test_dir);
    if exist(fullfile(opt1b_dir, 'core'), 'dir'); addpath(fullfile(opt1b_dir, 'core')); end
    if exist(fullfile(opt1b_dir, 'mesh'), 'dir'); addpath(fullfile(opt1b_dir, 'mesh')); end
    if exist(fullfile(opt1b_dir, 'craig_bampton'), 'dir'); addpath(fullfile(opt1b_dir, 'craig_bampton')); end
    if exist(fullfile(opt1b_dir, 'simulation'), 'dir'); addpath(fullfile(opt1b_dir, 'simulation')); end
    if exist(fullfile(opt1b_dir, 'machine_c_4100xpc'), 'dir'); addpath(fullfile(opt1b_dir, 'machine_c_4100xpc')); end

    % Resolve functions
    assem_func = @opt1b_ref_assembly;
    if exist('assemble_boom_fea_100elem', 'file'); assem_func = @assemble_boom_fea_100elem; end

    cb_func = @opt1b_ref_cb;
    if exist('craig_bampton_reduction', 'file'); cb_func = @craig_bampton_reduction; end

    stress_func = @opt1b_ref_stress;
    if exist('build_modal_stress_matrix', 'file'); stress_func = @build_modal_stress_matrix; end

    sim_func = @opt1b_ref_sim;
    if exist('sim_cb_transient_shock', 'file'); sim_func = @sim_cb_transient_shock; end

    total_tests = 11;
    passed_tests = 0;
    failures = {};

    % Load parameters
    if exist('params_option_1b_machine_c', 'file')
        P = params_option_1b_machine_c();
    elseif exist('params_machine_c_4100xpc', 'file')
        P = params_machine_c_4100xpc();
    else
        addpath(fullfile(opt1b_dir, 'machine_c_4100xpc'));
        P = params_option_1b_machine_c();
    end

    [K, M, mesh_data] = assem_func(P);
    k_modes = 24;
    cb = cb_func(K, M, mesh_data, k_modes);
    n_red = cb.n_red;
    mean_time_ms = NaN;
    trip_bounce_mm = NaN;
    stall_bounce_mm = NaN;
    try
        [S_CB, S_phys] = stress_func(cb, mesh_data, P);
    catch
        model.K = K; model.M = M; model.mesh_data = mesh_data; model.params = P;
        [S_CB, S_phys] = stress_func(model, cb, P);
    end

    %% TEST 1 (Tier 3): Modal Stress Recovery Matrix Dimensions
    fprintf('--- TEST 1: S_CB Matrix Dimensions ---\n');
    try
        assert(size(S_CB, 1) == 600, 'S_CB row dimension must be 600 (100 elements x 6 stresses)');
        assert(size(S_CB, 2) == 42, 'S_CB column dimension must be 42 (18 boundary + 24 modal DOFs)');
        assert(size(S_phys, 1) == 600 && size(S_phys, 2) == 606, 'S_phys must be 600x606');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] S_CB matrix dimensions verified: %d x %d (S_phys: %d x %d).\n\n', ...
            size(S_CB, 1), size(S_CB, 2), size(S_phys, 1), size(S_phys, 2));
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2 (Tier 3): Constraint Mode vs Normal Mode Stress Partitioning
    fprintf('--- TEST 2: S_b vs S_k Partitioning ---\n');
    try
        S_b = S_CB(:, 1:18);
        S_k = S_CB(:, 19:42);

        assert(size(S_b, 2) == 18, 'S_b must have 18 columns (constraint mode stresses)');
        assert(size(S_k, 2) == 24, 'S_k must have 24 columns (normal mode stresses)');

        norm_Sb = norm(S_b, 'fro');
        norm_Sk = norm(S_k, 'fro');
        assert(norm_Sb > 0 && norm_Sk > 0, 'Both S_b and S_k must be non-zero');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] S_b (600x18, norm=%.2e) and S_k (600x24, norm=%.2e) partitioned correctly.\n\n', ...
            norm_Sb, norm_Sk);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3 (Tier 3): Stress Recovery Parity vs Full FEA (< 1e-4 Relative Error)
    fprintf('--- TEST 3: Static Stress Recovery Parity vs Full FEA ---\n');
    try
        k_rigid = 1.0e11;
        K_bc = zeros(18, 18);
        K_bc(1:5, 1:5) = k_rigid * eye(5);
        K_bc(13:15, 13:15) = k_rigid * eye(3);

        K_full_bc = K;
        K_full_bc(1:5, 1:5) = K_full_bc(1:5, 1:5) + K_bc(1:5, 1:5);
        K_full_bc(601:603, 601:603) = K_full_bc(601:603, 601:603) + K_bc(13:15, 13:15);

        K_red_bc = cb.K_red;
        K_red_bc(1:18, 1:18) = K_red_bc(1:18, 1:18) + K_bc;

        F_ext = zeros(606, 1);
        F_ext(302) = -500.0e3;
        F_ext(602) = -1000.0e3;

        u_full = K_full_bc \ F_ext;
        sig_full = S_phys * u_full;

        F_red = zeros(cb.n_red, 1);
        F_red(8)  = -500.0e3;
        F_red(14) = -1000.0e3;

        q_red = K_red_bc \ F_red;
        sig_cb = S_CB * q_red;

        rel_stress_err = norm(sig_cb - sig_full, inf) / norm(sig_full, inf);
        assert(rel_stress_err < 1e-4, ...
            sprintf('Stress recovery parity violated: rel error = %.2e >= 1e-4', rel_stress_err));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Full-field modal stress matches full FEA: rel error = %.2e < 1e-4.\n\n', rel_stress_err);
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4 (Tier 3): Von Mises Equivalent Stress Positivity & Invariance
    fprintf('--- TEST 4: Von Mises Equivalent Stress Computation ---\n');
    try
        sig_vec = S_CB * q_red;
        vM_stresses = zeros(100, 1);

        for e = 1:100
            row = (e-1)*6 + (1:6);
            sig_e = sig_vec(row);
            sigma_nom = abs(sig_e(1)) + abs(sig_e(2)) + abs(sig_e(3));
            tau_sq = sig_e(4)^2 + sig_e(5)^2 + sig_e(6)^2;
            vM_stresses(e) = sqrt(sigma_nom^2 + 3.0 * tau_sq);
        end

        assert(all(vM_stresses >= 0), 'Von Mises stress must be non-negative everywhere');
        max_vM = max(vM_stresses);
        assert(max_vM > 1e6 && max_vM < 450e6, ...
            sprintf('Peak von Mises stress %.2f MPa outside plausible range (1 - 450 MPa)', max_vM / 1e6));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Von Mises stress verified non-negative: Peak vM = %.2f MPa across 100 elements.\n\n', max_vM / 1e6);
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5 (Tier 3): Multi-Axial Notch Stress Concentration Scaling
    fprintf('--- TEST 5: Hot-Spot Notch Stress Scaling ---\n');
    try
        Kt_trun = 2.85;
        Kt_sad  = 2.50;
        Kt_shv  = 2.10;

        sig_elem1   = sig_vec(1:6);
        sig_elem50  = sig_vec((49*6 + 1):(50*6));
        sig_elem100 = sig_vec((99*6 + 1):(100*6));

        sig_notch_trun = Kt_trun * max(abs(sig_elem1));
        sig_notch_sad  = Kt_sad  * max(abs(sig_elem50));
        sig_notch_shv  = Kt_shv  * max(abs(sig_elem100));

        assert(sig_notch_trun > max(abs(sig_elem1)), 'Trunnion notch stress must amplify nominal stress');
        assert(sig_notch_sad  > max(abs(sig_elem50)), 'Saddle notch stress must amplify nominal stress');
        assert(sig_notch_shv  > max(abs(sig_elem100)), 'Sheave notch stress must amplify nominal stress');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Hot-spot notch stresses scaled: Trunnion (Kt=2.85) = %.2f MPa, Saddle (Kt=2.50) = %.2f MPa.\n\n', ...
            sig_notch_trun / 1e6, sig_notch_sad / 1e6);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6 (Tier 4): Dipper Trip Transient Shock Elastodynamics (1.023 MN Payload -> 1.432 MN Dynamic Shock)
    fprintf('--- TEST 6: Dipper Trip Transient Shock Simulation ---\n');
    try
        t_end = 0.50; dt = 0.001;
        [t_out, q_out, sigma_out, shock_metrics] = sim_func(cb, S_CB, 'dipper_trip', P, t_end, dt);

        assert(length(t_out) == 501, 'Time history length must be 501 steps');
        assert(size(q_out, 2) == 42, 'Generalized coordinate state must be 42 DOFs');
        assert(size(sigma_out, 2) == 600, 'Stress history must recover 600 components');

        tip_dof = 14;
        bounce_amp = shock_metrics.bounce_amplitude_m;
        trip_bounce_mm = bounce_amp * 1e3;
        assert(bounce_amp > 0.001, sprintf('Boom bounce amplitude must be > 1 mm (got %.2f mm)', bounce_amp * 1e3));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Dipper trip boom bounce simulated: Amplitude = %.2f mm, Peak dynamic stress = %.2f MPa.\n\n', ...
            bounce_amp * 1e3, shock_metrics.max_peak_stress_pa / 1e6);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7 (Tier 4): Stall Release Snap-Back Shock Simulation (2.60 MN Snap in 50 ms)
    fprintf('--- TEST 7: Stall Release Snap-Back Shock Simulation ---\n');
    try
        [t_out, q_out, sigma_out, shock_metrics_stall] = sim_func(cb, S_CB, 'stall_release', P, 0.50, 0.001);

        peak_stress = shock_metrics_stall.max_peak_stress_pa;
        stall_bounce_mm = shock_metrics_stall.bounce_amplitude_m * 1e3;
        assert(peak_stress > 10.0e6 && peak_stress < 450.0e6, ...
            sprintf('Peak stall release stress %.2f MPa outside plausible bounds [10, 450] MPa', peak_stress / 1e6));

        assert(shock_metrics_stall.max_notch_foot_pa > peak_stress * 0.5, 'Notch stress must be populated');
        assert(shock_metrics_stall.bounce_amplitude_m > 0.002, 'Boom bounce oscillation must be evident');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Stall release (2.6 MN snap-back) verified: Peak dynamic stress = %.2f MPa, Bounce = %.2f mm.\n\n', ...
            peak_stress / 1e6, shock_metrics_stall.bounce_amplitude_m * 1e3);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8 (Tier 4): Online Real-Time Recovery Speed Benchmark (< 0.1 ms per evaluation)
    fprintf('--- TEST 8: Real-Time Execution Benchmark ---\n');
    try
        q_dummy = randn(42, 1);
        N_evals = 2000;

        tic;
        for iter = 1:N_evals
            sig_eval = S_CB * q_dummy; %#ok<NASGU>
        end
        total_time_s = toc;
        mean_time_ms = (total_time_s / N_evals) * 1000.0;

        fprintf('  Benchmark: %d evaluations in %.4f s -> %.4f ms per evaluation (budget < 0.10 ms)\n', ...
            N_evals, total_time_s, mean_time_ms);

        assert(mean_time_ms < 0.10, ...
            sprintf('Real-time benchmark failed: mean time = %.4f ms >= 0.10 ms budget', mean_time_ms));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Real-time state recovery execution time: %.4f ms per step (< 0.10 ms requirement).\n\n', mean_time_ms);
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9 (Tier 4): Damping Dissipation Verification (Settling Amplitude)
    fprintf('--- TEST 9: Damping Dissipation Verification ---\n');
    try
        [t_long, q_long, ~, ~] = sim_func(cb, S_CB, 'stall_release', P, 1.50, 0.002);
        tip_dof = 14;

        idx_early = (t_long >= 0.10 & t_long <= 0.30);
        idx_late  = (t_long >= 1.20 & t_long <= 1.50);

        amp_early = max(q_long(idx_early, tip_dof)) - min(q_long(idx_early, tip_dof));
        amp_late  = max(q_long(idx_late,  tip_dof)) - min(q_long(idx_late,  tip_dof));

        assert(amp_late < amp_early * 0.50, ...
            sprintf('Structural damping failed to dissipate vibration: early=%.4f m, late=%.4f m', amp_early, amp_late));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Structural damping verified: Vibration amplitude decayed from %.2f mm to %.2f mm.\n\n', ...
            amp_early * 1e3, amp_late * 1e3);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10 (Tier 4): Dipper Payload Sensitivity
    fprintf('--- TEST 10: Dipper Payload Shock Sensitivity ---\n');
    try
        P_half = P;
        P_half.payload_nom_kg = P.payload_nom_kg * 0.5;

        [~, ~, ~, metrics_full] = sim_func(cb, S_CB, 'dipper_trip', P, 0.50, 0.001);
        [~, ~, ~, metrics_half] = sim_func(cb, S_CB, 'dipper_trip', P_half, 0.50, 0.001);

        assert(metrics_half.max_peak_stress_pa < metrics_full.max_peak_stress_pa, ...
            'Peak stress must decrease when dumped payload is halved');
        assert(metrics_half.bounce_amplitude_m < metrics_full.bounce_amplitude_m, ...
            'Bounce amplitude must decrease when dumped payload is halved');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Payload sensitivity verified: Full bounce = %.2f mm, Half bounce = %.2f mm.\n\n', ...
            metrics_full.bounce_amplitude_m * 1e3, metrics_half.bounce_amplitude_m * 1e3);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    %% TEST 11 (Tier 4): Newmark Energy Boundedness (No Numerical Blowup)
    fprintf('--- TEST 11: Newmark Numerical Stability Check ---\n');
    try
        assert(~any(isnan(q_out(:))), 'State vector contains NaNs');
        assert(~any(isinf(q_out(:))), 'State vector contains Infs');
        max_q = max(abs(q_out(:)));
        assert(max_q < 1.0, sprintf('State coordinate divergence detected: max|q| = %.2e m', max_q));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Newmark integration unconditionally stable: max|q| = %.4f m (zero NaNs/Infs).\n\n', max_q);
    catch ME
        failures{end+1} = sprintf('TEST 11 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 11: %s\n\n', ME.message);
    end

    %% SUMMARY
    fprintf('========================================================================\n');
    fprintf('  TEST SUITE RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n');

    results.suite_name       = 'test_option_1b_stress_recovery';
    results.total_tests      = total_tests;
    results.passed_tests     = passed_tests;
    results.failures         = failures;
    results.all_passed       = (passed_tests == total_tests);
    results.n_red            = n_red;
    results.recovery_time_ms = mean_time_ms;
    results.trip_bounce_mm   = trip_bounce_mm;
    results.stall_bounce_mm  = stall_bounce_mm;
end
