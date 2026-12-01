function [K, M, mesh_data] = opt1b_ref_assembly(P, use_taper)
%OPT1B_REF_ASSEMBLY Reference Oracle: 100-Element 3D Timoshenko Boom Assembly.
%   Discretizes the shovel boom into 100 elements (101 nodes, 606 DOFs).
%   Coordinates: Node 1 = 0 m (boom foot), Node 51 = L_b1 (shipper shaft),
%                Node 101 = L_boom (head sheaves).
%   Certified OEM provenance: Joy Global XS-3923-1 & XS-4222 (Machine C).
%
%   OUTPUTS:
%     K         - Full global stiffness matrix (606 x 606)
%     M         - Full global consistent mass matrix with lumped masses (606 x 606)
%     mesh_data - Struct containing node coordinates, connectivity, boundary DOFs
%
%   Reference: explorer_cb_theory / spec_miner_survey / Project MT-189

    if nargin < 1 || isempty(P)
        % Load Machine C default parameters
        if exist('params_machine_c_4100xpc', 'file')
            P = params_machine_c_4100xpc();
        else
            % Standalone fallback Machine C certified parameters
            P.L_boom = 20.726;
            P.theta_boom = deg2rad(45.0);
            P.theta_boom_deg = 45.0;
            P.W_spread = 4.242;
            P.H_boom_mid = 2.870;
            P.H_boom_ends = 1.600;
            P.B_boom_girder = 0.900;
            P.t_boom_plate = 0.040;
            P.A_boom_total = 0.407046;
            P.Izz_boom_total = 0.1850;
            P.Iyy_boom_total = 1.8837;
            P.J_boom_total = 0.1250;
            P.Asy_boom = 0.4592;
            P.Asz_boom = 0.1440;
            P.kappa_y_b = 0.450;
            P.kappa_z_b = 0.350;
            P.E = 205.0e9;
            P.G = 78.846e9;
            P.nu = 0.30;
            P.rho_steel = 7850.0;
            P.m_shipper_shaft = 7530.0;
            P.m_shipper_gear = 3447.0;
            P.m_shipper_pinions = 2091.0;
            P.m_saddle_blocks = 10432.0;
            P.m_machinery = 46040.0;
            P.m_point_sheaves = 6124.0;
            P.m_boom_bare = 66226.0;
            P.F_hoist_max = 2600.0e3;
            P.F_crowd_max = 1100.0e3;
            P.payload_nom_kg = 104326.0;
            P.g = 9.80665;
            P.Kt_trunnion = 2.85;
            P.Kt_saddle = 2.50;
            P.Kt_sheave = 2.10;
        end
    end
    if nargin < 2 || isempty(use_taper)
        use_taper = false; % Default uniform baseline matching certified cross-section
    end

    Ne = 100;
    Nn = Ne + 1;
    L_boom = P.L_boom;
    Le = L_boom / Ne;
    if isfield(P, 'theta_boom')
        theta_b = P.theta_boom;
    else
        theta_b = deg2rad(P.theta_boom_deg);
    end

    % Node coordinate array
    s_nodes = linspace(0.0, L_boom, Nn)';
    node_mid = 51;  % Midspan index: (51-1)*0.20726 = 10.363 m
    node_tip = 101; % Tip index: (101-1)*0.20726 = 20.726 m

    % Global coordinate transformation (global to local)
    R = [cos(theta_b), sin(theta_b), 0.0;
        -sin(theta_b), cos(theta_b), 0.0;
         0.0,          0.0,          1.0];
    Te = blkdiag(R, R, R, R);

    Ndof = Nn * 6;
    K = zeros(Ndof, Ndof);
    M = zeros(Ndof, Ndof);

    % Base section properties
    E   = P.E;
    G   = P.G;
    rho = P.rho_steel;
    ky  = 0.450; if isfield(P, 'kappa_y_b'); ky = P.kappa_y_b; end
    kz  = 0.350; if isfield(P, 'kappa_z_b'); kz = P.kappa_z_b; end

    % Fish-belly taper parameters
    H_ends = 1.600; if isfield(P, 'H_boom_ends'); H_ends = P.H_boom_ends; end
    H_mid  = 2.870; if isfield(P, 'H_boom_mid');  H_mid  = P.H_boom_mid;  end
    B      = 0.900; if isfield(P, 'B_boom_girder'); B = P.B_boom_girder;   end
    t      = 0.040; if isfield(P, 't_boom_plate');  t = P.t_boom_plate;    end
    W_sp   = 4.242; if isfield(P, 'W_spread');      W_sp = P.W_spread;     end
    L_b1   = L_boom / 2.0;

    for e = 1:Ne
        s_mid_e = (e - 0.5) * Le;

        if use_taper
            if s_mid_e <= L_b1
                H_e = H_ends + ((H_mid - H_ends) / L_b1) * s_mid_e;
            else
                H_e = H_mid - ((H_mid - H_ends) / (L_boom - L_b1)) * (s_mid_e - L_b1);
            end
            % Twin box formulas
            A_single_e = 2.0 * t * (B + H_e - 2.0*t);
            A_e   = 2.0 * A_single_e;
            Izz_e = 2.0 * (1.0/12.0) * (B * H_e^3 - (B - 2.0*t)*(H_e - 2.0*t)^3);
            Iyy_single = (1.0/12.0) * (H_e * B^3 - (H_e - 2.0*t)*(B - 2.0*t)^3);
            Iyy_e = 2.0 * (Iyy_single + A_single_e * (W_sp / 2.0)^2);
            Am_e  = (B - t) * (H_e - t);
            pm_e  = 2.0 * ((B - t) + (H_e - t));
            J_e   = 2.0 * (4.0 * Am_e^2 * t) / pm_e;
        else
            A_e   = P.A_boom_total;
            Izz_e = P.Izz_boom_total;
            Iyy_e = P.Iyy_boom_total;
            J_e   = P.J_boom_total;
        end

        [ke_loc, me_loc] = opt1b_ref_element(Le, A_e, Izz_e, Iyy_e, J_e, E, G, rho, ky, kz);

        ke_glob = Te' * ke_loc * Te;
        me_glob = Te' * me_loc * Te;

        idx_dof = ((e - 1)*6 + 1) : ((e + 1)*6);
        K(idx_dof, idx_dof) = K(idx_dof, idx_dof) + ke_glob;
        M(idx_dof, idx_dof) = M(idx_dof, idx_dof) + me_glob;
    end

    % Lumped masses
    % Midspan: Shipper shaft group + crowd machinery at Node 51 (s = 10.363 m)
    dofs_mid = (node_mid - 1)*6 + (1:6);
    if isfield(P, 'm_shipper_shaft') && isfield(P, 'm_machinery')
        m_mid = P.m_shipper_shaft + P.m_shipper_gear + P.m_shipper_pinions + ...
                P.m_saddle_blocks + P.m_machinery;
    else
        m_mid = 69540.0;
    end
    J_mid = 14200.0; % Rotary inertia about pitch axis

    M(dofs_mid(1), dofs_mid(1)) = M(dofs_mid(1), dofs_mid(1)) + m_mid;
    M(dofs_mid(2), dofs_mid(2)) = M(dofs_mid(2), dofs_mid(2)) + m_mid;
    M(dofs_mid(3), dofs_mid(3)) = M(dofs_mid(3), dofs_mid(3)) + m_mid;
    M(dofs_mid(6), dofs_mid(6)) = M(dofs_mid(6), dofs_mid(6)) + J_mid;

    % Tip: Boom point sheaves at Node 101 (s = 20.726 m)
    dofs_tip = (node_tip - 1)*6 + (1:6);
    if isfield(P, 'm_point_sheaves')
        m_tip = P.m_point_sheaves;
    else
        m_tip = 6124.0;
    end
    J_tip = 4409.0;

    M(dofs_tip(1), dofs_tip(1)) = M(dofs_tip(1), dofs_tip(1)) + m_tip;
    M(dofs_tip(2), dofs_tip(2)) = M(dofs_tip(2), dofs_tip(2)) + m_tip;
    M(dofs_tip(3), dofs_tip(3)) = M(dofs_tip(3), dofs_tip(3)) + m_tip;
    M(dofs_tip(6), dofs_tip(6)) = M(dofs_tip(6), dofs_tip(6)) + J_tip;

    % Boundary DOF index sets: Nodes 1, 51, 101 -> 18 DOFs
    b_nodes = [1, node_mid, node_tip];
    idx_b = [];
    for n = b_nodes
        idx_b = [idx_b, (n - 1)*6 + (1:6)]; %#ok<AGROW>
    end
    idx_b = idx_b(:);
    idx_i = setdiff((1:Ndof)', idx_b);

    % Metadata
    mesh_data.Ne = Ne;
    mesh_data.Nn = Nn;
    mesh_data.Le = Le;
    mesh_data.s_nodes = s_nodes;
    mesh_data.node_mid = node_mid;
    mesh_data.node_tip = node_tip;
    mesh_data.b_nodes = b_nodes;
    mesh_data.idx_b = idx_b;
    mesh_data.idx_i = idx_i;
    mesh_data.nb = length(idx_b);
    mesh_data.ni = length(idx_i);
    mesh_data.Te = Te;
    mesh_data.L_boom = L_boom;
    mesh_data.theta_boom = theta_b;
end
