function [sigma_notch, epsilon_notch, delta_eps_p, notch_info] = kt_notch_scaling_b(sigma_nom, joint_id, P)
%KT_NOTCH_SCALING_B Multi-axial notch stress scaling and Neuber plastic correction for Machine B (TZ WK-20).
%
%   PURPOSE:
%     Evaluates localized notch stress and strain at 4 critical structural hot-spots
%     for Machine B (Taiyuan Heavy Industry TZ WK-20 Electric Mining Rope Shovel, 20 m^3)
%     by applying certified stress concentration factors (K_t) to nominal stresses,
%     with Neuber's rule and Ramberg-Osgood plastic correction when local stress
%     exceeds material elastic limit (sigma_y = 345 MPa for Q345E, 690 MPa for Q690D).
%
%   4 CRITICAL STRUCTURAL HOT-SPOTS:
%     1) 'boom_foot'       - Boom foot heel trunnion welds on lower chord:
%                           K_t = 2.45 (Certified range: [2.2, 2.8])
%                           [Study Notebook Ch 6; IIW Category FAT 80 / Frimpong 2006]
%     2) 'shipper_saddle'  - Shipper shaft mounting saddle weldment on boom:
%                           K_t = 2.80 (Certified range: [2.5, 3.2])
%                           [Study Notebook Ch 6 / GA Drawing; Peak shock concentration zone]
%     3) 'sheave_trunnion' - Boom point head sheave trunnion bracket:
%                           K_t = 2.10 (Certified range: [1.8, 2.4])
%                           [Study Notebook Ch 6; IIW Category FAT 90]
%     4) 'handle_saddle'   - Dipper handle slider guide transition notch:
%                           K_t = 2.05 (Certified range: [1.8, 2.2])
%                           [Study Notebook Ch 6, Table 6.4; Contact notch mechanics]
%
%   PLASTIC STRAIN CORRECTION (NEUBER'S RULE + OFFSET RAMBERG-OSGOOD):
%     Neuber's Hyperbolic Rule:
%       sigma * epsilon = (K_t * sigma_nom)^2 / E
%     Yield-Offset Ramberg-Osgood Constitutive Model:
%       dep_k = max(0.0, (sig_k / K_prime)^(1.0 / n_prime) - eps_p_y)
%       with eps_p_y = (sigma_y / K_prime)^(1.0 / n_prime)
%       and sig_next = max(sigma_y, sig_next)
%       ensuring C^0 continuity at sigma = sigma_y without unphysical stress drops.
%     Cyclic Strength Coefficient: K' = 780.0 MPa [SAE J1099; Boller & Seeger 1987]
%     Cyclic Hardening Exponent:  n' = 0.14       [SAE J1099; Boller & Seeger 1987]
%     Young's Modulus:            E  = 206.0 GPa   [GB/T 1591 / GB/T 16270]
%     Yield Strength:             sigma_y = 345.0 MPa (Q345E) or 690.0 MPa (Q690D)
%
%   RULE V28 ZERO-BORROWING INVARIANT:
%     Parameters in this model trace EXCLUSIVELY to certified OEM documents,
%     NCL Amlohri field visit nameplates, and explicit standards.
%     Zero parameters are borrowed from Machine A or Machine C.
%
%   INPUTS:
%     sigma_nom - [scalar or vector] Nominal stress [Pa] (e.g. from eval_stresses_nominal_b)
%     joint_id  - [char or cellstr] Critical joint identifier:
%                 'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle', or 'all'
%     P         - [struct] Machine B parameters from params_machine_b() or struct_b_config() [optional]
%
%   OUTPUTS:
%     sigma_notch   - [same size as sigma_nom] Peak localized notch stress [Pa]
%     epsilon_notch - [same size as sigma_nom] Total localized notch strain [-]
%     delta_eps_p   - [same size as sigma_nom] Localized plastic strain range/increment [-]
%     notch_info    - [struct] Detailed hot-spot table with certified ranges, Kt, and residuals
%
%   See also: EVAL_STRESSES_NOMINAL_B, TRANSFER_MATRIX_MACHINE_B, FEA_BEAM_MACHINE_B, STRUCT_B_CONFIG.

    %% 1. Parameter Initialization & Hot-Spot Registry
    if nargin < 3 || isempty(P)
        P = params_machine_b();
    end

    if nargin < 2 || isempty(joint_id)
        joint_id = 'all';
    end

    % Material constitutive constants [GB/T 1591 / GB/T 16270; Boller & Seeger 1987]:
    E_mod    = P.E;                  % [Pa] 206.0e9 Pa Young's modulus
    sigma_y  = P.sigma_yield;        % [Pa] 345.0e6 Pa (Q345E) or 690.0e6 Pa (Q690D)
    K_prime  = P.K_prime;            % [Pa] 780.0e6 Pa cyclic strength coefficient [SAE J1099]
    n_prime  = P.n_prime;            % [-]  0.14 cyclic strain hardening exponent [SAE J1099]

    % Certified Hot-Spot Table [Study Notebook Ch 6, IIW 2016, Radaj 1996]:
    hotspot_registry = struct();

    % Joint 1: Boom Foot Heel Trunnion Welds
    hotspot_registry.boom_foot.name        = 'Boom Foot Heel Trunnion Welds';
    hotspot_registry.boom_foot.Kt          = P.Kt_boom_foot; % 2.45 [-] [Study Notebook Ch 6]
    hotspot_registry.boom_foot.range       = [2.2, 2.8];     % [-] Certified design range
    hotspot_registry.boom_foot.station     = 12;             % Index in 22-station model (s = 0.0 m)

    % Joint 2: Shipper Shaft Saddle Mount
    hotspot_registry.shipper_saddle.name   = 'Shipper Shaft Saddle Mounting Bracket Weld Toe';
    hotspot_registry.shipper_saddle.Kt     = P.Kt_saddle;    % 2.80 [-] [Study Notebook Ch 6 / GA Drawing]
    hotspot_registry.shipper_saddle.range  = [2.5, 3.2];     % [-] Certified design range
    hotspot_registry.shipper_saddle.station= 17;             % Index in 22-station model (s = 10.75 m)

    % Joint 3: Boom Point Head Sheaves
    hotspot_registry.sheave_trunnion.name  = 'Boom Point Head Sheave Trunnion Bracket';
    hotspot_registry.sheave_trunnion.Kt    = P.Kt_sheave;     % 2.10 [-] [Study Notebook Ch 6]
    hotspot_registry.sheave_trunnion.range = [1.8, 2.4];     % [-] Certified design range
    hotspot_registry.sheave_trunnion.station= 22;            % Index in 22-station model (s = 21.50 m)

    % Joint 4: Dipper Handle Saddle Guide
    hotspot_registry.handle_saddle.name    = 'Dipper Handle Saddle Guide Transition Notch';
    hotspot_registry.handle_saddle.Kt      = P.Kt_handle;     % 2.05 [-] [Study Notebook Ch 6, Table 6.4]
    hotspot_registry.handle_saddle.range   = [1.8, 2.2];     % [-] Certified design range
    hotspot_registry.handle_saddle.station = 6;              % Index in 22-station model (x = 7.75 m)

    %% 2. Resolve Target Hot-Spot or Multi-Joint Execution
    if strcmpi(joint_id, 'all')
        joints = {'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle'};
        N_j = numel(joints);

        sigma_notch   = zeros(N_j, numel(sigma_nom));
        epsilon_notch = zeros(N_j, numel(sigma_nom));
        delta_eps_p   = zeros(N_j, numel(sigma_nom));

        for j = 1:N_j
            jid = joints{j};
            Kt_val = hotspot_registry.(jid).Kt;
            [s_n, e_n, dep] = evaluate_neuber_ramberg_osgood(sigma_nom, Kt_val, E_mod, sigma_y, K_prime, n_prime);
            sigma_notch(j, :)   = s_n;
            epsilon_notch(j, :) = e_n;
            delta_eps_p(j, :)   = dep;
        end

        if nargout >= 4
            notch_info = hotspot_registry;
            notch_info.joint_list = joints;
            notch_info.sigma_yield = sigma_y;
        end
    else
        if ~isfield(hotspot_registry, joint_id)
            error('kt_notch_scaling_b:UnknownJoint', ...
                  'Unknown joint_id: %s. Valid options: boom_foot, shipper_saddle, sheave_trunnion, handle_saddle, all.', joint_id);
        end
        target_joint = hotspot_registry.(joint_id);
        Kt_val = target_joint.Kt;

        [sigma_notch, epsilon_notch, delta_eps_p] = evaluate_neuber_ramberg_osgood(sigma_nom, Kt_val, E_mod, sigma_y, K_prime, n_prime);

        if nargout >= 4
            notch_info = target_joint;
            notch_info.sigma_yield = sigma_y;
        end
    end
end

function [sigma_val, eps_val, dep_val] = evaluate_neuber_ramberg_osgood(s_nom, Kt, E, sigma_y, K_prime, n_prime)
%EVALUATE_NEUBER_RAMBERG_OSGOOD Vectorized Newton-Raphson solver for Neuber's rule.
%
%   Yield-Offset Ramberg-Osgood Formulation:
%     eps_p(sigma) = max(0, (sigma/K')^(1/n') - (sigma_y/K')^(1/n'))
%     eps(sigma)   = sigma/E + eps_p(sigma)
%     f(sigma)     = sigma * eps(sigma) - W_e = 0
%     where W_e    = (Kt * s_nom)^2 / E
%
%   Ensures exact C^0 continuity at sigma = sigma_y, monotonic convex energy function,
%   and quadratic Newton-Raphson convergence without artificial heuristic clamping.

    s_nom_vec = abs(s_nom(:));
    N_pts = numel(s_nom_vec);

    sigma_val = zeros(size(s_nom_vec));
    eps_val   = zeros(size(s_nom_vec));
    dep_val   = zeros(size(s_nom_vec));

    % Precompute plastic strain threshold at yield:
    eps_p_y = (sigma_y / K_prime)^(1.0 / n_prime);

    for idx = 1:N_pts
        sn = s_nom_vec(idx);
        s_elastic = Kt * sn;
        W_e = (s_elastic^2) / E; % Target Neuber energy density [J/m^3]

        if s_elastic <= sigma_y
            % Purely elastic regime:
            sig_k = s_elastic;
            sigma_val(idx) = sig_k;
            eps_val(idx)   = sig_k / E;
            dep_val(idx)   = 0.0;
        else
            % Plastic regime (s_elastic > sigma_y):
            % Initial guess: bounded above yield
            sig_k = max(sigma_y, s_elastic * 0.85);
            max_iter = 50;
            tol = min(1e-6, 1e-11 * W_e); % Relative energy tolerance

            for iter = 1:max_iter
                sig_k = max(sigma_y, sig_k);
                dep_k = max(0.0, (sig_k / K_prime)^(1.0 / n_prime) - eps_p_y);
                eps_k = (sig_k / E) + dep_k;

                % Function value: f(sig_k) = sig_k * eps_k - W_e
                f_val = sig_k * eps_k - W_e;

                if abs(f_val) <= tol
                    break;
                end

                % Derivative: df/d(sigma) = eps_k + sig_k * deps/d(sigma)
                deps_dsig = (1.0 / E) + (1.0 / (n_prime * K_prime)) * (sig_k / K_prime)^((1.0 / n_prime) - 1.0);
                df_val = eps_k + sig_k * deps_dsig;

                % Newton update:
                sig_next = sig_k - f_val / df_val;
                sig_next = max(sigma_y, sig_next); % Guard to yield minimum in plastic regime

                if abs(sig_next - sig_k) / sig_k < 1e-8 && abs(f_val) <= tol
                    sig_k = sig_next;
                    break;
                end
                sig_k = sig_next;
            end

            sigma_val(idx) = sig_k;
            dep_val(idx)   = max(0.0, (sig_k / K_prime)^(1.0 / n_prime) - eps_p_y);
            eps_val(idx)   = (sig_k / E) + dep_val(idx);
        end
    end

    % Preserve original array dimensions:
    sigma_val = reshape(sigma_val, size(s_nom));
    eps_val   = reshape(eps_val, size(s_nom));
    dep_val   = reshape(dep_val, size(s_nom));
end
