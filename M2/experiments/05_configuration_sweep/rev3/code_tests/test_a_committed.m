% The COMMITTED acceptance (a) block of run_MS02P05_configuration.m (15d918e), run on the
% R2026b result of the same simulation (R0 batch, MS02P02-rev2 case A) as the read-back.
source('a_funcs.m');
global STUB
function Rk = local_run(mdl, mw, Aq3, Bq3, w, args, caseName, outDir, doSave)
  global STUB; if Aq3 == 15, Rk = STUB.Ra; else, Rk = STUB.Rc; end
end
L = @(f) getfield(load(f), 'R');
B = L('base.mat'); p26 = L('p02A_2026b.mat'); c25 = L('control_2025b.mat'); rb25 = L('readback_2025b.mat');
base = {}; stamp = 'TEST'; outDir = tempdir; doSave = false; mdl = 'M2_LoadInjection_P05'; mw = []; w0 = pi/10;
printf('##### C1 committed (a), read-back = R2026b result (prediction for an unchanged R0 rerun)\n');
STUB = struct('Ra', p26, 'Rc', c25); source('a_block_committed.m'); okA = ~ACC.a.pass;
printf('##### C2 committed (a), read-back = 18 Nov R2025b file (as archived)\n');
STUB = struct('Ra', rb25, 'Rc', c25); source('a_block_committed.m'); okB = ACC.a.pass;
printf('##### committed (a) fails on the R2026b result and passes on the archived one: %s\n', local_pf(okA && okB));
