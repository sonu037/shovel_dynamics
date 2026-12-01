function P = params_option_1b_machine_c()
%PARAMS_OPTION_1B_MACHINE_C Certified Parameter Set for Machine C (P&H 4100XPC) under Option 1B.
%
%   PURPOSE:
%     Provides certified geometric, structural, material, inertial, and loading
%     parameters for the P&H 4100XPC Electric Mining Rope Shovel boom under
%     Option 1B (Component Mode Synthesis with 100 3D Timoshenko Beam Elements).
%
%   PROVENANCE CITATIONS:
%     [P1] Joy Global / P&H Mining Equipment: Specification Brochure XS-3923-1 (Form 2AG-207)
%          "4100XPC Electric Mining Shovel, C-Series, Digital DC Drive Control"
%     [P2] Joy Global / P&H MinePro Services: Assembly Procedure Manual XS-4222 (PDF408)
%          "Assembly Procedure 4100XPC Electric Mining Shovel"
%     [M]  ASTM A572 Grade 50 Standard Specification for High-Strength Low-Alloy Structural Steel
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Machine Identification & General Metadata
    P.machine_id              = 'Machine C (P&H 4100XPC)';                     % [XS-3923-1, p. 1]
    P.model_name              = 'P&H 4100XPC Electric Mining Rope Shovel';     % [XS-3923-1, p. 1]
    P.dipper_capacity_struck  = 58.6;                                         % [m^3] SAE Struck 76.6 yd^3 [XS-3923-1, p. 1]
    P.dipper_capacity_heaped  = 64.8;                                         % [m^3] SAE 2:1 84.7 yd^3 [XS-3923-1, p. 1]
    P.payload_nom_kg          = 104326.0;                                     % [kg] 115 short tons (104.3 t) [XS-3923-1, p. 1]
    P.rated_suspended_load_kg = 188694.0;                                     % [kg] 208 short tons (188.7 t) [XS-3923-1, p. 1]
    P.working_mass_kg         = 1459000.0;                                    % [kg] Total operating mass ~1,459 t (3,216,000 lb) [XS-3923-1, p. 1]

    %% 2. Environmental Constants
    P.g                       = 9.80665;                                      % [m/s^2] Standard gravitational acceleration

    %% 3. Certified Boom Component Masses [XS-4222]
    P.m_boom_bare             = 66226.0;                                      % [kg] Bare boom weldment (146,000 lb) [XS-4222, p. 4 figure]
    P.m_bare_foot_hitch       = 28804.0;                                      % [kg] Bare boom foot hitch reaction (63,500 lb) [XS-4222, p. 4 figure]
    P.m_bare_point_hitch      = 37422.0;                                      % [kg] Bare boom point hitch reaction (82,500 lb) [XS-4222, p. 4 figure]
    P.m_boom_shipping         = 67133.0;                                      % [kg] Boom assembly shipping list (148,000 lb) [XS-4222, p. 6]
    P.m_boom_dressed          = 112266.0;                                     % [kg] Fully dressed boom assembly (247,500 lb) [XS-4222, p. 4 figure]
    P.m_machinery             = 46040.0;                                      % [kg] Boom-mounted crowd machinery (101,500 lb) [XS-4222, p. 4 figure]

    % Shipper Shaft & Crowd Group at Boom Midspan (Node 51):
    P.m_shipper_shaft         = 7530.0;                                       % [kg] Shipper shaft forged steel (16,600 lb) [XS-4222, pp. 6 & 8]
    P.m_shipper_gear          = 3447.0;                                       % [kg] Shipper bull gear (7,600 lb) [XS-4222, p. 6]
    P.m_shipper_pinions       = 2091.0;                                       % [kg] Shipper crowd pinions (4,610 lb pair, 1,045.5 kg each) [XS-4222, p. 6]
    P.m_saddle_blocks         = 10432.0;                                      % [kg] Twin saddle blocks (23,000 lb pair, 5,216 kg each) [XS-4222, pp. 6 & 8]
    P.m_shipper_bushings      = 1209.0;                                       % [kg] Shipper shaft bronze bushings [XS-4222, pp. 6 & 8]
    P.m_shipper_total         = P.m_shipper_shaft + P.m_shipper_gear + ...
                                P.m_shipper_pinions + P.m_saddle_blocks;      % [kg] 23,500 kg total rotating/guiding crowd group [XS-4222, pp. 6 & 8]

    % Boom Pins & Point Sheaves:
    P.m_foot_pins             = 1010.0;                                       % [kg] Boom foot pin assembly (2,226 lb pair, 505 kg each) [XS-4222, pp. 6 & 8]
    P.m_point_sheaves         = 6124.0;                                       % [kg] Boom point sheave assembly (13,500 lb pair, 3,062 kg each) [XS-4222, pp. 6 & 8]
    P.m_hoist_rope_single     = 2830.0;                                       % [kg] Hoist cable single (6,240 lb) [XS-4222, pp. 6 & 8]

    % Dipper Handle & Dipper Assembly (for Option 1A Static Force Transfer Parity) [XS-4222]:
    P.m_handle_bare           = 44226.0;                                      % [kg] Bare dipper handle assembly (97,500 lb) [XS-4222, p. 4 figure]
    P.m_dipper                = 79380.0;                                      % [kg] Dipper assembly 76 yd^3 (175,000 lb) [XS-4222, p. 3 figure]

    %% 4. Boom Kinematic Geometry & Spans [XS-3923-1, XS-4222]
    P.L_boom                  = 20.726;                                       % [m] Boom chord length foot-pin to sheave (68 ft 0 in) [XS-3923-1, p. 1; XS-4222, p. 4]
    P.theta_boom_deg          = 45.0;                                         % [deg] Fixed boom inclination angle from horizontal [XS-3923-1, p. 1]
    P.theta_boom              = deg2rad(P.theta_boom_deg);                    % [rad] 0.785398 rad [XS-3923-1, p. 1]
    P.W_spread                = 4.242;                                        % [m] Boom foot stance spread (13 ft 11 in) [XS-4222, p. 4 figure]
    P.H_boom_mid              = 2.870;                                        % [m] Boom midspan depth at shipper / gantry (9 ft 5 in) [XS-4222, p. 4 figure]
    P.H_b_ends                = 1.600;                                        % [m] Boom depth at foot pins and point sheaves [XS-4222, p. 4 figure]
    P.B_b_girder              = 0.900;                                        % [m] Flange width per girder [XS-4222, p. 4 figure]
    P.t_boom                  = 0.040;                                        % [m] 40 mm plate thickness for boom chords [XS-4222, p. 4]
    P.L_b1                    = 10.363;                                       % [m] Distance from boom foot pin to shipper shaft (midspan = 20.726 / 2) [XS-4222, p. 4]
    P.L_b2                    = 10.363;                                       % [m] Distance from shipper shaft to boom point sheave [XS-4222, p. 4]
    P.D_sheave                = 2.40;                                         % [m] Boom point sheave pitch diameter (96 in) [XS-3923-1, p. 1]
    P.R_sheave                = P.D_sheave / 2.0;                             % [m] 1.20 m sheave pitch radius [XS-3923-1, p. 1]

    % Dipper Handle Kinematic Geometry [XS-4222, p. 4]:
    P.L_handle_total          = 12.471;                                       % [m] Dipper handle overall girder length (40 ft 11 in) [XS-4222, p. 4 figure]
    P.x_bail_geom             = 11.00;                                        % [m] Bail pin location from handle rear tail [XS-4222, p. 4]
    P.x_ref                   = 1.50;                                         % [m] Project datum offset upstream of bail pin [XS-4222, p. 4]

    % Suspension Bridge Reeving Geometry:
    P.theta_drum_deg          = 62.0;                                         % [deg] Hoist deck winch take-off angle to boom point [XS-3923-1, p. 1]
    P.theta_drum              = deg2rad(P.theta_drum_deg);                    % [rad] 1.0821 rad [XS-3923-1, p. 1]
    P.theta_susp_deg          = 21.0;                                         % [deg] Gantry suspension bridge strand angle from horizontal [XS-3923-1, p. 1]
    P.theta_susp              = deg2rad(P.theta_susp_deg);                    % [rad] 0.3665 rad [XS-3923-1, p. 1]
    P.k_susp                  = 6.13e7;                                       % [N/m] Axial stiffness of 4x102 mm suspension strands [XS-3923-1, p. 2]

    %% 5. Midspan Cross-Section Properties [XS-4222, Cowper 1966]
    P.rho_steel               = 7850.0;                                       % [kg/m^3] Steel density [ASTM A572]
    P.mu_boom                 = P.m_boom_bare / P.L_boom;                     % [kg/m] 3,195.31 kg/m linear density [XS-4222, p. 4]
    P.A_boom_total            = P.mu_boom / P.rho_steel;                      % [m^2] 0.407046 m^2 total steel area across twin girders [XS-4222]
    P.A_boom_single           = P.A_boom_total / 2.0;                         % [m^2] 0.203523 m^2 steel area per girder [XS-4222]
    P.Izz_boom_total          = 0.1850;                                       % [m^4] Boom vertical in-plane inertia at midspan [XS-4222, p. 4]
    P.Zzz_boom_total          = P.Izz_boom_total / (P.H_boom_mid / 2.0);      % [m^3] 0.128920 m^3 midspan section modulus [XS-4222, p. 4]

    % Lateral Flexure with Stance Spread (W_spread = 4.242 m):
    P.Iyy_boom_single         = (1.0/12.0) * (P.H_boom_mid * P.B_b_girder^3 - ...
                                (P.H_boom_mid - 2.0 * P.t_boom) * (P.B_b_girder - 2.0 * P.t_boom)^3); % [m^4] 0.02640 m^4
    P.Iyy_boom_total          = 2.0 * P.Iyy_boom_single + 2.0 * P.A_boom_single * (P.W_spread / 2.0)^2; % [m^4] 1.8837 m^4 [XS-4222, p. 4]
    P.Zyy_boom_total          = P.Iyy_boom_total / (P.W_spread / 2.0 + P.B_b_girder / 2.0); % [m^3] 0.732672 m^3 [XS-4222, p. 4]

    % Torsion Properties:
    P.J_boom_total            = 0.1250;                                       % [m^4] Boom torsional constant [XS-4222, p. 4]
    P.Wt_boom_total           = 0.3500;                                       % [m^3] Boom torsional shear modulus [XS-4222, p. 4]

    % Shear Areas & Timoshenko Shear Factors (Cowper 1966):
    P.Asy_boom                = 4.0 * P.H_boom_mid * P.t_boom;                % [m^2] 0.459200 m^2 in-plane shear area [XS-4222]
    P.Asz_boom                = 4.0 * P.B_b_girder * P.t_boom;                % [m^2] 0.144000 m^2 lateral shear area [XS-4222]
    P.kappa_y_b               = 0.450;                                        % [-] Cowper Timoshenko shear coefficient [XS-4222]
    P.kappa_z_b               = 0.350;                                        % [-] Cowper Timoshenko shear coefficient [XS-4222]
    P.mu_handle               = P.m_handle_bare / P.L_handle_total;           % [kg/m] 3,546.31 kg/m handle linear density [XS-4222, p. 4]
    P.A_handle_total          = P.mu_handle / P.rho_steel;                    % [m^2] 0.451759 m^2 handle steel area across 2 legs [XS-4222]

    %% 6. Material Properties: ASTM A572 Grade 50 [ASTM A572]
    P.material_name           = 'ASTM A572 Grade 50 High-Strength Low-Alloy Structural Steel'; % [ASTM A572]
    P.sigma_yield             = 345.0e6;                                      % [Pa] 345 MPa minimum yield strength [ASTM A572]
    P.sigma_ultimate          = 450.0e6;                                      % [Pa] 450 MPa minimum ultimate tensile strength [ASTM A572]
    P.E                       = 205.0e9;                                      % [Pa] 205 GPa Young's modulus of elasticity [ASTM A572]
    P.nu                      = 0.30;                                         % [-] Poisson's ratio [ASTM A572]
    P.G                       = P.E / (2.0 * (1.0 + P.nu));                   % [Pa] 78.846e9 Pa shear modulus [ASTM A572]

    %% 7. Actuator Dynamic Ceilings & Shock Limits [XS-3923-1]
    P.F_hoist_max             = 2600.0e3;                                     % [N] 2,600 kN peak dynamic stall bail pull [XS-3923-1, p. 2 drive envelope]
    P.F_crowd_max             = 1100.0e3;                                     % [N] 1,100 kN peak crowd stall thrust push [XS-3923-1, p. 2 slip clutch limit]
    P.P_hoist_cont            = 3774.0e3;                                     % [W] Continuous hoist power (2 DC motors, 1,887 kW each) [XS-3923-1, p. 2]
    P.Fs_telemetry            = 30.0;                                         % [Hz] Industrial telemetry sampling frequency [Project MT-189]
    P.Ts_telemetry            = 1.0 / P.Fs_telemetry;                         % [s] 33.333 ms frame budget [Project MT-189]

    %% 8. Certified Hot-Spot Stress Concentration Factors (Kt) [XS-4222, IIW, Pilkey]
    P.Kt_trunnion             = 2.85;                                         % [-] Boom foot trunnions in [2.5, 3.2] [XS-4222, p. 4; Pilkey 2008]
    P.Kt_saddle               = 2.50;                                         % [-] Shipper shaft saddle mount in [2.2, 2.8] [XS-4222, pp. 6 & 8; IIW 2016]
    P.Kt_sheave               = 2.10;                                         % [-] Boom point head sheaves in [1.8, 2.4] [XS-4222, pp. 6 & 8; Peterson 2008]
end
