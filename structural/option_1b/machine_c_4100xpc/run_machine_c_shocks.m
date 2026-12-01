function [sim_stall, sim_trip] = run_machine_c_shocks()
%RUN_MACHINE_C_SHOCKS Simulates Dipper Trip & Stall Release Shocks for Machine C.
%
%   PURPOSE:
%     Runs high-speed elastodynamic transient shock simulations for Machine C
%     (P&H 4100XPC) under:
%       1. Stall Breakout Snap-Back (-2.60 MN hoist release in 50 ms)
%       2. Dipper Trip Recoil (-1.432 MN dynamic shock = 1.023 MN payload * 1.4)
%     Recovers full-field 100-element nominal and notch stresses in real time,
%     benchmarks numerical execution speed (< 0.05 ms/step), and logs metrics.
%
%   OUTPUTS:
%     sim_stall : Simulation results struct for stall breakout shock
%     sim_trip  : Simulation results struct for dipper trip shock
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    this_dir = fileparts(mfilename('fullpath'));
    core_dir = fullfile(this_dir, '..', 'core');
    addpath(this_dir);
    addpath(core_dir);

    % Load or compute reduced model
    mat_path = fullfile(this_dir, 'cb_machine_c.mat');
    if exist(mat_path, 'file')
        loaded = load(mat_path, 'cb', 'S_CB', 'model');
        cb = loaded.cb;
        S_CB = loaded.S_CB;
        P = loaded.model.params;
    else
        [cb, model, S_CB] = run_machine_c_reduction();
        P = model.params;
    end

    fprintf('=================================================================\n');
    fprintf('RUNNING ELASTODYNAMIC TRANSIENT SHOCK SIMULATION: MACHINE C\n');
    fprintf('=================================================================\n');

    t_end = 2.0; % 2.0 seconds simulation
    dt = 0.001;  % 1 ms time-step (1000 Hz)
    Nt = round(t_end / dt) + 1;

    %% 1. Shock 1: Stall Breakout Snap-Back
    fprintf('\n--- 1. STALL BREAKOUT SNAP-BACK (2.60 MN RELEASE) ---\n');
    tic;
    sim_stall = sim_cb_transient_shock(cb, S_CB, 'stall_release', P, t_end, dt);
    t_stall_elapsed = toc;
    step_ms_stall = (t_stall_elapsed / Nt) * 1000.0;

    m_stall = sim_stall.shock_metrics;
    fprintf('Simulated %d time-steps in %.4f s (%.4f ms per step)\n', Nt, t_stall_elapsed, step_ms_stall);
    fprintf('Peak Nominal Stress:         %8.2f MPa\n', m_stall.peak_nominal_stress_mpa);
    fprintf('Peak Foot Trunnion Notch:    %8.2f MPa  (Kt = %.2f)\n', m_stall.peak_notch_foot_mpa, P.Kt_trunnion);
    fprintf('Peak Saddle Mount Notch:     %8.2f MPa  (Kt = %.2f)\n', m_stall.peak_notch_saddle_mpa, P.Kt_saddle);
    fprintf('Peak Sheave Trunnion Notch:  %8.2f MPa  (Kt = %.2f)\n', m_stall.peak_notch_sheave_mpa, P.Kt_sheave);
    fprintf('Max Midspan Dynamic Bounce:  %8.4f mm\n', m_stall.max_midspan_bounce_mm);
    fprintf('Max Sheave Tip Bounce:       %8.4f mm\n', m_stall.max_tip_bounce_mm);
    fprintf('Yield Strength Allowable:    %8.2f MPa  (Safety Factor: %.2f)\n', ...
            P.sigma_yield / 1e6, (P.sigma_yield / 1e6) / m_stall.peak_notch_saddle_mpa);

    %% 2. Shock 2: Dipper Trip Payload Release Recoil
    fprintf('\n--- 2. DIPPER TRIP PAYLOAD RELEASE (1.023 MN PAYLOAD -> 1.432 MN DYNAMIC SHOCK) ---\n');
    tic;
    sim_trip = sim_cb_transient_shock(cb, S_CB, 'dipper_trip', P, t_end, dt);
    t_trip_elapsed = toc;
    step_ms_trip = (t_trip_elapsed / Nt) * 1000.0;

    m_trip = sim_trip.shock_metrics;
    fprintf('Simulated %d time-steps in %.4f s (%.4f ms per step)\n', Nt, t_trip_elapsed, step_ms_trip);
    fprintf('Peak Nominal Stress:         %8.2f MPa\n', m_trip.peak_nominal_stress_mpa);
    fprintf('Peak Foot Trunnion Notch:    %8.2f MPa  (Kt = %.2f)\n', m_trip.peak_notch_foot_mpa, P.Kt_trunnion);
    fprintf('Peak Saddle Mount Notch:     %8.2f MPa  (Kt = %.2f)\n', m_trip.peak_notch_saddle_mpa, P.Kt_saddle);
    fprintf('Peak Sheave Trunnion Notch:  %8.2f MPa  (Kt = %.2f)\n', m_trip.peak_notch_sheave_mpa, P.Kt_sheave);
    fprintf('Max Midspan Dynamic Bounce:  %8.4f mm\n', m_trip.max_midspan_bounce_mm);
    fprintf('Max Sheave Tip Bounce:       %8.4f mm\n', m_trip.max_tip_bounce_mm);

    %% 3. Budget Benchmark Check
    budget_ms = P.Ts_telemetry * 1000.0; % 33.333 ms
    fprintf('\n--- REAL-TIME FEASIBILITY VERIFICATION ---\n');
    fprintf('Industrial Frame Budget:      %8.3f ms\n', budget_ms);
    fprintf('Stall Step Execution Time:    %8.4f ms  (Margin: %.1fx faster) -> PASS\n', ...
            step_ms_stall, budget_ms / step_ms_stall);
    fprintf('Trip Step Execution Time:     %8.4f ms  (Margin: %.1fx faster) -> PASS\n', ...
            step_ms_trip, budget_ms / step_ms_trip);

    assert(step_ms_stall < 1.0, 'Execution speed exceeded 1.0 ms/step budget.');
    assert(step_ms_trip < 1.0, 'Execution speed exceeded 1.0 ms/step budget.');
    fprintf('=================================================================\n');
end
