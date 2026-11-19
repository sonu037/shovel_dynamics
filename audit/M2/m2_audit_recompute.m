function A = m2_audit_recompute(root)
%M2_AUDIT_RECOMPUTE  Independent read-only recomputation of the M2 (MS02P01-P08B) headline numbers.
%
%   A = m2_audit_recompute(root)   root = repository root (default: pwd)
%
%   READ-ONLY. Loads the saved M2 .mat archives and recomputes every headline
%   number from the RAW SAVED SIGNALS with code written for this audit:
%     - the M1 inverse dynamics are re-implemented here (not taken from R.sig.*_model),
%     - J'F is re-implemented here (not taken from R.sig.Q*_pred),
%     - regression is done with backslash on [x 1] (not polyfit),
%     - P07 is re-derived and a second, direct identification with the wrong c is added,
%     - P06 conditioning is recomputed from the Simscape archives (not analytic trajectories).
%   Nothing in the repository is written except the output file named below.
%
%   Output: audit/M2/m2_audit_recompute_results.mat and a console log.
%
%   Audit date: 2026-11-19.

if nargin < 1, root = pwd; end
E = fullfile(root, 'M2', 'experiments');
A = struct('date', datestr(now, 'yyyy-mm-dd HH:MM:SS'), 'root', root); %#ok<TNOW1,DATST>
[~, h] = system(sprintf('git -C "%s" rev-parse HEAD', root)); A.head = strtrim(h);
[~, d] = system(sprintf('git -C "%s" status --porcelain -- M2', root)); A.M2_tree_clean = isempty(strtrim(d));

P = struct('Md', 54300, 'Izz', 287900, 'c', -1.32, 'fv3', 3800, 'fv4', 1473, 'g', 9.80665);

hr('0. Provenance of every recover_load-format archive');
f = dir(fullfile(E, '**', '*.mat'));
prov = {};
for k = 1:numel(f)
    p = fullfile(f(k).folder, f(k).name);
    w = whos('-file', p);
    if any(strcmp({w.name}, 'R'))
        S = load(p, 'R'); R = S.R;
        if isfield(R, 'prov')
            prov(end+1, :) = {rel(p, root), R.prov.timestamp, R.prov.gitCommit, R.prov.gitDirty}; %#ok<AGROW>
        elseif isfield(R, 'meta')
            m = R.meta; dd = 'clean'; if m.dirty, dd = 'DIRTY'; end
            ts = ''; if isfield(m, 'stamp'), ts = m.stamp; end
            prov(end+1, :) = {rel(p, root), ts, m.commit(1:min(7, end)), dd}; %#ok<AGROW>
        end
    end
end
for k = 1:size(prov, 1), fprintf('  %-78s %s  %-8s %s\n', prov{k, :}); end
A.provenance = prov;
fprintf('  -> %d of %d archives carry a DIRTY working-tree flag\n', sum(contains(prov(:, 4), 'DIRTY')), size(prov, 1));

hr('1. Recovery identity recomputed from raw signals (all recover_load archives)');
fprintf('  %-46s %8s %10s %10s %11s %11s %10s %10s\n', 'file', 'Fy_pk kN', 'slope3', 'slope4', '1-R2 q3', 'maxErr q3', 'relMax q3', 'dModel3');
T1 = {};
for k = 1:size(prov, 1)
    p = fullfile(root, prov{k, 1});
    S = load(p, 'R'); R = S.R;
    if ~isfield(R, 'sig'), continue; end
    x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
    [t3, f4] = m1(P, x.q3, x.q3d, x.q3dd, x.d4, x.d4d, x.d4dd);
    dModel3 = max(abs(t3 - x.tau3_model)) / max(abs(t3));   % my model vs the saved model
    st = R.opt.Station;
    s = x.d4 + st;
    Q3 = s .* (x.Fy .* cos(x.q3) - x.Fx .* sin(x.q3));
    Q4 = x.Fx .* cos(x.q3) + x.Fy .* sin(x.q3);
    e3 = x.tau3_meas - t3; e4 = x.f4_meas - f4;
    o = struct('file', prov{k, 1}, 'Fy_pk', max(abs(x.Fy)), 'Fx_pk', max(abs(x.Fx)), 'dModel3', dModel3);
    if max(abs(Q3(i))) == 0
        o.null_max3 = max(abs(e3(i))); o.null_max4 = max(abs(e4(i)));
        o.null_rel3 = o.null_max3 / max(abs(t3(i))); o.null_rel4 = o.null_max4 / max(abs(f4(i)));
        fprintf('  %-46s NULL  max|e3| %.6e (rel %.3e)  max|e4| %.6e (rel %.3e)\n', short(o.file), o.null_max3, o.null_rel3, o.null_max4, o.null_rel4);
    else
        [o.slope3, o.omr3] = fit1(Q3(i), e3(i)); [o.slope4, o.omr4] = fit1(Q4(i), e4(i));
        o.maxErr3 = max(abs(e3(i) + Q3(i))); o.relMax3 = o.maxErr3 / max(abs(Q3(i)));
        o.maxErr4 = max(abs(e4(i) + Q4(i))); o.relMax4 = o.maxErr4 / max(abs(Q4(i)));
        o.d4_half = (max(x.d4) - min(x.d4)) / 2;
        o.saved_slope3 = R.q3.slope; o.saved_omr3 = R.q3.oneMinusR2;
        fprintf('  %-46s %8.1f %10.6f %10.6f %11.4e %11.4e %10.3e %10.1e\n', short(o.file), o.Fy_pk / 1e3, o.slope3, o.slope4, o.omr3, o.maxErr3, o.relMax3, dModel3);
    end
    T1{end+1} = o; %#ok<AGROW>
end
A.recovery = T1;

hr('2. Specific claims.md values');
g = @(n) T1{find(cellfun(@(o) contains(o.file, n), T1), 1)};
o = g('M2_null'); chk('P01 floor q3 [N m]', o.null_max3, 2.00e-06, 0.01); chk('P01 floor d4 [N]', o.null_max4, 2.91e-10, 0.01);
chk('P01 rel q3', o.null_rel3, 7.04e-13, 0.01); chk('P01 rel d4', o.null_rel4, 6.46e-16, 0.01);
o = g('sp1p50'); chk('P02 1-R2 q3', o.omr3, 7.67e-24, 0.02); chk('P02 max err/peak', o.relMax3, 2.7e-12, 0.05);
lv = [10 50 100 200 500 1000];
for L = lv
    o = g(sprintf('M2_03_%dkN', L));
    fprintf('  P03 %5d kN: Fy_pk %.1f kN, Fx_pk %.1f, slope %.6f/%.6f, maxErr %.6e, rel %.4e\n', L, o.Fy_pk / 1e3, o.Fx_pk, o.slope3, o.slope4, o.maxErr3, o.relMax3);
end
o = g('s-1p32');            fprintf('  Wrong station (wide)       slope %.6f  1-R2 %.6e  (claim 1.378454 / 2.691764e-03)\n', o.slope3, o.omr3); w1 = o.omr3;
o = g('wrongstation_bi_band'); fprintf('  Wrong station (Bi band)    slope %.6f  1-R2 %.6e  (claim 1.334832 / 2.998519e-05)\n', o.slope3, o.omr3);
fprintf('  Collapse ratio            %.2fx (claim 89.77x)\n', w1 / o.omr3);
o = g('crowdparam_readback'); fprintf('  Crowd half-range A=2       %.6f m (claim 1.999507)\n', o.d4_half);
o = g('crowdparam_control');  fprintf('  Crowd half-range A=1       %.6f m (claim 0.999753)\n', o.d4_half);

hr('3. P04 sensitivity correlations recomputed from the per-frequency Simscape archives');
wv = {'0.314', '0.500', '0.700', '1.000', '1.360'};
for fam = {'M2_04_w', 'M2_04n_w'}
    for j = 1:numel(wv)
        fn = fullfile(E, '04_frequency_sweep', [fam{1} wv{j} '.mat']);
        S = load(fn, 'R'); R = S.R; x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
        [sl, sg, si, sc] = sens(P, x, i);
        A.p04.(matlab.lang.makeValidName([fam{1} wv{j}])) = [corr(sl, sg), corr(sl, si), corr(sl, sc), corr(sl, sg + si + sc), rms(si) / rms(sc)];
        fprintf('  %-12s w=%s  r(L,grav) %.10f  r(L,in) %.7f  r(L,full) %.10f  1-r_full %.4e  rms(s_in)/rms(s_co) %.3f\n', ...
            fam{1}, wv{j}, corr(sl, sg), corr(sl, si), corr(sl, sg + si + sc), 1 - corr(sl, sg + si + sc), rms(si) / rms(sc));
    end
end

hr('4. P05 rev2 Simscape spot checks recomputed');
sp = dir(fullfile(E, '05_configuration_sweep', 'rev2', 'MS02P05_*_spot_*.mat'));
for k = 1:numel(sp)
    S = load(fullfile(sp(k).folder, sp(k).name)); fnn = fieldnames(S); R = S.(fnn{1});
    if ~isfield(R, 'sig'), fprintf('  %s: no sig field (%s)\n', sp(k).name, strjoin(fieldnames(R), ',')); continue; end
    x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
    [t3, f4] = m1(P, x.q3, x.q3d, x.q3dd, x.d4, x.d4d, x.d4dd);
    s = x.d4 + R.opt.Station;
    Q3 = s .* (x.Fy .* cos(x.q3) - x.Fx .* sin(x.q3)); Q4 = x.Fx .* cos(x.q3) + x.Fy .* sin(x.q3);
    [a3, r3] = fit1(Q3(i), x.tau3_meas(i) - t3(i)); [a4, r4] = fit1(Q4(i), x.f4_meas(i) - f4(i));
    fprintf('  %-52s q3 %+6.1f deg  slope %.9f / %.9f  1-R2 %.2e / %.2e  peak|Q4| %.2f kN\n', sp(k).name, rad2deg(mean(x.q3(i))), a3, a4, r3, r4, max(abs(Q4(i))) / 1e3);
end
fprintf('  Part 1 coefficient 2.82*g/2 = %.4f m^2/s^2 (claim 13.83)\n', 2.82 * P.g / 2);
fprintf('  sin(2q)/sin(90deg): -21 deg %.3f, -10 deg %.3f, -3 deg %.3f (claim 0.67 / 0.34 / 0.10)\n', abs(sind(-42)), abs(sind(-20)), abs(sind(-6)));

hr('5. P06 conditioning recomputed from the Simscape narrow-band archives (not analytic)');
Ln = [0.1 0.5 1 2 2.8 3 5 10 30 100];
for j = 1:numel(wv)
    S = load(fullfile(E, '04_frequency_sweep', ['M2_04n_w' wv{j} '.mat']), 'R'); R = S.R; x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
    [k2, kj] = kap(P, x, i, Ln);
    [~, ib] = min(kj);
    fprintf('  narrow w=%s  kappa_saddle %8.2f  kappa_joint(Ln=2.8) %7.2f  (Ln=10) %7.2f  argmin_Ln %5.1f -> %.2f\n', wv{j}, k2, kj(Ln == 2.8), kj(Ln == 10), Ln(ib), kj(ib));
    A.p06.(sprintf('n_w%s', strrep(wv{j}, '.', 'p'))) = struct('kappa_saddle', k2, 'Ln', Ln, 'kappa_joint', kj);
end
Lf = logspace(-1, 2, 601);
S = load(fullfile(E, '04_frequency_sweep', 'M2_04n_w0.314.mat'), 'R'); R = S.R; x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
[~, kf] = kap(P, x, i, Lf); [kmin, ib] = min(kf);
fprintf('  fine sweep (narrow pi/10): min kappa_joint %.2f at Ln = %.2f m; kappa at 2.80 m = %.2f\n', kmin, Lf(ib), interp1(Lf, kf, 2.8));
fprintf('  frequency used by run_MS02P06_IdentifiabilityWeighting: 0.314; archives: %.7f (pi/10)\n', pi / 10);

hr('6. P07 fingerprint projection re-derived, and direct identification with the wrong c');
S = load(fullfile(E, '02_known_load', 'M2_100kN_0p1111Hz_sp1p50.mat'), 'R'); R = S.R; x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
q = x.q3(i); qd = x.q3d(i); qdd = x.q3dd(i); d4 = x.d4(i); d4d = x.d4d(i);
Q3 = (d4 + 1.5) .* x.Fy(i) .* cos(q);
tauRB = x.tau3_meas(i) + Q3;                       % actuator + load = rigid-body torque (no Coulomb in this plant)
basis = @(cc) [((d4 + cc).^2) .* qdd + 2 * (d4 + cc) .* d4d .* qd + P.g * (d4 + cc) .* cos(q), qdd, qd, tanh(qd / 3e-4)];
Phi0 = basis(P.c);
cw = P.c + 0.10;
tw = (P.Izz + P.Md * (d4 + cw).^2) .* qdd + 2 * P.Md * (d4 + cw) .* d4d .* qd + P.Md * P.g * (d4 + cw) .* cos(q) + P.fv3 * qd;
err = tw - x.tau3_meas(i) - Q3;                    % same definition as m2_p07 (model - measured - load)
th = Phi0 \ err;
fprintf('  (a) as archived: project (wrong-c model error) on the NOMINAL basis -> dMd %+.1f kg, dIzz %+.0f, dfv3 %+.1f, dfc3 %+.2f\n', th);
fprintf('      fraction of error RMS left unexplained: %.3f\n', rms(err - Phi0 * th) / rms(err));
thI = basis(cw) \ tauRB;                           % identify Md, Izz, fv3, fc3 with c fixed WRONG
fprintf('  (b) identification with c fixed at %.2f m (Md, Izz, fv3, fc3 free):\n', cw);
fprintf('      Md %.1f (%+.2f%%), Izz %.0f (%+.1f%%), fv3 %.1f (%+.1f%%), fc3 %.2f\n', thI(1), 100 * (thI(1) / P.Md - 1), thI(2), 100 * (thI(2) / P.Izz - 1), thI(3), 100 * (thI(3) / P.fv3 - 1), thI(4));
A.p07 = struct('archived_projection', th, 'identified_wrong_c', thI);

hr('7. P08 Part A: NRMSE recomputed from raw signals vs. the copied value');
o8 = load(fullfile(E, '08_held_out', 'M2_p08_held_out_results.mat')); P8 = o8.P08; fn8 = fieldnames(P8);
fprintf('  m2_p08_held_out_validation copies R.q3.NRMSE_pct from each archive; max stored value %.3e %%\n', max(cellfun(@(n) P8.(n).nrmse3_pct, fn8)));
mx = 0;
for k = 1:numel(T1)
    if isfield(T1{k}, 'maxErr3') && ~contains(T1{k}.file, {'s-1p32', 'wrongstation', 'SUPERSEDED'})
        S = load(fullfile(root, T1{k}.file), 'R'); R = S.R; x = R.sig; i = R.t >= R.opt.TrimStart - 1e-9;
        [t3, ~] = m1(P, x.q3, x.q3d, x.q3dd, x.d4, x.d4d, x.d4dd);
        Q3 = (x.d4 + R.opt.Station) .* (x.Fy .* cos(x.q3) - x.Fx .* sin(x.q3));
        e = (x.tau3_meas(i) - t3(i)) + Q3(i);
        mx = max(mx, 100 * rms(e) / (max(-Q3(i)) - min(-Q3(i))));
    end
end
fprintf('  max NRMSE_q3 recomputed over all correct-station archives: %.3e %% (claim < 4.3e-10 %%)\n', mx);

hr('8. P08B rev2: Fy bias recomputed from the saved Simscape signals');
S = load(fullfile(E, '08_held_out', 'rev2', 'MS02P08B_simscape_20261118_130959.mat'), 'R'); R = S.R;
for cn = fieldnames(R.cases)'
    C = R.cases.(cn{1}); Sg = C.signals;
    if isfield(Sg, 't'), t = Sg.t; elseif isfield(Sg, 'tout'), t = Sg.tout; else, fprintf('  signals fields: %s\n', strjoin(fieldnames(Sg), ',')); continue; end
    k = t >= R.meta.T_trim;
    q = Sg.q_3(k); qd = Sg.q_3_dot(k); qdd = Sg.q_3_ddot(k); dd4 = Sg.d_4(k); d4d = Sg.d_4_dot(k);
    Fy = Sg.outF(k); s = dd4 + R.truth.x_ref;
    for pp = {'truth', 'mismatch'}
        M = R.(pp{1}); r = dd4 + M.c;
        t3 = (M.Izz + M.Md * r.^2) .* qdd + 2 * M.Md * r .* d4d .* qd + M.Md * M.g * r .* cos(q) + M.fv3 * qd + M.fc3 * tanh(qd / M.eps_c);
        e = (t3 - Sg.tau3_cmd(k)) ./ (s .* cos(q)) - Fy;
        fprintf('  %-3s %-8s Fy error bias %+8.3f kN  rms %7.3f kN   (stored %+.3f)\n', cn{1}, pp{1}, mean(e) / 1e3, rms(e) / 1e3, ...
            ifelse(strcmp(pp{1}, 'truth'), C.control_bias_kN, C.mismatch_bias_kN));
    end
    % Gravity-only prediction of the mismatch bias, to show what the number is made of
    Mw = R.mismatch; Mt = R.truth;
    gb = mean((Mw.Md * (dd4 + Mw.c) - Mt.Md * (dd4 + Mt.c)) * Mt.g ./ s) / 1e3;
    fprintf('  %-3s gravity-term-only bias estimate  %+8.3f kN\n', cn{1}, gb);
end

out = fullfile(root, 'audit', 'M2', 'm2_audit_recompute_results.mat');
save(out, 'A');
fprintf('\nSaved %s\n', out);
end

% ---------------------------------------------------------------------------------------------
function [t3, f4] = m1(P, q, qd, qdd, d, dd, ddd)
r = d + P.c;
t3 = (P.Izz + P.Md * r.^2) .* qdd + 2 * P.Md * r .* dd .* qd + P.Md * P.g * r .* cos(q) + P.fv3 * qd;
f4 = P.Md * ddd - P.Md * r .* qd.^2 + P.Md * P.g * sin(q) + P.fv4 * dd;
end

function [a, omr] = fit1(x, y)
X = [x(:), ones(numel(x), 1)]; b = X \ y(:); a = b(1);
res = y(:) - X * b; omr = sum(res.^2) / sum((y(:) - mean(y)).^2);
end

function [sl, sg, si, sc] = sens(P, x, i)
q = x.q3(i); r = x.d4(i) + P.c;
sl = (x.d4(i) + 1.5) .* cos(q); sg = P.g * r .* cos(q);
si = r.^2 .* x.q3dd(i); sc = 2 * r .* x.d4d(i) .* x.q3d(i);
end

function [k2, kj] = kap(P, x, i, Ln)
q = x.q3(i); qd = x.q3d(i); qdd = x.q3dd(i); d = x.d4(i); dd = x.d4d(i); ddd = x.d4dd(i);
r = d + P.c; s = d + 1.5;
F3 = s .* cos(q); M3 = r.^2 .* qdd + 2 * r .* dd .* qd + P.g * r .* cos(q);
F4 = sin(q);      M4 = ddd - r .* qd.^2 + P.g * sin(q);
c0 = @(v) v - mean(v);
S2 = [c0(F3), c0(M3)]; k2 = cond(S2 ./ vecnorm(S2));
kj = zeros(size(Ln));
for j = 1:numel(Ln)
    Sj = [S2; Ln(j) * [c0(F4), c0(M4)]]; kj(j) = cond(Sj ./ vecnorm(Sj));
end
end

function chk(name, v, claim, tol)
ok = abs(v / claim - 1) <= tol;
fprintf('  %-26s %.6e   claim %.4e   %s\n', name, v, claim, ifelse(ok, 'MATCH', '** MISMATCH **'));
end

function y = ifelse(c, a, b), if c, y = a; else, y = b; end, end
function s = rel(p, root), s = strrep(strrep(p, [root filesep], ''), '\', '/'); end
function s = short(p), [~, s] = fileparts(p); end
function hr(t), fprintf('\n==== %s\n', t); end
