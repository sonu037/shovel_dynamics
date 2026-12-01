function [t_out, q_out, sigma_out, shock_metrics] = opt1b_ref_sim(cb_model, S_CB, shock_type, P, t_end, dt)
%OPT1B_REF_SIM Reference Oracle: Fast Newmark-Beta Elastodynamic Shock Simulator.
%   Simulates boom bounce elastodynamics under dipper trip and stall release shocks.
%   Uses reduced Craig-Bampton coordinates (30 DOFs) with modal damping.
%
%   INPUTS:
%     cb_model   - Craig-Bampton reduced model struct
%     S_CB       - Modal stress recovery matrix (600 x 30)
%     shock_type - 'stall_release' or 'dipper_trip'
%     P          - Machine parameters struct
%     t_end      - Total simulation time in seconds (default 1.0 s)
%     dt         - Time step in seconds (default 0.001 s = 1 ms, 1000 Hz)
%
%   OUTPUTS:
%     t_out         - Time vector (Nt x 1)
%     q_out         - Generalized displacement time history (Nt x 30)
%     sigma_out     - Full-field stress time history (Nt x 600)
%     shock_metrics - Peak stresses, notch concentrations, oscillation amplitudes
%
%   Reference: explorer_cb_theory / Project MT-189

    if nargin < 3 || isempty(shock_type); shock_type = 'stall_release'; end
    if nargin < 4 || isempty(P)
        if exist('params_machine_c_4100xpc', 'file')
            P = params_machine_c_4100xpc();
        else
            P = struct();
        end
    end
    if nargin < 5 || isempty(t_end); t_end = 0.50; end
    if nargin < 6 || isempty(dt); dt = 0.001; end % 1 ms step

    t_out = (0:dt:t_end)';
    Nt = length(t_out);
    n_red = cb_model.n_red;
    nb = cb_model.nb;
    k_modes = cb_model.k_modes;

    M_red = cb_model.M_red;
    K_red = cb_model.K_red;

    % Rayleigh + Modal Damping (2.5% critical structural steel damping)
    zeta = 0.025;
    C_red = zeros(n_red, n_red);
    omega_1 = cb_model.omega_n(1);
    omega_2 = cb_model.omega_n(min(4, k_modes));
    if omega_1 > 0 && omega_2 > omega_1
        alpha_R = (2.0 * omega_1 * omega_2 * zeta) / (omega_1 + omega_2);
        beta_R  = (2.0 * zeta) / (omega_1 + omega_2);
        C_red(1:nb, 1:nb) = alpha_R * M_red(1:nb, 1:nb) + beta_R * K_red(1:nb, 1:nb);
    end
    for r = 1:k_modes
        idx_r = nb + r;
        C_red(idx_r, idx_r) = 2.0 * zeta * cb_model.omega_n(r);
    end

    % Boundary force mapping: Node 101 tip DOFs correspond to DOFs 13:18 in boundary partition
    tip_dofs = 13:18;
    F_red_t = zeros(n_red, Nt);

    theta_b = deg2rad(45.0);
    if isfield(P, 'theta_boom')
        theta_b = P.theta_boom;
    elseif isfield(P, 'theta_boom_deg')
        theta_b = deg2rad(P.theta_boom_deg);
    end

    F_stall = 2600.0e3; if isfield(P, 'F_hoist_max'); F_stall = P.F_hoist_max; end
    F_nom   = 1850.0e3;
    if isfield(P, 'rated_suspended_load_kg') && isfield(P, 'g')
        F_nom = P.rated_suspended_load_kg * P.g;
    end

    if strcmp(shock_type, 'stall_release')
        tau_rel = 0.025; % 25 ms exponential snap-back
        t_break = 0.050; % Stall release occurs at 50 ms
        for n = 1:Nt
            t = t_out(n);
            if t < t_break
                F_h = F_stall;
            else
                F_h = F_nom + (F_stall - F_nom) * exp(-(t - t_break) / tau_rel);
            end
            % Apply hoist bail pull reaction at sheave tip
            F_red_t(tip_dofs(1), n) = -F_h * sin(theta_b); % Longitudinal thrust
            F_red_t(tip_dofs(2), n) = -F_h * cos(theta_b); % Transverse normal force
        end
    elseif strcmp(shock_type, 'dipper_trip')
        W_payload = 104326.0 * 9.80665; % 1.023 MN
        if isfield(P, 'payload_nom_kg') && isfield(P, 'g')
            W_payload = P.payload_nom_kg * P.g;
        end
        t_trip = 0.050;
        dt_dump = 0.150; % 150 ms dump duration
        for n = 1:Nt
            t = t_out(n);
            if t < t_trip
                F_p = W_payload;
            elseif t <= t_trip + dt_dump
                F_p = 0.5 * W_payload * (1.0 + cos(pi * (t - t_trip) / dt_dump));
            else
                F_p = 0.0;
            end
            F_red_t(tip_dofs(2), n) = -F_p * cos(theta_b);
        end
    end

    % Newmark-Beta Integration parameters (Average acceleration: unconditional stability)
    beta_nm  = 0.25;
    gamma_nm = 0.50;

    K_hat = K_red + (1.0 / (beta_nm * dt^2)) * M_red + (gamma_nm / (beta_nm * dt)) * C_red;
    K_hat = 0.5 * (K_hat + K_hat');
    [R_hat, p_chol] = chol(K_hat);
    if p_chol > 0
        % Regularize if ill-conditioned
        K_hat = K_hat + 1e-6 * norm(K_hat, 'fro') * eye(n_red);
        R_hat = chol(K_hat);
    end

    % Initial Static State under initial load
    q = K_red \ F_red_t(:, 1);
    q_dot = zeros(n_red, 1);
    q_ddot = M_red \ (F_red_t(:, 1) - C_red * q_dot - K_red * q);

    q_out = zeros(Nt, n_red);
    sigma_out = zeros(Nt, 600);
    q_out(1, :) = q';
    sigma_out(1, :) = (S_CB * q)';

    % Time Stepping Loop
    for n = 1:(Nt - 1)
        q_n   = q;
        qd_n  = q_dot;
        qdd_n = q_ddot;

        F_eff = F_red_t(:, n+1) + ...
                M_red * ((1.0 / (beta_nm * dt^2)) * q_n + (1.0 / (beta_nm * dt)) * qd_n + (0.5 / beta_nm - 1.0) * qdd_n) + ...
                C_red * ((gamma_nm / (beta_nm * dt)) * q_n + (gamma_nm / beta_nm - 1.0) * qd_n + dt * (0.5 * gamma_nm / beta_nm - 1.0) * qdd_n);

        q = R_hat \ (R_hat' \ F_eff);
        q_ddot = (1.0 / (beta_nm * dt^2)) * (q - q_n) - (1.0 / (beta_nm * dt)) * qd_n - (0.5 / beta_nm - 1.0) * qdd_n;
        q_dot  = qd_n + dt * ((1.0 - gamma_nm) * qdd_n + gamma_nm * q_ddot);

        q_out(n+1, :) = q';
        sigma_out(n+1, :) = (S_CB * q)';
    end

    % Compute dynamic metrics
    sigma_abs_max = max(abs(sigma_out), [], 2);
    shock_metrics.max_peak_stress_pa = max(sigma_abs_max);

    Kt_trun = 2.85; if isfield(P, 'Kt_trunnion'); Kt_trun = P.Kt_trunnion; end
    Kt_sad  = 2.50; if isfield(P, 'Kt_saddle');   Kt_sad  = P.Kt_saddle;   end
    Kt_shv  = 2.10; if isfield(P, 'Kt_sheave');   Kt_shv  = P.Kt_sheave;   end

    % Hot-spot notch stresses: Element 1 (foot), Element 50 (saddle), Element 100 (sheave)
    elem1_stresses  = abs(sigma_out(:, 1:6));
    elem50_stresses = abs(sigma_out(:, (49*6 + 1):(50*6)));
    elem100_stresses = abs(sigma_out(:, (99*6 + 1):(100*6)));

    shock_metrics.max_notch_foot_pa  = max(elem1_stresses(:)) * Kt_trun;
    shock_metrics.max_notch_mid_pa   = max(elem50_stresses(:)) * Kt_sad;
    shock_metrics.max_notch_tip_pa   = max(elem100_stresses(:)) * Kt_shv;

    % Boom bounce tip displacement oscillation
    tip_v = q_out(:, tip_dofs(2));
    shock_metrics.bounce_amplitude_m = max(tip_v) - min(tip_v);
    shock_metrics.peak_tip_v_m = min(tip_v); % Downward sag is negative
end
