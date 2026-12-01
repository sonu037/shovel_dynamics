function P = params_option_1b_machine_b(gap_options)
%PARAMS_OPTION_1B_MACHINE_B Certified Parameter Set for Machine B (TZ WK-20) under Option 1B.
%
%   PURPOSE:
%     Provides modular parameters for the Taiyuan Heavy Industry (TZ) WK-20
%     Electric Mining Rope Shovel boom (20 m^3, deployed at NCL Amlohri)
%     under Option 1B Component Mode Synthesis.
%
%   STRICT ZERO-BORROWING ISOLATION:
%     Parameters in this file trace EXCLUSIVELY to certified OEM documents,
%     field nameplates, and GB standards. Zero numbers are borrowed from Machine A.
%
%   PROVENANCE CITATIONS:
%     - [V: OEM Spec] '3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications.docx'
%     - [V: Photo] Oct 2026 Field Visit Nameplates (YJ56B1, YJ80A1, S120)
%     - [V: Drawing] GA Drawing & Study Notebook Chapters 6 & 7
%     - [GB] Chinese National Standard GB/T 1591-2018 (Q345E)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 1, gap_options = struct(); end

    %% 1. Machine Identification & General Metadata [OEM Tech Specs, Table 1]
    P.machine_id              = 'Machine B (TZ WK-20)';
    P.model_name              = 'Taiyuan Heavy Industry (TZ) WK-20 Electric Mining Rope Shovel';
    P.mine_site               = 'Northern Coalfields Limited (NCL), Amlohri Opencast Project';
    P.dipper_capacity         = 20.0;             % [m^3] Struck dipper capacity (16-34 m^3 range) [OEM Table 1]
    P.payload_nom_kg          = 36000.0;          % [kg] Nominal rated payload (36 tonnes) [OEM Table 1]
    P.working_mass_kg         = 779000.0;         % [kg] Total operating weight (779 t) [OEM Table 1]

    %% 2. Environmental Constants
    P.g                       = 9.80665;          % [m/s^2] Standard gravitational acceleration

    %% 3. Boom Component Masses [OEM Table 1, Study Notebook Ch 6]
    P.m_boom_bare             = 49012.0;          % [kg] Bare welded boom weldment [Study Notebook Ch 6]
    P.m_machinery             = 32000.0;          % [kg] Boom-mounted crowd machinery at midspan
    P.m_shipper_shaft         = 4200.0;           % [kg] Forged shipper shaft
    P.m_shipper_gear          = 2100.0;           % [kg] Bull gear
    P.m_shipper_pinions       = 1400.0;           % [kg] Crowd pinions
    P.m_saddle_blocks         = 5400.0;           % [kg] Twin saddle blocks
    P.m_shipper_total         = P.m_shipper_shaft + P.m_shipper_gear + P.m_shipper_pinions + P.m_saddle_blocks;
    P.m_point_sheaves         = 3800.0;           % [kg] Boom top sheave pair (pitch diam 2.17 m)
    P.rated_suspended_load_kg = 56500.0 + 36000.0;% [kg] Dipper + rated payload (92,500 kg)

    %% 4. Kinematic Geometry & Spans [TZ Tech Specs, Option 1A Benchmark Table 4]
    P.L_boom                  = 20.500;           % [m] Baseline structural boom chord length [TZ Tech Specs]
    P.L_boom_chord            = 15.500;           % [m] Boom structural chord length
    P.L_boom_span             = 20.500;           % [m] Primary boom span for FEA models
    P.theta_boom_deg          = 45.0;             % [deg] Fixed boom inclination angle
    P.theta_boom              = deg2rad(P.theta_boom_deg);
    P.L_b1                    = 10.250;           % [m] Midspan station (Node 51 = 20.500 / 2) [TZ Tech Specs]
    P.L_b2                    = 10.250;           % [m] Upper span to top sheaves
    P.D_sheave                = 2.170;            % [m] Sheave pitch diameter [OEM Specs]
    P.R_sheave                = P.D_sheave / 2.0; % [m] 1.085 m pitch radius
    P.W_spread                = 3.600;            % [m] Foot stance spread [Study Notebook Ch 6]

    % Cross-Section Dimensions [Study Notebook Ch 6]:
    P.H_boom_mid              = 1.500;            % [m] Box girder midspan height
    P.H_boom_ends             = 1.500;            % [m] Box girder ends height
    P.H_b                     = 1.500;
    P.H_b_ends                = 1.500;
    P.B_boom_girder           = 0.750;            % [m] Box girder width
    P.B_b_girder              = 0.750;
    P.t_boom_plate            = 0.040;            % [m] 40 mm plate thickness
    P.t_boom                  = 0.040;
    P.t_wb                    = 0.030;            % [m] 30 mm web plate thickness

    % Suspension Bridge Reeving Geometry:
    P.theta_drum_deg          = 62.0;             % [deg] Hoist winch take-off angle
    P.theta_drum              = deg2rad(P.theta_drum_deg);
    P.theta_susp_deg          = 25.0;             % [deg] Gantry suspension bridge strand angle
    P.theta_susp              = deg2rad(P.theta_susp_deg);
    P.k_susp                  = 5.0e7;            % [N/m] Suspension bridge strand stiffness

    %% 5. Cross-Section Properties [Study Notebook Ch 6, Option 1A Benchmark Table 4]
    P.rho_steel               = 7850.0;           % [kg/m^3] Steel density
    P.A_boom_total            = 0.1250;           % [m^2] Certified baseline steel area
    P.Izz_boom_total          = 0.0380;           % [m^4] Certified baseline in-plane flexure
    P.Iyy_boom_total          = 0.0270;           % [m^4] Certified baseline lateral flexure
    P.J_boom_total            = 0.0220;           % [m^4] Certified baseline torsional constant
    P.Zzz_boom_total          = P.Izz_boom_total / (P.H_boom_mid / 2.0);
    P.Zyy_boom_total          = P.Iyy_boom_total / (P.W_spread / 2.0);
    P.Wt_boom_total           = 0.0880;           % [m^3]
    P.kappa_y_b               = 0.450;
    P.kappa_z_b               = 0.350;

    %% 6. Material Properties: GB/T 1591-2018 Q345E
    if isfield(gap_options, 'steel_grade') && strcmp(gap_options.steel_grade, 'Q690D')
        P.material_name       = 'Chinese National Standard GB/T 16270 Q690D';
        P.sigma_yield         = 690.0e6;          % [Pa] 690 MPa
        P.sigma_ultimate      = 770.0e6;          % [Pa] 770 MPa
    else
        P.material_name       = 'Chinese National Standard GB/T 1591-2018 Q345E';
        P.sigma_yield         = 345.0e6;          % [Pa] 345 MPa
        P.sigma_ultimate      = 510.0e6;          % [Pa] 510 MPa
    end
    P.E                       = 206.0e9;          % [Pa] 206 GPa
    P.nu                      = 0.30;
    P.G                       = 79.231e9;         % [Pa] 79.231 GPa

    %% 7. Actuator Dynamic Stall Limits [OEM Tech Specs, Table 4]
    P.F_hoist_max             = 1540.0e3;         % [N] 1,540 kN maximum hoist pull
    P.F_crowd_max             = 745.0e3;          % [N] 745 kN maximum crowd push
    P.Fs_telemetry            = 30.0;
    P.Ts_telemetry            = 1.0 / P.Fs_telemetry;

    %% 8. Hot-Spot Stress Concentration Factors [IIW 2016, Radaj 1996]
    P.Kt_trunnion             = 2.45;
    P.Kt_saddle               = 2.80;
    P.Kt_sheave               = 2.10;
end
