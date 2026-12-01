function varargout = assemble_boom_fea_100elem(P, use_taper)
%ASSEMBLE_BOOM_FEA_100ELEM Assembles 100-Element 3D Timoshenko Boom FEA Model.
%
%   PURPOSE:
%     Constructs a high-fidelity 100-element 3D Timoshenko beam finite element
%     model (101 nodes, 606 global DOFs) for the electric mining shovel boom.
%     Incorporates exact coupled Timoshenko element stiffness and consistent
%     mass matrices (zero shear locking), spatial coordinate rotation to boom
%     inclination (45 deg), concentrated machine component masses (crowd machinery
%     at Node 51, head sheaves at Node 101), and optional fish-belly depth taper.
%
%   OUTPUT SIGNATURES:
%     model = assemble_boom_fea_100elem(P)
%     [K, M, mesh_data] = assemble_boom_fea_100elem(P, use_taper)
%
%   OUTPUT STRUCT FIELDS:
%     model.K              : Full global stiffness matrix (606 x 606) [N/m, N*m/rad]
%     model.M              : Full global consistent mass matrix (606 x 606) [kg, kg*m^2]
%     model.nodes          : Nodal 3D Cartesian coordinates in global frame (101 x 3) [m]
%     model.elements       : Element connectivity matrix (100 x 2)
%     model.dofs           : Total system degrees of freedom (606)
%     model.boundary_dofs  : Boundary DOF indices for Nodes 1, 51, 101 (18 x 1)
%     model.interior_dofs  : Interior condensed DOF indices (588 x 1)
%     model.boundary_nodes : Boundary node indices [1, 51, 101]
%     model.mesh_data      : Discretization metadata struct
%     model.params         : Stored parameter struct
%     model.L_boom         : Boom length [m]
%
%   PROVENANCE & CITATIONS:
%     - Geometry: Joy Global / P&H Spec XS-3923-1 (p. 1) & Assembly XS-4222 (p. 4)
%     - Material: ASTM A572 Grade 50 Standard Specification
%     - Element: Cowper (1966), Przemieniecki (1968), Davis et al. (1972)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Default Parameters if not provided or empty
    if nargin < 1 || isempty(P) || ~isstruct(P) || isempty(fieldnames(P)) || ~isfield(P, 'L_boom')
        if exist('params_option_1b_machine_c', 'file')
            P = params_option_1b_machine_c();
        elseif exist('params_machine_c_4100xpc', 'file')
            P = params_machine_c_4100xpc();
        else
            core_dir = fileparts(mfilename('fullpath'));
            c_dir = fullfile(core_dir, '..', 'machine_c_4100xpc');
            addpath(c_dir);
            if exist(fullfile(c_dir, 'params_option_1b_machine_c.m'), 'file')
                P = params_option_1b_machine_c();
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
    end

    if nargin < 2 || isempty(use_taper)
        use_taper = false; % Default uniform baseline matching certified cross-section
    end

    %% 2. Discretization Dimensions & Spans
    Ne = 100;
    Nn = Ne + 1; % 101 nodes
    L_boom = P.L_boom;
    Le = L_boom / Ne; % Element length
    if isfield(P, 'theta_boom')
        theta_b = P.theta_boom;
    elseif isfield(P, 'theta_boom_deg')
        theta_b = deg2rad(P.theta_boom_deg);
    else
        theta_b = deg2rad(45.0);
    end

    % Boundary node indices
    node_foot = 1;
    node_mid  = 51;  % Midspan index: (51-1)*Le
    node_tip  = 101; % Tip index: (101-1)*Le = L_boom
    b_nodes = [node_foot, node_mid, node_tip];

    % Spatial coordinate stations along boom axis (0 to L_boom)
    s_nodes = linspace(0.0, L_boom, Nn)';

    % 3D Global Cartesian Coordinates:
    nodes = zeros(Nn, 3);
    for j = 1:Nn
        nodes(j, 1) = s_nodes(j) * cos(theta_b); % Global X
        nodes(j, 2) = s_nodes(j) * sin(theta_b); % Global Y
        nodes(j, 3) = 0.0;                       % Global Z
    end

    elements = [(1:Ne)', (2:Nn)'];

    %% 3. Element Transformation Matrix (Local to Global)
    R = [cos(theta_b), sin(theta_b), 0.0;
        -sin(theta_b), cos(theta_b), 0.0;
         0.0,          0.0,          1.0];
    Te = blkdiag(R, R, R, R);

    %% 4. Section Properties Setup
    E   = P.E;
    G   = P.G;
    rho = P.rho_steel;
    ky  = 0.450; if isfield(P, 'kappa_y_b'); ky = P.kappa_y_b; end
    kz  = 0.350; if isfield(P, 'kappa_z_b'); kz = P.kappa_z_b; end

    % Taper profile parameters if requested
    H_ends = 1.600;
    if isfield(P, 'H_boom_ends'); H_ends = P.H_boom_ends;
    elseif isfield(P, 'H_b_ends'); H_ends = P.H_b_ends; end

    H_mid = 2.870;
    if isfield(P, 'H_boom_mid'); H_mid = P.H_boom_mid; end

    B = 0.900;
    if isfield(P, 'B_boom_girder'); B = P.B_boom_girder;
    elseif isfield(P, 'B_b_girder'); B = P.B_b_girder; end

    t = 0.040;
    if isfield(P, 't_boom_plate'); t = P.t_boom_plate;
    elseif isfield(P, 't_boom'); t = P.t_boom; end

    W_sp = 4.242;
    if isfield(P, 'W_spread'); W_sp = P.W_spread; end

    L_b1 = L_boom / 2.0;

    %% 5. Global Assembly Loop
    Ndof = Nn * 6;
    K = zeros(Ndof, Ndof);
    M = zeros(Ndof, Ndof);

    elem_data = struct('Le', cell(Ne, 1), 'H', cell(Ne, 1), 'A', cell(Ne, 1), ...
                      'Izz', cell(Ne, 1), 'Iyy', cell(Ne, 1), 'J', cell(Ne, 1), ...
                      'ke_loc', cell(Ne, 1), 'me_loc', cell(Ne, 1));

    for e = 1:Ne
        s_mid_e = (e - 0.5) * Le;

        if use_taper
            if s_mid_e <= L_b1
                H_e = H_ends + ((H_mid - H_ends) / L_b1) * s_mid_e;
            else
                H_e = H_mid - ((H_mid - H_ends) / (L_boom - L_b1)) * (s_mid_e - L_b1);
            end

            A_single_e = 2.0 * t * (B + H_e - 2.0 * t);
            A_e   = 2.0 * A_single_e;
            Izz_e = 2.0 * (1.0 / 12.0) * (B * H_e^3 - (B - 2.0 * t) * (H_e - 2.0 * t)^3);
            Iyy_single = (1.0 / 12.0) * (H_e * B^3 - (H_e - 2.0 * t) * (B - 2.0 * t)^3);
            Iyy_e = 2.0 * (Iyy_single + A_single_e * (W_sp / 2.0)^2);
            Am_e  = (B - t) * (H_e - t);
            pm_e  = 2.0 * ((B - t) + (H_e - t));
            J_e   = 2.0 * (4.0 * Am_e^2 * t) / pm_e;
        else
            H_e   = H_mid;
            A_e   = P.A_boom_total;
            Izz_e = P.Izz_boom_total;
            Iyy_e = P.Iyy_boom_total;
            J_e   = P.J_boom_total;
        end

        [ke_loc, me_loc] = timoshenko_beam_3d_element(Le, A_e, Izz_e, Iyy_e, J_e, E, G, rho, ky, kz);

        ke_glob = Te' * ke_loc * Te;
        me_glob = Te' * me_loc * Te;

        idx_dof = ((e - 1)*6 + 1) : ((e + 1)*6);
        K(idx_dof, idx_dof) = K(idx_dof, idx_dof) + ke_glob;
        M(idx_dof, idx_dof) = M(idx_dof, idx_dof) + me_glob;

        elem_data(e).Le     = Le;
        elem_data(e).H      = H_e;
        elem_data(e).A      = A_e;
        elem_data(e).Izz    = Izz_e;
        elem_data(e).Iyy    = Iyy_e;
        elem_data(e).J      = J_e;
        elem_data(e).ke_loc = ke_loc;
        elem_data(e).me_loc = me_loc;
    end

    %% 6. Add Certified Concentrated Lumped Masses
    % Node 51 midspan crowd group
    dofs_mid = (node_mid - 1)*6 + (1:6);
    if isfield(P, 'm_shipper_shaft') && isfield(P, 'm_machinery')
        m_mid = P.m_shipper_shaft + P.m_shipper_gear + P.m_shipper_pinions + ...
                P.m_saddle_blocks + P.m_machinery;
    elseif isfield(P, 'm_shipper_total') && isfield(P, 'm_machinery')
        m_mid = P.m_shipper_total + P.m_machinery;
    elseif isfield(P, 'm_machinery')
        m_mid = P.m_machinery;
    else
        m_mid = 69540.0;
    end
    J_mid = 14200.0;

    M(dofs_mid(1), dofs_mid(1)) = M(dofs_mid(1), dofs_mid(1)) + m_mid;
    M(dofs_mid(2), dofs_mid(2)) = M(dofs_mid(2), dofs_mid(2)) + m_mid;
    M(dofs_mid(3), dofs_mid(3)) = M(dofs_mid(3), dofs_mid(3)) + m_mid;
    M(dofs_mid(6), dofs_mid(6)) = M(dofs_mid(6), dofs_mid(6)) + J_mid;

    % Node 101 tip head sheaves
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

    K = 0.5 * (K + K');
    M = 0.5 * (M + M');

    %% 7. Partition Boundary vs Interior DOFs
    idx_b = [];
    for n = b_nodes
        idx_b = [idx_b; (n - 1)*6 + (1:6)']; %#ok<AGROW>
    end
    idx_i = setdiff((1:Ndof)', idx_b);

    %% 8. Package Metadata & Outputs
    mesh_data.Ne             = Ne;
    mesh_data.Nn             = Nn;
    mesh_data.Le             = Le;
    mesh_data.L_boom         = L_boom;
    mesh_data.theta_boom     = theta_b;
    mesh_data.s_nodes        = s_nodes;
    mesh_data.node_mid       = node_mid;
    mesh_data.node_tip       = node_tip;
    mesh_data.b_nodes        = b_nodes;
    mesh_data.idx_b          = idx_b;
    mesh_data.idx_i          = idx_i;
    mesh_data.nb             = length(idx_b);
    mesh_data.ni             = length(idx_i);
    mesh_data.Te             = Te;
    mesh_data.elem_data      = elem_data;

    model.K              = K;
    model.M              = M;
    model.nodes          = nodes;
    model.elements       = elements;
    model.dofs           = Ndof;
    model.boundary_dofs  = idx_b;
    model.interior_dofs  = idx_i;
    model.boundary_nodes = b_nodes;
    model.mesh_data      = mesh_data;
    model.params         = P;
    model.L_boom         = L_boom;

    if nargout <= 1
        varargout{1} = model;
    elseif nargout == 3
        varargout{1} = K;
        varargout{2} = M;
        varargout{3} = mesh_data;
    else
        varargout{1} = model;
        varargout{2} = mesh_data;
    end
end
