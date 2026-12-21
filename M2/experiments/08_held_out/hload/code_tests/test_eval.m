% Code check of run_MS02_HLOAD.m (SPEC.md section 13): evaluation functions on the predictor signals.
% Run in the scratch folder that holds sig.mat and fns/:  octave-cli test_eval.m
addpath('fns');
D = load('sig.mat');
T = struct('Md',54300, 'c',-1.32, 'Izz',287900, 'fv3',3800, 'fc3',340, 'fv4',1473, 'fc4',480, 'g',9.80665, 'x_ref',1.5, 'eps_c',1e-3);
PN = {'none','Md','Izz','c','all'};
for i = 1:numel(PN), P.(PN{i}) = T; end
P.Md.Md = 1.05*T.Md; P.Izz.Izz = 1.10*T.Izz; P.c.c = T.c + 0.05;
P.all.Md = 1.05*T.Md; P.all.Izz = 1.10*T.Izz; P.all.c = T.c + 0.05;
F0 = 100e3; omega_F = 2*pi/9;
CASES.E0 = struct('name','E0', 'q3B_deg',45,  'q3A_deg',15, 'd4B',8.75,  'd4A',2.0,   'w',pi/10);
CASES.E1 = struct('name','E1', 'q3B_deg',-12, 'q3A_deg',9,  'd4B',7.325, 'd4A',0.275, 'w',0.51);
LOADS.V  = struct('name','V',  'F0_y',F0, 'F0_x',0,  'omega_Fx',pi/9, 'phi_Fx',0);
LOADS.XY = struct('name','XY', 'F0_y',F0, 'F0_x',F0, 'omega_Fx',pi/9, 'phi_Fx',pi/2);
LOADS.X  = struct('name','X',  'F0_y',0,  'F0_x',F0, 'omega_Fx',pi/9, 'phi_Fx',0);
TOL = struct('force',5e-3, 'q3mid_deg',0.5, 'd4mid_m',0.02, 'halfrange',0.05, ...
             'wiring',1e-6, 'identity',1e-6, 'forcelog',1e-6, 'equiv',1e-6, 'grid',1e-9, ...
             'S_identity_N',1, 'pred_kN',5e-3, 'loadfree_kN',2e-3, 'addendum_kN',1e-3);
PRED = local_predictions();
RUNS = {'E0','V'; 'E0','XY'; 'E0','X'; 'E1','V'; 'E1','XY'; 'E1','X'};
runs = struct();
for i = 1:size(RUNS,1)
  cs = CASES.(RUNS{i,1}); L = LOADS.(RUNS{i,2}); id = [cs.name '_' L.name];
  printf('\n=== %s\n', id);
  S = D.(id);
  C = local_evaluate(S, cs, L, T, P, PN, omega_F, 5, TOL, false);
  if strcmp(L.name,'V')
    B = S; C.H1 = local_equivalence(S, B, TOL);
    C.pass = C.pass && C.H1.pass;
  end
  C.pred = local_check_predictions(C, id, PRED, TOL, PN);
  if strcmp(L.name,'V'), C.addendum = local_check_addendum(C, cs.name, PRED, TOL, PN); end
  printf('   n window %d  pass %d\n', sum(S.t >= 5), C.pass);
  runs.(id) = C;
end
Lf = local_check_loadfree(runs, PN, TOL);
