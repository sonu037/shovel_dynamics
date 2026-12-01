function [sigma_notch, epsilon_notch, delta_eps_p, notch_info] = kt_notch_scaling_c(sigma_nom, joint_id, P)
%KT_NOTCH_SCALING_C Multi-axial notch stress scaling and Neuber plastic correction for Machine C (P&H 4100XPC).
%
%   PURPOSE:
%     Evaluates localized notch stress and strain at 5 critical structural hot-spots
%     for Machine C (P&H 4100XPC Reference Machine) by applying certified stress concentration
%     factors (K_t) to nominal stresses, with Neuber's rule and Ramberg-Osgood
%     plastic correction when local stress exceeds material elastic limit (sigma_y = 345 MPa).
%
%   5 CRITICAL STRUCTURAL HOT-SPOTS:
%     1) 'boom_foot'        - Boom foot pin trunnion lug bore:
%                            K_t = 2.85 (Certified range: [2.5, 3.2])
%                            [XS-4222, p. 4; Pilkey & Pilkey 2008, Peterson Eq. 4.6]
%     2) 'shipper_saddle'   - Shipper shaft mounting saddle weld toe on boom chords:
%                            K_t = 2.50 (Certified range: [2.2, 2.8])
%                            [XS-4222, pp. 6 & 8; IIW Recommendations 2016; Radaj 1996]
%     3) 'sheave_trunnion'  - Boom point head sheave axle trunnion shoulder fillet:
%                            K_t = 2.10 (Certified range: [1.8, 2.4])
%                            [XS-4222, pp. 6 & 8; Peterson 2008, Stepped Shaft in Bending]
%     4) 'handle_saddle'    - Dipper handle sliding rack / saddle guide transition notch:
%                            K_t = 2.00 (Certified range: [1.8, 2.2])
%                            [XS-4222, p. 4; Johnson 1985 Contact Mechanics]
%     5) 'rear_torsion_box' - Rear torsion box girder junction weld toe:
%                            K_t = 3.00 (Certified range: [2.6, 3.5])
%                            [XS-3923-1, p. 2; XS-4222, p. 4; Radaj 1996 Design and Analysis of Welded Joints]
%
%   PLASTIC STRAIN CORRECTION (NEUBER'S RULE + OFFSET RAMBERG-OSGOOD):
%     Neuber's Hyperbolic Rule:
%       sigma * epsilon = (K_t * sigma_nom)^2 / E
%     Yield-Offset Ramberg-Osgood Constitutive Model (ASTM A572 Grade 50 Steel):
%       dep_k = max(0.0, (sig_k / K_prime)^(1.0 / n_prime) - eps_p_y)
%       with eps_p_y = (sigma_y / K_prime)^(1.0 / n_prime)
%       and sig_next = max(sigma_y, sig_next)
%       ensuring C^0 continuity at sigma = sigma_y without unphysical stress drops.
%     Cyclic Strength Coefficient: K' = 780.0 MPa [SAE J1099; Boller & Seeger 1987]
%     Cyclic Hardening Exponent:  n' = 0.14       [SAE J1099; Boller & Seeger 1987]
%     Young's Modulus:            E  = 205.0 GPa   [ASTM A572 Grade 50 Standard]
%     Yield Strength:             sigma_y = 345.0 MPa [ASTM A572 Grade 50 Standard]
%
%   INPUTS:
%     sigma_nom - [scalar or vector] Nominal stress [Pa] (e.g. from eval_stresses_nominal_c)
%     joint_id  - [char or cellstr] Critical joint identifier:
%                 'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle', 'rear_torsion_box', or 'all'
%     P         - [struct] Machine C parameters from params_machine_c_4100xpc() [optional]
%
%   OUTPUTS:
%     sigma_notch   - [same size as sigma_nom] Peak localized notch stress [Pa]
%     epsilon_notch - [same size as sigma_nom] Total localized notch strain [-]
%     delta_eps_p   - [same size as sigma_nom] Localized plastic strain range/increment [-]
%     notch_info    - [struct] Detailed hot-spot table with certified ranges, Kt, and residuals
%
%   See also: EVAL_STRESSES_NOMINAL_C, TRANSFER_MATRIX_MACHINE_C, FEA_BEAM_MACHINE_C.

    %% 1. Parameter Initialization & Hot-Spot Registry
    if nargin < 3 || isempty(P)
        P = params_machine_c_4100xpc();
    end

    if nargin < 2 || isempty(joint_id)
        joint_id = 'all';
    end

    % Material constitutive constants [ASTM A572; Boller & Seeger 1987]:
    E_mod    = P.E;                  % [Pa] 205.0e9 Pa Young's modulus [ASTM A572]
    sigma_y  = P.sigma_yield;        % [Pa] 345.0e6 Pa Yield strength [ASTM A572]
    K_prime  = P.K_prime;            % [Pa] 780.0e6 Pa cyclic strength coefficient [SAE J1099]
    n_prime  = P.n_prime;            % [-]  0.14 cyclic strain hardening exponent [SAE J1099]

    % Certified Hot-Spot Table [XS-4222, Pilkey 2008, IIW 2016, Peterson 2008]:
    hotspot_registry = struct();

    % Joint 1: Boom Foot Pin Joint Lug
    hotspot_registry.boom_foot.name        = 'Boom Foot Trunnion Pin Lug Bore';
    hotspot_registry.boom_foot.Kt          = P.Kt_trunnion; % 2.85 [-] [XS-4222, p. 4; Pilkey 2008]
    hotspot_registry.boom_foot.range       = [2.5, 3.2];   % [-] Certified design range
    hotspot_registry.boom_foot.station     = 12;           % Index in 22-station model (s = 0.0 m)

    % Joint 2: Shipper Shaft Saddle Mount
    hotspot_registry.shipper_saddle.name   = 'Shipper Shaft Saddle Mounting Bracket Weld Toe';
    hotspot_registry.shipper_saddle.Kt     = P.Kt_saddle;   % 2.50 [-] [XS-4222, pp. 6 & 8; IIW 2016]
    hotspot_registry.shipper_saddle.range  = [2.2, 2.8];   % [-] Certified design range
    hotspot_registry.shipper_saddle.station= 17;           % Index in 22-station model (s = 10.363 m)

    % Joint 3: Boom Point Head Sheaves
    hotspot_registry.sheave_trunnion.name  = 'Boom Point Head Sheave Trunnion Axle Fillet';
    hotspot_registry.sheave_trunnion.Kt    = P.Kt_sheave;   % 2.10 [-] [XS-4222, pp. 6 & 8; Peterson 2008]
    hotspot_registry.sheave_trunnion.range = [1.8, 2.4];   % [-] Certified design range
    hotspot_registry.sheave_trunnion.station= 22;          % Index in 22-station model (s = 20.726 m)

    % Joint 4: Dipper Handle Slider Guide
    hotspot_registry.handle_saddle.name    = 'Dipper Handle Slider Guide Transition Notch';
    hotspot_registry.handle_saddle.Kt      = P.Kt_handle;   % 2.00 [-] [XS-4222, p. 4; Johnson 1985]
    hotspot_registry.handle_saddle.range   = [1.8, 2.2];   % [-] Certified design range
    hotspot_registry.handle_saddle.station = 6;            % Index in 22-station model (x = 6.235 m)

    % Joint 5: Rear Torsion Box Girder Junction
    hotspot_registry.rear_torsion_box.name = 'Rear Torsion Box Girder Corner Weld Toe';
    hotspot_registry.rear_torsion_box.Kt   = P.Kt_torsion;  % 3.00 [-] [XS-3923-1, p. 2; XS-4222, p. 4; Radaj 1996]
    hotspot_registry.rear_torsion_box.range= [2.6, 3.5];   % [-] Certified design range
    hotspot_registry.rear_torsion_box.station= 1;          % Index in 22-station model (x = 0.0 m)

    %% 2. Resolve Target Hot-Spot or Multi-Joint Execution
    if strcmpi(joint_id, 'all')
        joints = {'boom_foot', 'shipper_saddle', 'sheave_trunnion', 'handle_saddle', 'rear_torsion_box'};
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
        error('kt_notch_scaling_c:UnknownJoint', ...
            'Unknown joint identifier ''%s''. Valid choices: ''boom_foot'', ''shipper_saddle'', ''sheave_trunnion'', ''handle_saddle'', ''rear_torsion_box'', ''all''.', joint_id);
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
    s_nom = abs(sigma_nom(:));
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
            % Plastic regime: Neuber hyperbolic target energy W_e
            W_e = (s_elastic^2) / E;

            % Yield-offset Ramberg-Osgood formulation:
            % dep_k = max(0.0, (sig_k / K_prime)^(1.0 / n_prime) - eps_p_y)
            % sig_next = max(sigma_y, sig_next)
            sig_k = max(sigma_y, s_elastic * 0.85); % Initial guess
            max_iter = 50;
            tol = min(1e-6, 1e-11 * W_e);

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

                % Newton update bounded to yield minimum:
                sig_next = sig_k - f_val / df_val;
                sig_next = max(sigma_y, sig_next);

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

    sigma_n = reshape(sigma_n, orig_shape);
    eps_n   = reshape(eps_n, orig_shape);
    dep     = reshape(dep, orig_shape);
    res     = reshape(res, orig_shape);
end
