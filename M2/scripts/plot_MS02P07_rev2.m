function plot_MS02P07_rev2()
%PLOT_MS02P07_REV2  Figures for MS02P07 rev2, from the saved frozen-run results.
%   Loads only M2/experiments/07_model_perturbation/rev2/MS02P07_rev2_results.mat;
%   runs no simulation, no identification and no load recovery. Writes PNG (300 dpi)
%   and PDF beside the .mat, and a log of the plotted values and of the per-file load
%   errors (MS02P07_rev2_figures_log.txt).
%
%   MS02P07_rev2_F1_Izz_vs_dc     identified I_zz against the error in c
%   MS02P07_rev2_F2_bias_vs_dc    pooled load bias against the error in c
%   MS02P07_rev2_F3_error_vs_Ln   pooled load bias and RMS against L_n, dc = +0.10 m
%
%   Markers are the computed cases; the lines between them only guide the eye.
%   L_n is a design choice, not a noise ratio; no L_n is called best (SPEC.md).

repo = fileparts(fileparts(fileparts(mfilename('fullpath'))));
out  = fullfile(repo,'M2','experiments','07_model_perturbation','rev2');
D = load(fullfile(out,'MS02P07_rev2_results.mat')); RES = D.RES; C = RES.cases;
logf = fopen(fullfile(out,'MS02P07_rev2_figures_log.txt'),'w'); cl = onCleanup(@() fclose(logf));
say = @(varargin) local_say(logf, varargin{:});
say('plot_MS02P07_rev2: data from frozen run at commit %s, MATLAB %s, mode %s\n', RES.commit, RES.matlab, RES.mode);

set(groot,'defaultAxesFontSize',9,'defaultLineLineWidth',1.2,'defaultAxesBox','on');
ch  = {'S',NaN,'S (saddle)',[0.00 0.35 0.65],'o'; 'C',NaN,'C (crowd)',[0.85 0.37 0.01],'s'
       'J',1,'J, L_n = 1 m',[0.13 0.55 0.13],'^'; 'J',3,'J, L_n = 3 m',[0.55 0.25 0.60],'d'
       'J',10,'J, L_n = 10 m',[0.35 0.35 0.35],'v'};
DC  = sort(unique([C.dc])); sets = {'CAL_W','CAL_N','CAL_W+CAL_N'}; both = 'CAL_W+CAL_N';

%% F1 identified I_zz
f = local_fig(17,9.5); ax = gobjects(1,3);
for a = 1:3
    ax(a) = subplot(1,3,a); hold on; h = [];
    for b = [1 3 4 5]   % C does not identify I_zz (it stays nominal), so it is not drawn
        y = arrayfun(@(d) local_case(C,d,sets{a},ch{b,1},ch{b,2}).theta(2), DC);
        h(end+1) = plot(DC, y/1e3, ['-' ch{b,5}], 'Color',ch{b,4}, 'MarkerSize',4); %#ok<AGROW>
        say('F1 %-11s %-14s I_zz at dc %s m: %s kg m^2\n', sets{a}, ch{b,3}, mat2str(DC), sprintf('%.1f ', y));
    end
    yline(RES.params.Izz/1e3, 'k--', 'true', 'FontSize',7, 'HandleVisibility','off');
    yline(0, 'k:', 'HandleVisibility','off'); grid on;
    xlim([-0.11 0.11]); xlabel('Error in c, \Deltac [m]'); title(sprintf('(%c) %s', 'a'+a-1, strrep(sets{a},'_','\_')), 'FontSize',8);
end
linkaxes(ax,'y'); ylabel(ax(1), 'Identified I_{zz} [10^3 kg m^2]');
legend(ax(2), h, ch([1 3 4 5],3), 'Location','southoutside','NumColumns',2,'FontSize',7);
local_match(ax); local_save(f, out, 'MS02P07_rev2_F1_Izz_vs_dc');

%% F2 pooled load bias
f = local_fig(17,9.5); ax = gobjects(1,2); q = {'Fy_bias','F_y bias [kN]'; 'Fx_bias','F_x bias [kN]'};
for a = 1:2
    ax(a) = subplot(1,2,a); hold on; h = [];
    for b = 1:5
        y = arrayfun(@(d) local_case(C,d,both,ch{b,1},ch{b,2}).pooled.(q{a,1}), DC);
        h(end+1) = plot(DC, y, ['-' ch{b,5}], 'Color',ch{b,4}, 'MarkerSize',4); %#ok<AGROW>
        say('F2 %s %-14s at dc %s m: %s kN\n', q{a,1}, ch{b,3}, mat2str(DC), sprintf('%+.4f ', y));
    end
    yline(0,'k:','HandleVisibility','off'); grid on; xlim([-0.11 0.11]);
    xlabel('Error in c, \Deltac [m]'); ylabel(q{a,2}); title(sprintf('(%c) calibrated on CAL\\_W+CAL\\_N', 'a'+a-1), 'FontSize',8);
    legend(h, ch(:,3), 'Location','southoutside','NumColumns',2,'FontSize',7);
end
linkaxes(ax,'y'); local_save(f, out, 'MS02P07_rev2_F2_bias_vs_dc');

%% F3 pooled load error against L_n
f = local_fig(17,9.5); ax = gobjects(1,2); LN = [1 3 10]; dc = 0.10; p = {'Fy','F_y'; 'Fx','F_x'};
PS = local_case(C,dc,both,'S',NaN).pooled; PC = local_case(C,dc,both,'C',NaN).pooled;
for a = 1:2
    ax(a) = subplot(1,2,a); hold on;
    bi = arrayfun(@(L) local_case(C,dc,both,'J',L).pooled.([p{a,1} '_bias']), LN);
    rm = arrayfun(@(L) local_case(C,dc,both,'J',L).pooled.([p{a,1} '_rms']), LN);
    h = [plot(LN, bi, '-o', 'Color',[0.00 0.35 0.65], 'MarkerSize',4), plot(LN, rm, '-s', 'Color',[0.85 0.37 0.01], 'MarkerSize',4)];
    yline(PS.([p{a,1} '_bias']), '--', 'S bias', 'Color',[0.00 0.35 0.65], 'FontSize',7, 'LabelVerticalAlignment','bottom', 'HandleVisibility','off');
    yline(PC.([p{a,1} '_bias']), '-.', 'C bias', 'Color',[0.00 0.35 0.65], 'FontSize',7, 'HandleVisibility','off');
    yline(0,'k:','HandleVisibility','off'); grid on;
    set(gca,'XScale','log','XTick',LN,'XMinorGrid','off','XMinorTick','off'); xlim([0.8 12.5]);
    xlabel('Crowd row weight L_n [m] (design choice)'); ylabel([p{a,2} ' error [kN]']);
    title(sprintf('(%c) J on CAL\\_W+CAL\\_N, \\Deltac = +0.10 m', 'a'+a-1), 'FontSize',8);
    legend(h, {'J bias','J RMS'}, 'Location','southoutside','Orientation','horizontal','FontSize',7);
    say('F3 %s dc %+.2f m, L_n %s m: bias %s| RMS %s kN | S bias %+.4f | C bias %+.4f\n', p{a,1}, dc, mat2str(LN), ...
        sprintf('%+.4f ',bi), sprintf('%.4f ',rm), PS.([p{a,1} '_bias']), PC.([p{a,1} '_bias']));
end
linkaxes(ax,'y'); local_save(f, out, 'MS02P07_rev2_F3_error_vs_Ln');

%% Per-file load errors (not plotted): [Fy bias, Fy RMS, Fx bias, Fx RMS] in kN
for b = [1 2 5]
    K = local_case(C,dc,both,ch{b,1},ch{b,2});
    for k = 1:numel(RES.validation)
        say('per file, dc %+.2f m, %s, %-14s %s: Fy %+.4f / %.4f | Fx %+.4f / %.4f kN\n', dc, both, ch{b,3}, RES.validation{k}, K.perFile(k,:));
    end
end
say('DONE\n');
end

%% ---------------------------------------------------------------------
function K = local_case(C, dc, set, choice, Ln)
i = abs([C.dc]-dc) < 1e-9 & strcmp({C.set},set) & strcmp({C.choice},choice);
if ~isnan(Ln), i = i & [C.Ln] == Ln; end
assert(nnz(i) == 1, 'plot_MS02P07_rev2:case', 'Expected one case, found %d.', nnz(i)); K = C(i);
end
function f = local_fig(w, h)
f = figure('Visible','off','Units','centimeters','Position',[2 2 w h],'Color','w');
end
function local_match(ax)
% The legend shrinks one panel; give all panels the same height.
drawnow; p = ax(2).Position;
for k = 1:numel(ax), q = ax(k).Position; ax(k).Position = [q(1) p(2) q(3) p(4)]; end
end
function local_save(f, out, name)
exportgraphics(f, fullfile(out,[name '.png']), 'Resolution', 300);
exportgraphics(f, fullfile(out,[name '.pdf']), 'ContentType','vector');
close(f);
end
function local_say(fid, varargin), fprintf(varargin{:}); fprintf(fid, varargin{:}); end
