function build_M2_TorqueDriven_Validation_Fx(varargin)
%BUILD_M2_TORQUEDRIVEN_VALIDATION_FX  Copy of the MS02P08B plant that also applies a horizontal bail force.
%
%   Creates   M2/model/M2_TorqueDriven_Validation_Fx.slx  (+ M2_TorqueDriven_Validation_Fx_BUILD.txt)
%   from      M2/model/M2_TorqueDriven_Validation.slx    (never modified; MD5 checked)
%
%   WHY (MS02-HLOAD, spec M2/experiments/08_held_out/hload/SPEC.md): in the P08B plant the
%   External Force and Torque block (SID 62) has only its Y force input enabled, driven by
%   Sine Wave2 (SID 65, F0_y sin(omega_F t)), and outF (SID 67) logs only that signal.
%   run_MS02P08B_simscape.m sets F0_x = 0, but no block uses it, so the P08B plant has never
%   carried a horizontal load (audit 2026-12-03, finding 12).
%
%   CHANGES relative to M2_TorqueDriven_Validation.slx (nothing else). They are the changes
%   2 to 4 of build_M2_LoadInjection_Fxy.m (MS02P02 rev2), with the Fx frequency and phase of
%   build_M2_LoadInjection_FxInd.m (MS02P02 rev3):
%     1. New Sine Wave "Sine Wave Fx": Amplitude F0_x, Frequency omega_Fx, Phase phi_Fx,
%        Bias 0, SampleTime 0, same SineType and TimeSource as Sine Wave2.
%     2. External Force and Torque (SID 62): EnableForceY off, EnableForce on (one vector
%        input [fx fy fz], still resolved in the World frame). Its input is
%        Force Mux [Sine Wave Fx; Sine Wave2; 0] through the existing Simulink-PS Converter2
%        (SID 66, unit N, no filtering).
%     3. outF (SID 67) logs outF Mux [Sine Wave Fx; Sine Wave2]: two columns [Fx Fy].
%   NOT changed: plant, controller, friction, rounded revolute damping, solver, logging
%   period, and the empty model workspace (F0_x, omega_Fx and phi_Fx come from
%   setVariable, like every other P08B variable). With F0_x = 0 the copy must give the
%   signals of the P08B plant (gate H1 of the spec).
%
%   USAGE:  build_M2_TorqueDriven_Validation_Fx            ('Overwrite', true to rebuild)
%   Run it from a git worktree of the commit that holds this file (spec, "Steps after approval").
%
%   Project: IIT/SRIC/R/AEH/2026/104 (CMPDI MT-189). Drafted 2026-12-21 without MATLAB;
%   the build step on MATLAB Online is its first run.

    p = inputParser; addParameter(p, 'Overwrite', false, @islogical); parse(p, varargin{:});
    root    = fileparts(fileparts(fileparts(mfilename('fullpath'))));
    srcName = 'M2_TorqueDriven_Validation';  dstName = 'M2_TorqueDriven_Validation_Fx';
    srcFile = fullfile(root,'M2','model',[srcName '.slx']);
    dstFile = fullfile(root,'M2','model',[dstName '.slx']);
    expectedSrcMD5 = '902455804eb0efb7f6f341e74b52bc7b';   % P08B build receipt, 2026-11-18
    if isfile(dstFile) && ~p.Results.Overwrite
        error('buildHload:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', dstFile);
    end
    srcMD5 = local_md5(srcFile);
    fprintf('Source: %s (MD5 %s)\n', srcFile, srcMD5);
    assert(strcmp(srcMD5, expectedSrcMD5), 'buildHload:srcMD5', ...
        'Source MD5 %s differs from the P08B build receipt (%s).', srcMD5, expectedSrcMD5);
    if bdIsLoaded(dstName), close_system(dstName, 0); end
    if bdIsLoaded(srcName), close_system(srcName, 0); end
    if isfile(dstFile), delete(dstFile); end
    load_system(srcFile);
    save_system(srcName, dstFile);          % in-memory model is now dstName; source file untouched
    m = dstName;

    % ---- check the blocks are the ones this builder was written for (read from the .slx XML)
    eft  = getfullname(Simulink.ID.getHandle([m ':62']));
    sy   = getfullname(Simulink.ID.getHandle([m ':65']));
    cv   = getfullname(Simulink.ID.getHandle([m ':66']));
    outF = getfullname(Simulink.ID.getHandle([m ':67']));
    dpe = get_param(eft,'DialogParameters');
    assert(isfield(dpe,'EnableForceY') && isfield(dpe,'ForceResolutionFrame'), 'SID 62 is not External Force and Torque');
    assert(strcmp(get_param(eft,'EnableForceY'),'on') && strcmp(get_param(eft,'EnableForceX'),'off') && ...
           strcmp(get_param(eft,'EnableForceZ'),'off') && strcmp(get_param(eft,'EnableForce'),'off') && ...
           strcmp(get_param(eft,'ForceResolutionFrame'),'World'), ...
           'External Force and Torque settings differ from the expected source');
    assert(strcmp(get_param(sy,'BlockType'),'Sin') && strcmp(get_param(sy,'Amplitude'),'F0_y') && ...
           strcmp(get_param(sy,'Frequency'),'omega_F') && strcmp(strtrim(get_param(sy,'Phase')),'0') && ...
           strcmp(strtrim(get_param(sy,'Bias')),'0'), 'SID 65 is not the F0_y sine at omega_F');
    assert(strcmp(get_param(cv,'FilteringAndDerivatives'),'zero') && strcmp(get_param(cv,'Unit'),'N'), ...
           'Simulink-PS Converter2 settings differ');
    assert(strcmp(get_param(outF,'BlockType'),'ToWorkspace') && strcmp(get_param(outF,'VariableName'),'outF') && ...
           strcmp(get_param(outF,'SaveFormat'),'Timeseries') && strcmp(get_param(outF,'SampleTime'),'Ts_log'), ...
           'SID 67 is not the outF Timeseries logger at Ts_log');
    mw = get_param(m,'ModelWorkspace'); w = mw.whos;
    assert(isempty(w), 'buildHload:workspace', 'The source model workspace is not empty.');

    % ---- 1. Fx sine, zero, muxes (Fxy builder change 2, FxInd frequency and phase)
    ph = get_param(sy,'PortHandles');
    delete_line(get_param(ph.Outport(1),'Line'));          % Sine Wave2 -> Converter2 and -> outF
    sx = [m '/Sine Wave Fx'];
    add_block('simulink/Sources/Sine Wave', sx, 'Amplitude','F0_x', 'Bias','0', ...
        'Frequency','omega_Fx', 'Phase','phi_Fx', 'SampleTime','0', ...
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

    % ---- 2. External Force and Torque: one vector force input, World frame (Fxy change 3)
    set_param(eft, 'EnableForceY','off', 'EnableForce','on');
    pe = get_param(eft,'PortHandles'); pc = get_param(cv,'PortHandles');
    if get_param(pe.LConn(1),'Line') == -1 || get_param(pc.RConn(1),'Line') == -1
        L = get_param(pc.RConn(1),'Line'); if L ~= -1, delete_line(L); end
        add_line(m, pc.RConn(1), pe.LConn(1), 'autorouting','on');
    end
    assert(numel(pe.LConn)==1, 'External Force and Torque should have one force input');
    assert(get_param(pe.LConn(1),'Line') ~= -1 && get_param(pe.RConn(1),'Line') ~= -1, ...
           'External Force and Torque not fully connected');

    set_param(m, 'Description', sprintf(['MS02-HLOAD copy built by build_M2_TorqueDriven_Validation_Fx.m from ' ...
        'M2_TorqueDriven_Validation.slx (MD5 %s) on %s. Change: horizontal force F0_x sin(omega_Fx t + phi_Fx) ' ...
        'applied with F0_y sin(omega_F t) through one World-frame force vector; outF logs [Fx Fy]. ' ...
        'Do not edit by hand; rebuild with the builder.'], srcMD5, datestr(now,'yyyy-mm-dd HH:MM')));
    save_system(m); close_system(m, 0);

    % ---- re-open and confirm the change was saved and nothing else moved
    load_system(dstFile);
    assert(strcmp(get_param(eft,'EnableForce'),'on') && strcmp(get_param(eft,'EnableForceY'),'off') && ...
           strcmp(get_param(eft,'ForceResolutionFrame'),'World'), 'force block change not saved');
    assert(strcmp(get_param(sx,'Amplitude'),'F0_x') && strcmp(get_param(sx,'Frequency'),'omega_Fx') && ...
           strcmp(get_param(sx,'Phase'),'phi_Fx'), 'Fx sine not saved');
    pO = get_param(outF,'PortConnectivity');
    assert(strcmp(get_param(pO(1).SrcBlock,'Name'),'outF Mux'), 'outF is not fed by outF Mux');
    mw = get_param(m,'ModelWorkspace'); w = mw.whos;
    assert(isempty(w), 'model workspace is no longer empty');
    close_system(m, 0);

    dstMD5 = local_md5(dstFile);
    rcpt = fullfile(root,'M2','model',[dstName '_BUILD.txt']);
    fid = fopen(rcpt,'w');
    fprintf(fid, 'MS02-HLOAD model build receipt\n');
    fprintf(fid, 'Built:         %s\n', datestr(now,'yyyy-mm-dd HH:MM:SS'));
    fprintf(fid, 'MATLAB:        %s\n', version);
    fprintf(fid, 'Builder:       M2/scripts/build_M2_TorqueDriven_Validation_Fx.m\n');
    fprintf(fid, 'Source:        M2/model/%s.slx  MD5 %s\n', srcName, srcMD5);
    fprintf(fid, 'Output:        M2/model/%s.slx  MD5 %s\n', dstName, dstMD5);
    fprintf(fid, 'Changes:       Sine Wave Fx (F0_x, omega_Fx, phi_Fx) + Fz zero -> Force Mux [Fx;Fy;0] -> Converter2;\n');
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
