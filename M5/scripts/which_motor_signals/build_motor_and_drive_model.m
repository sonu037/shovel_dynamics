function build_motor_and_drive_model(varargin)
%BUILD_MOTOR_AND_DRIVE_MODEL  Build the Simulink model of the hoist and crowd motors with their drives.
%
%   Creates   M5/model/motor_and_drive.slx  and  M5/model/motor_and_drive_build_receipt.txt
%   Plan:     M5/experiments/01_which_motor_signals/test_plan.md. The older motor model of M5 is not used or changed.
%
%   WHAT IT SHOWS: which electric signals a hoist or crowd motor would have if it had to give the force and speed that a saved
%   run of the audited rope and rack shovel needs. The motors follow the shovel; they do not act back on it.
%   Four times the same block: hoist and crowd, each on a drive without and on a drive with heat correction.
%     Drive   field-oriented control with a speed sensor (drive_control.m)
%     Motor   induction motor with stator and rotor field (motor_field_change.m, motor_current_and_torque.m)
%   Left out: switching of the drive, iron losses, shocks, unequal load of the two hoist motors.
%   All numbers come from one workspace struct "settings" (motor_run_settings.m), set by the run script.
%
%   USAGE:  build_motor_and_drive_model            ('Overwrite', true to rebuild; 'Folder', f to write elsewhere)

    here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(fileparts(here)));
    p = inputParser; addParameter(p, 'Overwrite', false, @islogical); addParameter(p, 'Folder', fullfile(root,'M5','model')); parse(p, varargin{:});
    mdl = 'motor_and_drive'; folder = char(p.Results.Folder); file = fullfile(folder, [mdl '.slx']);
    if isfile(file) && ~p.Results.Overwrite, error('build:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', file); end
    if ~isfolder(folder), mkdir(folder); end
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system('simulink'); new_system(mdl);

    % what the shovel needs -> motors with their drives -> recorded signals
    drives = {'Hoist','hoist'; 'Crowd','crowd'};
    kinds  = {'motor, drive without heat correction','','without_heat_correction'; 'motor, drive with heat correction','_heat_corrected','with_heat_correction'};
    for a = 1:2
        y0 = 80 + 260*(a-1);
        src = add(mdl, 'simulink/Sources/From Workspace', [drives{a,1} ' torque and speed that the shovel needs'], [60 y0+75 230 y0+105], ...
            'VariableName',['settings.' drives{a,2} '_wanted'], 'SampleTime','0', 'Interpolate','on', 'OutputAfterFinalValue','Holding final value', 'ZeroCross','off');
        for b = 1:2
            y = y0 + 120*(b-1);
            h = add_motor_and_drive(mdl, [drives{a,1} ' ' kinds{b,1}], [400 y 560 y+60], ['settings.' kinds{b,3}]);
            w = add(mdl, 'simulink/Sinks/To Workspace', ['Record ' drives{a,2} strrep(kinds{b,2},'_',' ')], [720 y+15 880 y+45], 'VariableName',[drives{a,2} kinds{b,2}], ...
                'SampleTime','log_step', 'SaveFormat','Timeseries', 'MaxDataPoints','inf', 'ShowName','off');
            wire(mdl, port(src,'Outport',1), port(h,'Inport',1), 315); wire(mdl, port(h,'Outport',1), port(w,'Inport',1));
        end
    end
    area(mdl, 'What the shovel needs', [30 30 290 590], '[0.955, 0.965, 0.980]');
    area(mdl, 'Motors with their drives', [340 30 620 590], '[0.975, 0.965, 0.945]');
    area(mdl, 'Recorded signals, 1000 per second', [680 30 920 590], '[0.945, 0.975, 0.945]');

    set_param(mdl, 'SolverType','Fixed-step', 'Solver','ode4', 'FixedStep','2.5e-4', 'StopTime','stop_time');
    set_param(mdl, 'Description', ['Hoist and crowd motors with field-oriented drives, driven by saved runs of the rope and rack shovel. Built by ' ...
        'M5/scripts/which_motor_signals/build_motor_and_drive_model.m. The motor fits the nameplate, its inner values are invented. Do not edit by hand; rebuild.']);
    save_system(mdl, file); close_system(mdl, 0);

    list = {'build_motor_and_drive_model.m','drive_control.m','motor_field_change.m','motor_current_and_torque.m'};
    receipt = fullfile(folder, [mdl '_build_receipt.txt']); fid = fopen(receipt, 'w');
    fprintf(fid, 'Build receipt: motor_and_drive.slx (hoist and crowd motors with their drives)\nBuilt:   %s UTC\nMATLAB:  %s\n', ...
        char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss')), version);
    for k = 1:numel(list), fprintf(fid, 'Script:  M5/scripts/which_motor_signals/%s  MD5 %s\n', list{k}, file_md5(fullfile(here,list{k}))); end
    fprintf(fid, 'Output:  motor_and_drive.slx  MD5 %s\n', file_md5(file)); fclose(fid); type(receipt);
end

% =====================================================================================
function h = add_motor_and_drive(sys, name, pos, values)
% In: [torque needed; speed]. Out: current (2), voltage (2), torque value of the drive, true torque, speed, torque needed.
    [h, s] = box(sys, name, pos, '[0.93, 0.96, 0.99]');
    in = add(s, 'simulink/Sources/In1', 'Torque needed and speed', [40 93 70 107]);
    d  = add_drive(s, 'Drive', [250 60 390 180], values);
    m  = add_motor(s, 'Motor', [780 60 920 180], values);
    level(in,'Outport',1, port(d,'Inport',1)); level(m,'Inport',1, port(d,'Outport',1));
    sp = add(s, 'simulink/Signal Routing/Selector', 'Speed', [690 0 720 30], 'InputPortWidth','2', 'Indices','2'); level(sp,'Outport',1, port(m,'Inport',2));
    wire(s, port(in,'Outport',1), port(d,'Inport',1)); wire(s, port(d,'Outport',1), port(m,'Inport',1)); wire(s, port(sp,'Outport',1), port(m,'Inport',2));
    y = xy(port(in,'Outport',1), 2); g = tag(s, 'Goto', 'wanted', 110, y-60); branch(s, [90 y], port(g,'Inport',1));
    get_(s, port(sp,'Inport',1), 665, 'wanted');
    get_(s, port(d,'Inport',2), 230, 'current'); get_(s, port(d,'Inport',3), 230, 'torque');
    y = xy(port(d,'Outport',1), 2); g = tag(s, 'Goto', 'voltage', 440, y-60); branch(s, [420 y], port(g,'Inport',1));
    send(s, port(d,'Outport',2), 420, 'torque_value');
    send(s, port(m,'Outport',1), 960, 'current'); send(s, port(m,'Outport',2), 960, 'torque');
    sw = add(s, 'simulink/Signal Routing/Selector', 'Speed and torque needed', [1250 0 1280 30], 'InputPortWidth','2', 'Indices','[2 1]');
    mx = add(s, 'simulink/Signal Routing/Mux', 'Recorded', [1340 20 1345 220], 'Inputs','5', 'ShowName','off');
    names = {'current','voltage','torque_value','torque'}; for k = 1:4, get_(s, port(mx,'Inport',k), 1280, names{k}); end
    level(sw,'Outport',1, port(mx,'Inport',5)); wire(s, port(sw,'Outport',1), port(mx,'Inport',5)); get_(s, port(sw,'Inport',1), 1220, 'wanted');
    o = add(s, 'simulink/Sinks/Out1', 'Signals', [1410 113 1440 127]); level(o,'Inport',1, port(mx,'Outport',1)); wire(s, port(mx,'Outport',1), port(o,'Inport',1));
end

function h = add_drive(sys, name, pos, values)
% In: [torque needed; speed], current, true torque (for the speed control). Out: voltage, torque value of the drive.
    [h, s] = box(sys, name, pos, '[1.00, 0.95, 0.85]');
    f = add_function(s, 'Field-oriented control', [300 50 480 250], 'drive_control.m', {'memory','[5 1]'; 'wanted','[2 1]'; 'current','[2 1]'; 'torque','1'; 'values','[9 1]'});
    in = {'Torque needed and speed','Current','True torque'};
    for k = 1:3, i = add(s, 'simulink/Sources/In1', in{k}, [60 0 90 14]); level(i,'Outport',1, port(f,'Inport',k+1)); wire(s, port(i,'Outport',1), port(f,'Inport',k+1)); end
    get_(s, port(f,'Inport',1), 270, 'memory');
    c = add(s, 'simulink/Sources/Constant', 'Values', [60 0 270 24], 'Value',[values '(:)'], 'VectorParams1D','off', 'ShowName','off'); level(c,'Outport',1, port(f,'Inport',5)); wire(s, port(c,'Outport',1), port(f,'Inport',5));
    n = add(s, 'simulink/Continuous/Integrator', 'Memory of the drive', [560 0 590 34], 'InitialCondition','settings.drive_at_start(:)', 'IgnoreLimit','off');
    level(n,'Inport',1, port(f,'Outport',1)); wire(s, port(f,'Outport',1), port(n,'Inport',1)); send(s, port(n,'Outport',1), 640, 'memory');
    out = {'Voltage','Torque value of the drive'};
    for k = 1:2, o = add(s, 'simulink/Sinks/Out1', out{k}, [720 0 750 14]); level(o,'Inport',1, port(f,'Outport',k+1)); wire(s, port(f,'Outport',k+1), port(o,'Inport',1)); end
end

function h = add_motor(sys, name, pos, values)
% In: voltage, speed. Out: current, true torque.
    [h, s] = box(sys, name, pos, '[0.88, 0.94, 0.88]');
    f = add_function(s, 'Change of the magnetic field', [300 50 480 250], 'motor_field_change.m', {'voltage','[2 1]'; 'speed','1'; 'current','[2 1]'; 'field','[4 1]'; 'values','[9 1]'});
    in = {'Voltage','Speed'};
    for k = 1:2, i = add(s, 'simulink/Sources/In1', in{k}, [60 0 90 14]); level(i,'Outport',1, port(f,'Inport',k)); wire(s, port(i,'Outport',1), port(f,'Inport',k)); end
    get_(s, port(f,'Inport',3), 270, 'current'); get_(s, port(f,'Inport',4), 270, 'field');
    c = add(s, 'simulink/Sources/Constant', 'Values', [60 0 270 24], 'Value',[values '(:)'], 'VectorParams1D','off', 'ShowName','off'); level(c,'Outport',1, port(f,'Inport',5)); wire(s, port(c,'Outport',1), port(f,'Inport',5));
    n = add(s, 'simulink/Continuous/Integrator', 'Magnetic field', [560 0 590 34], 'InitialCondition','settings.field_at_start(:)', 'IgnoreLimit','off');
    level(n,'Inport',1, port(f,'Outport',1)); wire(s, port(f,'Outport',1), port(n,'Inport',1));
    q = add_function(s, 'Current and torque', [760 80 920 220], 'motor_current_and_torque.m', {'field','[4 1]'; 'values','[9 1]'});
    level(q,'Inport',1, port(n,'Outport',1)); wire(s, port(n,'Outport',1), port(q,'Inport',1));
    y = xy(port(n,'Outport',1), 2); g = tag(s, 'Goto', 'field', 660, y-60); branch(s, [630 y], port(g,'Inport',1));
    c = add(s, 'simulink/Sources/Constant', 'Values again', [540 0 735 24], 'Value',[values '(:)'], 'VectorParams1D','off', 'ShowName','off'); level(c,'Outport',1, port(q,'Inport',2)); wire(s, port(c,'Outport',1), port(q,'Inport',2));
    out = {'Current','True torque'};
    for k = 1:2, o = add(s, 'simulink/Sinks/Out1', out{k}, [1090 0 1120 14]); level(o,'Inport',1, port(q,'Outport',k)); wire(s, port(q,'Outport',k), port(o,'Inport',1)); end
    y = xy(port(q,'Outport',1), 2); g = tag(s, 'Goto', 'current', 980, y-60); branch(s, [950 y], port(g,'Inport',1));
end

function h = add_function(sys, name, pos, file, sizes)
% MATLAB Function block that holds the text of a committed file. The sizes of its inputs are written down, because the loops cannot tell them.
    h = add(sys, 'simulink/User-Defined Functions/MATLAB Function', name, pos);
    c = get_param(h, 'MATLABFunctionConfiguration'); c.FunctionScript = fileread(fullfile(fileparts(mfilename('fullpath')), file));
    ch = find(sfroot, '-isa','Stateflow.EMChart', 'Path',getfullname(h));
    for k = 1:size(sizes,1), d = find(ch, '-isa','Stateflow.Data', 'Name',sizes{k,1}); d.Props.Array.Size = sizes{k,2}; end
end

% ---- drawing helpers, copied from M2/scripts/rope_rack_shovel/build_rope_rack_shovel_model.m
function h = add(s, src, name, pos, varargin)
    if isnumeric(s), s = getfullname(s); end
    h = add_block(src, [s '/' name], 'Position',pos, varargin{:});
end
function [h, s] = box(sys, name, pos, color)
% Empty subsystem.
    h = add(sys, 'simulink/Ports & Subsystems/Subsystem', name, pos, 'BackgroundColor',color);
    s = getfullname(h); Simulink.SubSystem.deleteContents(s); set_param(h, 'ContentPreviewEnabled','off');   % after emptying, which switches it on
end
function h = tag(s, kind, name, x, y)
% Name tag with its port at height y. Goto sends, From receives.
    k = 1; while getSimulinkBlockHandle(sprintf('%s/%s %s %d', s, kind, name, k)) > 0, k = k + 1; end
    h = add(s, ['simulink/Signal Routing/' kind], sprintf('%s %s %d', kind, name, k), [x y-9 x+110 y+9], 'GotoTag',name, 'ShowName','off');
end
function send(s, p, x, name)
    g = tag(s, 'Goto', name, x, xy(p,2)); wire(s, p, port(g,'Inport',1));
end
function get_(s, p, x_end, name)
    f = tag(s, 'From', name, x_end-110, xy(p,2)); wire(s, port(f,'Outport',1), p);
end
function level(h, kind, k, to)
% Move a block up or down until its port has the height of another port.
    p = get_param(h, 'Position'); dy = xy(to,2) - xy(port(h,kind,k),2); set_param(h, 'Position', p + [0 dy 0 dy]);
end
function v = xy(p, i)
    v = get_param(p, 'Position'); if nargin > 1, v = v(i); end
end
function wire(s, a, b, xv)
% Straight line, or one vertical step at x = xv.
    h = add_line(s, a, b, 'autorouting','off'); A = xy(a); B = xy(b);
    if nargin < 4, if A(2) == B(2), return; end, xv = round((A(1)+B(1))/2); end
    set_param(h, 'Points', [A; xv A(2); xv B(2); B]);
end
function branch(s, p, b)
% Signal branch from the point p of an existing line, vertical first.
    B = xy(b); add_line(s, [p; p(1) B(2); B]);
end
function area(s, name, pos, color)
    add_block('built-in/Area', [s '/' name], 'Position',pos, 'ForegroundColor',color, 'FontSize',13);
end
function p = port(h, kind, k)
    x = get_param(h,'PortHandles'); x = x.(kind); p = x(k);
end
function h = file_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)', 1, []));
end
