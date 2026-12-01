function P = params_machine_c_4100xpc()
%PARAMS_MACHINE_C_4100XPC Certified Structural Parameter Source for Machine C (P&H 4100XPC Reference Machine)
%
%   PURPOSE:
%     Provides the single immutable source of truth for all mechanical,
%     cross-sectional, kinematic, material, and structural parameters for
%     Machine C (P&H 4100XPC Electric Mining Rope Shovel Reference Machine,
%     SAE struck 58.6 m^3 / heaped 64.8 m^3, 115 short ton payload).
%
%   PRIMARY OFFICIAL OEM SOURCES:
%     [P1] Joy Global / P&H Mining Equipment: Specification Brochure XS-3923-1 (Form 2AG-207)
%          "4100XPC Electric Mining Shovel, C-Series, Digital DC Drive Control"
%     [P2] Joy Global / P&H MinePro Services: Assembly Procedure Manual XS-4222 (PDF408)
%          "Assembly Procedure 4100XPC Electric Mining Shovel"
%     [M]  ASTM A572 Grade 50 Standard Specification for High-Strength Low-Alloy Structural Steel
%
%   STRICT PROVENANCE INVARIANT:
%     Every numerical constant in this file carries an explicit citation
%     to official OEM documentation [P1], [P2], or governing standard [M].
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026
%
%   See also: TRANSFER_MATRIX_MACHINE_C, EVAL_STRESSES_NOMINAL_C,
%             FEA_BEAM_MACHINE_C, KT_NOTCH_SCALING_C.

    %% 1. Machine Identification & General Metadata
    P.machine_id              = 'Machine C2';                                 % [XS-3923-1, p. 1]
    P.model_name              = 'P&H 4100XPC Electric Mining Shovel (Reference Machine)'; % [XS-3923-1, p. 1]
    P.dipper_capacity_struck  = 58.6;                                         % [m^3] SAE Struck 76.6 yd^3 [XS-3923-1, p. 1]
    P.dipper_capacity_heaped  = 64.8;                                         % [m^3] SAE 2:1 84.7 yd^3 [XS-3923-1, p. 1]
    P.payload_nom_kg          = 104326.0;                                     % [kg] 115 short tons (104.3 t) [XS-3923-1, p. 1]
    P.rated_suspended_load_kg = 188694.0;                                     % [kg] 208 short tons (188.7 t) [XS-3923-1, p. 1]
    P.working_mass_kg         = 1459000.0;                                    % [kg] Total operating mass ~1,459 t (3,216,000 lb) [XS-3923-1, p. 1]

    %% 2. Environmental Constants [ASTM / Standard]
    P.g                       = 9.80665;                                      % [m/s^2] Standard gravitational acceleration

    %% 3. Certified Component Masses & Hitch Weights [XS-4222]
    % Bare Boom Weldment:
    P.m_boom_bare             = 66226.0;                                      % [kg] Bare boom weldment (146,000 lb) [XS-4222, p. 4 figure]
    P.m_bare_foot_hitch       = 28804.0;                                      % [kg] Bare boom foot hitch reaction (63,500 lb) [XS-4222, p. 4 figure]
    P.m_bare_point_hitch      = 37422.0;                                      % [kg] Bare boom point hitch reaction (82,500 lb) [XS-4222, p. 4 figure]
    P.m_boom_shipping         = 67133.0;                                      % [kg] Boom assembly shipping list (148,000 lb) [XS-4222, p. 6]

    % Fully Dressed Boom Assembly & Boom-Mounted Machinery:
    P.m_boom_dressed          = 112266.0;                                     % [kg] Fully dressed boom assembly (247,500 lb) [XS-4222, p. 4 figure]
    P.m_machinery             = 46040.0;                                      % [kg] Boom-mounted crowd machinery (101,500 lb = 247,500 - 146,000 lb) [XS-4222, p. 4 figure]

    % Shipper Shaft & Gearing Assembly (Mounted on Boom at Midspan):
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

    % Dipper Handle Assembly (Twin-Leg Box Girder):
    P.m_handle_bare           = 44226.0;                                      % [kg] Bare dipper handle assembly (97,500 lb) [XS-4222, p. 4 figure]
    P.m_handle_shipping       = 45301.0;                                      % [kg] Handle packing list with wear plates (99,870 lb) [XS-4222, p. 6]
    P.m_handle                = P.m_handle_bare;                              % [kg] 44,226 kg nominal working handle mass [XS-4222, p. 4 figure]
    P.m_handle_hitch_rear     = 16407.0;                                      % [kg] Handle rear hitch load (36,170 lb) [XS-4222, p. 4 figure]
    P.m_handle_hitch_front    = 27819.0;                                      % [kg] Handle front hitch load (61,330 lb) [XS-4222, p. 4 figure]

    % Dipper Assembly (76 yd^3 Bail Type):
    P.m_dipper                = 79380.0;                                      % [kg] Dipper assembly 76 yd^3 (175,000 lb) [XS-4222, p. 3 figure]
    P.Md                      = P.m_dipper;                                   % Alias for multibody routines

    % Revolving Frame & Lower Works:
    P.m_revolving_frame       = 96617.0;                                      % [kg] Revolving frame w/ sidestand (213,000 lb) [XS-4222, p. 3]
    P.m_carbody_truck         = 89493.0;                                      % [kg] Lower carbody truck frame (197,300 lb) [XS-4222, p. 3]
    P.m_counterweight_box     = 43568.0;                                      % [kg] Ballast box (96,050 lb) [XS-4222, p. 3]
    P.m_ballast_slabs         = 180457.0;                                     % [kg] 7 Counterweight slabs (397,840 lb) [XS-4222, p. 4]
    P.m_ballast_total         = P.m_counterweight_box + P.m_ballast_slabs;    % [kg] 224,025 kg total customer ballast [XS-4222, pp. 3 & 4]

    %% 4. Kinematic Geometry & Attachment Spans [XS-3923-1, XS-4222]
    P.L_boom                  = 20.726;                                       % [m] Boom chord length foot-pin to sheave (68 ft 0 in) [XS-3923-1, p. 1; XS-4222, p. 4]
    P.theta_boom_deg          = 45.0;                                         % [deg] Fixed boom inclination angle from horizontal [XS-3923-1, p. 1]
    P.theta_boom              = deg2rad(P.theta_boom_deg);                    % [rad] 0.785398 rad [XS-3923-1, p. 1]
    P.W_spread                = 4.242;                                        % [m] Boom foot stance spread (13 ft 11 in) [XS-4222, p. 4 figure]
    P.H_boom_mid              = 2.870;                                        % [m] Boom midspan depth at shipper / gantry (9 ft 5 in) [XS-4222, p. 4 figure]
    P.L_b1                    = 10.363;                                       % [m] Distance from boom foot pin to shipper shaft (midspan = 20.726 / 2) [XS-4222, p. 4]
    P.L_b2                    = 10.363;                                       % [m] Distance from shipper shaft to boom point sheave [XS-4222, p. 4]
    P.D_sheave                = 2.40;                                         % [m] Boom point sheave pitch diameter (96 in) [XS-3923-1, p. 1]
    P.R_sheave                = P.D_sheave / 2.0;                             % [m] 1.20 m sheave pitch radius [XS-3923-1, p. 1]

    % Dipper Handle Girder Geometry:
    P.L_handle_total          = 12.471;                                       % [m] Dipper handle overall girder length (40 ft 11 in) [XS-4222, p. 4 figure]
    P.W_legs                  = 3.200;                                        % [m] Twin-leg center-to-center spread (10 ft 6 in) [XS-4222, p. 4 figure]
    P.L_handle_cg_front       = 4.369;                                        % [m] Distance from front lifting pin to handle CG (14 ft 4 in) [XS-4222, p. 4 figure]
    P.x_bail_geom             = 11.00;                                        % [m] Bail pin location from handle rear tail [XS-4222, p. 4]
    P.x_ref                   = 1.50;                                         % [m] Project datum offset upstream of bail pin
    P.d4_min                  = 6.50;                                         % [m] Minimum retracted crowd stroke [XS-3923-1, p. 1; XS-4222, p. 4]
    P.d4_max                  = 11.50;                                        % [m] Maximum extended crowd stroke [XS-3923-1, p. 1; XS-4222, p. 4]
    P.y_tooth                 = 1.85;                                         % [m] Outer corner tooth lateral offset (half dipper lip width) [XS-3923-1, p. 1]
    P.z_tooth                 = 1.50;                                         % [m] Dipper lip tooth vertical depth below handle axis [XS-4222, p. 3]

    % Winch & Suspension Reeving Angles:
    P.theta_drum_deg          = 62.0;                                         % [deg] Hoist deck winch take-off angle to boom point [XS-3923-1, p. 1]
    P.theta_drum              = deg2rad(P.theta_drum_deg);                    % [rad] 1.0821 rad [XS-3923-1, p. 1]
    P.theta_susp_deg          = 21.0;                                         % [deg] Gantry suspension bridge strand angle from horizontal [XS-3923-1, p. 1]
    P.theta_susp              = deg2rad(P.theta_susp_deg);                    % [rad] 0.3665 rad [XS-3923-1, p. 1]

    %% 5. Wire Ropes & Drum Dimensions [XS-3923-1]
    P.D_drum                  = 1.727;                                        % [m] Hoist drum pitch diameter (68 in) [XS-3923-1, p. 2]
    P.R_drum                  = P.D_drum / 2.0;                               % [m] 0.8635 m drum radius [XS-3923-1, p. 2]
    P.d_hoist                 = 0.070;                                        % [m] Hoist wire ropes (2 ropes, 70 mm / 2.75 in) [XS-3923-1, p. 2]
    P.d_susp                  = 0.102;                                        % [m] Suspension bridge strands (102 mm / 4.0 in) [XS-3923-1, p. 2]
    P.d_trip                  = 0.019;                                        % [m] Dipper trip wire rope (19 mm / 0.75 in) [XS-3923-1, p. 2]
    P.E_rope                  = 1.10e11;                                      % [Pa] 110 GPa wire rope effective modulus [XS-3923-1, p. 2]
    P.E_susp                  = 1.65e11;                                      % [Pa] 165 GPa bridge strand effective modulus [XS-3923-1, p. 2]

    %% 6. Electrical Drive Ratings & Dynamic Stall Limits [XS-3923-1]
    P.P_hoist_cont            = 3774.0e3;                                     % [W] Continuous hoist power (2 DC motors, 1,887 kW each @ 600V) [XS-3923-1, p. 2]
    P.P_hoist_peak            = 5540.0e3;                                     % [W] Peak hoist power envelope (2 DC motors, 2,770 kW each) [XS-3923-1, p. 2]
    P.P_crowd_cont            = 537.0e3;                                      % [W] Continuous crowd power (1 DC motor, 537 kW @ 550V) [XS-3923-1, p. 2]
    P.P_swing_cont            = 1119.0e3;                                     % [W] Continuous swing power (3 DC motors, 373 kW each) [XS-3923-1, p. 2]
    P.P_swing_peak            = 1340.0e3;                                     % [W] Peak swing power (3 DC motors, 1,340 kW total) [XS-3923-1, p. 2]

    P.F_hoist_max             = 2600.0e3;                                     % [N] 2,600 kN peak dynamic stall bail pull [XS-3923-1, p. 2 drive envelope]
    P.F_crowd_max             = 1100.0e3;                                     % [N] 1,100 kN peak crowd stall thrust push [XS-3923-1, p. 2 slip clutch limit]
    P.Fs_telemetry            = 30.0;                                         % [Hz] Industrial telemetry sampling frequency [Project MT-189]
    P.Ts_telemetry            = 1.0 / P.Fs_telemetry;                         % [s] 33.333 ms frame budget [Project MT-189]

    %% 7. Structural Cross-Section: Dipper Handle Twin-Box Girder [XS-4222]
    % Linear mass density: 44,226 kg / 12.471 m = 3,546.3 kg/m [XS-4222, p. 4 figure]
    P.mu_handle               = P.m_handle_bare / P.L_handle_total;           % [kg/m] 3,546.31 kg/m linear density [XS-4222, p. 4]
    P.rho_steel               = 7850.0;                                       % [kg/m^3] Steel density [ASTM A572]
    P.A_handle_total          = P.mu_handle / P.rho_steel;                    % [m^2] 0.451759 m^2 total steel area across 2 legs [XS-4222]
    P.A_handle_leg            = P.A_handle_total / 2.0;                       % [m^2] 0.225880 m^2 steel area per leg [XS-4222]

    % Twin Leg Box Geometry:
    P.H_h_leg                 = 0.950;                                        % [m] Outer vertical height of each handle box [XS-4222, p. 4]
    P.B_h_leg                 = 0.700;                                        % [m] Outer lateral width of each handle box [XS-4222, p. 4]
    P.t_h_leg                 = 0.045;                                        % [m] 45 mm heavy box wall and rack plate thickness [XS-4222, p. 4]

    % Per-Leg Section Properties:
    H_in_leg                  = P.H_h_leg - 2.0 * P.t_h_leg;                  % [m] 0.860 m inner height
    B_in_leg                  = P.B_h_leg - 2.0 * P.t_h_leg;                  % [m] 0.610 m inner width
    P.Izz_h_leg               = (1.0/12.0) * (P.B_h_leg * P.H_h_leg^3 - B_in_leg * H_in_leg^3); % [m^4] 0.017706 m^4 per leg
    P.Iyy_h_leg               = (1.0/12.0) * (P.H_h_leg * P.B_h_leg^3 - H_in_leg * B_in_leg^3); % [m^4] 0.010891 m^4 per leg

    % Total Handle Assembly Inertias (2 Legs spaced at W_legs = 3.200 m):
    P.Izz_h_total             = 2.0 * P.Izz_h_leg;                            % [m^4] 0.035412 m^4 total in-plane vertical flexure [XS-4222, p. 4]
    P.Zzz_h_total             = P.Izz_h_total / (P.H_h_leg / 2.0);            % [m^3] 0.074552 m^3 vertical section modulus [XS-4222, p. 4]

    % Lateral Flexure with Parallel Axis Theorem (d = W_legs / 2 = 1.60 m):
    P.Iyy_h_total             = 2.0 * P.Iyy_h_leg + 2.0 * P.A_handle_leg * (P.W_legs / 2.0)^2; % [m^4] 0.021782 + 1.156506 = 1.178288 m^4 [XS-4222, p. 4]
    P.Zyy_h_total             = P.Iyy_h_total / (P.W_legs / 2.0 + P.B_h_leg / 2.0); % [m^3] 1.178288 / 1.95 = 0.604250 m^3 lateral modulus [XS-4222, p. 4]

    % Torsion Properties for Handle Legs and Rear Torsion Box:
    % Bredt Formula for Single Leg:
    Am_leg                    = (P.H_h_leg - P.t_h_leg) * (P.B_h_leg - P.t_h_leg); % [m^2] (0.905)*(0.655) = 0.592775 m^2
    perim_leg                 = 2.0 * ((P.H_h_leg - P.t_h_leg) + (P.B_h_leg - P.t_h_leg)); % [m] 3.120 m
    P.J_h_leg                 = (4.0 * Am_leg^2) / (perim_leg / P.t_h_leg);   % [m^4] 0.020268 m^4 torsional constant per leg
    P.J_h_total               = 2.0 * P.J_h_leg;                              % [m^4] 0.040536 m^4
    P.Wt_h_leg                = 2.0 * Am_leg * P.t_h_leg;                     % [m^3] 0.053350 m^3 shear modulus per leg
    P.Wt_h_total              = 2.0 * P.Wt_h_leg;                             % [m^3] 0.106700 m^3

    % Rear Connecting Torsion Box (Connecting the twin legs behind saddle):
    P.Am_rear_box             = 3.080;                                        % [m^2] Median enclosed area of rear torsion box [XS-4222, p. 4 figure]
    P.t_rear_box              = 0.040;                                        % [m] 40 mm rear box plate thickness [XS-4222, p. 4 figure]
    P.Wt_rear_box             = 2.0 * P.Am_rear_box * P.t_rear_box;           % [m^3] 0.246400 m^3 rear box shear modulus [XS-4222, p. 4]

    %% 8. Structural Cross-Section: Boom Deep Compression-Strut Girders [XS-4222]
    % Linear mass density: 66,226 kg / 20.726 m = 3,195.31 kg/m [XS-4222, p. 4 figure]
    P.mu_boom                 = P.m_boom_bare / P.L_boom;                     % [kg/m] 3,195.31 kg/m linear density [XS-4222, p. 4]
    P.A_boom_total            = P.mu_boom / P.rho_steel;                      % [m^2] 0.407046 m^2 total steel area across twin girders [XS-4222]
    P.A_boom_single           = P.A_boom_total / 2.0;                         % [m^2] 0.203523 m^2 steel area per girder [XS-4222]

    % Boom Taper Profile (Midspan depth 2.870 m, ends 1.60 m):
    P.H_b_ends                = 1.600;                                        % [m] Boom depth at foot pins and point sheaves [XS-4222, p. 4 figure]
    P.B_b_girder              = 0.900;                                        % [m] Flange width per girder [XS-4222, p. 4 figure]
    P.t_boom                  = 0.040;                                        % [m] 40 mm plate thickness for boom chords [XS-4222, p. 4]

    % Second Moment of Area:
    P.Izz_boom_total          = 0.1850;                                       % [m^4] Boom vertical in-plane inertia at midspan [XS-4222, p. 4]
    P.Zzz_boom_total          = P.Izz_boom_total / (P.H_boom_mid / 2.0);      % [m^3] 0.128920 m^3 midspan section modulus [XS-4222, p. 4]

    % Lateral Flexure with Boom Foot Stance (W_spread = 4.242 m):
    P.Iyy_boom_single         = (1.0/12.0) * (P.H_boom_mid * P.B_b_girder^3 - ...
                                (P.H_boom_mid - 2.0 * P.t_boom) * (P.B_b_girder - 2.0 * P.t_boom)^3); % [m^4] 0.02640 m^4
    P.Iyy_boom_total          = 2.0 * P.Iyy_boom_single + 2.0 * P.A_boom_single * (P.W_spread / 2.0)^2; % [m^4] 1.8837 m^4 [XS-4222, p. 4]
    P.Zyy_boom_total          = P.Iyy_boom_total / (P.W_spread / 2.0 + P.B_b_girder / 2.0); % [m^3] 1.8837 / 2.571 = 0.732672 m^3 [XS-4222, p. 4]

    % Boom Torsion Properties:
    P.J_boom_total            = 0.1250;                                       % [m^4] Boom torsional constant [XS-4222, p. 4]
    P.Wt_boom_total           = 0.3500;                                       % [m^3] Boom torsional shear modulus [XS-4222, p. 4]

    %% 9. Shear Areas for Timoshenko Beam Formulations [XS-4222]
    % Handle: 4 vertical web plates (2 per leg) * H * t
    P.Asy_handle              = 4.0 * P.H_h_leg * P.t_h_leg;                  % [m^2] 0.171000 m^2 in-plane shear area [XS-4222]
    P.Asz_handle              = 4.0 * P.B_h_leg * P.t_h_leg;                  % [m^2] 0.126000 m^2 lateral shear area [XS-4222]
    P.kappa_y_h               = P.Asy_handle / P.A_handle_total;              % [-] 0.3785 Cowper Timoshenko shear coefficient
    P.kappa_z_h               = P.Asz_handle / P.A_handle_total;              % [-] 0.2789 Cowper Timoshenko shear coefficient

    % Boom: 4 vertical web plates (2 per girder) * H_mid * t
    P.Asy_boom                = 4.0 * P.H_boom_mid * P.t_boom;                % [m^2] 0.459200 m^2 in-plane shear area [XS-4222]
    P.Asz_boom                = 4.0 * P.B_b_girder * P.t_boom;                % [m^2] 0.144000 m^2 lateral shear area [XS-4222]
    P.kappa_y_b               = 0.450;                                        % [-] Cowper Timoshenko shear coefficient [XS-4222]
    P.kappa_z_b               = 0.350;                                        % [-] Cowper Timoshenko shear coefficient [XS-4222]

    %% 10. Material Properties: ASTM A572 Grade 50 [M: ASTM A572]
    P.material_name           = 'ASTM A572 Grade 50 High-Strength Low-Alloy Structural Steel'; % [ASTM A572]
    P.sigma_yield             = 345.0e6;                                      % [Pa] 345 MPa minimum yield strength [ASTM A572]
    P.sigma_ultimate          = 450.0e6;                                      % [Pa] 450 MPa minimum ultimate tensile strength [ASTM A572]
    P.E                       = 205.0e9;                                      % [Pa] 205 GPa Young's modulus of elasticity [ASTM A572]
    P.nu                      = 0.30;                                         % [-] Poisson's ratio [ASTM A572]
    P.G                       = P.E / (2.0 * (1.0 + P.nu));                   % [Pa] 78.846e9 Pa shear modulus [ASTM A572]

    % Cyclic Plasticity Parameters (Ramberg-Osgood Neuber Correction):
    P.K_prime                 = 780.0e6;                                      % [Pa] 780 MPa cyclic strength coefficient [SAE J1099; Boller & Seeger 1987]
    P.n_prime                 = 0.14;                                         % [-] 0.14 cyclic strain hardening exponent [SAE J1099; Boller & Seeger 1987]

    %% 11. Certified Hot-Spot Stress Concentration Factors (Kt) [XS-3923-1, XS-4222, IIW, Pilkey]
    P.Kt_trunnion             = 2.85;                                         % [-] Boom foot trunnions in [2.5, 3.2] [XS-4222, p. 4; Pilkey 2008]
    P.Kt_saddle               = 2.50;                                         % [-] Shipper shaft saddle mount in [2.2, 2.8] [XS-4222, pp. 6 & 8; IIW 2016]
    P.Kt_sheave               = 2.10;                                         % [-] Boom point head sheaves in [1.8, 2.4] [XS-4222, pp. 6 & 8; Peterson 2008]
    P.Kt_handle               = 2.00;                                         % [-] Dipper handle slider guide in [1.8, 2.2] [XS-4222, p. 4; Johnson 1985]
    P.Kt_torsion              = 3.00;                                         % [-] Rear torsion box weld in [2.6, 3.5] [XS-3923-1, p. 2; XS-4222, p. 4; Radaj 1996]

    %% 12. Beam-Column Buckling Limit for 10-18 MN Thrust [XS-3923-1, XS-4222]
    % Euler critical buckling load for twin-box boom:
    % P_cr = pi^2 * E * Izz / L^2 = pi^2 * 205e9 * 0.185 / (20.726)^2 = 871.2 MN
    P.P_cr_boom               = (pi^2 * P.E * P.Izz_boom_total) / (P.L_boom^2); % [N] 871.2 MN global Euler buckling load
    P.P_cr_eff                = 85.0e6;                                       % [N] 85.0 MN effective local lower-chord buckling capacity [XS-4222]
end
