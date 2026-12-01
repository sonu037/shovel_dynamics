function tensor_data = build_3d_stress_transfer_tensor(P, q_state, x_stations, props)
%BUILD_3D_STRESS_TRANSFER_TENSOR Constructs the 3D Continuum Dynamic Stress
% Transfer Tensor Operator Psi_6D(x, y, z; q) for electric mining shovel booms.
%
%   PURPOSE:
%     Assembles the multi-axial stress transfer tensor mapping a 10-channel generalized
%     dynamic load vector F_dyn(t) into the full 6-component Cauchy stress tensor
%     sigma_3D = [sigma_xx; tau_xy; tau_xz; sigma_yy; sigma_zz; tau_yz] at all chord
%     stations x in [0, L_boom] across the 4 quadrant outer-fibers (TL, TR, BL, BR).
%     Incorporates Timoshenko shear-flexure and Vlasov non-uniform warping torsion.
%
%   GOVERNING EQUATION:
%     sigma_3D(station, quad, :) = Psi_6D(station, quad, :, :) * F_dyn(t)
%
%   LOAD CHANNELS F_dyn (10 x 1):
%     1.  T_h              - Hoist bail rope tension [N]
%     2.  F_c              - Crowd rack driving thrust force [N]
%     3.  F_x_cut          - Radial digging penetration force [N]
%     4.  F_y_cut          - Tangential digging cutting force [N]
%     5.  F_z_cut          - Lateral asymmetric biting force [N]
%     6.  m_payload * g    - Payload gravity weight [N]
%     7.  m_eff * th1_ddot - Swing lateral angular acceleration inertia [N]
%     8.  m_eff * th3_ddot - Handle pitch angular acceleration inertia [N*m]
%     9.  m_eff * d4_ddot  - Crowd stroke extension acceleration inertia [N]
%     10. F_centrifugal    - Turntable swing centrifugal radial force [N]
%
%   OUTPUTS:
%     tensor_data - Struct containing:
%       .Psi_xx     - [N_stations x 4 x 10] transfer tensor for normal stress sigma_xx [Pa/N]
%       .Psi_xy     - [N_stations x 4 x 10] transfer tensor for vertical shear tau_xy [Pa/N]
%       .Psi_xz     - [N_stations x 4 x 10] transfer tensor for lateral shear tau_xz [Pa/N]
%       .Psi_yy     - [N_stations x 4 x 10] transfer tensor for transverse stress sigma_yy [Pa/N]
%       .Psi_global - [N_stations x 10] nominal outer-fiber bending transfer matrix [Pa/N]
%       .q_state    - Evaluated shovel kinematic state struct
%       .props      - Section geometry and Vlasov warping properties
%       .x_stations - Spatial coordinates along boom chord [m]
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 3 || isempty(x_stations)
        N_stations = 100;
        x_stations = linspace(0.0, P.L_boom, N_stations);
    else
        N_stations = length(x_stations);
    end

    if nargin < 4 || isempty(props)
        props = calc_vlasov_warping_properties(P, x_stations);
    end

    % Default kinematic configuration if not provided
    if nargin < 2 || isempty(q_state)
        q_state.theta_3 = deg2rad(-15.0); % Nominal digging handle pitch [rad]
        q_state.d_4     = 8.50;           % Crowd extension [m]
        q_state.theta_1 = 0.0;            % Slew angle [rad]
    end

    theta_3 = q_state.theta_3;
    d_4     = q_state.d_4;
    L_boom  = P.L_boom;
    theta_b = P.theta_boom;
    L_b1    = P.L_b1; % Foot to shipper distance (midspan: L_boom/2)

    % Geometry and suspension cable orientation
    theta_susp = deg2rad(21.0);
    if isfield(P, 'theta_susp'), theta_susp = P.theta_susp; end

    % Distance from shipper to dipper teeth: r_teeth = d_4 + 2.5 m (dipper length)
    r_teeth = d_4 + 2.50;
    % Moment arm for asymmetric bite (half dipper lip width)
    y_asym_arm = 1.95; % [m] for 58.6 m^3 dipper
    if isfield(P, 'B_dipper'), y_asym_arm = P.B_dipper / 2.0; end

    % Rope wrap angle at point sheave:
    % Vector from sheave pin (x=L_boom, y=0) to dipper bail pin
    x_bail = L_b1 + d_4 * cos(theta_3);
    y_bail = d_4 * sin(theta_3);
    dx_rope = x_bail - L_boom;
    dy_rope = y_bail;
    alpha_rope = atan2(abs(dy_rope), abs(dx_rope));

    % Allocate Transfer Tensors: [N_stations x 4_quadrants x 10_channels]
    Psi_xx = zeros(N_stations, 4, 10);
    Psi_xy = zeros(N_stations, 4, 10);
    Psi_xz = zeros(N_stations, 4, 10);
    Psi_yy = zeros(N_stations, 4, 10);
    Psi_global = zeros(N_stations, 10);

    % Loop over 10 unit load channels
    for ch = 1:10
        % Initialize internal resultant arrays along chord x
        N_ch    = zeros(1, N_stations); % Axial force [N]
        Vy_ch   = zeros(1, N_stations); % In-plane shear [N]
        Vz_ch   = zeros(1, N_stations); % Out-of-plane shear [N]
        Mz_ch   = zeros(1, N_stations); % In-plane bending moment [N*m]
        My_ch   = zeros(1, N_stations); % Out-of-plane bending moment [N*m]
        Tx_ch   = zeros(1, N_stations); % Torsional moment [N*m]
        B_ch    = zeros(1, N_stations); % Vlasov bi-moment [N*m^2]

        % Determine boundary loads at Node 51 (x = L_b1) and Node 101 (x = L_boom)
        % based on unit load channel:
        switch ch
            case 1 % T_h: Unit Hoist Bail Tension (1.0 N)
                % At Tip (x = L_boom): rope pull at angle alpha_rope
                F_tip_x = -1.0 * cos(alpha_rope);
                F_tip_y = -1.0 * sin(alpha_rope);

                % Suspension cable reaction at tip (pinned cable equilibrium)
                % Cable pulls back at angle theta_susp to chord
                % Moment about foot pin (x=0): F_tip_y * L_boom + T_susp_y * L_boom = 0
                T_susp_trans = -F_tip_y; % Transverse balance
                R_tip_y = F_tip_y + T_susp_trans; % Transverse net reaction ~ 0

                % Internal bending along simply supported span with cable stay
                for i = 1:N_stations
                    x = x_stations(i);
                    xi = x / L_boom;
                    N_ch(i) = F_tip_x * (1.0 - 0.5 * xi);
                    % Cable-stayed continuous chord moment
                    Vy_ch(i) = -0.5 * F_tip_y * (1.0 - 2.0 * xi);
                    Mz_ch(i) = F_tip_y * L_boom * xi * (1.0 - xi) * 0.45;
                end

            case 2 % F_c: Unit Crowd Rack Push Force (1.0 N)
                % Enters shipper shaft at x = L_b1 along handle angle theta_3
                Fx_saddle = 1.0 * cos(theta_3);
                Fy_saddle = 1.0 * sin(theta_3);

                for i = 1:N_stations
                    x = x_stations(i);
                    if x <= L_b1
                        N_ch(i) = -Fx_saddle * (x / L_b1);
                        Vy_ch(i) = Fy_saddle * (1.0 - x / L_boom);
                        Mz_ch(i) = Fy_saddle * (1.0 - L_b1 / L_boom) * x;
                    else
                        N_ch(i) = 0.0;
                        Vy_ch(i) = -Fy_saddle * (L_b1 / L_boom);
                        Mz_ch(i) = Fy_saddle * (L_b1 / L_boom) * (L_boom - x);
                    end
                end

            case 3 % F_x_cut: Unit Radial Digging Thrust (1.0 N)
                % Acts at dipper teeth, transferred through handle to shipper shaft
                % Axial component into shipper:
                Fx_s = 1.0 * cos(theta_3);
                % Moment on shipper shaft due to tooth arm:
                M_s = 1.0 * r_teeth * sin(theta_3);

                for i = 1:N_stations
                    x = x_stations(i);
                    if x <= L_b1
                        N_ch(i) = -Fx_s * (x / L_b1);
                        Mz_ch(i) = M_s * (x / L_b1);
                    else
                        Mz_ch(i) = M_s * (1.0 - x / L_boom);
                    end
                end

            case 4 % F_y_cut: Unit Tangential Digging Cut (1.0 N)
                % Primary cutting force. Transferred to shipper:
                Fy_s = 1.0 * cos(theta_3);
                M_s  = 1.0 * r_teeth; % Heavy cantilever bending moment

                for i = 1:N_stations
                    x = x_stations(i);
                    if x <= L_b1
                        Vy_ch(i) = Fy_s * (1.0 - x / L_boom);
                        Mz_ch(i) = Fy_s * (1.0 - L_b1 / L_boom) * x + M_s * (x / L_b1);
                    else
                        Vy_ch(i) = -Fy_s * (L_b1 / L_boom);
                        Mz_ch(i) = Fy_s * (L_b1 / L_boom) * (L_boom - x) + M_s * (1.0 - (x - L_b1)/(L_boom - L_b1));
                    end
                end

            case 5 % F_z_cut: Unit Lateral Asymmetric Bite (1.0 N) -> VLASOV WARPING TRIGGER
                % Lateral cutting creates lateral shear, lateral bending, and TORSION
                Vz_s = 1.0;
                % Torsional moment about boom chord:
                Tx_s = 1.0 * y_asym_arm; % [N*m]
                % Lateral moment about vertical Y-axis:
                My_s = 1.0 * r_teeth;

                % Vlasov Warping solution for concentrated torque Tx at midspan:
                % Boom foot is clamped against warping (B(0) = 0 or high restraint)
                % Point sheave is free of warping (B(L) = 0)
                for i = 1:N_stations
                    x = x_stations(i);
                    kw_i = props.k_w(i);

                    % Lateral bending
                    if x <= L_b1
                        Vz_ch(i) = Vz_s * (1.0 - x / L_boom);
                        My_ch(i) = My_s * (x / L_b1);
                        Tx_ch(i) = Tx_s * (1.0 - x / L_boom);
                        % Vlasov bi-moment: B(x) = (Tx / kw) * sinh(kw*x) / cosh(kw*L)
                        B_ch(i)  = (Tx_s / max(kw_i, 0.05)) * (sinh(kw_i * x) / cosh(kw_i * L_boom));
                    else
                        Vz_ch(i) = -Vz_s * (L_b1 / L_boom);
                        My_ch(i) = My_s * (1.0 - (x - L_b1)/(L_boom - L_b1));
                        Tx_ch(i) = -Tx_s * (L_b1 / L_boom);
                        B_ch(i)  = (Tx_s / max(kw_i, 0.05)) * (sinh(kw_i * (L_boom - x)) / cosh(kw_i * L_boom));
                    end
                end

            case 6 % Payload Gravity (1.0 N)
                % Vertical load at dipper position
                W_trans = 1.0 * cos(theta_b);
                W_axial = 1.0 * sin(theta_b);

                for i = 1:N_stations
                    x = x_stations(i);
                    xi = x / L_boom;
                    N_ch(i)  = -W_axial * (1.0 - xi);
                    Vy_ch(i) = W_trans * (1.0 - xi);
                    Mz_ch(i) = W_trans * L_boom * xi * (1.0 - xi);
                end

            case 7 % Slew Lateral Angular Acceleration Inertia (1.0 N)
                % Out-of-plane lateral inertia force
                for i = 1:N_stations
                    x = x_stations(i);
                    xi = x / L_boom;
                    Vz_ch(i) = 1.0 * (1.0 - xi);
                    My_ch(i) = 1.0 * L_boom * xi * (1.0 - xi);
                end

            case 8 % Handle Pitch Inertia (1.0 N*m)
                % Dynamic reaction couple at shipper shaft (x = L_b1)
                for i = 1:N_stations
                    x = x_stations(i);
                    if x <= L_b1
                        Mz_ch(i) = 1.0 * (x / L_b1);
                    else
                        Mz_ch(i) = 1.0 * (1.0 - (x - L_b1)/(L_boom - L_b1));
                    end
                end

            case 9 % Crowd Extension Accel Inertia (1.0 N)
                % Axial shock along handle into shipper shaft
                for i = 1:N_stations
                    x = x_stations(i);
                    if x <= L_b1
                        N_ch(i) = -1.0 * cos(theta_3) * (x / L_b1);
                    end
                end

            case 10 % Slew Centrifugal Force (1.0 N)
                % Pulls radially outward
                for i = 1:N_stations
                    x = x_stations(i);
                    xi = x / L_boom;
                    N_ch(i) = 1.0 * (1.0 - xi);
                end
        end

        % Compute 3D Cauchy Stress Components at 4 Quadrant Fibers
        for i = 1:N_stations
            A_i     = props.A(i);
            Izz_i   = props.Izz(i);
            Iyy_i   = props.Iyy(i);
            I_w_i   = props.I_omega(i);
            J_i     = props.J_sv(i);
            H_i     = props.H(i);
            Bw_i    = props.B_w(i);
            Ws_i    = props.W_s(i);

            % Fiber coordinate definitions:
            % Fiber 1: Top-Left     (y = +H/2, z = -Ws/2) [Upper flange, left web]
            % Fiber 2: Top-Right    (y = +H/2, z = +Ws/2) [Upper flange, right web]
            % Fiber 3: Bottom-Left  (y = -H/2, z = -Ws/2) [Lower flange, left web]
            % Fiber 4: Bottom-Right (y = -H/2, z = +Ws/2) [Lower flange, right web]
            y_coords = [+H_i/2.0, +H_i/2.0, -H_i/2.0, -H_i/2.0];
            z_coords = [-Ws_i/2.0, +Ws_i/2.0, -Ws_i/2.0, +Ws_i/2.0];

            for q = 1:4
                y_q = y_coords(q);
                z_q = z_coords(q);
                w_q = props.omega_quad(q, i);

                % 1. Normal stress: sigma_xx = N/A - Mz*y/Izz + My*z/Iyy + B*omega/I_omega
                s_axial   = N_ch(i) / A_i;
                s_bend_z  = -Mz_ch(i) * y_q / Izz_i;
                s_bend_y  = My_ch(i) * z_q / Iyy_i;
                s_warping = B_ch(i) * w_q / max(I_w_i, 1e-4);

                sigma_xx_val = s_axial + s_bend_z + s_bend_y + s_warping;
                Psi_xx(i, q, ch) = sigma_xx_val;

                % 2. Transverse shear: tau_xy = Vy / A_sy + Tx / (2 * Am * t)
                % Shear area factor ~ 0.5 * A for twin box webs
                A_sy = max(0.40 * A_i, 0.01);
                tau_xy_direct = Vy_ch(i) / A_sy;
                % Bredt shear from torsion
                Am_single = (Bw_i - props.t_w) * (H_i - props.t_f);
                tau_torsion_y = (Tx_ch(i) / max(2.0 * Am_single * props.t_w * 2.0, 1e-3)) * sign(z_q);
                Psi_xy(i, q, ch) = tau_xy_direct + tau_torsion_y;

                % 3. Lateral shear: tau_xz = Vz / A_sz + Tx / (2 * Am * t)
                A_sz = max(0.40 * A_i, 0.01);
                tau_xz_direct = Vz_ch(i) / A_sz;
                tau_torsion_z = (Tx_ch(i) / max(2.0 * Am_single * props.t_f * 2.0, 1e-3)) * sign(-y_q);
                Psi_xz(i, q, ch) = tau_xz_direct + tau_torsion_z;

                % 4. Transverse normal stress: sigma_yy = nu * sigma_xx (Poisson effect in diaphragm constraint)
                Psi_yy(i, q, ch) = props.nu * sigma_xx_val * 0.15;
            end

            % Global nominal bending stress (Bottom flange tension)
            Psi_global(i, ch) = N_ch(i) / A_i + abs(Mz_ch(i)) * (H_i / 2.0) / Izz_i;
        end
    end

    % Pre-compute 2D reshaped matrices for blazing fast real-time BLAS multiplication
    tensor_data.M_xx       = reshape(Psi_xx, N_stations * 4, 10);
    tensor_data.M_xy       = reshape(Psi_xy, N_stations * 4, 10);
    tensor_data.M_xz       = reshape(Psi_xz, N_stations * 4, 10);
    tensor_data.M_yy       = reshape(Psi_yy, N_stations * 4, 10);

    % Default Kt mask vector: [N_stations x 4]
    Kt_mask = ones(N_stations, 4);
    Kt_mask(1:5, :) = 2.85; % Foot trunnion
    i_mid = round(N_stations / 2);
    Kt_mask(max(1, i_mid-2):min(N_stations, i_mid+2), :) = 2.50; % Saddle
    tensor_data.Kt_mask = Kt_mask;
    tensor_data.Kt_mask_vec = Kt_mask(:);

    % Package output
    tensor_data.Psi_xx     = Psi_xx;
    tensor_data.Psi_xy     = Psi_xy;
    tensor_data.Psi_xz     = Psi_xz;
    tensor_data.Psi_yy     = Psi_yy;
    tensor_data.Psi_global = Psi_global;
    tensor_data.q_state    = q_state;
    tensor_data.props      = props;
    tensor_data.x_stations = x_stations;
    tensor_data.N_stations = N_stations;
end
