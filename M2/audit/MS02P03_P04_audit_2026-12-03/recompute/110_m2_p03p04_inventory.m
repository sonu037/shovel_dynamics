% 110  READ-ONLY inventory of MS02P03 and MS02P04 archives (no simulation, nothing saved)
root = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013\M2\experiments';
fl = [dir(fullfile(root,'03_amplitude_sweep','*.mat')); dir(fullfile(root,'04_frequency_sweep','*.mat'))];
for k = 1:numel(fl)
    fn = fullfile(fl(k).folder, fl(k).name);
    fprintf('\n#### %s  (%d bytes, modified %s)\n', fl(k).name, fl(k).bytes, fl(k).date);
    w = whos('-file', fn);
    for j = 1:numel(w), fprintf('  var %s  %s  %s\n', w(j).name, w(j).class, mat2str(w(j).size)); end
    S = load(fn);
    v = fieldnames(S);
    for j = 1:numel(v)
        x = S.(v{j});
        if isstruct(x) && isscalar(x)
            fprintf('  %s fields: %s\n', v{j}, strjoin(fieldnames(x)', ', '));
            if isfield(x,'prov'), disp(x.prov); end
            if isfield(x,'opt'), o = x.opt; fprintf('  opt: Amp %g  Freq %.6f  Fx0 %g  Station %g  Trim %g  Stop %g  Rel %g  Abs %g  Model %s', ...
                    o.Amplitude, o.Frequency, o.Fx0, o.Station, o.TrimStart, o.StopTime, o.RelTol, o.AbsTol, o.Model);
                if isfield(o,'CrowdAmplitude'), fprintf('  A_d4 %g  B_d4 %g', o.CrowdAmplitude, o.CrowdBias); end
                fprintf('\n'); end
            if isfield(x,'forceSrc'), fprintf('  forceSrc: %s\n  align: %s\n', x.forceSrc, x.alignNote); end
            if isfield(x,'q3') && isfield(x.q3,'slope')
                fprintf('  q3: slope %.9f int %.4e 1-R2 %.6e maxErr %.6e relMax %.6e NRMSE %.4e%%\n', x.q3.slope, x.q3.intercept, x.q3.oneMinusR2, x.q3.maxAbsErr, x.q3.relMaxErr, x.q3.NRMSE_pct);
                fprintf('  d4: slope %.9f int %.4e 1-R2 %.6e maxErr %.6e relMax %.6e\n', x.d4.slope, x.d4.intercept, x.d4.oneMinusR2, x.d4.maxAbsErr, x.d4.relMaxErr);
                fprintf('  max|Fy| %.6f  max|Fx| %.3g  N %d trimmed %d\n', max(abs(x.sig.Fy)), max(abs(x.sig.Fx)), x.nSamples, x.nTrimmed);
                fprintf('  q3 range [%.4f %.4f] deg  d4 range [%.6f %.6f] m\n', rad2deg(min(x.sig.q3)), rad2deg(max(x.sig.q3)), min(x.sig.d4), max(x.sig.d4));
            end
            % generic: print scalar / short fields of non-R structs
            if ~isfield(x,'prov')
                f2 = fieldnames(x);
                for i = 1:numel(f2)
                    y = x.(f2{i});
                    if ischar(y) || isstring(y), fprintf('    .%s = %s\n', f2{i}, char(y));
                    elseif isnumeric(y) && numel(y) <= 12, fprintf('    .%s = %s\n', f2{i}, mat2str(y, 7));
                    elseif isstruct(y), fprintf('    .%s struct(%s) fields: %s\n', f2{i}, mat2str(size(y)), strjoin(fieldnames(y)', ', '));
                    elseif iscell(y), fprintf('    .%s cell %s\n', f2{i}, mat2str(size(y)));
                    else, fprintf('    .%s %s %s\n', f2{i}, class(y), mat2str(size(y))); end
                end
            end
        elseif isstruct(x)
            fprintf('  %s struct array %s fields: %s\n', v{j}, mat2str(size(x)), strjoin(fieldnames(x)', ', '));
        elseif istable(x)
            fprintf('  %s table:\n', v{j}); disp(x);
        else
            fprintf('  %s: %s %s\n', v{j}, class(x), mat2str(size(x)));
            if isnumeric(x) && numel(x) <= 60, disp(x); end
            if iscell(x) && numel(x) <= 60, disp(x); end
        end
    end
end
fprintf('\nDONE 110\n');
