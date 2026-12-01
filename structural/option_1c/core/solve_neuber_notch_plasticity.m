function plast_res = solve_neuber_notch_plasticity(sigma_elastic, mat_params)
%SOLVE_NEUBER_NOTCH_PLASTICITY Solves cyclic Ramberg-Osgood elasto-plastic
% notch root stress and strain redistribution under Neuber's rule.
%
%   PURPOSE:
%     When peak dynamic shock loads (e.g. ST-02 drive stall 2.6 MN) drive the
%     elastic notch stress Kt * sigma_nom past the material yield strength sigma_y,
%     this function solves the coupled Neuber energy-density and Ramberg-Osgood
%     cyclic constitutive relation for true notch stress and plastic strain range.
%
%   THEORY:
%     1. Neuber's Rule (Constant Total Strain Energy Density at Notch Root):
%          sigma_local * eps_local = (sigma_elastic)^2 / E
%     2. Ramberg-Osgood Cyclic Stress-Strain Curve:
%          eps_local = (sigma_local / E) + (sigma_local / H')^(1 / n')
%     3. Coupled Nonlinear Equation:
%          f(sigma) = (sigma^2 / E) + sigma * (sigma / H')^(1 / n') - (sigma_elastic^2 / E) = 0
%     Solved via Newton-Raphson iteration with guaranteed quadratic convergence.
%
%   INPUTS:
%     sigma_elastic - Elastic hot-spot stress Kt * sigma_nom [Pa] (scalar or array)
%     mat_params    - (Optional) Struct with:
%                       .E       - Young's modulus [Pa] (default: 207e9)
%                       .sigma_y - Monotonic yield strength [Pa] (default: 345e6)
%                       .H_prime - Cyclic strength coefficient [Pa] (default: 780e6)
%                       .n_prime - Cyclic strain hardening exponent (default: 0.150)
%
%   OUTPUTS:
%     plast_res - Struct with:
%       .sigma_local   - True redistributed local notch stress [Pa]
%       .eps_local     - True total notch strain [m/m]
%       .delta_eps_p   - True plastic strain excursion range [m/m]
%       .is_plastic    - Logical array indicating yielded notch elements
%       .relax_ratio   - Stress relaxation factor sigma_local / sigma_elastic
%       .iterations    - Number of Newton-Raphson iterations
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 2 || isempty(mat_params)
        E       = 207.0e9; % [Pa] Structural steel
        sigma_y = 345.0e6; % [Pa] ASTM A572 Gr 50 / Q345 yield
        H_prime = 780.0e6; % [Pa] Cyclic strength coefficient
        n_prime = 0.150;   % Cyclic strain hardening exponent
    else
        E       = mat_params.E;
        sigma_y = mat_params.sigma_y;
        H_prime = mat_params.H_prime;
        n_prime = mat_params.n_prime;
    end

    s_e = abs(sigma_elastic);
    sgn = sign(sigma_elastic);
    sgn(sgn == 0) = 1.0;

    s_local = zeros(size(s_e));
    eps_tot = zeros(size(s_e));
    eps_p   = zeros(size(s_e));
    is_plast= false(size(s_e));
    iter_cnt= zeros(size(s_e));

    % Loop over elements
    for idx = 1:numel(s_e)
        s_val = s_e(idx);

        if s_val <= sigma_y
            % Purely elastic regime
            s_local(idx)  = s_val;
            eps_tot(idx)  = s_val / E;
            eps_p(idx)    = 0.0;
            is_plast(idx) = false;
            iter_cnt(idx) = 0;
        else
            % Plastic notch yielding: Solve coupled Neuber - Ramberg-Osgood
            is_plast(idx) = true;
            target_energy = (s_val^2) / E;

            % Initial guess: start near yield strength
            s_cur = sigma_y + 0.1 * (s_val - sigma_y);
            max_iter = 50;
            tol = 1e-9 * target_energy;

            for it = 1:max_iter
                % Function value: f(s) = (s^2 / E) + s * (s / H')^(1/n') - target_energy
                term_p = (s_cur / H_prime)^(1.0 / n_prime);
                f_val  = (s_cur^2 / E) + s_cur * term_p - target_energy;

                if abs(f_val) < tol
                    break;
                end

                % Derivative: f'(s) = (2*s / E) + (1 + 1/n') * (s / H')^(1/n')
                df_ds = (2.0 * s_cur / E) + (1.0 + 1.0 / n_prime) * term_p;

                % Newton step with step bounding
                step = f_val / df_ds;
                s_cur = max(0.5 * sigma_y, s_cur - step);
            end

            s_local(idx)  = s_cur;
            eps_p_val     = (s_cur / H_prime)^(1.0 / n_prime);
            eps_p(idx)    = eps_p_val;
            eps_tot(idx)  = (s_cur / E) + eps_p_val;
            iter_cnt(idx) = it;
        end
    end

    % Restore sign
    s_local = s_local .* sgn;

    % Relaxation ratio
    relax = s_local ./ max(abs(sigma_elastic), 1.0);

    % Package output
    plast_res.sigma_local = s_local;
    plast_res.eps_local   = eps_tot;
    plast_res.delta_eps_p = eps_p;
    plast_res.is_plastic  = is_plast;
    plast_res.relax_ratio = relax;
    plast_res.iterations  = iter_cnt;
    plast_res.sigma_y     = sigma_y;
    plast_res.E           = E;
end
