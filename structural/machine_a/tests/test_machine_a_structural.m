%TEST_MACHINE_A_STRUCTURAL Verification and Benchmarking Harness for Machine A.
%
%   PURPOSE:
%     Comprehensive verification and test suite for Option 1A (Dual-Path 1D
%     Dynamic Timoshenko Beam + FEA Kt Scaling) for Machine A (P&H 2100BL
%     Benchmark, 11.5 m^3 electric mining rope shovel).
%
%   VERIFICATION CHECKS:
%     1. Parameter provenance verification against params_machine_a.m
%     2. Equilibrium closure (<1e-9 relative to applied forces/moments)
%     3. Linearity check (f(2F) == 2f(F) to <1e-12)
%     4. Zero-load check (F=0, g=0 -> sigma=0 identically)
%     5. Path 1 vs Path 2 FEA cross-verification (agreement within 5% for bending moments)
%     6. Real-time execution benchmark: 1,000 evaluations with mean <1.5 ms per step
%     7. Kt notch stress scaling verification (elastic + Neuber plastic correction)
%
%   STANDARD:
%     Project MT-189 Strict 7-Stage Research Protocol, Audit Rule 4 & Rule V28.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

clear; clc;
fprintf('========================================================================\n');
fprintf('  Project MT-189: Machine A (P&H 2100BL Benchmark) Structural Option 1A  \n');
fprintf('  Comprehensive Verification & Real-Time Timing Test Harness            \n');
fprintf('========================================================================\n\n');

%% Add Paths
base_dir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(base_dir, '00_design'));
addpath(fullfile(base_dir, 'path1_analytical'));
addpath(fullfile(base_dir, 'path2_fea'));

total_tests = 7;
passed_tests = 0;

%% -------------------------------------------------------------------------
%% TEST 1: Parameter Provenance Verification against params_machine_a.m
%% -------------------------------------------------------------------------
fprintf('--- TEST 1: Parameter Provenance Verification ---\n');
P = params_machine_a();

% 1. Actuator stall ceilings [Rasuli 2014, Table II]
assert(P.F_hoist_max == 1.20e6, 'FAIL: F_hoist_max must be 1,200 kN [Rasuli 2014]');
assert(P.F_crowd_max == 0.45e6, 'FAIL: F_crowd_max must be 450 kN [Rasuli 2014]');

% 2. Kinematic geometry [Rasuli 2012, Sec 3.1-3.2]
assert(P.L_boom == 18.30, 'FAIL: L_boom must be 18.30 m [Rasuli 2012]');
assert(P.theta_boom_deg == 45.0, 'FAIL: theta_boom must be 45.0 deg [Rasuli 2012]');
assert(P.L_b1 == 9.15, 'FAIL: L_b1 must be 9.15 m [Rasuli 2012]');
assert(P.L_b2 == 9.15, 'FAIL: L_b2 must be 9.15 m [Rasuli 2012]');
assert(P.D_sheave == 1.83, 'FAIL: D_sheave must be 1.83 m [Rasuli 2012]');
assert(P.L_handle_total == 12.00, 'FAIL: L_handle_total must be 12.00 m [Rasuli 2012]');

% 3. Handle cross-section [Frimpong et al. 2004, 2006]
assert(P.H_h == 0.70, 'FAIL: Handle height must be 0.70 m [Frimpong 2006]');
assert(P.B_h == 0.60, 'FAIL: Handle width must be 0.60 m [Frimpong 2006]');
assert(P.t_w == 0.032, 'FAIL: Handle wall plate must be 32 mm [Frimpong 2006]');
assert(abs(P.A_h - 0.079104) < 1e-5, 'FAIL: Handle steel area must be 0.079104 m^2');
assert(abs(P.Izz_h - 0.005659) < 1e-4, 'FAIL: Handle Izz must match box girder formula (~0.005659 m^4)');
assert(abs(P.Zzz_h - 0.016169) < 1e-4, 'FAIL: Handle Zzz must match section modulus (~0.016169 m^3)');

% 4. Material: ASTM A572 Grade 50 Steel [ASTM A572 Standard Specification]
assert(P.sigma_yield == 345.0e6, 'FAIL: sigma_yield must be 345 MPa [ASTM A572]');
assert(P.sigma_ultimate == 450.0e6, 'FAIL: sigma_ultimate must be 450 MPa [ASTM A572]');
assert(P.E == 205.0e9, 'FAIL: E must be 205 GPa [ASTM A572]');
assert(P.nu == 0.30, 'FAIL: nu must be 0.30 [ASTM A572]');
assert(abs(P.G - 78.846e9) < 1e7, 'FAIL: G must be 78.846 GPa [ASTM A572]');
assert(P.rho_steel == 7850.0, 'FAIL: rho must be 7,850 kg/m^3 [ASTM A572]');

passed_tests = passed_tests + 1;
fprintf('  [PASS] All parameters verified against params_machine_a.m and literature sources.\n\n');

%% -------------------------------------------------------------------------
%% TEST 2: Equilibrium Closure Check (< 1e-9 relative error)
%% -------------------------------------------------------------------------
fprintf('--- TEST 2: Equilibrium Closure Check ---\n');
q_test = [deg2rad(-15.0); 7.50];
F_test = [150e3; 350e3; 50e3; 900e3; 250e3]; % Realistic ST-01 / ST-02 digging load

[S_dyn, Psi_dyn] = transfer_matrix_machine_a(q_test, F_test, P, false);
[~, ~, S_grav]   = transfer_matrix_machine_a(q_test, zeros(5,1), P, true);

% Boom Foot is Station 12 (s = 0.0 m); Boom Sheave is Station 22 (s = 18.30 m)
Mz_foot_dyn   = S_dyn(12, 6);
Mz_sheave_dyn = S_dyn(22, 6);
Mz_foot_grav   = S_grav(12, 6);
Mz_sheave_grav = S_grav(22, 6);

% Characteristic applied moment for normalization: F_hoist * L_boom = 900 kN * 18.3 m = 1.647e7 N*m
M_ref = norm(F_test) * P.L_boom;

rel_err_foot_dyn   = abs(Mz_foot_dyn) / M_ref;
rel_err_sheave_dyn = abs(Mz_sheave_dyn) / M_ref;
rel_err_foot_grav   = abs(Mz_foot_grav) / (P.working_mass_kg * P.g * P.L_boom);
rel_err_sheave_grav = abs(Mz_sheave_grav) / (P.working_mass_kg * P.g * P.L_boom);

fprintf('  Dynamic load foot pin Mz residual:   %.2e N*m (Rel error: %.2e, tol < 1e-9)\n', Mz_foot_dyn, rel_err_foot_dyn);
fprintf('  Dynamic load sheave pin Mz residual: %.2e N*m (Rel error: %.2e, tol < 1e-9)\n', Mz_sheave_dyn, rel_err_sheave_dyn);
fprintf('  Self-weight foot pin Mz residual:    %.2e N*m (Rel error: %.2e, tol < 1e-9)\n', Mz_foot_grav, rel_err_foot_grav);
fprintf('  Self-weight sheave pin Mz residual:  %.2e N*m (Rel error: %.2e, tol < 1e-9)\n', Mz_sheave_grav, rel_err_sheave_grav);

assert(rel_err_foot_dyn < 1e-9, 'FAIL: Dynamic equilibrium closure failed at boom foot');
assert(rel_err_sheave_dyn < 1e-9, 'FAIL: Dynamic equilibrium closure failed at boom sheave');
assert(rel_err_foot_grav < 1e-9, 'FAIL: Self-weight equilibrium closure failed at boom foot');
assert(rel_err_sheave_grav < 1e-9, 'FAIL: Self-weight equilibrium closure failed at boom sheave');

passed_tests = passed_tests + 1;
fprintf('  [PASS] Equilibrium closure verified to < 1e-9.\n\n');

%% -------------------------------------------------------------------------
%% TEST 3: Linearity Check (f(2F) == 2f(F) to < 1e-12)
%% -------------------------------------------------------------------------
fprintf('--- TEST 3: Transfer Matrix Linearity Check ---\n');
F_1 = [120e3; 280e3; 45e3; 750e3; 220e3];
F_2 = 2.0 * F_1;

[S_1, ~] = transfer_matrix_machine_a(q_test, F_1, P, false);
[S_2, ~] = transfer_matrix_machine_a(q_test, F_2, P, false);

diff_linearity = S_2 - 2.0 * S_1;
max_rel_lin_err = max(abs(diff_linearity(:))) / max(abs(S_1(:)));

fprintf('  Max linearity discrepancy ||S(2F) - 2S(F)|| / ||S(F)||: %.2e (tol < 1e-12)\n', max_rel_lin_err);
assert(max_rel_lin_err < 1e-12, 'FAIL: Linearity test failed; transfer matrix is not strictly linear.');

passed_tests = passed_tests + 1;
fprintf('  [PASS] Transfer matrix linearity verified to < 1e-12.\n\n');

%% -------------------------------------------------------------------------
%% TEST 4: Zero-Load Check (F = 0, g = 0 -> S = 0 identically)
%% -------------------------------------------------------------------------
fprintf('--- TEST 4: Zero-Load Check ---\n');
F_zero = zeros(5, 1);
[S_zero, ~] = transfer_matrix_machine_a(q_test, F_zero, P, false);
stresses_zero = eval_stresses_nominal_a(S_zero, P);

max_S_zero = max(abs(S_zero(:)));
max_stress_zero = max(abs(stresses_zero(:)));

fprintf('  Max internal force at zero load: %.2e N\n', max_S_zero);
fprintf('  Max nominal stress at zero load: %.2e Pa\n', max_stress_zero);

assert(max_S_zero == 0.0, 'FAIL: Zero-load test failed for internal sectional forces.');
assert(max_stress_zero == 0.0, 'FAIL: Zero-load test failed for nominal stresses.');

passed_tests = passed_tests + 1;
fprintf('  [PASS] Zero-load condition verified (identically 0).\n\n');

%% -------------------------------------------------------------------------
%% TEST 5: Path 1 vs Path 2 FEA Cross-Verification (Agreement within 5%)
%% -------------------------------------------------------------------------
fprintf('--- TEST 5: Path 1 Analytical vs Path 2 FEA Cross-Verification ---\n');
% Test across standard mining load cases ST-01 and ST-02
load_cases = struct();
load_cases(1).name = 'ST-01 (Nominal Symmetric Digging)';
load_cases(1).q = [deg2rad(-20.0); 6.50];
load_cases(1).F = [50e3; 250e3; 0.0; 650e3; 180e3];

load_cases(2).name = 'ST-02 (Drive Stall Shock Peak)';
load_cases(2).q = [deg2rad(-10.0); 8.00];
load_cases(2).F = [100e3; 450e3; 0.0; 1200e3; 450e3]; % Rasuli 2014 stall ceilings

for lc = 1:numel(load_cases)
    q_lc = load_cases(lc).q;
    F_lc = load_cases(lc).F;

    % Path 1 Analytical:
    S_p1 = transfer_matrix_machine_a(q_lc, F_lc, P, false);

    % Path 2 FEA Beam Elements:
    S_p2 = fea_beam_machine_a(q_lc, F_lc, P, false);

    % Extract in-plane bending moments M_z (Column 6):
    Mz_p1 = S_p1(:, 6);
    Mz_p2 = S_p2(:, 6);

    % Significant loaded stations (handle overhang and boom span):
    sig_stations = [5:11, 13:21];
    diff_Mz = abs(Mz_p1(sig_stations) - Mz_p2(sig_stations));
    norm_Mz = max(abs(Mz_p1(sig_stations)));
    rel_diff_pct = (diff_Mz / norm_Mz) * 100.0;
    max_rel_diff_pct = max(rel_diff_pct);

    % Compute R^2 correlation:
    R_mat = corrcoef(Mz_p1(sig_stations), Mz_p2(sig_stations));
    R2_val = R_mat(1, 2)^2;

    fprintf('  Load Case: %s\n', load_cases(lc).name);
    fprintf('    Max relative bending moment difference: %.2f %% (Tolerance: < 5.0 %%)\n', max_rel_diff_pct);
    fprintf('    Correlation coefficient R^2:            %.5f   (Target: > 0.99000)\n', R2_val);

    assert(max_rel_diff_pct < 5.0, sprintf('FAIL: Path 1 vs Path 2 difference %.2f%% exceeds 5%% in %s', max_rel_diff_pct, load_cases(lc).name));
    assert(R2_val > 0.99, sprintf('FAIL: R^2 correlation %.5f is below 0.99 in %s', R2_val, load_cases(lc).name));
end

passed_tests = passed_tests + 1;
fprintf('  [PASS] Path 1 Analytical vs Path 2 FEA cross-verified (within 5%% and R^2 > 0.99).\n\n');

%% -------------------------------------------------------------------------
%% TEST 6: Real-Time Execution Benchmark (1,000 Evaluations < 1.5 ms)
%% -------------------------------------------------------------------------
fprintf('--- TEST 6: Real-Time Execution Benchmark (1,000 Evaluations) ---\n');
N_bench = 1000;
q_bench = [deg2rad(-15.0); 7.50];
F_bench = [100e3; 300e3; 50e3; 850e3; 220e3];

% Warm-up JIT:
for w = 1:50
    [~, ~] = transfer_matrix_machine_a(q_bench, F_bench, P, true);
end

tic;
for k = 1:N_bench
    [S_out, Psi_out] = transfer_matrix_machine_a(q_bench, F_bench, P, true);
end
t_bench_total_s = toc;
t_bench_mean_ms = (t_bench_total_s / N_bench) * 1000.0;

fprintf('  Total time for %d evaluations: %.4f s\n', N_bench, t_bench_total_s);
fprintf('  Mean execution time per evaluation: %.4f ms (Target: < 1.500 ms)\n', t_bench_mean_ms);
fprintf('  Frame budget margin at 30 Hz (33.33 ms): %.2f %%\n', (1.0 - t_bench_mean_ms / 33.333) * 100.0);

assert(t_bench_mean_ms < 1.5, sprintf('FAIL: Execution time %.4f ms exceeds 1.5 ms limit', t_bench_mean_ms));

passed_tests = passed_tests + 1;
fprintf('  [PASS] Real-time latency benchmark satisfied (< 1.5 ms).\n\n');

%% -------------------------------------------------------------------------
%% TEST 7: Kt Notch Stress Scaling & Neuber Plastic Correction Verification
%% -------------------------------------------------------------------------
fprintf('--- TEST 7: Kt Notch Stress Scaling & Neuber Correction ---\n');

% Certified Hot-Spot List and Values:
% 1. Boom foot pin lug:     Kt = 2.85 in [2.5, 3.2] [Pilkey 2008]
% 2. Shipper saddle weld:   Kt = 2.45 in [2.2, 2.8] [IIW 2016]
% 3. Sheave trunnion:       Kt = 1.95 in [1.8, 2.4] [Peterson 2008]
% 4. Handle saddle notch:   Kt = 2.05 in [1.8, 2.2] [Johnson 1985]

joints = {'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle'};
expected_Kts = [2.85, 2.45, 1.95, 2.05];
ranges       = [2.5, 3.2; 2.2, 2.8; 1.8, 2.4; 1.8, 2.2];

for j = 1:numel(joints)
    jid = joints{j};
    exp_Kt = expected_Kts(j);
    rng    = ranges(j, :);

    % 1. Elastic Regime Verification (sigma_nom = 40 MPa):
    s_nom_elastic = 40.0e6;
    [s_notch_e, eps_notch_e, dep_e, info_e] = kt_notch_scaling_a(s_nom_elastic, jid, P);

    assert(info_e.Kt == exp_Kt, sprintf('FAIL: %s Kt mismatch (got %.2f, expected %.2f)', jid, info_e.Kt, exp_Kt));
    assert(info_e.in_range, sprintf('FAIL: %s Kt not in certified range [%.2f, %.2f]', jid, rng(1), rng(2)));
    assert(abs(s_notch_e - exp_Kt * s_nom_elastic) < 1.0, sprintf('FAIL: %s elastic scaling error', jid));
    assert(dep_e == 0.0, sprintf('FAIL: %s plastic strain should be 0 in elastic regime', jid));

    % 2. Plastic Regime Verification under Stall Shock (sigma_nom = 260 MPa per Explorer Handoff Sec 2.3.3):
    % Pseudo-elastic stress = Kt * 260 MPa > 345 MPa
    s_nom_plastic = 260.0e6;
    [s_notch_p, eps_notch_p, dep_p, info_p] = kt_notch_scaling_a(s_nom_plastic, jid, P);

    assert(info_p.is_plastic == true, sprintf('FAIL: %s should experience local plastic deformation', jid));
    assert(abs(s_notch_p) > P.sigma_yield * 0.95, sprintf('FAIL: %s true notch stress must be near or above yield', jid));
    assert(abs(s_notch_p) < exp_Kt * s_nom_plastic, sprintf('FAIL: %s true stress must be bounded below pseudo-elastic stress', jid));
    assert(dep_p > 0.0, sprintf('FAIL: %s plastic strain range must be > 0', jid));
    assert(info_p.neuber_residuals < 1e-4, sprintf('FAIL: %s Neuber energy equation residual exceeds tolerance', jid));

    fprintf('  %s: Kt = %.2f in [%.1f, %.1f] | Elastic: %.1f MPa | Plastic: %.1f MPa (eps_p = %.4e)\n', ...
        jid, info_e.Kt, rng(1), rng(2), s_notch_e/1e6, s_notch_p/1e6, dep_p);
end

% 3. Near-Yield Continuity Verification (C^0 smooth transition at yield threshold):
s_yield_nom = P.sigma_yield / 2.85; % Yield transition nominal stress for boom foot
[s_notch_sub, ~, dep_sub, info_sub] = kt_notch_scaling_a(s_yield_nom - 1.0, 'boom_foot', P);
[s_notch_sup, ~, dep_sup, info_sup] = kt_notch_scaling_a(s_yield_nom + 1.0, 'boom_foot', P);
assert(abs(s_notch_sub - P.sigma_yield) < 1.0e3, 'FAIL: Sub-yield notch stress should equal yield boundary within 1 kPa');
assert(abs(s_notch_sup - P.sigma_yield) < 1.0e3, 'FAIL: Super-yield notch stress should equal yield boundary within 1 kPa');
assert(dep_sub == 0.0, 'FAIL: Sub-yield plastic strain must be exactly 0.0');
assert(dep_sup < 1.0e-5, 'FAIL: Super-yield plastic strain must start smoothly from 0.0');
assert(info_sup.neuber_residuals < 1.0e-6, 'FAIL: Transition energy residual exceeds tolerance');
fprintf('  Near-yield continuity verified: s_sub = %.4f MPa, s_sup = %.4f MPa, dep_sup = %.2e (res = %.2e)\n', ...
    s_notch_sub/1e6, s_notch_sup/1e6, dep_sup, info_sup.neuber_residuals);

% 4. Lateral Flange Shear Sign Invariance & Bilateral Symmetry Check:
S_pos = zeros(22, 6); S_pos(1, 3) = +100.0e3; S_pos(1, 4) = +50.0e3;
S_neg = zeros(22, 6); S_neg(1, 3) = -100.0e3; S_neg(1, 4) = +50.0e3;
st_pos = eval_stresses_nominal_a(S_pos, P);
st_neg = eval_stresses_nominal_a(S_neg, P);
assert(abs(st_pos(1, 5) - st_neg(1, 5)) < 1.0e-6, 'FAIL: Peak flange shear stress tau_xz must be invariant to Vz sign');
assert(abs(st_pos(1, 6) - st_neg(1, 6)) < 1.0e-6, 'FAIL: Outer corner von Mises stress must be invariant to Vz sign');
fprintf('  Lateral flange shear sign invariance verified: tau_xz = %.4f MPa (both signs), discrepancy = %.2e Pa\n', ...
    st_pos(1, 5)/1e6, abs(st_pos(1, 5) - st_neg(1, 5)));

passed_tests = passed_tests + 1;
fprintf('  [PASS] Kt notch scaling, Neuber plastic correction, and sign invariance verified across all joints.\n\n');

%% -------------------------------------------------------------------------
%% Final Summary
%% -------------------------------------------------------------------------
fprintf('========================================================================\n');
fprintf('  VERIFICATION COMPLETE: %d / %d Tests Passed Successfully (100%%).\n', passed_tests, total_tests);
fprintf('  Machine A Option 1A Implementation Certified.\n');
fprintf('========================================================================\n');
