function P = params_option_1c_machine_a()
%PARAMS_OPTION_1C_MACHINE_A Certified Parameter Set for Machine A (P&H 2100BL) under Option 1C.
%
%   PROVENANCE CITATIONS:
%     - Multibody & Inertial: Rasuli et al. (IEEE T-ASE 2014), Table II.
%     - Kinematics & Boom: Rasuli PhD Thesis (UBC 2012), Sections 3.1-3.2.
%     - Structural Cross-Section: Frimpong et al. (2004, 2006).
%     - Material Specifications: ASTM A572 Grade 50.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if exist('params_option_1b_machine_a', 'file')
        P = params_option_1b_machine_a();
    else
        error('Base parameter file params_option_1b_machine_a not found.');
    end

    P.model_option = 'Option 1C (Dynamic Stress Transfer Tensor & Plasticity)';
    P.B_dipper     = 2.40;     % [m] Dipper lip width
    P.W_tip        = 1.80;     % [m] Point sheave pin stance width
    P.sigma_yield  = 345.0e6;  % [Pa] ASTM A572 Gr 50 yield strength
    P.H_prime      = 780.0e6;  % [Pa] Cyclic strength coefficient
    P.n_prime      = 0.150;    % Cyclic strain hardening exponent
end
