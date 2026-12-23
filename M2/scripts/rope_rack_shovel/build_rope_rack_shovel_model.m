function build_rope_rack_shovel_model(varargin)
%BUILD_ROPE_RACK_SHOVEL_MODEL  Build the shovel model that is driven by a hoist rope and a crowd rack.
%
%   Creates   M2/model/rope_rack_shovel.slx  and  M2/model/rope_rack_shovel_build_receipt.txt
%   Spec:     M2/experiments/09_rope_rack_plant/rev1/SPEC.md, section 7. No existing model is used or changed.
%
%   WHY: in every earlier model (M1 to M4) a motor turns the saddle joint directly. On a real rope shovel
%   the hoist rope pulls the dipper over the boom-point sheave and a pinion pushes a rack under the handle.
%   Here Simscape Multibody works out the rope path (tangent point, wrap) and the rack motion itself, so the
%   hand formulas of the estimator are tested against another geometry engine.
%
%   PARTS (four blocks inside "Shovel mechanics")
%     Handle and dipper   one rigid body on the saddle (turns) and the crowd slide (moves along the handle),
%                         friction as in M1
%     Hoist rope          drive inertia -> torsion spring and damper (rope stretch) -> drum -> cable ->
%                         sheave -> cable end on a pin at the bail
%     Crowd rack          pinion with the drive inertia on the shipper shaft, rack on the handle
%     Dipper load         force and moment at the bail, equal to the force at the contact point
%   Around it: drive references, one PID controller per drive with its losses, the load, and the log.
%
%   All numbers come from one workspace struct named "settings" (rope_rack_case_settings.m), set by the run
%   script with setVariable. The model workspace stays empty, so nothing can shadow it.
%   Directions: world x outward, y up, z towards the viewer. Drum: anticlockwise winds the rope in.
%   Pinion: clockwise pushes the handle out, so crowd travel = -pinion radius * pinion angle.
%   Masses the spec does not name: rim masses of 1 kg for the sheave and the drum and a 0.01 kg m^2 rope end
%   fitting. Simscape needs them; they change the rope force by less than 2 N.
%
%   USAGE (MATLAB Online):  build_rope_rack_shovel_model            ('Overwrite', true to rebuild)
%   NEXT:  run_rope_rack_shovel_experiment('BuildCheck', true)

    p = inputParser; addParameter(p, 'Overwrite', false, @islogical); parse(p, varargin{:});
    here = fileparts(mfilename('fullpath'));
    root = fileparts(fileparts(fileparts(here)));
    mdl  = 'rope_rack_shovel';
    file = fullfile(root, 'M2', 'model', [mdl '.slx']);
    receipt = fullfile(root, 'M2', 'model', [mdl '_build_receipt.txt']);
    if isfile(file) && ~p.Results.Overwrite
        error('build:exists', '%s exists. Pass ''Overwrite'', true to rebuild.', file);
    end
    if bdIsLoaded(mdl), close_system(mdl, 0); end
    load_system('sm_lib'); load_system('nesl_utility'); load_system('simulink');
    new_system(mdl);

    % =============================================================== top level
    % Main flow from left to right: what is wanted, the drives, the machine. Everything that is saved goes by
    % name tags to the area on the right, so that no line crosses the drawing.
    mech   = add_mechanics(mdl, 'Shovel mechanics', [1000 70 1220 490]);
    hoist  = add_controller(mdl, 'Hoist drive', [680 100 840 220], 'hoist', '[1 2]', 'rope_force_at_start');
    crowd  = add_controller(mdl, 'Crowd drive', [680 260 840 380], 'crowd', '[3 4]', 'crowd_force_at_start');
    level(hoist,'Outport',1, port(mech,'Inport',1)); level(crowd,'Outport',1, port(mech,'Inport',2));
    motion = add_function(mdl, 'Drive references', [230 130 410 290], ...
        [fileread(fullfile(here,'drive_references.m')) newline fileread(fullfile(here,'rope_geometry.m'))]);
    y = xy(port(mech,'Inport',3), 2);
    loadf  = add_function(mdl, 'Load at contact point', [230 y-80 410 y+80], fileread(fullfile(here,'load_at_contact_point.m')));
    clock  = add(mdl, 'simulink/Sources/Clock', 'Time', [90 195 120 225]);
    level(clock,'Outport',1, port(motion,'Inport',1));
    wire(mdl, port(clock,'Outport',1), port(motion,'Inport',1));
    branch(mdl, [200 xy(port(clock,'Outport',1),2)], port(loadf,'Inport',1));

    refs = mux(mdl, 'References', 470, outports(motion));
    y = xy(port(refs,'Outport',1), 2);
    wire(mdl, port(refs,'Outport',1), port(hoist,'Inport',1), 500);
    branch(mdl, [500 y], port(crowd,'Inport',1));
    y = xy(port(hoist,'Inport',1), 2);
    g = tag(mdl, 'Goto', 'references', 530, y-50); branch(mdl, [500 y], port(g,'Inport',1));

    % load: force and moment to the machine, all five signals to the log
    lgrp = mux(mdl, 'Load signals', 470, outports(loadf));
    y = xy(port(lgrp,'Outport',1), 2);
    fm = add(mdl, 'simulink/Signal Routing/Selector', 'Force and moment', [680 y-15 710 y+15], 'InputPortWidth','5', 'Indices','[1 2 3]');
    wire(mdl, port(lgrp,'Outport',1), port(fm,'Inport',1)); wire(mdl, port(fm,'Outport',1), port(mech,'Inport',3));
    g = tag(mdl, 'Goto', 'load', 530, y+50); branch(mdl, [500 y], port(g,'Inport',1));

    wire(mdl, port(hoist,'Outport',1), port(mech,'Inport',1)); wire(mdl, port(crowd,'Outport',1), port(mech,'Inport',2));

    % measured motion: to the controllers, to the load (handle angle) and to the log
    names = {'handle_motion','hoist_travel','crowd_travel','rope','rack_force'};
    for k = 1:5, send(mdl, port(mech,'Outport',k), 1270, names{k}); end
    send(mdl, port(hoist,'Outport',2), 870, 'hoist_force'); send(mdl, port(crowd,'Outport',2), 870, 'crowd_force');
    get_(mdl, port(hoist,'Inport',2), 640, 'hoist_travel');  get_(mdl, port(crowd,'Inport',2), 640, 'crowd_travel');
    y = xy(port(loadf,'Inport',2), 2);
    qa = add(mdl, 'simulink/Signal Routing/Selector', 'Handle angle', [150 y-15 180 y+15], 'InputPortWidth','6', 'Indices','1');
    wire(mdl, port(qa,'Outport',1), port(loadf,'Inport',2)); get_(mdl, port(qa,'Inport',1), 130, 'handle_motion');

    % log: one To Workspace block per group, 300 samples per second
    logs = {'handle_motion', {'handle_motion'}; 'hoist_drive', {'hoist_travel','hoist_force'}; ...
            'crowd_drive', {'crowd_travel','crowd_force'}; 'rope', {'rope'}; 'rack_force', {'rack_force'}; ...
            'load', {'load'}; 'references', {'references'}};
    y = 75;
    for k = 1:size(logs,1)
        n = numel(logs{k,2}); y = y + 25*(n-1);
        w = add(mdl, 'simulink/Sinks/To Workspace', ['Log ' strrep(logs{k,1},'_',' ')], [1670 y-15 1790 y+15], ...
            'VariableName',logs{k,1}, 'SampleTime','log_step', 'SaveFormat','Timeseries', 'MaxDataPoints','inf', 'ShowName','off');
        if n == 1
            get_(mdl, port(w,'Inport',1), 1590, logs{k,2}{1});
        else
            f = [tag(mdl,'From',logs{k,2}{1},1480,y-20) tag(mdl,'From',logs{k,2}{2},1480,y+20)];
            m = mux(mdl, [strrep(logs{k,1},'_',' ') ' group'], 1625, [port(f(1),'Outport',1) port(f(2),'Outport',1)]);
            wire(mdl, port(m,'Outport',1), port(w,'Inport',1));
        end
        y = y + 50 + 25*(n-1);
    end
    area(mdl, 'Shovel, drives and load', [10 10 1410 530], '[0.955, 0.965, 0.980]');
    area(mdl, 'Recorded signals, 300 per second', [1430 10 1820 530], '[0.945, 0.975, 0.945]');

    % =============================================================== solver and description
    set_param(mdl, 'Solver','ode15s', 'RelTol','1e-8', 'AbsTol','1e-9', 'MaxStep','1e-3', ...
        'StopTime','stop_time', 'OutputOption','RefineOutputTimes');
    % Simulink sees loops because the mechanics block also outputs accelerations. The fed-back travels, speeds
    % and angles are states and do not depend on the forces of the same instant, so the loops are not real.
    set_param(mdl, 'AlgebraicLoopMsg','none', 'SimMechanicsOpenEditorOnUpdate','off');
    hws = get_param(mdl, 'ModelWorkspace'); hws.clear;
    set_param(mdl, 'Description', ['Shovel front driven by a hoist rope and a crowd rack. Built by ' ...
        'M2/scripts/rope_rack_shovel/build_rope_rack_shovel_model.m for ' ...
        'M2/experiments/09_rope_rack_plant/rev1/SPEC.md. Several values are of another machine, estimates or ' ...
        'placeholders (SPEC section 6). Do not edit by hand; rebuild.']);
    save_system(mdl, file); close_system(mdl, 0);

    fid = fopen(receipt, 'w');
    fprintf(fid, 'Build receipt: rope_rack_shovel.slx (shovel driven by a hoist rope and a crowd rack)\n');
    fprintf(fid, 'Built:   %s UTC\n', char(datetime('now','TimeZone','UTC','Format','yyyy-MM-dd HH:mm:ss')));
    fprintf(fid, 'MATLAB:  %s\n', version);
    list = {'build_rope_rack_shovel_model.m','drive_references.m','rope_geometry.m','load_at_contact_point.m'};
    for k = 1:numel(list)
        fprintf(fid, 'Script:  M2/scripts/rope_rack_shovel/%s  MD5 %s\n', list{k}, file_md5(fullfile(here,list{k})));
    end
    fprintf(fid, 'Output:  M2/model/rope_rack_shovel.slx  MD5 %s\n', file_md5(file));
    fclose(fid);
    type(receipt);
end

% =====================================================================================
function h = add_mechanics(mdl, name, pos)
% The machine itself. Inports: hoist force and crowd force after losses [N], load [Fx Fy Mz].
% Outports: handle motion [q3 rate acc d4 rate acc]; hoist and crowd travel [travel rate acc];
%           rope [drum travel, drum speed, pull on the bail along and normal to the handle]; rack force.
    [h, s] = box(mdl, name, pos);
    names = {'Hoist force','Crowd force','Load'}; in = zeros(1,3);
    for k = 1:3, in(k) = add(s, 'simulink/Sources/In1', names{k}, [650 100*k 680 100*k+14]); end
    names = {'Handle motion','Hoist travel','Crowd travel','Rope','Rack force'}; out = zeros(1,5);
    for k = 1:5, out(k) = add(s, 'simulink/Sinks/Out1', names{k}, [1070 100*k 1100 100*k+14]); end

    body  = add_handle(s,     'Handle and dipper', [300 260 480 440]);
    rope  = add_hoist_rope(s, 'Hoist rope',        [780  60 980 220]);
    load_ = add_load(s,       'Dipper load',       [780 290 980 390]);
    rack  = add_crowd_rack(s, 'Crowd rack',        [780 460 980 620]);
    level(load_,'LConn',1, port(body,'RConn',1));

    % world frame, gravity and solver
    world = sm(s, 'World Frame', 'World', [60 200 100 240]);
    grav = sm(s, 'Mechanism Configuration', 'Gravity', [60 200 100 240], 'UniformGravity','Constant', ...
        'GravityVector','[0 -settings.gravity 0]', 'GravityVectorUnits','m/s^2');
    solv = add(s, sprintf('nesl_utility/Solver\nConfiguration'), 'Solver', [60 200 100 240]);
    W = port(world,'RConn',1); y = xy(port(body,'LConn',1), 2);
    level(world,'RConn',1, y); level(grav,'RConn',1, y+80); level(solv,'RConn',1, y+160);
    wire(s, W, port(body,'LConn',1));
    tap(s, port(grav,'RConn',1), W, [150 y]); tap(s, port(solv,'RConn',1), port(grav,'RConn',1), [150 y+80]);
    tap(s, port(rope,'LConn',1), W, [220 y]); tap(s, port(rack,'LConn',2), W, [220 y]);

    % the bail carries the rope end and the load; the handle carries the rack
    B = port(body,'RConn',1); wire(s, B, port(load_,'LConn',1)); tap(s, port(rope,'LConn',2), B, [600 xy(B,2)]);
    wire(s, port(body,'RConn',2), port(rack,'LConn',1), 600);

    to = {rope, rack, load_};
    for k = 1:3, level(in(k),'Outport',1, port(to{k},'Inport',1)); wire(s, port(in(k),'Outport',1), port(to{k},'Inport',1)); end
    from = {body,1; rope,1; rack,1; rope,2; rack,2};
    set_param(out(1), 'Position', [530 100 560 114]);
    for k = 1:5, p = port(from{k,1},'Outport',from{k,2}); level(out(k),'Inport',1, p); wire(s, p, port(out(k),'Inport',1)); end
end

function h = add_handle(sys, name, pos)
% Saddle, then crowd slide. After "Handle axis" the frame has z along the handle, y normal to it (up) and
% x parallel to the world z axis but opposite.
    [h, s] = box(sys, name, pos);
    world = frame(s, 'World', 'Left', [40 200 70 214]);
    bailp = frame(s, 'Bail', 'Right', [1150 160 1180 174]); handle = frame(s, 'Handle', 'Right', [1150 100 1180 114]);
    out = add(s, 'simulink/Sinks/Out1', 'Handle motion', [1150 250 1180 264]);

    saddle = joint(s, 'Revolute Joint', 'Saddle', [220 160 300 360], 'settings.q3_mid', ...
        'DampingCoefficient','settings.saddle_damping', 'DampingCoefficientUnits','N*m/(rad/s)', 'TorqueActuationMode','InputTorque');
    axis_ = sm(s, 'Rigid Transform', 'Handle axis', [470 170 510 200], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','+Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    slide = joint(s, 'Prismatic Joint', 'Crowd slide', [620 135 700 335], 'settings.d4_mid', ...
        'DampingCoefficient','settings.crowd_damping', 'DampingCoefficientUnits','N/(m/s)', 'TorqueActuationMode','InputTorque');
    level(world,'Frame',1, port(saddle,'LConn',1)); level(axis_,'LConn',1, port(saddle,'RConn',1)); level(slide,'LConn',1, port(axis_,'RConn',1));
    wire(s, port(world,'Frame',1), port(saddle,'LConn',1)); wire(s, port(saddle,'RConn',1), port(axis_,'LConn',1));
    wire(s, port(axis_,'RConn',1), port(slide,'LConn',1));

    H = port(slide,'RConn',1); y = xy(H,2);
    body = sm(s, 'Brick Solid', 'Rigid body', [1020 y-140 1070 y-90], ...
        'BrickDimensions','[0.4 0.8 9]', 'BrickDimensionsUnits','m', 'InertiaType','Custom', ...
        'Mass','settings.dipper_mass', 'MassUnits','kg', ...
        'CenterOfMass','[0 settings.mass_height settings.mass_along]', 'CenterOfMassUnits','m', ...
        'MomentsOfInertia','settings.dipper_inertia*[1 1 1]', 'MomentsOfInertiaUnits','kg*m^2', ...
        'ProductsOfInertia','[0 0 0]', 'ProductsOfInertiaUnits','kg*m^2', 'Orientation','left');
    bail = sm(s, 'Rigid Transform', 'Bail position', [1000 y-15 1040 y+15], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[0 settings.bail_height settings.bail_along]', 'TranslationCartesianOffsetUnits','m');
    level(bail,'LConn',1, y); level(bailp,'Frame',1, port(bail,'RConn',1)); level(handle,'Frame',1, y-50);
    wire(s, H, port(bail,'LConn',1)); wire(s, port(bail,'RConn',1), port(bailp,'Frame',1));
    tap(s, port(body,'RConn',1), H, [910 y]); tap(s, port(handle,'Frame',1), H, [950 y]);

    friction(s, saddle, 'Saddle friction', 'settings.saddle_friction', 'rad/s', 'N*m');
    friction(s, slide,  'Crowd friction',  'settings.crowd_friction',  'm/s',   'N');
    q = mux(s, 'Saddle motion', 410, sense(s, saddle, 2:4, 350, {'rad','rad/s','rad/s^2'}));
    send(s, port(q,'Outport',1), 440, 'saddle_motion');
    d = mux(s, 'Crowd motion',  810, sense(s, slide,  2:4, 750, {'m','m/s','m/s^2'}));
    y = xy(port(d,'Outport',1), 2);
    m = mux(s, 'Handle motion group', 1100, [y-50 y]);
    wire(s, port(d,'Outport',1), port(m,'Inport',2)); get_(s, port(m,'Inport',1), 1060, 'saddle_motion');
    level(out,'Inport',1, port(m,'Outport',1)); wire(s, port(m,'Outport',1), port(out,'Inport',1));
end

function h = add_load(sys, name, pos)
% Load [Fx Fy Mz] of the contact point, moved to the bail: force and moment in world directions.
    [h, s] = box(sys, name, pos);
    in = add(s, 'simulink/Sources/In1', 'Load', [40 153 70 167]);
    bail = frame(s, 'Bail', 'Left', [620 153 650 167]); set_param(bail, 'Orientation','left');
    ext = sm(s, 'External Force and Torque', 'Load at the bail', [460 100 520 220], ...
        'EnableForce','on', 'ForceResolutionFrame','World', 'EnableTorque','on', 'TorqueResolutionFrame','World');
    level(bail,'Frame',1, port(ext,'RConn',1)); wire(s, port(ext,'RConn',1), port(bail,'Frame',1));
    names = {'Force in x and y','Moment about z'}; pick = {'[1 0 0; 0 1 0; 0 0 0]','[0 0 0; 0 0 0; 0 0 1]'}; unit = {'N','N*m'};
    level(in,'Outport',1, mean([xy(port(ext,'LConn',1),2) xy(port(ext,'LConn',2),2)]));
    for k = 1:2
        g = add(s, 'simulink/Math Operations/Gain', names{k}, [180 100 280 130], 'Gain',pick{k}, 'Multiplication','Matrix(K*u) (u vector)');
        c = to_ps(s, [names{k} ' in'], [360 100 390 116], unit{k});
        level(c,'RConn',1, port(ext,'LConn',k)); level(g,'Outport',1, port(c,'Inport',1));
        wire(s, port(in,'Outport',1), port(g,'Inport',1), 120); wire(s, port(g,'Outport',1), port(c,'Inport',1));
        wire(s, port(c,'RConn',1), port(ext,'LConn',k));
    end
end

function h = add_hoist_rope(sys, name, pos)
% From top to bottom: rope end on the bail, sheave on the boom point, drum with the hoist drive.
    [h, s] = box(sys, name, pos);
    in = add(s, 'simulink/Sources/In1', 'Hoist force', [40 680 70 694]);
    world = frame(s, 'World', 'Left', [40 330 70 344]); bail = frame(s, 'Bail', 'Left', [40 133 70 147]);
    o1 = add(s, 'simulink/Sinks/Out1', 'Hoist travel', [1430 760 1460 774]);
    o2 = add(s, 'simulink/Sinks/Out1', 'Rope', [1430 680 1460 694]);

    % the pin that carries the rope end is free to turn, so the end follows the rope
    axis_ = sm(s, 'Rigid Transform', 'Pin axis', [180 100 220 130], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','-Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    pin = joint(s, 'Revolute Joint', 'Bail pin', [400 80 480 200], 'settings.pin_angle_at_start', ...
        'PositionTargetPriority','Low', 'SensePosition','off', 'SenseVelocity','off', 'SenseAcceleration','off', ...
        'SenseTotalForce','on', 'CompositeWrenchDir','FollowerOnBase', 'CompositeWrenchFrame','BaseFrame');
    turn = sm(s, 'Rigid Transform', 'Rope direction', [620 90 660 120], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','+Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    rope_end = sm(s, 'Belt-Cable End', 'Rope end', [1200 80 1260 140]);
    tip = sm(s, 'Inertia', 'End fitting', [1200 20 1240 60], 'InertiaType','Custom', 'Mass','1e-3', 'MassUnits','kg', ...
        'CenterOfMass','[0 0 0]', 'MomentsOfInertia','settings.tip_inertia*[1 1 1]', 'MomentsOfInertiaUnits','kg*m^2');
    face_left(tip);
    level(axis_,'RConn',1, port(pin,'LConn',1)); level(bail,'Frame',1, port(axis_,'LConn',1));
    level(turn,'LConn',1, port(pin,'RConn',1)); level(rope_end,'LConn',1, port(turn,'RConn',1));
    wire(s, port(bail,'Frame',1), port(axis_,'LConn',1)); wire(s, port(axis_,'RConn',1), port(pin,'LConn',1));
    wire(s, port(pin,'RConn',1), port(turn,'LConn',1));
    E = port(turn,'RConn',1); wire(s, E, port(rope_end,'LConn',1)); tap(s, port(tip,'Frame',1), E, [1120 xy(E,2)]);

    % sheave
    boom = sm(s, 'Rigid Transform', 'Boom point', [180 320 220 350], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[settings.sheave_x settings.sheave_y 0]', 'TranslationCartesianOffsetUnits','m');
    bear = joint(s, 'Revolute Joint', 'Sheave bearing', [400 305 480 365], '0', 'PositionTargetPriority','Low', ...
        'SensePosition','off', 'SenseVelocity','off', 'SenseAcceleration','off');
    sheave = sm(s, 'Pulley', 'Rope on the sheave', [1200 305 1260 365], 'PitchRadius','settings.sheave_radius', 'PitchRadiusUnits','m');
    wheel = disc(s, 'Sheave', [1200 225 1250 275], 'settings.sheave_radius', '0.12', 'settings.idler_mass*settings.sheave_radius^2');
    level(world,'Frame',1, port(boom,'LConn',1)); level(bear,'LConn',1, port(boom,'RConn',1)); level(sheave,'LConn',1, port(bear,'RConn',1));
    W = port(world,'Frame',1); wire(s, W, port(boom,'LConn',1)); wire(s, port(boom,'RConn',1), port(bear,'LConn',1));
    F = port(bear,'RConn',1); wire(s, F, port(sheave,'LConn',1)); tap(s, port(wheel,'RConn',1), F, [1120 xy(F,2)]);

    % drive inertia, rope stretch, drum. The drum sits at the foot of the boom so that the rope runs along the
    % boom. Its place has no effect on the results: the drum side of the rope does not move.
    foot = sm(s, 'Rigid Transform', 'Drum shaft', [180 575 220 605], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset', ['[settings.sheave_x settings.sheave_y 0] + ((settings.sheave_radius - settings.drum_radius)' ...
        '*[-1 1 0] - settings.boom_rope*[1 1 0])/sqrt(2)'], 'TranslationCartesianOffsetUnits','m');
    shaft = joint(s, 'Revolute Joint', 'Hoist drive shaft', [400 540 480 740], '0', 'TorqueActuationMode','InputTorque');
    motor = disc(s, 'Hoist drive inertia', [570 445 620 495], '0.6*settings.drum_radius', '0.2', 'settings.hoist_drive_mass*settings.drum_radius^2');
    spring = joint(s, 'Revolute Joint', 'Rope stretch', [760 490 840 640], '0', 'SenseAcceleration','off', ...
        'SpringStiffness','settings.rope_stiffness*settings.drum_radius^2', 'SpringStiffnessUnits','N*m/rad', ...
        'DampingCoefficient','settings.rope_damping*settings.drum_radius^2', 'DampingCoefficientUnits','N*m/(rad/s)', ...
        'EquilibriumPosition','settings.rope_force_at_start/(settings.rope_stiffness*settings.drum_radius)', 'EquilibriumPositionUnits','rad');
    drum = disc(s, 'Drum', [1200 405 1250 455], 'settings.drum_radius', '0.6', 'settings.idler_mass*settings.drum_radius^2');
    spool = sm(s, 'Belt-Cable Spool', 'Rope on the drum', [1200 485 1260 545], 'PitchRadius','settings.drum_radius', 'PitchRadiusUnits','m');
    level(foot,'RConn',1, port(shaft,'LConn',1)); level(spring,'LConn',1, port(shaft,'RConn',1)); level(spool,'LConn',1, port(spring,'RConn',1));
    wire(s, port(foot,'RConn',1), port(shaft,'LConn',1)); tap(s, port(foot,'LConn',1), W, [120 xy(W,2)]);
    D = port(shaft,'RConn',1); wire(s, D, port(spring,'LConn',1)); tap(s, port(motor,'RConn',1), D, [530 xy(D,2)]);
    R = port(spring,'RConn',1); wire(s, R, port(spool,'LConn',1)); tap(s, port(drum,'RConn',1), R, [1120 xy(R,2)]);

    % the rope touches the sheave first at A (bail side), wraps anticlockwise and leaves at B (drum side)
    wire(s, port(sheave,'RConn',1), port(rope_end,'RConn',1), 1310);
    wire(s, port(sheave,'RConn',2), port(spool,'RConn',1), 1310);
    prop = sm(s, 'Belt-Cable Properties', 'Rope properties', [1370 410 1410 450]);
    B = port(sheave,'RConn',2); level(prop,'LConn',1, B); tap(s, port(prop,'LConn',1), B, [1310 xy(B,2)]);

    % force after losses -> torque on the drum shaft
    torque_in(s, in, 'Drum radius', 'settings.drum_radius', port(shaft,'LConn',2));

    % hoist travel; drum travel = hoist travel + stretch; pull on the bail in the handle frame
    a = mux(s, 'Hoist angle group', 600, sense(s, shaft, 2:4, 530, {'rad','rad/s','rad/s^2'}));
    A = port(a,'Outport',1); y = xy(A,2);
    b = mux(s, 'Stretch angle group', 950, sense(s, spring, 2:3, 880, {'rad','rad/s'}));
    sd = add(s, 'simulink/Signal Routing/Selector', 'Drive angle and speed', [850 y-15 880 y+15], 'InputPortWidth','3', 'Indices','[1 2]');
    su = add(s, 'simulink/Math Operations/Sum', 'Drum angle', [1010 y-10 1030 y+10], 'IconShape','round', 'Inputs','++|', 'ShowName','off');
    gd = add(s, 'simulink/Math Operations/Gain', 'Angle to drum travel', [1100 y-15 1150 y+15], 'Gain','settings.drum_radius');
    wire(s, A, port(sd,'Inport',1)); wire(s, port(sd,'Outport',1), port(su,'Inport',2)); wire(s, port(su,'Outport',1), port(gd,'Inport',1));
    corner(s, port(b,'Outport',1), port(su,'Inport',1));
    gh = add(s, 'simulink/Math Operations/Gain', 'Angle to hoist travel', [850 y+85 900 y+115], 'Gain','settings.drum_radius');
    branch(s, [640 y], port(gh,'Inport',1)); level(o1,'Inport',1, port(gh,'Outport',1)); wire(s, port(gh,'Outport',1), port(o1,'Inport',1));
    m = mux(s, 'Rope group', 1350, [y y+40]);
    wire(s, port(gd,'Outport',1), port(m,'Inport',1)); get_(s, port(m,'Inport',2), 1310, 'pull_on_bail');
    level(o2,'Inport',1, port(m,'Outport',1)); wire(s, port(m,'Outport',1), port(o2,'Inport',1));
    f = sense(s, pin, 2, 540, {'N'}); y = xy(f,2);
    sf = add(s, 'simulink/Signal Routing/Selector', 'Along and normal', [620 y-15 650 y+15], 'InputPortWidth','3', 'Indices','[1 2]');
    wire(s, f, port(sf,'Inport',1)); send(s, port(sf,'Outport',1), 700, 'pull_on_bail');
end

function h = add_crowd_rack(sys, name, pos)
% Pinion on the shipper shaft, rack on the handle at one pinion radius above it.
    [h, s] = box(sys, name, pos);
    in = add(s, 'simulink/Sources/In1', 'Crowd force', [40 300 70 314]);
    handle = frame(s, 'Handle', 'Left', [1030 150 1060 164]); set_param(handle, 'Orientation','left');
    world = frame(s, 'World', 'Left', [40 200 70 214]);
    o1 = add(s, 'simulink/Sinks/Out1', 'Crowd travel', [1030 280 1060 294]);
    o2 = add(s, 'simulink/Sinks/Out1', 'Rack force', [1030 210 1060 224]);
    shaft = joint(s, 'Revolute Joint', 'Crowd drive shaft', [400 160 480 360], '0', 'TorqueActuationMode','InputTorque');
    pinion = disc(s, 'Pinion and crowd drive inertia', [570 50 620 100], 'settings.pinion_radius', '0.3', 'settings.crowd_drive_mass*settings.pinion_radius^2');
    rk = sm(s, 'Rack and Pinion Constraint', 'Rack and pinion', [650 135 730 235], ...
        'PinionRadius','settings.pinion_radius', 'PinionRadiusUnits','m', 'SenseForce','on', ...
        'SensingForceTorqueDirection','BaseOnFollower', 'SensingForceTorqueResolutionFrame','FollowerFrame');
    % the rack frame must have y towards the pinion, so it is turned upside down (its z points to the shaft end);
    % the shift along the handle makes the teeth mesh with the pinion angle at zero at the start
    rp = sm(s, 'Rigid Transform', 'Rack line', [830 145 870 175], 'RotationMethod','StandardAxis', ...
        'RotationStandardAxis','+X', 'RotationAngle','180', 'RotationAngleUnits','deg', 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[0 settings.pinion_radius settings.pinion_radius*(settings.q3_mid + pi) - settings.d4_mid]', ...
        'TranslationCartesianOffsetUnits','m', 'Orientation','left');
    level(world,'Frame',1, port(shaft,'LConn',1)); level(rk,'LConn',1, port(shaft,'RConn',1));
    level(rp,'RConn',1, port(rk,'RConn',1)); level(handle,'Frame',1, port(rp,'LConn',1));
    wire(s, port(world,'Frame',1), port(shaft,'LConn',1));
    S = port(shaft,'RConn',1); wire(s, S, port(rk,'LConn',1)); tap(s, port(pinion,'RConn',1), S, [530 xy(S,2)]);
    wire(s, port(rk,'RConn',1), port(rp,'RConn',1)); wire(s, port(rp,'LConn',1), port(handle,'Frame',1));

    torque_in(s, in, 'Minus pinion radius', '-settings.pinion_radius', port(shaft,'LConn',2));
    a = mux(s, 'Pinion angle group', 600, sense(s, shaft, 2:4, 530, {'rad','rad/s','rad/s^2'})); A = port(a,'Outport',1); y = xy(A,2);
    g = add(s, 'simulink/Math Operations/Gain', 'Angle to crowd travel', [830 y-15 880 y+15], 'Gain','-settings.pinion_radius');
    wire(s, A, port(g,'Inport',1)); level(o1,'Inport',1, port(g,'Outport',1)); wire(s, port(g,'Outport',1), port(o1,'Inport',1));
    f = sense(s, rk, 2, 770, {'N'}); y = xy(f,2);
    sr = add(s, 'simulink/Signal Routing/Selector', 'Along the rack', [850 y-12 880 y+12], 'InputPortWidth','3', 'Indices','3', 'ShowName','off');
    gr = add(s, 'simulink/Math Operations/Gain', 'Outward is positive', [930 y-15 970 y+15], 'Gain','-1');
    wire(s, f, port(sr,'Inport',1)); wire(s, port(sr,'Outport',1), port(gr,'Inport',1));
    level(o2,'Inport',1, port(gr,'Outport',1)); wire(s, port(gr,'Outport',1), port(o2,'Inport',1));
end

function h = add_controller(mdl, name, pos, drive, wanted, start_field)
% PID on drive travel, started at the static force, followed by the drive losses:
%   commanded = start + Kp e + Kd de/dt + Ki int(e);  after losses = commanded - loss |commanded| tanh(speed/1e-3)
% Inports: all references [hoist travel, speed, crowd travel, speed]; measured [travel speed acceleration].
% Outports: force after losses; commanded force and force after losses, for the log.
    [h, s] = box(mdl, name, pos);
    in1 = add(s, 'simulink/Sources/In1', 'Wanted',   [30  88 60 102]);
    in2 = add(s, 'simulink/Sources/In1', 'Measured', [30 233 60 247]);
    o1 = add(s, 'simulink/Sinks/Out1', 'Force after losses', [1080 143 1110 157]);
    o2 = add(s, 'simulink/Sinks/Out1', 'Both forces', [1080 63 1110 77]);
    w  = add(s, 'simulink/Signal Routing/Selector', 'Travel and speed wanted', [110 80 140 110], 'InputPortWidth','4', 'Indices',wanted);
    v  = add(s, 'simulink/Signal Routing/Selector', 'Travel and speed', [110 225 140 255], 'InputPortWidth','3', 'Indices','[1 2]');
    e  = add(s, 'simulink/Math Operations/Sum', 'Error', [230 85 250 105], 'IconShape','round', 'Inputs','|+-', 'ShowName','off');
    d  = add(s, 'simulink/Signal Routing/Demux', 'Travel error, speed error', [300 45 305 145], 'Outputs','2', 'ShowName','off');
    it = add(s, 'simulink/Continuous/Integrator', 'Integral', [380 5 410 35], 'ShowName','off');
    ki = add(s, 'simulink/Math Operations/Gain', 'Ki', [450 5 500 35],    'Gain',['settings.' drive '_Ki']);
    kp = add(s, 'simulink/Math Operations/Gain', 'Kp', [450 55 500 85],   'Gain',['settings.' drive '_Kp']);
    kd = add(s, 'simulink/Math Operations/Gain', 'Kd', [450 105 500 135], 'Gain',['settings.' drive '_Kd']);
    c0 = add(s, 'simulink/Sources/Constant', 'Static force', [450 155 500 185], 'Value',['settings.' start_field]);
    su = add(s, 'simulink/Math Operations/Sum', 'Command', [590 -5 620 195], 'IconShape','rectangular', 'Inputs','++++');
    ab = add(s, 'simulink/Math Operations/Abs', 'Size', [700 235 730 265]);
    vs = add(s, 'simulink/Signal Routing/Selector', 'Speed', [300 285 330 315], 'InputPortWidth','2', 'Indices','2');
    gs = add(s, 'simulink/Math Operations/Gain', 'Speed scale', [400 285 450 315], 'Gain','1/settings.friction_speed');
    th = add(s, 'simulink/Math Operations/Trigonometric Function', 'Direction', [520 285 560 315], 'Operator','tanh');
    pr = add(s, 'simulink/Math Operations/Product', 'Size times direction', [790 225 820 325]);
    gl = add(s, 'simulink/Math Operations/Gain', 'Loss share', [870 260 920 290], 'Gain',['settings.' drive '_loss']);
    nt = add(s, 'simulink/Math Operations/Sum', 'After losses', [960 85 980 105], 'IconShape','round', 'Inputs','|+-', 'ShowName','off');
    mf = add(s, 'simulink/Signal Routing/Mux', 'Both forces group', [1040 20 1045 120], 'Inputs','2', 'ShowName','off');
    wire(s, port(in1,'Outport',1), port(w,'Inport',1)); wire(s, port(w,'Outport',1), port(e,'Inport',1));
    wire(s, port(in2,'Outport',1), port(v,'Inport',1)); corner(s, port(v,'Outport',1), port(e,'Inport',2));
    wire(s, port(e,'Outport',1), port(d,'Inport',1));
    wire(s, port(d,'Outport',1), port(kp,'Inport',1));  branch(s, [340 xy(port(d,'Outport',1),2)], port(it,'Inport',1));
    wire(s, port(d,'Outport',2), port(kd,'Inport',1));  wire(s, port(it,'Outport',1), port(ki,'Inport',1));
    b = [ki kp kd c0]; for k = 1:4, wire(s, port(b(k),'Outport',1), port(su,'Inport',k)); end
    C = port(su,'Outport',1); y = xy(C,2);
    wire(s, C, port(nt,'Inport',1)); branch(s, [660 y], port(ab,'Inport',1)); branch(s, [660 y], port(mf,'Inport',1));
    branch(s, [200 xy(port(v,'Outport',1),2)], port(vs,'Inport',1)); wire(s, port(vs,'Outport',1), port(gs,'Inport',1));
    wire(s, port(gs,'Outport',1), port(th,'Inport',1)); wire(s, port(th,'Outport',1), port(pr,'Inport',2));
    wire(s, port(ab,'Outport',1), port(pr,'Inport',1)); wire(s, port(pr,'Outport',1), port(gl,'Inport',1));
    corner(s, port(gl,'Outport',1), port(nt,'Inport',2));
    wire(s, port(nt,'Outport',1), port(mf,'Inport',2)); branch(s, [1010 xy(port(nt,'Outport',1),2)], port(o1,'Inport',1));
    wire(s, port(mf,'Outport',1), port(o2,'Inport',1));
end

function h = add_function(sys, name, pos, txt)
% MATLAB Function block holding the text of a committed script; "settings" is a parameter, not an input.
    h = add(sys, 'simulink/User-Defined Functions/MATLAB Function', name, pos);
    c = get_param(h, 'MATLABFunctionConfiguration');
    c.FunctionScript = txt;
    ch = find(sfroot, '-isa','Stateflow.EMChart', 'Path',getfullname(h));
    d = find(ch, '-isa','Stateflow.Data', 'Name','settings');
    d.Scope = 'Parameter'; d.Tunable = false;
end

function h = joint(s, kind, name, pos, start, varargin)
% Joint with a start position (radians or metres) and zero start speed. Later options overrule the defaults.
    u = 'rad'; uv = 'rad/s'; if startsWith(kind,'Prismatic'), u = 'm'; uv = 'm/s'; end
    h = sm(s, kind, name, pos, 'PositionTargetSpecify','on', 'PositionTargetPriority','High', ...
        'PositionTargetValue',start, 'PositionTargetValueUnits',u, 'SensePosition','on', 'SenseVelocity','on', 'SenseAcceleration','on');
    for k = 1:2:numel(varargin), set_param(h, varargin{k}, varargin{k+1}); end
    p = get_param(h, 'PositionTargetPriority');
    if strcmp(p,'High')
        set_param(h, 'VelocityTargetSpecify','on', 'VelocityTargetPriority','High', 'VelocityTargetValue','0', 'VelocityTargetValueUnits',uv);
    end
end

function h = disc(s, name, pos, radius, thickness, inertia)
% Drawn as a cylinder. Its mass sits on a fixed shaft and does not matter; the inertia about the shaft does.
    h = sm(s, 'Cylindrical Solid', name, pos, 'CylinderRadius',radius, 'CylinderRadiusUnits','m', ...
        'CylinderLength',thickness, 'CylinderLengthUnits','m', 'InertiaType','Custom', 'Mass','1', 'MassUnits','kg', ...
        'CenterOfMass','[0 0 0]', 'MomentsOfInertia',['(' inertia ')*[1 1 1]'], 'MomentsOfInertiaUnits','kg*m^2', 'Orientation','left');
end

function friction(sys, j, name, size_, unit_in, unit_out)
% M1 friction under its joint: -size*tanh(speed/1e-3). The viscous part is the damping of the joint.
    p = get_param(j, 'Position');
    [h, s] = box(sys, name, [p(1) p(4)+60 p(3) p(4)+100]);
    a = frame(s, 'Speed', 'Right', [40 53 70 67]); set_param(a, 'Orientation','right');
    b = frame(s, 'Friction', 'Left', [620 53 650 67]); set_param(b, 'Orientation','left');
    v = from_ps(s, 'Speed out', [120 52 150 68], unit_in);
    g = add(s, 'simulink/Math Operations/Gain', 'Speed scale', [210 45 260 75], 'Gain','1/settings.friction_speed');
    t = add(s, 'simulink/Math Operations/Trigonometric Function', 'Direction', [320 45 360 75], 'Operator','tanh');
    f = add(s, 'simulink/Math Operations/Gain', 'Size', [420 45 470 75], 'Gain',['-' size_]);
    c = to_ps(s, 'Friction in', [530 52 560 68], unit_out);
    wire(s, port(a,'Frame',1), port(v,'LConn',1)); wire(s, port(v,'Outport',1), port(g,'Inport',1)); wire(s, port(g,'Outport',1), port(t,'Inport',1));
    wire(s, port(t,'Outport',1), port(f,'Inport',1)); wire(s, port(f,'Outport',1), port(c,'Inport',1)); wire(s, port(c,'RConn',1), port(b,'Frame',1));
    wire(sys, port(h,'LConn',1), port(j,'LConn',2), p(1)-20);
    x = xy(port(j,'RConn',3)); wire(sys, port(h,'RConn',1), port(j,'RConn',3), x(1)+20);
end

function torque_in(s, in, name, factor, to)
% Drive force -> gain -> torque input of a joint, in one straight row.
    g = add(s, 'simulink/Math Operations/Gain', name, [150 100 200 130], 'Gain',factor);
    c = to_ps(s, [name ' torque'], [290 100 320 116], 'N*m');
    level(c,'RConn',1, to); level(g,'Outport',1, port(c,'Inport',1)); level(in,'Outport',1, port(g,'Inport',1));
    wire(s, port(in,'Outport',1), port(g,'Inport',1)); wire(s, port(g,'Outport',1), port(c,'Inport',1)); wire(s, port(c,'RConn',1), to);
end

function p = sense(s, j, ports, x, units)
% One converter to Simulink beside each sensing port of a joint; returns their outports.
    p = zeros(1, numel(ports));
    for k = 1:numel(ports)
        c = from_ps(s, sprintf('%s out %d', get_param(j,'Name'), k), [x 100 x+30 116], units{k});
        level(c,'LConn',1, port(j,'RConn',ports(k))); wire(s, port(j,'RConn',ports(k)), port(c,'LConn',1)); p(k) = port(c,'Outport',1);
    end
end

function h = to_ps(s, name, pos, unit)
    h = add(s, sprintf('nesl_utility/Simulink-PS\nConverter'), name, pos, 'Unit',unit, 'FilteringAndDerivatives','zero', 'ShowName','off');
end
function h = from_ps(s, name, pos, unit)
    h = add(s, sprintf('nesl_utility/PS-Simulink\nConverter'), name, pos, 'Unit',unit, 'ShowName','off');
end

function h = sm(s, kind, name, pos, varargin)
% Add a Simscape Multibody block by its library name (line breaks in library names are ignored).
    persistent paths names
    if isempty(paths)
        paths = find_system('sm_lib', 'LookUnderMasks','all', 'FollowLinks','on', 'Type','Block');
        names = strrep(get_param(paths,'Name'), newline, ' ');
    end
    k = find(strcmp(names, kind), 1);
    if isempty(k), error('build:library', 'No block "%s" in the Simscape Multibody library.', kind); end
    h = add(s, paths{k}, name, pos);
    for i = 1:2:numel(varargin), set_param(h, varargin{i}, varargin{i+1}); end
end

function h = add(s, src, name, pos, varargin)
    if isnumeric(s), s = getfullname(s); end
    h = add_block(src, [s '/' name], 'Position',pos, varargin{:});
end
function [h, s] = box(sys, name, pos)
% Empty subsystem.
    h = add(sys, 'simulink/Ports & Subsystems/Subsystem', name, pos, 'BackgroundColor','[0.93, 0.96, 0.99]');
    s = getfullname(h); Simulink.SubSystem.deleteContents(s);
end
function h = frame(s, name, side, pos)
% Mechanical or signal connection port of a subsystem, on its left or right side.
    h = add(s, 'nesl_utility/Connection Port', name, pos, 'Side',side);
    if strcmp(side,'Right'), set_param(h, 'Orientation','left'); end
end
function face_left(h)
    if count_ports(h,'LConn') == 0, set_param(h, 'Orientation','left'); end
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
function h = mux(s, name, x, from)
% Mux whose inputs are level with the given outports (connected) or heights (not connected).
    ports = all(ishandle(from)); y = from; if ports, y = arrayfun(@(p) xy(p,2), from); end
    n = numel(y); d = y(2) - y(1);
    h = add(s, 'simulink/Signal Routing/Mux', name, [x y(1)-d/2 x+5 y(end)+d/2], 'Inputs',num2str(n), 'ShowName','off');
    if ports, for k = 1:n, wire(s, from(k), port(h,'Inport',k)); end, end
end
function level(h, kind, k, to)
% Move a block up or down until its port has the height of another port (or a given height).
    if ishandle(to), to = xy(to,2); end
    p = get_param(h, 'Position'); dy = to - xy(port(h,kind,k),2); set_param(h, 'Position', p + [0 dy 0 dy]);
end
function p = outports(h)
    x = get_param(h,'PortHandles'); p = x.Outport;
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
function corner(s, a, b)
% Horizontal from a, then vertical into b.
    A = xy(a); B = xy(b); h = add_line(s, a, b, 'autorouting','off'); set_param(h, 'Points', [A; B(1) A(2); B]);
end
function branch(s, p, b)
% Signal branch from the point p of an existing line, vertical first.
    B = xy(b); add_line(s, [p; p(1) B(2); B]);
end
function tap(s, a, b, node)
% Physical connection from port a that joins the line of port b at the point node.
    h = add_line(s, a, b, 'autorouting','off'); A = xy(a);
    if A(2) == node(2), set_param(h, 'Points', [A; node]); else, set_param(h, 'Points', [A; node(1) A(2); node]); end
end
function area(s, name, pos, color)
    add_block('built-in/Area', [s '/' name], 'Position',pos, 'ForegroundColor',color, 'FontSize',13);
end
function p = port(h, kind, k)
% Port handle; kind 'Frame' is the only connection port of a block, on whichever side it is.
    if strcmp(kind,'Frame'), kind = 'LConn'; if count_ports(h,'LConn') == 0, kind = 'RConn'; end, end
    x = get_param(h,'PortHandles'); x = x.(kind); p = x(k);
end
function n = count_ports(h, kind)
    x = get_param(h,'PortHandles'); n = numel(x.(kind));
end

function h = file_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)', 1, []));
end
