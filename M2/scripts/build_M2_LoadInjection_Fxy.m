function build_M2_LoadInjection_Fxy(varargin)
%BUILD_M2_LOADINJECTION_FXY  Copy of the M2 model that applies a horizontal force too.
%
%   Creates   M2/model/M2_LoadInjection_Fxy.slx
%   from      M2/model/M2_LoadInjection.slx   (never modified)
%
%   WHY (MS02P02 rev2, 2026-12-02): in M2_LoadInjection.slx the variable F0_x
%   exists in the model workspace but no block uses it. The External Force and
%   Torque block (SID 62) has only its Y force input enabled, driven by
%   Sine Wave2 (F0_y sin(omega_F t)), and outF logs only that signal. The
%   horizontal force terms of J'F have therefore never been exercised.
%
%   CHANGES relative to M2_LoadInjection.slx (nothing else):
%     1. Revolute joint damping 66.322512 -> 3800*pi/180 N*m/(deg/s)
%        (same change as M2_LoadInjection_ExactDamping, MS02P01 rev2).
%     2. New Sine Wave "Sine Wave Fx": Amplitude F0_x, Frequency omega_F,
%        Bias 0, Phase 0, SampleTime 0 (identical to Sine Wave2 except F0_x).
%     3. External Force and Torque (SID 62): EnableForceY off, EnableForce on
%        (one vector input [fx fy fz], resolved in the World frame as before).
%        Its input is Mux [Sine Wave Fx; Sine Wave2; 0] through the existing
%        Simulink-PS Converter2 (unit N, no filtering).
%     4. outF logs Mux [Sine Wave Fx; Sine Wave2] (two columns [Fx Fy], the
%        layout recover_load already reads).
%   With F0_x = 0 the copy must reproduce M2_LoadInjection_ExactDamping.
%
%   USAGE:  build_M2_LoadInjection_Fxy            ('Overwrite', true to rebuild)
%   OUTPUT: the .slx above plus M2_LoadInjection_Fxy_BUILD.txt.

    p = inputParser; addParameter(p, 'Overwrite', false, @islogical); parse(p, varargin{:});
    root    = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    srcName = 'M2_LoadInjection';  dstName = 'M2_LoadInjection_Fxy';
    srcFile = fullfile(root,'M2','model',[srcName '.slx']);
    dstFile = fullfile(root,'M2','model',[dstName '.slx']);
    if isfile(dstFile) && ~p.Results.Overwrite
        error('buildFxy:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', dstFile);
    end
    srcMD5 = local_md5(srcFile);
    fprintf('Source: %s (MD5 %s)\n', srcFile, srcMD5);
    if bdIsLoaded(dstName), close_system(dstName, 0); end
    if bdIsLoaded(srcName), close_system(srcName, 0); end
    if isfile(dstFile), delete(dstFile); end
    load_system(srcFile);
    save_system(srcName, dstFile);
    m = dstName;

    % ---- check the blocks are the ones this builder was written for
    eft  = getfullname(Simulink.ID.getHandle([m ':62']));
    sy   = getfullname(Simulink.ID.getHandle([m ':65']));
    cv   = getfullname(Simulink.ID.getHandle([m ':66']));
    outF = getfullname(Simulink.ID.getHandle([m ':67']));
    dpe = get_param(eft,'DialogParameters');
    assert(isfield(dpe,'EnableForceY') && isfield(dpe,'ForceResolutionFrame'), 'SID 62 is not External Force and Torque');
    assert(strcmp(get_param(eft,'EnableForceY'),'on') && strcmp(get_param(eft,'EnableForceX'),'off') && ...
           strcmp(get_param(eft,'EnableForce'),'off') && strcmp(get_param(eft,'ForceResolutionFrame'),'World'), ...
           'External Force and Torque settings differ from the expected source');
    assert(strcmp(get_param(sy,'BlockType'),'Sin') && strcmp(get_param(sy,'Amplitude'),'F0_y'), 'SID 65 is not the F0_y sine');
    assert(strcmp(get_param(cv,'FilteringAndDerivatives'),'zero') && strcmp(get_param(cv,'Unit'),'N'), 'Converter2 settings differ');
    assert(strcmp(get_param(outF,'VariableName'),'outF'), 'SID 67 is not outF');

    % ---- 1. exact damping
    rj = find_system(m,'LookUnderMasks','all','FollowLinks','on','Regexp','on','ReferenceBlock','Revolute Joint$');
    assert(numel(rj)==1 && strcmp(strtrim(get_param(rj{1},'DampingCoefficient')),'66.322512') && ...
           strcmp(get_param(rj{1},'DampingCoefficientUnits'),'N*m/(deg/s)'), 'revolute damping differs from the expected source');
    set_param(rj{1}, 'DampingCoefficient', '3800*pi/180');

    % ---- 2. Fx sine, zero, muxes
    ph = get_param(sy,'PortHandles');
    delete_line(get_param(ph.Outport(1),'Line'));          % Sine Wave2 -> Converter2 and -> outF
    sx = [m '/Sine Wave Fx'];
    add_block('simulink/Sources/Sine Wave', sx, 'Amplitude','F0_x', 'Bias','0', ...
        'Frequency','omega_F', 'Phase', get_param(sy,'Phase'), 'SampleTime','0', ...
        'SineType', get_param(sy,'SineType'), 'TimeSource', get_param(sy,'TimeSource'), ...
        'Position', get_param(sy,'Position') + [-160 0 -160 0]);
    z  = [m '/Fz zero'];
    add_block('simulink/Sources/Constant', z, 'Value','0', 'Position', get_param(sy,'Position') + [-320 0 -320 0]);
    mf = [m '/Force Mux'];  add_block('simulink/Signal Routing/Mux', mf, 'Inputs','3', 'Position',[60 -560 65 -500]);
    mo = [m '/outF Mux'];   add_block('simulink/Signal Routing/Mux', mo, 'Inputs','2', 'Position',[300 -600 305 -540]);
    add_line(m, 'Sine Wave Fx/1', 'Force Mux/1', 'autorouting','on');
    add_line(m, [get_param(sy,'Name') '/1'], 'Force Mux/2', 'autorouting','on');
    add_line(m, 'Fz zero/1', 'Force Mux/3', 'autorouting','on');
    add_line(m, 'Force Mux/1', [get_param(cv,'Name') '/1'], 'autorouting','on');
    add_line(m, 'Sine Wave Fx/1', 'outF Mux/1', 'autorouting','on');
    add_line(m, [get_param(sy,'Name') '/1'], 'outF Mux/2', 'autorouting','on');
    add_line(m, 'outF Mux/1', [get_param(outF,'Name') '/1'], 'autorouting','on');

    % ---- 3. External Force and Torque: one vector force input, World frame
    set_param(eft, 'EnableForceY','off', 'EnableForce','on');
    pe = get_param(eft,'PortHandles'); pc = get_param(cv,'PortHandles');
    if get_param(pe.LConn(1),'Line') == -1 || get_param(pc.RConn(1),'Line') == -1
        L = get_param(pc.RConn(1),'Line'); if L ~= -1, delete_line(L); end
        add_line(m, pc.RConn(1), pe.LConn(1), 'autorouting','on');
    end
    assert(numel(pe.LConn)==1, 'External Force and Torque should have one force input');
    assert(get_param(pe.LConn(1),'Line') ~= -1 && get_param(pe.RConn(1),'Line') ~= -1, 'External Force and Torque not fully connected');

    set_param(m, 'Description', sprintf(['MS02P02 rev2 copy built by build_M2_LoadInjection_Fxy.m from ' ...
        'M2_LoadInjection.slx (MD5 %s) on %s. Changes: exact revolute damping 3800*pi/180; ' ...
        'horizontal force F0_x sin(omega_F t) applied with F0_y through one World-frame force ' ...
        'vector; outF logs [Fx Fy]. Do not edit by hand; rebuild with the builder.'], srcMD5, datestr(now,'yyyy-mm-dd HH:MM')));
    save_system(m); close_system(m, 0);

    dstMD5 = local_md5(dstFile);
    rcpt = fullfile(root,'M2','model',[dstName '_BUILD.txt']);
    fid = fopen(rcpt,'w');
    fprintf(fid, 'MS02P02 rev2 model build receipt\n');
    fprintf(fid, 'Built:         %s\n', datestr(now,'yyyy-mm-dd HH:MM:SS'));
    fprintf(fid, 'MATLAB:        %s\n', version);
    fprintf(fid, 'Builder:       M2/scripts/build_M2_LoadInjection_Fxy.m\n');
    fprintf(fid, 'Source:        M2/model/%s.slx  MD5 %s\n', srcName, srcMD5);
    fprintf(fid, 'Output:        M2/model/%s.slx  MD5 %s\n', dstName, dstMD5);
    fprintf(fid, 'Changes:       revolute damping 66.322512 -> 3800*pi/180 N*m/(deg/s);\n');
    fprintf(fid, '               Sine Wave Fx (F0_x, omega_F) + Fz zero -> Force Mux [Fx;Fy;0] -> Converter2;\n');
    fprintf(fid, '               External Force and Torque EnableForceY off, EnableForce on (World);\n');
    fprintf(fid, '               outF <- outF Mux [Fx;Fy]. Nothing else.\n');
    fclose(fid);
    fprintf('\nBuilt %s\n  MD5 %s\n  receipt %s\n', dstFile, dstMD5, rcpt);
end

function h = local_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)',1,[]));
end
