function res = solve_static_cb(model, cb, F_ext, bc_options)
%SOLVE_STATIC_CB Static Deflection Solver in Full FEA and Reduced CB Coordinates.
%
%   PURPOSE:
%     Computes static equilibrium in both the full 606-DOF FEA model and the
%     Craig-Bampton reduced model (default 42 DOFs: 18 boundary + 24 modal) under
%     specified load cases ('dead_weight', 'digging', 'stall', or user force vectors).
%     Incorporates exact Option 1A handle-to-boom kinematic force transfer
%     (hoist rope wrap, transverse saddle reaction V_saddle, handle+dipper gravity)
%     and selectable suspension boundary modes ('elastic_strand' vs 'rigid_link').
%
%   SUPPORTED SIGNATURES:
%     res = solve_static_cb(model, cb, F_ext, bc_options)
%     res = solve_static_cb(model, cb, 'dead_weight')
%     res = solve_static_cb(model, cb, 'digging', struct('suspension_mode', 'rigid_link'))
%     res = solve_static_cb(model, cb, 'stall', struct('suspension_mode', 'elastic_strand'))
%
%   OUTPUT STRUCT FIELDS:
%     res.u_full              : Full 606-DOF physical displacement vector [m, rad]
%     res.u_cb                : Reconstructed physical displacement from CB (606 x 1)
%     res.q_cb                : Reduced generalized coordinates ((18+k_modes) x 1)
%     res.u_mid_full          : Displacements at Node 51 from full model [m]
%     res.u_mid_cb            : Displacements at Node 51 from CB model [m]
%     res.u_tip_full          : Displacements at Node 101 from full model [m]
%     res.u_tip_cb            : Displacements at Node 101 from CB model [m]
%     res.midspan_sag_mm      : Midspan vertical sag at Node 51 from CB [mm]
%     res.midspan_sag_full_mm : Midspan vertical sag at Node 51 from full FEA [mm]
%     res.rel_error           : Relative L2 norm error ||u_cb - u_full|| / ||u_full||
%     res.max_abs_error_m     : Maximum absolute displacement error [m]
%     res.k_susp              : Active suspension stiffness [N/m]
%     res.suspension_mode     : Active suspension mode ('elastic_strand' or 'rigid_link')
%
%   PROVENANCE & CITATIONS:
%     - Craig & Bampton (1968), Guyan (1965) "Reduction of Stiffness and Mass Matrices".
%     - Baseline Static Benchmarks: Project MT-189 Option 1A Reference Values.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Argument Handling & Load Case Construction
    if nargin < 4, bc_options = struct(); end

    K = model.K;
    Ndof = model.dofs;
    P = model.params;
    idx_b = cb.idx_b;
    idx_i = cb.idx_i;
    nb = cb.nb;
    k_modes = cb.k_modes;

    if ischar(F_ext) || isstring(F_ext)
        load_case = char(F_ext);
        F_ext = zeros(Ndof, 1);
        theta_b = P.theta_boom;

        % Apply self-weight dead load across all nodes
        g = P.g;
        rho = P.rho_steel;
        Le = model.mesh_data.Le;
        elem_data = model.mesh_data.elem_data;
        for e = 1:model.mesh_data.Ne
            w_e = rho * elem_data(e).A * Le * g;
            % Split between node e and node e+1 (Global X and Y components)
            dof_e1 = (e - 1) * 6 + [1, 2];
            dof_e2 = e * 6 + [1, 2];
            % Gravity opposes global Y
            F_ext(dof_e1(2)) = F_ext(dof_e1(2)) - 0.5 * w_e;
            F_ext(dof_e2(2)) = F_ext(dof_e2(2)) - 0.5 * w_e;
        end

        % Concentrated boom-mounted crowd machinery mass at Node 51 (Option 1A: P.m_machinery = 46,040 kg)
        % Avoids double-counting m_shipper_total which is already included inside m_machinery (XS-4222 p. 4)
        if isfield(P, 'm_machinery')
            m_mid = P.m_machinery;
        else
            m_mid = 46040.0;
        end
        dofs_mid = (51 - 1) * 6 + (1:6);
        F_ext(dofs_mid(2)) = F_ext(dofs_mid(2)) - m_mid * g;

        % Concentrated sheave weight at Node 101
        if isfield(P, 'm_point_sheaves')
            m_tip = P.m_point_sheaves;
        else
            m_tip = 6124.0;
        end
        dofs_tip = (101 - 1) * 6 + (1:6);
        F_ext(dofs_tip(2)) = F_ext(dofs_tip(2)) - m_tip * g;

        % Map load case to Option 1A postures q = [q3; d4] and dynamic forces F_dyn = [Fx; Fy; Fz; Th; Fc]
        if strcmpi(load_case, 'dead_weight')
            q_posture = [deg2rad(-15.0); 8.50];
            F_dyn = zeros(5, 1);
        elseif strcmpi(load_case, 'digging')
            % ST-01 Nominal Symmetric Digging (Option 1A test_machine_c_structural.m)
            q_posture = [deg2rad(-20.0); 8.00];
            F_dyn = [150.0e3; 700.0e3; 0.0; 1800.0e3; 450.0e3];
        elseif strcmpi(load_case, 'stall')
            % ST-02 Drive Stall Shock Peak (Option 1A test_machine_c_structural.m)
            q_posture = [deg2rad(-10.0); 9.50];
            F_dyn = [250.0e3; 1200.0e3; 0.0; 2600.0e3; 1100.0e3];
        else
            error('solve_static_cb:UnknownLoadCase', 'Unknown load case string: %s', load_case);
        end

        % Optional kinematic overrides via bc_options
        if isfield(bc_options, 'q') && ~isempty(bc_options.q)
            q_posture = bc_options.q(:);
        end
        if isfield(bc_options, 'F_dyn') && ~isempty(bc_options.F_dyn)
            F_dyn = bc_options.F_dyn(:);
        end

        % Genuine Option 1A handle-to-boom kinematics & force transfer (fea_beam_machine_c.m)
        L_boom = P.L_boom;
        L_b1 = L_boom / 2.0;        if isfield(P, 'L_b1'),           L_b1 = P.L_b1;                     end
        R_sheave = 1.20;            if isfield(P, 'R_sheave'),       R_sheave = P.R_sheave;             end
        theta_drum = deg2rad(62.0); if isfield(P, 'theta_drum'),     theta_drum = P.theta_drum;         end
        L_handle_total = 12.471;    if isfield(P, 'L_handle_total'), L_handle_total = P.L_handle_total; end
        x_bail_geom = 11.00;        if isfield(P, 'x_bail_geom'),    x_bail_geom = P.x_bail_geom;       end
        x_ref = 1.50;               if isfield(P, 'x_ref'),          x_ref = P.x_ref;                   end
        A_handle_total = 0.451759;  if isfield(P, 'A_handle_total'), A_handle_total = P.A_handle_total; end
        m_dipper = 79380.0;         if isfield(P, 'm_dipper'),       m_dipper = P.m_dipper;             end

        q3 = q_posture(1);
        d4 = q_posture(2);
        s_bail = d4 + x_ref;
        x_saddle = x_bail_geom - s_bail;

        p_shipper = [L_b1 * cos(theta_b); L_b1 * sin(theta_b); 0.0];
        p_sheave  = [L_boom * cos(theta_b); L_boom * sin(theta_b); 0.0];
        p_bail    = p_shipper + s_bail * [cos(q3); sin(q3); 0.0];
        delta_rope = p_sheave - p_bail;
        D_rope = hypot(delta_rope(1), delta_rope(2));
        psi_rope = atan2(delta_rope(2), delta_rope(1)) + ...
                   asin(min(0.9999, R_sheave / max(R_sheave * 1.001, D_rope)));
        alpha_3 = psi_rope - q3;

        u_rope = [cos(psi_rope); sin(psi_rope); 0.0];
        u_drum = [cos(theta_drum); sin(theta_drum); 0.0];
        u_h    = [cos(q3); sin(q3); 0.0];
        n_h    = [-sin(q3); cos(q3); 0.0];
        k_z    = [0.0; 0.0; 1.0];

        fx = F_dyn(1); fy = F_dyn(2); fz = F_dyn(3); th = F_dyn(4); fc = F_dyn(5);

        % 1) Hoist sheave load at Node 101: F_sheave = T_h * (-u_drum - u_rope)
        F_sheave_glob = th * (-u_drum - u_rope);
        F_ext(dofs_tip(1:3)) = F_ext(dofs_tip(1:3)) + F_sheave_glob;

        % 2) Crowd & transverse saddle cutting reaction at Node 51
        V_saddle = (-fx * sin(q3) + fy * cos(q3)) + th * sin(alpha_3);
        F_shipper_glob = -fc * u_h - V_saddle * n_h - fz * k_z;

        % 3) Handle and dipper gravity transmitted via saddle block along n_h
        W_dip = m_dipper * g;
        W_h_tot = rho * A_handle_total * g * (L_handle_total - x_saddle);
        V_saddle_g = -(W_dip * cos(q3) + W_h_tot * cos(q3));
        F_ext(dofs_mid(1:3)) = F_ext(dofs_mid(1:3)) + F_shipper_glob + V_saddle_g * n_h;
    end

    %% 2. Boundary Condition Assembly (Shovel Boom Support Kinematics)
    % Node 1 (Foot pins): Pinned hinge (DOFs 1:5 restrained: u_x, u_y, u_z, th_x, th_y; th_z free)
    % Node 101 (Tip): Suspension bridge cable stay
    K_full = K;
    K_red  = cb.K_red;

    % Suspension cable stay stiffness ('elastic_strand' default vs 'rigid_link' Option 1A parity)
    if isfield(bc_options, 'k_susp') && ~isempty(bc_options.k_susp)
        k_susp = bc_options.k_susp;
        if isfield(bc_options, 'suspension_mode') && ~isempty(bc_options.suspension_mode)
            suspension_mode = char(bc_options.suspension_mode);
        else
            suspension_mode = 'custom';
        end
    elseif isfield(bc_options, 'suspension_mode') && strcmpi(bc_options.suspension_mode, 'rigid_link')
        k_susp = 1.0e11; % Rigid link matching Option 1A benchmark boundary condition
        suspension_mode = 'rigid_link';
    else
        if isfield(P, 'k_susp') && P.k_susp > 0
            k_susp = P.k_susp;
        else
            k_susp = 6.13e7; % 4x102 mm bridge strands [XS-3923-1, p. 2]
        end
        suspension_mode = 'elastic_strand';
    end

    % Suspension cable orientation vector in global coordinates: R_b' * u_susp_loc = [-cos(theta_susp); -sin(theta_susp); 0]
    theta_susp = deg2rad(21.0);
    if isfield(P, 'theta_susp'), theta_susp = P.theta_susp; end
    u_susp = [-cos(theta_susp); -sin(theta_susp); 0.0]; % Matches Option 1A R_b'*u_susp_loc and sim_cb_transient_shock.m:58
    K_cable = k_susp * (u_susp * u_susp');

    % Add cable stiffness to Node 101 translational DOFs (601:603 in full, 13:15 in boundary)
    dofs_tip_full = (101 - 1) * 6 + (1:3);
    K_full(dofs_tip_full, dofs_tip_full) = K_full(dofs_tip_full, dofs_tip_full) + K_cable;

    dofs_tip_b = 13:15; % Boundary indices for Node 101 translation
    K_red(dofs_tip_b, dofs_tip_b) = K_red(dofs_tip_b, dofs_tip_b) + K_cable;

    % Out-of-plane lateral restraint at sheave pin (Z-axis translation)
    k_lat = 1.0e11; % Rigid guide
    K_full(dofs_tip_full(3), dofs_tip_full(3)) = K_full(dofs_tip_full(3), dofs_tip_full(3)) + k_lat;
    K_red(dofs_tip_b(3), dofs_tip_b(3)) = K_red(dofs_tip_b(3), dofs_tip_b(3)) + k_lat;

    % Foot pin boundary conditions: DOFs 1:5 of Node 1 fixed (DOFs 1:5 in both full and red)
    fixed_dofs_full = 1:5;
    fixed_dofs_red  = 1:5;
    free_dofs_full  = setdiff(1:Ndof, fixed_dofs_full);
    free_dofs_red   = setdiff(1:(nb + k_modes), fixed_dofs_red);

    %% 3. Solve Full 606-DOF Static System
    u_full = zeros(Ndof, 1);
    u_full(free_dofs_full) = K_full(free_dofs_full, free_dofs_full) \ F_ext(free_dofs_full);

    %% 4. Solve Craig-Bampton Reduced 30-DOF System
    % Generalized load vector:
    % F_red = T_CB' * [F_b; F_i] = [F_b + Phi_c' * F_i; Phi_n' * F_i]
    F_b = F_ext(idx_b);
    F_i = F_ext(idx_i);
    F_red = [F_b + cb.Phi_c' * F_i;
             cb.Phi_n' * F_i];

    q_cb = zeros(nb + k_modes, 1);
    q_cb(free_dofs_red) = K_red(free_dofs_red, free_dofs_red) \ F_red(free_dofs_red);

    % Reconstruct physical displacements: u_cb = T_CB_full * q_cb
    u_cb = cb.T_CB_full * q_cb;

    %% 5. Compute Error Metrics & Station Displacements
    dofs_mid_full = (51 - 1) * 6 + (1:6);
    dofs_tip_full = (101 - 1) * 6 + (1:6);

    u_mid_full = u_full(dofs_mid_full);
    u_mid_cb   = u_cb(dofs_mid_full);
    u_tip_full = u_full(dofs_tip_full);
    u_tip_cb   = u_cb(dofs_tip_full);

    % Midspan sag in local vertical direction (perpendicular to boom chord)
    % Local v = -u_X * sin(theta_b) + u_Y * cos(theta_b)
    mid_sag_full_m = -u_mid_full(1) * sin(P.theta_boom) + u_mid_full(2) * cos(P.theta_boom);
    mid_sag_cb_m   = -u_mid_cb(1) * sin(P.theta_boom) + u_mid_cb(2) * cos(P.theta_boom);

    norm_full = norm(u_full);
    if norm_full > 1e-12
        rel_error = norm(u_cb - u_full) / norm_full;
    else
        rel_error = norm(u_cb - u_full);
    end
    max_abs_err = max(abs(u_cb - u_full));

    %% 6. Package Results
    res.u_full              = u_full;
    res.u_cb                = u_cb;
    res.q_cb                = q_cb;
    res.u_mid_full          = u_mid_full;
    res.u_mid_cb            = u_mid_cb;
    res.u_tip_full          = u_tip_full;
    res.u_tip_cb            = u_tip_cb;
    res.midspan_sag_mm      = mid_sag_cb_m * 1000.0;
    res.midspan_sag_full_mm = mid_sag_full_m * 1000.0;
    res.rel_error           = rel_error;
    res.max_abs_error_m     = max_abs_err;
    res.F_ext               = F_ext;
    res.F_red               = F_red;
    res.k_susp              = k_susp;
    res.suspension_mode     = suspension_mode;
    res.K_cable             = K_cable;
    res.k_lat               = k_lat;
end
