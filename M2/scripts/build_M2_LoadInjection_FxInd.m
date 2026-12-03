function build_M2_LoadInjection_FxInd(varargin)
%BUILD_M2_LOADINJECTION_FXIND  Copy of the Fxy model whose Fx has its own frequency and phase.
%
%   Creates   M2/model/M2_LoadInjection_FxInd.slx
%   from      M2/model/M2_LoadInjection_Fxy.slx   (never modified)
%
%   WHY (MS02P02 rev3, 2026-12-03): in M2_LoadInjection_Fxy.slx the horizontal
%   sine "Sine Wave Fx" uses omega_F and phase 0, the same as the vertical sine
%   (Sine Wave2). Every horizontal-force run so far (P02 rev2, P03 rev2, P04 rev2)
%   therefore had Fx and Fy with the same time shape. A real digging load has
%   different horizontal and vertical shapes.
%
%   CHANGES relative to M2_LoadInjection_Fxy.slx (nothing else):
%     1. Sine Wave Fx: Frequency omega_F -> omega_Fx, Phase 0 -> phi_Fx.
%     2. Model workspace: new variables omega_Fx = 2*pi/9 (the omega_F default)
%        and phi_Fx = 0.
%   With omega_Fx = omega_F and phi_Fx = 0 the copy must reproduce
%   M2_LoadInjection_Fxy exactly. recover_load sets the two variables through
%   its 'FxFrequency' and 'FxPhase' options.
%
%   USAGE:  build_M2_LoadInjection_FxInd            ('Overwrite', true to rebuild)
%   OUTPUT: the .slx above plus M2_LoadInjection_FxInd_BUILD.txt.

    p = inputParser; addParameter(p, 'Overwrite', false, @islogical); parse(p, varargin{:});
    root    = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    srcName = 'M2_LoadInjection_Fxy';  dstName = 'M2_LoadInjection_FxInd';
    srcFile = fullfile(root,'M2','model',[srcName '.slx']);
    dstFile = fullfile(root,'M2','model',[dstName '.slx']);
    expectedSrcMD5 = '0f2f8a8b9ac527bfa58c28401acdb829';   % Fxy receipt, 2026-12-02
    if isfile(dstFile) && ~p.Results.Overwrite
        error('buildFxInd:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', dstFile);
    end
    srcMD5 = local_md5(srcFile);
    fprintf('Source: %s (MD5 %s)\n', srcFile, srcMD5);
    assert(strcmp(srcMD5, expectedSrcMD5), 'buildFxInd:srcMD5', ...
        'Source MD5 %s differs from the Fxy receipt (%s).', srcMD5, expectedSrcMD5);
    if bdIsLoaded(dstName), close_system(dstName, 0); end
    if bdIsLoaded(srcName), close_system(srcName, 0); end
    if isfile(dstFile), delete(dstFile); end
    load_system(srcFile);
    save_system(srcName, dstFile);
    m = dstName;

    % ---- check the block is the one this builder was written for
    sx = [m '/Sine Wave Fx'];
    sy = getfullname(Simulink.ID.getHandle([m ':65']));
    assert(strcmp(get_param(sx,'BlockType'),'Sin') && strcmp(get_param(sx,'Amplitude'),'F0_x') && ...
           strcmp(get_param(sx,'Frequency'),'omega_F') && strcmp(strtrim(get_param(sx,'Phase')),'0') && ...
           strcmp(get_param(sx,'Bias'),'0'), 'Sine Wave Fx differs from the expected source');
    assert(strcmp(get_param(sy,'Amplitude'),'F0_y') && strcmp(get_param(sy,'Frequency'),'omega_F'), ...
           'SID 65 is not the F0_y sine at omega_F');

    % ---- model workspace: add omega_Fx, phi_Fx
    mw = get_param(m,'ModelWorkspace');
    fprintf('Model workspace DataSource: %s\n', mw.DataSource);
    assert(strcmp(mw.DataSource,'Model File'), 'buildFxInd:dataSource', ...
        'Model workspace DataSource is %s; this builder expects Model File.', mw.DataSource);
    assert(~mw.hasVariable('omega_Fx') && ~mw.hasVariable('phi_Fx'), 'omega_Fx/phi_Fx already exist');
    mw.assignin('omega_Fx', 2*pi/9);
    mw.assignin('phi_Fx',   0);

    % ---- 1. Fx sine: own frequency and phase
    set_param(sx, 'Frequency','omega_Fx', 'Phase','phi_Fx');

    set_param(m, 'Description', sprintf(['MS02P02 rev3 copy built by build_M2_LoadInjection_FxInd.m from ' ...
        'M2_LoadInjection_Fxy.slx (MD5 %s) on %s. Change: Sine Wave Fx uses omega_Fx and phi_Fx ' ...
        '(model workspace, defaults 2*pi/9 and 0) instead of omega_F and 0. ' ...
        'Do not edit by hand; rebuild with the builder.'], srcMD5, datestr(now,'yyyy-mm-dd HH:MM')));
    save_system(m); close_system(m, 0);

    % ---- re-open and confirm the change was saved
    load_system(dstFile);
    mw = get_param(m,'ModelWorkspace');
    assert(strcmp(get_param(sx,'Frequency'),'omega_Fx') && strcmp(get_param(sx,'Phase'),'phi_Fx'), 'Fx sine change not saved');
    assert(mw.getVariable('omega_Fx') == 2*pi/9 && mw.getVariable('phi_Fx') == 0, 'workspace variables not saved');
    close_system(m, 0);

    dstMD5 = local_md5(dstFile);
    rcpt = fullfile(root,'M2','model',[dstName '_BUILD.txt']);
    fid = fopen(rcpt,'w');
    fprintf(fid, 'MS02P02 rev3 model build receipt\n');
    fprintf(fid, 'Built:         %s\n', datestr(now,'yyyy-mm-dd HH:MM:SS'));
    fprintf(fid, 'MATLAB:        %s\n', version);
    fprintf(fid, 'Builder:       M2/scripts/build_M2_LoadInjection_FxInd.m\n');
    fprintf(fid, 'Source:        M2/model/%s.slx  MD5 %s\n', srcName, srcMD5);
    fprintf(fid, 'Output:        M2/model/%s.slx  MD5 %s\n', dstName, dstMD5);
    fprintf(fid, 'Changes:       Sine Wave Fx Frequency omega_F -> omega_Fx, Phase 0 -> phi_Fx;\n');
    fprintf(fid, '               model workspace omega_Fx = 2*pi/9, phi_Fx = 0. Nothing else.\n');
    fclose(fid);
    fprintf('\nBuilt %s\n  MD5 %s\n  receipt %s\n', dstFile, dstMD5, rcpt);
end

function h = local_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
