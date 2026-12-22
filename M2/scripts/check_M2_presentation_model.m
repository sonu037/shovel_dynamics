function ok = check_M2_presentation_model(P, Tstop)
%CHECK_M2_PRESENTATION_MODEL  Is the tidy copy the same model as the audited original?
%
%   P  = make_M2_presentation_model(outDir);     % or (outDir, 'FxFy')
%   ok = check_M2_presentation_model(P)          % 65 s runs, motions E0 and E1
%   ok = check_M2_presentation_model(P, 2)       % short runs
%
%   Run values: 'Fy' as in run_MS02P08B_simscape.m; 'FxFy' as load XY of run_MS02_HLOAD.m.
%
%   1. Settings:    every dialog parameter of every block is equal (IconShape of the sum
%                   blocks excepted, which only changes how they are drawn).
%   2. Connections: every block input has the same source, every physical port the same
%                   partners, traced through the subsystem frames.
%   3. Solver and other model settings are equal.
%   4. Simulation:  the 15 logged signals. Pass limit 1e-9 of the peak of each signal,
%                   fixed before the first run; the largest difference is printed.

    if nargin < 2, Tstop = 65; end
    sid = P.map(:,1);  hc = P.map(:,2);
    ho  = arrayfun(@(s) Simulink.ID.getHandle(sprintf('%s:%d', P.src, s)), sid);
    all_ = find_system(P.src, 'SearchDepth',1, 'Type','block');
    ok(1) = numel(all_) == numel(sid);  nPar = 0;

    for k = 1:numel(sid)
        ok(1) = ok(1) && strcmp(get_param(ho(k),'BlockType'), get_param(hc(k),'BlockType')) && ...
                strcmp(get_param(ho(k),'ReferenceBlock'), get_param(hc(k),'ReferenceBlock'));
        d = get_param(ho(k), 'DialogParameters');  f = {};
        if isstruct(d), f = setdiff(fieldnames(d), {'IconShape'}); end
        for i = 1:numel(f)
            a = get_param(ho(k), f{i});  b = get_param(hc(k), f{i});  nPar = nPar + 1;
            if ~isequal(a, b), ok(1) = false; fprintf('  SID %d %s differs\n', sid(k), f{i}); end
        end
    end
    fprintf('1 settings     %d blocks, %d parameters               %s\n', numel(sid), nPar, pf(ok(1)));

    A = netlist(ho, sid);  B = netlist(hc, sid);
    ok(2) = isequal(A, B);
    fprintf('2 connections  %d port entries                          %s\n', numel(A), pf(ok(2)));
    if ~ok(2), disp(setxor(A, B)); end

    ca = getActiveConfigSet(P.src);  cb = getActiveConfigSet(P.dst);  ok(3) = true;  n = 0;
    f = fieldnames(get_param(ca, 'ObjectParameters'));
    for i = 1:numel(f)
        try, a = get_param(ca, f{i});  b = get_param(cb, f{i}); catch, continue; end
        if isobject(a) || any(ishandle(a)) && ~isnumeric(a), continue; end
        n = n + 1;
        if ~isequaln(a, b), ok(3) = false; fprintf('  model setting %s differs\n', f{i}); end
    end
    fprintf('3 model settings  %d compared                            %s\n', n, pf(ok(3)));

    ok(4) = true;
    C = {'E0',45,15,8.75,2.0,pi/10; 'E1',-12,9,7.325,0.275,0.51};     % as in run_MS02P08B_simscape.m
    for k = 1:size(C,1)
        V = case_values(C{k,2:6}, Tstop);
        if strcmp(P.load, 'FxFy'), V.F0_x = 100e3;  V.omega_Fx = pi/9;  V.phi_Fx = pi/2; end
        a = run_one(P.src, V);  b = run_one(P.dst, V);
        nm = {'q_3','q_3_dot','q_3_ddot','d_4','d_4_dot','d_4_ddot','tau_3','f_4','outF', ...
              'tau3_cmd','tau3_coul','f4_cmd','f4_coul','q3_ref','d4_ref'};
        worst = 0;  same = 0;
        for i = 1:numel(nm)
            x = a.get(nm{i});  y = b.get(nm{i});
            if ~isequal(x.Time, y.Time), ok(4) = false; fprintf('  %s: time differs\n', nm{i}); continue; end
            r = max(abs(x.Data(:) - y.Data(:))) / max(abs(x.Data(:)));
            same = same + isequal(x.Data, y.Data);  worst = max(worst, r);
        end
        ok(4) = ok(4) && worst <= 1e-9;
        fprintf('4 simulation %s, %g s: %d of %d signals bit-identical, largest difference %.2e of peak  %s\n', ...
                C{k,1}, Tstop, same, numel(nm), worst, pf(ok(4)));
    end
    ok = all(ok);
    fprintf('OVERALL %s\n', pf(ok));
end

function L = netlist(h, sid)
% One text entry per connected port, in terms of the original SIDs.
    L = {};
    for k = 1:numel(h)
        ph = get_param(h(k), 'PortHandles');
        for i = 1:numel(ph.Inport)
            [b, n] = source(ph.Inport(i), h);
            L{end+1} = sprintf('in %d.%d <- %d.%d', sid(k), i, sid(h == b), n); %#ok<AGROW>
        end
        for side = {'LConn','RConn'}
            for i = 1:numel(ph.(side{1}))
                L{end+1} = sprintf('%s %d.%d = %s', side{1}, sid(k), i, partners(ph.(side{1})(i), h, sid)); %#ok<AGROW>
            end
        end
    end
    L = sort(L);
end

function [b, n] = source(p, h)
% Follow a signal back to the block of the list h that makes it, through Inport blocks
% and subsystem frames.
    l = get_param(p, 'Line');  s = get_param(l, 'SrcPortHandle');
    b = get_param(get_param(s, 'Parent'), 'Handle');  n = get_param(s, 'PortNumber');
    if any(h == b), return; end
    switch get_param(b, 'BlockType')
        case 'Inport'
            up = get_param(get_param(b, 'Parent'), 'PortHandles');
            [b, n] = source(up.Inport(str2double(get_param(b, 'Port'))), h);
        case 'SubSystem'
            o = find_system(b, 'LookUnderMasks','all', 'SearchDepth',1, 'BlockType','Outport', 'Port',num2str(n));
            q = get_param(o, 'PortHandles');
            [b, n] = source(q.Inport(1), h);
    end
end

function s = partners(p, h, sid)
% All physical ports joined to p.
    b  = get_param(get_param(p, 'Parent'), 'Handle');
    c  = get_param(b, 'PortConnectivity');  ph = get_param(b, 'PortHandles');
    q  = [ph.Inport ph.Outport ph.LConn ph.RConn];
    d  = c(q == p).DstPort;  t = {};
    for i = 1:numel(d)
        g = get_param(get_param(d(i), 'Parent'), 'Handle');  gp = get_param(g, 'PortHandles');
        if any(gp.LConn == d(i)), e = sprintf('L%d', find(gp.LConn == d(i)));
        else,                     e = sprintf('R%d', find(gp.RConn == d(i))); end
        t{end+1} = sprintf('%d.%s', sid(h == g), e); %#ok<AGROW>
    end
    s = strjoin(sort(t), ' ');
end

function out = run_one(mdl, V)
    in = Simulink.SimulationInput(mdl);  f = fieldnames(V);
    for k = 1:numel(f), in = in.setVariable(f{k}, V.(f{k})); end
    in = in.setModelParameter('StopTime', num2str(V.T_stop), 'SimMechanicsOpenEditorOnUpdate','off');
    out = sim(in);
end

function V = case_values(q3B_deg, q3A_deg, d4B, d4A, w, Tstop)
% Same numbers as local_simulate in run_MS02P08B_simscape.m.
    Md = 54300;  c = -1.32;  Izz = 287900;  g = 9.80665;  wc = 15;
    q3B = deg2rad(q3B_deg);  J3 = Izz + Md*(d4B + c)^2;
    V = struct('q3_B',q3B, 'q3_A',deg2rad(q3A_deg), 'd4_B',d4B, 'd4_A',d4A, 'omega_traj',w, ...
        'F0_y',100e3, 'F0_x',0, 'omega_F',2*pi/9, 'q3_0_deg',q3B_deg, 'q3d_0_degps',q3A_deg*w, ...
        'd4_0',d4B, 'd4d_0',d4A*w, 'Kp3',J3*wc^2, 'Kd3',2*J3*wc, 'Ki3',J3*wc^3/4, ...
        'Kp4',Md*wc^2, 'Kd4',2*Md*wc, 'Ki4',Md*wc^3/4, 'Ts_log',1/300, 'T_stop',Tstop);
    V.I3_0 = Md*g*(d4B + c)*cos(q3B)/V.Ki3;  V.I4_0 = Md*g*sin(q3B)/V.Ki4;
end

function s = pf(b), if b, s = 'PASS'; else, s = 'FAIL'; end, end
