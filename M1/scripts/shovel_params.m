function P = shovel_params(variant)
%SHOVEL_PARAMS  Single source of truth for the 2-DOF cable-shovel model.
%
%  P = shovel_params()        -> same as shovel_params("M1")
%  P = shovel_params("M1")    -> frozen M1 model ShovelSimulatorr2025b.slx
%                                (no Coulomb friction in the plant; July 2026
%                                Stage-1 results were produced in this state)
%  P = shovel_params("M1C")   -> M1C model ShovelSimulatorr2025b_M1C.slx
%                                (M1 + Coulomb friction on both joints)
%
%  The two variants share every parameter VALUE. They differ only in the
%  flags that say which friction terms the plant contains, so one file
%  describes both models without either overwriting the other (2026-12-02).
%
%  Every consumer reads THIS file:
%   1) ShovelSimulator_v4.slx  -> Model Properties > Callbacks > InitFcn:
%           P = shovel_params;
%      then reference P.m, P.Izz, P.fv3_degs, ... inside the block dialogs
%      instead of typing numbers.
%   2) shovel_math MATLAB Function block -> declare m, c, Izz, fv3, fv4, g
%      as Parameter-scope arguments (Ports & Data Manager) bound to P.*
%   3) validate_and_identify_4.m -> P = shovel_params;
%
%  Rationale: v3 script comments contradicted the .slx (claimed Izz=839,000
%  and fv3=340 while the model held 287,900 and 3,800). Duplication caused
%  that drift; this file removes the duplication.
%
%  All values traceable to Rasuli, Tafazoli & Dunford (IEEE 2014), Table II
%  (dynamic identification case), except geometry offsets which are the v4
%  planar-model construction.

arguments
    variant (1,1) string {mustBeMember(variant, ["M1", "M1C"])} = "M1"
end
P.variant  = char(variant);

% ---- Gravity ----------------------------------------------------------
P.g        = 9.80665;      % m/s^2

% ---- Dipper handle body (Rasuli Table II) -----------------------------
P.m        = 54300;        % kg      Md, dipper+handle mass
P.L_COG    = 2.82;         % m       COM offset used in the CAD/Simscape body
P.x_ref    = 1.50;         % m       rigid transform offset along slide axis
P.c        = P.x_ref - P.L_COG;   % = -1.32 m  net in-plane lever offset
                           %          lever arm r(t) = d_4(t) + P.c

% ---- Rotational inertia -----------------------------------------------
% RESOLVED 2026-07-23 (claims.md line 13, status V): Rasuli Table II /
% thesis Table 6 reports 287,900 kg*m^2 as the ABOUT-COM Izz3. The parameter
% vector Phi carries the composite (Izz3 + Md*L_COG_Offset^2) separately, so
% the parallel-axis usage (Izz + Md*r^2) in the saddle equation does not
% double-count. The Simscape body uses this as the COM value on the axis
% parallel to the spin axis.
P.Izz = 287900;            % kg*m^2, about the COM of the dipper+handle body

% ---- Joint friction (Rasuli Table II) ---------------------------------
P.fv3      = 3800;         % N*m*s/rad  revolute (saddle) viscous
P.fv3_degs = P.fv3*pi/180; % = 66.3225 N*m/(deg/s), the unit the Simscape
                           %   Revolute Joint dialog expects (VERIFIED in
                           %   .slx: DampingCoefficient = 66.322512)
P.fc3      = 340;          % N*m        revolute Coulomb  (M1: not in plant; M1C: -340*tanh(w/0.0003))
P.fv4      = 1473;         % N*s/m      prismatic (crowd) viscous (in both models)
P.fc4      = 480;          % N          prismatic Coulomb (M1: not in plant; M1C: -480*tanh(v/0.002))
P.eps3     = 0.0003;       % rad/s      tanh width of the M1C revolute Coulomb block
P.eps4     = 0.002;        % m/s        tanh width of the M1C prismatic Coulomb block
                           %   NOTE: the M1C MATLAB Function blocks hold their
                           %   own copies of 340, 480, 0.0003 and 0.002; keep
                           %   these four values equal to them.

% ---- Flags describing what the .slx actually contains -----------------
switch P.variant
    case 'M1'    % ShovelSimulatorr2025b.slx: viscous friction only
        P.model_file             = 'ShovelSimulatorr2025b';
        P.model_has_coulomb_rev  = false;
        P.model_has_coulomb_pris = false;
    case 'M1C'   % ShovelSimulatorr2025b_M1C.slx: viscous + Coulomb on both joints
        P.model_file             = 'ShovelSimulatorr2025b_M1C';
        P.model_has_coulomb_rev  = true;  % via External Force and Torque  (SID 65)
        P.model_has_coulomb_pris = true;  % via External Force and Torque1 (SID 74)
end
P.model_has_coulomb = P.model_has_coulomb_rev && P.model_has_coulomb_pris; % legacy flag
end
