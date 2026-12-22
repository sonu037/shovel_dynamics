function P = make_M2_presentation_model(outDir, loadCase)
%MAKE_M2_PRESENTATION_MODEL  Tidy copy of an M2 torque-driven model for papers and slides.
%
%   P = make_M2_presentation_model(outDir)            % vertical bail load only
%   P = make_M2_presentation_model(outDir, 'FxFy')    % horizontal and vertical bail load
%
%   loadCase reads (checked by MD5, never saved)         writes to outDir                       blocks
%   'Fy'     M2/model/M2_TorqueDriven_Validation.slx     M2_TorqueDriven_Presentation_Fy.slx    63
%   'FxFy'   M2/model/M2_TorqueDriven_Validation_Fx.slx  M2_TorqueDriven_Presentation_FxFy.slx  67
%
%   The original is one flat canvas. The copy holds the same blocks with the same
%   settings, grouped in 8 subsystems:
%     reference -> PID -> Coulomb friction, once per joint; bail load; shovel front end.
%   Only the drawing changes: block names, positions, colours, sum blocks drawn as
%   rectangles, and the subsystem frames. check_M2_presentation_model.m proves that the
%   settings, the connections and the simulated signals are the same.
%
%   The copies are for figures. Runs and results use the original models only.

    if nargin < 1, outDir = pwd; end
    if nargin < 2, loadCase = 'Fy'; end
    dst = ['M2_TorqueDriven_Presentation_' loadCase];
    switch loadCase
        case 'Fy'
            src = 'M2_TorqueDriven_Validation';     nBlocks = 63;  loadName = 'Vertical bail load';
            want = '902455804eb0efb7f6f341e74b52bc7b';
        case 'FxFy'
            src = 'M2_TorqueDriven_Validation_Fx';  nBlocks = 67;  loadName = 'Horizontal and vertical bail load';
            want = '914cb8650740ae769e4fadf6e2493b35';
        otherwise
            error('present:load', 'loadCase must be ''Fy'' or ''FxFy''.');
    end
    srcFile = fullfile(fileparts(fileparts(mfilename('fullpath'))), 'model', [src '.slx']);
    if ~isfile(srcFile), srcFile = which([src '.slx']); end
    if ~strcmp(file_md5(srcFile), want)
        error('present:md5', 'The source model is not the audited file (MD5 %s expected).', want);
    end
    dstFile = fullfile(outDir, [dst '.slx']);

    if bdIsLoaded(dst), close_system(dst, 0); end
    if bdIsLoaded(src), close_system(src, 0); end
    copyfile(srcFile, dstFile, 'f');
    fileattrib(dstFile, '+w');
    load_system(srcFile);
    load_system(dstFile);
    Simulink.BlockDiagram.deleteContents(dst);
    set_param(dst, 'Description', ['Presentation copy of ' src '.slx (MD5 ' want ...
        '), made by make_M2_presentation_model.m. For figures only; runs use the original.']);

    S.src = src; S.dst = dst; S.load = loadCase;
    S.map = zeros(0, 2);                                % [original SID, copy handle]
    C.ref  = '[0.925, 0.937, 0.953]';  C.pid  = '[0.843, 0.906, 0.976]';
    C.fric = '[0.996, 0.914, 0.808]';  C.plant = '[0.878, 0.945, 0.875]';
    C.load = '[0.984, 0.867, 0.863]';  C.log  = '[0.957, 0.957, 0.957]';

    % ---- top level: two mirrored loops, saddle above, crowd below, load in the middle
    top = struct('ref3',[40 160 170 220], 'pid3',[250 100 390 220], 'fr3',[470 115 600 175], ...
                 'load',[470 235 600 295], 'plant',[690 85 890 445], ...
                 'ref4',[40 310 170 370], 'pid4',[250 310 390 430], 'fr4',[470 355 600 415]);
    N = struct('ref3','Saddle reference', 'pid3','Saddle PID controller', 'fr3','Saddle Coulomb friction', ...
               'load',loadName, 'plant','Shovel front end (Simscape Multibody)', ...
               'ref4','Crowd reference', 'pid4','Crowd PID controller', 'fr4','Crowd Coulomb friction');
    col = struct('ref3',C.ref,'pid3',C.pid,'fr3',C.fric,'load',C.load,'plant',C.plant, ...
                 'ref4',C.ref,'pid4',C.pid,'fr4',C.fric);
    f = fieldnames(top);
    for k = 1:numel(f)
        p = [dst '/' N.(f{k})];
        add_block('built-in/Subsystem', p, 'Position', top.(f{k}), 'BackgroundColor', col.(f{k}), ...
                  'FontName','Arial', 'FontSize',14, 'ContentPreviewEnabled','off');
        N.(f{k}) = p;
    end

    S = reference(S, N.ref3, [68 69 84], {'q3_ref','q3_ref_dot'}, C);
    S = reference(S, N.ref4, [85 86 101], {'d4_ref','d4_ref_dot'}, C);
    S = pid(S, N.pid3, [70 71 72 73 74 75 76 82], {'q3_dot','q3','q3_ref','q3_ref_dot'}, 'tau3_cmd', C);
    S = pid(S, N.pid4, [87 88 89 90 91 92 93 99], {'d4_ref','d4_ref_dot','d4','d4_dot'}, 'f4_cmd', C);
    S = friction(S, N.fr3, [77 78 79 80 83], {'q3_dot','tau3_cmd'}, 'tau3', C);
    S = friction(S, N.fr4, [94 95 96 97 100], {'f4_cmd','d4_dot'}, 'f4', C);
    S = bail_load(S, N.load, C);
    S = plant(S, N.plant, C);

    % ---- top-level wiring. Feedback runs over the top (saddle) and under the bottom (crowd),
    % so no two lines cross.
    o = @(b,i) port(b,'Outport',i);   n = @(b,i) port(b,'Inport',i);
    wire(dst, o(N.ref3,1), n(N.pid3,3));  wire(dst, o(N.ref3,2), n(N.pid3,4));
    wire(dst, o(N.ref4,1), n(N.pid4,1));  wire(dst, o(N.ref4,2), n(N.pid4,2));
    wire(dst, o(N.pid3,1), n(N.fr3,2));   wire(dst, o(N.pid4,1), n(N.fr4,1));
    wire(dst, o(N.fr3,1),  n(N.plant,1)); wire(dst, o(N.fr4,1),  n(N.plant,3));
    wire(dst, o(N.load,1), n(N.plant,2));
    xi = 915; xo = 935;                                  % inner and outer lane, right side
    loop(dst, o(N.plant,1), n(N.pid3,1), xi,  55, 225);  branch(dst, [435  55], n(N.fr3,1));
    loop(dst, o(N.plant,2), n(N.pid3,2), xo,  35, 205);
    loop(dst, o(N.plant,4), n(N.pid4,4), xi, 490, 225);  branch(dst, [435 490], n(N.fr4,2));
    loop(dst, o(N.plant,3), n(N.pid4,3), xo, 510, 205);

    icons(N, loadCase);
    assert(size(S.map,1) == nBlocks && numel(unique(S.map(:,1))) == nBlocks, 'present:blocks', 'Not every block was copied.');
    sys = [{dst}; find_system(dst, 'LookUnderMasks','all', 'BlockType','SubSystem', 'Parent',dst)];
    for k = 1:numel(sys)
        set_param(sys{k}, 'ScreenColor','white', 'ZoomFactor','FitSystem');
    end
    set_param(dst, 'LibraryLinkDisplay','none', 'ShowPortDataTypes','off', 'ShowLineDimensions','off');
    save_system(dst, dstFile);
    P = S; P.names = N; P.file = dstFile; P.md5 = file_md5(dstFile);
    fprintf('Wrote %s (MD5 %s), %d original blocks copied\n', dstFile, P.md5, size(P.map,1));
end

% ======================================================================= subsystems
function S = reference(S, sys, sid, out, C)
    [S,r]  = put(S, sid(1), sys, 'Position', sine, [40 30 90 70], C.ref);
    [S,rd] = put(S, sid(2), sys, 'Rate', sine, [40 150 90 190], C.ref);
    [S,w]  = put(S, sid(3), sys, 'Log reference', logs, [170 90 260 120], C.log);
    a = io(sys, 'Outport', out{1}, [170 43 200 57]);
    b = io(sys, 'Outport', out{2}, [170 163 200 177]);
    wire(sys, port(r,'Outport',1), port(a,'Inport',1));
    branch(sys, [130 50], port(w,'Inport',1));
    wire(sys, port(rd,'Outport',1), port(b,'Inport',1));
end

function S = pid(S, sys, sid, in, out, C)
    y = struct('ref',50, 'pos',90, 'refd',210, 'vel',250);
    for k = 1:4
        if endsWith(in{k}, '_ref'),         yk = y.ref;
        elseif endsWith(in{k}, '_ref_dot'), yk = y.refd;
        elseif endsWith(in{k}, '_dot'),     yk = y.vel;
        else,                               yk = y.pos;
        end
        h(k) = io(sys, 'Inport', in{k}, [40 yk-7 70 yk+7]); %#ok<AGROW>
        yy(k) = yk; %#ok<AGROW>
    end
    [S,e]  = put(S, sid(1), sys, 'Position error', rect, [140 30 165 110], C.pid);
    [S,ed] = put(S, sid(2), sys, 'Rate error', rect, [140 190 165 270], C.pid);
    [S,i]  = put(S, sid(3), sys, 'Integral of error', {}, [235 132 270 168], C.pid);
    [S,kp] = put(S, sid(4), sys, 'Proportional', {}, [320  50 375  90], C.pid);
    [S,ki] = put(S, sid(5), sys, 'Integral', {}, [320 130 375 170], C.pid);
    [S,kd] = put(S, sid(6), sys, 'Derivative', {}, [320 210 375 250], C.pid);
    [S,u]  = put(S, sid(7), sys, 'Drive command', rect, [450 30 475 270], C.pid);
    [S,w]  = put(S, sid(8), sys, 'Log command', logs, [560 195 650 225], C.log);
    q = io(sys, 'Outport', out, [560 143 590 157]);
    for k = 1:4
        if yy(k) < 150, s = e; else, s = ed; end
        wire(sys, port(h(k),'Outport',1), port(s,'Inport', 1 + (mod(yy(k),80) == 10)));
    end
    wire(sys, port(e,'Outport',1), port(kp,'Inport',1));
    branch(sys, [200 70], port(i,'Inport',1));
    wire(sys, port(i,'Outport',1), port(ki,'Inport',1));
    wire(sys, port(ed,'Outport',1), port(kd,'Inport',1));
    wire(sys, port(kp,'Outport',1), port(u,'Inport',1));
    wire(sys, port(ki,'Outport',1), port(u,'Inport',2));
    wire(sys, port(kd,'Outport',1), port(u,'Inport',3));
    wire(sys, port(u,'Outport',1), port(q,'Inport',1));
    branch(sys, [520 150], port(w,'Inport',1));
end

function S = friction(S, sys, sid, in, out, C)
    for k = 1:2
        if endsWith(in{k}, '_dot'), yk = 150; v = io(sys, 'Inport', in{k}, [40 yk-7 70 yk+7]);
        else,                       yk = 70;  c = io(sys, 'Inport', in{k}, [40 yk-7 70 yk+7]);
        end
    end
    [S,g] = put(S, sid(1), sys, 'Slope 1/eps_c', {}, [120 130 180 170], C.fric);
    [S,t] = put(S, sid(2), sys, 'Smooth sign', {}, [225 130 270 170], C.fric);
    [S,f] = put(S, sid(3), sys, 'Coulomb level', {}, [315 130 375 170], C.fric);
    [S,j] = put(S, sid(4), sys, 'Joint input', rect, [470 30 495 190], C.fric);
    [S,w] = put(S, sid(5), sys, 'Log friction', logs, [470 215 560 245], C.log);
    q = io(sys, 'Outport', out, [560 103 590 117]);
    wire(sys, port(c,'Outport',1), port(j,'Inport',1));
    wire(sys, port(v,'Outport',1), port(g,'Inport',1));
    wire(sys, port(g,'Outport',1), port(t,'Inport',1));
    wire(sys, port(t,'Outport',1), port(f,'Inport',1));
    wire(sys, port(f,'Outport',1), port(j,'Inport',2));
    branch(sys, [420 150], port(w,'Inport',1));
    wire(sys, port(j,'Outport',1), port(q,'Inport',1));
end

function S = bail_load(S, sys, C)
    if strcmp(S.load, 'FxFy'), S = bail_load_xy(S, sys, C); return; end
    [S,r] = put(S, 65, sys, 'Vertical bail force', sine, [40 30 90 70], C.load);
    [S,w] = put(S, 67, sys, 'Log force', logs, [170 90 260 120], C.log);
    a = io(sys, 'Outport', 'F_y', [170 43 200 57]);
    wire(sys, port(r,'Outport',1), port(a,'Inport',1));
    branch(sys, [130 50], port(w,'Inport',1));
end

function S = bail_load_xy(S, sys, C)
% Force vector [F_x; F_y; F_z = 0]; the log takes F_x and F_y before the vector is formed.
    [S,x] = put(S, 102, sys, 'Horizontal bail force', sine, [40  30 90  70], C.load);
    [S,y] = put(S,  65, sys, 'Vertical bail force',   sine, [40 110 90 150], C.load);
    [S,z] = put(S, 103, sys, 'Out-of-plane force', {'Orientation','right'}, [40 190 90 230], 'white');
    [S,m] = put(S, 104, sys, 'Force vector', noName, [380 10 385 250], 'white');
    [S,g] = put(S, 105, sys, 'Logged forces', noName, [205 60 210 120], 'white');
    [S,w] = put(S,  67, sys, 'Log force', logs, [250 77 340 103], C.log);
    a = io(sys, 'Outport', 'F', [440 123 470 137]);
    wire(sys, port(x,'Outport',1), port(m,'Inport',1));  branch(sys, [150  50], port(g,'Inport',1));
    wire(sys, port(y,'Outport',1), port(m,'Inport',2));  branch(sys, [150 130], port(g,'Inport',2));
    wire(sys, port(z,'Outport',1), port(m,'Inport',3));
    wire(sys, port(g,'Outport',1), port(w,'Inport',1));
    wire(sys, port(m,'Outport',1), port(a,'Inport',1));
end

function S = plant(S, sys, C)
    F = 'F_y';  if strcmp(S.load, 'FxFy'), F = 'F'; end
    area(sys, 'Ground',                         [ 15 15 112 555], '[0.955, 0.960, 0.970]');
    area(sys, 'Saddle joint (revolute, q3)',    [120 15 545 555], '[0.930, 0.955, 0.985]');
    area(sys, 'Crowd joint (prismatic, d4)',    [555 15 1100 375], '[0.930, 0.975, 0.925]');
    area(sys, 'Dipper handle and bail load',    [555 385 1100 555], '[0.990, 0.935, 0.930]');
    R = {'Orientation','right'};
    t3 = io(sys, 'Inport', 'tau3', [145 408 175 422]);
    fy = io(sys, 'Inport', F,      [660 443 690 457]);
    f4 = io(sys, 'Inport', 'f4',   [565 273 595 287]);
    % ground
    [S,wf] = put(S, 25, sys, 'World', R, [40 185 80 225], 'white');
    [S,mc] = put(S, 21, sys, 'Gravity', R, [40 265 80 305], 'white');
    [S,sc] = put(S, 24, sys, 'Solver', R, [40 345 80 385], 'white');
    [S,bb] = put(S, 23, sys, 'Boom', R, [40 425 80 465], 'white');
    % saddle joint
    [S,t1] = put(S, 56, sys, 'Boom to saddle', R, [150 185 190 225], 'white');
    [S,c3] = put(S, 81, sys, 'S-PS torque', noName, [205 405 225 425], 'white');
    [S,rj] = put(S, 29, sys, 'Saddle joint', R, [255 100 335 520], 'white');
    S = sensors(S, sys, rj, [49 50 59 26], [43 44 58 45], {'q3','q3_dot'}, 380, C);
    set_param([sys '/q3_dot'], 'Port','1');      % rate above position, as wired at the top level
    % crowd joint
    [S,t2] = put(S, 36, sys, 'Saddle to handle', R, [590 110 630 150], 'white');
    [S,c4] = put(S, 98, sys, 'S-PS force', noName, [630 270 650 290], 'white');
    [S,pj] = put(S, 37, sys, 'Crowd joint', R, [690 55 770 355], 'white');
    S = sensors(S, sys, pj, [52 51 60 41], [46 47 61 48], {'d4','d4_dot'}, 815, C);
    % handle and load
    [S,cf] = put(S, 66, sys, 'S-PS load', noName, [735 440 755 460], 'white');
    [S,ef] = put(S, 62, sys, 'Force at the bail', R, [800 420 860 480], 'white');
    [S,dh] = put(S, 31, sys, 'Dipper handle', {'Orientation','left'}, [1030 430 1070 470], 'white');

    l = @(b,i) port(b,'LConn',i);   r = @(b,i) port(b,'RConn',i);
    wire(sys, r(wf,1), l(t1,1));
    tap(sys, r(mc,1), l(t1,1), [100 205]);
    tap(sys, r(sc,1), r(mc,1), [100 285]);
    tap(sys, r(bb,1), r(sc,1), [100 365]);
    wire(sys, r(t1,1), l(rj,1));
    wire(sys, port(t3,'Outport',1), port(c3,'Inport',1));  wire(sys, r(c3,1), l(rj,2));
    wire(sys, r(rj,1), l(t2,1));       wire(sys, r(t2,1), l(pj,1));
    wire(sys, port(f4,'Outport',1), port(c4,'Inport',1));  wire(sys, r(c4,1), l(pj,2));
    wire(sys, port(fy,'Outport',1), port(cf,'Inport',1));  wire(sys, r(cf,1), l(ef,1));
    wire(sys, r(pj,1), r(ef,1), 1000);
    tap(sys, r(dh,1), r(ef,1), [1000 450]);
end

function S = sensors(S, sys, joint, conv, lg, out, x, C)
% Joint outputs 2..5 = position, velocity, acceleration, actuator effort: one row each.
    nm = {'position','velocity','acceleration','effort'};
    for k = 1:4
        p  = port(joint, 'RConn', k+1);
        yk = xy(p, 2);
        [S,c]  = put(S, conv(k), sys, ['PS-S ' out{1} ' ' nm{k}], noName, [x yk-10 x+20 yk+10], 'white');
        [S,w]  = put(S, lg(k),   sys, ['Log ' out{1} ' ' nm{k}], logs, [x+55 yk-13 x+145 yk+13], C.log);
        wire(sys, p, port(c,'LConn',1));
        wire(sys, port(c,'Outport',1), port(w,'Inport',1));
        if k <= 2
            q = io(sys, 'Outport', out{k}, [x+55 yk+23 x+85 yk+37]);
            try, set_param(q, 'NameLocation','right'); catch, end
            branch(sys, [x+37 yk], port(q,'Inport',1));
        end
    end
end

% ======================================================================= top-level icons
function icons(N, loadCase)
    ref  = ['x=linspace(0.36,0.64,41); plot(x,0.5+0.22*sin(2*pi*(x-0.36)/0.28)); ' ...
            'plot([0.33 0.67],[0.5 0.5]); '];
    pidc = 'text(0.5,0.5,''PID'',''horizontalAlignment'',''center''); ';
    fri  = ['x=linspace(-1,1,41); plot(0.5+0.13*x,0.5+0.26*tanh(6*x)); ' ...
            'plot([0.35 0.65],[0.5 0.5]); plot([0.5 0.5],[0.16 0.84]); '];
    lod  = 'patch([0.485 0.515 0.515 0.55 0.5 0.45 0.485],[0.86 0.86 0.42 0.42 0.14 0.42 0.42],[0.75 0.22 0.17]); ';
    F = 'F_y';
    if strcmp(loadCase, 'FxFy')
        F = '{\bfF}';
        lod = ['patch([0.375 0.405 0.405 0.44 0.39 0.34 0.375],[0.80 0.80 0.42 0.42 0.14 0.42 0.42],[0.75 0.22 0.17]); ' ...
               'patch([0.375 0.60 0.60 0.68 0.60 0.60 0.375],[0.83 0.83 0.90 0.80 0.70 0.77 0.77],[0.75 0.22 0.17]); '];
    end
    % side view: boom, saddle pivot, handle, dipper, bail force
    plt  = ['patch([0.26 0.42 0.42 0.26],[0.24 0.24 0.38 0.38],[0.45 0.50 0.56]); ' ...
            'patch([0.24 0.46 0.46 0.24],[0.20 0.20 0.235 0.235],[0.25 0.28 0.32]); ' ...
            'patch([0.36 0.40 0.70 0.67],[0.37 0.35 0.735 0.75],[0.45 0.50 0.56]); ' ...
            'patch([0.40 0.41 0.72 0.71],[0.605 0.63 0.475 0.45],[0.93 0.66 0.18]); ' ...
            'patch([0.68 0.75 0.77 0.71],[0.49 0.455 0.36 0.385],[0.78 0.50 0.10]); ' ...
            'a=linspace(0,2*pi,25); patch(0.535+0.028*cos(a),0.553+0.0155*sin(a),[1 1 1]); ' ...
            'plot(0.535+0.028*cos(a),0.553+0.0155*sin(a)); '];
    il = @(i,s) sprintf('port_label(''input'',%d,''%s'',''texmode'',''on''); ', i, s);
    ol = @(i,s) sprintf('port_label(''output'',%d,''%s'',''texmode'',''on''); ', i, s);
    q = ['q' char(775) '_'];  d = [char(7691) '_'];        % q-dot and d-dot
    mask(N.ref3, [ref  ol(1,'q_{3,ref}') ol(2,[q '{3,ref}'])]);
    mask(N.ref4, [ref  ol(1,'d_{4,ref}') ol(2,[d '{4,ref}'])]);
    mask(N.pid3, [pidc il(1,[q '3']) il(2,'q_3') il(3,'q_{3,ref}') il(4,[q '{3,ref}']) ol(1,'\tau_{3,cmd}')]);
    mask(N.pid4, [pidc il(1,'d_{4,ref}') il(2,[d '{4,ref}']) il(3,'d_4') il(4,[d '4']) ol(1,'f_{4,cmd}')]);
    mask(N.fr3,  [fri  il(1,[q '3']) il(2,'\tau_{3,cmd}') ol(1,'\tau_3')]);
    mask(N.fr4,  [fri  il(1,'f_{4,cmd}') il(2,[d '4']) ol(1,'f_4')]);
    mask(N.load, [lod  ol(1,F)]);
    mask(N.plant,[plt  il(1,'\tau_3') il(2,F) il(3,'f_4') ...
                  ol(1,[q '3']) ol(2,'q_3') ol(3,'d_4') ol(4,[d '4'])]);
end

function mask(blk, str)
    m = Simulink.Mask.create(blk);
    m.IconUnits = 'normalized';  m.IconOpaque = 'opaque';  m.Display = str;
end

% ======================================================================= helpers
function s = sine,   s = {'Orientation','right'}; end
function s = rect,   s = {'IconShape','rectangular'}; end
function s = logs,   s = {'ShowName','off'}; end
function s = noName, s = {'ShowName','off', 'Orientation','right'}; end

function [S, h] = put(S, sid, sys, name, opt, pos, color)
    from = Simulink.ID.getFullName(sprintf('%s:%d', S.src, sid));
    h = add_block(from, [sys '/' strrep(name,'/','//')]);
    if ~isempty(opt), set_param(h, opt{:}); end
    set_param(h, 'Position',pos, 'BackgroundColor',color, 'FontName','Arial', 'FontSize',12);
    S.map(end+1,:) = [sid h];
end

function h = io(sys, kind, name, pos)
    h = add_block(['built-in/' kind], [sys '/' name], 'Position',pos, 'FontName','Arial', 'FontSize',12);
end

function area(sys, name, pos, color)
    h = add_block('built-in/Area', [sys '/' name], 'Position', pos);
    set_param(h, 'ForegroundColor',color, 'FontName','Arial', 'FontSize',13, 'FontWeight','bold');
end

function p = port(b, kind, i)
    ph = get_param(b, 'PortHandles');  p = ph.(kind)(i);
end

function v = xy(p, i)
    v = get_param(p, 'Position');  if nargin > 1, v = v(i); end
end

function wire(sys, a, b, xv)
% Straight line, or one vertical step at x = xv.
    h = add_line(sys, a, b, 'autorouting','off');
    A = xy(a);  B = xy(b);
    if nargin < 4, if A(2) == B(2), return; end, xv = (A(1)+B(1))/2; end
    set_param(h, 'Points', [A; xv A(2); xv B(2); B]);
end

function tap(sys, a, b, node)
% Physical connection that joins an existing line at the point node.
    h = add_line(sys, a, b, 'autorouting','off');
    A = xy(a);
    if A(2) == node(2), set_param(h, 'Points', [A; node]);
    else,               set_param(h, 'Points', [A; node(1) A(2); node]); end
end

function loop(sys, a, b, xr, y, xl)
% Feedback: right of the block, along height y, and back in from the left.
    A = xy(a);  B = xy(b);
    h = add_line(sys, a, b, 'autorouting','off');
    set_param(h, 'Points', [A; xr A(2); xr y; xl y; xl B(2); B]);
end

function branch(sys, p, b)
% Branch from the point p on an existing line, vertical first.
    B = xy(b);
    add_line(sys, [p; p(1) B(2); B]);
end

function m = file_md5(f)
    fid = fopen(f, 'r');  b = fread(fid, inf, '*uint8');  fclose(fid);
    d = java.security.MessageDigest.getInstance('MD5');  d.update(b);
    m = lower(reshape(dec2hex(typecast(d.digest(), 'uint8'), 2)', 1, []));
end
