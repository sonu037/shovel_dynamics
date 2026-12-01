function [cb, model, S_CB] = run_machine_c_reduction()
%RUN_MACHINE_C_REDUCTION Executes Craig-Bampton CMS Reduction for Machine C (P&H 4100XPC).
%
%   PURPOSE:
%     Executes Craig-Bampton substructuring for Machine C (P&H 4100XPC), reducing
%     the 606-DOF 100-element model to 42 generalized coordinates (18 boundary + 24 modal).
%     Verifies mass-orthogonality (< 1e-6) and stiffness block decoupling (< 1e-6),
%     constructs modal stress recovery matrix S_CB (600 x 42), verifies static
%     parity against Option 1A baselines, and saves the reduced matrices to disk.
%
%   OUTPUTS:
%     cb    : Craig-Bampton reduction struct
%     model : Full 100-element FEA model struct
%     S_CB  : Modal stress recovery matrix (600 x 42)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    this_dir = fileparts(mfilename('fullpath'));
    core_dir = fullfile(this_dir, '..', 'core');
    addpath(this_dir);
    addpath(core_dir);

    fprintf('=================================================================\n');
    fprintf('RUNNING OPTION 1B CRAIG-BAMPTON REDUCTION FOR MACHINE C (4100XPC)\n');
    fprintf('=================================================================\n');

    % 1. Build Model
    model = build_machine_c_model();

    % 2. Execute Craig-Bampton CMS Reduction (18 boundary + 24 normal = 42 DOFs)
    k_modes = 24;
    cb = craig_bampton_reduction(model, k_modes);

    % 3. Build Modal Stress Recovery Matrix
    S_CB = build_modal_stress_matrix(model, cb, model.params);

    % 4. Validate Acceptance Criteria
    fprintf('\n--- VERIFICATION METRICS ---\n');
    fprintf('Mass-Orthonormality Error:       %e  (Target: < 1e-6) -> %s\n', ...
            cb.ortho_error, pass_fail_str(cb.ortho_error < 1e-6));
    fprintf('Stiffness Decoupling Error:      %e  (Target: < 1e-6) -> %s\n', ...
            cb.decouple_error, pass_fail_str(cb.decouple_error < 1e-6));
    fprintf('Decoupling Relative Norm:        %e  (Target: < 1e-6) -> %s\n', ...
            cb.decouple_norm, pass_fail_str(cb.decouple_norm < 1e-6));

    assert(cb.ortho_error < 1e-6, 'V1 Failed: Mass-orthonormality violated.');
    assert(cb.decouple_error < 1e-6, 'V2 Failed: Stiffness block decoupling violated.');
    assert(cb.decouple_norm < 1e-6, 'V2b Failed: Stiffness decoupling norm violated.');

    % 5. Log Natural Frequencies
    fprintf('\nLowest 5 Fixed-Interface Normal Modes (Hz):\n');
    for r = 1:min(5, k_modes)
        fprintf('  Mode %2d:  %7.2f Hz  (%8.2f rad/s)\n', r, cb.freq_hz(r), cb.omega_n(r));
    end

    % 6. Static Deflection Parity Check (Rigid Link Option 1A Parity + Elastic Strand Physics)
    fprintf('\n--- STATIC DEFLECTION BENCHMARKS (RIGID LINK: OPTION 1A PARITY) ---\n');
    bc_rigid = struct('suspension_mode', 'rigid_link');
    res_dead = solve_static_cb(model, cb, 'dead_weight', bc_rigid);
    fprintf('Dead Weight Sag (Node 51):    %8.4f mm  (Rel Error: %.2e, Abs Error: %.2e m)\n', ...
            res_dead.midspan_sag_mm, res_dead.rel_error, res_dead.max_abs_error_m);

    res_dig = solve_static_cb(model, cb, 'digging', bc_rigid);
    fprintf('Continuous Digging Sag:       %8.4f mm  (Rel Error: %.2e, Abs Error: %.2e m)\n', ...
            res_dig.midspan_sag_mm, res_dig.rel_error, res_dig.max_abs_error_m);

    res_stall = solve_static_cb(model, cb, 'stall', bc_rigid);
    fprintf('Stall Condition Sag:          %8.4f mm  (Rel Error: %.2e, Abs Error: %.2e m)\n', ...
            res_stall.midspan_sag_mm, res_stall.rel_error, res_stall.max_abs_error_m);

    assert(res_dead.rel_error < 0.001, 'Static parity dead weight relative error > 0.1%');
    assert(res_dig.rel_error < 0.001, 'Static parity digging relative error > 0.1%');
    assert(res_stall.rel_error < 0.001, 'Static parity stall relative error > 0.1%');

    fprintf('\n--- STATIC DEFLECTION BENCHMARKS (ELASTIC STRAND: 6.13e7 N/m) ---\n');
    bc_elastic = struct('suspension_mode', 'elastic_strand');
    res_dead_el  = solve_static_cb(model, cb, 'dead_weight', bc_elastic);
    res_dig_el   = solve_static_cb(model, cb, 'digging', bc_elastic);
    res_stall_el = solve_static_cb(model, cb, 'stall', bc_elastic);
    fprintf('Dead Weight Sag (Elastic):    %8.4f mm  (Rel Error: %.2e)\n', ...
            res_dead_el.midspan_sag_mm, res_dead_el.rel_error);
    fprintf('Continuous Digging (Elastic): %8.4f mm  (Rel Error: %.2e)\n', ...
            res_dig_el.midspan_sag_mm, res_dig_el.rel_error);
    fprintf('Stall Condition (Elastic):    %8.4f mm  (Rel Error: %.2e)\n', ...
            res_stall_el.midspan_sag_mm, res_stall_el.rel_error);

    % 7. Save Reduced Model
    mat_path = fullfile(this_dir, 'cb_machine_c.mat');
    save(mat_path, 'cb', 'S_CB', 'model', '-v7.3');
    fprintf('\nReduced model successfully saved to: %s\n', mat_path);
    fprintf('=================================================================\n');
end

function s = pass_fail_str(cond)
    if cond, s = 'PASS'; else, s = 'FAIL'; end
end
