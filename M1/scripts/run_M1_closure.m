%% RUN_M1_CLOSURE  M1 closure run (frozen spec: M1/experiments/2026-12-02_m1_closure/SPEC.md)
%  Cases A-D and gates G0-G2 exactly as written in SPEC.md. Refuses to run
%  from a dirty repository. Models are loaded, simulated and closed WITHOUT
%  saving; the M1C output times are changed in memory only.

repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
outdir = fullfile(repo,'M1','experiments','2026-12-02_m1_closure');
addpath(fullfile(repo,'M1','scripts'));
addpath(fullfile(repo,'M1','model'));
cache = fullfile(tempdir,'m1_closure_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

%% G0 clean repository - checked BEFORE any file is written
%  (amendment 1, 2026-12-02: attempt 1 opened the log first, so the log
%  itself made the repository dirty and G0 failed; see SPEC.md).
[~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
[~, head]  = system(sprintf('git -C "%s" rev-parse HEAD', repo));
head = strtrim(head);
if ~isempty(strtrim(dirty))
    fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
    error('run_M1_closure:dirty', 'Repository not clean; commit first.');
end

logf = fopen(fullfile(outdir,'M1_closure_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('M1 CLOSURE RUN  %s\n', char(datetime("now")));
say('MATLAB %s\n', version);
say('G0 commit %s\n', head);
say('G0 PASS: repository clean\n');

%% G1 model MD5
m1file  = fullfile(repo,'M1','model','ShovelSimulatorr2025b.slx');
m1cfile = fullfile(repo,'M1','model','ShovelSimulatorr2025b_M1C.slx');
md5_m1  = local_md5(m1file);  md5_m1c = local_md5(m1cfile);
say('G1 MD5 ShovelSimulatorr2025b.slx     = %s\n', md5_m1);
say('G1 MD5 ShovelSimulatorr2025b_M1C.slx = %s\n', md5_m1c);

%% G2 friction constants inside the M1C blocks = shovel_params("M1C")
PC = shovel_params("M1C");
load_system(m1cfile);
mc = PC.model_file;
rt = sfroot;  mach = rt.find('-isa','Stateflow.Machine','Name',mc);
sr = mach.find('-isa','Stateflow.EMChart','Path',[mc '/MATLAB Function']).Script;
sp = mach.find('-isa','Stateflow.EMChart','Path',[mc '/MATLAB Function1']).Script;
blk.eps3 = local_num(sr,'epsilon');  blk.fc3 = local_num(sr,'Fc');
blk.eps4 = local_num(sp,'epsilon');  blk.fc4 = local_num(sp,'Fcoulomb');
g2 = blk.eps3==PC.eps3 && blk.fc3==PC.fc3 && blk.eps4==PC.eps4 && blk.fc4==PC.fc4;
say('G2 blocks: fc3=%g eps3=%g fc4=%g eps4=%g | params: %g %g %g %g -> %s\n', ...
    blk.fc3, blk.eps3, blk.fc4, blk.eps4, PC.fc3, PC.eps3, PC.fc4, PC.eps4, local_pf(g2));

%% Case A: M1, sensed
P1 = shovel_params("M1");  m1 = P1.model_file;
open_system(m1file);
set_param(m1,'SimMechanicsOpenEditorOnUpdate','on');   % in memory, for viewing
out1 = sim(m1);
tgrid = out1.tout(:);
rA = validate_and_identify(out1, Variant="M1", SaveTo=fullfile(outdir,'run_A_M1.mat'));
ref = load(fullfile(repo,'M1','scripts','stage1_results.mat')); ref = ref.results;
relA = [rA.ident.m/ref.ident.m-1, rA.ident.c/ref.ident.c-1, rA.ident.Izz/ref.ident.Izz-1, ...
        rA.ident.fv3/ref.ident.fv3-1];
pA = rA.N==365 && all(abs(relA)<1e-6) && abs(rA.ident.fc3-ref.ident.fc3)<1e-6 && ...
     abs(rA.fwd_revolute.RMSE-1.3516e-06)<5e-11 && abs(rA.fwd_prismatic.RMSE-8.1639e-11)<5e-15;
say('A  N=%d RMSE %.4e Nm / %.4e N | m %.6f c %.8f Izz %.4f fv3 %.6f fc3 %.3e | max rel vs 2026-07-30 %.2e -> %s\n', ...
    rA.N, rA.fwd_revolute.RMSE, rA.fwd_prismatic.RMSE, rA.ident.m, rA.ident.c, rA.ident.Izz, ...
    rA.ident.fv3, rA.ident.fc3, max(abs(relA)), local_pf(pA));

%% Case B: M1, gradient() accelerations
rB = validate_and_identify(out1, Variant="M1", ForceGradient=true, SaveTo=fullfile(outdir,'run_B_M1_gradient.mat'));
pB = abs(rB.ident.Izz/125804-1) < 0.01;
say('B  Izz %.1f (%.2f %% vs truth; %.2f %% vs 125,804) m %.1f c %.4f fv3 %.1f fc3 %.1f fwd NRMSE %.3f %% -> %s\n', ...
    rB.ident.Izz, 100*(rB.ident.Izz/P1.Izz-1), 100*(rB.ident.Izz/125804-1), rB.ident.m, ...
    rB.ident.c, rB.ident.fv3, rB.ident.fc3, rB.fwd_revolute.NRMSE_pct, local_pf(pB));
close_system(m1, 0);

%% Case C: M1C on M1's grid, tanh column
open_system(m1cfile);
set_param(mc,'SimMechanicsOpenEditorOnUpdate','on', ...
    'OutputOption','SpecifiedOutputTimes','OutputTimes',mat2str(tgrid',17));   % in memory
out2 = sim(mc);
gridOK = numel(out2.tout)==numel(tgrid) && max(abs(out2.tout(:)-tgrid))==0;
rC = validate_and_identify(out2, Variant="M1C", CoulombColumn="tanh", SaveTo=fullfile(outdir,'run_C_M1C_tanh.mat'));
errC = local_err(rC, PC);
pC = gridOK && rC.N==365 && all(abs(errC)<1e-6);
say('C  grid same as A: %d | N=%d RMSE %.4e Nm / %.4e N | rel err m %.1e c %.1e Izz %.1e fv3 %.1e fc3 %.1e -> %s\n', ...
    gridOK, rC.N, rC.fwd_revolute.RMSE, rC.fwd_prismatic.RMSE, errC, local_pf(pC));

%% Case D: same data, sign column
rD = validate_and_identify(out2, Variant="M1C", CoulombColumn="sign", SaveTo=fullfile(outdir,'run_D_M1C_sign.mat'));
errD = local_err(rD, PC);
pD = errD(4)>0.030 && errD(4)<0.043 && errD(5)>-0.030 && errD(5)<-0.020;
say('D  rel err m %+.4f%% c %+.4f%% Izz %+.4f%% fv3 %+.4f%% fc3 %+.4f%% -> %s\n', 100*errD, local_pf(pD));
close_system(mc, 0);

%% Summary
S = struct('date',char(datetime("now")),'commit',head,'matlab',version, ...
    'md5_M1',md5_m1,'md5_M1C',md5_m1c,'G2_blocks',blk,'G2',g2, ...
    'pass',struct('A',pA,'B',pB,'C',pC,'D',pD),'errC',errC,'errD',errD, ...
    'Izz_B',rB.ident.Izz,'t_grid',tgrid);
save(fullfile(outdir,'M1_closure_summary.mat'),'S');
say('SUMMARY G2 %s | A %s | B %s | C %s | D %s\n', local_pf(g2), local_pf(pA), local_pf(pB), local_pf(pC), local_pf(pD));
fclose(logf);

%% ---------------------------------------------------------------------
function local_say(fid, varargin)
fprintf(varargin{:}); fprintf(fid, varargin{:});
end
function s = local_pf(b)
if b, s = 'PASS'; else, s = 'FAIL'; end
end
function e = local_err(r, P)
e = [r.ident.m/P.m-1, r.ident.c/P.c-1, r.ident.Izz/P.Izz-1, r.ident.fv3/P.fv3-1, r.ident.fc3/P.fc3-1];
end
function v = local_num(script, name)
tok = regexp(script, ['(?m)^\s*' name '\s*=\s*([0-9.eE+-]+)\s*;'], 'tokens', 'once');
if isempty(tok), v = NaN; else, v = str2double(tok{1}); end
end
function h = local_md5(file)
[st, txt] = system(sprintf('certutil -hashfile "%s" MD5', file));
lines = splitlines(strtrim(txt));
if st ~= 0 || numel(lines) < 2, h = 'unavailable'; else, h = strtrim(lines{2}); end
end
