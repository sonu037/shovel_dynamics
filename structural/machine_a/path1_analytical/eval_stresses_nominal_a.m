function [stresses, stress_struct] = eval_stresses_nominal_a(varargin)
%EVAL_STRESSES_NOMINAL_A Evaluates nominal cross-sectional stresses for Machine A.
%
%   PURPOSE:
%     Evaluates nominal normal stresses [sigma_axial, sigma_bend_y, sigma_bend_z],
%     shear stresses [tau_xy, tau_xz], and von Mises equivalent stress [sigma_vm]
%     at 22 discrete structural stations along the dipper handle (11 stations)
%     and boom (11 stations) for Machine A (P&H 2100BL Benchmark).
%
%   PROVENANCE & CITATIONS:
%     - Handle Dimensions: Frimpong et al. (2004, 2006), H_h = 0.70 m, B_h = 0.60 m, t_w = 32 mm
%     - Handle Section Properties: claims_structural.md (Rows 26-30), A_h = 0.079104 m^2,
%       Zzz_h = 0.015926 m^3, Zyy_h = 0.014731 m^3, Wt_h = 0.024283 m^3
%     - Boom Dimensions: Frimpong (2006), H_b = 1.20 m, B_b = 0.70 m, t_boom = 35 mm
%     - Boom Section Properties: claims_structural.md, A_boom_total = 0.2562 m^2,
%       Zzz_boom_total = 0.083507 m^3, Zyy_boom_total = 0.29926 m^3
%     - Material: ASTM A572 Grade 50 Standard Specification, sigma_y = 345 MPa
%
%   USAGE:
%     stresses = eval_stresses_nominal_a(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_a(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_a(q, F_dyn, P, include_grav)
%
%   INPUTS:
%     Option A (Direct Sectional Forces):
%       S            - [22 x 6] Sectional forces [N, V_y, V_z, T_x, M_y, M_z]
%       P            - [struct] Machine A parameters from params_machine_a() [optional]
%     Option B (Kinematic & Load Inputs):
%       q            - [2 x 1] Generalized coordinates [q_3; d_4]
%       F_dyn        - [5 x 1] Dynamic force vector [F_x; F_y; F_z; T_h; F_c]
%       P            - [struct] Machine A parameters
%       include_grav - [logical] Whether to include gravity (default: true)
%
%   OUTPUTS:
%     stresses      - [22 x 6] Array of nominal stresses at all 22 stations [Pa]:
%                     Columns: [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm]
%     stress_struct - [struct] Named stress arrays, coordinates, and station metadata
%
%   See also: TRANSFER_MATRIX_MACHINE_A, KT_NOTCH_SCALING_A, FEA_BEAM_MACHINE_A.

    %% 1. Parse Polymorphic Inputs
    if nargin >= 1 && ismatrix(varargin{1}) && all(size(varargin{1}) == [22, 6])
        % Option A: Called as eval_stresses_nominal_a(S, P)
        S = varargin{1};
        if nargin >= 2 && ~isempty(varargin{2})
            P = varargin{2};
        else
            P = params_machine_a();
        end
    else
        % Option B: Called as eval_stresses_nominal_a(q, F_dyn, P, include_grav)
        q = varargin{1};
        if nargin >= 2
            F_dyn = varargin{2};
        else
            F_dyn = zeros(5, 1);
        end
        if nargin >= 3 && ~isempty(varargin{3})
            P = varargin{3};
        else
            P = params_machine_a();
        end
        if nargin >= 4 && ~isempty(varargin{4})
            include_grav = varargin{4};
        else
            include_grav = true;
        end
        S = transfer_matrix_machine_a(q, F_dyn, P, include_grav);
    end

    %% 2. Sectional Cross-Section Properties Setup
    % Total 22 stations: 11 handle (indices 1:11) + 11 boom (indices 12:22)
    N_stations = 22;
    N_h = 11;
    N_b = 11;

    % Cross-sectional areas A [m^2]:
    % Handle: A_h = 0.079104 m^2 [P.A_h; Frimpong et al. 2004, 2006]
    % Boom:   A_b = 0.2562 m^2 [P.A_boom_total; Frimpong 2006]
    A_vec = [repmat(P.A_h, N_h, 1); repmat(P.A_boom_total, N_b, 1)];

    % In-plane bending section moduli Z_zz [m^3]:
    % Handle: Zzz_h = 0.015926 m^3 [P.Zzz_h; Frimpong et al. 2006]
    % Boom:   Zzz_b = 0.083507 m^3 [P.Zzz_boom_total; Frimpong 2006]
    Zzz_vec = [repmat(P.Zzz_h, N_h, 1); repmat(P.Zzz_boom_total, N_b, 1)];

    % Lateral bending section moduli Z_yy [m^3]:
    % Handle: Zyy_h = 0.014731 m^3 [P.Zyy_h; claims_structural.md]
    % Boom:   Twin box girders spaced at W_spread = 2.80 m stance:
    %         Iyy_total = 2*Iyy_single + 2*A_single*(W_spread/2)^2 = 0.5237 m^4
    %         Zyy_boom = Iyy_total / (W_spread/2 + B_b/2) = 0.5237 / 1.75 = 0.29926 m^3
    Zyy_boom = 0.29926; % [m^3] [Frimpong 2006, claims_structural.md]
    Zyy_vec = [repmat(P.Zyy_h, N_h, 1); repmat(Zyy_boom, N_b, 1)];

    % In-plane shear areas A_s,y [m^2] (vertical web plates carrying shear):
    % Handle: 2 webs * H_h * t_w = 2 * 0.70 * 0.032 = 0.0448 m^2 [Frimpong 2006]
    % Boom:   4 webs * H_b * t_boom = 4 * 1.20 * 0.035 = 0.1680 m^2 [Frimpong 2006]
    Asy_handle = 2.0 * P.H_h * P.t_w;       % [m^2] 0.0448 m^2
    Asy_boom   = 4.0 * P.H_b * P.t_boom;    % [m^2] 0.1680 m^2
    Asy_vec    = [repmat(Asy_handle, N_h, 1); repmat(Asy_boom, N_b, 1)];

    % Lateral shear areas A_s,z [m^2] (horizontal flange plates carrying shear):
    % Handle: 2 flanges * B_h * t_f = 2 * 0.60 * 0.032 = 0.0384 m^2 [Frimpong 2006]
    % Boom:   4 flanges * B_b * t_boom = 4 * 0.70 * 0.035 = 0.0980 m^2 [Frimpong 2006]
    Asz_handle = 2.0 * P.B_h * P.t_f;       % [m^2] 0.0384 m^2
    Asz_boom   = 4.0 * P.B_b * P.t_boom;    % [m^2] 0.0980 m^2
    Asz_vec    = [repmat(Asz_handle, N_h, 1); repmat(Asz_boom, N_b, 1)];

    % Torsional resistance moduli W_t [m^3]:
    % Handle: Wt_h = 0.024283 m^3 [P.Wt_h; Bredt thin-walled formula]
    % Boom:   Twin box girders: Wt_boom = 2 * (2 * Am * t_boom) = 0.1085 m^3 [Frimpong 2006]
    Wt_boom = 0.1085;                       % [m^3] [Frimpong 2006]
    Wt_vec  = [repmat(P.Wt_h, N_h, 1); repmat(Wt_boom, N_b, 1)];

    %% 3. Nominal Stress Recovery
    % Columns of S: [1:N, 2:V_y, 3:V_z, 4:T_x, 5:M_y, 6:M_z]
    N_arr  = S(:, 1);
    Vy_arr = S(:, 2);
    Vz_arr = S(:, 3);
    Tx_arr = S(:, 4);
    My_arr = S(:, 5);
    Mz_arr = S(:, 6);

    % Axial stress: sigma_axial = N / A
    sigma_axial = N_arr ./ A_vec;

    % In-plane bending stress: sigma_bend_z = M_z / Z_zz
    sigma_bend_z = Mz_arr ./ Zzz_vec;

    % Out-of-plane lateral bending stress: sigma_bend_y = M_y / Z_yy
    sigma_bend_y = My_arr ./ Zyy_vec;

    % Transverse in-plane shear stress: tau_xy = V_y / A_s,y
    tau_xy = Vy_arr ./ Asy_vec;

    % Lateral shear stress including St. Venant torsion: tau_xz = |V_z| / A_s,z + |T_x| / W_t
    % St. Venant circulating shear flow and lateral shear add constructively on one of
    % the two box-girder flanges regardless of force sign; peak flange shear is the sum of magnitudes.
    tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);

    % Maximum outer corner normal stress combining axial and bi-axial flexure:
    % sigma_norm_max = |sigma_axial| + |sigma_bend_z| + |sigma_bend_y|
    sigma_normal_max = abs(sigma_axial) + abs(sigma_bend_z) + abs(sigma_bend_y);

    % von Mises equivalent stress:
    % sigma_vm = sqrt(sigma_normal_max^2 + 3 * (tau_xy^2 + tau_xz^2))
    sigma_vm = sqrt(sigma_normal_max.^2 + 3.0 * (tau_xy.^2 + tau_xz.^2));

    % Assemble into [22 x 6] output array:
    stresses = [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm];

    %% 4. Structured Output Metadata
    if nargout >= 2
        stress_struct.sigma_axial      = sigma_axial;
        stress_struct.sigma_bend_y     = sigma_bend_y;
        stress_struct.sigma_bend_z     = sigma_bend_z;
        stress_struct.tau_xy           = tau_xy;
        stress_struct.tau_xz           = tau_xz;
        stress_struct.sigma_normal_max = sigma_normal_max;
        stress_struct.sigma_vm         = sigma_vm;
        stress_struct.sigma_yield      = P.sigma_yield; % [Pa] 345 MPa [ASTM A572]

        % Yield utilization ratio:
        stress_struct.utilization_vm   = sigma_vm / P.sigma_yield;

        % Coordinates and station labels:
        x_stations_h = linspace(0.0, P.L_handle_total, N_h)';
        s_stations_b = linspace(0.0, P.L_boom, N_b)';
        stress_struct.station_coords   = [x_stations_h; s_stations_b];
        stress_struct.member_id        = [repmat({'handle'}, N_h, 1); repmat({'boom'}, N_b, 1)];

        stress_struct.station_names = cell(N_stations, 1);
        for i = 1:N_h
            stress_struct.station_names{i} = sprintf('Handle-Stn-%02d (x=%.2fm)', i, x_stations_h(i));
        end
        for j = 1:N_b
            stress_struct.station_names{N_h + j} = sprintf('Boom-Stn-%02d (s=%.2fm)', j, s_stations_b(j));
        end
    end
end
