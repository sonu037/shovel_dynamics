function P = params_machine_b(gap_options)
%PARAMS_MACHINE_B Structural and Kinematic Parameter Source for Machine B (TZ WK-20 Deployment)
%
%   PURPOSE:
%     Provides the single immutable source of truth for all mechanical,
%     cross-sectional, kinematic, material, and structural parameters for
%     Machine B (Taiyuan Heavy Industry TZ WK-20 Electric Rope Shovel, 20 m^3,
%     deployed at NCL Amlohri Opencast Project, Singrauli).
%
%   STRICT MACHINE SEPARATION RULE:
%     Parameters in this file trace EXCLUSIVELY to certified OEM documents
%     and field nameplates. Zero numbers are borrowed from Machine A.
%
%   PROVENANCE (claims_structural.md):
%     - [V: OEM Spec] '3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications.docx'
%     - [V: Photo] Oct 2026 Field Visit Nameplates (YJ56B1, YJ80A1, S120)
%     - [D] Derived geometric spans & kinetic equilibrium formulas
%     - [PROP] Candidate structural priors for Gaps 1-3 awaiting user decision.
%
%   USAGE:
%     P = params_machine_b();           % Loads with default candidate priors
%     P = params_machine_b(gap_options);% Loads with custom user-selected gap choices
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 1 || isempty(gap_options)
        gap_options = struct();
    end

    %% 1. Machine Identification & General Metadata [V: OEM Tech Specs, Table 1]
    P.machine_id       = 'Machine B';
    P.model_name       = 'Taiyuan Heavy Industry (TZ) WK-20 Electric Mining Rope Shovel';
    P.mine_site        = 'Northern Coalfields Limited (NCL), Amlohri Opencast Project';
    P.project_code     = 'IIT/SRIC/R/AEH/2026/104 (CMPDI / CIL MT-189)';
    P.dipper_capacity  = 20.0;             % [m^3] Struck SAE rated dipper capacity (range 16-34 m^3)
    P.payload_nom_kg   = 36000.0;          % [kg] Nominal rated payload (36 tonnes) [V]
    P.working_mass_kg  = 779000.0;         % [kg] Total operating weight with 1321 mm shoes (779 t) [V]
    P.working_mass_2_kg= 792000.0;         % [kg] Operating weight with 1778 mm shoes (792 t) [V]
    P.counterweight_kg = 135000.0;         % [kg] Counterweight ballast mass (135 t) [V]

    %% 2. Environmental Constants [V: Standard]
    P.g                = 9.80665;          % [m/s^2] Standard gravitational acceleration

    %% 3. Multibody Inertial Parameters [V: OEM Table 1 & Study Notebook Ch 6]
    P.m                = 56500.0;          % [kg] Empty dipper + handle assembly mass (Md) [V: OEM Table 1]
    P.Md               = P.m;              % Alias for dynamic scripts
    P.L_handle_total   = 15.50;            % [m] Total structural handle girder length [V: Study Notebook Ch 6]
    P.L_handle_eff     = 9.70;             % [m] Usable crowd extension reach [V: OEM General Dimensions]

    %% 4. Kinematic Geometry & Attachment Spans [V: OEM Tech Specs]
    P.L_boom_chord     = 15.50;            % [m] Boom structural chord length [V]
    P.L_boom_span      = 21.50;            % [m] Total kinematic span heel to sheave [V: Ch 6 / GA Drawing]
    P.L_boom           = P.L_boom_span;    % [m] Primary boom length alias for structural models
    P.theta_boom_deg   = 45.0;             % [deg] Fixed boom inclination angle from horizontal [V]
    P.theta_boom       = deg2rad(P.theta_boom_deg);
    P.D_sheave         = 2.17;             % [m] Boom top point sheave diameter [V]
    P.R_sheave         = P.D_sheave / 2.0; % [m] 1.085 m sheave pitch radius [D]
    P.H_sheave_clear   = 16.00;            % [m] Ground clearance of sheave rim [V]
    P.R_sheave_clear   = 15.46;            % [m] Clearance radius from slew center [V]
    P.R_max_dig        = 21.02;            % [m] Maximum digging radius at floor [V]
    P.H_max_cut        = 13.54;            % [m] Maximum height of cut [V]
    P.R_floor          = 13.77;            % [m] Floor level digging radius [V]
    P.R_max_dump       = 17.50;            % [m] Maximum dumping radius [V]
    P.H_max_dump       = 9.07;             % [m] Maximum dumping height (door open) [V]
    P.H_eye            = 8.45;             % [m] Operator cabin eye elevation [V]
    P.R_rear           = 9.34;             % [m] Tail swing radius [V]

    % Shipper Shaft Coordinates (Frame {0} at revolving center):
    P.L_b1             = 10.25;            % [m] Shipper shaft location along boom [V: Ch 6]
    P.L_b2             = P.L_boom_span - P.L_b1; % = 11.25 m to top sheave [D]
    P.x_boom_foot      = 4.85;             % [m] Boom foot x-coordinate [V: Ch 6]
    P.z_boom_foot      = 2.80;             % [m] Boom foot z-coordinate (vertical) [V: Ch 6]

    % Reeving & Attachment Geometry [V: Ch 6 / Ch 7]:
    P.theta_drum_deg   = 62.0;             % [deg] Hoist deck take-off angle to boom point sheave [Study Notebook Ch 7]
    P.theta_drum       = deg2rad(P.theta_drum_deg);
    P.theta_susp_deg   = 25.0;             % [deg] Gantry suspension bridge strand angle [Study Notebook Ch 6 / GA Drawing]
    P.theta_susp       = deg2rad(P.theta_susp_deg);
    P.x_bail_geom      = 13.50;            % [m] Bail pin location along handle girder [Study Notebook Ch 6]
    P.x_ref            = 1.50;             % [m] Simscape datum offset from saddle block to reference [D]
    P.y_tooth          = 1.25;             % [m] Corner tooth lateral offset from handle centerline [D]
    P.z_tooth          = 1.10;             % [m] Dipper lip tooth vertical tip offset [D]

    %% 5. Actuator Force Ceilings & Speeds [V: OEM Tech Specs, Table 4]
    P.F_hoist_max      = 1540.0e3;         % [N] 1,540 kN certified maximum hoisting pull [V]
    P.F_crowd_max      = 745.0e3;          % [N] 745 kN certified maximum crowd push [V]
    P.F_drag_max       = 3734.0e3;         % [N] 3,734 kN maximum crawler dragging force [V]
    P.v_hoist_max      = 1.58;             % [m/s] Maximum hoist wire rope speed [V]
    P.d4dot_max        = 0.54;             % [m/s] Maximum crowd feed linear speed [V]
    P.v_propel_max     = 1.25 / 3.6;       % [m/s] 1.25 km/h maximum travel speed [V]
    P.T_cycle_nom      = 30.0;             % [s] Rated cycle time (90 deg swing) [V]

    %% 6. Electrical Drives & Drivetrain Reducers [V: OEM Specs & Field Nameplates]
    P.P_hoist_motors   = 2 * 600.0e3;      % [W] Dual CRRC Yongji YJ56B1 hoist motors (1,200 kW rated) [V]
    P.P_crowd_motor    = 350.0e3;          % [W] Single CRRC Yongji crowd motor (350 kW rated) [V]
    P.P_swing_motors   = 2 * 260.0e3;      % [W] Dual CRRC Yongji YJ80A1 swing motors (520 kW rated) [V]
    P.V_supply         = 6600.0;           % [V] 6.6 kV 50 Hz trailing cable power supply [V]
    P.V_motor          = 690.0;            % [V] 690 VAC Active Line Module inverter output [V]
    P.V_dc_nom         = 1050.0;           % [VDC] Siemens S120 DC link intermediate bus [V]
    P.G_hoist          = 31.5;             % [-] Double reduction hoist winch gear ratio [V: Ch 7]
    P.D_drum           = 2.10;             % [m] Hoist drum pitch diameter (R_D = 1.050 m) [V: Ch 7]
    P.G_crowd          = 44.8;             % [-] Crowd transmission reduction ratio [V: Ch 7]
    P.D_pinion         = 0.820;            % [m] Shipper shaft pinion pitch diameter (R_p = 0.410 m) [V: Ch 7]
    P.G_swing          = 124.0;            % [-] Slew planetary transmission reduction ratio [V: Ch 6]

    %% 7. Twin Hoist Wire Rope Properties [V: OEM Specs & Photos]
    P.n_falls          = 2;                % [-] Twin parallel hoist wire ropes
    P.d_rope           = 0.052;            % [m] 52 mm nominal wire rope diameter
    P.A_metal_rope     = 0.58 * pi * (P.d_rope / 2.0)^2; % [m^2] ~1.232e-3 m^2 per rope
    P.E_rope           = 1.10e11;          % [Pa] 110 GPa effective stranded rope elastic modulus
    P.EA_hoist_total   = P.n_falls * P.E_rope * P.A_metal_rope; % [N] 2.710e8 N total axial rigidity

    %% 8. Structural Material Specification (GAP 1: Decision Awaiting User) [PROP: GB/T 1591 / GB/T 16270]
    % Default candidate prior: Chinese National Standard Q345E (GB/T 1591-2018)
    if isfield(gap_options, 'steel_grade') && strcmp(gap_options.steel_grade, 'Q690D')
        P.material_name  = 'Chinese National Standard GB/T 16270 Q690D (High-Strength Q&T)';
        P.sigma_yield    = 690.0e6;        % [Pa] 690 MPa yield [GB/T 16270]
        P.sigma_ultimate = 770.0e6;        % [Pa] 770 MPa tensile [GB/T 16270]
    else
        P.material_name  = 'Chinese National Standard GB/T 1591-2018 Q345E (Low-Alloy HS, -40C Charpy)';
        P.sigma_yield    = 345.0e6;        % [Pa] 345 MPa yield [GB/T 1591]
        P.sigma_ultimate = 510.0e6;        % [Pa] 510 MPa tensile [GB/T 1591]
    end
    P.E                = 206.0e9;          % [Pa] 206 GPa elastic modulus [GB/T 1591]
    P.nu               = 0.30;             % [-] Poisson's ratio [GB/T 1591]
    P.G                = P.E / (2.0 * (1.0 + P.nu)); % [Pa] 79.23 GPa shear modulus [D]
    P.rho_steel        = 7850.0;           % [kg/m^3] Steel density [GB/T 1591]
    P.fatigue_FAT_class= 80.0e6;           % [Pa] FAT 80 weld class [IIW 2016]
    P.K_IC             = 85.0e6;           % [Pa*m^0.5] Fracture toughness [GB/T 1591]

    %% 9. Dipper Handle Cross-Section (GAP 2: Decision Awaiting User) [PROP: GAP 2 Mass Conservation Prior]
    % Default candidate prior derived via mass conservation:
    P.H_h              = 0.90;             % [m] Outer vertical height of handle box [PROP: GAP 2 Mass Conservation]
    P.B_h              = 0.80;             % [m] Outer horizontal width of handle box [PROP: GAP 2 Mass Conservation]
    P.t_f              = 0.045;            % [m] 45 mm flange plate thickness [PROP: GAP 2 Mass Conservation]
    P.t_w              = 0.035;            % [m] 35 mm web plate thickness [PROP: GAP 2 Mass Conservation]

    % Allow GAP 2 overrides if passed in gap_options:
    if isfield(gap_options, 'H_h'), P.H_h = gap_options.H_h; end
    if isfield(gap_options, 'B_h'), P.B_h = gap_options.B_h; end
    if isfield(gap_options, 't_f'), P.t_f = gap_options.t_f; end
    if isfield(gap_options, 't_w'), P.t_w = gap_options.t_w; end

    H_in               = P.H_h - 2.0 * P.t_f; % [m]
    B_in               = P.B_h - 2.0 * P.t_w; % [m]
    P.A_h              = (P.H_h * P.B_h) - (H_in * B_in); % [m^2]
    P.Izz_h            = (1.0/12.0) * (P.B_h * P.H_h^3 - B_in * H_in^3); % [m^4]
    P.Iyy_h            = (1.0/12.0) * (P.H_h * P.B_h^3 - H_in * B_in^3); % [m^4]
    P.Zzz_h            = P.Izz_h / (P.H_h / 2.0); % [m^3]
    P.Zyy_h            = P.Iyy_h / (P.B_h / 2.0); % [m^3]

    A_m                = (P.H_h - P.t_f) * (P.B_h - P.t_w); % [m^2]
    perimeter_m        = 2.0 * ((P.H_h - P.t_f) + (P.B_h - P.t_w)); % [m]
    t_avg              = (P.t_f + P.t_w) / 2.0; % [m]
    P.J_h              = (4.0 * A_m^2) / (perimeter_m / t_avg); % [m^4]
    P.Wt_h             = 2.0 * A_m * t_avg; % [m^3]

    % Structural Aliases & Shear Parameters for Path 1 & Path 2:
    P.A_handle_total   = P.A_h;
    P.Izz_h_total      = P.Izz_h;
    P.Iyy_h_total      = P.Iyy_h;
    P.Zzz_h_total      = P.Zzz_h;
    P.Zyy_h_total      = P.Zyy_h;
    P.J_h_total        = P.J_h;
    P.Wt_h_total       = P.Wt_h;
    P.Asy_h            = 2.0 * P.t_w * (P.H_h - 2.0 * P.t_f); % [m^2] Vertical web shear area
    P.Asz_h            = 2.0 * P.t_f * (P.B_h - 2.0 * P.t_w); % [m^2] Lateral flange shear area
    P.kappa_y_h        = 0.450;            % [-] Cowper box shear coefficient y
    P.kappa_z_h        = 0.400;            % [-] Cowper box shear coefficient z
    P.M_handle_weldment= 24000.0;          % [kg] Bare welded girder mass [Study Notebook Ch 6]
    P.M_dipper_empty   = 32500.0;          % [kg] Empty dipper body mass [OEM Table 1 & Ch 6]
    P.m_dipper         = P.M_dipper_empty; % Alias for FEA scripts

    %% 10. Shipper Shaft Saddle Pivot Pin (GAP 3: Decision Awaiting User) [PROP: 42CrMo Stall Double-Shear]
    % Default candidate prior derived via stall double-shear equilibrium:
    P.d_pin            = 0.260;            % [m] 260 mm pin diameter [PROP: GAP 3 Stall Double-Shear]
    if isfield(gap_options, 'd_pin'), P.d_pin = gap_options.d_pin; end
    P.A_pin            = (pi / 4.0) * P.d_pin^2; % [m^2] 0.053093 m^2 pin cross-section [D]
    P.material_pin     = 'Forged Alloy Steel 42CrMo (Quenched & Tempered)';
    P.sigma_yield_pin  = 750.0e6;          % [Pa] 750 MPa yield strength [GB/T 3077 42CrMo]

    %% 11. Boom Twin Box Girder Cross-Section [V: Study Notebook Ch 6 / GA Drawing]
    P.H_b              = 1.50;             % [m] Boom box girder height [V: Ch 6]
    P.B_b              = 0.75;             % [m] Boom box girder width [V: Ch 6]
    P.t_fb             = 0.040;            % [m] 40 mm boom flange plate thickness [V: Ch 6]
    P.t_wb             = 0.030;            % [m] 30 mm boom web plate thickness [V: Ch 6]
    P.W_spread         = 3.60;             % [m] Center-to-center foot trunnion stance spread [V: Ch 6]

    H_b_in             = P.H_b - 2.0 * P.t_fb; % = 1.420 m
    B_b_in             = P.B_b - 2.0 * P.t_wb; % = 0.690 m
    P.A_boom_single    = (P.H_b * P.B_b) - (H_b_in * B_b_in); % = 0.1452 m^2 per girder
    P.A_boom_total     = 2.0 * P.A_boom_single; % = 0.2904 m^2 total twin girders

    P.Izz_boom_single  = (1.0/12.0) * (P.B_b * P.H_b^3 - B_b_in * H_b_in^3); % = 0.04631 m^4
    P.Izz_boom_total   = 2.0 * P.Izz_boom_single; % = 0.09262 m^4
    P.Iyy_boom_total   = 2.0 * (1.0/12.0) * (P.H_b * P.B_b^3 - H_b_in * B_b_in^3) + ...
                         2.0 * P.A_boom_single * (P.W_spread / 2.0)^2; % [D: Parallel axis theorem] = 0.9735 m^4
    P.Zzz_boom_total   = P.Izz_boom_total / (P.H_b / 2.0); % = 0.1235 m^3
    P.Zyy_boom_total   = P.Iyy_boom_total / (P.W_spread / 2.0 + P.B_b / 2.0); % = 0.4476 m^3
    P.J_boom_total     = 0.070;            % [m^4] Boom torsional constant [D: Bredt formula]
    P.Wt_boom          = 0.1472;           % [m^3] Boom torsional shear section modulus [D]
    P.Asy_boom         = 4.0 * P.t_wb * H_b_in; % [m^2] 0.1704 m^2 4 vertical webs
    P.Asz_boom         = 4.0 * P.t_fb * B_b_in; % [m^2] 0.1104 m^2 4 horizontal flanges
    P.kappa_y_b        = 0.450;            % [-] Cowper boom shear coefficient y
    P.kappa_z_b        = 0.350;            % [-] Cowper boom shear coefficient z
    P.m_boom_total     = P.rho_steel * P.A_boom_total * P.L_boom; % ~49,012 kg (~49.0 t)

    %% 12. Critical Stress Concentration Factors & Cyclic Plasticity [V: IIW 2016, Radaj 1996, Pilkey 2008]
    P.Kt_boom_foot     = 2.45;             % [-] Boom foot heel trunnion welds (range [2.2, 2.8])
    P.Kt_saddle        = 2.80;             % [-] Shipper shaft saddle mounting weldment (range [2.5, 3.2])
    P.Kt_sheave        = 2.10;             % [-] Boom point head sheave trunnion bracket (range [1.8, 2.4])
    P.Kt_handle        = 2.05;             % [-] Dipper handle slider guide transition notch (range [1.8, 2.2])
    P.K_prime          = 780.0e6;          % [Pa] Cyclic strength coefficient [SAE J1099]
    P.n_prime          = 0.14;             % [-] Cyclic strain hardening exponent [SAE J1099]
end
