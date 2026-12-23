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
%   PARTS (subsystem "Shovel mechanics")
%     Handle and dipper   one rigid body on the saddle (turns) and the crowd slide (moves along the handle),
%                         friction as in M1
%     Hoist               drive inertia -> torsion spring and damper (rope stretch) -> drum -> cable ->
%                         sheave -> cable end on a pin at the bail
%     Crowd               pinion with the drive inertia on the shipper shaft, rack on the handle
%     Load                force and moment at the bail, equal to the force at the contact point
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
    clock  = add(mdl, 'simulink/Sources/Clock', 'Time', [40 215 70 245]);
    motion = add_function(mdl, 'Drive references', [150 90 330 210], ...
        [fileread(fullfile(here,'drive_references.m')) newline fileread(fullfile(here,'rope_geometry.m'))]);
    loadf  = add_function(mdl, 'Load at contact point', [150 420 330 560], ...
        fileread(fullfile(here,'load_at_contact_point.m')));
    hoist  = add_controller(mdl, 'Hoist drive', [430 80 560 180], 'hoist', 'rope_force_at_start');
    crowd  = add_controller(mdl, 'Crowd drive', [430 240 560 340], 'crowd', 'crowd_force_at_start');
    fmux   = add(mdl, 'simulink/Signal Routing/Mux', 'Force and moment at the bail', [430 420 435 500], 'Inputs','3');
    mech   = add_mechanics(mdl, 'Shovel mechanics', [680 80 880 500]);

    line_(mdl, clock,1, motion,1);  line_(mdl, clock,1, loadf,1);
    line_(mdl, motion,1, hoist,1);  line_(mdl, motion,2, hoist,2);
    line_(mdl, motion,3, crowd,1);  line_(mdl, motion,4, crowd,2);
    line_(mdl, hoist,2, mech,1);    line_(mdl, crowd,2, mech,2);
    for k = 1:3, line_(mdl, loadf,k, fmux,k); end
    line_(mdl, fmux,1, mech,3);

    % feedback: drive travel and speed to the controllers, handle angle to the load
    hd = add(mdl, 'simulink/Signal Routing/Demux', 'Hoist travel', [980 150 985 210], 'Outputs','3');
    cd_ = add(mdl, 'simulink/Signal Routing/Demux', 'Crowd travel', [980 290 985 350], 'Outputs','3');
    qd = add(mdl, 'simulink/Signal Routing/Selector', 'Handle angle', [980 90 1010 120], ...
        'InputPortWidth','6', 'Indices','1');
    line_(mdl, mech,1, qd,1); line_(mdl, mech,2, hd,1); line_(mdl, mech,3, cd_,1);
    tags = {hd,1,hoist,3,'hoist_travel'; hd,2,hoist,4,'hoist_speed'; ...
            cd_,1,crowd,3,'crowd_travel'; cd_,2,crowd,4,'crowd_speed'; qd,1,loadf,2,'q3'};
    for k = 1:size(tags,1)
        ps = port(tags{k,1},'Outport',tags{k,2}); pd = port(tags{k,3},'Inport',tags{k,4});
        a = get_param(ps,'Position'); b = get_param(pd,'Position');
        g = add(mdl, 'simulink/Signal Routing/Goto', ['Send ' tags{k,5}], [a(1)+40 a(2)-8 a(1)+130 a(2)+8], 'GotoTag',tags{k,5});
        f = add(mdl, 'simulink/Signal Routing/From', ['Get ' tags{k,5}], [b(1)-95 b(2)-8 b(1)-20 b(2)+8], 'GotoTag',tags{k,5});
        set_param(g,'ShowName','off'); set_param(f,'ShowName','off');
        add_line(mdl, ps, port(g,'Inport',1)); add_line(mdl, port(f,'Outport',1), pd);
    end
    add_terminator(mdl, hd, 3); add_terminator(mdl, cd_, 3);

    % log: one To Workspace block per group, 300 samples per second
    logs = {'handle_motion', {mech,1}; 'hoist_drive', {mech,2; hoist,1; hoist,2}; ...
            'crowd_drive', {mech,3; crowd,1; crowd,2}; 'rope', {mech,4}; 'rack_force', {mech,5}; ...
            'load', {loadf,1; loadf,2; loadf,3; loadf,4; loadf,5}; ...
            'references', {motion,1; motion,2; motion,3; motion,4}};
    for k = 1:size(logs,1)
        y = 80 + 75*(k-1); src = logs{k,2}; n = size(src,1);
        w = add(mdl, 'simulink/Sinks/To Workspace', ['Log ' strrep(logs{k,1},'_',' ')], [1290 y 1400 y+30], ...
            'VariableName',logs{k,1}, 'SampleTime','log_step', 'SaveFormat','Timeseries', 'MaxDataPoints','inf');
        if n == 1
            line_(mdl, src{1,1},src{1,2}, w,1);
        else
            m = add(mdl, 'simulink/Signal Routing/Mux', [logs{k,1} ' group'], [1220 y-10 1225 y+40], 'Inputs',num2str(n));
            set_param(m,'ShowName','off');
            for j = 1:n, line_(mdl, src{j,1},src{j,2}, m,j); end
            line_(mdl, m,1, w,1);
        end
    end

    % =============================================================== solver and description
    set_param(mdl, 'Solver','ode15s', 'RelTol','1e-8', 'AbsTol','1e-9', 'MaxStep','1e-3', ...
        'StopTime','stop_time', 'OutputOption','RefineOutputTimes');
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
    h = add(mdl, 'simulink/Ports & Subsystems/Subsystem', name, pos);
    s = getfullname(h); Simulink.SubSystem.deleteContents(s);
    in = zeros(1,3); names = {'Hoist force','Crowd force','Load'};
    for k = 1:3, in(k) = add(s, 'simulink/Sources/In1', names{k}, [40 420*k-160 70 420*k-146]); end
    names = {'Handle motion','Hoist travel','Crowd travel','Rope','Rack force'}; out = zeros(1,5);
    for k = 1:5, out(k) = add(s, 'simulink/Sinks/Out1', names{k}, [1840 190*k 1870 190*k+14]); end

    % ---- world, gravity, solver
    world = sm(s, 'World Frame', 'World', [560 40 600 80]);
    mc = sm(s, 'Mechanism Configuration', 'Gravity', [660 40 700 80], 'UniformGravity','Constant', ...
        'GravityVector','[0 -settings.gravity 0]', 'GravityVectorUnits','m/s^2');
    sc = add(s, sprintf('nesl_utility/Solver\nConfiguration'), 'Solver', [760 40 800 80]);
    W = port(world,'RConn',1);
    join(s, W, port(mc,'RConn',1)); join(s, W, port(sc,'RConn',1));

    % ---- handle and dipper: saddle, then crowd slide. After "Handle axis" the frame has z along the
    %      handle, y normal to it (up) and x parallel to the world z axis but opposite.
    saddle = joint(s, 'Revolute Joint', 'Saddle', [560 1040 640 1140], 'settings.q3_mid', ...
        'DampingCoefficient','settings.saddle_damping', 'DampingCoefficientUnits','N*m/(rad/s)', 'TorqueActuationMode','InputTorque');
    axis_ = sm(s, 'Rigid Transform', 'Handle axis', [700 1040 740 1080], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','+Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    slide = joint(s, 'Prismatic Joint', 'Crowd slide', [800 1040 880 1140], 'settings.d4_mid', ...
        'DampingCoefficient','settings.crowd_damping', 'DampingCoefficientUnits','N/(m/s)', 'TorqueActuationMode','InputTorque');
    body = sm(s, 'Brick Solid', 'Handle and dipper', [960 960 1010 1010], ...
        'BrickDimensions','[0.4 0.8 9]', 'BrickDimensionsUnits','m', 'InertiaType','Custom', ...
        'Mass','settings.dipper_mass', 'MassUnits','kg', ...
        'CenterOfMass','[0 settings.mass_height settings.mass_along]', 'CenterOfMassUnits','m', ...
        'MomentsOfInertia','settings.dipper_inertia*[1 1 1]', 'MomentsOfInertiaUnits','kg*m^2', ...
        'ProductsOfInertia','[0 0 0]', 'ProductsOfInertiaUnits','kg*m^2');
    join(s, W, port(saddle,'LConn',1)); join(s, port(saddle,'RConn',1), port(axis_,'LConn',1));
    join(s, port(axis_,'RConn',1), port(slide,'LConn',1));
    H = port(slide,'RConn',1);
    join(s, H, port(body,'RConn',1));
    friction(s, saddle, 'Saddle friction', [560 1220], 'settings.saddle_friction', 'N*m');
    friction(s, slide,  'Crowd friction',  [800 1220], 'settings.crowd_friction', 'N');
    q = sense(s, saddle, 2:4, {'rad','rad/s','rad/s^2'}, 'q3', [1440 150]);
    d = sense(s, slide,  2:4, {'m','m/s','m/s^2'},       'd4', [1440 250]);
    m = add(s, 'simulink/Signal Routing/Mux', 'Handle motion group', [1740 150 1745 300], 'Inputs','6');
    for k = 1:3, line_(s, q(k),1, m,k); line_(s, d(k),1, m,k+3); end
    line_(s, m,1, out(1),1);

    % ---- bail, load, and the pin that carries the rope end (free to turn, so it follows the rope)
    bail = sm(s, 'Rigid Transform', 'Bail', [960 1060 1000 1100], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[0 settings.bail_height settings.bail_along]', 'TranslationCartesianOffsetUnits','m');
    join(s, H, port(bail,'LConn',1)); B = port(bail,'RConn',1);
    ext = sm(s, 'External Force and Torque', 'Load at the bail', [1060 1180 1110 1230], ...
        'EnableForce','on', 'ForceResolutionFrame','World', 'EnableTorque','on', 'TorqueResolutionFrame','World');
    join(s, B, port(ext,'RConn',1));
    dm = add(s, 'simulink/Signal Routing/Demux', 'Load parts', [130 1100 135 1200], 'Outputs','3');
    z  = add(s, 'simulink/Sources/Constant', 'Zero', [130 1240 160 1260], 'Value','0');
    mf = add(s, 'simulink/Signal Routing/Mux', 'Force', [240 1090 245 1150], 'Inputs','3');
    mt = add(s, 'simulink/Signal Routing/Mux', 'Moment', [240 1180 245 1240], 'Inputs','3');
    line_(s, in(3),1, dm,1); line_(s, dm,1, mf,1); line_(s, dm,2, mf,2); line_(s, z,1, mf,3);
    line_(s, z,1, mt,1); line_(s, z,1, mt,2); line_(s, dm,3, mt,3);
    cf = to_ps(s, 'Force in', [300 1110 330 1130], 'N');   line_(s, mf,1, cf,1);
    ct = to_ps(s, 'Moment in', [300 1200 330 1220], 'N*m'); line_(s, mt,1, ct,1);
    join(s, port(cf,'RConn',1), port(ext,'LConn',1)); join(s, port(ct,'RConn',1), port(ext,'LConn',2));

    level = sm(s, 'Rigid Transform', 'Pin axis', [1060 1060 1100 1100], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','-Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    pin = joint(s, 'Revolute Joint', 'Bail pin', [1160 1040 1240 1140], 'settings.pin_angle_at_start', ...
        'PositionTargetPriority','Low', 'SenseTotalForce','on', ...
        'CompositeWrenchDir','FollowerOnBase', 'CompositeWrenchFrame','BaseFrame');
    fit = sm(s, 'Rigid Transform', 'Rope direction', [1300 1040 1340 1080], ...
        'RotationMethod','StandardAxis', 'RotationStandardAxis','+Y', 'RotationAngle','90', 'RotationAngleUnits','deg');
    tip = sm(s, 'Inertia', 'End fitting', [1400 960 1440 1000], 'InertiaType','Custom', 'Mass','1e-3', 'MassUnits','kg', ...
        'CenterOfMass','[0 0 0]', 'MomentsOfInertia','settings.tip_inertia*[1 1 1]', 'MomentsOfInertiaUnits','kg*m^2');
    rope_end = sm(s, 'Belt-Cable End', 'Rope end', [1400 1040 1440 1080]);
    join(s, B, port(level,'LConn',1)); join(s, port(level,'RConn',1), port(pin,'LConn',1));
    join(s, port(pin,'RConn',1), port(fit,'LConn',1));
    E = port(fit,'RConn',1);
    join(s, E, frame_port(tip)); join(s, E, frame_port(rope_end));

    % ---- hoist: drive -> rope stretch -> drum -> cable -> sheave -> cable -> rope end
    % The drum sits at the foot of the boom so that the rope runs along the boom. Its place has no effect
    % on the results: the drum side of the rope does not move.
    shpos = sm(s, 'Rigid Transform', 'Boom point', [700 640 740 680], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[settings.sheave_x settings.sheave_y 0]', 'TranslationCartesianOffsetUnits','m');
    shj = joint(s, 'Revolute Joint', 'Sheave bearing', [800 640 880 700], '0', 'PositionTargetPriority','Low');
    shb = disc(s, 'Sheave', [960 580 1010 630], 'settings.sheave_radius', '0.12', 'settings.idler_mass*settings.sheave_radius^2');
    sheave = sm(s, 'Pulley', 'Rope on the sheave', [960 660 1020 720], 'PitchRadius','settings.sheave_radius', 'PitchRadiusUnits','m');
    join(s, W, port(shpos,'LConn',1)); join(s, port(shpos,'RConn',1), port(shj,'LConn',1));
    join(s, port(shj,'RConn',1), port(shb,'RConn',1)); join(s, port(shj,'RConn',1), frame_port(sheave));

    drpos = sm(s, 'Rigid Transform', 'Drum shaft', [480 300 520 340], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset', ['[settings.sheave_x settings.sheave_y 0] + ((settings.sheave_radius - settings.drum_radius)' ...
        '*[-1 1 0] - settings.boom_rope*[1 1 0])/sqrt(2)'], 'TranslationCartesianOffsetUnits','m');
    drv = joint(s, 'Revolute Joint', 'Hoist drive shaft', [560 300 640 400], '0', 'TorqueActuationMode','InputTorque');
    drb = disc(s, 'Hoist drive inertia', [700 230 750 280], '0.6*settings.drum_radius', '0.2', 'settings.hoist_drive_mass*settings.drum_radius^2');
    spr = joint(s, 'Revolute Joint', 'Rope stretch', [800 300 880 400], '0', ...
        'SpringStiffness','settings.rope_stiffness*settings.drum_radius^2', 'SpringStiffnessUnits','N*m/rad', ...
        'DampingCoefficient','settings.rope_damping*settings.drum_radius^2', 'DampingCoefficientUnits','N*m/(rad/s)', ...
        'EquilibriumPosition','settings.rope_force_at_start/(settings.rope_stiffness*settings.drum_radius)', 'EquilibriumPositionUnits','rad');
    dru = disc(s, 'Drum', [960 230 1010 280], 'settings.drum_radius', '0.6', 'settings.idler_mass*settings.drum_radius^2');
    spool = sm(s, 'Belt-Cable Spool', 'Rope on the drum', [960 310 1020 370], 'PitchRadius','settings.drum_radius', 'PitchRadiusUnits','m');
    prop  = sm(s, 'Belt-Cable Properties', 'Hoist rope', [1100 420 1140 460]);
    join(s, W, port(drpos,'LConn',1)); join(s, port(drpos,'RConn',1), port(drv,'LConn',1));
    D = port(drv,'RConn',1);
    join(s, D, port(drb,'RConn',1)); join(s, D, port(spr,'LConn',1));
    R = port(spr,'RConn',1);
    join(s, R, port(dru,'RConn',1)); join(s, R, frame_port(spool));
    % the rope touches the sheave first at A (bail side), wraps anticlockwise and leaves at B (drum side)
    join(s, cable_port(rope_end,1), cable_port(sheave,1));
    join(s, cable_port(sheave,2), cable_port(spool,1));
    join(s, cable_port(sheave,2), cable_port(prop,1));

    gt = add(s, 'simulink/Math Operations/Gain', 'Drum radius', [130 250 180 280], 'Gain','settings.drum_radius');
    ch = to_ps(s, 'Hoist torque in', [300 255 330 275], 'N*m');
    line_(s, in(1),1, gt,1); line_(s, gt,1, ch,1); join(s, port(ch,'RConn',1), port(drv,'LConn',2));
    a = sense(s, drv, 2:4, {'rad','rad/s','rad/s^2'}, 'hoist', [1440 400]);
    m = add(s, 'simulink/Signal Routing/Mux', 'Hoist angle group', [1580 400 1585 460], 'Inputs','3');
    for k = 1:3, line_(s, a(k),1, m,k); end
    g = add(s, 'simulink/Math Operations/Gain', 'Angle to hoist travel', [1640 415 1690 445], 'Gain','settings.drum_radius');
    line_(s, m,1, g,1); line_(s, g,1, out(2),1);

    % rope log: drum travel = drive travel + stretch joint; pull on the bail in the handle frame
    b = sense(s, spr, 2:3, {'rad','rad/s'}, 'stretch', [1440 700]);
    md = add(s, 'simulink/Signal Routing/Mux', 'Stretch angle group', [1580 700 1585 740], 'Inputs','2');
    for k = 1:2, line_(s, b(k),1, md,k); end
    sd = add(s, 'simulink/Signal Routing/Selector', 'Drive angle and speed', [1580 640 1610 670], 'InputPortWidth','3', 'Indices','[1 2]');
    su = add(s, 'simulink/Math Operations/Sum', 'Drum angle', [1640 690 1660 710], 'Inputs','++');
    gd = add(s, 'simulink/Math Operations/Gain', 'Angle to drum travel', [1690 685 1730 715], 'Gain','settings.drum_radius');
    line_(s, m,1, sd,1); line_(s, sd,1, su,1); line_(s, md,1, su,2); line_(s, su,1, gd,1);
    n = count_ports(pin,'RConn');
    fp = from_ps(s, 'Pull on the bail', [1440 780 1470 800], 'N'); join(s, port(pin,'RConn',n), port(fp,'LConn',1));
    sf = add(s, 'simulink/Signal Routing/Selector', 'Along and normal', [1580 775 1610 805], 'InputPortWidth','3', 'Indices','[1 2]');
    mr = add(s, 'simulink/Signal Routing/Mux', 'Rope group', [1770 740 1775 790], 'Inputs','2');
    line_(s, fp,1, sf,1); line_(s, gd,1, mr,1); line_(s, sf,1, mr,2); line_(s, mr,1, out(4),1);

    % ---- crowd: pinion on the shipper shaft, rack on the handle at one pinion radius above it
    pj = joint(s, 'Revolute Joint', 'Crowd drive shaft', [560 820 640 900], '0', 'TorqueActuationMode','InputTorque');
    pb = disc(s, 'Pinion and crowd drive inertia', [700 760 750 810], 'settings.pinion_radius', '0.3', 'settings.crowd_drive_mass*settings.pinion_radius^2');
    rp = sm(s, 'Rigid Transform', 'Rack line', [960 860 1000 900], 'TranslationMethod','Cartesian', ...
        'TranslationCartesianOffset','[0 settings.pinion_radius 0]', 'TranslationCartesianOffsetUnits','m');
    rk = sm(s, 'Rack and Pinion Constraint', 'Rack and pinion', [800 820 880 880], ...
        'PinionRadius','settings.pinion_radius', 'PinionRadiusUnits','m', 'SenseForce','on', ...
        'SensingForceTorqueDirection','BaseOnFollower', 'SensingForceTorqueResolutionFrame','FollowerFrame');
    join(s, W, port(pj,'LConn',1)); join(s, port(pj,'RConn',1), port(pb,'RConn',1));
    join(s, port(pj,'RConn',1), port(rk,'LConn',1)); join(s, H, port(rp,'LConn',1)); join(s, port(rp,'RConn',1), port(rk,'RConn',1));
    gp = add(s, 'simulink/Math Operations/Gain', 'Minus pinion radius', [130 670 180 700], 'Gain','-settings.pinion_radius');
    cp = to_ps(s, 'Crowd torque in', [300 675 330 695], 'N*m');
    line_(s, in(2),1, gp,1); line_(s, gp,1, cp,1); join(s, port(cp,'RConn',1), port(pj,'LConn',2));
    c = sense(s, pj, 2:4, {'rad','rad/s','rad/s^2'}, 'crowd', [1440 540]);
    m = add(s, 'simulink/Signal Routing/Mux', 'Pinion angle group', [1580 540 1585 600], 'Inputs','3');
    for k = 1:3, line_(s, c(k),1, m,k); end
    g = add(s, 'simulink/Math Operations/Gain', 'Angle to crowd travel', [1640 555 1690 585], 'Gain','-settings.pinion_radius');
    line_(s, m,1, g,1); line_(s, g,1, out(3),1);
    fr = from_ps(s, 'Rack force', [1440 900 1470 920], 'N'); join(s, port(rk,'RConn',2), port(fr,'LConn',1));
    sr = add(s, 'simulink/Signal Routing/Selector', 'Along the rack', [1580 895 1610 925], 'InputPortWidth','3', 'Indices','3');
    line_(s, fr,1, sr,1); line_(s, sr,1, out(5),1);
end

function h = add_controller(mdl, name, pos, drive, start_field)
% PID on drive travel, started at the static force, followed by the drive losses:
%   commanded = start + Kp e + Kd de/dt + Ki int(e);  after losses = commanded - loss |commanded| tanh(speed/1e-3)
    h = add(mdl, 'simulink/Ports & Subsystems/Subsystem', name, pos);
    s = getfullname(h); Simulink.SubSystem.deleteContents(s);
    names = {'Travel wanted','Speed wanted','Travel','Speed'}; in = zeros(1,4);
    ys = [60 160 90 190];
    for k = 1:4, in(k) = add(s, 'simulink/Sources/In1', names{k}, [40 ys(k) 70 ys(k)+14]); end
    o1 = add(s, 'simulink/Sinks/Out1', 'Commanded force', [720 60 750 74]);
    o2 = add(s, 'simulink/Sinks/Out1', 'Force after losses', [860 160 890 174]);
    e  = add(s, 'simulink/Math Operations/Sum', 'Travel error', [140 70 160 90], 'Inputs','+-');
    er = add(s, 'simulink/Math Operations/Sum', 'Speed error',  [140 170 160 190], 'Inputs','+-');
    it = add(s, 'simulink/Continuous/Integrator', 'Integral of the error', [220 110 250 140]);
    kp = add(s, 'simulink/Math Operations/Gain', 'Kp', [310 65 360 95],   'Gain',['settings.' drive '_Kp']);
    ki = add(s, 'simulink/Math Operations/Gain', 'Ki', [310 110 360 140], 'Gain',['settings.' drive '_Ki']);
    kd = add(s, 'simulink/Math Operations/Gain', 'Kd', [310 165 360 195], 'Gain',['settings.' drive '_Kd']);
    c0 = add(s, 'simulink/Sources/Constant', 'Static force', [310 20 360 50], 'Value',['settings.' start_field]);
    su = add(s, 'simulink/Math Operations/Sum', 'Command', [440 60 470 160], 'Inputs','++++');
    ab = add(s, 'simulink/Math Operations/Abs', 'Size', [520 200 550 230]);
    gs = add(s, 'simulink/Math Operations/Gain', 'Speed scale', [220 250 270 280], 'Gain','1/settings.friction_speed');
    th = add(s, 'simulink/Math Operations/Trigonometric Function', 'Direction', [310 250 350 280], 'Operator','tanh');
    pr = add(s, 'simulink/Math Operations/Product', 'Size times direction', [600 215 630 245]);
    gl = add(s, 'simulink/Math Operations/Gain', 'Loss share', [670 215 720 245], 'Gain',['settings.' drive '_loss']);
    nt = add(s, 'simulink/Math Operations/Sum', 'After losses', [780 157 800 177], 'Inputs','+-');
    line_(s, in(1),1, e,1);  line_(s, in(3),1, e,2);  line_(s, in(2),1, er,1); line_(s, in(4),1, er,2);
    line_(s, e,1, kp,1);     line_(s, e,1, it,1);     line_(s, it,1, ki,1);    line_(s, er,1, kd,1);
    line_(s, c0,1, su,1);    line_(s, kp,1, su,2);    line_(s, ki,1, su,3);    line_(s, kd,1, su,4);
    line_(s, su,1, o1,1);    line_(s, su,1, ab,1);    line_(s, su,1, nt,1);
    line_(s, in(4),1, gs,1); line_(s, gs,1, th,1);    line_(s, ab,1, pr,1);    line_(s, th,1, pr,2);
    line_(s, pr,1, gl,1);    line_(s, gl,1, nt,2);    line_(s, nt,1, o2,1);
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
        'CenterOfMass','[0 0 0]', 'MomentsOfInertia',['(' inertia ')*[1 1 1]'], 'MomentsOfInertiaUnits','kg*m^2');
end

function friction(s, j, name, at, size_, unit)
% M1 friction: -size*tanh(speed/1e-3) on the joint. The viscous part is the damping of the joint.
    v = from_ps(s, [name ' speed'], [at(1)-160 at(2) at(1)-130 at(2)+20], ternary(strcmp(unit,'N'),'m/s','rad/s'));
    join(s, port(j,'RConn',3), port(v,'LConn',1));
    g = add(s, 'simulink/Math Operations/Gain', [name ' speed scale'], [at(1)-110 at(2)-5 at(1)-70 at(2)+25], 'Gain','1/settings.friction_speed');
    t = add(s, 'simulink/Math Operations/Trigonometric Function', [name ' direction'], [at(1)-50 at(2)-5 at(1)-15 at(2)+25], 'Operator','tanh');
    f = add(s, 'simulink/Math Operations/Gain', name, [at(1) at(2)-5 at(1)+50 at(2)+25], 'Gain',['-' size_]);
    c = to_ps(s, [name ' in'], [at(1)+70 at(2) at(1)+100 at(2)+20], unit);
    line_(s, v,1, g,1); line_(s, g,1, t,1); line_(s, t,1, f,1); line_(s, f,1, c,1);
    join(s, port(c,'RConn',1), port(j,'LConn',2));
end

function c = sense(s, j, ports, units, tag, at)
    labels = {' position',' speed',' acceleration'}; c = zeros(1, numel(ports));
    for k = 1:numel(ports)
        c(k) = from_ps(s, [tag labels{k}], [at(1) at(2)+25*(k-1) at(1)+30 at(2)+25*(k-1)+16], units{k});
        join(s, port(j,'RConn',ports(k)), port(c(k),'LConn',1));
    end
end

function h = to_ps(s, name, pos, unit)
    h = add(s, sprintf('nesl_utility/Simulink-PS\nConverter'), name, pos, 'Unit',unit, 'FilteringAndDerivatives','zero');
end
function h = from_ps(s, name, pos, unit)
    h = add(s, sprintf('nesl_utility/PS-Simulink\nConverter'), name, pos, 'Unit',unit);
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
function add_terminator(s, h, k)
    a = get_param(port(h,'Outport',k),'Position');
    t = add(s, 'simulink/Sinks/Terminator', [get_param(h,'Name') ' unused'], [a(1)+40 a(2)-6 a(1)+52 a(2)+6], 'ShowName','off');
    add_line(s, port(h,'Outport',k), port(t,'Inport',1));
end
function line_(s, h1, p1, h2, p2)
    add_line(s, port(h1,'Outport',p1), port(h2,'Inport',p2), 'autorouting','smart');
end
function join(s, a, b)
    add_line(s, a, b, 'autorouting','smart');
end
function p = frame_port(h)
% Frame port of a pulley, spool, cable end or inertia block.
    if count_ports(h,'LConn') > 0, p = port(h,'LConn',1); else, p = port(h,'RConn',1); end
end
function p = cable_port(h, k)
% Cable port k of a pulley (1 = A, 2 = B), spool or cable end; the properties block has its only port on the left.
    if count_ports(h,'RConn') > 0, p = port(h,'RConn',k); else, p = port(h,'LConn',k); end
end
function p = port(h, kind, k)
    x = get_param(h,'PortHandles'); x = x.(kind); p = x(k);
end
function n = count_ports(h, kind)
    x = get_param(h,'PortHandles'); n = numel(x.(kind));
end
function s = ternary(c, a, b), if c, s = a; else, s = b; end, end

function h = file_md5(f)
    fid = fopen(f,'r'); b = fread(fid, inf, '*uint8'); fclose(fid);
    md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
    h = lower(reshape(dec2hex(typecast(md.digest(),'uint8'),2)', 1, []));
end
