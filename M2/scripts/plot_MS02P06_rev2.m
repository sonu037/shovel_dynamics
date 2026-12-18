function plot_MS02P06_rev2()
%PLOT_MS02P06_REV2  Figures for MS02P06 rev2, from the saved frozen-run results.
%   Loads only M2/experiments/06_identifiability/rev2/MS02P06_rev2_results.mat;
%   runs no simulation and recomputes no angle or condition number. Writes PNG
%   (300 dpi) and PDF beside the .mat, and a log of the plotted key values
%   (MS02P06_rev2_figures_log.txt).
%
%   MS02P06_rev2_F1_angle_vs_Ln   angle of each load column to the other columns
%   MS02P06_rev2_F2_kappa_vs_Ln   condition number, unit-norm columns
%
%   Both show the crowd-channel EXTENSION (not part of the frozen Module 06
%   method). L_n is a design choice; a minimum of kappa describes the curve and
%   is not an optimum (SPEC.md).

repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
out  = fullfile(repo,'M2','experiments','06_identifiability','rev2');
D = load(fullfile(out,'MS02P06_rev2_results.mat')); RES = D.RES;
logf = fopen(fullfile(out,'MS02P06_rev2_figures_log.txt'),'w'); cl = onCleanup(@() fclose(logf));
say = @(varargin) local_say(logf, varargin{:});
say('plot_MS02P06_rev2: data from frozen run at commit %s, MATLAB %s, mode %s\n', RES.commit, RES.matlab, RES.mode);

set(groot,'defaultAxesFontSize',9,'defaultLineLineWidth',1.2,'defaultAxesBox','on');
C   = struct('V',[0.00 0.35 0.65], 'H',[0.85 0.37 0.01], 'VH',[0.13 0.55 0.13]);
tag = {'WIDE','NARROW'}; cs = {'V','H','VH'};
ns  = numel(RES.Ln_sweep); isw = 1:ns; imk = ns + (1:numel(RES.Ln_marked));

%% F1 angle
f = local_fig(); ax = gobjects(1,2);
for k = 1:2
    S = RES.(tag{k}); ax(k) = subplot(1,2,k); hold on; h = []; lab = {};
    for c = 1:3
        E = S.extension.(cs{c}); ld = S.saddle.(cs{c}).load; st = {'-','--'}; mk = {'o','s'};
        for j = 1:size(E.angle_deg,2)
            h(end+1) = plot(E.Ln(isw), E.angle_deg(isw,j), st{j}, 'Color', C.(cs{c})); %#ok<AGROW>
            plot(E.Ln(imk), E.angle_deg(imk,j), mk{j}, 'Color', C.(cs{c}), 'MarkerFaceColor', C.(cs{c}), 'MarkerSize', 4);
            lab{end+1} = sprintf('%s: F_%s', cs{c}, ld{j}(2)); %#ok<AGROW>
            say('F1 %-6s %-2s %s: saddle only %.4e deg | at L_n %s m: %s deg | sweep range %.4e to %.4e deg\n', tag{k}, cs{c}, ld{j}, ...
                S.saddle.(cs{c}).angle_deg(j), mat2str(RES.Ln_marked), mat2str(E.angle_deg(imk,j).',6), min(E.angle_deg(isw,j)), max(E.angle_deg(isw,j)));
        end
    end
    local_axes(RES, S, k, tag{k});
    ylabel('Angle to the other columns [deg]');
    legend(h, lab, 'Location','southoutside','NumColumns',2,'FontSize',7);
end
linkaxes(ax,'y');
local_save(f, out, 'MS02P06_rev2_F1_angle_vs_Ln');

%% F2 kappa
f = local_fig(); ax = gobjects(1,2);
for k = 1:2
    S = RES.(tag{k}); ax(k) = subplot(1,2,k); hold on; h = [];
    for c = 1:3
        E = S.extension.(cs{c});
        h(end+1) = plot(E.Ln(isw), E.kappa_unit(isw), '-', 'Color', C.(cs{c})); %#ok<AGROW>
        plot(E.Ln(imk), E.kappa_unit(imk), 'o', 'Color', C.(cs{c}), 'MarkerFaceColor', C.(cs{c}), 'MarkerSize', 4);
        say('F2 %-6s %-2s: saddle only %.4e | at L_n %s m: %s | minimum %.4e at %.4f m\n', tag{k}, cs{c}, ...
            S.saddle.(cs{c}).kappa_unit, mat2str(RES.Ln_marked), mat2str(E.kappa_unit(imk).',5), E.kappa_min, E.Ln_min_kappa);
    end
    local_axes(RES, S, k, tag{k});
    ylabel('\kappa, unit-norm columns [-]');
    legend(h, cs, 'Location','southoutside','Orientation','horizontal','FontSize',7);
end
linkaxes(ax,'y');
local_save(f, out, 'MS02P06_rev2_F2_kappa_vs_Ln');
say('DONE\n');
end

%% ---------------------------------------------------------------------
function local_axes(RES, S, k, name)
set(gca,'XScale','log','YScale','log'); grid on; set(gca,'XMinorGrid','off','YMinorGrid','off');
xlim([min(RES.Ln_sweep) max(RES.Ln_sweep)]);
for L = RES.Ln_marked
    xline(L, 'k:', sprintf('%g m', L), 'FontSize',7, 'LabelOrientation','horizontal', ...
          'LabelVerticalAlignment','bottom', 'HandleVisibility','off');
end
xlabel('Crowd row weight L_n [m] (design choice)');
title(sprintf('(%c) %s: A_{d4} = %g m, B_{d4} = %g m', 'a'+k-1, name, S.A_d4, S.B_d4), 'FontSize',8);
end
function f = local_fig()
f = figure('Visible','off','Units','centimeters','Position',[2 2 17 9.5],'Color','w');
end
function local_save(f, out, name)
exportgraphics(f, fullfile(out,[name '.png']), 'Resolution', 300);
exportgraphics(f, fullfile(out,[name '.pdf']), 'ContentType','vector');
close(f);
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
