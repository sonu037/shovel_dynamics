%% RUN_MS02P02_REV2  Known load with vertical and horizontal force.
%  Frozen spec: M2/experiments/02_known_load/rev2/SPEC.md. Refuses to run from a
%  dirty repository. recover_load defaults (30 s etc.); models never saved.

repo   = fileparts(fileparts(fileparts(mfilename('fullpath'))));
outdir = fullfile(repo,'M2','experiments','02_known_load','rev2');
addpath(fullfile(repo,'M2','scripts')); addpath(fullfile(repo,'M2','model'));
addpath(fullfile(repo,'M1','scripts'));
cache = fullfile(tempdir,'m2_p02_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);

%% G0
[~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo));
[~, head]  = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if ~isempty(strtrim(dirty))
    fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
    error('run_MS02P02_rev2:dirty', 'Repository not clean; commit first.');
end
logf = fopen(fullfile(outdir,'MS02P02_rev2_log.txt'),'w');
say = @(varargin) local_say(logf, varargin{:});
say('MS02P02 rev2  %s\nMATLAB %s\nG0 commit %s\nG0 PASS: repository clean\n', char(datetime("now")), version, head);

%% G1
mO = 'M2_LoadInjection'; mE = 'M2_LoadInjection_ExactDamping'; mF = 'M2_LoadInjection_Fxy';
md = struct(); for n = {mO, mE, mF}, md.(n{1}) = local_md5(fullfile(repo,'M2','model',[n{1} '.slx'])); say('G1 MD5 %s = %s\n', n{1}, md.(n{1})); end
rE = fileread(fullfile(repo,'M2','model',[mE '_BUILD.txt'])); rF = fileread(fullfile(repo,'M2','model',[mF '_BUILD.txt']));
g1 = contains(rE,['MD5 ' md.(mO)]) && contains(rE,['MD5 ' md.(mE)]) && contains(rF,['MD5 ' md.(mO)]) && contains(rF,['MD5 ' md.(mF)]);
say('G1 receipts match: %s\n', local_pf(g1));

%% Cases
C = {'A',mO,100e3,0; 'B',mE,100e3,0; 'Bp',mF,100e3,0; 'C',mF,0,100e3; 'D',mF,100e3,100e3};
cwd = pwd; cd(tempdir); RR = struct();
for k = 1:size(C,1)
    RR.(C{k,1}) = recover_load('Amplitude',C{k,3},'Fx0',C{k,4},'Model',C{k,2},'Save',false, ...
                               'CaseName',['MS02P02_rev2_' C{k,1}]);
end
cd(cwd); bdclose({mO, mE, mF});

%% G2 applied force
g2 = true;
for k = 1:size(C,1)
    R = RR.(C{k,1}); i = R.trimIdx; fx = max(abs(R.sig.Fx(i))); fy = max(abs(R.sig.Fy(i)));
    ok = local_amp(fx, C{k,4}) && local_amp(fy, C{k,3}); g2 = g2 && ok;
    say('G2 %-2s applied max|Fx| %.4f kN, max|Fy| %.4f kN (requested %g / %g) -> %s\n', C{k,1}, fx/1e3, fy/1e3, C{k,4}/1e3, C{k,3}/1e3, local_pf(ok));
end

%% Predictions
ref = load(fullfile(repo,'M2','experiments','02_known_load','M2_100kN_0p1111Hz_sp1p50.mat')); ref = ref.R;
f = {'slope','intercept','oneMinusR2','maxAbsErr','NRMSE_pct'}; A1 = true;
for ch = {'q3','d4'}, for j = 1:numel(f)
    same = RR.A.(ch{1}).(f{j}) == ref.(ch{1}).(f{j}); A1 = A1 && same;
    say('A  %s %-10s %.10e  archive %.10e  %s\n', ch{1}, f{j}, RR.A.(ch{1}).(f{j}), ref.(ch{1}).(f{j}), local_pf(same));
end, end
say('A1 -> %s\n', local_pf(A1));

pr = @(R, lim3, lim4) abs(R.q3.slope+1) < 5e-7 && abs(R.d4.slope+1) < 5e-7 && R.q3.maxAbsErr <= lim3 && R.d4.maxAbsErr <= lim4;
B1 = pr(RR.B, 1e-8, Inf);
Bp1 = isequal(RR.Bp.sig.tau3_meas, RR.B.sig.tau3_meas) && isequal(RR.Bp.sig.e_tau3, RR.B.sig.e_tau3) && isequal(RR.Bp.sig.q3, RR.B.sig.q3);
C1 = pr(RR.C, 1e-8, 1e-8);
D1 = pr(RR.D, 1e-8, 1e-8);
for n = {'B','Bp','C','D'}
    R = RR.(n{1});
    say('%-2s slope %.7f %.7f | 1-R2 %.3e %.3e | max err %.3e N m %.3e N | max err/peak %.3e %.3e\n', n{1}, ...
        R.q3.slope, R.d4.slope, R.q3.oneMinusR2, R.d4.oneMinusR2, R.q3.maxAbsErr, R.d4.maxAbsErr, R.q3.relMaxErr, R.d4.relMaxErr);
end
say('B1 %s | Bp1 (identical to B: tau3 %d e3 %d q3 %d) %s | C1 %s | D1 %s\n', local_pf(B1), ...
    isequal(RR.Bp.sig.tau3_meas,RR.B.sig.tau3_meas), isequal(RR.Bp.sig.e_tau3,RR.B.sig.e_tau3), isequal(RR.Bp.sig.q3,RR.B.sig.q3), ...
    local_pf(Bp1), local_pf(C1), local_pf(D1));

% D2 control: drop Fx from J'F
R = RR.D; i = R.trimIdx; x = R.sig;
Q3_noFx = x.s .* (x.Fy .* cos(x.q3));
X = [Q3_noFx(i) ones(nnz(i),1)]; b = X \ x.e_tau3(i); res = x.e_tau3(i) - X*b;
omr = sum(res.^2) / sum((x.e_tau3(i) - mean(x.e_tau3(i))).^2);
D2 = omr > 1e-3;
say('D2 control (Fx dropped): q3 slope %.4f, 1-R2 %.4e -> %s\n', b(1), omr, local_pf(D2));

%% Save
for n = fieldnames(RR)', R = RR.(n{1}); save(fullfile(outdir,['MS02P02_rev2_' n{1} '.mat']),'R','-v7.3'); end
S = struct('date',char(datetime("now")),'commit',head,'matlab',version,'md5',md,'G1',g1,'G2',g2, ...
    'pass',struct('A1',A1,'B1',B1,'Bp1',Bp1,'C1',C1,'D1',D1,'D2',D2),'D2_oneMinusR2',omr,'D2_slope',b(1));
save(fullfile(outdir,'MS02P02_rev2_summary.mat'),'S');
say('SUMMARY G1 %s G2 %s | A1 %s B1 %s Bp1 %s C1 %s D1 %s D2 %s\n', local_pf(g1), local_pf(g2), ...
    local_pf(A1), local_pf(B1), local_pf(Bp1), local_pf(C1), local_pf(D1), local_pf(D2));
fclose(logf);

%% ---------------------------------------------------------------------
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function ok = local_amp(meas, req)
if req == 0, ok = meas == 0; else, ok = abs(meas/req - 1) <= 1e-3; end
end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
