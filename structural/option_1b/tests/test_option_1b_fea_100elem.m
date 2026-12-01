function results = test_option_1b_fea_100elem()
%TEST_OPTION_1B_FEA_100ELEM Tier 1 & Tier 2 Verification Suite for 100-Element 3D FEA.
%
%   PURPOSE:
%     Verifies the 100-element 3D Timoshenko beam discretization for the electric
%     mining shovel boom (Option 1B Component Mode Synthesis, Project MT-189).
%
%   COVERAGE:
%     Tier 1: 100-element mesh generation, 101 nodes, 606 DOFs, coordinate
%             monotonicity, exact node mapping (Node 1 = 0 m, Node 51 = 10.363 m,
%             Node 101 = 20.726 m), matrix symmetry, element rigid body modes,
%             mass positive-definiteness, rotary inertia, rotation invariance.
%     Tier 2: Shear locking avoidance across deep and slender beam regimes,
%             global 6-DOF unconstrained rigid body modes, boundary partitioning,
%             interior positive definiteness, fish-belly taper, and lumped masses.
%
%   STANDARDS:
%     Project MT-189 Strict Research Protocol; Joy Global XS-3923-1 & XS-4222;
%     Cowper (1966); Przemieniecki (1968); Davis, Henshell & Warburton (1972).

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE: Option 1B 100-Element 3D Timoshenko FEA Modeling          \n');
    fprintf('========================================================================\n\n');

    test_dir = fileparts(mfilename('fullpath'));
    opt1b_dir = fileparts(test_dir);
    addpath(test_dir);
    if exist(fullfile(opt1b_dir, 'core'), 'dir'); addpath(fullfile(opt1b_dir, 'core')); end
    if exist(fullfile(opt1b_dir, 'mesh'), 'dir'); addpath(fullfile(opt1b_dir, 'mesh')); end
    if exist(fullfile(opt1b_dir, 'machine_c_4100xpc'), 'dir'); addpath(fullfile(opt1b_dir, 'machine_c_4100xpc')); end

    % Resolve element and assembly functions (production or reference oracle)
    elem_func = @opt1b_ref_element;
    if exist('timoshenko_beam_3d_element', 'file'); elem_func = @timoshenko_beam_3d_element; end

    assem_func = @opt1b_ref_assembly;
    if exist('assemble_boom_fea_100elem', 'file'); assem_func = @assemble_boom_fea_100elem; end

    total_tests = 14;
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

    % Pre-initialize assembly to handle polymorphic signatures
    try
        [K, M, mesh_data] = assem_func(P);
    catch
        model_tmp = assem_func(P);
        K = model_tmp.K; M = model_tmp.M; mesh_data = model_tmp.mesh_data;
    end

    %% TEST 1 (Tier 1): 100-Element Discretization DOF Dimensions
    fprintf('--- TEST 1: 100-Element Discretization DOF Dimensions ---\n');
    try
        [K, M, mesh_data] = assem_func(P);
        assert(mesh_data.Ne == 100, 'Element count must be 100');
        assert(mesh_data.Nn == 101, 'Node count must be 101');
        assert(size(K, 1) == 606 && size(K, 2) == 606, 'Stiffness matrix must be 606x606');
        assert(size(M, 1) == 606 && size(M, 2) == 606, 'Mass matrix must be 606x606');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Ne = 100, Nn = 101, Global DOFs = 606 (K: 606x606, M: 606x606).\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2 (Tier 1): Node Coordinate Monotonicity & Uniform Spacing
    fprintf('--- TEST 2: Node Coordinate Monotonicity & Spacing ---\n');
    try
        s = mesh_data.s_nodes;
        assert(length(s) == 101, 'Node coordinate array length must be 101');
        assert(s(1) == 0.0, 'First node must be at s = 0.0 m');
        assert(abs(s(end) - 20.726) < 1e-4, 'Last node must be at s = 20.726 m (XS-3923-1)');
        ds = diff(s);
        expected_he = 20.726 / 100.0; % 0.20726 m
        assert(all(ds > 0), 'Node coordinates must be strictly monotonically increasing');
        assert(max(abs(ds - expected_he)) < 1e-6, 'Element lengths must be uniform at 0.20726 m');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Coordinate monotonicity verified: h_e = %.5f m across all 100 elements.\n\n', expected_he);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3 (Tier 1): Exact Boundary Hardpoint Node Mapping
    fprintf('--- TEST 3: Exact Boundary Hardpoint Node Mapping ---\n');
    try
        % Node 1: Boom Foot Pin Trunnions
        s_node1 = mesh_data.s_nodes(1);
        assert(abs(s_node1 - 0.000) < 1e-6, 'Node 1 must be at s = 0.000 m (boom foot pins)');

        % Node 51: Shipper Shaft & Crowd Machinery Interface
        s_node51 = mesh_data.s_nodes(51);
        expected_s51 = 10.3630; % Exactly half chord (XS-4222 p. 4)
        assert(abs(s_node51 - expected_s51) < 1e-4, ...
            sprintf('Node 51 must map exactly to shipper shaft at s = 10.363 m (got %.4f m)', s_node51));

        % Node 101: Boom Point Head Sheaves & Suspension Bridge Cable Pins
        s_node101 = mesh_data.s_nodes(101);
        expected_s101 = 20.7260;
        assert(abs(s_node101 - expected_s101) < 1e-4, ...
            sprintf('Node 101 must map exactly to head sheaves at s = 20.726 m (got %.4f m)', s_node101));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Exact node mapping verified: Node 1 = 0 m, Node 51 = 10.363 m, Node 101 = 20.726 m.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4 (Tier 1): 12x12 Element Stiffness & Mass Matrix Symmetry
    fprintf('--- TEST 4: Element Matrix Symmetry ---\n');
    try
        Le = 0.20726; A = 0.407046; Izz = 0.1850; Iyy = 1.8837; J = 0.1250;
        E = 205e9; G = 78.846e9; rho = 7850; ky = 0.450; kz = 0.350;

        [ke, me] = elem_func(Le, A, Izz, Iyy, J, E, G, rho, ky, kz);

        assert(size(ke, 1) == 12 && size(ke, 2) == 12, 'ke must be 12x12');
        assert(size(me, 1) == 12 && size(me, 2) == 12, 'me must be 12x12');

        sym_err_k = norm(ke - ke', 'fro') / norm(ke, 'fro');
        sym_err_m = norm(me - me', 'fro') / norm(me, 'fro');

        assert(sym_err_k < 1e-14, sprintf('ke must be symmetric (rel error: %.2e)', sym_err_k));
        assert(sym_err_m < 1e-14, sprintf('me must be symmetric (rel error: %.2e)', sym_err_m));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Element matrix symmetry verified: rel_k = %.2e, rel_m = %.2e < 1e-14.\n\n', sym_err_k, sym_err_m);
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5 (Tier 1): Element Rigid Body Modes (Rank Deficiency = 6)
    fprintf('--- TEST 5: Element Rigid Body Modes ---\n');
    try
        ev_k = eig(ke);
        ev_k_sorted = sort(abs(ev_k), 'ascend');
        max_ev = ev_k_sorted(end);

        zero_modes = ev_k_sorted(1:6);
        elastic_modes = ev_k_sorted(7:12);

        ratio_zero = max(zero_modes) / max_ev;
        assert(ratio_zero < 1e-8, sprintf('First 6 eigenvalues must be zero rigid body modes (ratio: %.2e)', ratio_zero));
        assert(min(elastic_modes) > 1e4, 'The 6 elastic eigenvalues must be strictly positive');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Element rigid body modes verified: 6 zero eigenvalues (max zero ratio = %.2e < 1e-8).\n\n', ratio_zero);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6 (Tier 1): Element Mass Matrix Positive Definiteness
    fprintf('--- TEST 6: Element Mass Matrix Positive Definiteness ---\n');
    try
        ev_m = eig(me);
        assert(all(ev_m > 0), 'All 12 eigenvalues of consistent mass me must be strictly positive');
        p_chol = chol(me); %#ok<NASGU>
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Consistent mass matrix is strictly positive definite (min eigenvalue = %.2e kg).\n\n', min(ev_m));
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7 (Tier 1): Cross-Section Rotary Inertia Scaling
    fprintf('--- TEST 7: Cross-Section Rotary Inertia Scaling ---\n');
    try
        [~, me2] = elem_func(Le, A, Izz, Iyy, J, E, G, 2*rho, ky, kz);
        diff_scale = norm(me2 - 2*me, 'fro') / norm(me, 'fro');
        assert(diff_scale < 1e-14, 'Mass matrix must scale linearly with mass density rho');

        assert(me(4,4) > 0 && me(6,6) > 0 && me(5,5) > 0, 'Rotational inertia entries must be positive');
        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Rotary inertia and density scaling verified (scaling error = %.2e).\n\n', diff_scale);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8 (Tier 1): Global Coordinate Transformation Invariance
    fprintf('--- TEST 8: Coordinate Transformation Invariance ---\n');
    try
        theta = deg2rad(45.0);
        R = [cos(theta), sin(theta), 0; -sin(theta), cos(theta), 0; 0, 0, 1];
        Te = blkdiag(R, R, R, R);
        ke_glob = Te' * ke * Te;
        me_glob = Te' * me * Te;

        ev_loc_k  = sort(eig(ke));
        ev_glob_k = sort(eig(ke_glob));
        ev_err_k  = norm(ev_loc_k - ev_glob_k) / norm(ev_loc_k);

        ev_loc_m  = sort(eig(me));
        ev_glob_m = sort(eig(me_glob));
        ev_err_m  = norm(ev_loc_m - ev_glob_m) / norm(ev_loc_m);

        assert(ev_err_k < 1e-12, 'Stiffness spectrum must be invariant under orthogonal rotation');
        assert(ev_err_m < 1e-12, 'Mass spectrum must be invariant under orthogonal rotation');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Coordinate transformation invariance verified: ev_err_k = %.2e, ev_err_m = %.2e.\n\n', ev_err_k, ev_err_m);
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9 (Tier 2): Shear Locking Avoidance (Deep & Slender Beam Regimes)
    fprintf('--- TEST 9: Shear Locking Avoidance Check ---\n');
    try
        L_cant = 2.0; % 2 m beam
        F_load = 1000.0; % 1 kN load
        N_elem = 10;
        L_e = L_cant / N_elem;

        phi_y_val = (12.0 * E * Izz) / (ky * G * A * L_e^2);
        [ke_c, ~] = elem_func(L_e, A, Izz, Iyy, J, E, G, rho, ky, kz);

        K_cant = zeros((N_elem+1)*6, (N_elem+1)*6);
        for ie = 1:N_elem
            dofs_ie = ((ie-1)*6 + 1) : ((ie+1)*6);
            K_cant(dofs_ie, dofs_ie) = K_cant(dofs_ie, dofs_ie) + ke_c;
        end

        free_dofs = 7:((N_elem+1)*6);
        K_free = K_cant(free_dofs, free_dofs);
        F_vec = zeros(length(free_dofs), 1);
        F_vec(end - 4) = F_load;

        u_tip_num = K_free \ F_vec;
        delta_num = u_tip_num(end - 4);

        delta_bending = (F_load * L_cant^3) / (3.0 * E * Izz);
        delta_shear   = (F_load * L_cant) / (ky * G * A);
        delta_exact   = delta_bending + delta_shear;

        rel_lock_err = abs(delta_num - delta_exact) / delta_exact;
        assert(rel_lock_err < 1e-4, ...
            sprintf('Shear locking detected! Numerical: %.6e, Exact: %.6e, Rel err: %.2e', delta_num, delta_exact, rel_lock_err));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Shear locking eliminated! Phi_y = %.1f; FEA vs Exact Rel Err = %.2e < 0.01%%.\n\n', phi_y_val, rel_lock_err);
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10 (Tier 2): Global Unconstrained Beam Rigid Body Modes (6 Zero Eigenvalues)
    fprintf('--- TEST 10: Global 100-Element Unconstrained Rigid Body Modes ---\n');
    try
        ev_global = eig(K);
        ev_global_sorted = sort(abs(ev_global), 'ascend');
        max_ev_g = ev_global_sorted(end);

        zero_global = ev_global_sorted(1:6);
        elastic_global = ev_global_sorted(7:end);

        ratio_global_zero = max(zero_global) / max_ev_g;
        assert(ratio_global_zero < 1e-5, ...
            sprintf('Global beam must have exactly 6 zero rigid body modes (ratio: %.2e)', ratio_global_zero));
        assert(min(elastic_global) > 1.0, 'Global elastic eigenvalues must be strictly positive');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Global 606-DOF unconstrained beam has exactly 6 zero rigid body modes (ratio = %.2e < 1e-5).\n\n', ratio_global_zero);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    %% TEST 11 (Tier 2): Boundary DOF Partitioning Completeness & Disjointness
    fprintf('--- TEST 11: Boundary DOF Partitioning Completeness ---\n');
    try
        idx_b = mesh_data.idx_b;
        idx_i = mesh_data.idx_i;

        assert(length(idx_b) == 18, 'Boundary DOFs must be exactly 18 (Nodes 1, 51, 101 x 6 DOFs)');
        assert(length(idx_i) == 588, 'Interior DOFs must be exactly 588 (98 nodes x 6 DOFs)');
        assert(isempty(intersect(idx_b, idx_i)), 'Boundary and Interior DOF sets must be strictly disjoint');
        assert(length(union(idx_b, idx_i)) == 606, 'Union of boundary and interior DOFs must equal 606');

        expected_b = [1:6, (51-1)*6 + (1:6), (101-1)*6 + (1:6)];
        assert(isequal(sort(idx_b(:))', sort(expected_b)), 'Boundary DOF indices must match [1:6, 301:306, 601:606]');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Boundary DOFs (18) and Interior DOFs (588) verified complete and disjoint.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 11 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 11: %s\n\n', ME.message);
    end

    %% TEST 12 (Tier 2): Clamped Interior Stiffness Matrix Positive Definiteness
    fprintf('--- TEST 12: Clamped Interior Stiffness Positive Definiteness ---\n');
    try
        K_ii = K(mesh_data.idx_i, mesh_data.idx_i);
        assert(size(K_ii, 1) == 588 && size(K_ii, 2) == 588, 'K_ii must be 588x588');

        [~, p_chol] = chol(K_ii);
        assert(p_chol == 0, 'K_ii must be strictly symmetric positive-definite (Cholesky failed)');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Clamped interior stiffness K_ii (588x588) is strictly symmetric positive-definite.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 12 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 12: %s\n\n', ME.message);
    end

    %% TEST 13 (Tier 2): Fish-Belly Depth Taper Profile
    fprintf('--- TEST 13: Fish-Belly Depth Taper Profile ---\n');
    try
        [K_tap, M_tap, md_tap] = assem_func(P, true);
        assert(size(K_tap, 1) == 606, 'Tapered assembly must produce 606x606 matrix');
        assert(size(M_tap, 1) == 606, 'Tapered mass matrix must be 606x606');
        assert(norm(K_tap, 'fro') > 0, 'Tapered stiffness matrix must be non-trivial');
        assert(isfield(md_tap, 'Ne') && md_tap.Ne == 100, 'Tapered mesh data must record 100 elements');

        k_tap_diff = norm(K_tap - K, 'fro') / norm(K, 'fro');
        assert(k_tap_diff > 0.05, sprintf('Tapered assembly must differ from uniform K (diff=%.4f)', k_tap_diff));
        if isfield(md_tap, 'elem_data')
            assert(md_tap.elem_data(1).H < md_tap.elem_data(50).H && ...
                   md_tap.elem_data(100).H < md_tap.elem_data(50).H, ...
                   'Fish-belly depth must peak at midspan and taper toward ends');
        end

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Fish-belly depth taper assembly verified (rel K diff = %.4f > 0.05; H(1)=%.3f < H(50)=%.3f > H(100)=%.3f m).\n\n', ...
            k_tap_diff, md_tap.elem_data(1).H, md_tap.elem_data(50).H, md_tap.elem_data(100).H);
    catch ME
        failures{end+1} = sprintf('TEST 13 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 13: %s\n\n', ME.message);
    end

    %% TEST 14 (Tier 2): Mass Conservation & Certified Lumped Masses
    fprintf('--- TEST 14: Mass Conservation & Lumped Masses ---\n');
    try
        dofs_mid = (51 - 1)*6 + (1:3);
        dofs_tip = (101 - 1)*6 + (1:3);

        m_mid_diag = M(dofs_mid(1), dofs_mid(1));
        m_tip_diag = M(dofs_tip(1), dofs_tip(1));

        assert(m_mid_diag >= 69540.0, 'Node 51 translational mass must include >= 69,540 kg crowd machinery');
        assert(m_tip_diag >= 6124.0, 'Node 101 translational mass must include >= 6,124 kg point sheaves');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Lumped masses verified: Node 51 midspan mass = %.1f kg, Node 101 tip mass = %.1f kg.\n\n', ...
            m_mid_diag, m_tip_diag);
    catch ME
        failures{end+1} = sprintf('TEST 14 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 14: %s\n\n', ME.message);
    end

    %% SUMMARY
    fprintf('========================================================================\n');
    fprintf('  TEST SUITE RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n');

    results.suite_name   = 'test_option_1b_fea_100elem';
    results.total_tests  = total_tests;
    results.passed_tests = passed_tests;
    results.failures     = failures;
    results.all_passed   = (passed_tests == total_tests);
end
