function RES = run_MS02P06_rev2(mode)
%RUN_MS02P06_REV2  MS02P06 rev2: identifiability to the frozen Module 06 method
%   (saddle channel; load, M_d, I_zz, c, f_v3 and constant columns; resolution-
%   prior scaling; angle between each load column and the nuisance subspace),
%   plus a labelled crowd-channel extension with an L_n sweep (design choice).
%
%   run_MS02P06_rev2('run')    frozen run. Refuses a dirty repository and writes
%                              to M2/experiments/06_identifiability/rev2/.
%   run_MS02P06_rev2('smoke')  same computation, no git gate, writes nothing into
%                              the repository (tempdir only).
%
%   Spec: M2/experiments/06_identifiability/rev2/SPEC.md.
%   Analysis only: no Simulink model is loaded or run. Inputs are the frozen
%   MS02P04 rev2 ED files at omega_traj = pi/10 (job 118, commit ad90608).
%   Every parameter comes from M1/scripts/shovel_params.m. No result value is
%   typed into this script.

arguments
    mode (1,:) char {mustBeMember(mode, {'run','smoke'})} = 'run'
end
repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(repo,'M1','scripts'));

%% G0 repository state
[~, head] = system(sprintf('git -C "%s" rev-parse HEAD', repo)); head = strtrim(head);
[~, dirty] = system(sprintf('git -C "%s" status --porcelain', repo)); dirty = strtrim(dirty);
if strcmp(mode,'run')
    if ~isempty(dirty)
        fprintf(2, 'G0 FAIL: repository has uncommitted changes:\n%s\n', dirty);
        error('run_MS02P06_rev2:dirty', 'Repository not clean; commit first.');
    end
    outdir = fullfile(repo,'M2','experiments','06_identifiability','rev2');
    if isfile(fullfile(outdir,'MS02P06_rev2_results.mat')) || isfile(fullfile(outdir,'MS02P06_rev2_log.txt'))
        error('run_MS02P06_rev2:exists', 'Results already exist in %s; refusing to overwrite.', outdir);
    end
else
    outdir = fullfile(tempdir,'MS02P06_rev2_smoke');
end
if ~isfolder(outdir), mkdir(outdir); end
logf = fopen(fullfile(outdir,'MS02P06_rev2_log.txt'),'w'); cl = onCleanup(@() fclose(logf));
say = @(varargin) local_say(logf, varargin{:});
say('MS02P06 rev2 (%s)  %s\nMATLAB %s\nrepo %s\nG0 commit %s\n', mode, char(datetime("now")), version, repo, head);
if strcmp(mode,'run'), say('G0 PASS: repository clean\n');
else, say('G0 skipped (smoke); working tree clean: %d\n', isempty(dirty)); end

%% Parameters (shovel_params.m only)
P = shovel_params();
prm = struct('Md',P.m,'Izz',P.Izz,'c',P.c,'fv3',P.fv3,'fv4',P.fv4,'g',P.g,'xref',P.x_ref);
say('Parameters (shovel_params.m): Md %.1f kg | Izz %.1f kg m^2 | c %.4f m | fv3 %.4f | fv4 %.4f | g %.5f | x_ref %.3f m\n', ...
    prm.Md, prm.Izz, prm.c, prm.fv3, prm.fv4, prm.g, prm.xref);

%% Resolution priors (SPEC: design choice, no source; user decision 2026-12-03)
dl = struct('F',10e3, 'Md',0.01*prm.Md, 'Izz',0.01*prm.Izz, 'c',0.05, 'fv3',0.01*prm.fv3, 'k',1e3);
say('Priors: dF %.0f N | dMd %.1f kg | dIzz %.1f kg m^2 | dc %.3f m | dfv3 %.3f | dconst %.0f N m\n', ...
    dl.F, dl.Md, dl.Izz, dl.c, dl.fv3, dl.k);

%% G1 inputs
src = fullfile(repo,'M2','experiments','04_frequency_sweep','rev2');
IN = struct('tag',{'WIDE','NARROW'}, 'file',{'MS02P04_rev2_ED_W_w0p314.mat','MS02P04_rev2_ED_N_w0p314.mat'}, ...
            'md5',{'8945b8501695c86243449a5e7437f8aa','9f5c142b3775d0cf235116c9920216a9'});
g1 = true;
for k = 1:2
    IN(k).got = local_md5(fullfile(src, IN(k).file)); ok = strcmp(IN(k).got, IN(k).md5); g1 = g1 && ok;
    say('G1 %-6s %s MD5 %s -> %s\n', IN(k).tag, IN(k).file, IN(k).got, local_pf(ok));
end

omega = pi/10; Tper = 2*pi/omega;
Lsweep = logspace(-1, 2, 81); Lmark = [1 3 10];
RES = struct('mode',mode,'commit',head,'dirty',~isempty(dirty),'matlab',version,'params',prm,'priors',dl, ...
             'omega_traj',omega,'Ln_sweep',Lsweep,'Ln_marked',Lmark);
g2 = true; g3 = true;

for k = 1:2
    A = load(fullfile(src, IN(k).file)); R = A.R; x = R.sig; t = R.t(:);
    %% window: last whole period, same rule as p04_sensitivity_summary 'periods'
    %  (both end samples t = 10 and t = 30 s are kept, as in MS02P04 rev2)
    nPer = floor((t(end) - R.opt.TrimStart)/Tper + 1e-9);
    i = t >= t(end) - nPer*Tper - 1e-9;
    q = x.q3(i); qd = x.q3d(i); qdd = x.q3dd(i); d = x.d4(i); dd = x.d4d(i); ddd = x.d4dd(i);
    q = q(:); qd = qd(:); qdd = qdd(:); d = d(:); dd = dd(:); ddd = ddd(:);
    n = numel(q); z = zeros(n,1); o = ones(n,1);
    r = d + prm.c; s = d + prm.xref;

    %% G2 model identity
    t3 = (prm.Izz + prm.Md.*r.^2).*qdd + 2*prm.Md.*r.*dd.*qd + prm.Md*prm.g.*r.*cos(q) + prm.fv3.*qd;
    f4 = prm.Md.*ddd - prm.Md.*r.*qd.^2 + prm.Md*prm.g.*sin(q) + prm.fv4.*dd;
    e3 = max(abs(t3 - x.tau3_model(i)))/max(abs(x.tau3_model(i)));
    e4 = max(abs(f4 - x.f4_model(i)))/max(abs(x.f4_model(i)));
    ok = e3 <= 1e-12 && e4 <= 1e-12; g2 = g2 && ok;
    say('\n=== %s  (A_d4 %.2f, B_d4 %.2f m)\nG2 tau3_model rel err %.2e | f4_model rel err %.2e -> %s\n', ...
        IN(k).tag, R.traj.A_d4, R.traj.B_d4, e3, e4, local_pf(ok));

    %% G3 one whole period
    t0 = t(end) - nPer*Tper;
    q0 = interp1(t, x.q3(:), t0, 'spline'); q1 = x.q3(end);
    ok = nPer == 1 && abs(q1 - q0) <= 1e-6; g3 = g3 && ok;
    say('G3 window [%.6f, %.6f] s, %d period(s), %d samples | q3(start) - q3(end) = %.2e rad -> %s\n', ...
        t0, t(end), nPer, n, q0 - q1, local_pf(ok));

    %% Saddle columns (frozen Module 06)
    sFy = s.*cos(q);  sFx = -s.*sin(q);
    sMd = r.^2.*qdd + 2*r.*dd.*qd + prm.g*r.*cos(q);
    sIz = qdd;  sC = prm.Md*(2*r.*qdd + 2*dd.*qd + prm.g*cos(q));  sFv = qd;
    Nu  = [sMd sIz sC sFv o];             Nd = [dl.Md dl.Izz dl.c dl.fv3 dl.k];
    qsr = rms(r.^2.*qdd + 2*r.*dd.*qd)/rms(prm.g*r.*cos(q));
    say('Quasi-static check RMS(r^2 qdd + 2 r d4d qd)/RMS(g r cos q3) = %.6f\n', qsr);

    cases = {'V', {sFy}, {'Fy'}; 'H', {sFx}, {'Fx'}; 'VH', {sFy, sFx}, {'Fy','Fx'}};
    C = struct();
    for c = 1:3
        L = cases{c,2}; Ln = cases{c,3}; nl = numel(L);
        Sraw = [cell2mat(L) Nu]; dvec = [dl.F*ones(1,nl) Nd];
        Ssc = Sraw .* dvec;                       % prior scaling
        Sun = Sraw ./ vecnorm(Sraw);              % unit-norm scaling (no priors)
        svs = svd(Ssc); svu = svd(Sun);
        ang = zeros(1,nl);
        for j = 1:nl
            others = Sraw(:, setdiff(1:size(Sraw,2), j));
            ang(j) = local_angle(Sraw(:,j), others);
        end
        C.(cases{c,1}) = struct('load',{Ln},'angle_deg',ang,'sv_prior',svs.','kappa_prior',svs(1)/svs(end), ...
                                'sv_unit',svu.','kappa_unit',svu(1)/svu(end));
        say('Case %-2s | angle %s deg | kappa(prior) %.4e | kappa(unit) %.4e\n          sv(prior) %s\n', ...
            cases{c,1}, local_list(ang,'%.6f'), svs(1)/svs(end), svu(1)/svu(end), local_list(svs.','%.4e'));
    end

    %% Extension: crowd channel, L_n sweep (design choice; angle and unit-norm kappa)
    cFy = sin(q); cFx = cos(q); cMd = ddd - r.*qd.^2 + prm.g*sin(q); cC = -prm.Md*qd.^2;
    J = @(Ln, Lcols) [ [cell2mat(Lcols(:,1)') , sMd, sIz, sC, sFv, z,  o, z]; ...
                       Ln*[cell2mat(Lcols(:,2)'), cMd, z,   cC, z,   dd, z, o] ];
    LC = {'V', {sFy, cFy}; 'H', {sFx, cFx}; 'VH', {sFy, cFy; sFx, cFx}};
    Lall = [Lsweep Lmark]; E = struct();
    for c = 1:3
        lc = LC{c,2}; nl = size(lc,1);
        angS = zeros(numel(Lall), nl); kS = zeros(numel(Lall),1);
        for m = 1:numel(Lall)
            S = J(Lall(m), lc); Su = S ./ vecnorm(S); sv = svd(Su); kS(m) = sv(1)/sv(end);
            for j = 1:nl, angS(m,j) = local_angle(S(:,j), S(:, setdiff(1:size(S,2), j))); end
        end
        [kmin, im] = min(kS(1:numel(Lsweep)));
        E.(LC{c,1}) = struct('Ln',Lall,'angle_deg',angS,'kappa_unit',kS,'Ln_min_kappa',Lsweep(im),'kappa_min',kmin);
        say('Ext %-2s | min kappa(unit) %.4e at L_n %.4f m (description of the curve, not an optimum)\n', LC{c,1}, kmin, Lsweep(im));
        for m = numel(Lsweep)+(1:numel(Lmark))
            say('        L_n %5.1f m: angle %s deg | kappa(unit) %.4e\n', Lall(m), local_list(angS(m,:),'%.6f'), kS(m));
        end
    end
    cols = struct('t',t(i),'sFy',sFy,'sFx',sFx,'sMd',sMd,'sIzz',sIz,'sc',sC,'sfv3',sFv, ...
                  'cFy',cFy,'cFx',cFx,'cMd',cMd,'cc',cC,'cfv4',dd);
    RES.(IN(k).tag) = struct('file',IN(k).file,'md5',IN(k).got,'A_d4',R.traj.A_d4,'B_d4',R.traj.B_d4, ...
        'window',[t0 t(end)],'n',n,'G2_rel',[e3 e4],'quasi_static_ratio',qsr,'saddle',C,'extension',E, ...
        'columns',cols);
end

%% Reproduction of the 18 Nov 2026 construction (run_MS02P06_IdentifiabilityWeighting.py)
w = 0.314; tau = 0.05; dt = 0.01; tt = (0:dt:30+dt/2)'; tt = tt(tt >= 5); Gm = 1/(1+(w*tau)^2);
qa = deg2rad(15)*Gm; da = 0.27*Gm;
q = deg2rad(45) + qa*sin(w*tt); qd = qa*w*cos(w*tt); qdd = -qa*w^2*sin(w*tt);
d = 9.77 + da*sin(w*tt); dd = da*w*cos(w*tt); ddd = -da*w^2*sin(w*tt);
r = d + prm.c; s = d + prm.xref; g = prm.g;
F3 = s.*cos(q); M3 = r.^2.*qdd + 2*r.*dd.*qd + g*r.*cos(q); F4 = sin(q); M4 = ddd - r.*qd.^2 + g*sin(q);
S2 = [F3-mean(F3) M3-mean(M3)]; sv = svd(S2./vecnorm(S2)); kOld = sv(1)/sv(end);
kL = @(Ln) local_kold(S2, Ln*[F4-mean(F4) M4-mean(M4)]);
RES.reproduction_18Nov = struct('kappa_saddle',kOld,'kappa_2p80',kL(2.80),'kappa_10',kL(10));
say('\nReproduction of 18 Nov construction: kappa_saddle %.4f | kappa(L_n 2.80) %.4f | kappa(L_n 10) %.4f\n', kOld, kL(2.80), kL(10));

RES.gates = struct('G1',g1,'G2',g2,'G3',g3);
say('\nGates: G1 %s | G2 %s | G3 %s\n', local_pf(g1), local_pf(g2), local_pf(g3));
if strcmp(mode,'run') && ~(g1 && g2 && g3)
    error('run_MS02P06_rev2:gate', 'A gate failed (see log); results are not saved.');
end
save(fullfile(outdir,'MS02P06_rev2_results.mat'), 'RES', '-v7');
say('Saved %s\n', fullfile(outdir,'MS02P06_rev2_results.mat'));
end

function th = local_angle(a, B)
% principal angle (deg) between vector a and span(B), via an orthonormal basis.
% Columns are normalised first (the angle does not depend on column scaling).
a = a/norm(a); B = B./vecnorm(B);
[U, S, ~] = svd(B, 'econ'); sv = diag(S); U = U(:, sv > max(size(B))*eps(sv(1)));
p = U'*a; th = atan2d(norm(a - U*p), norm(p));
end
function k = local_kold(S2, S4)
Sj = [S2; S4]; sv = svd(Sj./vecnorm(Sj)); k = sv(1)/sv(end);
end
function s = local_list(v, f), s = strjoin(arrayfun(@(x) sprintf(f,x), v, 'UniformOutput', false), ', '); end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
function s = local_pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
function h = local_md5(f)
fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
