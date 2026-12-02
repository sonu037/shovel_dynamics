function build_M2_LoadInjection_ExactDamping(varargin)
%BUILD_M2_LOADINJECTION_EXACTDAMPING  Copy of the M2 model with the exact saddle damping.
%
%   Creates   M2/model/M2_LoadInjection_ExactDamping.slx
%   from      M2/model/M2_LoadInjection.slx   (never modified)
%
%   WHY (MS02P01 rev2, 2026-12-02): the revolute (saddle) joint damping is
%   typed as 66.322512 N m/(deg/s). The value meant is fv3 = 3800 N m s/rad
%   = 3800*pi/180 = 66.32251157578452 N m/(deg/s). The difference, 4.24e-7
%   N m/(deg/s), is the whole MS02P01 q3 "floor" (4.24e-7 x 4.712 deg/s =
%   2.0e-6 N m). This copy holds the exact value so the floor can be measured
%   without it. The original model stays as it is, so every archive made
%   with it stays reproducible.
%
%   CHANGE relative to M2_LoadInjection.slx (nothing else):
%     Revolute joint DampingCoefficient '66.322512' -> '3800*pi/180'
%     (units unchanged, N*m/(deg/s)). Model description records provenance.
%
%   USAGE:  build_M2_LoadInjection_ExactDamping
%           build_M2_LoadInjection_ExactDamping('Overwrite', true)
%   OUTPUT: the .slx above plus M2_LoadInjection_ExactDamping_BUILD.txt.

    p = inputParser;
    addParameter(p, 'Overwrite', false, @islogical);
    parse(p, varargin{:});

    root    = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    srcName = 'M2_LoadInjection';
    dstName = 'M2_LoadInjection_ExactDamping';
    srcFile = fullfile(root, 'M2', 'model', [srcName '.slx']);
    dstFile = fullfile(root, 'M2', 'model', [dstName '.slx']);
    if ~isfile(srcFile), error('buildED:noSource', 'Source model not found: %s', srcFile); end
    if isfile(dstFile) && ~p.Results.Overwrite
        error('buildED:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', dstFile);
    end

    srcMD5 = local_md5(srcFile);
    fprintf('Source: %s (MD5 %s)\n', srcFile, srcMD5);
    if bdIsLoaded(dstName), close_system(dstName, 0); end
    if bdIsLoaded(srcName), close_system(srcName, 0); end
    if isfile(dstFile), delete(dstFile); end
    load_system(srcFile);
    save_system(srcName, dstFile);          % the model in memory is now dstName
    mdl = dstName;

    % ---- the one revolute joint
    rj = find_system(mdl, 'LookUnderMasks', 'all', 'FollowLinks', 'on', ...
                     'Regexp', 'on', 'ReferenceBlock', 'Revolute Joint$');
    if numel(rj) ~= 1
        error('buildED:revolute', 'Expected exactly one Revolute Joint, found %d.', numel(rj));
    end
    rj = rj{1};
    oldVal  = strtrim(get_param(rj, 'DampingCoefficient'));
    oldUnit = strtrim(get_param(rj, 'DampingCoefficientUnits'));
    fprintf('Revolute joint: %s\n  DampingCoefficient = %s %s\n', rj, oldVal, oldUnit);
    if ~strcmp(oldVal, '66.322512') || ~strcmp(oldUnit, 'N*m/(deg/s)')
        error('buildED:value', ['Revolute damping is "%s %s", expected "66.322512 N*m/(deg/s)". ' ...
              'The source differs from the one this builder was written for.'], oldVal, oldUnit);
    end
    set_param(rj, 'DampingCoefficient', '3800*pi/180');
    if ~strcmp(get_param(rj, 'DampingCoefficient'), '3800*pi/180')
        error('buildED:write', 'DampingCoefficient write did not take.');
    end

    set_param(mdl, 'Description', sprintf(['MS02P01 rev2 copy built by ' ...
        'build_M2_LoadInjection_ExactDamping.m from M2_LoadInjection.slx (MD5 %s) on %s. ' ...
        'Only change: revolute DampingCoefficient 66.322512 -> 3800*pi/180 N*m/(deg/s). ' ...
        'Do not edit by hand; rebuild with the builder.'], srcMD5, datestr(now, 'yyyy-mm-dd HH:MM')));
    save_system(mdl);
    close_system(mdl, 0);

    dstMD5 = local_md5(dstFile);
    rcpt = fullfile(root, 'M2', 'model', [dstName '_BUILD.txt']);
    fid = fopen(rcpt, 'w');
    fprintf(fid, 'MS02P01 rev2 model build receipt\n');
    fprintf(fid, 'Built:         %s\n', datestr(now, 'yyyy-mm-dd HH:MM:SS'));
    fprintf(fid, 'MATLAB:        %s\n', version);
    fprintf(fid, 'Builder:       M2/scripts/build_M2_LoadInjection_ExactDamping.m\n');
    fprintf(fid, 'Source:        M2/model/%s.slx  MD5 %s\n', srcName, srcMD5);
    fprintf(fid, 'Output:        M2/model/%s.slx  MD5 %s\n', dstName, dstMD5);
    fprintf(fid, 'Block:         %s\n', strrep(rj, newline, ' '));
    fprintf(fid, 'Change:        DampingCoefficient 66.322512 -> 3800*pi/180 [N*m/(deg/s)]. Nothing else.\n');
    fclose(fid);
    fprintf('\nBuilt %s\n  MD5 %s\n  receipt %s\n', dstFile, dstMD5, rcpt);
end

function h = local_md5(f)
    fid = fopen(f, 'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5');
    md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end
