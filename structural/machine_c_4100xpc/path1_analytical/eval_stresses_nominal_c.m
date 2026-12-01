function [stresses, stress_struct] = eval_stresses_nominal_c(varargin)
%EVAL_STRESSES_NOMINAL_C Evaluates nominal cross-sectional stresses for Machine C (P&H 4100XPC).
%
%   PURPOSE:
%     Evaluates nominal normal stresses [sigma_axial, sigma_bend_y, sigma_bend_z],
%     shear stresses [tau_xy, tau_xz], and von Mises equivalent stress [sigma_vm]
%     at 22 discrete structural stations along the dipper handle (11 stations)
%     and boom (11 stations) for Machine C (P&H 4100XPC Reference Machine).
%
%   SPECIAL ULTRA-CLASS STRUCTURAL MECHANICS:
%     1. Constructive Flange Shear Magnitude Addition:
%        tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);
%        guarantees exact bilateral symmetry and invariant peak shear stress
%        regardless of cutting direction or side load sign.
%     2. Twin-Leg Handle Stresses:
%        Evaluates distinct outer-fiber normal stresses on the left and right legs:
%          sigma_left  = sigma_axial/2 + (M_left  / Z_leg) + (M_y / Z_yy)
%          sigma_right = sigma_axial/2 + (M_right / Z_leg) + (M_y / Z_yy)
%     3. Rear Torsion Box Shear:
%        Warping and St. Venant shear stress in the rear connecting box girder:
%          tau_rear_box = T_x / (2 * Am * t_box).
%
%   PROVENANCE & CITATIONS:
%     - Official Specification Brochure XS-3923-1 (Form 2AG-207)
%     - Assembly Procedure Manual XS-4222 (PDF408)
%     - ASTM A572 Grade 50 Standard Specification
%
%   USAGE:
%     stresses = eval_stresses_nominal_c(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_c(S, P)
%     [stresses, stress_struct] = eval_stresses_nominal_c(q, F_dyn, P, include_grav)
%
%   INPUTS:
%     Option A (Direct Sectional Forces):
%       S            - [22 x 6] Sectional forces [N, V_y, V_z, T_x, M_y, M_z]
%       P            - [struct] Machine C parameters from params_machine_c_4100xpc() [optional]
%     Option B (Kinematic & Load Inputs):
%       q            - [2 x 1] Generalized coordinates [q_3; d_4]
%       F_dyn        - [5 x 1] Dynamic force vector [F_x; F_y; F_z; T_h; F_c]
%       P            - [struct] Machine C parameters
%       include_grav - [logical] Whether to include gravity (default: true)
%
%   OUTPUTS:
%     stresses      - [22 x 6] Array of nominal stresses at all 22 stations [Pa]:
%                     Columns: [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm]
%     stress_struct - [struct] Named stress arrays, coordinates, twin-leg stresses, and metadata
%
%   See also: TRANSFER_MATRIX_MACHINE_C, KT_NOTCH_SCALING_C, FEA_BEAM_MACHINE_C.

    %% 1. Parse Polymorphic Inputs
    if nargin >= 1 && ismatrix(varargin{1}) && all(size(varargin{1}) == [22, 6])
        % Option A: Called as eval_stresses_nominal_c(S, P)
        S = varargin{1};
        if nargin >= 2 && ~isempty(varargin{2})
            P = varargin{2};
        else
            P = params_machine_c_4100xpc();
        end
        station_info = struct();
    else
        % Option B: Called as eval_stresses_nominal_c(q, F_dyn, P, include_grav)
        q = varargin{1};
        if nargin >= 2
            F_dyn = varargin{2};
        else
            F_dyn = zeros(5, 1);
        end
        if nargin >= 3 && ~isempty(varargin{3})
            P = varargin{3};
        else
            P = params_machine_c_4100xpc();
        end
        if nargin >= 4 && ~isempty(varargin{4})
            include_grav = varargin{4};
        else
            include_grav = true;
        end
        [S, ~, ~, station_info] = transfer_matrix_machine_c(q, F_dyn, P, include_grav);
    end

    %% 2. Sectional Cross-Section Properties Setup [XS-4222]
    % Total 22 stations: 11 handle (indices 1:11) + 11 boom (indices 12:22)
    N_stations = 22;
    N_h = 11;
    N_b = 11;

    % Cross-sectional areas A [m^2]:
    % Handle: A_h_total = 0.451759 m^2 (twin legs) [P.A_handle_total; XS-4222, p. 4]
    % Boom:   A_b_total = 0.407046 m^2 (twin girders) [P.A_boom_total; XS-4222, p. 4]
    A_vec = [repmat(P.A_handle_total, N_h, 1); repmat(P.A_boom_total, N_b, 1)];

    % In-plane bending section moduli Z_zz [m^3]:
    % Handle: Zzz_h = 0.074552 m^3 [P.Zzz_h_total; XS-4222, p. 4]
    % Boom:   Zzz_b = 0.128920 m^3 [P.Zzz_boom_total; XS-4222, p. 4]
    Zzz_vec = [repmat(P.Zzz_h_total, N_h, 1); repmat(P.Zzz_boom_total, N_b, 1)];

    % Lateral bending section moduli Z_yy [m^3]:
    % Handle: Zyy_h = 0.604250 m^3 (twin legs at 3.20 m spread) [P.Zyy_h_total; XS-4222, p. 4]
    % Boom:   Zyy_b = 0.732672 m^3 (twin girders at 4.242 m stance) [P.Zyy_boom_total; XS-4222, p. 4]
    Zyy_vec = [repmat(P.Zyy_h_total, N_h, 1); repmat(P.Zyy_boom_total, N_b, 1)];

    % In-plane shear areas A_s,y [m^2] (vertical web plates carrying shear):
    % Handle: 4 webs * H_leg * t = 4 * 0.950 * 0.045 = 0.1710 m^2 [P.Asy_handle; XS-4222, p. 4]
    % Boom:   4 webs * H_mid * t = 4 * 2.870 * 0.040 = 0.4592 m^2 [P.Asy_boom; XS-4222, p. 4]
    Asy_vec = [repmat(P.Asy_handle, N_h, 1); repmat(P.Asy_boom, N_b, 1)];

    % Lateral shear areas A_s,z [m^2] (horizontal flange plates carrying shear):
    % Handle: 4 flanges * B_leg * t = 4 * 0.700 * 0.045 = 0.1260 m^2 [P.Asz_handle; XS-4222, p. 4]
    % Boom:   4 flanges * B_girder * t = 4 * 0.900 * 0.040 = 0.1440 m^2 [P.Asz_boom; XS-4222, p. 4]
    Asz_vec = [repmat(P.Asz_handle, N_h, 1); repmat(P.Asz_boom, N_b, 1)];

    % Torsional resistance moduli W_t [m^3]:
    % Handle: Wt_h = 0.106700 m^3 [P.Wt_h_total; XS-4222, p. 4]
    % Boom:   Wt_b = 0.350000 m^3 [P.Wt_boom_total; XS-4222, p. 4]
    Wt_vec  = [repmat(P.Wt_h_total, N_h, 1); repmat(P.Wt_boom_total, N_b, 1)];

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

    % Lateral shear stress including St. Venant torsion:
    % Constructive flange shear magnitude addition:
    % tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);
    % St. Venant circulating shear flow and lateral shear add constructively on one of
    % the box-girder flanges regardless of force sign; peak flange shear is the sum of magnitudes.
    tau_xz = (abs(Vz_arr) ./ Asz_vec) + (abs(Tx_arr) ./ Wt_vec);

    % Maximum outer corner normal stress combining axial and bi-axial flexure:
    % sigma_norm_max = |sigma_axial| + |sigma_bend_z| + |sigma_bend_y|
    sigma_normal_max = abs(sigma_axial) + abs(sigma_bend_z) + abs(sigma_bend_y);

    % von Mises equivalent stress:
    % sigma_vm = sqrt(sigma_normal_max^2 + 3 * (tau_xy^2 + tau_xz^2))
    sigma_vm = sqrt(sigma_normal_max.^2 + 3.0 * (tau_xy.^2 + tau_xz.^2));

    % Assemble into [22 x 6] output array:
    stresses = [sigma_axial, sigma_bend_y, sigma_bend_z, tau_xy, tau_xz, sigma_vm];

    %% 4. Structured Output Metadata & Twin-Leg Stresses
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

        % Twin-Leg Differential Bending Stresses for Dipper Handle (Stations 1:11):
        % Z_leg = Izz_h_leg / (H_h_leg / 2) = 0.017706 / 0.475 = 0.037276 m^3 per leg
        Z_leg = P.Izz_h_leg / (P.H_h_leg / 2.0);
        if isfield(station_info, 'x_saddle')
            x_saddle = station_info.x_saddle;
        elseif exist('q', 'var') && numel(q) >= 2
            x_saddle = P.x_bail_geom - (q(2) + P.x_ref);
        else
            x_saddle = 0.0;
        end
        delta_M_handle = (Tx_arr(1:N_h) .* max(0.0, x_stations_h - x_saddle)) / P.W_legs;
        M_left_handle  = 0.5 * Mz_arr(1:N_h) + delta_M_handle;
        M_right_handle = 0.5 * Mz_arr(1:N_h) - delta_M_handle;

        stress_struct.delta_M_handle   = delta_M_handle;
        stress_struct.M_left_handle    = M_left_handle;
        stress_struct.M_right_handle   = M_right_handle;

        % Outer-fiber normal stress per leg:
        stress_struct.sigma_left_leg   = abs(sigma_axial(1:N_h)) + abs(M_left_handle / Z_leg) + abs(sigma_bend_y(1:N_h));
        stress_struct.sigma_right_leg  = abs(sigma_axial(1:N_h)) + abs(M_right_handle / Z_leg) + abs(sigma_bend_y(1:N_h));

        % Rear Torsion Box Warping Shear Stress:
        stress_struct.tau_rear_box     = Tx_arr(1:N_h) / (2.0 * P.Am_rear_box * P.t_rear_box);
    end
end
