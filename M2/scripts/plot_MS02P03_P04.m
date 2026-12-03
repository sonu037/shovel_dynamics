function plot_MS02P03_P04()
%PLOT_MS02P03_P04  Figures F1-F8 for MS02P03 and MS02P04 (originals and rev2).
%   Reads only committed .mat files; runs no simulation. Writes PNG (300 dpi)
%   and PDF to M2/figures/P03_P04/ and a log of every plotted key value
%   (plot_MS02P03_P04_log.txt) for the provenance table FIGURES.md.
%
%   Data:
%     M2/experiments/03_amplitude_sweep/M2_03_*kN.mat          (2026-09-02, ORIG)
%     M2/experiments/03_amplitude_sweep/rev2/MS02P03_rev2_summary.mat  (job 121)
%     M2/experiments/04_frequency_sweep/rev2/MS02P04_rev2_summary.mat  (job 118)
%     M2/experiments/04_frequency_sweep/rev2/MS02P04_rev2_ORIG_{W,N}_w*.mat
%   Replaces the five matplotlib figures in the old CMPDI decks, whose scripts
%   were never committed (audit 2026-12-03, section 3).

repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
ex   = fullfile(repo,'M2','experiments');
out  = fullfile(repo,'M2','figures','P03_P04'); if ~isfolder(out), mkdir(out); end
logf = fopen(fullfile(out,'plot_MS02P03_P04_log.txt'),'w');
say  = @(varargin) local_say(logf, varargin{:});
[~, head] = system(sprintf('git -C "%s" rev-parse --short HEAD', repo));
say('plot_MS02P03_P04  %s  commit %s  MATLAB %s\n', char(datetime("now")), strtrim(head), version);

C = struct('V',[0.00 0.35 0.65], 'H',[0.85 0.37 0.01], 'XY',[0.13 0.55 0.13], ...
           'O',[0.45 0.45 0.45], 'N',[0.49 0.18 0.56]);
set(groot,'defaultAxesFontSize',9,'defaultLineLineWidth',1.2,'defaultAxesBox','on', ...
    'defaultAxesTickLabelInterpreter','tex','defaultTextInterpreter','tex');

S3 = load(fullfile(ex,'03_amplitude_sweep','rev2','MS02P03_rev2_summary.mat')); S3 = S3.S;
S4 = load(fullfile(ex,'04_frequency_sweep','rev2','MS02P04_rev2_summary.mat')); S4 = S4.S;
A  = S3.amplitude_N/1e3; W = S4.omega_traj;
db = 66.322512 - 3800*pi/180;

%% F1  P03 recovery error against amplitude
f = local_fig(17, 7.5);
subplot(1,2,1); hold on
loglog(A, S3.ORIG.maxErr_q3, 'o-', 'Color', C.O);
loglog(A, S3.ED.maxErr_q3, 's-', 'Color', C.V);
loglog(A, S3.FXY_X.maxErr_q3, '^-', 'Color', C.H);
loglog(A, S3.FXY_XY.maxErr_q3, 'd-', 'Color', C.XY);
set(gca,'XScale','log','YScale','log','XTick',A); xlim([7 1400]); ylim([1e-9 1e-5]); grid on
xlabel('Load amplitude per component [kN]'); ylabel('max |error|, saddle (q_3) [N m]');
title('(a) Absolute error');
legend({'Original model, vertical','Exact damping, vertical','Horizontal (F_x)','F_x = F_y'}, 'Location','east','FontSize',7);
text(9, 3.2e-6, 'damping rounding \Deltab \times dq_3/dt', 'FontSize',7, 'Color', C.O);
subplot(1,2,2); hold on
loglog(A, S3.ORIG.relErr_q3, 'o-', 'Color', C.O);
loglog(A, S3.ED.relErr_q3, 's-', 'Color', C.V);
loglog(A, S3.FXY_X.relErr_q3, '^-', 'Color', C.H);
loglog(A, S3.FXY_XY.relErr_q3, 'd-', 'Color', C.XY);
loglog(A, S3.ORIG.relErr_q3(1)*A(1)./A, 'k:');
set(gca,'XScale','log','YScale','log','XTick',A); xlim([7 1400]); grid on
xlabel('Load amplitude per component [kN]'); ylabel('max |error| / peak reference, q_3 [-]');
title('(b) Relative error (dotted: 1/F)');
local_save(f, out, 'F1_P03_error_vs_amplitude');
say('F1 amplitudes %s kN\n   ORIG q3 %s\n   ED q3 %s\n   FXY_X q3 %s\n   FXY_XY q3 %s\n   ORIG rel %s\n', mat2str(A), ...
    mat2str(S3.ORIG.maxErr_q3,7), mat2str(S3.ED.maxErr_q3,4), mat2str(S3.FXY_X.maxErr_q3,4), mat2str(S3.FXY_XY.maxErr_q3,4), mat2str(S3.ORIG.relErr_q3,4));

%% F2  P03 collapse (2026-09-02 archives, original model)
f = local_fig(17, 7.5); cm = parula(numel(A)+1); dev = zeros(size(A));
R100 = local_load(fullfile(ex,'03_amplitude_sweep','M2_03_100kN.mat'));
i = R100.trimIdx; t = R100.t(i); n100 = -R100.sig.e_tau3(i)/100e3;
for k = 1:numel(A)
    R = local_load(fullfile(ex,'03_amplitude_sweep',sprintf('M2_03_%gkN.mat',A(k))));
    nk = -R.sig.e_tau3(i)/(A(k)*1e3);
    subplot(1,2,1); hold on; plot(t, nk, 'Color', cm(k,:));
    subplot(1,2,2); hold on
    if A(k) ~= 100, semilogy(t, abs(nk - n100), 'Color', cm(k,:)); end
    dev(k) = max(abs(nk - n100));
end
pk = abs(db*rad2deg(R100.sig.q3d(i))) * abs(1/10e3 - 1/100e3);
subplot(1,2,1); grid on; xlabel('t [s]'); ylabel('-e_{\tau3} / F_0 [N m per N]');
ylim([-16 8]); title('(a) Normalised; all six overlap'); legend(compose('%g kN',A),'Location','south','FontSize',6,'NumColumns',2);
subplot(1,2,2); semilogy(t, pk, 'k:'); set(gca,'YScale','log'); grid on; ylim([1e-14 1e-9]);
legend([compose('%g kN',A(A~=100)) {'predicted, 10 kN'}],'Location','southoutside','FontSize',6,'NumColumns',3);
xlabel('t [s]'); ylabel('|difference| [N m per N]');
title('(b) Difference from the 100 kN curve');
local_save(f, out, 'F2_P03_collapse');
say('F2 max deviation from 100 kN curve per amplitude %s (N m per N); damping-term prediction at 10 kN max %.3e\n', mat2str(dev,4), max(pk));

%% F3  P04 vertical load: 1-r against omega, whole periods and 25 s window
f = local_fig(17, 7.5);
fam = {'W','N'}; nm = {'Wide stroke (A_{d4} = 2 m)','Narrow stroke (A_{d4} = 0.27 m)'};
for k = 1:2
    subplot(1,2,k); hold on
    p = S4.(['ORIG_' fam{k}]).periods; l = S4.(['ORIG_' fam{k}]).legacy;
    semilogy(W, [p.one_minus_r_full], 'o-', 'Color', C.V);
    semilogy(W, [l.one_minus_r_full], 's--', 'Color', C.O);
    set(gca,'YScale','log'); grid on; xlim([0.25 1.45])
    xlabel('\omega_{traj} [rad/s]'); ylabel('1 - r(s_{load}, s_{full}) [-]'); title(sprintf('(%c) %s', 'a'+k-1, nm{k}));
    legend({'whole periods','25 s window (4 Sep)'},'Location','southoutside','Orientation','horizontal','FontSize',7);
    say('F3 %s periods %s | legacy %s | nPeriods %s\n', fam{k}, mat2str([p.one_minus_r_full],4), mat2str([l.one_minus_r_full],4), mat2str([p.nPeriods]));
end
local_save(f, out, 'F3_P04_vertical_separability');

%% F4  P04 horizontal against vertical load (saddle channel, whole periods)
f = local_fig(17, 7.5);
for k = 1:2
    subplot(1,2,k); hold on
    p = S4.(['ORIG_' fam{k}]).periods;
    semilogy(W, [p.one_minus_abs_rx_full], '^-', 'Color', C.H);
    semilogy(W, [p.one_minus_abs_rxy_full], 'd-', 'Color', C.XY);
    semilogy(W, [p.one_minus_r_full], 'o-', 'Color', C.V);
    set(gca,'YScale','log'); grid on; xlim([0.25 1.45])
    xlabel('\omega_{traj} [rad/s]'); ylabel('1 - |r(load column, mass column)| [-]'); title(sprintf('(%c) %s', 'a'+k-1, nm{k}));
    legend({'horizontal F_x','F_x = F_y','vertical F_y'},'Location','southoutside','Orientation','horizontal','FontSize',7);
    say('F4 %s horizontal %s | Fx=Fy %s | vertical %s | min ratio H/V %.1f\n', fam{k}, mat2str([p.one_minus_abs_rx_full],4), ...
        mat2str([p.one_minus_abs_rxy_full],4), mat2str([p.one_minus_r_full],4), min([p.one_minus_abs_rx_full]./[p.one_minus_r_full]));
end
local_save(f, out, 'F4_P04_horizontal_vs_vertical');

%% F5  P04 crowd trajectories with the whole-period window
f = local_fig(17, 8.5); wl = {'0p314','0p500','0p700','1p000','1p360'}; cw = lines(5);
for k = 1:2
    subplot(1,2,k); hold on
    for j = 1:5
        R = local_load(fullfile(ex,'04_frequency_sweep','rev2',sprintf('MS02P04_rev2_ORIG_%s_w%s.mat',fam{k},wl{j})));
        plot(R.t, R.sig.d4, 'Color', cw(j,:));
        ts = R.sens_periods.tStart;
        plot([ts ts], ylim*0 + [min(R.sig.d4) max(R.sig.d4)], ':', 'Color', cw(j,:), 'HandleVisibility','off');
        say('F5 %s w%s: d4 [%.4f %.4f] m, whole-period window from t = %.2f s (%d periods)\n', fam{k}, wl{j}, min(R.sig.d4), max(R.sig.d4), ts, R.sens_periods.nPeriods);
    end
    xline(5, 'k--', 'HandleVisibility','off'); grid on
    xlabel('t [s]'); ylabel('d_4 [m]'); title(sprintf('(%c) %s', 'a'+k-1, nm{k}));
    if k == 2, lg = legend(compose('\\omega = %.3g', W),'Location','eastoutside','FontSize',6); lg.Title.String = {'dashed: trim 5 s','dotted: window start'}; end
end
local_save(f, out, 'F5_P04_crowd_trajectories');

%% F6  P04 admissibility: crowd speed and acceleration against limits
f = local_fig(17, 7.5);
subplot(1,2,1); hold on
for k = 1:2, l = S4.(['ORIG_' fam{k}]).legacy; plot(W, [l.d4dot_max], 'o-', 'Color', C.(char('V'*(k==1) + 'N'*(k==2)))); end
yline(0.76,'--','WK-55 0.76 m/s (Bi 2020)','FontSize',7); yline(0.54,'-','WK-20 0.54 m/s (OEM)','FontSize',7,'Color',[0.8 0 0]);
grid on; xlim([0.25 1.45]); xlabel('\omega_{traj} [rad/s]'); ylabel('max |dd_4/dt| [m/s]');
title('(a) Crowd speed'); legend({'wide','narrow'},'Location','northwest','FontSize',7);
subplot(1,2,2); hold on
for k = 1:2, l = S4.(['ORIG_' fam{k}]).legacy; plot(W, [l.d4ddot_max], 'o-', 'Color', C.(char('V'*(k==1) + 'N'*(k==2)))); end
yline(0.5,'--','0.5 m/s^2 (Bi 2020)','FontSize',7,'LabelHorizontalAlignment','center','LabelVerticalAlignment','top');
grid on; xlim([0.25 1.45]); xlabel('\omega_{traj} [rad/s]'); ylabel('max |d^2d_4/dt^2| [m/s^2]');
title('(b) Crowd acceleration'); legend({'wide','narrow'},'Location','northwest','FontSize',7);
local_save(f, out, 'F6_P04_admissibility');
for k = 1:2, l = S4.(['ORIG_' fam{k}]).legacy;
    say('F6 %s (t >= 5 s) max d4dot %s m/s | max d4ddot %s m/s^2\n', fam{k}, mat2str([l.d4dot_max],4), mat2str([l.d4ddot_max],4)); end

%% F7  P04 recovery error against omega: original, exact damping, horizontal
f = local_fig(17, 7.5);
for k = 1:2
    subplot(1,2,k); hold on
    semilogy(W, S4.(['ORIG_' fam{k}]).maxErr_q3, 'o-', 'Color', C.O);
    semilogy(W, S4.(['ED_' fam{k}]).maxErr_q3, 's-', 'Color', C.V);
    semilogy(W, S4.(['FXY_X_' fam{k}]).maxErr_q3, '^-', 'Color', C.H);
    semilogy(W, S4.(['FXY_XY_' fam{k}]).maxErr_q3, 'd-', 'Color', C.XY);
    set(gca,'YScale','log'); ylim([1e-9 2e-5]); grid on; xlim([0.25 1.45])
    xlabel('\omega_{traj} [rad/s]'); ylabel('max |error|, q_3 [N m]'); sn = {'Wide','Narrow'}; title(sprintf('(%c) %s stroke, 100 kN', 'a'+k-1, sn{k}));
    legend({'Original model, vertical','Exact damping, vertical','Horizontal (F_x)','F_x = F_y'},'Location','east','FontSize',7);
    say('F7 %s ORIG %s | ED %s | FXY_X %s | FXY_XY %s\n', fam{k}, mat2str(S4.(['ORIG_' fam{k}]).maxErr_q3,4), mat2str(S4.(['ED_' fam{k}]).maxErr_q3,4), ...
        mat2str(S4.(['FXY_X_' fam{k}]).maxErr_q3,4), mat2str(S4.(['FXY_XY_' fam{k}]).maxErr_q3,4));
end
local_save(f, out, 'F7_P04_error_vs_omega');

%% F8  Crowd-channel and two-channel separability (P03 rev2)
f = local_fig(17, 13); s = S3.sep_periods; G = S3.grid;
subplot(2,2,1);
b = bar([s.sad_V s.sad_H s.sad_XY; s.crd_V s.crd_H s.crd_XY]); set(gca,'YScale','log','XTickLabel',{'saddle (q_3)','crowd (d_4)'}); grid on
b(1).FaceColor = C.V; b(2).FaceColor = C.H; b(3).FaceColor = C.XY; ylim([1e-5 2])
ylabel('1 - |r| with mass column [-]'); title('(a) Separability, P03 trajectory, last period');
legend({'vertical','horizontal','F_x = F_y'},'Location','northoutside','Orientation','horizontal','FontSize',7);
set(gca,'YScale','log','YLim',[1e-5 2],'YTick',10.^(-5:0)); grid on
subplot(2,2,2);
imagesc(G.q3_deg, G.d4, abs(G.det_V)'); axis xy; cb = colorbar; cb.Label.String = '|det| [m^2/s^2]'; clim([0 120]);
xlabel('q_3 [deg]'); ylabel('d_4 [m]'); title('(b) Vertical load');
subplot(2,2,3);
imagesc(G.q3_deg, G.d4, abs(G.det_H)'); axis xy; cb = colorbar; cb.Label.String = '|det| [m^2/s^2]'; clim([0 120]);
xlabel('q_3 [deg]'); ylabel('d_4 [m]'); title('(c) Horizontal load');
subplot(2,2,4); hold on
j0 = find(G.d4 >= 7.3 - 1e-9, 1);
plot(G.q3_deg, abs(G.det_V(:,j0)), 'Color', C.V); plot(G.q3_deg, abs(G.det_H(:,j0)), 'Color', C.H);
xline(0,'k:'); xregion(-21,-3,'FaceColor',[0.9 0.9 0.6]); grid on
xlim([-60 70]); xlabel('q_3 [deg]'); ylabel('|det| [m^2/s^2]'); title(sprintf('(d) At d_4 = %.1f m; shaded: E1 lifting', G.d4(j0)));
legend({'vertical','horizontal'},'Location','north','Orientation','horizontal','FontSize',7);
local_save(f, out, 'F8_P03_crowd_and_two_channel');
[mH, iH] = min(abs(G.det_H(:)));
say('F8 saddle 1-|r| V %.6g H %.6g XY %.6g | crowd V %.6g H %.6g XY %.6g\n', s.sad_V, s.sad_H, s.sad_XY, s.crd_V, s.crd_H, s.crd_XY);
say('   grid: max |det_V| on q3=0 %.1e; min |det_H| %.4f; at d4 = %.1f: |det_V(0)| %.2e, |det_H(0)| %.3f, |det_V(-21)| %.3f, |det_H(-21)| %.3f\n', ...
    max(abs(G.det_V(G.q3_deg==0,:))), mH, G.d4(j0), abs(G.det_V(G.q3_deg==0,j0)), abs(G.det_H(G.q3_deg==0,j0)), ...
    abs(G.det_V(G.q3_deg==-21,j0)), abs(G.det_H(G.q3_deg==-21,j0)));
say('DONE\n'); fclose(logf);
end

%% ---------------------------------------------------------------------
function f = local_fig(wcm, hcm)
f = figure('Visible','off','Units','centimeters','Position',[2 2 wcm hcm],'Color','w');
end
function local_save(f, out, name)
exportgraphics(f, fullfile(out,[name '.png']), 'Resolution', 300);
exportgraphics(f, fullfile(out,[name '.pdf']), 'ContentType','vector');
close(f);
end
function R = local_load(fn)
d = load(fn); R = d.R;
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
