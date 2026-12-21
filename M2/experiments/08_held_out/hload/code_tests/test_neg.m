% Code check of run_MS02_HLOAD.m (SPEC.md section 13): the gates and predictions can fail.
% Run in the scratch folder that holds sig.mat and fns/:  octave-cli test_neg.m
addpath('fns');
D = load('sig.mat');
T = struct('Md',54300, 'c',-1.32, 'Izz',287900, 'fv3',3800, 'fc3',340, 'fv4',1473, 'fc4',480, 'g',9.80665, 'x_ref',1.5, 'eps_c',1e-3);
PN = {'none','Md','Izz','c','all'};
for i = 1:numel(PN), P.(PN{i}) = T; end
P.Md.Md = 1.05*T.Md; P.Izz.Izz = 1.10*T.Izz; P.c.c = T.c + 0.05; P.all.Md = 1.05*T.Md; P.all.Izz = 1.10*T.Izz; P.all.c = T.c + 0.05;
TOL = struct('force',5e-3, 'q3mid_deg',0.5, 'd4mid_m',0.02, 'halfrange',0.05, 'wiring',1e-6, 'identity',1e-6, 'forcelog',1e-6, 'equiv',1e-6, 'grid',1e-9, 'S_identity_N',1, 'pred_kN',5e-3, 'loadfree_kN',2e-3, 'addendum_kN',1e-3);
PRED = local_predictions();
cs = struct('name','E0', 'q3B_deg',45,  'q3A_deg',15, 'd4B',8.75,  'd4A',2.0,   'w',pi/10);
L = struct('name','XY', 'F0_y',1e5, 'F0_x',1e5, 'omega_Fx',pi/9, 'phi_Fx',pi/2);
printf('--- N1: plant applied +Fx but log says -Fx (sign convention wrong)\n');
S = D.E0_XY; S.Fx = -S.Fx;
L2 = L; L2.phi_Fx = pi/2 + pi;   % so that G1 compares to the same (wrong) command
C = local_evaluate(S, cs, L2, T, P, PN, 2*pi/9, 5, TOL, false); printf('pass %d G4 %d\n', C.pass, C.G4);
Pc = local_check_predictions(C, 'E0_XY', PRED, TOL, PN);
printf('--- N2: measured saddle torque 0.1 %% high\n');
S = D.E0_XY; S.tau3_cmd = 1.001*S.tau3_cmd; S.tau_3 = S.tau3_cmd - S.tau3_coul;
C = local_evaluate(S, cs, L, T, P, PN, 2*pi/9, 5, TOL, false); printf('pass %d G4 %d\n', C.pass, C.G4);
Pc = local_check_predictions(C, 'E0_XY', PRED, TOL, PN);
printf('--- N3: copy differs from P08B plant by 1e-5 in q3\n');
S = D.E0_V; B = S; S.q_3 = S.q_3*(1+1e-5); H = local_equivalence(S, B, TOL);
