function files = export_M2_presentation_figures(P, figDir)
%EXPORT_M2_PRESENTATION_FIGURES  One SVG (vector) file per view of a tidy copy.
%
%   P = make_M2_presentation_model(outDir, 'FxFy');
%   export_M2_presentation_figures(P, figDir)
%
%   Files: M2_<load case>_<view>.svg, load case Fy or FxFy. Nothing in the model changes.
%   PNG and PDF: convert_M2_presentation_figures.py. (print -dpng is not used: at 600 dpi
%   it draws every signal line one pixel wide, too thin to print.)

    if ~isfolder(figDir), mkdir(figDir); end
    view = {'overview','saddle_reference','saddle_PID','saddle_friction','bail_load','shovel', ...
            'crowd_reference','crowd_PID','crowd_friction'};
    sys  = [{P.dst}; struct2cell(P.names)];
    files = fullfile(figDir, strcat('M2_', P.load, '_', view, '.svg'));
    for k = 1:numel(view)
        print(['-s' sys{k}], '-dsvg', files{k});
    end
    fprintf('%d files in %s\n', numel(files), figDir);
end
