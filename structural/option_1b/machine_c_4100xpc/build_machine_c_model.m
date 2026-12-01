function model = build_machine_c_model()
%BUILD_MACHINE_C_MODEL Builds 100-Element 3D Timoshenko Boom FEA Model for Machine C (P&H 4100XPC).
%
%   PURPOSE:
%     Instantiates the full 100-element 3D Timoshenko beam model (101 nodes,
%     606 DOFs) for Machine C using certified OEM parameter provenance.
%
%   OUTPUT:
%     model : Struct containing K, M, nodes, elements, boundary/interior DOFs,
%             mesh metadata, and certified Machine C parameters.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    % Ensure core and machine directories are on MATLAB search path
    this_dir = fileparts(mfilename('fullpath'));
    core_dir = fullfile(this_dir, '..', 'core');
    addpath(this_dir);
    addpath(core_dir);

    % Load certified parameter set
    P = params_option_1b_machine_c();

    % Assemble 100-element FEA model
    model = assemble_boom_fea_100elem(P);
    
    fprintf('Machine C (P&H 4100XPC) 100-Element Model Assembled:\n');
    fprintf('  - Elements: %d, Nodes: %d, Physical DOFs: %d\n', ...
            model.mesh_data.Ne, model.mesh_data.Nn, model.dofs);
    fprintf('  - Chord length: %.3f m, Element length Le: %.4f m\n', ...
            P.L_boom, model.mesh_data.Le);
    fprintf('  - Boundary Nodes: Foot (Node 1), Shipper (Node 51), Sheaves (Node 101)\n');
    fprintf('  - Retained Boundary DOFs: %d, Interior DOFs: %d\n', ...
            length(model.boundary_dofs), length(model.interior_dofs));
end
