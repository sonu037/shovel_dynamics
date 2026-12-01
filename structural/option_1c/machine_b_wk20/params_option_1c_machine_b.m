function P = params_option_1c_machine_b()
%PARAMS_OPTION_1C_MACHINE_B Certified Parameter Set for Machine B (TZ WK-20) under Option 1C.
%
%   STRICT ZERO-BORROWING ISOLATION:
%     Parameters in this file trace EXCLUSIVELY to certified OEM documents,
%     field nameplates, and GB standards. Zero numbers are borrowed from Machine A.
%
%   PROVENANCE CITATIONS:
%     - [V: OEM Spec] '3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications.docx'
%     - [V: Photo] Oct 2026 Field Visit Nameplates (YJ56B1, YJ80A1, S120)
%     - [GB] Chinese National Standard GB/T 1591-2018 (Q345E)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if exist('params_option_1b_machine_b', 'file')
        P = params_option_1b_machine_b();
    else
        error('Base parameter file params_option_1b_machine_b not found.');
    end

    P.model_option = 'Option 1C (Dynamic Stress Transfer Tensor & Plasticity)';
    P.B_dipper     = 3.10;     % [m] Dipper lip width
    P.W_tip        = 2.10;     % [m] Point sheave pin stance width
    P.sigma_yield  = 345.0e6;  % [Pa] Q345E / GB/T 1591-2018 yield strength
    P.H_prime      = 780.0e6;  % [Pa] Cyclic strength coefficient
    P.n_prime      = 0.150;    % Cyclic strain hardening exponent
end
