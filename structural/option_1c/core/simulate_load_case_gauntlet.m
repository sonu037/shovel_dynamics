function gauntlet_res = simulate_load_case_gauntlet(tensor_data, P)
%SIMULATE_LOAD_CASE_GAUNTLET Runs standardized load cases ST-01 through ST-04
% across the 3D Continuum Transfer Tensor and Cyclic Notch Plasticity Engine.
%
%   LOAD CASES EVALUATED:
%     ST-01: Nominal Continuous Digging (Symmetric bank cut, Fy = 1000 kN, Th = 1646 kN)
%     ST-02: Peak Drive Stall Rock Collision (Fy = 2400 kN, Th = 2400 kN, Fc = 950 kN)
%     ST-03: Asymmetric Corner-Tooth Bite (Fy = 800 kN, Fz = 280 kN -> Vlasov warping)
%     ST-04: High-Speed Loaded Swing Acceleration (104.3 t payload, w1 = 0.35 rad/s)
%
%   OUTPUTS:
%     gauntlet_res - Struct with sub-results for .st01, .st02, .st03, .st04
%                    and an executive summary table.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 2 || isempty(P)
        P = params_option_1c_machine_c();
    end

    % Material properties for plasticity
    if isfield(P, 'E')
        mat_params.E = P.E;
    elseif isfield(P, 'E_steel')
        mat_params.E = P.E_steel;
    else
        mat_params.E = 205.0e9;
    end
    mat_params.sigma_y = 345.0e6; % ASTM A572 Gr 50 / Q345
    mat_params.H_prime = 780.0e6;
    mat_params.n_prime = 0.150;

    Kt_factors.Kt_trunnion = 2.85; % FAT 71
    Kt_factors.Kt_saddle   = 2.50; % FAT 80
    Kt_factors.Kt_nom      = 1.00;

    %% CASE ST-01: Nominal Symmetric Digging
    % F_dyn = [T_h; F_c; F_x_cut; F_y_cut; F_z_cut; m_pay*g; th1_dd; th3_dd; d4_dd; F_cent]
    F_st01 = [1646.0e3;  ... % T_h [N]
               480.0e3;  ... % F_c [N]
               150.0e3;  ... % F_x_cut [N]
              1000.0e3;  ... % F_y_cut [N]
                 0.0;    ... % F_z_cut [N]
               P.payload_nom_kg * P.g; ... % Payload gravity [N]
                 0.0; 0.0; 0.0; 0.0];      % Inertia terms ~ 0
    res_st01 = eval_dynamic_transfer_stress(tensor_data, F_st01, Kt_factors);
    plast_st01 = solve_neuber_notch_plasticity(res_st01.sigma_hotspot, mat_params);

    %% CASE ST-02: Peak Drive Stall Rock Collision
    F_st02 = [2400.0e3;  ... % T_h stall limit [N]
               950.0e3;  ... % F_c crowd stall [N]
               400.0e3;  ... % F_x_cut [N]
              2400.0e3;  ... % F_y_cut [N]
                 0.0;    ... % F_z_cut [N]
               P.payload_nom_kg * P.g; ... % Payload gravity [N]
                 0.0; 0.0; 0.0; 0.0];
    res_st02 = eval_dynamic_transfer_stress(tensor_data, F_st02, Kt_factors);
    plast_st02 = solve_neuber_notch_plasticity(res_st02.sigma_hotspot, mat_params);

    %% CASE ST-03: Asymmetric Corner-Tooth Bite (Vlasov Warping Active)
    F_st03 = [1200.0e3;  ... % T_h [N]
               400.0e3;  ... % F_c [N]
               100.0e3;  ... % F_x_cut [N]
               800.0e3;  ... % F_y_cut [N]
               280.0e3;  ... % F_z_cut [N] (35% lateral asymmetric bite!)
               P.payload_nom_kg * P.g; ...
                 0.0; 0.0; 0.0; 0.0];
    res_st03 = eval_dynamic_transfer_stress(tensor_data, F_st03, Kt_factors);
    plast_st03 = solve_neuber_notch_plasticity(res_st03.sigma_hotspot, mat_params);

    %% CASE ST-04: High-Speed Loaded Swing Acceleration
    % Slew parameters: w1 = 0.35 rad/s, w1_dot = 0.14 rad/s^2, R_swing ~ 18.5 m
    m_payload = P.payload_nom_kg;
    R_swing = 18.50;
    F_cent = m_payload * R_swing * (0.35^2);  % ~ 236 kN radial thrust
    F_tang = m_payload * R_swing * 0.14;      % ~ 270 kN lateral inertia force

    F_st04 = [1046.0e3;  ... % T_h holding payload [N]
               200.0e3;  ... % F_c holding [N]
                 0.0; 0.0; 0.0; ...
               m_payload * P.g; ...
               F_tang;   ... % Slew lateral inertia channel 7 [N]
                 0.0; 0.0; ...
               F_cent];      % Centrifugal radial thrust channel 10 [N]
    res_st04 = eval_dynamic_transfer_stress(tensor_data, F_st04, Kt_factors);
    plast_st04 = solve_neuber_notch_plasticity(res_st04.sigma_hotspot, mat_params);

    %% Package Comprehensive Results
    gauntlet_res.st01 = res_st01;
    gauntlet_res.st01.plastic = plast_st01;

    gauntlet_res.st02 = res_st02;
    gauntlet_res.st02.plastic = plast_st02;

    gauntlet_res.st03 = res_st03;
    gauntlet_res.st03.plastic = plast_st03;

    gauntlet_res.st04 = res_st04;
    gauntlet_res.st04.plastic = plast_st04;

    % Summary metrics
    gauntlet_res.summary.peak_vM_nom = [res_st01.peak_vM, res_st02.peak_vM, res_st03.peak_vM, res_st04.peak_vM] * 1e-6; % [MPa]
    gauntlet_res.summary.peak_hotspot = [res_st01.peak_hotspot, res_st02.peak_hotspot, res_st03.peak_hotspot, res_st04.peak_hotspot] * 1e-6; % [MPa]
    gauntlet_res.summary.peak_plastic_stress = [max(abs(plast_st01.sigma_local(:))), max(abs(plast_st02.sigma_local(:))), ...
                                                max(abs(plast_st03.sigma_local(:))), max(abs(plast_st04.sigma_local(:)))] * 1e-6; % [MPa]
    gauntlet_res.summary.peak_plastic_strain_pct = [max(plast_st01.delta_eps_p(:)), max(plast_st02.delta_eps_p(:)), ...
                                                    max(plast_st03.delta_eps_p(:)), max(plast_st04.delta_eps_p(:))] * 100.0; % [%]
end
