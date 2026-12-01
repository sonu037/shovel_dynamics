function P = params_option_1b_machine_a()
%PARAMS_OPTION_1B_MACHINE_A Certified Parameter Set for Machine A (P&H 2100BL) under Option 1B.
%
%   PURPOSE:
%     Provides modular parameters for the P&H 2100BL Electric Mining Rope Shovel
%     boom (11.5 m^3 benchmark) under Option 1B Component Mode Synthesis.
%
%   PROVENANCE CITATIONS:
%     - Multibody & Inertial: Rasuli et al. (IEEE T-ASE 2014), Table II.
%     - Kinematics & Boom: Rasuli PhD Thesis (UBC 2012), Sections 3.1-3.2.
%     - Structural Cross-Section: Frimpong et al. (2004, 2006).
%     - Material Specifications: ASTM A572 Grade 50.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Machine Identification & General Metadata
    P.machine_id              = 'Machine A (P&H 2100BL)';
    P.model_name              = 'P&H 2100BL Electric Mining Rope Shovel (Benchmark)';
    P.dipper_capacity         = 11.5;             % [m^3] Struck dipper capacity [Rasuli 2014]
    P.payload_nom_kg          = 20000.0;          % [kg] Nominal payload (20 tonnes) [Rasuli 2014]
    P.working_mass_kg         = 350000.0;         % [kg] Total operating mass (~350 t) [Rasuli 2014]

    %% 2. Environmental Constants
    P.g                       = 9.80665;          % [m/s^2] Standard gravitational acceleration

    %% 3. Boom Masses
    P.m_boom_bare             = 32000.0;          % [kg] Bare boom weldment [Frimpong 2006]
    P.m_machinery             = 16000.0;          % [kg] Boom-mounted crowd machinery at midspan
    P.m_shipper_shaft         = 2400.0;           % [kg]
    P.m_shipper_gear          = 1200.0;           % [kg]
    P.m_shipper_pinions       = 800.0;            % [kg]
    P.m_saddle_blocks         = 3200.0;           % [kg]
    P.m_shipper_total         = P.m_shipper_shaft + P.m_shipper_gear + P.m_shipper_pinions + P.m_saddle_blocks;
    P.m_point_sheaves         = 2500.0;           % [kg] Boom point sheave pair
    P.rated_suspended_load_kg = 36000.0;          % [kg] Dipper + rated payload

    %% 4. Kinematic Geometry & Spans [Rasuli 2012]
    P.L_boom                  = 18.300;           % [m] Boom chord length foot to sheave
    P.theta_boom_deg          = 45.0;             % [deg] Boom inclination angle
    P.theta_boom              = deg2rad(P.theta_boom_deg);
    P.L_b1                    = 9.150;            % [m] Distance to shipper shaft (midspan = 18.30 / 2)
    P.L_b2                    = 9.150;            % [m] Distance to point sheaves
    P.D_sheave                = 1.830;            % [m] Sheave pitch diameter
    P.R_sheave                = P.D_sheave / 2.0; % [m] 0.915 m radius
    P.W_spread                = 3.200;            % [m] Boom foot stance spread
    P.H_boom_mid              = 1.200;            % [m] Boom girder height
    P.H_boom_ends             = 1.200;
    P.H_b                     = 1.200;
    P.H_b_ends                = 1.200;
    P.B_boom_girder           = 0.700;            % [m] Width per girder
    P.B_b_girder              = 0.700;
    P.t_boom_plate            = 0.035;            % [m] 35 mm plate thickness
    P.t_boom                  = 0.035;

    % Suspension Bridge Reeving:
    P.theta_susp_deg          = 21.0;             % [deg] Cable angle
    P.theta_susp              = deg2rad(P.theta_susp_deg);
    P.k_susp                  = 4.0e7;            % [N/m] Suspension bridge strand stiffness

    %% 5. Cross-Section Properties [Option 1A Benchmark Table 3]
    P.rho_steel               = 7850.0;           % [kg/m^3]
    P.A_boom_total            = 0.0920;           % [m^2] Benchmark area
    P.Izz_boom_total          = 0.0210;           % [m^4] Benchmark in-plane flexure
    P.Iyy_boom_total          = 0.0150;           % [m^4] Benchmark lateral flexure
    P.J_boom_total            = 0.0120;           % [m^4] Benchmark torsional constant
    P.Zzz_boom_total          = P.Izz_boom_total / (P.H_boom_mid / 2.0);
    P.Zyy_boom_total          = P.Iyy_boom_total / (P.W_spread / 2.0);
    P.Wt_boom_total           = 0.0500;           % [m^3]
    P.kappa_y_b               = 0.450;
    P.kappa_z_b               = 0.350;

    %% 6. Material Properties: ASTM A572 Grade 50
    P.material_name           = 'ASTM A572 Grade 50';
    P.sigma_yield             = 345.0e6;          % [Pa] 345 MPa
    P.sigma_ultimate          = 450.0e6;          % [Pa] 450 MPa
    P.E                       = 205.0e9;          % [Pa] 205 GPa
    P.nu                      = 0.30;
    P.G                       = 78.846e9;         % [Pa] 78.846 GPa

    %% 7. Actuator Dynamic Stall Limits [Rasuli 2014]
    P.F_hoist_max             = 1200.0e3;         % [N] 1,200 kN peak stall bail pull
    P.F_crowd_max             = 450.0e3;          % [N] 450 kN peak crowd thrust
    P.Fs_telemetry            = 30.0;
    P.Ts_telemetry            = 1.0 / P.Fs_telemetry;

    %% 8. Hot-Spot Stress Concentration Factors
    P.Kt_trunnion             = 2.45;
    P.Kt_saddle               = 2.50;
    P.Kt_sheave               = 2.10;
end
