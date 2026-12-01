function props = calc_vlasov_warping_properties(P, x_stations)
%CALC_VLASOV_WARPING_PROPERTIES Computes cross-sectional geometry,
% Saint-Venant torsional stiffness, and Vlasov non-uniform warping constants
% for electric mining shovel twin-box boom girders.
%
%   PURPOSE:
%     Evaluates cross-sectional area, moments of inertia, Bredt torsional constant,
%     and Vlasov warping resistance (sectoral coordinate omega, warping constant I_omega,
%     and warping parameter k_w) along the boom chord length x in [0, L_boom].
%     Incorporates fish-belly depth taper H(x) and stance spread W_s(x).
%
%   THEORY:
%     In twin-box shovel booms subjected to asymmetric torsion (ST-03 corner-tooth bite),
%     the twisting moment T_x(x) is resisted by:
%       1. Saint-Venant pure circulation shear in the closed box walls (T_sv = G * J * dtheta/dx).
%       2. Vlasov differential warping bending of the twin girders (T_w = -E * I_omega * d3theta/dx3).
%     The governing differential equation for torsional rotation theta_x(x) is:
%       E * I_omega * theta_x''''(x) - G * J * theta_x''(x) = m_t(x)
%     where the warping characteristic parameter is:
%       k_w = sqrt(G * J / (E * I_omega))
%
%   INPUTS:
%     P          - Machine parameter structure (e.g. from params_option_1c_machine_c)
%     x_stations - 1xN vector of chord positions [m] (default: 100 stations)
%
%   OUTPUTS:
%     props - Struct containing:
%       .x          - Station positions [m]
%       .H          - Outer girder depth [m]
%       .B_w        - Outer girder width [m]
%       .W_s        - Transverse center-to-center stance spacing [m]
%       .A          - Total cross-sectional area (both girders) [m^2]
%       .Izz        - Total in-plane vertical bending moment of inertia [m^4]
%       .Iyy        - Total out-of-plane lateral bending moment of inertia [m^4]
%       .J_sv       - Total Saint-Venant torsional constant [m^4]
%       .I_omega    - Sectoral warping constant [m^6]
%       .k_w        - Warping decay parameter [1/m]
%       .omega_quad - 4xN matrix of sectoral coordinates at the 4 quadrant corners [m^2]
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 2 || isempty(x_stations)
        N_stations = 100;
        x_stations = linspace(0.0, P.L_boom, N_stations);
    else
        N_stations = length(x_stations);
    end

    L_boom = P.L_boom;
    if isfield(P, 'E')
        E = P.E;
    elseif isfield(P, 'E_steel')
        E = P.E_steel;
    else
        E = 205.0e9;
    end

    if isfield(P, 'nu')
        nu = P.nu;
    elseif isfield(P, 'nu_steel')
        nu = P.nu_steel;
    else
        nu = 0.30;
    end
    G = E / (2.0 * (1.0 + nu));

    % Wall thicknesses
    if isfield(P, 't_boom')
        t_f = P.t_boom; % Flange thickness [m]
        t_w = P.t_boom; % Web thickness [m]
    else
        t_f = 0.040;
        t_w = 0.040;
    end

    % Girder width (flange width per box)
    if isfield(P, 'B_b_girder')
        b_box = P.B_b_girder;
    else
        b_box = 0.900;
    end

    % Foot spread vs tip spread (taper in stance width W_s)
    W_foot = P.W_spread; % e.g. 4.242 m
    W_tip  = 2.400;      % Spacing at point sheaves [m]
    if isfield(P, 'W_tip'), W_tip = P.W_tip; end

    % Pre-allocate arrays
    H_arr       = zeros(1, N_stations);
    B_arr       = b_box * ones(1, N_stations);
    W_s_arr     = zeros(1, N_stations);
    A_arr       = zeros(1, N_stations);
    Izz_arr     = zeros(1, N_stations);
    Iyy_arr     = zeros(1, N_stations);
    J_sv_arr    = zeros(1, N_stations);
    I_omega_arr = zeros(1, N_stations);
    k_w_arr     = zeros(1, N_stations);
    omega_quad  = zeros(4, N_stations); % Row 1: TL, Row 2: TR, Row 3: BL, Row 4: BR

    % Fish-belly profile parameters
    H_mid = P.H_boom_mid; % e.g. 2.870 m
    H_end = P.H_b_ends;   % e.g. 1.600 m
    Delta_H = H_mid - H_end;

    for i = 1:N_stations
        x = x_stations(i);
        xi = x / L_boom;

        % Parabolic fish-belly depth: H(x) = H_end + 4 * Delta_H * xi * (1 - xi)
        H_i = H_end + 4.0 * Delta_H * xi * (1.0 - xi);
        H_arr(i) = H_i;

        % Linear stance taper from foot to tip
        W_si = W_foot - (W_foot - W_tip) * xi;
        W_s_arr(i) = W_si;

        % Dimensions of single box
        b_i = b_box;
        h_i = H_i;

        % Single box area and moments of inertia
        % Outer: b_i x h_i, Inner: (b_i - 2*t_w) x (h_i - 2*t_f)
        b_in = max(b_i - 2.0 * t_w, 0.05);
        h_in = max(h_i - 2.0 * t_f, 0.05);

        A_single = b_i * h_i - b_in * h_in;
        Izz_single = (b_i * h_i^3 - b_in * h_in^3) / 12.0;
        Iyy_single = (h_i * b_i^3 - h_in * b_in^3) / 12.0;

        % Total properties for twin-box (2 girders spaced W_si apart)
        A_tot = 2.0 * A_single;
        Izz_tot = 2.0 * Izz_single; % Bending about horizontal Z-axis
        % Parallel axis theorem for lateral bending about vertical Y-axis:
        Iyy_tot = 2.0 * (Iyy_single + A_single * (W_si / 2.0)^2);

        % Saint-Venant torsional constant per box (Bredt's formula for thin-walled box)
        Am = (b_i - t_w) * (h_i - t_f); % Enclosed mean area
        perim_int = 2.0 * (b_i - t_w) / t_f + 2.0 * (h_i - t_f) / t_w;
        J_single = 4.0 * (Am^2) / perim_int;

        % Total Saint-Venant torsional rigidity of twin-box assembly
        J_tot = 2.0 * J_single;

        % Vlasov Warping Constant (I_omega)
        % For twin-box girders, dominant warping is differential vertical bending of the two boxes:
        % As the boom twists, box 1 deflects up by (W_s/2)*theta, box 2 down by -(W_s/2)*theta.
        % Warping stiffness: E * I_omega = 2 * (E * Izz_single) * (W_si / 2)^2 = E * Izz_single * (W_si^2 / 2)
        I_omega_i = Izz_single * (W_si^2) / 2.0;

        % Warping characteristic parameter k_w [1/m]
        k_w_i = sqrt((G * J_tot) / max(E * I_omega_i, 1.0));

        % Sectoral coordinate omega at the 4 quadrant corners of the twin-box assembly:
        % Omega represents the axial warping displacement per unit rate of twist: u_w = -omega * (dtheta/dx)
        % For differential bending of twin girders: omega = (W_si / 2) * y
        % Corner y-coordinates: y = +/- H_i / 2
        y_top = +H_i / 2.0;
        y_bot = -H_i / 2.0;
        z_left  = -W_si / 2.0;
        z_right = +W_si / 2.0;

        % Row 1: Top-Left (y_top, z_left)
        omega_quad(1, i) = z_left * y_top;
        % Row 2: Top-Right (y_top, z_right)
        omega_quad(2, i) = z_right * y_top;
        % Row 3: Bottom-Left (y_bot, z_left)
        omega_quad(3, i) = z_left * y_bot;
        % Row 4: Bottom-Right (y_bot, z_right)
        omega_quad(4, i) = z_right * y_bot;

        % Store values
        A_arr(i)       = A_tot;
        Izz_arr(i)     = Izz_tot;
        Iyy_arr(i)     = Iyy_tot;
        J_sv_arr(i)    = J_tot;
        I_omega_arr(i) = I_omega_i;
        k_w_arr(i)     = k_w_i;
    end

    % Package output struct
    props.x          = x_stations;
    props.H          = H_arr;
    props.B_w        = B_arr;
    props.W_s        = W_s_arr;
    props.A          = A_arr;
    props.Izz        = Izz_arr;
    props.Iyy        = Iyy_arr;
    props.J_sv       = J_sv_arr;
    props.I_omega    = I_omega_arr;
    props.k_w        = k_w_arr;
    props.omega_quad = omega_quad;
    props.G          = G;
    props.E          = E;
    props.nu         = nu;
    props.t_f        = t_f;
    props.t_w        = t_w;
    props.L_boom     = L_boom;
end
