function [model, cb] = build_machine_b_model(gap_options)
%BUILD_MACHINE_B_MODEL Builds 100-Element Model & CMS Reduction for Machine B (TZ WK-20).
%
%   PURPOSE:
%     Instantiates the 100-element 3D Timoshenko FEA model and Craig-Bampton
%     substructure reduction for Machine B (TZ WK-20, 20.500 m boom).
%     Enforces strict zero-borrowing parameter isolation.
%
%   OUTPUTS:
%     model : Full 100-element FEA model struct
%     cb    : 42-DOF Craig-Bampton reduced model struct (18 boundary + 24 modal)
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    if nargin < 1, gap_options = struct(); end

    this_dir = fileparts(mfilename('fullpath'));
    core_dir = fullfile(this_dir, '..', 'core');
    addpath(this_dir);
    addpath(core_dir);

    % 1. Load Parameters
    P = params_option_1b_machine_b(gap_options);

    % 2. Assemble 100-Element FEA Model
    model = assemble_boom_fea_100elem(P);

    % 3. Execute Craig-Bampton CMS Reduction
    k_modes = 24;
    cb = craig_bampton_reduction(model, k_modes);

    % 4. Validate Acceptance Criteria
    assert(cb.ortho_error < 1e-6, 'Machine B: Mass-orthogonality error >= 1e-6');
    assert(cb.decouple_error < 1e-6, 'Machine B: Stiffness block decoupling error >= 1e-6');

    fprintf('Machine B (TZ WK-20) Option 1B Model Built:\n');
    fprintf('  - Chord length: %.2f m, 100 elements, 606 DOFs -> %d reduced DOFs\n', ...
            P.L_boom, cb.n_red);
    fprintf('  - Orthogonality error: %e, Decoupling error: %e\n', ...
            cb.ortho_error, cb.decouple_error);
    fprintf('  - Fundamental frequency: %.2f Hz\n', cb.freq_hz(1));
end
