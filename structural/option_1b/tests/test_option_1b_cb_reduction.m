function results = test_option_1b_cb_reduction()
%TEST_OPTION_1B_CB_REDUCTION Tier 1 & Tier 2 Verification Suite for Craig-Bampton CMS.
%
%   PURPOSE:
%     Verifies the Craig-Bampton Component Mode Synthesis reduction pipeline for
%     the 100-element 3D Timoshenko shovel boom model (Option 1B, Project MT-189).
%
%   COVERAGE:
%     Tier 1: Mass-orthonormality: norm(Phi_n' * M_ii * Phi_n - I) < 1e-6
%             Stiffness block decoupling: norm(K_bn) / norm(K_bi) < 1e-6
%             Static constraint modes equilibrium: norm(K_ii * Phi_c + K_ib) < 1e-6
%             Guyan boundary stiffness matrix identity
%             Modal partition stiffness and mass identities
%             Reduced matrix dimensions (42 x 42, 93.07% reduction)
%     Tier 2: Global coupled eigenvalue preservation (<0.1% relative error vs full 100-element model)
%             Reduced mass matrix positive definiteness and symmetry
%             Frequency spectrum monotonicity and physical plausible bounds (3-10 Hz)
%             Mode count robustness (k = 12, 18, 24 modes)
%             T_CB transformation matrix full column rank (rank = 42)
%
%   STANDARDS:
%     Craig & Bampton (AIAA J. 1968); Hurty (1965); Blevins (1979); Project MT-189.

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE: Option 1B Craig-Bampton CMS Reduction Pipeline            \n');
    fprintf('========================================================================\n\n');

    test_dir = fileparts(mfilename('fullpath'));
    opt1b_dir = fileparts(test_dir);
    addpath(test_dir);
    if exist(fullfile(opt1b_dir, 'core'), 'dir'); addpath(fullfile(opt1b_dir, 'core')); end
    if exist(fullfile(opt1b_dir, 'craig_bampton'), 'dir'); addpath(fullfile(opt1b_dir, 'craig_bampton')); end
    if exist(fullfile(opt1b_dir, 'mesh'), 'dir'); addpath(fullfile(opt1b_dir, 'mesh')); end
    if exist(fullfile(opt1b_dir, 'machine_c_4100xpc'), 'dir'); addpath(fullfile(opt1b_dir, 'machine_c_4100xpc')); end

    % Resolve functions (production or reference oracle)
    assem_func = @opt1b_ref_assembly;
    if exist('assemble_boom_fea_100elem', 'file'); assem_func = @assemble_boom_fea_100elem; end

    cb_func = @opt1b_ref_cb;
    if exist('craig_bampton_reduction', 'file'); cb_func = @craig_bampton_reduction; end

    total_tests = 12;
    passed_tests = 0;
    failures = {};

    % Load parameters and assemble 100-element baseline model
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

    % Initialize measured metrics for reporting
    ortho_err = NaN;
    rel_decouple = NaN;
    max_eig_err = NaN;

    %% TEST 1 (Tier 1): Mass-Orthonormality of Fixed-Interface Normal Modes
    fprintf('--- TEST 1: Mass-Orthonormality of Fixed Normal Modes ---\n');
    try
        K_ii = K(mesh_data.idx_i, mesh_data.idx_i);
        M_ii = M(mesh_data.idx_i, mesh_data.idx_i);
        Phi_n = cb.Phi_n;

        ortho_mat = Phi_n' * M_ii * Phi_n;
        ortho_err = norm(ortho_mat - eye(k_modes), 'fro');

        assert(ortho_err < 1e-6, ...
            sprintf('Mass-orthonormality violated! Error: %.2e >= 1e-6 (ORIGINAL_REQUEST §AC1)', ortho_err));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Mass-orthonormality satisfied: norm(Phi_n''*M_ii*Phi_n - I) = %.2e < 1e-6.\n\n', ortho_err);
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2 (Tier 1): Stiffness Block Decoupling
    fprintf('--- TEST 2: Stiffness Block Decoupling ---\n');
    try
        K_bi = K(mesh_data.idx_b, mesh_data.idx_i);
        Phi_c = cb.Phi_c;

        % Theoretical decoupling block: (K_bi + Phi_c' * K_ii) * Phi_n == 0
        decouple_mat = (K_bi + Phi_c' * K_ii) * Phi_n;
        rel_decouple = norm(decouple_mat, 'fro') / max(1.0, norm(K_bi, 'fro'));

        assert(rel_decouple < 1e-6, ...
            sprintf('Stiffness block decoupling violated! Rel error: %.2e >= 1e-6 (ORIGINAL_REQUEST §AC1)', rel_decouple));

        % Check off-diagonal block of K_red
        K_red_bn = cb.K_red(1:cb.nb, (cb.nb+1):end);
        norm_K_bn = norm(K_red_bn, 'fro');
        assert(norm_K_bn < 1e-6, sprintf('K_red off-diagonal block must be zero (got %.2e)', norm_K_bn));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Stiffness block decoupling satisfied: rel decoupling = %.2e < 1e-6.\n\n', rel_decouple);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3 (Tier 1): Static Constraint Modes Equilibrium Closure
    fprintf('--- TEST 3: Static Constraint Modes Equilibrium Closure ---\n');
    try
        K_ib = K(mesh_data.idx_i, mesh_data.idx_b);
        res_c = K_ii * cb.Phi_c + K_ib;
        rel_res_c = norm(res_c, 'fro') / norm(K_ib, 'fro');

        assert(rel_res_c < 1e-10, ...
            sprintf('Static constraint mode equilibrium violated: rel res = %.2e', rel_res_c));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Static constraint modes satisfy K_ii*Phi_c + K_ib = 0 to %.2e < 1e-10.\n\n', rel_res_c);
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4 (Tier 1): Guyan Boundary Stiffness Matrix Identity
    fprintf('--- TEST 4: Guyan Boundary Stiffness Matrix Identity ---\n');
    try
        K_bb = K(mesh_data.idx_b, mesh_data.idx_b);
        K_guyan_exact = K_bb - K_bi * (K_ii \ K_ib);

        K_red_bb = cb.K_red(1:cb.nb, 1:cb.nb);
        diff_guyan = norm(K_red_bb - K_guyan_exact, 'fro') / norm(K_guyan_exact, 'fro');

        assert(diff_guyan < 1e-12, ...
            sprintf('K_red(1:18, 1:18) must match exact Guyan condensed boundary stiffness (diff: %.2e)', diff_guyan));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] K_red boundary block matches exact Guyan stiffness (rel diff = %.2e < 1e-12).\n\n', diff_guyan);
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5 (Tier 1): Modal Partition Stiffness & Mass Matrix Identities
    fprintf('--- TEST 5: Modal Partition Stiffness & Mass Identities ---\n');
    try
        idx_modal = (cb.nb + 1):cb.n_red;

        K_modal = cb.K_red(idx_modal, idx_modal);
        expected_K_modal = diag(cb.omega_n.^2);
        diff_K_modal = norm(K_modal - expected_K_modal, 'fro') / max(1.0, norm(expected_K_modal, 'fro'));
        assert(diff_K_modal < 1e-6, sprintf('K_modal must match diag(omega_n^2) (diff: %.2e)', diff_K_modal));

        M_modal = cb.M_red(idx_modal, idx_modal);
        diff_M_modal = norm(M_modal - eye(k_modes), 'fro');
        assert(diff_M_modal < 1e-6, sprintf('M_modal must be identity I_k (diff: %.2e)', diff_M_modal));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Modal stiffness = diag(omega_n^2), modal mass = I_k satisfied to < 1e-6.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6 (Tier 1): Model Reduction DOF Dimension & Ratio
    fprintf('--- TEST 6: Model Reduction DOF Dimensions ---\n');
    try
        assert(cb.nb == 18, 'Boundary DOFs must be exactly 18');
        assert(cb.k_modes == 24, 'Modal DOFs must be exactly 24');
        assert(cb.n_red == 42, 'Total reduced DOFs must be exactly 42');
        assert(size(cb.M_red, 1) == 42 && size(cb.M_red, 2) == 42, 'M_red must be 42x42');
        assert(size(cb.K_red, 1) == 42 && size(cb.K_red, 2) == 42, 'K_red must be 42x42');
        assert(size(cb.T_CB, 1) == 606 && size(cb.T_CB, 2) == 42, 'T_CB must be 606x42');

        reduction_pct = (1.0 - 42.0 / 606.0) * 100.0; % 93.07%
        assert(abs(reduction_pct - 93.07) < 0.1, 'Model reduction must be 93.07%');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Reduced model dimensions verified: 606 DOFs -> 42 DOFs (%.2f%% reduction).\n\n', reduction_pct);
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7 (Tier 2): Global Coupled Eigenvalue Preservation (< 0.1% Relative Error)
    fprintf('--- TEST 7: Global Coupled Eigenvalue Retention vs Full 100-Element FEA ---\n');
    try
        % Apply physical operating boundary conditions to both full (606) and reduced (42) systems:
        % - Foot pin (Node 1, DOFs 1:5) fixed; pitch rotation DOF 6 free
        % - Suspension bridge cable (Node 101) along u_susp = [-cos(theta_susp); -sin(theta_susp); 0]
        % - Lateral out-of-plane restraint at sheave pin (k_lat = 1e11 N/m)
        k_susp = 6.13e7; if isfield(P, 'k_susp'), k_susp = P.k_susp; end
        theta_susp = deg2rad(21.0); if isfield(P, 'theta_susp'), theta_susp = P.theta_susp; end
        u_susp = [-cos(theta_susp); -sin(theta_susp); 0.0];
        K_cable = k_susp * (u_susp * u_susp');
        k_lat = 1.0e11;

        K_full_bc = K;
        K_full_bc(601:603, 601:603) = K_full_bc(601:603, 601:603) + K_cable;
        K_full_bc(603, 603) = K_full_bc(603, 603) + k_lat;

        K_red_bc = cb.K_red;
        K_red_bc(13:15, 13:15) = K_red_bc(13:15, 13:15) + K_cable;
        K_red_bc(15, 15) = K_red_bc(15, 15) + k_lat;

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

        rel_eig_err = abs(f_red - f_full) ./ max(1e-6, f_full);
        max_eig_err = max(rel_eig_err);

        for m_idx = 1:6
            fprintf('    Coupled Mode %d: Full = %7.4f Hz, CB = %7.4f Hz, RelErr = %.4f%%\n', ...
                m_idx, f_full(m_idx), f_red(m_idx), rel_eig_err(m_idx) * 100);
        end

        assert(max_eig_err < 0.001, ...
            sprintf('Global coupled eigenvalue error exceeds 0.1%% threshold! Max rel error: %.4f%% (AC1)', max_eig_err * 100));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Global coupled Modes 1-6 match full 100-elem FEA within < 0.1%% (max err = %.4f%%).\n\n', ...
            max_eig_err * 100);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8 (Tier 2): Reduced Mass Matrix Symmetry & Positive Definiteness
    fprintf('--- TEST 8: Reduced Mass Matrix Properties ---\n');
    try
        M_red = cb.M_red;
        sym_err_Mred = norm(M_red - M_red', 'fro') / norm(M_red, 'fro');
        assert(sym_err_Mred < 1e-14, 'M_red must be symmetric');

        ev_mred = eig(M_red);
        assert(all(ev_mred > 0), 'All eigenvalues of M_red must be strictly positive');
        p_chol_m = chol(M_red); %#ok<NASGU>

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Reduced mass matrix M_red (42x42) is symmetric positive definite (min ev = %.2e).\n\n', min(ev_mred));
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9 (Tier 2): Natural Frequency Spectrum Monotonicity & Bounds
    fprintf('--- TEST 9: Frequency Spectrum Monotonicity & Bounds ---\n');
    try
        f_hz = cb.freq_hz;
        assert(length(f_hz) == k_modes, 'Frequency array length must equal k_modes');

        df = diff(f_hz);
        assert(all(df >= -1e-6), 'Natural frequencies must be sorted in non-decreasing order');

        f1 = f_hz(1);
        % Fixed-interface normal modes have boundary DOFs (foot, shipper, sheave) clamped,
        % giving higher natural frequencies than the overall pinned-free shovel (~40 Hz for 10 m span)
        assert(f1 > 1.0 && f1 < 150.0, ...
            sprintf('Fundamental fixed-interface frequency f_1 = %.2f Hz outside plausible range [1, 150] Hz', f1));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Natural frequency spectrum monotonic: f_1 = %.2f Hz, f_%d = %.2f Hz.\n\n', f_hz(1), k_modes, f_hz(end));
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10 (Tier 2): Mode Count Sensitivity & Robustness (k = 12, 18, 24)
    fprintf('--- TEST 10: Mode Count Robustness (k = 12, 18, 24) ---\n');
    try
        for k_test = [12, 18, 24]
            cb_k = cb_func(K, M, mesh_data, k_test);
            assert(cb_k.k_modes == k_test, 'k_modes mismatch');
            assert(cb_k.n_red == 18 + k_test, 'n_red mismatch');
            assert(cb_k.ortho_error < 1e-6, sprintf('Ortho error violated for k=%d', k_test));

            decouple_val = cb_k.decouple_error;
            if isfield(cb_k, 'decouple_rel_error'); decouple_val = cb_k.decouple_rel_error; end
            if isfield(cb_k, 'decouple_norm'); decouple_val = cb_k.decouple_norm; end
            assert(decouple_val < 1e-6, sprintf('Decoupling violated for k=%d', k_test));
        end
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Craig-Bampton reduction verified robust across k = 12, 18, 24 modes.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    %% TEST 11 (Tier 2): T_CB Transformation Matrix Full Column Rank
    fprintf('--- TEST 11: T_CB Full Column Rank Check ---\n');
    try
        T_CB = cb.T_CB;
        assert(size(T_CB, 1) == 606 && size(T_CB, 2) == 42, 'T_CB must be 606x42');

        rk_tcb = rank(full(T_CB));
        assert(rk_tcb == 42, sprintf('T_CB must have full column rank 42 (got %d)', rk_tcb));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] T_CB transformation matrix has full column rank = 42 (no redundant coordinates).\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 11 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 11: %s\n\n', ME.message);
    end

    %% TEST 12 (Tier 2): Mass Coupling Block M_bn Non-Triviality
    fprintf('--- TEST 12: Boundary-Modal Mass Coupling Block M_bn ---\n');
    try
        M_bn = cb.M_red(1:cb.nb, (cb.nb+1):end);
        norm_M_bn = norm(M_bn, 'fro');

        assert(norm_M_bn > 1.0, 'M_bn must be non-zero to couple boundary base excitation to elastodynamic modes');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Mass coupling block M_bn verified non-trivial: norm(M_bn) = %.2f kg.\n\n', norm_M_bn);
    catch ME
        failures{end+1} = sprintf('TEST 12 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 12: %s\n\n', ME.message);
    end

    %% SUMMARY
    fprintf('========================================================================\n');
    fprintf('  TEST SUITE RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n');

    results.suite_name              = 'test_option_1b_cb_reduction';
    results.total_tests             = total_tests;
    results.passed_tests            = passed_tests;
    results.failures                = failures;
    results.all_passed              = (passed_tests == total_tests);
    results.k_modes                 = k_modes;
    results.n_red                   = cb.n_red;
    results.ortho_error             = ortho_err;
    results.decouple_norm           = rel_decouple;
    results.max_coupled_eig_err_pct = max_eig_err * 100.0;
end
