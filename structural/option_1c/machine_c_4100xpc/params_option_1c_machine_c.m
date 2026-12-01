function P = params_option_1c_machine_c()
%PARAMS_OPTION_1C_MACHINE_C Certified Parameter Set for Machine C (P&H 4100XPC) under Option 1C.
%
%   PROVENANCE CITATIONS:
%     [P1] Joy Global / P&H Mining Equipment: Specification Brochure XS-3923-1 (Form 2AG-207)
%     [P2] Joy Global / P&H MinePro Services: Assembly Procedure Manual XS-4222 (PDF408)
%     [M]  ASTM A572 Grade 50 Standard Specification for High-Strength Low-Alloy Structural Steel
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    % Inherit complete verified baseline parameters
    if exist('params_option_1b_machine_c', 'file')
        P = params_option_1b_machine_c();
    else
        error('Base parameter file params_option_1b_machine_c not found.');
    end

    % Option 1C specific parameters:
    P.model_option = 'Option 1C (Dynamic Stress Transfer Tensor & Plasticity)';
    P.B_dipper     = 3.90; % [m] Dipper lip width (12 ft 9 in) [XS-3923-1, p. 2]
    P.W_tip        = 2.40; % [m] Point sheave pin stance width [XS-4222, p. 4]
    P.sigma_yield  = 345.0e6; % [Pa] ASTM A572 Gr 50 yield strength
    P.H_prime      = 780.0e6; % [Pa] Cyclic strength coefficient
    P.n_prime      = 0.150;   % Cyclic strain hardening exponent
end
