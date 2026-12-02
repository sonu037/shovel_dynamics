function flatten_mats(vdir, outcsv)
%FLATTEN_MATS  Forensic: LOAD ONLY every .mat under vdir and write one CSV row per leaf.
%   Columns: file, version, key, class, size, numel, value (scalars/strings, %.17g),
%            min, max, mean, l2, hash (MD5 of the raw bytes of numeric arrays).
%   No simulation, no model loading, no writes outside outcsv.
f = dir(fullfile(vdir, '**', '*.mat')); f = f(~[f.isdir]);
fid = fopen(outcsv, 'w');
fprintf(fid, 'file,version,key,class,size,numel,value,min,max,mean,l2,hash\n');
md = java.security.MessageDigest.getInstance('MD5');
for k = 1:numel(f)
    [~, ver] = fileparts(f(k).name);
    [~, fold] = fileparts(f(k).folder);
    try
        S = load(fullfile(f(k).folder, f(k).name));
    catch e
        fprintf(fid, '%s,%s,LOAD_ERROR,,,,"%s",,,,,\n', fold, ver, strrep(e.message, '"', ''''));
        continue
    end
    walk(S, '');
end
fclose(fid);
fprintf('flattened %d files\n', numel(f));

    function walk(v, key)
        if numel(key) > 200, return; end
        if isstruct(v)
            fn = fieldnames(v);
            if numel(v) > 1
                for j = 1:min(numel(v), 50), walk(v(j), sprintf('%s(%d)', key, j)); end
                return
            end
            for j = 1:numel(fn), walk(v.(fn{j}), [key '.' fn{j}]); end
        elseif iscell(v)
            for j = 1:min(numel(v), 50), walk(v{j}, sprintf('%s{%d}', key, j)); end
        elseif istable(v)
            walk(table2struct(v, 'ToScalar', true), key);
        elseif isnumeric(v) || islogical(v)
            d = double(v(:));
            val = ''; if isscalar(d), val = sprintf('%.17g', d); end
            h = '';
            if ~isempty(d)
                md.reset(); md.update(typecast(d, 'uint8'));
                h = sprintf('%02x', typecast(md.digest(), 'uint8'));
            end
            if isempty(d), mn = NaN; mx = NaN; me = NaN; l2 = NaN; else, mn = min(d); mx = max(d); me = mean(d); l2 = norm(d(isfinite(d))); end
            fprintf(fid, '%s,%s,%s,%s,%s,%d,%s,%.17g,%.17g,%.17g,%.17g,%s\n', fold, ver, key, class(v), ...
                strrep(mat2str(size(v)), ' ', 'x'), numel(d), val, mn, mx, me, l2, h);
        elseif ischar(v) || isstring(v)
            s = char(join(string(v), ' | ')); s = strrep(strrep(s, '"', ''''), newline, ' ');
            if numel(s) > 300, s = [s(1:300) '...']; end
            fprintf(fid, '%s,%s,%s,%s,,,"%s",,,,,\n', fold, ver, key, class(v), s);
        else
            fprintf(fid, '%s,%s,%s,%s,,,,,,,,\n', fold, ver, key, class(v));
        end
    end
end
