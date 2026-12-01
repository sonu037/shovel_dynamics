%TEST_MACHINE_C_STRUCTURAL Comprehensive Verification and Benchmarking Suite for Machine C (P&H 4100XPC).
%
%   PURPOSE:
%     Comprehensive verification and test suite for Option 1A (Dual-Path 1D
%     Dynamic Timoshenko Beam + FEA Kt Scaling) for Machine C (P&H 4100XPC
%     Reference Machine, 58.6-64.8 m^3 electric mining rope shovel).
%
%   VERIFICATION CHECKS:
%     1. Parameter provenance against certified OEM sources (XS-3923-1 & XS-4222)
%     2. Equilibrium closure (<1e-9 relative to applied forces/moments)
%     3. Transfer matrix linearity check (f(2F) == 2f(F) to <1e-12)
%     4. Zero-load check (F=0, g=0 -> S=0 identically)
%     5. Path 1 vs Path 2 FEA cross-verification (<5% moment diff, R^2 > 0.99)
%     6. Real-time execution benchmark (1,000 evaluations with mean <1.5 ms per step)
%     7. Multi-axial Kt notch scaling & Neuber plastic correction across all 5 hot-spots
%     8. Ultra-class boom axial thrust verification (10.0 to 18.0 MN)
%     9. Boom midspan machinery sagging moment verification (M_sag ~ 1.655 MN*m)
%    10. Twin-box handle differential bending & bilateral symmetry check
%
%   STANDARD:
%     Project MT-189 Strict 7-Stage Research Protocol, Audit Rule 4 & Rule V28.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

clear; clc;
fprintf('========================================================================\n');
fprintf('  Project MT-189: Machine C (P&H 4100XPC Reference) Structural Option 1A\n');
fprintf('  Comprehensive Verification & Real-Time Timing Test Harness            \n');
fprintf('========================================================================\n\n');

%% Add Paths
base_dir = fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(base_dir, '00_design'));
addpath(fullfile(base_dir, 'path1_analytical'));
addpath(fullfile(base_dir, 'path2_fea'));

total_tests = 10;
passed_tests = 0;

%% -------------------------------------------------------------------------
%% TEST 1: Parameter Provenance Verification against XS-3923-1 & XS-4222
%% -------------------------------------------------------------------------
fprintf('--- TEST 1: Parameter Provenance Verification ---\n');
P = params_machine_c_4100xpc();

% 1. Component Masses [XS-4222]
assert(P.m_boom_bare == 66226.0, 'FAIL: Bare boom mass must be 66,226 kg (146,000 lb) [XS-4222, p. 4]');
assert(P.m_boom_dressed == 112266.0, 'FAIL: Fully dressed boom mass must be 112,266 kg (247,500 lb) [XS-4222, p. 4]');
assert(P.m_machinery == 46040.0, 'FAIL: Crowd machinery mass must be 46,040 kg (101,500 lb) [XS-4222, p. 4]');
assert(P.m_shipper_shaft == 7530.0, 'FAIL: Shipper shaft mass must be 7,530 kg (16,600 lb) [XS-4222, pp. 6 & 8]');
assert(P.m_shipper_gear == 3447.0, 'FAIL: Shipper bull gear mass must be 3,447 kg (7,600 lb) [XS-4222, p. 6]');
assert(P.m_shipper_pinions == 2091.0, 'FAIL: Shipper pinions mass must be 2,091 kg (4,610 lb) [XS-4222, p. 6]');
assert(P.m_saddle_blocks == 10432.0, 'FAIL: Saddle blocks pair mass must be 10,432 kg (23,000 lb) [XS-4222, pp. 6 & 8]');
assert(P.m_point_sheaves == 6124.0, 'FAIL: Boom point sheaves pair mass must be 6,124 kg (13,500 lb) [XS-4222, pp. 6 & 8]');
assert(P.m_foot_pins == 1010.0, 'FAIL: Boom foot pins pair mass must be 1,010 kg (2,226 lb) [XS-4222, pp. 6 & 8]');
assert(P.m_handle_bare == 44226.0, 'FAIL: Bare handle mass must be 44,226 kg (97,500 lb) [XS-4222, p. 4]');
assert(P.m_handle_shipping == 45301.0, 'FAIL: Shipping handle mass must be 45,301 kg (99,870 lb) [XS-4222, p. 6]');
assert(P.m_dipper == 79380.0, 'FAIL: Dipper assembly mass must be 79,380 kg (175,000 lb) [XS-4222, p. 3]');
assert(P.payload_nom_kg == 104326.0, 'FAIL: Nominal payload must be 104,326 kg (115 short tons) [XS-3923-1, p. 1]');
assert(P.rated_suspended_load_kg == 188694.0, 'FAIL: Rated suspended load must be 188,694 kg (208 short tons) [XS-3923-1, p. 1]');

% 2. Kinematics & Geometry [XS-3923-1, XS-4222]
assert(P.L_boom == 20.726, 'FAIL: Boom chord length must be 20.726 m (68 ft 0 in) [XS-3923-1, p. 1]');
assert(P.theta_boom_deg == 45.0, 'FAIL: Boom angle must be 45.0 deg [XS-3923-1, p. 1]');
assert(P.W_spread == 4.242, 'FAIL: Boom foot stance spread must be 4.242 m (13 ft 11 in) [XS-4222, p. 4]');
assert(P.H_boom_mid == 2.870, 'FAIL: Boom midspan depth must be 2.870 m (9 ft 5 in) [XS-4222, p. 4]');
assert(P.L_handle_total == 12.471, 'FAIL: Handle girder length must be 12.471 m (40 ft 11 in) [XS-4222, p. 4]');
assert(P.W_legs == 3.200, 'FAIL: Dipper handle twin-leg spread must be 3.200 m (10 ft 6 in) [XS-4222, p. 4]');
assert(P.D_drum == 1.727, 'FAIL: Drum diameter must be 1.727 m (68 in) [XS-3923-1, p. 2]');
assert(P.d_hoist == 0.070, 'FAIL: Hoist wire rope must be 70 mm (2.75 in) [XS-3923-1, p. 2]');
assert(P.d_susp == 0.102, 'FAIL: Suspension strand must be 102 mm (4.0 in) [XS-3923-1, p. 2]');
assert(P.d_trip == 0.019, 'FAIL: Trip rope must be 19 mm (0.75 in) [XS-3923-1, p. 2]');

% 3. Drive Envelopes & Stall Ceilings [XS-3923-1]
assert(P.P_hoist_cont == 3774.0e3, 'FAIL: Hoist continuous power must be 3,774 kW [XS-3923-1, p. 2]');
assert(P.P_hoist_peak == 5540.0e3, 'FAIL: Hoist peak power must be 5,540 kW [XS-3923-1, p. 2]');
assert(P.P_crowd_cont == 537.0e3, 'FAIL: Crowd continuous power must be 537 kW [XS-3923-1, p. 2]');
assert(P.F_hoist_max == 2600.0e3, 'FAIL: Peak stall bail pull must be 2,600 kN [XS-3923-1, p. 2]');
assert(P.F_crowd_max == 1100.0e3, 'FAIL: Peak crowd stall push must be 1,100 kN [XS-3923-1, p. 2]');

% 4. Material Specifications [ASTM A572]
assert(P.sigma_yield == 345.0e6, 'FAIL: sigma_yield must be 345 MPa [ASTM A572]');
assert(P.E == 205.0e9, 'FAIL: E must be 205 GPa [ASTM A572]');
assert(P.nu == 0.30, 'FAIL: nu must be 0.30 [ASTM A572]');
assert(abs(P.G - 78.846e9) < 1e7, 'FAIL: G must be 78.846 GPa [ASTM A572]');
assert(P.rho_steel == 7850.0, 'FAIL: rho must be 7,850 kg/m^3 [ASTM A572]');

passed_tests = passed_tests + 1;
fprintf('  [PASS] All parameters verified against XS-3923-1, XS-4222, and ASTM standards.\n\n');

%% -------------------------------------------------------------------------
%% TEST 2: Equilibrium Closure Check (< 1e-9 relative error)
%% -------------------------------------------------------------------------
fprintf('--- TEST 2: Equilibrium Closure Check ---\n');
q_test = [deg2rad(-15.0); 8.50];
F_test = [300e3; 800e3; 120e3; 2000e3; 600e3]; % Realistic ultra-class ST-01 / ST-02 digging load

[S_dyn, Psi_dyn] = transfer_matrix_machine_c(q_test, F_test, P, false);
[~, ~, S_grav]   = transfer_matrix_machine_c(q_test, zeros(5,1), P, true);

% Boom Foot is Station 12 (s = 0.0 m); Boom Sheave is Station 22 (s = 20.726 m)
Mz_foot_dyn   = S_dyn(12, 6);
Mz_sheave_dyn = S_dyn(22, 6);
Mz_foot_grav   = S_grav(12, 6);
Mz_sheave_grav = S_grav(22, 6);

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
%% TEST 3: Transfer Matrix Linearity Check (f(2F) == 2f(F) to < 1e-12)
%% -------------------------------------------------------------------------
fprintf('--- TEST 3: Transfer Matrix Linearity Check ---\n');
F_1 = [250e3; 650e3; 100e3; 1800e3; 550e3];
F_2 = 2.0 * F_1;

[S_1, ~] = transfer_matrix_machine_c(q_test, F_1, P, false);
[S_2, ~] = transfer_matrix_machine_c(q_test, F_2, P, false);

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
[S_zero, ~] = transfer_matrix_machine_c(q_test, F_zero, P, false);
stresses_zero = eval_stresses_nominal_c(S_zero, P);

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
load_cases = struct();
load_cases(1).name = 'ST-01 (Nominal Symmetric Digging)';
load_cases(1).q = [deg2rad(-20.0); 8.00];
load_cases(1).F = [150e3; 700e3; 0.0; 1800e3; 450e3];

load_cases(2).name = 'ST-02 (Drive Stall Shock Peak)';
load_cases(2).q = [deg2rad(-10.0); 9.50];
load_cases(2).F = [250e3; 1200e3; 0.0; 2600e3; 1100e3]; % Peak stall envelope [XS-3923-1]

for lc = 1:numel(load_cases)
    q_lc = load_cases(lc).q;
    F_lc = load_cases(lc).F;

    % Path 1 Analytical:
    S_p1 = transfer_matrix_machine_c(q_lc, F_lc, P, false);

    % Path 2 FEA Beam Elements:
    S_p2 = fea_beam_machine_c(q_lc, F_lc, P, false);

    % Path 2 FEA with self-weight enabled and with default calls:
    S_p2_grav    = fea_beam_machine_c(q_lc, F_lc, P, true);
    S_p2_default = fea_beam_machine_c(q_lc, F_lc, P);
    S_p2_def2    = fea_beam_machine_c(q_lc, F_lc);
    assert(isequal(size(S_p2_grav), [22, 6]), 'FAIL: fea_beam_machine_c with include_grav=true must return [22 x 6]');
    assert(max(abs(S_p2_grav(:) - S_p2_default(:))) < 1e-9, 'FAIL: Default fea_beam_machine_c must match include_grav=true');
    assert(isequal(size(S_p2_def2), [22, 6]), 'FAIL: Two-argument fea_beam_machine_c(q, F) must return [22 x 6]');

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
q_bench = [deg2rad(-15.0); 8.50];
F_bench = [200e3; 600e3; 100e3; 1800e3; 500e3];

% Warm-up JIT:
for w = 1:50
    [~, ~] = transfer_matrix_machine_c(q_bench, F_bench, P, true);
end

tic;
for k = 1:N_bench
    [S_out, Psi_out] = transfer_matrix_machine_c(q_bench, F_bench, P, true);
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
%% TEST 7: Multi-Axial Kt Notch Scaling & Neuber Plastic Correction (5 Hot-Spots)
%% -------------------------------------------------------------------------
fprintf('--- TEST 7: Kt Notch Stress Scaling & Neuber Plastic Correction ---\n');

% 5 Certified Hot-Spots:
joints = {'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle', 'rear_torsion_box'};
expected_Kts = [2.85, 2.50, 2.10, 2.00, 3.00];
ranges       = [2.5, 3.2; 2.2, 2.8; 1.8, 2.4; 1.8, 2.2; 2.6, 3.5];

for j = 1:numel(joints)
    jid = joints{j};
    exp_Kt = expected_Kts(j);
    rng    = ranges(j, :);

    % 1. Elastic Regime Verification (sigma_nom = 40 MPa):
    s_nom_elastic = 40.0e6;
    [s_notch_e, eps_notch_e, dep_e, info_e] = kt_notch_scaling_c(s_nom_elastic, jid, P);

    assert(info_e.Kt == exp_Kt, sprintf('FAIL: %s Kt mismatch (got %.2f, expected %.2f)', jid, info_e.Kt, exp_Kt));
    assert(info_e.in_range, sprintf('FAIL: %s Kt not in certified range [%.2f, %.2f]', jid, rng(1), rng(2)));
    assert(abs(s_notch_e - exp_Kt * s_nom_elastic) < 1.0, sprintf('FAIL: %s elastic scaling error', jid));
    assert(dep_e == 0.0, sprintf('FAIL: %s plastic strain should be 0 in elastic regime', jid));

    % 2. Plastic Regime Verification under Stall Shock (sigma_nom = 200 MPa):
    s_nom_plastic = 200.0e6;
    [s_notch_p, eps_notch_p, dep_p, info_p] = kt_notch_scaling_c(s_nom_plastic, jid, P);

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
[s_notch_sub, ~, dep_sub, info_sub] = kt_notch_scaling_c(s_yield_nom - 1.0, 'boom_foot', P);
[s_notch_sup, ~, dep_sup, info_sup] = kt_notch_scaling_c(s_yield_nom + 1.0, 'boom_foot', P);
assert(abs(s_notch_sub - P.sigma_yield) < 1.0e3, 'FAIL: Sub-yield notch stress should equal yield boundary within 1 kPa');
assert(abs(s_notch_sup - P.sigma_yield) < 1.0e3, 'FAIL: Super-yield notch stress should equal yield boundary within 1 kPa');
assert(dep_sub == 0.0, 'FAIL: Sub-yield plastic strain must be exactly 0.0');
assert(dep_sup < 1.0e-5, 'FAIL: Super-yield plastic strain must start smoothly from 0.0');
assert(info_sup.neuber_residuals < 1.0e-6, 'FAIL: Transition energy residual exceeds tolerance');
fprintf('  Near-yield continuity verified: s_sub = %.4f MPa, s_sup = %.4f MPa, dep_sup = %.2e (res = %.2e)\n', ...
    s_notch_sub/1e6, s_notch_sup/1e6, dep_sup, info_sup.neuber_residuals);

% 4. Flange Shear Bilateral Symmetry Check:
S_pos = zeros(22, 6); S_pos(1, 3) = +150.0e3; S_pos(1, 4) = +80.0e3;
S_neg = zeros(22, 6); S_neg(1, 3) = -150.0e3; S_neg(1, 4) = +80.0e3;
st_pos = eval_stresses_nominal_c(S_pos, P);
st_neg = eval_stresses_nominal_c(S_neg, P);
assert(abs(st_pos(1, 5) - st_neg(1, 5)) < 1.0e-6, 'FAIL: Peak flange shear stress tau_xz must be invariant to Vz sign');
assert(abs(st_pos(1, 6) - st_neg(1, 6)) < 1.0e-6, 'FAIL: Outer corner von Mises stress must be invariant to Vz sign');
fprintf('  Bilateral symmetry verified: tau_xz = %.4f MPa (both signs), discrepancy = %.2e Pa\n', ...
    st_pos(1, 5)/1e6, abs(st_pos(1, 5) - st_neg(1, 5)));

passed_tests = passed_tests + 1;
fprintf('  [PASS] Multi-axial Kt scaling and Neuber plastic correction certified.\n\n');

%% -------------------------------------------------------------------------
%% TEST 8: Ultra-Class Boom Axial Thrust Verification (10.0 to 18.0 MN)
%% -------------------------------------------------------------------------
fprintf('--- TEST 8: Ultra-Class Boom Axial Thrust Verification (10-18 MN) ---\n');
% At peak stall bail pull (T_h = 2,600 kN, Load Case ST-02):
q_stall = [deg2rad(-15.0); 9.00];
F_stall = [200e3; 1000e3; 0.0; 2600e3; 1100e3]; % Peak stall envelope
S_stall = transfer_matrix_machine_c(q_stall, F_stall, P, true);

% Boom stations are 12 to 22. Axial forces are Column 1 (N < 0 for compression):
N_boom_thrust = -S_stall(12:22, 1); % Convert to positive magnitude compression [N]
P_foot_MN = N_boom_thrust(1) / 1e6;
P_mid_MN  = N_boom_thrust(6) / 1e6;
P_top_MN  = N_boom_thrust(11) / 1e6;

fprintf('  Boom Lower Chord Foot Pin Compression:  %.2f MN (Certified range: [10.0, 18.0] MN)\n', P_foot_MN);
fprintf('  Boom Midspan Shipper Shaft Compression:  %.2f MN\n', P_mid_MN);
fprintf('  Boom Point Sheave Axle Compression:     %.2f MN\n', P_top_MN);

assert(P_foot_MN >= 10.0 && P_foot_MN <= 18.0, ...
    sprintf('FAIL: Boom foot compression %.2f MN is outside certified 10.0-18.0 MN range [XS-3923-1, XS-4222]', P_foot_MN));

passed_tests = passed_tests + 1;
fprintf('  [PASS] Ultra-class boom axial thrust verified within 10.0-18.0 MN.\n\n');

%% -------------------------------------------------------------------------
%% TEST 9: Boom Midspan Machinery Sagging Moment Verification (M_sag ~ 1.655 MN*m)
%% -------------------------------------------------------------------------
fprintf('--- TEST 9: Boom Midspan Machinery Sagging Moment Verification ---\n');
% Static dead-weight moment induced by 46,040 kg crowd machinery:
% Transverse load = m_mach * g * cos(45 deg) = 46,040 * 9.80665 * cos(45 deg) = 319.34 kN
% For simply supported span: M_sag = W_perp * L_b1 * L_b2 / L_boom = 319.34 kN * (10.363 * 10.363 / 20.726) = 1.6548 MN*m
W_mach_perp = P.m_machinery * P.g * cos(P.theta_boom);
M_sag_expected = W_mach_perp * (P.L_b1 * P.L_b2 / P.L_boom);

[~, ~, S_grav_only, info_grav] = transfer_matrix_machine_c(q_test, zeros(5,1), P, true);
M_sag_calculated = info_grav.M_sag_machinery;

% Verify internal sectional bending moment S_grav(17, 6) at Station 17 (midspan shipper shaft):
P_nomach = P;
P_nomach.m_machinery = 0.0;
[~, ~, S_grav_nomach] = transfer_matrix_machine_c(q_test, zeros(5,1), P_nomach, true);
M_sag_sectional = S_grav_only(17, 6) - S_grav_nomach(17, 6);

fprintf('  Theoretical machinery sagging moment: %.4f MN*m\n', M_sag_expected / 1e6);
fprintf('  Sectional internal sagging moment:    %.4f MN*m\n', M_sag_sectional / 1e6);
fprintf('  Total boom midspan moment S_grav(17,6): %.4f MN*m (positive sagging)\n', S_grav_only(17, 6) / 1e6);

% 1. Total midspan bending moment must be positive sagging under downward self-weight
assert(S_grav_only(17, 6) > 0, 'FAIL: S_grav(17, 6) must reflect positive sagging moment under downward deadweight');

% 2. Machinery contribution to Station 17 sectional moment must match theoretical simply-supported moment
assert(abs(M_sag_sectional - M_sag_expected) < 1.0e3, 'FAIL: Internal sectional sagging moment from machinery mismatch');
assert(abs(M_sag_sectional - 1.6548e6) < 2.0e4, 'FAIL: Sectional sagging moment deviates from certified 1.655 MN*m');
assert(abs(M_sag_calculated - M_sag_expected) < 1.0e3, 'FAIL: Machinery sagging moment calculation mismatch');

passed_tests = passed_tests + 1;
fprintf('  [PASS] Boom midspan machinery sagging moment verified (1.655 MN*m).\n\n');

%% -------------------------------------------------------------------------
%% TEST 10: Twin-Box Handle Differential Bending & Moment Conservation
%% -------------------------------------------------------------------------
fprintf('--- TEST 10: Twin-Box Handle Differential Bending & Conservation ---\n');
% Asymmetric digging case with lateral force F_z and torque T_x:
q_asym = [deg2rad(-10.0); 8.00];
F_asym = [100e3; 500e3; 250e3; 1500e3; 400e3]; % F_z = 250 kN lateral tooth strike

[S_asym, ~, ~, info_asym] = transfer_matrix_machine_c(q_asym, F_asym, P, false);
[~, st_asym] = eval_stresses_nominal_c(q_asym, F_asym, P, false);

M_vert_handle = S_asym(1:11, 6);
M_left        = info_asym.M_left_handle;
M_right       = info_asym.M_right_handle;
delta_M       = info_asym.delta_M_handle;

% 1. Moment Conservation Check: M_left + M_right == M_vert
M_sum = M_left + M_right;
err_conservation = max(abs(M_sum - M_vert_handle));
rel_err_conservation = err_conservation / max(abs(M_vert_handle));
fprintf('  Max moment conservation discrepancy ||(M_L + M_R) - M_vert||: %.2e N*m (Rel error: %.2e, tol < 1e-12)\n', ...
    err_conservation, rel_err_conservation);
assert(rel_err_conservation < 1e-12, 'FAIL: Twin-leg differential bending does not conserve total vertical moment.');

% 2. Differential Moment Check: M_left - M_right == 2 * delta_M
diff_check = max(abs((M_left - M_right) - 2.0 * delta_M));
rel_diff_check = diff_check / max(abs(delta_M));
fprintf('  Max differential moment formula error: %.2e N*m (Rel error: %.2e, tol < 1e-12)\n', ...
    diff_check, rel_diff_check);
assert(rel_diff_check < 1e-12, 'FAIL: Differential moment formula mismatch.');

% 3. Coordinate checks: Delta M must be 0 at or upstream of saddle block, and match tip formula at dipper tip:
s_bail_asym = q_asym(2) + P.x_ref;
x_saddle_asym = P.x_bail_geom - s_bail_asym;
for i = 1:numel(info_asym.x_handle)
    if info_asym.x_handle(i) <= x_saddle_asym
        assert(abs(delta_M(i)) == 0.0, sprintf('FAIL: delta_M at station %d (x=%.2f <= x_saddle=%.2f) must be zero', ...
            i, info_asym.x_handle(i), x_saddle_asym));
    end
end
T_tip = S_asym(11, 4);
delta_M_tip_expected = (T_tip * (P.L_handle_total - x_saddle_asym)) / P.W_legs;
assert(abs(delta_M(11) - delta_M_tip_expected) < 1e-9, 'FAIL: delta_M at dipper tip does not match expected overhang formula');

% 4. Rear Torsion Box Warping Shear Check:
tau_box_max = max(abs(st_asym.tau_rear_box));
fprintf('  Peak rear torsion box warping shear: %.2f MPa\n', tau_box_max / 1e6);
assert(tau_box_max > 0.0, 'FAIL: Rear torsion box must experience non-zero shear under asymmetric loading.');

passed_tests = passed_tests + 1;
fprintf('  [PASS] Twin-box differential bending and moment conservation certified.\n\n');

%% -------------------------------------------------------------------------
%% Final Summary
%% -------------------------------------------------------------------------
fprintf('========================================================================\n');
fprintf('  VERIFICATION COMPLETE: %d / %d Tests Passed Successfully (100%%).\n', passed_tests, total_tests);
fprintf('  Machine C (P&H 4100XPC) Option 1A Implementation Fully Certified.\n');
fprintf('========================================================================\n');
