function [cb_model] = opt1b_ref_cb(K, M, mesh_data, k_modes)
%OPT1B_REF_CB Reference Oracle: Craig-Bampton CMS Reduction.
%   Reduces 606 physical DOFs to 30 generalized coordinates (18 boundary + 12 modal).
%   Rigorous proof: Off-diagonal stiffness coupling K_bn is identically zero.
%   Fixed-interface normal modes satisfy mass-orthonormality: Phi_n' * M_ii * Phi_n = I.
%
%   OUTPUTS:
%     cb_model - Struct containing reduced matrices M_red, K_red, T_CB, Phi_c, Phi_n,
%                frequencies, orthogonality errors, decoupling errors.
%
%   Reference: explorer_cb_theory / Project MT-189

    if nargin < 4 || isempty(k_modes); k_modes = 12; end

    Ndof = size(K, 1);
    idx_b = mesh_data.idx_b;
    idx_i = mesh_data.idx_i;
    nb = length(idx_b);
    ni = length(idx_i);

    % Partitioned blocks
    K_bb = K(idx_b, idx_b);
    K_bi = K(idx_b, idx_i);
    K_ib = K(idx_i, idx_b);
    K_ii = K(idx_i, idx_i);

    M_bb = M(idx_b, idx_b);
    M_bi = M(idx_b, idx_i);
    M_ib = M(idx_i, idx_b);
    M_ii = M(idx_i, idx_i);

    % 1. Static constraint modes: Phi_c = -K_ii \ K_ib (588 x 18)
    Phi_c = -K_ii \ K_ib;

    % 2. Fixed-interface normal modes
    % Generalized symmetric eigenvalue problem: K_ii * phi = omega^2 * M_ii * phi
    try
        [Phi_n_raw, D_mat] = eigs(sparse(K_ii), sparse(M_ii), k_modes, 'smallestabs');
    catch
        % Fallback for dense matrices
        [Phi_n_raw, D_mat] = eig(K_ii, M_ii);
        [d_sort, idx_sort] = sort(diag(D_mat), 'ascend');
        Phi_n_raw = Phi_n_raw(:, idx_sort(1:k_modes));
    end

    % Rayleigh-Ritz Subspace Orthogonalization (ensures exact M-orthonormality)
    V = Phi_n_raw;
    Ms = 0.5 * (V' * M_ii * V + (V' * M_ii * V)');
    Ks = 0.5 * (V' * K_ii * V + (V' * K_ii * V)');

    % Factorize subspace mass
    L_sub = chol(Ms);
    Y_sub = inv(L_sub);
    K_proj = 0.5 * (Y_sub' * Ks * Y_sub + (Y_sub' * Ks * Y_sub)');
    [U_sub, Lam_sub] = eig(K_proj);

    % Sort modes ascending by frequency
    omega_sq = diag(Lam_sub);
    [omega_sq, sort_idx] = sort(real(omega_sq), 'ascend');
    U_sub = U_sub(:, sort_idx);

    W_sub = Y_sub * U_sub;
    Phi_n = V * W_sub;

    omega_n = sqrt(max(0, omega_sq));
    freq_hz = omega_n / (2.0 * pi);

    % 3. Craig-Bampton transformation matrix in partitioned coordinates
    T_CB = [eye(nb), zeros(nb, k_modes);
            Phi_c,   Phi_n];

    % 4. Reduced stiffness matrix K_red
    K_bb_guyan = K_bb + K_bi * Phi_c;
    K_bb_guyan = 0.5 * (K_bb_guyan + K_bb_guyan');
    K_red = [K_bb_guyan,          zeros(nb, k_modes);
             zeros(k_modes, nb),   diag(omega_sq)];

    % 5. Reduced mass matrix M_red
    M_bb_cb = M_bb + M_bi * Phi_c + Phi_c' * M_ib + Phi_c' * M_ii * Phi_c;
    M_bn_cb = (M_bi + Phi_c' * M_ii) * Phi_n;
    M_nb_cb = M_bn_cb';
    M_nn_cb = eye(k_modes);

    M_red = [M_bb_cb, M_bn_cb;
             M_nb_cb, M_nn_cb];

    % Symmetrize
    K_red = 0.5 * (K_red + K_red');
    M_red = 0.5 * (M_red + M_red');

    % Orthogonality and decoupling error norms
    ortho_error   = norm(Phi_n' * M_ii * Phi_n - eye(k_modes), 'fro');
    decouple_raw  = (K_bi + Phi_c' * K_ii) * Phi_n;
    decouple_norm = norm(decouple_raw, 'fro') / max(1.0, norm(K_bi, 'fro'));

    % Package output struct
    cb_model.M_red         = M_red;
    cb_model.K_red         = K_red;
    cb_model.T_CB          = T_CB;
    cb_model.Phi_c         = Phi_c;
    cb_model.Phi_n         = Phi_n;
    cb_model.omega_n       = omega_n;
    cb_model.freq_hz       = freq_hz;
    cb_model.ortho_error   = ortho_error;
    cb_model.decouple_norm = decouple_norm;
    cb_model.K_bb_guyan    = K_bb_guyan;
    cb_model.idx_b         = idx_b;
    cb_model.idx_i         = idx_i;
    cb_model.nb            = nb;
    cb_model.ni            = ni;
    cb_model.k_modes       = k_modes;
    cb_model.n_red         = nb + k_modes;
end
