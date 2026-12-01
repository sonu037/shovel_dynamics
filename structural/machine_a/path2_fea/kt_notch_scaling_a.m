function [sigma_notch, epsilon_notch, delta_eps_p, notch_info] = kt_notch_scaling_a(sigma_nom, joint_id, P)
%KT_NOTCH_SCALING_A Local multi-axial notch stress scaling and Neuber plastic correction for Machine A.
%
%   PURPOSE:
%     Evaluates localized notch stress and strain at critical structural hot-spots
%     for Machine A (P&H 2100BL Benchmark) by applying certified stress concentration
%     factors (K_t) to nominal stresses, with Neuber's rule and Ramberg-Osgood
%     plastic correction when nominal stress exceeds material elastic limit.
%
%   CRITICAL STRUCTURAL HOT-SPOTS:
%     1) 'boom_foot'        - Boom foot pin trunnion lug bore:
%                            K_t = 2.85 (Certified range: [2.5, 3.2])
%                            [Pilkey & Pilkey 2008, Peterson Eq. 4.6; ESDU 76008]
%     2) 'shipper_saddle'   - Shipper shaft mounting saddle weld toe on boom top:
%                            K_t = 2.45 (Certified range: [2.2, 2.8])
%                            [IIW Recommendations 2016; Radaj 1996]
%     3) 'sheave_trunnion'  - Boom point sheave trunnion stepped axle shoulder:
%                            K_t = 1.95 (Certified range: [1.8, 2.4])
%                            [Peterson 2008, Stepped Cylindrical Shaft in Bending]
%     4) 'handle_saddle'    - Dipper handle sliding rack / saddle contact notch:
%                            K_t = 2.05 (Certified range: [1.8, 2.2])
%                            [Johnson 1985 Contact Mechanics; Frimpong 2006]
%
%   PLASTIC STRAIN CORRECTION (NEUBER'S RULE + OFFSET RAMBERG-OSGOOD):
%     Neuber's Hyperbolic Rule:
%       sigma * epsilon = (K_t * sigma_nom)^2 / E
%     Yield-Offset Ramberg-Osgood Constitutive Model (ASTM A572 Grade 50 Steel):
%       epsilon = (sigma / E) + max(0, (sigma / K')^(1 / n') - (sigma_y / K')^(1 / n'))
%       ensuring C^0 continuity at sigma = sigma_y without unphysical stress drops.
%     Cyclic Strength Coefficient: K' = 780.0 MPa [Boller & Seeger 1987; SAE Fatigue Handbook]
%     Cyclic Hardening Exponent:  n' = 0.14       [Boller & Seeger 1987; SAE Fatigue Handbook]
%     Young's Modulus:            E  = 205.0 GPa   [ASTM A572 Grade 50 Standard]
%     Yield Strength:             sigma_y = 345.0 MPa [ASTM A572 Grade 50 Standard]
%
%   INPUTS:
%     sigma_nom - [scalar or vector] Nominal stress [Pa] (e.g. from eval_stresses_nominal_a)
%     joint_id  - [char or cellstr] Critical joint identifier:
%                 'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle', or 'all'
%     P         - [struct] Machine A parameters from params_machine_a() [optional]
%
%   OUTPUTS:
%     sigma_notch   - [same size as sigma_nom] Peak localized notch stress [Pa]
%     epsilon_notch - [same size as sigma_nom] Total localized notch strain [-]
%     delta_eps_p   - [same size as sigma_nom] Localized plastic strain range/increment [-]
%     notch_info    - [struct] Detailed hot-spot table with certified ranges, Kt, and residuals
%
%   See also: EVAL_STRESSES_NOMINAL_A, TRANSFER_MATRIX_MACHINE_A, FEA_BEAM_MACHINE_A.

    %% 1. Parameter Initialization & Hot-Spot Registry
    if nargin < 3 || isempty(P)
        P = params_machine_a();
    end

    if nargin < 2 || isempty(joint_id)
        joint_id = 'all';
    end

    % Material constitutive constants [ASTM A572 Grade 50; Boller & Seeger 1987]:
    E_mod    = P.E;                  % [Pa] 205.0e9 Pa Young's modulus [ASTM A572]
    sigma_y  = P.sigma_yield;        % [Pa] 345.0e6 Pa Yield strength [ASTM A572]
    K_prime  = 780.0e6;              % [Pa] 780 MPa cyclic strength coefficient [SAE J1099]
    n_prime  = 0.14;                 % [-]  0.14 cyclic strain hardening exponent [SAE J1099]

    % Certified Hot-Spot Table [Pilkey 2008; IIW 2016; Peterson 2008]:
    hotspot_registry = struct();

    % Joint 1: Boom Foot Pin Joint Lug
    hotspot_registry.boom_foot.name      = 'Boom Foot Trunnion Pin Lug Bore';
    hotspot_registry.boom_foot.Kt        = 2.85;     % [-] Verified nominal Kt [Pilkey 2008]
    hotspot_registry.boom_foot.range     = [2.5, 3.2]; % [-] Certified design range
    hotspot_registry.boom_foot.station   = 12;       % Index in 22-station model (s = 0.0 m)

    % Joint 2: Shipper Shaft Saddle Mount
    hotspot_registry.shipper_saddle.name = 'Shipper Shaft Saddle Bracket Fillet Weld Toe';
    hotspot_registry.shipper_saddle.Kt   = 2.45;     % [-] Verified nominal Kt [IIW 2016]
    hotspot_registry.shipper_saddle.range= [2.2, 2.8]; % [-] Certified design range
    hotspot_registry.shipper_saddle.station = 17;    % Index in 22-station model (s = 9.15 m)

    % Joint 3: Boom Point Sheave Trunnions
    hotspot_registry.sheave_trunnion.name = 'Boom Point Sheave Trunnion Axle Shoulder Fillet';
    hotspot_registry.sheave_trunnion.Kt   = 1.95;    % [-] Verified nominal Kt [Peterson 2008]
    hotspot_registry.sheave_trunnion.range= [1.8, 2.4]; % [-] Certified design range
    hotspot_registry.sheave_trunnion.station = 22;   % Index in 22-station model (s = 18.30 m)

    % Joint 4: Dipper Handle Saddle Notch
    hotspot_registry.handle_saddle.name   = 'Dipper Handle Saddle Slider Transition Notch';
    hotspot_registry.handle_saddle.Kt     = 2.05;    % [-] Verified nominal Kt [Johnson 1985]
    hotspot_registry.handle_saddle.range  = [1.8, 2.2]; % [-] Certified design range
    hotspot_registry.handle_saddle.station = 6;      % Index in 22-station model (x = 6.0 m)

    %% 2. Resolve Target Hot-Spot or Multi-Joint Execution
    if strcmpi(joint_id, 'all')
        % Evaluate for all 4 critical joints and pack into structured output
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
            notch_info.hotspot_registry = hotspot_registry;
            notch_info.joints           = joints;
            notch_info.sigma_notch_map  = sigma_notch;
            notch_info.epsilon_notch_map= epsilon_notch;
            notch_info.delta_eps_p_map  = delta_eps_p;
        end
        return;
    end

    % Single joint evaluation:
    if isfield(hotspot_registry, joint_id)
        Kt_val = hotspot_registry.(joint_id).Kt;
        valid_range = hotspot_registry.(joint_id).range;
    else
        error('kt_notch_scaling_a:UnknownJoint', ...
            'Unknown joint identifier ''%s''. Valid choices: ''boom_foot'', ''shipper_saddle'', ''sheave_trunnion'', ''handle_saddle'', ''all''.', joint_id);
    end

    %% 3. Evaluate Neuber's Rule with Ramberg-Osgood Plastic Correction
    [sigma_notch, epsilon_notch, delta_eps_p, residuals] = ...
        evaluate_neuber_ramberg_osgood(sigma_nom, Kt_val, E_mod, sigma_y, K_prime, n_prime);

    %% 4. Assemble Output Metadata
    if nargout >= 4
        notch_info.joint_id         = joint_id;
        notch_info.joint_name       = hotspot_registry.(joint_id).name;
        notch_info.Kt               = Kt_val;
        notch_info.certified_range  = valid_range;
        notch_info.in_range         = (Kt_val >= valid_range(1)) && (Kt_val <= valid_range(2));
        notch_info.E                = E_mod;
        notch_info.sigma_yield      = sigma_y;
        notch_info.K_prime          = K_prime;
        notch_info.n_prime          = n_prime;
        notch_info.is_plastic       = (Kt_val * abs(sigma_nom) > sigma_y);
        notch_info.neuber_residuals = residuals;
        notch_info.hotspot_registry = hotspot_registry;
    end
end

function [sigma_n, eps_n, dep, res] = evaluate_neuber_ramberg_osgood(sigma_nom, Kt, E, sigma_y, K_prime, n_prime)
%EVALUATE_NEUBER_RAMBERG_OSGOOD Solves Neuber-Ramberg-Osgood equation via Newton-Raphson.

    orig_shape = size(sigma_nom);
    s_nom = abs(sigma_nom(:)); % [Pa] Work with absolute values, restore sign at end
    sign_nom = sign(sigma_nom(:));
    sign_nom(sign_nom == 0) = 1.0;

    N_pts = numel(s_nom);
    sigma_n = zeros(N_pts, 1);
    eps_n   = zeros(N_pts, 1);
    dep     = zeros(N_pts, 1);
    res     = zeros(N_pts, 1);

    % Plastic strain threshold at yield under Ramberg-Osgood power law:
    eps_p_y = (sigma_y / K_prime)^(1.0 / n_prime);

    for i = 1:N_pts
        sn = s_nom(i);
        s_elastic = Kt * sn; % [Pa] Pseudo-elastic notch stress

        if s_elastic <= sigma_y
            % Purely linear-elastic regime:
            sigma_val = s_elastic;
            eps_val   = s_elastic / E;
            dep_val   = 0.0;
            res_val   = 0.0;
        else
            % Plastic regime: Neuber hyperbolic rule target energy W_e
            % W_e = (Kt * sigma_nom)^2 / E
            W_e = (s_elastic^2) / E;

            % Yield-offset Ramberg-Osgood formulation:
            % eps_p(sigma) = max(0, (sigma / K')^(1/n') - (sigma_y / K')^(1/n'))
            % Continuous and monotonic above sigma_y with zero plastic strain jump.
            sig_k = max(sigma_y, s_elastic * 0.85); % Initial guess above yield
            max_iter = 50;
            tol = min(1e-6, 1e-11 * W_e); % Convergence tolerance relative to energy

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
                % deps/d(sigma) = (1/E) + (1/(n'*K')) * (sig_k/K')^(1/n' - 1)
                deps_dsig = (1.0 / E) + (1.0 / (n_prime * K_prime)) * (sig_k / K_prime)^((1.0 / n_prime) - 1.0);
                df_val = eps_k + sig_k * deps_dsig;

                % Newton update:
                sig_next = sig_k - f_val / df_val;
                sig_next = max(sigma_y, sig_next); % Bound to yield minimum in plastic regime

                if abs(sig_next - sig_k) / sig_k < 1e-8 && abs(f_val) <= tol
                    sig_k = sig_next;
                    break;
                end
                sig_k = sig_next;
            end

            sigma_val = sig_k;
            dep_val   = max(0.0, (sigma_val / K_prime)^(1.0 / n_prime) - eps_p_y);
            eps_val   = (sigma_val / E) + dep_val;
            res_val   = abs(sigma_val * eps_val - W_e);
        end

        sigma_n(i) = sign_nom(i) * sigma_val;
        eps_n(i)   = sign_nom(i) * eps_val;
        dep(i)     = dep_val;
        res(i)     = res_val;
    end

    % Restore original input matrix dimensions:
    sigma_n = reshape(sigma_n, orig_shape);
    eps_n   = reshape(eps_n, orig_shape);
    dep     = reshape(dep, orig_shape);
    res     = reshape(res, orig_shape);
end
