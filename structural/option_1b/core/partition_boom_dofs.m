function [idx_b, idx_i, P_perm] = partition_boom_dofs(varargin)
%PARTITION_BOOM_DOFS Partitions 100-Element Boom DOFs into Boundary and Interior Sets.
%
%   PURPOSE:
%     Partitions the 606 global physical degrees of freedom of the 100-element
%     boom model into:
%       - 18 retained boundary DOFs (u_b): Node 1 (foot pin trunnions),
%         Node 51 (shipper shaft / crowd machinery interface), and
%         Node 101 (point head sheaves & suspension bridge cable pin).
%       - 588 condensed interior flexible DOFs (u_i): Nodes 2:50 and 52:100.
%     Also constructs the exact boolean permutation matrix P_perm such that:
%         u_phys = P_perm * [u_b; u_i]
%
%   SUPPORTED SIGNATURES:
%     [idx_b, idx_i, P_perm] = partition_boom_dofs(model)
%     [idx_b, idx_i, P_perm] = partition_boom_dofs(Ndof, b_nodes)
%     [idx_b, idx_i, P_perm] = partition_boom_dofs() % Default 606 DOFs, nodes [1, 51, 101]
%
%   OUTPUTS:
%     idx_b  : Vector of 18 boundary DOF indices (18 x 1)
%     idx_i  : Vector of 588 interior DOF indices (588 x 1)
%     P_perm : Sparse permutation matrix (606 x 606)
%
%   PROVENANCE & CITATIONS:
%     - Craig, R. R. and Bampton, M. C. C. (1968), "Coupling of Substructures
%       for Dynamic Analyses", AIAA Journal, 6(7): 1313-1319.
%     - Project MT-189: 100-element boom discretization specification.
%
%   AUTHOR: Multidisciplinary Research Team (IIT Kharagpur / CMPDI MT-189)
%   DATE:   November 2026

    %% 1. Argument Handling
    if nargin == 0
        Ndof = 606;
        b_nodes = [1, 51, 101];
    elseif nargin == 1
        if isstruct(varargin{1})
            model = varargin{1};
            Ndof = model.dofs;
            if isfield(model, 'boundary_nodes')
                b_nodes = model.boundary_nodes;
            else
                b_nodes = [1, 51, 101];
            end
        else
            Ndof = varargin{1};
            b_nodes = [1, 51, 101];
        end
    else
        Ndof = varargin{1};
        b_nodes = varargin{2};
    end

    %% 2. Boundary DOF Extraction (6 DOFs per boundary node)
    idx_b = [];
    for n = b_nodes
        node_dofs = (n - 1) * 6 + (1:6);
        idx_b = [idx_b, node_dofs]; %#ok<AGROW>
    end
    idx_b = idx_b(:);

    %% 3. Interior DOF Extraction
    all_dofs = (1:Ndof)';
    idx_i = setdiff(all_dofs, idx_b);

    %% 4. Permutation Matrix Construction
    % u_phys = P_perm * [u_b; u_i]
    nb = length(idx_b);
    ni = length(idx_i);
    assert(nb + ni == Ndof, 'Partitioning mismatch: nb + ni must equal Ndof.');

    % Construct sparse permutation matrix
    perm_indices = [idx_b; idx_i];
    P_perm = sparse(perm_indices, 1:Ndof, ones(Ndof, 1), Ndof, Ndof);
end
