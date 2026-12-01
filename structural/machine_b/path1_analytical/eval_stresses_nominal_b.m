function [stresses, stress_struct] = eval_stresses_nominal_b(varargin)
%EVAL_STRESSES_NOMINAL_B Evaluates nominal cross-sectional stresses for Machine B (TZ WK-20).
%
%   PURPOSE:
%     Evaluates nominal normal stresses [sigma_axial, sigma_bend_y, sigma_bend_z],
%     shear stresses [tau_xy, tau_xz], and von Mises equivalent stress [sigma_vm]
%     at 22 discrete structural stations along the dipper handle (11 stations)
%     and boom (11 stations) for Machine B (Taiyuan Heavy Industry TZ WK-20
%     Electric Mining Rope Shovel, 20 m^3, deployed at NCL Amlohri Opencast Project).
%
%   RULE V28 ZERO-BORROWING INVARIANT:
%     Parameters in this model trace EXCLUSIVELY to certified OEM documents,
%     NCL Amlohri field visit nameplates, and explicit standards.
%     Zero parameters are borrowed from Machine A or Machine C.
%
%   SPECIAL STRUCTURAL MECHANICS:
%     1. Bilateral Flange Shear Magnitude Addition:
%        tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);
%        guarantees exact bilateral symmetry and invariant peak flange shear
%        regardless of cutting direction or side load sign.
%     2. Timoshenko Section Recovery across Handle and Boom box girders.
%
%   PROVENANCE & CITATIONS:
%     - Multibody & Inertial: OEM Tech Specs Table 1 & Study Notebook Ch 6
%     - Kinematic Geometry: OEM Tech Specs General Dimensions (L_boom = 21.50 m, L_h = 15.50 m)
%     - Cross-Sections: GB/T 1591-2018 (Q345E) / GB/T 16270 (Q690D)
%
%   USAGE:
%     stresses = eval_stresses_nominal_b(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_b(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_b(q, F_dyn, P, include_grav)
%
%   INPUTS:
%     Option A (Direct Sectional Forces):
%       S            - [22 x 6] Sectional forces [N, V_y, V_z, T_x, M_y, M_z]
%       P            - [struct] Machine B parameters from params_machine_b() [optional]
%     Option B (Kinematic & Load Inputs):
%       q            - [2 x 1] Generalized coordinates [q_3; d_4]
%       F_dyn        - [5 x 1] Dynamic force vector [F_x; F_y; F_z; T_h; F_c]
%       P            - [struct] Machine B parameters
%       include_grav - [logical] Whether to include gravity (default: true)
%
%   OUTPUTS:
%     stresses      - [22 x 6] Array of nominal stresses at all 22 stations [Pa]:
%                     Columns: [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm]
%     stress_struct - [struct] Named stress arrays, coordinates, and metadata
%
%   See also: TRANSFER_MATRIX_MACHINE_B, KT_NOTCH_SCALING_B, FEA_BEAM_MACHINE_B, STRUCT_B_CONFIG.

    %% 1. Parse Polymorphic Inputs
    if nargin >= 1 && ismatrix(varargin{1}) && all(size(varargin{1}) == [22, 6])
        % Option A: Called as eval_stresses_nominal_b(S, P)
        S = varargin{1};
        if nargin >= 2 && ~isempty(varargin{2})
            P = varargin{2};
        else
            P = params_machine_b();
        end
        station_info = struct();
    else
        % Option B: Called as eval_stresses_nominal_b(q, F_dyn, P, include_grav)
        q = varargin{1};
        if nargin >= 2
            F_dyn = varargin{2};
        else
            F_dyn = zeros(5, 1);
        end
        if nargin >= 3 && ~isempty(varargin{3})
            P = varargin{3};
        else
            P = params_machine_b();
        end
        if nargin >= 4 && ~isempty(varargin{4})
            include_grav = varargin{4};
        else
            include_grav = true;
        end
        [S, ~, ~, station_info] = transfer_matrix_machine_b(q, F_dyn, P, include_grav);
    end

    %% 2. Sectional Cross-Section Properties Setup
    % Total 22 stations: 11 handle (indices 1:11) + 11 boom (indices 12:22)
    N_stations = 22;
    N_h = 11;
    N_b = 11;

    % Cross-sectional areas A [m^2]:
    % Handle: A_h = 0.1287 m^2
    % Boom:   A_b = 0.2904 m^2 (twin box girders)
    A_vec = [repmat(P.A_handle_total, N_h, 1); repmat(P.A_boom_total, N_b, 1)];

    % In-plane bending section moduli Z_zz [m^3]:
    Zzz_vec = [repmat(P.Zzz_h_total, N_h, 1); repmat(P.Zzz_boom_total, N_b, 1)];

    % Lateral bending section moduli Z_yy [m^3]:
    Zyy_vec = [repmat(P.Zyy_h_total, N_h, 1); repmat(P.Zyy_boom_total, N_b, 1)];

    % Vertical shear areas A_sy [m^2]:
    Asy_vec = [repmat(P.Asy_h, N_h, 1); repmat(P.Asy_boom, N_b, 1)];

    % Lateral shear areas A_sz [m^2]:
    Asz_vec = [repmat(P.Asz_h, N_h, 1); repmat(P.Asz_boom, N_b, 1)];

    % Torsional section moduli W_t [m^3]:
    Wt_vec = [repmat(P.Wt_h_total, N_h, 1); repmat(P.Wt_boom, N_b, 1)];

    %% 3. Evaluate Nominal Stresses
    N_arr  = S(:, 1); % Axial normal force [N]
    Vy_arr = S(:, 2); % In-plane vertical shear [N]
    Vz_arr = S(:, 3); % Out-of-plane lateral shear [N]
    Tx_arr = S(:, 4); % St. Venant torque [N*m]
    My_arr = S(:, 5); % Lateral bending moment [N*m]
    Mz_arr = S(:, 6); % In-plane bending moment [N*m]

    % Direct axial stress: sigma_axial = N / A (tension positive, compression negative)
    sigma_axial = N_arr ./ A_vec;

    % In-plane bending outer fiber stress: sigma_bend_z = |Mz| / Z_zz
    sigma_bend_z = abs(Mz_arr) ./ Zzz_vec;

    % Out-of-plane lateral bending outer fiber stress: sigma_bend_y = |My| / Z_yy
    sigma_bend_y = abs(My_arr) ./ Zyy_vec;

    % Maximum combined normal stress at critical corner:
    sigma_xx_max = abs(sigma_axial) + sigma_bend_z + sigma_bend_y;

    % Vertical web direct shear stress: tau_xy = |Vy| / A_sy
    tau_xy = abs(Vy_arr) ./ Asy_vec;

    % Lateral flange shear stress with magnitude addition: tau_xz = |Vz| / A_sz + |Tx| / W_t
    % St. Venant circulating shear flow and lateral shear add constructively on one of
    % the box flanges regardless of force sign; peak flange shear is the sum of magnitudes.
    tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);

    % Total equivalent shear stress:
    tau_total = sqrt(tau_xy.^2 + tau_xz.^2);

    % Von Mises equivalent stress:
    sigma_vm = sqrt(sigma_xx_max.^2 + 3.0 * (tau_xy.^2 + tau_xz.^2));

    %% 4. Assemble Output Array & Structure
    stresses = [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm];

    if nargout >= 2
        stress_struct = struct();
        stress_struct.stresses     = stresses;
        stress_struct.sigma_axial  = sigma_axial;
        stress_struct.sigma_bend_y = sigma_bend_y;
        stress_struct.sigma_bend_z = sigma_bend_z;
        stress_struct.sigma_xx_max = sigma_xx_max;
        stress_struct.tau_xy       = tau_xy;
        stress_struct.tau_xz       = tau_xz;
        stress_struct.tau_total    = tau_total;
        stress_struct.sigma_vm     = sigma_vm;
        stress_struct.N            = N_arr;
        stress_struct.Vy           = Vy_arr;
        stress_struct.Vz           = Vz_arr;
        stress_struct.Tx           = Tx_arr;
        stress_struct.My           = My_arr;
        stress_struct.Mz           = Mz_arr;
        stress_struct.station_info = station_info;

        % Key metrics:
        stress_struct.max_vm_handle = max(sigma_vm(1:N_h));
        stress_struct.max_vm_boom   = max(sigma_vm(N_h+1:N_stations));
        stress_struct.max_vm_total  = max(sigma_vm);
    end
end
