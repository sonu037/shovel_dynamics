function C = compare_to_reference(newFile, refFile, tol, outCsv)
%COMPARE_TO_REFERENCE  Leaf-by-leaf comparison of a re-run archive with its Git reference. NOT YET EXECUTED.
%   Verdict: IDENTICAL (all numeric leaves bit-equal), WITHIN_TOL (max relative difference <= tol),
%   DIFFERENT. Provenance-like leaves (dates, stamps, commit, dirty, host, paths) are excluded and
%   listed. The EARLIEST DIVERGING STAGE is the first stage, in computational-chain order, that
%   holds a differing leaf:
%     1 parameters -> 2 options/settings -> 3 input trajectory/measured motion -> 4 simulator outputs
%     -> 5 model outputs -> 6 residuals/estimates -> 7 force mapping/reference -> 8 metrics -> 9 other
if nargin < 3 || isempty(tol), tol = 0; end
A = flat(load(refFile)); B = flat(load(newFile));
EXCL = '(date|stamp|timestamp|commit|dirty|host|script|\.file$|matlab|prov\.|alignNote|model_md5|data_file|md5)';
STAGES = { ...
  'parameters',        '\.(P|PA|PB|params|truth|mismatch|T|Pm)\.'; ...
  'options',           '\.(opt|meta|tol|case)\b|\.opt\.'; ...
  'input_motion',      '\.sig\.(q3|d4|q3d|d4d|q3dd|d4dd|t)$|\.t$|q_3|d_4|S30\.'; ...
  'simulator_output',  'tau3_meas|f4_meas|tau_3|f_4|tau3_cmd|f4_cmd|outF|signals'; ...
  'model_output',      'tau3_model|f4_model'; ...
  'residual_estimate', 'e_tau3|e_f4|tau_hat|z_|est|theta'; ...
  'force_mapping',     'Q[qd]\d?_pred|ref3|ref4|\.s$|\.r$|Fx|Fy'; ...
  'metrics',           'slope|R2|r2|nrmse|NRMSE|rmse|mae|bias|rms|err|cond|kappa|pass|max'};
ka = A.keys; kb = B.keys;
allk = union(ka, kb);
rows = {}; nd = 0; maxrel = 0; firstStage = inf; excluded = {};
for i = 1:numel(allk)
    k = allk{i};
    if ~isempty(regexp(k, EXCL, 'once')), excluded{end+1} = k; continue; end %#ok<AGROW>
    if ~isKey(A, k) || ~isKey(B, k)
        d = struct('status', ternary(isKey(A, k), 'MISSING_IN_NEW', 'EXTRA_IN_NEW'), 'rel', NaN);
    else
        a = A(k); b = B(k);
        if ischar(a) || ischar(b)
            if isequal(a, b), continue; end
            d = struct('status', 'STRING_DIFF', 'rel', NaN);
        elseif ~isequal(size(a), size(b))
            d = struct('status', 'SIZE_DIFF', 'rel', NaN);
        elseif isequaln(a, b)
            continue
        else
            r = max(abs(a(:) - b(:))) / max(max(abs(a(:))), realmin);
            maxrel = max(maxrel, r);
            if r <= tol, continue; end
            d = struct('status', 'VALUE_DIFF', 'rel', r);
        end
    end
    nd = nd + 1;
    s = 9;
    for j = 1:size(STAGES, 1)
        if ~isempty(regexp(k, STAGES{j, 2}, 'once')), s = j; break; end
    end
    firstStage = min(firstStage, s);
    rows(end+1, :) = {k, d.status, d.rel, s}; %#ok<AGROW>
end
if nd == 0
    C.verdict = ternary(maxrel == 0, 'IDENTICAL', 'WITHIN_TOL');
else
    C.verdict = 'DIFFERENT';
end
C.n_leaves_ref = A.Count; C.n_leaves_new = B.Count; C.n_differences = nd; C.max_rel_diff = maxrel;
C.earliest_stage = ternary(isinf(firstStage), 'none', sprintf('%d %s', firstStage, stage_name(STAGES, firstStage)));
C.excluded_provenance_keys = excluded;
if nargin >= 4 && ~isempty(rows)
    T = cell2table(rows, 'VariableNames', {'key', 'status', 'rel_diff', 'stage'});
    writetable(sortrows(T, 'stage'), outCsv);
end
end

function m = flat(S)
m = containers.Map('KeyType', 'char', 'ValueType', 'any');
walk(S, '');
    function walk(v, key)
        if isstruct(v)
            if numel(v) > 1, for j = 1:numel(v), walk(v(j), sprintf('%s(%d)', key, j)); end, return; end
            f = fieldnames(v); for j = 1:numel(f), walk(v.(f{j}), [key '.' f{j}]); end
        elseif iscell(v)
            for j = 1:numel(v), walk(v{j}, sprintf('%s{%d}', key, j)); end
        elseif istable(v)
            walk(table2struct(v, 'ToScalar', true), key);
        elseif isnumeric(v) || islogical(v)
            m(key) = double(v);
        elseif ischar(v) || isstring(v)
            m(key) = char(join(string(v), ' | '));
        else
            m(key) = class(v);
        end
    end
end

function n = stage_name(S, i)
if i <= size(S, 1), n = S{i, 1}; else, n = 'other'; end
end

function y = ternary(c, a, b)
if c, y = a; else, y = b; end
end
