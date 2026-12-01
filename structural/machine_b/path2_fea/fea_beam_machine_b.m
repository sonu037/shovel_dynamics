function [S_fea, u_nodes, R_reactions, fea_model] = fea_beam_machine_b(q, F_dyn, P, include_grav)
%FEA_BEAM_MACHINE_B Parametric 3D Timoshenko frame model with geometric stiffness Kg(P) for Machine B (TZ WK-20).
%
%   PURPOSE:
%     Solves the structural frame mechanics of Machine B (Taiyuan Heavy Industry
%     TZ WK-20 Electric Mining Rope Shovel, 20 m^3, deployed at NCL Amlohri Opencast Project)
%     using native MATLAB 3D Timoshenko beam/frame elements with transverse
%     shear flexibility (kappa*G*A) and geometric stiffness matrix Kg(P).
%
%     Incorporates:
%     1) Second-Order Beam-Column Amplification:
%        Under longitudinal axial compression thrust from head sheaves and
%        suspension bridge strands, geometric stiffness Kg(P) softens the
%        transverse stiffness of the boom chords, amplifying bending deflections and stresses.
%     2) Dipper Handle:
%        10 Timoshenko elements (11 nodes from x = 0 to 15.50 m) guided at saddle block.
%     3) Boom Girder:
%        10 Timoshenko elements (11 nodes from s = 0 to 21.50 m) pinned at boom foot
%        trunnions and restrained by suspension bridge strands.
%     4) Zero Undefined Variables & Downward Shipper Gravity Transmission.
%
%   RULE V28 ZERO-BORROWING INVARIANT:
%     Parameters in this model trace EXCLUSIVELY to certified OEM documents,
%     NCL Amlohri field visit nameplates, and explicit standards.
%     Zero parameters are borrowed from Machine A or Machine C.
%
%   PROVENANCE & CITATIONS:
%     - Multibody & Inertial: OEM Tech Specs Table 1 & Study Notebook Ch 6 (Md = 56,500 kg)
%     - Kinematic Geometry: OEM Tech Specs General Dimensions (L_boom = 21.50 m, L_h = 15.50 m)
%     - Przemieniecki (1968), Theory of Matrix Structural Analysis (Geometric Stiffness)
%     - Cook, Malkus, Plesha & Witt (2002), Concepts and Applications of FEA
%     - Cowper (1966), The Shear Coefficient in Timoshenko's Beam Theory
%
%   INPUTS:
%     q            - [2 x 1] Generalized coordinates [q_3; d_4] [rad, m]
%     F_dyn        - [5 x 1] Dynamic force vector [F_x; F_y; F_z; T_h; F_c] [N]
%     P            - [struct] Machine B parameters from params_machine_b() [optional]
%     include_grav - [logical] Whether to include self-weight (default: true)
%
%   OUTPUTS:
%     S_fea        - [22 x 6] Internal sectional forces at 22 stations [N, N*m]:
%                    Columns: [N, V_y, V_z, T_x, M_y, M_z]
%     u_nodes      - [22 x 6] Nodal displacements and rotations [m, rad]
%     R_reactions  - [struct] Reaction force vectors at boom foot and suspension cable
%     fea_model    - [struct] Global stiffness matrix, Kg, and nodal coordinates
%
%   See also: TRANSFER_MATRIX_MACHINE_B, EVAL_STRESSES_NOMINAL_B, KT_NOTCH_SCALING_B, STRUCT_B_CONFIG.

    %% 1. Parameter Setup
    if nargin < 3 || isempty(P)
        P = params_machine_b();
    end
    if nargin < 4 || isempty(include_grav)
        include_grav = true;
    end
    if nargin < 2 || isempty(F_dyn)
        F_dyn = zeros(5, 1);
    else
        F_dyn = F_dyn(:);
    end

    q_3 = q(1);                          % [rad] Handle pitch angle from horizontal
    d_4 = q(2);                          % [m] Crowd stroke extension

    % Geometry & Section Constants [OEM Tech Specs, Study Notebook Ch 6]:
    L_boom       = P.L_boom_span;        % [m] 21.50 m boom total span [V: Ch 6 / GA Drawing]
    theta_boom   = P.theta_boom;         % [rad] 45.0 deg inclination [V: OEM Tech Specs]
    L_b1         = P.L_b1;               % [m] 10.25 m shipper shaft station [V: Ch 6]
    R_sheave     = P.R_sheave;           % [m] 1.085 m sheave pitch radius (D = 2.17 m) [V: OEM Specs]
    L_h          = P.L_handle_total;     % [m] 15.50 m handle girder length [V: Ch 6]
    x_ref        = P.x_ref;              % [m] 1.50 m datum offset
    x_bail_geom  = P.x_bail_geom;        % [m] 13.50 m bail pin location [V: Ch 6]
    y_tooth      = P.y_tooth;            % [m] 1.25 m corner tooth lever arm [D]
    theta_drum   = P.theta_drum;         % [rad] 62.0 deg hoist drum deck angle [Ch 7]
    theta_susp   = P.theta_susp;         % [rad] 25.0 deg suspension bridge angle [Ch 6]

    % Cross-Section & Material Properties [GB/T 1591, GB/T 16270]:
    E_steel      = P.E;                  % [Pa] 206.0e9 Pa [GB/T 1591]
    G_steel      = P.G;                  % [Pa] 79.23e9 Pa [GB/T 1591]
    rho_steel    = P.rho_steel;          % [kg/m^3] 7,850 kg/m^3
    g_acc        = P.g;                  % [m/s^2] 9.80665 m/s^2

    % Handle Box Girder:
    A_h          = P.A_handle_total;     % [m^2] 0.1287 m^2 [params_machine_b]
    Izz_h        = P.Izz_h_total;        % [m^4] 0.016271 m^4
    Iyy_h        = P.Iyy_h_total;        % [m^4] 0.014264 m^4
    J_h          = P.J_h_total;          % [m^4] 0.021127 m^4
    kappa_y_h    = P.kappa_y_h;          % [-] 0.450 Cowper box shear coefficient
    kappa_z_h    = P.kappa_z_h;          % [-] 0.400 Cowper box shear coefficient

    % Boom Twin Box Girders:
    A_b          = P.A_boom_total;       % [m^2] 0.2904 m^2
    Izz_b        = P.Izz_boom_total;     % [m^4] 0.09262 m^4
    Iyy_b        = P.Iyy_boom_total;     % [m^4] 0.9735 m^4
    J_b          = P.J_boom_total;       % [m^4] 0.070 m^4
    kappa_y_b    = P.kappa_y_b;          % [-] 0.450 Cowper boom shear coefficient
    kappa_z_b    = P.kappa_z_b;          % [-] 0.350 Cowper boom shear coefficient

    %% 2. Nodal Discretization
    N_h = 11;
    x_nodes_h = linspace(0.0, L_h, N_h)'; % [m] 11 handle nodes
    N_b = 11;
    s_nodes_b = linspace(0.0, L_boom, N_b)'; % [m] 11 boom nodes

    N_nodes = N_h + N_b;                 % 22 nodes total

    % Saddle position along handle:
    s_bail = d_4 + x_ref;                % [m] Distance from shipper shaft to bail pin
    x_saddle = x_bail_geom - s_bail;     % [m] Saddle pivot along handle

    % Geometry vectors:
    p_shipper = [L_b1 * cos(theta_boom); L_b1 * sin(theta_boom); 0.0];
    p_sheave  = [L_boom * cos(theta_boom); L_boom * sin(theta_boom); 0.0];

    % Hoist rope angle:
    p_bail = p_shipper + s_bail * [cos(q_3); sin(q_3); 0.0];
    delta_rope = p_sheave - p_bail;
    D_rope = hypot(delta_rope(1), delta_rope(2));
    psi_center = atan2(delta_rope(2), delta_rope(1));
    sin_tang = min(0.9999, R_sheave / max(R_sheave * 1.001, D_rope));
    psi_rope = psi_center + asin(sin_tang);
    alpha_3 = psi_rope - q_3;

    u_rope = [cos(psi_rope); sin(psi_rope); 0.0];
    u_drum = [cos(theta_drum); sin(theta_drum); 0.0];
    u_h = [cos(q_3); sin(q_3); 0.0];
    n_h = [-sin(q_3); cos(q_3); 0.0];
    k_z = [0.0; 0.0; 1.0];

    fx = F_dyn(1);
    fy = F_dyn(2);
    fz = F_dyn(3);
    th = F_dyn(4);
    fc = F_dyn(5);

    %% 3. Handle Timoshenko Beam Substructure FEA
    % 10 elements connecting Nodes 1 to 11
    N_elem_h = N_h - 1;
    L_e_h = L_h / N_elem_h;
    dof_h = N_h * 6;

    K_h = zeros(dof_h, dof_h);
    F_h = zeros(dof_h, 1);

    % Local handle element stiffness:
    ke_h = timoshenko_element_stiffness(L_e_h, A_h, Izz_h, Iyy_h, J_h, E_steel, G_steel, kappa_y_h, kappa_z_h);

    for e = 1:N_elem_h
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        K_h(idx_e, idx_e) = K_h(idx_e, idx_e) + ke_h;
    end

    % Saddle support location on handle:
    [~, node_saddle] = min(abs(x_nodes_h - x_saddle));

    % Boundary conditions at saddle node and tail:
    % Fix all DOFs for nodes 1 up to node_saddle (tail is inactive/clamped at saddle)
    fixed_dofs_h = 1:(node_saddle * 6);

    % Loads on handle in local frame:
    % Tip load at Node 11 (dipper teeth at x = 15.50 m):
    f_ext_axial = fx * cos(q_3) + fy * sin(q_3);
    f_ext_trans = -fx * sin(q_3) + fy * cos(q_3);
    f_ext_lat   = fz;

    tip_dofs = (N_h - 1) * 6 + (1:6);
    F_h(tip_dofs(1)) = F_h(tip_dofs(1)) - f_ext_axial; % Axial compression
    F_h(tip_dofs(2)) = F_h(tip_dofs(2)) + f_ext_trans; % Transverse shear
    F_h(tip_dofs(3)) = F_h(tip_dofs(3)) + f_ext_lat;   % Lateral shear
    F_h(tip_dofs(4)) = F_h(tip_dofs(4)) + f_ext_lat * y_tooth; % Torsion

    % Bail load at bail pin (x_bail_geom = 13.50 m) apportioned between Node 9 (12.40 m) and Node 10 (13.95 m):
    n_b1 = 9;  % x_nodes_h(9)  = 12.40 m
    n_b2 = 10; % x_nodes_h(10) = 13.95 m
    L_eb = x_nodes_h(n_b2) - x_nodes_h(n_b1); % 1.55 m
    w_b1 = (x_nodes_h(n_b2) - x_bail_geom) / L_eb; % (13.95 - 13.50) / 1.55 = 9/31
    w_b2 = (x_bail_geom - x_nodes_h(n_b1)) / L_eb; % (13.50 - 12.40) / 1.55 = 22/31

    f_rope_axial = th * cos(alpha_3);
    f_rope_trans = th * sin(alpha_3);

    dofs_b1 = (n_b1 - 1) * 6 + (1:6);
    dofs_b2 = (n_b2 - 1) * 6 + (1:6);
    F_h(dofs_b1(1)) = F_h(dofs_b1(1)) - w_b1 * f_rope_axial;
    F_h(dofs_b1(2)) = F_h(dofs_b1(2)) + w_b1 * f_rope_trans;
    F_h(dofs_b2(1)) = F_h(dofs_b2(1)) - w_b2 * f_rope_axial;
    F_h(dofs_b2(2)) = F_h(dofs_b2(2)) + w_b2 * f_rope_trans;

    % Crowd push force:
    F_h((node_saddle - 1) * 6 + 1) = F_h((node_saddle - 1) * 6 + 1) + fc;

    % Self-weight:
    if include_grav
        w_h_trans = rho_steel * A_h * g_acc * cos(q_3) * L_e_h;
        w_h_axial = rho_steel * A_h * g_acc * sin(q_3) * L_e_h;
        for i = (node_saddle + 1):N_h
            d_i = (i - 1) * 6;
            F_h(d_i + 1) = F_h(d_i + 1) - w_h_axial;
            F_h(d_i + 2) = F_h(d_i + 2) - w_h_trans;
        end
        % Concentrated dipper mass apportioned between Node 9 and Node 10:
        W_dip = P.m_dipper * g_acc;
        F_h(dofs_b1(1)) = F_h(dofs_b1(1)) - w_b1 * W_dip * sin(q_3);
        F_h(dofs_b1(2)) = F_h(dofs_b1(2)) - w_b1 * W_dip * cos(q_3);
        F_h(dofs_b2(1)) = F_h(dofs_b2(1)) - w_b2 * W_dip * sin(q_3);
        F_h(dofs_b2(2)) = F_h(dofs_b2(2)) - w_b2 * W_dip * cos(q_3);
    end

    % Solve Handle FEA:
    free_dofs_h = true(dof_h, 1);
    free_dofs_h(fixed_dofs_h) = false;

    disp_h = zeros(dof_h, 1);
    disp_h(free_dofs_h) = K_h(free_dofs_h, free_dofs_h) \ F_h(free_dofs_h);

    % Recover Handle Internal Forces:
    S_h = zeros(N_h, 6);
    R_reactions = struct();
    for e = node_saddle:N_elem_h
        n1 = e;
        n2 = e + 1;
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        u_e = disp_h(idx_e);
        f_e = ke_h * u_e;

        if e == node_saddle
            % Record reaction forces and torque in R_reactions:
            R_reactions.R_saddle_axial  = -f_e(1);
            R_reactions.R_saddle_trans  = f_e(2);
            R_reactions.R_saddle_lat    = f_e(3);
            R_reactions.R_saddle_torque = -f_e(6);

            % If station is forward of or at physical saddle, report sectional forces;
            % if behind physical saddle (x_nodes_h(node_saddle) < x_saddle), tail is zero:
            if x_nodes_h(node_saddle) >= x_saddle
                S_h(n1, 1) = -f_e(1);
                S_h(n1, 2) = f_e(2);
                S_h(n1, 3) = f_e(3);
                S_h(n1, 4) = -f_e(4);
                S_h(n1, 5) = -f_e(5);
                S_h(n1, 6) = -f_e(6);
            else
                S_h(1:node_saddle, :) = 0.0;
            end
        end
        S_h(n2, 1) = f_e(7);
        S_h(n2, 2) = -f_e(8);
        S_h(n2, 3) = -f_e(9);
        S_h(n2, 4) = f_e(10);
        S_h(n2, 5) = f_e(11);
        S_h(n2, 6) = f_e(12);
    end

    %% 4. Boom Timoshenko Beam Substructure FEA
    % 10 elements connecting Nodes 12 to 22 (Boom stations 1 to 11)
    N_elem_b = N_b - 1;
    L_e_b = L_boom / N_elem_b;
    dof_b = N_b * 6;

    K_b = zeros(dof_b, dof_b);
    F_b = zeros(dof_b, 1);

    ke_b = timoshenko_element_stiffness(L_e_b, A_b, Izz_b, Iyy_b, J_b, E_steel, G_steel, kappa_y_b, kappa_z_b);

    for e = 1:N_elem_b
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        K_b(idx_e, idx_e) = K_b(idx_e, idx_e) + ke_b;
    end

    % Boundary conditions for Boom:
    % Node 1 (s = 0.0 m): pinned hinge in boom frame (u, v, w, thx, thy fixed; thz free)
    fixed_dofs_b = [1, 2, 3, 4, 5];

    % Suspension cable at Node 11 (s = 21.50 m):
    % Angle between boom chord and suspension cable: (theta_boom - theta_susp) = 20.0 deg
    alpha_susp = theta_boom - theta_susp; % [rad] 20.0 deg
    u_susp_loc = [-cos(alpha_susp); sin(alpha_susp); 0.0];
    k_susp_rigid = 1.0e11; % Rigid cable link scale [N/m]
    K_susp_loc = k_susp_rigid * (u_susp_loc * u_susp_loc');

    sheave_dofs_b = (N_b - 1) * 6 + (1:3);
    K_b(sheave_dofs_b, sheave_dofs_b) = K_b(sheave_dofs_b, sheave_dofs_b) + K_susp_loc;
    K_b(sheave_dofs_b(3), sheave_dofs_b(3)) = K_b(sheave_dofs_b(3), sheave_dofs_b(3)) + 1.0e11; % Lateral restraint

    % Loads on Boom:
    % 1. Sheave load from hoist cable wrap (Node 11):
    F_sheave_vec = th * (-u_drum - u_rope);
    R_b = [cos(theta_boom), sin(theta_boom), 0.0; -sin(theta_boom), cos(theta_boom), 0.0; 0.0, 0.0, 1.0];
    F_sheave_loc = R_b * F_sheave_vec;
    F_b(sheave_dofs_b) = F_b(sheave_dofs_b) + F_sheave_loc;

    % 2. Shipper shaft load from handle saddle reaction:
    % Tributary load apportionment at L_b1 = 10.25 m between Node 5 (8.60 m) and Node 6 (10.75 m):
    n_s1 = 5; % s_nodes_b(5) = 8.60 m
    n_s2 = 6; % s_nodes_b(6) = 10.75 m
    L_es = s_nodes_b(n_s2) - s_nodes_b(n_s1); % 2.15 m
    w_s1 = (s_nodes_b(n_s2) - L_b1) / L_es;   % (10.75 - 10.25) / 2.15 = 10/43
    w_s2 = (L_b1 - s_nodes_b(n_s1)) / L_es;   % (10.25 - 8.60) / 2.15 = 33/43

    V_saddle = f_ext_trans + f_rope_trans;
    F_shipper_vec = -fc * u_h - V_saddle * n_h - fz * k_z;
    F_shipper_loc = R_b * F_shipper_vec;

    dofs_s1 = (n_s1 - 1) * 6 + (1:3);
    dofs_s2 = (n_s2 - 1) * 6 + (1:3);

    F_b(dofs_s1) = F_b(dofs_s1) + w_s1 * F_shipper_loc;
    F_b(dofs_s2) = F_b(dofs_s2) + w_s2 * F_shipper_loc;

    % Self-weight:
    if include_grav
        w_b_trans = rho_steel * A_b * g_acc * cos(theta_boom) * L_e_b;
        w_b_axial = rho_steel * A_b * g_acc * sin(theta_boom) * L_e_b;
        for j = 1:N_b
            d_j = (j - 1) * 6;
            F_b(d_j + 1) = F_b(d_j + 1) - w_b_axial;
            F_b(d_j + 2) = F_b(d_j + 2) - w_b_trans;
        end

        % Handle self-weight transmitted to shipper shaft:
        W_dip = P.m_dipper * g_acc;
        W_h_tot = rho_steel * A_h * g_acc * (L_h - x_saddle);
        V_saddle_g = -(W_dip * cos(q_3) + W_h_tot * cos(q_3));
        F_shipper_g_vec = V_saddle_g * n_h; % Downward load (-y) on boom shipper shaft
        F_shipper_g_loc = R_b * F_shipper_g_vec;
        F_b(dofs_s1) = F_b(dofs_s1) + w_s1 * F_shipper_g_loc;
        F_b(dofs_s2) = F_b(dofs_s2) + w_s2 * F_shipper_g_loc;
    end

    % --- 4.1 First-Pass Linear Solve to Estimate Element Axial Forces P_e ---
    free_dofs_b = true(dof_b, 1);
    free_dofs_b(fixed_dofs_b) = false;

    disp_b_linear = zeros(dof_b, 1);
    disp_b_linear(free_dofs_b) = K_b(free_dofs_b, free_dofs_b) \ F_b(free_dofs_b);

    % --- 4.2 Assemble Geometric Stiffness Matrix Kg(P) for Beam-Column Softening ---
    Kg_b = zeros(dof_b, dof_b);
    for e = 1:N_elem_b
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        u_e_lin = disp_b_linear(idx_e);
        f_e_lin = ke_b * u_e_lin;

        % Axial thrust in element: P_elem (negative for compression):
        P_elem = 0.5 * (f_e_lin(7) - f_e_lin(1));

        kge_elem = timoshenko_geometric_stiffness(L_e_b, P_elem, Izz_b, Iyy_b, A_b);
        Kg_b(idx_e, idx_e) = Kg_b(idx_e, idx_e) + kge_elem;
    end

    % --- 4.3 Second-Order Equilibrium Solve: (K_b + Kg_b) * u_b = F_b ---
    K_total_b = K_b + Kg_b;
    disp_b = zeros(dof_b, 1);
    disp_b(free_dofs_b) = K_total_b(free_dofs_b, free_dofs_b) \ F_b(free_dofs_b);

    % Recover Boom Internal Forces:
    S_b = zeros(N_b, 6);
    for e = 1:N_elem_b
        n1 = e;
        n2 = e + 1;
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        u_e = disp_b(idx_e);
        f_e = ke_b * u_e;

        if e == 1
            S_b(n1, 1) = -f_e(1);
            S_b(n1, 2) = f_e(2);
            S_b(n1, 3) = f_e(3);
            S_b(n1, 4) = -f_e(4);
            S_b(n1, 5) = -f_e(5);
            S_b(n1, 6) = -f_e(6);
        end
        S_b(n2, 1) = f_e(7);
        S_b(n2, 2) = -f_e(8);
        S_b(n2, 3) = -f_e(9);
        S_b(n2, 4) = f_e(10);
        S_b(n2, 5) = f_e(11);
        S_b(n2, 6) = f_e(12);
    end

    %% 5. Combine Results
    S_fea = [S_h; S_b];

    u_nodes_h = reshape(disp_h, [6, N_h])';
    u_nodes_b = reshape(disp_b, [6, N_b])';
    u_nodes = [u_nodes_h; u_nodes_b];

    R_foot_loc = K_total_b(fixed_dofs_b, :) * disp_b - F_b(fixed_dofs_b);
    R_reactions.R_foot_loc    = R_foot_loc;
    R_reactions.R_foot_glob   = R_b' * R_foot_loc(1:3);
    R_reactions.T_susp_scalar = norm(K_susp_loc * disp_b(sheave_dofs_b));

    fea_model.K_h         = K_h;
    fea_model.K_b         = K_b;
    fea_model.Kg_b        = Kg_b;
    fea_model.K_total_b   = K_total_b;
    fea_model.u_h         = disp_h;
    fea_model.u_b         = disp_b;
    fea_model.N_nodes     = N_nodes;
    fea_model.x_nodes_h   = x_nodes_h;
    fea_model.s_nodes_b   = s_nodes_b;
end

function ke = timoshenko_element_stiffness(L, A, Izz, Iyy, J, E, G, kappa_y, kappa_z)
%TIMOSHENKO_ELEMENT_STIFFNESS 12x12 3D Timoshenko beam element stiffness matrix.
% [Przemieniecki 1968, Cook et al. 2002]

    ke = zeros(12, 12);

    % Axial terms (DOFs 1, 7):
    k_ax = (E * A) / L;
    ke(1, 1) =  k_ax; ke(1, 7) = -k_ax;
    ke(7, 1) = -k_ax; ke(7, 7) =  k_ax;

    % Torsion terms (DOFs 4, 10):
    k_tor = (G * J) / L;
    ke(4, 4)   =  k_tor; ke(4, 10)  = -k_tor;
    ke(10, 4)  = -k_tor; ke(10, 10) =  k_tor;

    % Shear flexibility parameters:
    phi_y = (12.0 * E * Izz) / (kappa_y * G * A * L^2);
    phi_z = (12.0 * E * Iyy) / (kappa_z * G * A * L^2);

    % Flexure in x-y plane (DOFs 2, 6, 8, 12):
    denom_y = (1.0 + phi_y);
    k_y1 = (12.0 * E * Izz) / (L^3 * denom_y);
    k_y2 = (6.0 * E * Izz) / (L^2 * denom_y);
    k_y3 = ((4.0 + phi_y) * E * Izz) / (L * denom_y);
    k_y4 = ((2.0 - phi_y) * E * Izz) / (L * denom_y);

    ke(2, 2)   =  k_y1; ke(2, 6)   =  k_y2; ke(2, 8)   = -k_y1; ke(2, 12)  =  k_y2;
    ke(6, 2)   =  k_y2; ke(6, 6)   =  k_y3; ke(6, 8)   = -k_y2; ke(6, 12)  =  k_y4;
    ke(8, 2)   = -k_y1; ke(8, 6)   = -k_y2; ke(8, 8)   =  k_y1; ke(8, 12)  = -k_y2;
    ke(12, 2)  =  k_y2; ke(12, 6)  =  k_y4; ke(12, 8)  = -k_y2; ke(12, 12) =  k_y3;

    % Flexure in x-z plane (DOFs 3, 5, 9, 11):
    denom_z = (1.0 + phi_z);
    k_z1 = (12.0 * E * Iyy) / (L^3 * denom_z);
    k_z2 = (6.0 * E * Iyy) / (L^2 * denom_z);
    k_z3 = ((4.0 + phi_z) * E * Iyy) / (L * denom_z);
    k_z4 = ((2.0 - phi_z) * E * Iyy) / (L * denom_z);

    ke(3, 3)   =  k_z1; ke(3, 5)   = -k_z2; ke(3, 9)   = -k_z1; ke(3, 11)  = -k_z2;
    ke(5, 3)   = -k_z2; ke(5, 5)   =  k_z3; ke(5, 9)   =  k_z2; ke(5, 11)  =  k_z4;
    ke(9, 3)   = -k_z1; ke(9, 5)   =  k_z2; ke(9, 9)   =  k_z1; ke(9, 11)  =  k_z2;
    ke(11, 3)  = -k_z2; ke(11, 5)  =  k_z4; ke(11, 9)  =  k_z2; ke(11, 11) =  k_z3;
end

function kge = timoshenko_geometric_stiffness(L, P, Izz, Iyy, A)
%TIMOSHENKO_GEOMETRIC_STIFFNESS 12x12 geometric stiffness matrix for 3D beam element.
% [Przemieniecki 1968, Eq. 11.23; Cook et al. 2002]
% P > 0: Tension (stiffens), P < 0: Compression (softens).

    kge = zeros(12, 12);
    if abs(P) < 1.0
        return;
    end

    c1 = (6.0 * P) / (5.0 * L);
    c2 = P / 10.0;
    c3 = (2.0 * P * L) / 15.0;
    c4 = -(P * L) / 30.0;

    % In-plane flexure DOFs (2, 6, 8, 12: v1, thz1, v2, thz2):
    kge(2, 2)   =  c1; kge(2, 6)   =  c2; kge(2, 8)   = -c1; kge(2, 12)  =  c2;
    kge(6, 2)   =  c2; kge(6, 6)   =  c3; kge(6, 8)   = -c2; kge(6, 12)  =  c4;
    kge(8, 2)   = -c1; kge(8, 6)   = -c2; kge(8, 8)   =  c1; kge(8, 12)  = -c2;
    kge(12, 2)  =  c2; kge(12, 6)  =  c4; kge(12, 8)  = -c2; kge(12, 12) =  c3;

    % Out-of-plane flexure DOFs (3, 5, 9, 11: w1, thy1, w2, thy2):
    kge(3, 3)   =  c1; kge(3, 5)   = -c2; kge(3, 9)   = -c1; kge(3, 11)  = -c2;
    kge(5, 3)   = -c2; kge(5, 5)   =  c3; kge(5, 9)   =  c2; kge(5, 11)  =  c4;
    kge(9, 3)   = -c1; kge(9, 5)   =  c2; kge(9, 9)   =  c1; kge(9, 11)  =  c2;
    kge(11, 3)  = -c2; kge(11, 5)  =  c4; kge(11, 9)  =  c2; kge(11, 11) =  c3;

    % Torsional geometric stiffness (DOFs 4, 10):
    Ip = Izz + Iyy;
    c_tor = (P * Ip) / (A * L);
    kge(4, 4)   =  c_tor; kge(4, 10)  = -c_tor;
    kge(10, 4)  = -c_tor; kge(10, 10) =  c_tor;
end
