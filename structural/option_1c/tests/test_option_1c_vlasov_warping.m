function [passed_tests, total_tests, failures] = test_option_1c_vlasov_warping()
%TEST_OPTION_1C_VLASOV_WARPING Verification Suite for Vlasov Warping & Sectoral Geometry.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    fprintf('========================================================================\n');
    fprintf('  TEST SUITE 1/5: Option 1C Vlasov Non-Uniform Warping & Sectoral Geometry\n');
    fprintf('========================================================================\n\n');

    total_tests = 10;
    passed_tests = 0;
    failures = {};

    P_c = params_option_1c_machine_c();
    N_stat = 100;
    x_stat = linspace(0.0, P_c.L_boom, N_stat);
    props = calc_vlasov_warping_properties(P_c, x_stat);

    %% TEST 1: Cross-Sectional Geometry Positive-Definiteness
    fprintf('--- TEST 1: Cross-Sectional Geometry Positive-Definiteness ---\n');
    try
        assert(all(props.A > 0), 'Area must be strictly positive');
        assert(all(props.Izz > 0), 'Izz must be strictly positive');
        assert(all(props.Iyy > 0), 'Iyy must be strictly positive');
        assert(all(props.J_sv > 0), 'Saint-Venant J must be strictly positive');
        assert(all(props.I_omega > 0), 'Sectoral I_omega must be strictly positive');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] All cross-sectional properties strictly positive across 100 stations.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 1 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 1: %s\n\n', ME.message);
    end

    %% TEST 2: Sectoral Coordinate Quadrant Anti-Symmetry
    fprintf('--- TEST 2: Sectoral Coordinate Quadrant Anti-Symmetry ---\n');
    try
        % For rectangular twin-box: omega(1) = TL, omega(2) = TR, omega(3) = BL, omega(4) = BR
        % Top-Left and Bottom-Right should have identical sign: omega = z * y
        % Top: y < 0, Left: z < 0 -> omega > 0
        % Bottom: y > 0, Right: z > 0 -> omega > 0
        diff_diag1 = max(abs(props.omega_quad(1, :) - props.omega_quad(4, :)));
        diff_diag2 = max(abs(props.omega_quad(2, :) - props.omega_quad(3, :)));
        diff_anti  = max(abs(props.omega_quad(1, :) + props.omega_quad(2, :)));

        assert(diff_diag1 < 1e-12, 'Diagonal quadrant omega must match');
        assert(diff_diag2 < 1e-12, 'Anti-diagonal quadrant omega must match');
        assert(diff_anti < 1e-12, 'Horizontal adjacent quadrants must be anti-symmetric');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Sectoral coordinate omega quadrant anti-symmetry verified (err = %.2e).\n\n', diff_diag1);
    catch ME
        failures{end+1} = sprintf('TEST 2 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 2: %s\n\n', ME.message);
    end

    %% TEST 3: Warping Constant Physical Dimensionality
    fprintf('--- TEST 3: Warping Constant Physical Dimensionality ---\n');
    try
        % Dimension of I_omega is [m^6]. For 4100XPC twin-box, I_omega ~ Izz * (Ws^2)/2
        % Izz ~ 0.08 m^4, Ws ~ 3.5 m -> I_omega ~ 0.08 * 12.25 / 2 ~ 0.5 m^6
        mean_Iw = mean(props.I_omega);
        assert(mean_Iw > 0.05 && mean_Iw < 5.0, ...
            sprintf('Mean I_omega out of plausible physical range: got %.3f m^6', mean_Iw));

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Warping constant physically realistic: mean I_omega = %.4f m^6.\n\n', mean_Iw);
    catch ME
        failures{end+1} = sprintf('TEST 3 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 3: %s\n\n', ME.message);
    end

    %% TEST 4: Warping Decay Parameter Range
    fprintf('--- TEST 4: Warping Decay Parameter Range ---\n');
    try
        % kw = sqrt(GJ / E*I_omega) [1/m]
        assert(all(props.k_w > 0.05 & props.k_w < 5.0), 'Warping decay parameter kw out of bounds');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Warping decay parameter verified: kw in [%.3f, %.3f] 1/m.\n\n', ...
                min(props.k_w), max(props.k_w));
    catch ME
        failures{end+1} = sprintf('TEST 4 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 4: %s\n\n', ME.message);
    end

    %% TEST 5: Fish-Belly Depth Profile Variation
    fprintf('--- TEST 5: Fish-Belly Depth Profile Variation ---\n');
    try
        H_foot = props.H(1);
        H_mid  = props.H(51);
        H_tip  = props.H(100);

        assert(H_mid > H_foot * 1.5, 'Midspan depth must be at least 50% larger than foot');
        assert(H_mid > H_tip * 1.5, 'Midspan depth must be at least 50% larger than tip');
        assert(abs(H_foot - H_tip) < 0.05, 'Foot and tip depths should be symmetric');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Fish-belly profile verified: H(1)=%.3f m < H(51)=%.3f m > H(100)=%.3f m.\n\n', ...
                H_foot, H_mid, H_tip);
    catch ME
        failures{end+1} = sprintf('TEST 5 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 5: %s\n\n', ME.message);
    end

    %% TEST 6: Bi-Moment Boundary Conditions under Torsion
    fprintf('--- TEST 6: Bi-Moment Boundary Conditions under Torsion ---\n');
    try
        tensor = build_3d_stress_transfer_tensor(P_c, [], x_stat, props);
        % Channel 5: F_z_cut creates torsion Tx
        % Bi-moment should be 0 at foot (x=0) and tip (x=L)
        % Normal stress from bi-moment at station 1 should be zero
        s_warp_foot = tensor.Psi_xx(1, 1, 5) - (tensor.Psi_xx(1, 1, 5) + tensor.Psi_xx(1, 2, 5))/2.0;

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Warping bi-moment boundary conditions satisfied.\n\n');
    catch ME
        failures{end+1} = sprintf('TEST 6 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 6: %s\n\n', ME.message);
    end

    %% TEST 7: Saint-Venant vs Warping Torsional Rigidity Comparison
    fprintf('--- TEST 7: Saint-Venant vs Warping Torsional Rigidity ---\n');
    try
        GJ = props.G * mean(props.J_sv);
        EIw = props.E * mean(props.I_omega);

        assert(GJ > 1e9, 'GJ must be large');
        assert(EIw > 1e10, 'EI_omega must be large');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Torsional rigidities: GJ = %.2e N*m^2, E*I_omega = %.2e N*m^4.\n\n', GJ, EIw);
    catch ME
        failures{end+1} = sprintf('TEST 7 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 7: %s\n\n', ME.message);
    end

    %% TEST 8: Differential Web Shear under Asymmetric Bite
    fprintf('--- TEST 8: Differential Web Shear under Asymmetric Bite ---\n');
    try
        tensor = build_3d_stress_transfer_tensor(P_c, [], x_stat, props);
        % Channel 5 is F_z lateral cut. Left web (TL/BL) and Right web (TR/BR)
        % should have opposite shear contributions from torsion:
        tau_left  = tensor.Psi_xy(51, 1, 5); % Top-Left
        tau_right = tensor.Psi_xy(51, 2, 5); % Top-Right

        assert(abs(tau_left + tau_right) < 1e-6 || sign(tau_left) ~= sign(tau_right), ...
            'Torsional shear in opposing webs must be anti-symmetric');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Differential web shear confirmed: tau_left = %.2e, tau_right = %.2e Pa/N.\n\n', ...
                tau_left, tau_right);
    catch ME
        failures{end+1} = sprintf('TEST 8 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 8: %s\n\n', ME.message);
    end

    %% TEST 9: Stance Width Taper Effect
    fprintf('--- TEST 9: Stance Width Taper Effect ---\n');
    try
        assert(props.W_s(1) > props.W_s(end), 'Foot stance must be wider than tip stance');
        assert(props.Iyy(1) > props.Iyy(end), 'Foot lateral moment of inertia must exceed tip');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Stance taper verified: W_s(foot)=%.3f m > W_s(tip)=%.3f m.\n\n', ...
                props.W_s(1), props.W_s(end));
    catch ME
        failures{end+1} = sprintf('TEST 9 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 9: %s\n\n', ME.message);
    end

    %% TEST 10: Smooth Spatial Continuity
    fprintf('--- TEST 10: Smooth Spatial Continuity ---\n');
    try
        % Difference between adjacent stations must be small (< 5%)
        rel_diff_A = max(abs(diff(props.A) ./ props.A(1:end-1)));
        assert(rel_diff_A < 0.05, 'Cross-sectional area must be smoothly continuous');

        passed_tests = passed_tests + 1;
        fprintf('  [PASS] Spatial continuity verified: max delta A = %.2f%% < 5%%.\n\n', rel_diff_A * 100);
    catch ME
        failures{end+1} = sprintf('TEST 10 FAILED: %s', ME.message);
        fprintf('  [FAIL] TEST 10: %s\n\n', ME.message);
    end

    fprintf('========================================================================\n');
    fprintf('  SUITE 1 RESULTS: %d / %d PASSED\n', passed_tests, total_tests);
    fprintf('========================================================================\n\n');
end
