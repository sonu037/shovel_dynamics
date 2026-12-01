function [S_CB, S_phys] = opt1b_ref_stress(cb_model, mesh_data, P)
%OPT1B_REF_STRESS Reference Oracle: Modal Stress Recovery Matrix S_CB in R^(600 x 30).
%   Precomputes S_CB such that sigma(t) = S_CB * q(t) evaluates full-field
%   axial, bending, shear, and torsional nominal stresses across all 100 elements
%   in < 0.05 ms per time step.
%
%   OUTPUTS:
%     S_CB   - Modal stress recovery matrix (600 x n_red)
%     S_phys - Physical stress recovery matrix (600 x 606)
%
%   Reference: explorer_cb_theory / Project MT-189

    if nargin < 3 || isempty(P)
        if exist('params_machine_c_4100xpc', 'file')
            P = params_machine_c_4100xpc();
        else
            P = struct();
        end
    end

    Ne = mesh_data.Ne;
    Ndof = (Ne + 1) * 6;
    idx_b = cb_model.idx_b;
    idx_i = cb_model.idx_i;
    T_CB = cb_model.T_CB;
    Le = mesh_data.Le;
    Te = mesh_data.Te;

    % Section properties & moduli
    A = 0.407046; if isfield(P, 'A_boom_total'); A = P.A_boom_total; end
    Izz = 0.1850; if isfield(P, 'Izz_boom_total'); Izz = P.Izz_boom_total; end
    Iyy = 1.8837; if isfield(P, 'Iyy_boom_total'); Iyy = P.Iyy_boom_total; end
    J   = 0.1250; if isfield(P, 'J_boom_total');   J   = P.J_boom_total;   end
    E   = 205e9;  if isfield(P, 'E');              E   = P.E;              end
    G   = 78.846e9; if isfield(P, 'G');            G   = P.G;              end
    rho = 7850;   if isfield(P, 'rho_steel');      rho = P.rho_steel;      end
    ky  = 0.450;  if isfield(P, 'kappa_y_b');      ky  = P.kappa_y_b;      end
    kz  = 0.350;  if isfield(P, 'kappa_z_b');      kz  = P.kappa_z_b;      end

    H_mid = 2.870; if isfield(P, 'H_boom_mid'); H_mid = P.H_boom_mid; end
    W_sp  = 4.242; if isfield(P, 'W_spread');   W_sp  = P.W_spread;   end
    B_w   = 0.900; if isfield(P, 'B_boom_girder'); B_w = P.B_boom_girder; end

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

    % Local element stiffness
    [ke_loc, ~] = opt1b_ref_element(Le, A, Izz, Iyy, J, E, G, rho, ky, kz);

    % Internal force transformation at element midspan
    H = zeros(6, 12);
    H(1, 7)  =  1.0;            % Axial N
    H(2, 6)  = -1.0; H(2, 2) =  Le / 2.0; % Bending Mz
    H(3, 5)  = -1.0; H(3, 3) = -Le / 2.0; % Bending My
    H(4, 2)  =  1.0;            % Shear Vy
    H(5, 3)  =  1.0;            % Shear Vz
    H(6, 10) =  1.0;            % Torsion Tx

    D = diag([1.0/A, 1.0/Zzz, 1.0/Zyy, 1.0/Asy, 1.0/Asz, 1.0/Wt]);
    B_sigma_e = D * H * ke_loc * Te;

    S_phys = zeros(Ne * 6, Ndof);
    for e = 1:Ne
        dofs_e = ((e - 1)*6 + 1) : ((e + 1)*6);
        row_idx = (e - 1)*6 + (1:6);
        S_phys(row_idx, dofs_e) = B_sigma_e;
    end

    % Permute to partitioned DOFs [u_b; u_i]
    S_part = [S_phys(:, idx_b), S_phys(:, idx_i)];

    % S_CB = S_part * T_CB in R^(600 x n_red)
    S_CB = S_part * T_CB;
end
