function results = run_machine_c_option_1c()
%RUN_MACHINE_C_OPTION_1C Executes Option 1C Dynamic Stress Transfer Tensor
% and Cyclic Notch Plasticity Analysis for Machine C (P&H 4100XPC).
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    fprintf('=================================================================\n');
    fprintf('RUNNING OPTION 1C DYNAMIC STRESS TRANSFER TENSOR (4100XPC)\n');
    fprintf('=================================================================\n');

    % 1. Build Model & Transfer Tensor
    [tensor_data, P] = build_machine_c_transfer_tensor(100);
    fprintf('Machine C (P&H 4100XPC) 3D Transfer Tensor Built:\n');
    fprintf('  - Stations: %d, Quad Fibers: 4, Dynamic Channels: 10\n', tensor_data.N_stations);
    fprintf('  - Chord length: %.3f m, Flange width: %.3f m\n', P.L_boom, P.B_b_girder);
    fprintf('  - Vlasov Warping Constant I_omega: min = %.2e, max = %.2e m^6\n', ...
            min(tensor_data.props.I_omega), max(tensor_data.props.I_omega));

    % 2. Run Standardized Gauntlet (ST-01 to ST-04)
    fprintf('\n--- SIMULATING STANDARDIZED LOAD SPECTRUM (ST-01 to ST-04) ---\n');
    gauntlet = simulate_load_case_gauntlet(tensor_data, P);

    fprintf('ST-01 (Nominal Cut): Peak vM = %6.2f MPa | Hot-spot = %6.2f MPa | Plastic Strain = %.4f%%\n', ...
            gauntlet.st01.peak_vM * 1e-6, gauntlet.st01.peak_hotspot * 1e-6, max(gauntlet.st01.plastic.delta_eps_p(:)) * 100);
    fprintf('ST-02 (Stall Shock): Peak vM = %6.2f MPa | Hot-spot = %6.2f MPa | Plastic Stress = %6.2f MPa | Plastic Strain = %.4f%%\n', ...
            gauntlet.st02.peak_vM * 1e-6, gauntlet.st02.peak_hotspot * 1e-6, max(abs(gauntlet.st02.plastic.sigma_local(:))) * 1e-6, ...
            max(gauntlet.st02.plastic.delta_eps_p(:)) * 100);
    fprintf('ST-03 (Asymmetric):  Peak vM = %6.2f MPa | Hot-spot = %6.2f MPa | Warping Shear = %6.2f MPa\n', ...
            gauntlet.st03.peak_vM * 1e-6, gauntlet.st03.peak_hotspot * 1e-6, max(abs(gauntlet.st03.tau_xz(:))) * 1e-6);
    fprintf('ST-04 (Loaded Swing): Peak vM = %6.2f MPa | Hot-spot = %6.2f MPa | Lateral Bending = %6.2f MPa\n', ...
            gauntlet.st04.peak_vM * 1e-6, gauntlet.st04.peak_hotspot * 1e-6, max(abs(gauntlet.st04.sigma_xx(:))) * 1e-6);

    % 3. Real-Time Timing Benchmark (Fast-Path Flat Evaluator)
    N_benchmark = 5000;
    F_test = [1646.0e3; 480.0e3; 150.0e3; 1000.0e3; 0; P.payload_nom_kg * P.g; 0; 0; 0; 0];
    t_start = tic;
    for k = 1:N_benchmark
        [s_vM_bench, p_hot_bench] = eval_dynamic_transfer_stress_fast(tensor_data, F_test);
    end
    t_elapsed = toc(t_start);
    time_per_eval_ms = (t_elapsed / N_benchmark) * 1000.0;
    fprintf('\n--- REAL-TIME EXECUTION TIMING BENCHMARK ---\n');
    fprintf('Evaluated %d steps in %.4f s -> %.4f microseconds per step (%.6f ms)\n', ...
            N_benchmark, t_elapsed, time_per_eval_ms * 1000.0, time_per_eval_ms);
    fprintf('Target: < 0.005 ms (< 5.0 microseconds) -> %s\n', ...
            pass_fail_str(time_per_eval_ms < 0.005));

    results.tensor_data = tensor_data;
    results.gauntlet    = gauntlet;
    results.timing_ms   = time_per_eval_ms;

    fprintf('=================================================================\n');
end

function s = pass_fail_str(cond)
    if cond, s = 'PASS'; else, s = 'FAIL'; end
end
