function make_deck_figures()
%MAKE_DECK_FIGURES  Draw every deck figure from the archived experiment files.
%   Reads only closed-run archives (never re-simulates) and writes PNGs to
%   deck/figures/. Rule: a deck figure must be regenerable from its
%   experiment folder. Run after each closure, then run build_deck.py.

root = fileparts(fileparts(mfilename('fullpath')));
out  = fullfile(root,'deck','figures'); if ~isfolder(out), mkdir(out); end
set(groot,'defaultAxesFontSize',13,'defaultLineLineWidth',1.4);

%% M1 closure: parameter errors, cases A-D
E = fullfile(root,'M1','experiments','2026-12-02_m1_closure');
cases = {'run_A_M1','A: M1 sensed accel.'; 'run_B_M1_gradient','B: M1 gradient() accel.'; ...
         'run_C_M1C_tanh','C: M1C tanh column'; 'run_D_M1C_sign','D: M1C sign column'};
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
f = figure('Visible','off','Color','w','Position',[0 0 1100 520]);
b = bar(max(err',1e-12)); set(gca,'YScale','log','XTickLabel',{'m','c','I_{zz}','f_{v3}','f_{c3}'});
ylim([1e-12 10]); grid on; ylabel('|relative error|');
legend(cases(:,2),'Location','northwest'); title('M1 closure run: identified parameter error by case (no bar = below 1e-12)');
subtitle(sprintf('f_{c3} shown for M1C only. M1 has no Coulomb term (truth 0): A gives %.1e N m, B gives %.1f N m', fc3abs(1), fc3abs(2)));
exportgraphics(f, fullfile(out,'m1_closure_param_errors.png'),'Resolution',200); close(f);

%% MS02P01 rev2: zero-force residual, original vs exact damping
E = fullfile(root,'M2','experiments','01_zero_force','rev2');
A = load(fullfile(E,'MS02P01_rev2_A.mat')); A = A.R; B = load(fullfile(E,'MS02P01_rev2_B.mat')); B = B.R;
db = 66.322512 - 3800*pi/180; i = A.trimIdx; t = A.t(i);
f = figure('Visible','off','Color','w','Position',[0 0 1100 520]);
semilogy(t, abs(A.sig.e_tau3(i)), 'Color',[0.85 0.33 0.10]); hold on
semilogy(t, abs(db*A.sig.q3d(i)*180/pi), 'k--');
semilogy(t, abs(B.sig.e_tau3(i)), 'Color',[0 0.45 0.74]);
grid on; ylim([1e-13 1e-4]); xlabel('time (s)'); ylabel('|zero-force residual \tau_3| (N m)');
legend({'original model (damping 66.322512)','prediction 4.24e-7 \times q̇_3 (deg/s)','exact damping 3800\pi/180'},'Location','northeast');
title('MS02P01 rev2: the q_3 "floor" was the damping rounding');
exportgraphics(f, fullfile(out,'ms02p01_floor.png'),'Resolution',200); close(f);

%% MS02P02 rev2: horizontal + vertical force recovered; control without Fx
E = fullfile(root,'M2','experiments','02_known_load','rev2');
D = load(fullfile(E,'MS02P02_rev2_D.mat')); D = D.R; x = D.sig; i = D.trimIdx; t = D.t(i);
Q3nofx = x.s .* x.Fy .* cos(x.q3);
f = figure('Visible','off','Color','w','Position',[0 0 1100 520]);
subplot(1,2,1); plot(t, x.e_tau3(i)/1e3, 'Color',[0 0.45 0.74]); hold on
plot(t, x.ref3(i)/1e3, 'k--'); plot(t, -Q3nofx(i)/1e3, ':', 'Color',[0.85 0.33 0.10]);
grid on; xlabel('time (s)'); ylabel('\tau_3 residual (kN m)');
legend({'residual','-J^TF (Fx and Fy)','-J^TF without Fx (control)'},'Location','southoutside');
title('Case D: Fx = Fy = 100 kN at the bail');
subplot(1,2,2); plot(x.Qq3_pred(i)/1e3, x.e_tau3(i)/1e3, '.', 'Color',[0 0.45 0.74]); hold on
plot(Q3nofx(i)/1e3, x.e_tau3(i)/1e3, '.', 'Color',[0.85 0.33 0.10]);
grid on; axis equal; xlabel('predicted Q_{q3} (kN m)'); ylabel('residual (kN m)');
legend({'with Fx: slope -1.0000000','Fx dropped: 1-R^2 = 0.925'},'Location','southoutside');
title('Regression of residual on J^TF');
exportgraphics(f, fullfile(out,'ms02p02_fxy.png'),'Resolution',200); close(f);

fprintf('Deck figures written to %s\n', out);
end
