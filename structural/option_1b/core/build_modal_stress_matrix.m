function [S_CB, S_phys, S_decomp] = build_modal_stress_matrix(varargin)
%BUILD_MODAL_STRESS_MATRIX Assembles Full-Field Modal Stress Recovery Matrix S_CB.
%
%   PURPOSE:
%     Precomputes the full-field modal stress recovery matrix S_CB in R^(600 x (18+k))
%     (default 600 x 42) for recovering nominal axial, bending, transverse shear,
%     and torsional stresses across all 100 boom elements in real-time (<0.05 ms per
%     evaluation) from Craig-Bampton generalized coordinates: sigma(t) = S_CB * q(t).
%
%   SUPPORTED SIGNATURES:
%     [S_CB, S_phys, S_decomp] = build_modal_stress_matrix(cb_model, mesh_data, P)
%     [S_CB, S_phys, S_decomp] = build_modal_stress_matrix(model, cb, P)
%
%   OUTPUTS:
%     S_CB      : Modal stress recovery matrix (600 x (18 + k_modes), default 600 x 42)
%     S_phys    : Full physical stress recovery matrix (600 x 606)
%     S_decomp  : Struct containing S_b (600 x 18), S_k (600 x k_modes), and Kt factors
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Argument Handling
    P = struct();
    if nargin >= 2
        arg1 = varargin{1};
        arg2 = varargin{2};
        if isfield(arg1, 'K') && isfield(arg1, 'mesh_data')
            % model passed as arg1, cb as arg2
            model = arg1;
            cb_model = arg2;
            mesh_data = model.mesh_data;
            if nargin >= 3 && ~isempty(varargin{3}), P = varargin{3};
            elseif isfield(model, 'params'), P = model.params; end
        elseif isfield(arg1, 'T_CB')
            % cb_model passed as arg1, mesh_data as arg2
            cb_model = arg1;
            mesh_data = arg2;
            if nargin >= 3 && ~isempty(varargin{3}), P = varargin{3}; end
        else
            error('build_modal_stress_matrix:InvalidInput', 'Unrecognized argument format.');
        end
    else
        error('build_modal_stress_matrix:InvalidInput', 'Requires at least 2 arguments.');
    end

    % Fallback parameters if P is empty or missing fields
    if isempty(fieldnames(P))
        if exist('params_option_1b_machine_c', 'file')
            P = params_option_1b_machine_c();
        elseif exist('params_machine_c_4100xpc', 'file')
            P = params_machine_c_4100xpc();
        end
    end

    Ne = mesh_data.Ne;
    Ndof = (Ne + 1) * 6;
    idx_b = cb_model.idx_b;
    idx_i = cb_model.idx_i;
    T_CB = cb_model.T_CB;
    Le = mesh_data.Le;
    Te = mesh_data.Te;

    %% 2. Section Properties & Moduli
    A   = 0.407046; if isfield(P, 'A_boom_total'); A = P.A_boom_total; end
    Izz = 0.1850;   if isfield(P, 'Izz_boom_total'); Izz = P.Izz_boom_total; end
    Iyy = 1.8837;   if isfield(P, 'Iyy_boom_total'); Iyy = P.Iyy_boom_total; end
    J   = 0.1250;   if isfield(P, 'J_boom_total'); J = P.J_boom_total; end
    E   = 205e9;    if isfield(P, 'E'); E = P.E; end
    G   = 78.846e9; if isfield(P, 'G'); G = P.G; end
    rho = 7850;     if isfield(P, 'rho_steel'); rho = P.rho_steel; end
    ky  = 0.450;    if isfield(P, 'kappa_y_b'); ky = P.kappa_y_b; end
    kz  = 0.350;    if isfield(P, 'kappa_z_b'); kz = P.kappa_z_b; end

    H_mid = 2.870;  if isfield(P, 'H_boom_mid'); H_mid = P.H_boom_mid; end
    W_sp  = 4.242;  if isfield(P, 'W_spread'); W_sp = P.W_spread; end
    B_w   = 0.900;  if isfield(P, 'B_boom_girder'); B_w = P.B_boom_girder;
                    elseif isfield(P, 'B_b_girder'); B_w = P.B_b_girder; end

    if isfield(P, 'Zzz_boom_total') && P.Zzz_boom_total > 0
        Zzz = P.Zzz_boom_total;
    else
        Zzz = Izz / (H_mid / 2.0);
    end

    if isfield(P, 'Zyy_boom_total') && P.Zyy_boom_total > 0
        Zyy = P.Zyy_boom_total;
    else
        Zyy = Iyy / (W_sp / 2.0);
    end

    if isfield(P, 'Asy_boom') && P.Asy_boom > 0
        Asy = P.Asy_boom;
    else
        Asy = 0.4592;
    end

    if isfield(P, 'Asz_boom') && P.Asz_boom > 0
        Asz = P.Asz_boom;
    else
        Asz = 0.1440;
    end

    if isfield(P, 'Wt_boom_total') && P.Wt_boom_total > 0
        Wt = P.Wt_boom_total;
    else
        Wt = J / (B_w / 2.0);
    end

    %% 3. Element Matrices and Midspan Force Transformation
    [ke_loc, ~] = timoshenko_beam_3d_element(Le, A, Izz, Iyy, J, E, G, rho, ky, kz);

    H_force = zeros(6, 12);
    H_force(1, 7)  =  1.0;            % Axial N
    H_force(2, 6)  = -1.0; H_force(2, 2) =  Le / 2.0; % Bending Mz
    H_force(3, 5)  = -1.0; H_force(3, 3) = -Le / 2.0; % Bending My
    H_force(4, 2)  =  1.0;            % Shear Vy
    H_force(5, 3)  =  1.0;            % Shear Vz
    H_force(6, 10) =  1.0;            % Torsion Tx

    D = diag([1.0/A, 1.0/Zzz, 1.0/Zyy, 1.0/Asy, 1.0/Asz, 1.0/Wt]);
    B_sigma_e = D * H_force * ke_loc * Te;

    S_phys = zeros(Ne * 6, Ndof);
    for e = 1:Ne
        dofs_e = ((e - 1)*6 + 1) : ((e + 1)*6);
        row_idx = (e - 1)*6 + (1:6);
        S_phys(row_idx, dofs_e) = B_sigma_e;
    end

    %% 4. Modal Stress Recovery Matrix Transformation
    S_part = [S_phys(:, idx_b), S_phys(:, idx_i)];
    S_CB = S_part * T_CB;

    %% 5. Decomposition and Notch Factors
    nb = cb_model.nb;
    k_modes = cb_model.k_modes;
    S_decomp.S_b = S_CB(:, 1:nb);
    S_decomp.S_k = S_CB(:, (nb + 1):(nb + k_modes));
    S_decomp.Kt_trun = 2.85; if isfield(P, 'Kt_trunnion'); S_decomp.Kt_trun = P.Kt_trunnion; end
    S_decomp.Kt_sad  = 2.50; if isfield(P, 'Kt_saddle');   S_decomp.Kt_sad  = P.Kt_saddle; end
    S_decomp.Kt_shv  = 2.10; if isfield(P, 'Kt_sheave');   S_decomp.Kt_shv  = P.Kt_sheave; end
end
