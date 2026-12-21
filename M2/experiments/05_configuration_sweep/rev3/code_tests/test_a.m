% Runs the rev3 acceptance (a) block, as extracted from run_MS02P05_rev3.m, on saved
% recover_load results. recover_load and local_run are replaced by stubs that return them.
source('a_funcs.m');
global STUB
function Rk = recover_load(varargin), global STUB; Rk = STUB.Rb; end
function Rk = local_run(mdl, mw, Aq3, Bq3, w, args, caseName, outDir, doSave)
  global STUB; if Aq3 == 15, Rk = STUB.Ra; else, Rk = STUB.Rc; end
end
L = @(f) getfield(load(f), 'R');
B = L('base.mat');
p26 = L('p02A_2026b.mat'); p25 = L('p02A_2025b.mat'); rb25 = L('readback_2025b.mat'); c25 = L('control_2025b.mat');
mdl0 = 'M2_LoadInjection'; md5now0 = 'f17dcb99da107e28bae416fc79d4f5ec'; base = {}; stamp = 'TEST';
outDir = tempdir; doSave = false; mdl = 'M2_LoadInjection_P05'; mw = []; w0 = pi/10;
S = {'S1 same-platform R2026b (baseline = read-back = R0 P02rev2 A)', p26, p26, c25, true,  true,  false;
     'S2 lab PC R2025b (baseline = P02rev2 A, read-back = 18 Nov)',   p25, rb25, c25, true, true,  true;
     'S3 negative: R2026b baseline vs R2025b read-back',              p26, rb25, c25, false, false, true;
     'S4 negative: control equal to read-back',                       p26, p26, p26, false, true,  false};
allok = true;
for i = 1:size(S, 1)
  STUB = struct('Rb', S{i,2}, 'Ra', S{i,3}, 'Rc', S{i,4});
  printf('\n##### %s\n', S{i,1});
  source('a_block.m');
  ok = ACC.a.pass == S{i,5} && ACC.a.signals_identical_to_reference == S{i,6} && ACC.a.identical_to_R2025b_file == S{i,7};
  printf('##### expected pass=%d sigSame=%d sameR2025b=%d; got %d %d %d -> %s\n', S{i,5}, S{i,6}, S{i,7}, ...
         ACC.a.pass, ACC.a.signals_identical_to_reference, ACC.a.identical_to_R2025b_file, local_pf(ok));
  allok = allok && ok;
end
printf('\nALL SCENARIOS AS EXPECTED: %s\n', local_pf(allok));
