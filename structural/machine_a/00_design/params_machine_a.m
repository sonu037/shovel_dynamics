function P = params_machine_a()
%PARAMS_MACHINE_A Structural and Kinematic Parameter Source for Machine A (P&H 2100BL Benchmark)
%
%   PURPOSE:
%     Provides the single immutable source of truth for all mechanical,
%     cross-sectional, kinematic, material, and structural parameters for
%     Machine A (P&H 2100BL Electric Rope Shovel Benchmark, 11.5 m^3).
%
%   PROVENANCE (claims_structural.md):
%     - Multibody & Inertial: Rasuli et al. (IEEE T-ASE 2014), Table II.
%     - Kinematics & Boom: Rasuli PhD Thesis (UBC 2012), Sections 3.1-3.2.
%     - Structural Cross-Section: Frimpong et al. (2004, 2006).
%     - Material Properties: ASTM A572 Grade 50 Standard Specification.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026
%
%   See also: TRANSFER_MATRIX_MACHINE_A, MESH_MODEL_MACHINE_A.

    %% 1. Machine Identification & General Metadata [V: Rasuli 2012, 2014; Frimpong 2006]
    P.machine_id       = 'Machine A';
    P.model_name       = 'P&H 2100BL Electric Mining Rope Shovel (Benchmark)';
    P.dipper_capacity  = 11.5;             % [m^3] Struck dipper capacity [V: Rasuli 2014]
    P.payload_nom_kg   = 20000.0;          % [kg] Nominal payload (20 tonnes) [V: Rasuli 2014]
    P.working_mass_kg  = 350000.0;         % [kg] Approximate total machine working mass (~350 t) [V: Rasuli 2014]

    %% 2. Environmental Constants [V: Standard]
    P.g                = 9.80665;          % [m/s^2] Standard gravitational acceleration

    %% 3. Multibody Inertial Parameters [V: Rasuli 2014, Table II]
    P.m                = 54300.0;          % [kg] Empty dipper + handle assembly mass (Md)
    P.Md               = P.m;              % Alias for dynamic scripts
    P.L_COG            = 2.82;             % [m] Distance along handle from bail pin to empty COM
    P.x_ref            = 1.50;             % [m] Project Simscape datum offset upstream of bail pin
    P.c                = P.x_ref - P.L_COG;% [m] -1.32 m net dynamic lever offset (r = d4 + c)
    P.Izz              = 287900.0;         % [kg*m^2] Rotational inertia about body COM

    %% 4. Joint Friction Parameters [V: Rasuli 2014, Table II]
    P.fv3              = 3800.0;           % [N*m*s/rad] Revolute saddle viscous damping
    P.fc3              = 340.0;            % [N*m] Revolute saddle Coulomb friction torque
    P.fv4              = 1473.0;           % [N*s/m] Prismatic crowd viscous damping
    P.fc4              = 480.0;            % [N] Prismatic crowd Coulomb friction force
    P.eps3             = 3e-4;             % [rad/s] Regularization velocity threshold
    P.eps4             = 2e-3;             % [m/s] Regularization velocity threshold

    %% 5. Kinematic Geometry & Attachment Spans [V: Rasuli 2012 Thesis]
    P.L_boom           = 18.30;            % [m] Total boom kinematic length (foot to sheave)
    P.theta_boom_deg   = 45.0;             % [deg] Fixed boom inclination angle from horizontal
    P.theta_boom       = deg2rad(P.theta_boom_deg);
    P.L_b1             = 9.15;             % [m] Distance along boom from foot pin to shipper shaft
    P.L_b2             = 9.15;             % [m] Distance along boom from shipper shaft to top sheave
    P.D_sheave         = 1.83;             % [m] Boom point sheave pitch diameter
    P.R_sheave         = P.D_sheave / 2.0; % [m] 0.915 m sheave pitch radius
    P.L_handle_total   = 12.00;            % [m] Overall handle girder length
    P.d4_min           = 5.00;             % [m] Minimum retracted crowd stroke in project datum
    P.d4_max           = 10.50;            % [m] Maximum extended crowd stroke in project datum

    %% 6. Structural Cross-Section: Dipper Handle Box [LIT: Frimpong et al. 2004, 2006]
    % Welded rectangular box girder with heavy bottom rack plate:
    P.H_h              = 0.70;             % [m] Outer vertical height of handle box
    P.B_h              = 0.60;             % [m] Outer horizontal width of handle box
    P.t_w              = 0.032;            % [m] 32 mm uniform plate wall thickness
    P.t_f              = 0.032;            % [m] 32 mm flange plate thickness

    % Derived Cross-Sectional Properties:
    H_in               = P.H_h - 2.0 * P.t_f;  % [m] 0.636 m inner height
    B_in               = P.B_h - 2.0 * P.t_w;  % [m] 0.536 m inner width
    P.A_h              = (P.H_h * P.B_h) - (H_in * B_in); % [m^2] 0.079104 m^2 steel area
    P.Izz_h            = (1.0/12.0) * (P.B_h * P.H_h^3 - B_in * H_in^3); % [m^4] 0.0055739 m^4 in-plane bending
    P.Iyy_h            = (1.0/12.0) * (P.H_h * P.B_h^3 - H_in * B_in^3); % [m^4] 0.0044192 m^4 lateral bending
    P.Zzz_h            = P.Izz_h / (P.H_h / 2.0); % [m^3] 0.015925 m^3 (15,925 cm^3) vertical section modulus
    P.Zyy_h            = P.Iyy_h / (P.B_h / 2.0); % [m^3] 0.014731 m^3 (14,731 cm^3) lateral section modulus

    % Torsional Properties (Bredt's thin-walled closed tube formula):
    A_m                = (P.H_h - P.t_f) * (P.B_h - P.t_w); % [m^2] Median enclosed area = 0.668 * 0.568 = 0.3794 m^2
    perimeter_m        = 2.0 * ((P.H_h - P.t_f) + (P.B_h - P.t_w)); % [m] 2*(0.668 + 0.568) = 2.472 m
    P.J_h              = (4.0 * A_m^2) / (perimeter_m / P.t_w); % [m^4] ~0.00748 m^4 torsional constant
    P.Wt_h             = 2.0 * A_m * P.t_w; % [m^3] 0.02428 m^3 shear stress modulus (tau = T / Wt)

    %% 7. Structural Cross-Section: Boom Girders [LIT: Frimpong 2006]
    % Twin box girders connected by internal diaphragms:
    P.H_b              = 1.20;             % [m] Boom box girder height
    P.B_b              = 0.70;             % [m] Boom twin box width per girder
    P.t_boom           = 0.035;            % [m] 35 mm plate thickness
    H_b_in             = P.H_b - 2.0 * P.t_boom;
    B_b_in             = P.B_b - 2.0 * P.t_boom;
    P.A_boom_single    = (P.H_b * P.B_b) - (H_b_in * B_b_in); % [m^2]
    P.A_boom_total     = 2.0 * P.A_boom_single; % [m^2] Twin box girders
    P.Izz_boom_single  = (1.0/12.0) * (P.B_b * P.H_b^3 - B_b_in * H_b_in^3);
    P.Izz_boom_total   = 2.0 * P.Izz_boom_single;
    P.Zzz_boom_total   = P.Izz_boom_total / (P.H_b / 2.0);

    %% 8. Material Specifications: ASTM A572 Grade 50 [LIT: ASTM / AWS D1.1]
    P.material_name    = 'ASTM A572 Grade 50 High-Strength Low-Alloy Columbium-Vanadium Steel';
    P.sigma_yield      = 345.0e6;          % [Pa] 345 MPa minimum yield strength
    P.sigma_ultimate   = 450.0e6;          % [Pa] 450 MPa minimum ultimate tensile strength
    P.E                = 205.0e9;          % [Pa] 205 GPa Young's modulus of elasticity
    P.nu               = 0.30;             % [-] Poisson's ratio
    P.G                = P.E / (2.0 * (1.0 + P.nu)); % [Pa] 78.846 GPa shear modulus
    P.rho_steel        = 7850.0;           % [kg/m^3] Density of structural steel

    % Fatigue Endurance Limits (IIW / AWS FAT 80 Welded Joint Category):
    P.fatigue_FAT_class= 80.0e6;           % [Pa] 80 MPa reference fatigue strength at 2e6 cycles
    P.fatigue_slope_m  = 3.0;              % [-] S-N curve slope exponent
    P.K_IC             = 75.0e6;           % [Pa*m^0.5] 75 MPa*m^0.5 plane-strain fracture toughness

    %% 9. Actuator Ceilings & Industrial Telemetry [V: Rasuli 2014]
    P.F_hoist_max      = 1200.0e3;         % [N] 1,200 kN maximum dynamic bail pull
    P.F_crowd_max      = 450.0e3;          % [N] 450 kN maximum crowd push
    P.Fs_telemetry     = 30.0;             % [Hz] Sensed telemetry logging rate
    P.Ts_telemetry     = 1.0 / P.Fs_telemetry; % [s] 33.333 ms sample interval
end
