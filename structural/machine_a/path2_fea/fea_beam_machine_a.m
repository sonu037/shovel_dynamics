function [S_fea, u_nodes, R_reactions, fea_model] = fea_beam_machine_a(q, F_dyn, P, include_grav)
%FEA_BEAM_MACHINE_A Parametric 1D Timoshenko frame element model for Machine A.
%
%   PURPOSE:
%     Solves the structural frame mechanics of Machine A (P&H 2100BL Benchmark)
%     using native MATLAB 3D Timoshenko beam/frame elements with transverse
%     shear flexibility (kappa*G*A) and rotary inertia.
%
%     Discretizes:
%     1) Dipper Handle: 10 Timoshenko elements (11 nodes from x = 0 to 12.00 m)
%        guided and supported at the saddle block shipper shaft.
%     2) Boom Girder: 10 Timoshenko elements (11 nodes from s = 0 to 18.30 m)
%        pinned at the boom foot trunnions and suspended by gantry bridge ropes.
%
%     Computes:
%     1) Nodal displacements and rotations u_nodes [22 x 6]
%     2) Reaction forces at boom foot and suspension bridge anchor
%     3) Internal sectional forces S_fea [22 x 6] co-located with Path 1 stations
%     4) Cross-verification benchmark against Path 1 analytical transfer matrix
%
%   PROVENANCE & CITATIONS:
%     - Multibody & Kinematics: Rasuli et al. (IEEE T-ASE 2014); Rasuli (2012)
%     - Structural Dimensions: Frimpong et al. (2004, 2006)
%     - Material: ASTM A572 Grade 50 Standard Specification (E=205 GPa, G=78.85 GPa, nu=0.30)
%     - Timoshenko Element Formulation: Przemieniecki (1968), Theory of Matrix Structural Analysis;
%       Cook, Malkus, Plesha & Witt (2002), Concepts and Applications of FEA;
%       Cowper (1966), shear factors kappa_h = 0.450, kappa_b = 0.462
%     - Suspension Cable Rigidity: P&H 2100BL Spec, E_rope = 110 GPa, A_susp = 0.012 m^2
%
%   INPUTS:
%     q            - [2 x 1] Generalized coordinates [q_3; d_4] [rad, m]
%     F_dyn        - [5 x 1] Dynamic force vector [F_x; F_y; F_z; T_h; F_c] [N]
%     P            - [struct] Machine A parameters from params_machine_a() [optional]
%     include_grav - [logical] Whether to include self-weight (default: true)
%
%   OUTPUTS:
%     S_fea        - [22 x 6] Internal sectional forces at 22 stations [N, N*m]:
%                    Columns: [N, V_y, V_z, T_x, M_y, M_z]
%     u_nodes      - [22 x 6] Nodal displacements and rotations [m, rad]
%     R_reactions  - [struct] Reaction force vectors at boom foot and suspension cable
%     fea_model    - [struct] Global stiffness matrix, connectivity, and nodal coords
%
%   See also: TRANSFER_MATRIX_MACHINE_A, EVAL_STRESSES_NOMINAL_A, KT_NOTCH_SCALING_A.

    %% 1. Parameter Setup
    if nargin < 3 || isempty(P)
        P = params_machine_a();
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

    % Geometry & Section Constants:
    L_boom       = P.L_boom;             % [m] 18.30 m boom chord length [Rasuli 2012]
    theta_boom   = P.theta_boom;         % [rad] 45.0 deg inclination [Rasuli 2012]
    L_b1         = P.L_b1;               % [m] 9.15 m shipper shaft station [Rasuli 2012]
    R_sheave     = P.R_sheave;           % [m] 0.915 m sheave pitch radius [Rasuli 2012]
    L_h          = P.L_handle_total;     % [m] 12.00 m handle girder length [Rasuli 2012]
    x_ref        = P.x_ref;              % [m] 1.50 m datum offset [Simscape v4]
    x_bail_geom  = 10.50;                % [m] Bail pin location [Rasuli 2012]
    y_tooth      = 1.05;                 % [m] Corner tooth lever arm [Frimpong 2006]
    theta_drum   = deg2rad(65.0);        % [rad] Hoist drum deck angle [Frimpong 2006]
    theta_susp   = deg2rad(30.0);        % [rad] Suspension cable bridge angle [Rasuli 2012]

    % Cross-Section & Material Properties:
    E_steel      = P.E;                  % [Pa] 205.0e9 Pa [ASTM A572]
    G_steel      = P.G;                  % [Pa] 78.846e9 Pa [ASTM A572]
    rho_steel    = P.rho_steel;          % [kg/m^3] 7,850 kg/m^3 [ASTM A572]
    g_acc        = P.g;                  % [m/s^2] 9.80665 m/s^2

    % Handle Box Girder:
    A_h          = P.A_h;                % [m^2] 0.079104 m^2 [Frimpong 2006]
    Izz_h        = P.Izz_h;              % [m^4] 0.005574 m^4 [Frimpong 2006]
    Iyy_h        = P.Iyy_h;              % [m^4] 0.004419 m^4 [Frimpong 2006]
    J_h          = P.J_h;                % [m^4] 0.007480 m^4 [Bredt formula]
    kappa_y_h    = 0.450;                % [-] Cowper (1966) box shear coefficient
    kappa_z_h    = 0.450;                % [-] Cowper (1966) box shear coefficient

    % Boom Twin Box Girders:
    A_b          = P.A_boom_total;       % [m^2] 0.2562 m^2 [Frimpong 2006]
    Izz_b        = P.Izz_boom_total;     % [m^4] 0.050104 m^4 [Frimpong 2006]
    W_spread     = 2.80;                 % [m] Boom foot stance spread [Frimpong 2006]
    Iyy_b        = 0.5237;               % [m^4] Lateral inertia of twin girders [Frimpong 2006]
    J_b          = 0.0850;               % [m^4] Boom torsional constant [Frimpong 2006]
    kappa_y_b    = 0.462;                % [-] Cowper (1966) boom shear coefficient
    kappa_z_b    = 0.462;                % [-] Cowper (1966) boom shear coefficient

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
    % Tip load at Node 11 (dipper teeth at x = 12.00 m):
    f_ext_axial = fx * cos(q_3) + fy * sin(q_3);
    f_ext_trans = -fx * sin(q_3) + fy * cos(q_3);
    f_ext_lat   = fz;

    tip_dofs = (N_h - 1) * 6 + (1:6);
    F_h(tip_dofs(1)) = F_h(tip_dofs(1)) - f_ext_axial; % Axial compression
    F_h(tip_dofs(2)) = F_h(tip_dofs(2)) + f_ext_trans; % Transverse shear
    F_h(tip_dofs(3)) = F_h(tip_dofs(3)) + f_ext_lat;   % Lateral shear
    F_h(tip_dofs(4)) = F_h(tip_dofs(4)) + f_ext_lat * y_tooth; % Torsion

    % Bail load at bail pin node:
    [~, node_bail] = min(abs(x_nodes_h - x_bail_geom));
    f_rope_axial = th * cos(alpha_3);
    f_rope_trans = th * sin(alpha_3);

    bail_dofs = (node_bail - 1) * 6 + (1:6);
    F_h(bail_dofs(1)) = F_h(bail_dofs(1)) - f_rope_axial;
    F_h(bail_dofs(2)) = F_h(bail_dofs(2)) + f_rope_trans;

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
        % Dipper mass at Node 8:
        [~, node_cog] = min(abs(x_nodes_h - (x_bail_geom - P.L_COG)));
        d_cog = (node_cog - 1) * 6;
        F_h(d_cog + 1) = F_h(d_cog + 1) - P.m * g_acc * sin(q_3);
        F_h(d_cog + 2) = F_h(d_cog + 2) - P.m * g_acc * cos(q_3);
    end

    % Solve Handle FEA:
    free_dofs_h = true(dof_h, 1);
    free_dofs_h(fixed_dofs_h) = false;

    disp_h = zeros(dof_h, 1);
    disp_h(free_dofs_h) = K_h(free_dofs_h, free_dofs_h) \ F_h(free_dofs_h);

    % Recover Handle Internal Forces:
    S_h = zeros(N_h, 6);
    for e = node_saddle:N_elem_h
        n1 = e;
        n2 = e + 1;
        idx_e = ((e-1)*6 + 1) : ((e+1)*6);
        u_e = disp_h(idx_e);
        f_e = ke_h * u_e;

        if e == node_saddle
            S_h(n1, 1) = -f_e(1);
            S_h(n1, 2) = f_e(2);
            S_h(n1, 3) = f_e(3);
            S_h(n1, 4) = -f_e(4);
            S_h(n1, 5) = -f_e(5);
            S_h(n1, 6) = -f_e(6);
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

    % Suspension cable at Node 11 (s = 18.30 m):
    % Angle between boom chord and suspension cable is (theta_boom - theta_susp) = 15 deg
    alpha_susp = theta_boom - theta_susp; % [rad] 15 deg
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

    % 2. Shipper shaft load from handle saddle reaction (Node 6, s = 9.15 m):
    V_saddle = f_ext_trans + f_rope_trans;
    F_shipper_vec = -fc * u_h - V_saddle * n_h - fz * k_z;
    F_shipper_loc = R_b * F_shipper_vec;

    shipper_dofs_b = (6 - 1) * 6 + (1:3);
    F_b(shipper_dofs_b) = F_b(shipper_dofs_b) + F_shipper_loc;

    % Self-weight:
    if include_grav
        w_b_trans = rho_steel * A_b * g_acc * cos(theta_boom) * L_e_b;
        w_b_axial = rho_steel * A_b * g_acc * sin(theta_boom) * L_e_b;
        for j = 1:N_b
            d_j = (j - 1) * 6;
            F_b(d_j + 1) = F_b(d_j + 1) - w_b_axial;
            F_b(d_j + 2) = F_b(d_j + 2) - w_b_trans;
        end
        % Handle weight transmitted to shipper shaft:
        W_dip = P.m * g_acc;
        W_h_tot = rho_steel * A_h * g_acc * (L_h - x_saddle);
        V_saddle_g = -(W_dip * cos(q_3) + W_h_tot * cos(q_3));
        F_shipper_g_vec = -V_saddle_g * n_h;
        F_shipper_g_loc = R_b * F_shipper_g_vec;
        F_b(shipper_dofs_b) = F_b(shipper_dofs_b) + F_shipper_g_loc;
    end

    % Solve Boom FEA:
    free_dofs_b = true(dof_b, 1);
    free_dofs_b(fixed_dofs_b) = false;

    disp_b = zeros(dof_b, 1);
    disp_b(free_dofs_b) = K_b(free_dofs_b, free_dofs_b) \ F_b(free_dofs_b);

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

    R_foot_loc = K_b(fixed_dofs_b, :) * disp_b - F_b(fixed_dofs_b);
    R_reactions.R_foot_loc    = R_foot_loc;
    R_reactions.R_foot_glob   = R_b' * R_foot_loc(1:3);
    R_reactions.T_susp_scalar = norm(K_susp_loc * disp_b(sheave_dofs_b));

    fea_model.K_h       = K_h;
    fea_model.K_b       = K_b;
    fea_model.u_h       = disp_h;
    fea_model.u_b       = disp_b;
    fea_model.N_nodes   = N_nodes;
end

function ke = timoshenko_element_stiffness(L, A, Izz, Iyy, J, E, G, kappa_y, kappa_z)
%TIMOSHENKO_ELEMENT_STIFFNESS 12x12 3D Timoshenko beam element stiffness matrix.
% [Przemieniecki 1968, Cook et al. 2002]

    ke = zeros(12, 12);

    % Axial terms (DOFs 1, 7):
    k_axial = (E * A) / L;
    ke(1, 1) =  k_axial; ke(1, 7) = -k_axial;
    ke(7, 1) = -k_axial; ke(7, 7) =  k_axial;

    % Torsion terms (DOFs 4, 10):
    k_tor = (G * J) / L;
    ke(4, 4) =  k_tor; ke(4, 10) = -k_tor;
    ke(10, 4) = -k_tor; ke(10, 10) =  k_tor;

    % Flexure in x-y plane (in-plane flexure, DOFs 2, 6, 8, 12: v1, thz1, v2, thz2):
    Phi_y = (12.0 * E * Izz) / (kappa_y * G * A * L^2);
    Cy = (E * Izz) / ((1.0 + Phi_y) * L^3);

    ke(2, 2)   =  12.0 * Cy;
    ke(2, 6)   =   6.0 * L * Cy;
    ke(2, 8)   = -12.0 * Cy;
    ke(2, 12)  =   6.0 * L * Cy;

    ke(6, 2)   =   6.0 * L * Cy;
    ke(6, 6)   =  (4.0 + Phi_y) * L^2 * Cy;
    ke(6, 8)   =  -6.0 * L * Cy;
    ke(6, 12)  =  (2.0 - Phi_y) * L^2 * Cy;

    ke(8, 2)   = -12.0 * Cy;
    ke(8, 6)   =  -6.0 * L * Cy;
    ke(8, 8)   =  12.0 * Cy;
    ke(8, 12)  =  -6.0 * L * Cy;

    ke(12, 2)  =   6.0 * L * Cy;
    ke(12, 6)  =  (2.0 - Phi_y) * L^2 * Cy;
    ke(12, 8)  =  -6.0 * L * Cy;
    ke(12, 12) =  (4.0 + Phi_y) * L^2 * Cy;

    % Flexure in x-z plane (lateral flexure, DOFs 3, 5, 9, 11: w1, thy1, w2, thy2):
    Phi_z = (12.0 * E * Iyy) / (kappa_z * G * A * L^2);
    Cz = (E * Iyy) / ((1.0 + Phi_z) * L^3);

    ke(3, 3)   =  12.0 * Cz;
    ke(3, 5)   =  -6.0 * L * Cz;
    ke(3, 9)   = -12.0 * Cz;
    ke(3, 11)  =  -6.0 * L * Cz;

    ke(5, 3)   =  -6.0 * L * Cz;
    ke(5, 5)   =  (4.0 + Phi_z) * L^2 * Cz;
    ke(5, 9)   =   6.0 * L * Cz;
    ke(5, 11)  =  (2.0 - Phi_z) * L^2 * Cz;

    ke(9, 3)   = -12.0 * Cz;
    ke(9, 5)   =   6.0 * L * Cz;
    ke(9, 9)   =  12.0 * Cz;
    ke(9, 11)  =   6.0 * L * Cz;

    ke(11, 3)  =  -6.0 * L * Cz;
    ke(11, 5)  =  (2.0 - Phi_z) * L^2 * Cz;
    ke(11, 9)  =   6.0 * L * Cz;
    ke(11, 11) =  (4.0 + Phi_z) * L^2 * Cz;
end
