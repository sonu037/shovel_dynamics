function make_deck_figures()
%MAKE_DECK_FIGURES  Draw every deck figure from the archived experiment files.
%   Reads only closed-run archives (never re-simulates) and writes PNGs to
%   deck/figures/. Rule: a deck figure must be regenerable from its
%   experiment folder. Run after each closure, then run build_deck.py.
%   House style: Arial, CMPDI navy/orange. Typesetting (ISO 80000-2):
%   quantity symbols italic ({\it q}_3, {\it\tau}, {\it F_x}), descriptive
%   subscripts, units, transpose T and capital Greek upright; true minus.

root = fileparts(fileparts(mfilename('fullpath')));
out  = fullfile(root,'deck','figures'); if ~isfolder(out), mkdir(out); end
NAVY = [31 78 156]/255; ORANGE = [232 117 26]/255; GREEN = [46 125 50]/255; GREY = [0.45 0.45 0.45];
set(groot,'defaultAxesFontName','Arial','defaultTextFontName','Arial','defaultLegendFontName','Arial', ...
    'defaultAxesFontSize',15,'defaultLineLineWidth',1.6,'defaultAxesTitleFontWeight','bold', ...
    'defaultAxesTitleFontSizeMultiplier',1.05,'defaultAxesGridAlpha',0.15,'defaultAxesBox','on');
pos = [0 0 900 680];
MINUS = char(8722); MID = char(183);

%% M1 closure: parameter errors, cases A-D
E = fullfile(root,'M1','experiments','2026-12-02_m1_closure');
cases = {'run_A_M1','A  M1, sensed accel.'; 'run_B_M1_gradient','B  M1, gradient() accel.'; ...
         'run_C_M1C_tanh','C  M1C, tanh column'; 'run_D_M1C_sign','D  M1C, sign column'};
names = {'m','c','Izz','fv3','fc3'}; err = nan(4,5); fc3abs = nan(4,1);
for k = 1:4
    r = load(fullfile(E,[cases{k,1} '.mat'])); r = r.results; p = r.params_used;
    fc3true = p.fc3 * double(p.model_has_coulomb_rev);   % M1 has no Coulomb friction: truth 0
    tru = [p.m p.c p.Izz p.fv3 fc3true];
    for j = 1:5
        est = r.ident.(names{j});
        if tru(j) == 0, err(k,j) = NaN; fc3abs(k) = est; else, err(k,j) = abs(est/tru(j) - 1); end
    end
end
f = figure('Visible','off','Color','w','Position',pos);
b = bar(max(err',1e-12),'EdgeColor','none','BarWidth',0.85);
cols = {NAVY, ORANGE, GREEN, GREY}; for k = 1:4, b(k).FaceColor = cols{k}; end
set(gca,'YScale','log','YMinorGrid','off','TickLabelInterpreter','tex', ...
    'XTickLabel',{'{\itm}','{\itc}','{\itI}_{\itzz}','{\itf}_{v3}','{\itf}_{c3}'});
ylim([1e-12 10]); yticks(10.^(-12:2:0)); grid on; ylabel('|relative error|');
legend(cases(:,2),'Location','northwest','Box','off');
title('Identified parameter error by case (no bar = below 10^{-12})');
subtitle(sprintf(['{\\itf}_{c3} shown for M1C only. M1 has no Coulomb term (truth 0): ' ...
    'A gives %s N%sm, B gives %s N%sm'], strrep(sprintf('%.1e',fc3abs(1)),'-',MINUS), MID, ...
    strrep(sprintf('%.1f',fc3abs(2)),'-',MINUS), MID),'FontSize',12);
exportgraphics(f, fullfile(out,'m1_closure_param_errors.png'),'Resolution',220); close(f);

%% MS02P01 rev2: zero-force residual, original vs exact damping
E = fullfile(root,'M2','experiments','01_zero_force','rev2');
A = load(fullfile(E,'MS02P01_rev2_A.mat')); A = A.R; B = load(fullfile(E,'MS02P01_rev2_B.mat')); B = B.R;
db = 66.322512 - 3800*pi/180; i = A.trimIdx; t = A.t(i);
f = figure('Visible','off','Color','w','Position',pos);
semilogy(t, abs(A.sig.e_tau3(i)), 'Color',ORANGE,'LineWidth',2.4); hold on
semilogy(t, abs(db*A.sig.q3d(i)*180/pi), '--','Color','k','LineWidth',1.2);
semilogy(t, abs(B.sig.e_tau3(i)), 'Color',NAVY,'LineWidth',1.0);
grid on; ylim([1e-13 1e-4]); yticks(10.^(-12:2:-4));
xlabel('time {\itt} (s)'); ylabel(['|residual {\it\tau}_3| (N' MID 'm)']);
legend({'A  original model (damping 66.322512)', ...
        'prediction  \Delta{\itb} d{\itq}_3/d{\itt}', ...
        'B  exact damping 3800\pi/180'},'Location','southeast','Box','off');
title('Zero-force residual: the {\itq}_3 floor is the damping rounding');
exportgraphics(f, fullfile(out,'ms02p01_floor.png'),'Resolution',220); close(f);

%% MS02P02 rev2: horizontal + vertical force recovered; control without Fx
E = fullfile(root,'M2','experiments','02_known_load','rev2');
D = load(fullfile(E,'MS02P02_rev2_D.mat')); D = D.R; x = D.sig; i = D.trimIdx; t = D.t(i);
Q3nofx = x.s .* x.Fy .* cos(x.q3);
f = figure('Visible','off','Color','w','Position',[0 0 1150 720]);
tiledlayout(f,1,2,'TileSpacing','compact','Padding','compact');
nexttile; plot(t, x.e_tau3(i)/1e3, 'Color',NAVY,'LineWidth',2.6); hold on
plot(t, x.ref3(i)/1e3, '--','Color','k','LineWidth',1.2); plot(t, -Q3nofx(i)/1e3, ':', 'Color',ORANGE,'LineWidth',1.8);
grid on; xlabel('time {\itt} (s)'); ylabel(['residual {\it\tau}_3 (kN' MID 'm)']); ylim([-800 800]);
legend({'residual', [MINUS '{\itJ}^T{\itF}  ({\itF_x} and {\itF_y})'], ...
        [MINUS '{\itJ}^T{\itF} without {\itF_x}  (control)']},'Location','southoutside','Box','off');
title('Case D: {\itF_x} = {\itF_y} = 100 kN at the bail');
nexttile; plot(x.Qq3_pred(i)/1e3, x.e_tau3(i)/1e3, '.', 'Color',NAVY,'MarkerSize',7); hold on
plot(Q3nofx(i)/1e3, x.e_tau3(i)/1e3, '.', 'Color',ORANGE,'MarkerSize',5);
grid on; axis square; lim = 700; xlim([-lim lim]); ylim([-lim lim]);
xlabel(['predicted {\itQ}_{{\itq}_3} (kN' MID 'm)']); ylabel(['residual (kN' MID 'm)']);
legend({['with {\itF_x}: slope ' MINUS '1.0000000'], ['{\itF_x} dropped: 1 ' MINUS ' {\itR}^2 = 0.925']}, ...
       'Location','southoutside','Box','off');
title('Residual against {\itJ}^T{\itF}');
% axis tick labels: true minus sign
for ax = findall(f,'Type','axes')'
    ax.XTickLabel = strrep(ax.XTickLabel,'-',MINUS); ax.YTickLabel = strrep(ax.YTickLabel,'-',MINUS);
end
exportgraphics(f, fullfile(out,'ms02p02_fxy.png'),'Resolution',220); close(f);

fprintf('Deck figures written to %s\n', out);
end
