function RES = run_MS02P07_rev2(mode)
%RUN_MS02P07_REV2  MS02P07 rev2: what a wrong COG lever arm c does to a real
%   least-squares identifier (M_d, I_zz, f_v3, f_v4 with c held at c0 + dc),
%   and to the load recovered with the identified values on held-out files.
%
%   run_MS02P07_rev2('run')    frozen run. Refuses a dirty repository and writes
%                              to M2/experiments/07_model_perturbation/rev2/.
%   run_MS02P07_rev2('smoke')  same computation, no git gate, writes nothing into
%                              the repository (tempdir only).
%
%   Spec: M2/experiments/07_model_perturbation/rev2/SPEC.md.
%   Analysis only: no Simulink model is loaded or run. Inputs are the frozen
%   MS02P04 rev2 files (job 118, spec ad90608, results 2f3882c). Every parameter
%   comes from M1/scripts/shovel_params.m. No predicted or result value is typed
%   into this script. Needs Java (MD5), like run_MS02P06_rev2.

arguments
    mode (1,:) char {mustBeMember(mode, {'run','smoke'})} = 'run'
end
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(repo,'M1','scripts'));

%% G0 repository state
[st, head] = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
if st ~= 0, error('run_MS02P07_rev2:git', 'git rev-parse failed: %s', head); end
[st, dirty] = system(sprintf('git -C "%s" status --porcelain', repo)); dirty = strtrim(dirty);
if st ~= 0, error('run_MS02P07_rev2:git', 'git status failed: %s', dirty); end
if strcmp(mode,'run')
    if ~isempty(dirty)
        fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
        error('run_MS02P07_rev2:dirty', 'Repository not clean; commit first.');
    end
    outdir = fullfile(repo,'M2','experiments','07_model_perturbation','rev2');
    if isfile(fullfile(outdir,'MS02P07_rev2_results.mat')) || isfile(fullfile(outdir,'MS02P07_rev2_log.txt'))
        error('run_MS02P07_rev2:exists', 'Results already exist in %s; refusing to overwrite.', outdir);
    end
else
    outdir = fullfile(tempdir,'MS02P07_rev2_smoke');
end
if ~isfolder(outdir), mkdir(outdir); end
logf = fopen(fullfile(outdir,'MS02P07_rev2_log.txt'),'w'); cl = onCleanup(@() fclose(logf));
say = @(varargin) local_say(logf, varargin{:});
say('MS02P07 rev2 (%s)  %s\nMATLAB %s\nrepo %s\nG0 commit %s\n', mode, char(datetime("now")), version, repo, head);
if strcmp(mode,'run'), say('G0 PASS: repository clean\n');
else, say('G0 skipped (smoke); working tree clean: %d\n', isempty(dirty)); end

%% Parameters (shovel_params.m only)
P = shovel_params();
prm = struct('Md',P.m,'Izz',P.Izz,'c',P.c,'fv3',P.fv3,'fv4',P.fv4,'g',P.g,'xref',P.x_ref);
tru = [prm.Md; prm.Izz; prm.fv3; prm.fv4];
say('Parameters (shovel_params.m): Md %.1f kg | Izz %.1f kg m^2 | c %.4f m | fv3 %.4f | fv4 %.4f | g %.5f | x_ref %.3f m\n', ...
    prm.Md, prm.Izz, prm.c, prm.fv3, prm.fv4, prm.g, prm.xref);

%% G1 inputs
src = fullfile(repo,'M2','experiments','04_frequency_sweep','rev2');
IN = {'ED_W_w0p314',     '8945b8501695c86243449a5e7437f8aa'
      'ED_N_w0p314',     '9f5c142b3775d0cf235116c9920216a9'
      'FXY_XY_N_w0p314', 'cfb29bbafadfacb7b67b063f98b18dc1'
      'FXY_XY_N_w0p500', '849f5526dfe33c996211d16e08b5290c'
      'FXY_XY_N_w0p700', 'fd472a5dd6c7da552d6c3aed333a9b20'
      'FXY_XY_N_w1p000', '67bc602fc671ba1eaf032dd5120a2ff6'
      'FXY_XY_N_w1p360', 'b3ff3297f5751d338bda9bc0f553ab17'
      'FXY_XY_W_w0p314', 'e0f09e22d36eff000a86098ca3e5f645'
      'FXY_XY_W_w0p500', '4c7050517e089f2dde308a783a3e438a'
      'FXY_XY_W_w0p700', '6399d2d5916c5dd2a6238dfe76dfbb9f'
      'FXY_XY_W_w1p000', '77b4471685f8d5f8f93476d223909e98'
      'FXY_XY_W_w1p360', 'f499ebe060095b6cb51967f1284fb298'};
n = size(IN,1); g1 = true; g2 = true; g3 = true; g4 = true; X = cell(n,1);
for k = 1:n
    fn = ['MS02P04_rev2_' IN{k,1} '.mat'];
    got = local_md5(fullfile(src,fn)); ok = strcmp(got, IN{k,2}); g1 = g1 && ok;
    say('G1 %-33s MD5 %s -> %s\n', fn, got, local_pf(ok));
end

%% G2 model identity, G3 load mapping (trimmed window of every file); G4 calibration window
% Calibration window [s]: one whole trajectory period at pi/10 rad/s, the same window as MS02P06 rev2.
% Why: over a whole period q3dot is orthogonal to the position- and acceleration-like errors that a
% wrong c makes; over the 25 s trimmed window (1.25 periods) it is not, and the error leaks into fv3.
% Consequence: changes the identified values. The validation files keep their stored trimmed window.
calWin = [10 30];
for k = 1:n
    A = load(fullfile(src,['MS02P04_rev2_' IN{k,1} '.mat'])); R = A.R;
    % Trimming: drop the start-up transient before the stored TrimStart. Keeps G2, G3 and the
    % validation statistics on the window MS02P04 rev2 was analysed on.
    i = R.t(:) >= R.opt.TrimStart;
    x = struct();
    for f = {'q3','q3d','q3dd','d4','d4d','d4dd','tau3_meas','f4_meas','tau3_model','f4_model','Fx','Fy','Qq3_pred','Qd4_pred'}
        v = R.sig.(f{1})(:); x.(f{1}) = v(i);
    end
    % True lever arms: r pivot to COG, s pivot to bail. The torque and force below are the M1
    % equations with the true parameters; G2 proves they are the equations stored in the files.
    r = x.d4 + prm.c; s = x.d4 + prm.xref;
    t3 = (prm.Izz + prm.Md.*r.^2).*x.q3dd + 2*prm.Md.*r.*x.d4d.*x.q3d + prm.Md*prm.g.*r.*cos(x.q3) + prm.fv3.*x.q3d;
    f4 = prm.Md.*x.d4dd - prm.Md.*r.*x.q3d.^2 + prm.Md*prm.g.*sin(x.q3) + prm.fv4.*x.d4d;
    e3 = max(abs(t3 - x.tau3_model))/max(abs(x.tau3_model)); e4 = max(abs(f4 - x.f4_model))/max(abs(x.f4_model));
    ok2 = e3 <= 1e-12 && e4 <= 1e-12; g2 = g2 && ok2;
    % Q = J'F (recover_load.m:211): G3 proves that the known load added in the fit is the applied one.
    h3 = max(abs(s.*(x.Fy.*cos(x.q3) - x.Fx.*sin(x.q3)) - x.Qq3_pred)); h4 = max(abs(x.Fx.*cos(x.q3) + x.Fy.*sin(x.q3) - x.Qd4_pred));
    ok3 = h3 <= 1e-6 && h4 <= 1e-6; g3 = g3 && ok3;
    say('%-15s %d samples, t >= %g s | G2 rel err %.2e / %.2e -> %s | G3 max diff %.2e N m / %.2e N -> %s\n', ...
        IN{k,1}, nnz(i), R.opt.TrimStart, e3, e4, local_pf(ok2), h3, h4, local_pf(ok3));
    if k <= 2
        % Windowing: the two calibration files are cut to calWin (1e-9 s guards against round-off in t).
        % G4 proves that the window closes: q3 must return to its starting value.
        tk = R.t(i); w = tk >= calWin(1) - 1e-9 & tk <= calWin(2) + 1e-9;
        for f = fieldnames(x).', x.(f{1}) = x.(f{1})(w); end
        tw = tk(w); dq = abs(x.q3(1) - x.q3(end));
        ok4 = dq <= 1e-6 && abs(tw(1) - calWin(1)) <= 1e-9 && abs(tw(end) - calWin(2)) <= 1e-9; g4 = g4 && ok4;
        say('%-15s calibration window [%.6f, %.6f] s, %d samples | G4 |q3(start) - q3(end)| %.2e rad -> %s\n', ...
            IN{k,1}, tw(1), tw(end), nnz(w), dq, local_pf(ok4));
    end
    X{k} = x;
end
if strcmp(mode,'run') && ~(g1 && g2 && g3 && g4)
    error('run_MS02P07_rev2:gate', 'A gate failed (see log); nothing is identified or saved.');
end

%% Identification with c held at c0 + dc, and load recovery on the held-out files
sets = {'CAL_W',X(1); 'CAL_N',X(2); 'CAL_W+CAL_N',X(1:2)}; V = X(3:end);
choice = {'S',NaN; 'C',NaN; 'J',1; 'J',3; 'J',10};
C = struct('dc',{},'set',{},'choice',{},'Ln',{},'theta',{},'maxRelDev',{},'perFile',{},'pooled',{});
say('\ntheta = [Md Izz fv3 fv4]; parameters a choice does not identify stay nominal.\n');
say('Force errors [kN], recovered minus applied, pooled over %d held-out files; per-file values are in the .mat.\n', numel(V));
for dc = [0 0.05 -0.05 0.10 -0.10]
    % The deliberate error: the same wrong c is used in the fit and in the load recovery, as a user
    % with a wrong COG position would do. dc = 0 is the baseline.
    c = prm.c + dc;
    say('\n=== dc %+.2f m (c = %.2f m)\n', dc, c);
    for a = 1:size(sets,1)
        for b = 1:size(choice,1)
            th = local_identify(sets{a,2}, c, prm, choice{b,1}, choice{b,2});
            [pf, po] = local_recover(V, th, c, prm); dev = max(abs(th./tru - 1));
            C(end+1) = struct('dc',dc,'set',sets{a,1},'choice',choice{b,1},'Ln',choice{b,2},'theta',th, ...
                              'maxRelDev',dev,'perFile',pf,'pooled',po); %#ok<AGROW>
            nm = choice{b,1}; if ~isnan(choice{b,2}), nm = sprintf('%s%g', nm, choice{b,2}); end
            say(['%-11s %-3s | Md %+.6f %% | Izz %.1f | fv3 %.1f | fv4 %.1f | max rel dev %.2e' ...
                 ' | Fy bias %+.4f rms %.4f | Fx bias %+.4f rms %.4f | max |err| %.2e\n'], ...
                sets{a,1}, nm, 100*(th(1)/prm.Md - 1), th(2), th(3), th(4), dev, po.Fy_bias, po.Fy_rms, po.Fx_bias, po.Fx_rms, po.maxAbs);
        end
    end
end

%% Control: c identified as Md*c (CAL_W+CAL_N, both channels, L_n = 1 m)
% Expanding r = d4 + c makes the model linear in [Md, Md*c, Izz + Md*c^2, fv3, fv4], so no value of c
% is assumed here. Rows: saddle torque, then crowd force times Ln; right-hand side: measured + known load.
Ln = 1; A = []; y = [];
for k = 1:2
    x = X{k}; d = x.d4; z = zeros(size(d)); cq = cos(x.q3); sq = sin(x.q3);
    A = [A; d.^2.*x.q3dd + 2*d.*x.d4d.*x.q3d + prm.g*d.*cq, 2*d.*x.q3dd + 2*x.d4d.*x.q3d + prm.g*cq, x.q3dd, x.q3d, z; ...
         Ln*[x.d4dd - d.*x.q3d.^2 + prm.g*sq, -x.q3d.^2, z, z, x.d4d]]; %#ok<AGROW>
    y = [y; x.tau3_meas + x.Qq3_pred; Ln*(x.f4_meas + x.Qd4_pred)]; %#ok<AGROW>
end
tb = local_lsq(A, y); cc = tb(2)/tb(1);   % c = (Md*c)/Md; Izz below is recovered as tb(3) - Md*c^2
K = struct('Ln',Ln,'theta_b',tb,'Md',tb(1),'c',cc,'Izz',tb(3) - tb(1)*cc^2,'fv3',tb(4),'fv4',tb(5));
say('\nControl (c identified): c %.9f m | Md %.6f | Izz %.6f | fv3 %.6f | fv4 %.6f\n', K.c, K.Md, K.Izz, K.fv3, K.fv4);
say('   relative error: c %.2e | Md %.2e | Izz %.2e | fv3 %.2e | fv4 %.2e\n', abs(K.c/prm.c-1), abs(K.Md/prm.Md-1), ...
    abs(K.Izz/prm.Izz-1), abs(K.fv3/prm.fv3-1), abs(K.fv4/prm.fv4-1));

say('\nGates: G1 %s | G2 %s | G3 %s | G4 %s\n', local_pf(g1), local_pf(g2), local_pf(g3), local_pf(g4));
RES = struct('mode',mode,'commit',head,'dirty',~isempty(dirty),'matlab',version,'params',prm, ...
             'inputs',{IN},'gates',struct('G1',g1,'G2',g2,'G3',g3,'G4',g4),'calWindow',calWin,'cases',C,'validation',{IN(3:end,1)},'control',K);
save(fullfile(outdir,'MS02P07_rev2_results.mat'), 'RES', '-v7');
say('Saved %s\n', fullfile(outdir,'MS02P07_rev2_results.mat'));
end

%% ---------------------------------------------------------------------
function [S, W] = local_columns(x, c, g)
% Regressors for theta = [Md Izz fv3 fv4] with c fixed. S: saddle torque [N m]; W: crowd force [N].
% Column 1 multiplies Md (inertia, Coriolis and gravity terms that scale with mass), so a wrong c
% enters through r in this column only. No Coulomb column: the ED plant has none.
r = x.d4 + c; z = zeros(size(r));
S = [r.^2.*x.q3dd + 2*r.*x.d4d.*x.q3d + g*r.*cos(x.q3), x.q3dd, x.q3d, z];
W = [x.d4dd - r.*x.q3d.^2 + g*sin(x.q3), z, z, x.d4d];
end
function th = local_identify(D, c, prm, choice, Ln)
% Known-load calibration: the applied load's generalized force is added to the measured signal, so the
% right-hand side is the torque or force due to the machine alone. Several files are stacked as rows
% with equal weight per sample.
S = []; W = []; y3 = []; y4 = [];
for k = 1:numel(D)
    [s, w] = local_columns(D{k}, c, prm.g); S = [S; s]; W = [W; w]; %#ok<AGROW>
    y3 = [y3; D{k}.tau3_meas + D{k}.Qq3_pred]; y4 = [y4; D{k}.f4_meas + D{k}.Qd4_pred]; %#ok<AGROW>
end
% Start from the true values: a parameter that the chosen channel cannot see stays nominal.
% S fits Md, Izz, fv3; C fits Md, fv4; J fits all four, with the crowd rows times Ln [m], which turns
% force into torque units and sets how strongly the crowd channel counts (a design choice).
th = [prm.Md; prm.Izz; prm.fv3; prm.fv4];
switch choice
    case 'S', th(1:3)   = local_lsq(S(:,1:3), y3);
    case 'C', th([1 4]) = local_lsq(W(:,[1 4]), y4);
    case 'J', th        = local_lsq([S; Ln*W], [y3; Ln*y4]);
end
end
function th = local_lsq(A, y)
% Ordinary least squares by QR (backslash). Each column is divided by its 2-norm and the solution is
% scaled back. This improves conditioning only; it is not a weighting and does not move the solution.
nrm = vecnorm(A); th = ((A./nrm)\y)./nrm.';
end
function [pf, po] = local_recover(V, th, c, prm)
% Load recovery: Q = model - measured (residual convention tau_meas - tau_model = -J'F), then F from
% the inverse of Q = J'F with s = d4 + x_ref. Error = recovered - applied, in kN (the 1e3).
% Per file: [Fy bias, Fy rms, Fx bias, Fx rms]. Pooled: over all samples of all files, not a mean of
% per-file values.
EY = []; EX = []; pf = zeros(numel(V),4);
for k = 1:numel(V)
    x = V{k}; [S, W] = local_columns(x, c, prm.g); s = x.d4 + prm.xref;
    Q3 = S*th - x.tau3_meas; Q4 = W*th - x.f4_meas;
    ey = (Q3./s.*cos(x.q3) + Q4.*sin(x.q3) - x.Fy)/1e3; ex = (-Q3./s.*sin(x.q3) + Q4.*cos(x.q3) - x.Fx)/1e3;
    pf(k,:) = [mean(ey) rms(ey) mean(ex) rms(ex)]; EY = [EY; ey]; EX = [EX; ex]; %#ok<AGROW>
end
po = struct('Fy_bias',mean(EY),'Fy_rms',rms(EY),'Fx_bias',mean(EX),'Fx_rms',rms(EX),'maxAbs',max(abs([EY; EX])));
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
