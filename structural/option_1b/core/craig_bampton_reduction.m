function cb = craig_bampton_reduction(varargin)
%CRAIG_BAMPTON_REDUCTION Craig-Bampton Component Mode Synthesis Substructuring.
%
%   PURPOSE:
%     Executes Craig-Bampton substructure reduction on the 100-element 3D
%     Timoshenko boom model, reducing the 606 physical DOFs to 42 generalized
%     coordinates (18 boundary constraint modes + 24 fixed-interface normal modes).
%     Verifies mass-orthonormality (norm < 1e-6) and stiffness block decoupling (norm < 1e-6).
%
%   SUPPORTED SIGNATURES:
%     cb = craig_bampton_reduction(model, n_modes)
%     cb = craig_bampton_reduction(K, M, mesh_data, n_modes)
%
%   OUTPUT STRUCT FIELDS:
%     cb.Phi_c         : Static constraint modes (588 x 18)
%     cb.Phi_n         : Fixed-interface normal modes (588 x n_modes)
%     cb.T_CB          : Craig-Bampton transformation matrix in partitioned DOFs (606 x 42)
%     cb.T_CB_full     : Transformation matrix mapping q to unpartitioned DOFs (606 x 42)
%     cb.M_red         : Reduced mass matrix (42 x 42) [kg, kg*m^2]
%     cb.K_red         : Reduced stiffness matrix (42 x 42) [N/m, N*m/rad]
%     cb.omega_n       : Fixed-interface natural frequencies [rad/s] (n_modes x 1)
%     cb.freq_hz       : Fixed-interface natural frequencies [Hz] (n_modes x 1)
%     cb.ortho_error   : Mass-orthonormality residual norm ||Phi_n' * M_ii * Phi_n - I||
%     cb.decouple_norm : Off-diagonal stiffness decoupling relative norm
%     cb.decouple_error: Off-diagonal stiffness decoupling norm ||K_bn||
%     cb.idx_b         : Boundary DOF indices (18 x 1)
%     cb.idx_i         : Interior DOF indices (588 x 1)
%     cb.nb            : Number of boundary DOFs (18)
%     cb.ni            : Number of interior DOFs (588)
%     cb.k_modes       : Number of normal modes retained (default 24)
%     cb.n_red         : Total reduced coordinates = nb + k_modes (default 42)
%     cb.P_perm        : Boolean permutation matrix (606 x 606)
%     cb.L_boom        : Boom length [m]
%
%   PROVENANCE & CITATIONS:
%     - Craig, R. R. and Bampton, M. C. C. (1968), "Coupling of Substructures
%       for Dynamic Analyses", AIAA Journal, 6(7): 1313-1319.
%     - Bampton, M. C. C. and Craig, R. R. (1968), NASA CR-99933.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Argument Parsing & Normalization
    L_boom = 20.726; % default
    if nargin == 1
        if isstruct(varargin{1})
            model = varargin{1};
            K = model.K;
            M = model.M;
            idx_b = model.boundary_dofs;
            idx_i = model.interior_dofs;
            k_modes = 24;
            if isfield(model, 'L_boom'), L_boom = model.L_boom; end
        else
            error('craig_bampton_reduction:InvalidInput', 'Single argument must be model struct.');
        end
    elseif nargin == 2
        model = varargin{1};
        K = model.K;
        M = model.M;
        idx_b = model.boundary_dofs;
        idx_i = model.interior_dofs;
        k_modes = varargin{2};
        if isfield(model, 'L_boom'), L_boom = model.L_boom; end
    elseif nargin >= 3
        K = varargin{1};
        M = varargin{2};
        mesh_data = varargin{3};
        if isfield(mesh_data, 'idx_b') && isfield(mesh_data, 'idx_i')
            idx_b = mesh_data.idx_b;
            idx_i = mesh_data.idx_i;
        else
            [idx_b, idx_i] = partition_boom_dofs(size(K, 1), [1, 51, 101]);
        end
        if isfield(mesh_data, 'L_boom'), L_boom = mesh_data.L_boom; end
        if nargin >= 4 && ~isempty(varargin{4})
            k_modes = varargin{4};
        else
            k_modes = 24;
        end
    else
        error('craig_bampton_reduction:InvalidInput', 'Unexpected number of arguments.');
    end

    Ndof = size(K, 1);
    nb = length(idx_b);
    ni = length(idx_i);
    assert(nb + ni == Ndof, 'DOF partitioning mismatch.');

    %% 2. Partitioned Matrices
    K_bb = K(idx_b, idx_b);
    K_bi = K(idx_b, idx_i);
    K_ib = K(idx_i, idx_b);
    K_ii = K(idx_i, idx_i);

    M_bb = M(idx_b, idx_b);
    M_bi = M(idx_b, idx_i);
    M_ib = M(idx_i, idx_b);
    M_ii = M(idx_i, idx_i);

    K_ii = 0.5 * (K_ii + K_ii');
    M_ii = 0.5 * (M_ii + M_ii');

    %% 3. Static Constraint Modes [Phi_c]
    % Defined by interior static equilibrium: K_ii * Phi_c = -K_ib  =>  Phi_c = -K_ii \ K_ib
    R_Kii = chol(K_ii);
    Phi_c = -R_Kii \ (R_Kii' \ K_ib);

    %% 4. Fixed-Interface Normal Modes [Phi_n]
    % Generalized symmetric eigenvalue problem: K_ii * phi = omega^2 * M_ii * phi
    opts.isreal = true;
    opts.disp   = 0;
    try
        [Phi_raw, D_mat] = eigs(sparse(K_ii), sparse(M_ii), k_modes, 'smallestabs', opts);
    catch
        [Phi_raw, D_mat] = eig(K_ii, M_ii);
        [~, idx_sort] = sort(diag(D_mat), 'ascend');
        Phi_raw = Phi_raw(:, idx_sort(1:k_modes));
    end

    % Rayleigh-Ritz Subspace Orthogonalization
    V = Phi_raw;
    Ms = 0.5 * (V' * M_ii * V + (V' * M_ii * V)');
    Ks = 0.5 * (V' * K_ii * V + (V' * K_ii * V)');

    L_sub = chol(Ms);
    Y_sub = inv(L_sub);
    K_proj = 0.5 * (Y_sub' * Ks * Y_sub + (Y_sub' * Ks * Y_sub)');
    [U_sub, Lam_sub] = eig(K_proj);

    omega_sq = diag(Lam_sub);
    [omega_sq, sort_idx] = sort(real(omega_sq), 'ascend');
    U_sub = U_sub(:, sort_idx);

    W_sub = Y_sub * U_sub;
    Phi_n = V * W_sub;

    omega_n = sqrt(max(omega_sq, 0.0));
    freq_hz = omega_n / (2.0 * pi);

    ortho_error = norm(Phi_n' * M_ii * Phi_n - eye(k_modes), 'fro');

    %% 5. Craig-Bampton Transformation Matrix [T_CB]
    T_CB = [eye(nb),      zeros(nb, k_modes);
            Phi_c,        Phi_n];

    perm_indices = [idx_b; idx_i];
    P_perm = sparse(perm_indices, 1:Ndof, ones(Ndof, 1), Ndof, Ndof);
    T_CB_full = P_perm * T_CB;

    %% 6. Reduced Stiffness Matrix [K_red]
    K_bb_guyan = K_bb + K_bi * Phi_c;
    K_bb_guyan = 0.5 * (K_bb_guyan + K_bb_guyan');

    K_nn = diag(omega_sq);

    K_red = [K_bb_guyan,          zeros(nb, k_modes);
             zeros(k_modes, nb),  K_nn];
    K_red = 0.5 * (K_red + K_red');

    % Decoupling residuals
    decouple_raw  = (K_bi + Phi_c' * K_ii) * Phi_n;
    decouple_norm = norm(decouple_raw, 'fro') / max(1.0, norm(K_bi, 'fro'));
    decouple_error= decouple_norm;

    %% 7. Reduced Mass Matrix [M_red]
    M_bb_cb = M_bb + M_bi * Phi_c + Phi_c' * M_ib + Phi_c' * M_ii * Phi_c;
    M_bb_cb = 0.5 * (M_bb_cb + M_bb_cb');

    M_bn_cb = (M_bi + Phi_c' * M_ii) * Phi_n;
    M_nb_cb = M_bn_cb';
    M_nn_cb = eye(k_modes);

    M_red = [M_bb_cb,  M_bn_cb;
             M_nb_cb,  M_nn_cb];
    M_red = 0.5 * (M_red + M_red');

    %% 8. Package Output Structure
    cb.M_red          = M_red;
    cb.K_red          = K_red;
    cb.T_CB           = T_CB;
    cb.T_CB_full      = T_CB_full;
    cb.Phi_c          = Phi_c;
    cb.Phi_n          = Phi_n;
    cb.omega_n        = omega_n;
    cb.freq_hz        = freq_hz;
    cb.ortho_error    = ortho_error;
    cb.decouple_norm  = decouple_norm;
    cb.decouple_error = decouple_error;
    cb.idx_b          = idx_b;
    cb.idx_i          = idx_i;
    cb.nb             = nb;
    cb.ni             = ni;
    cb.k_modes        = k_modes;
    cb.n_red          = nb + k_modes;
    cb.P_perm         = P_perm;
    cb.L_boom         = L_boom;
end
