%% import_c1_to_simscape.m
% Autonomous MATLAB Script to import and configure Bucyrus 495HR (Machine C1)
% in Simscape Multibody
% IIT Kharagpur Research Project
% Reference: [B1] Bucyrus 495HR Manual No. 10213, Aug 2003

clear; clc;
fprintf('=== IMPORTING BUCYRUS 495HR (MACHINE C1) TO SIMSCAPE MULTIBODY ===\n');

%% 1. Locate and Load Inertia Table JSON
script_dir = fileparts(mfilename('fullpath'));
json_file = fullfile(script_dir, 'simscape_inertia_table.json');
if ~exist(json_file, 'file')
    error('Simscape inertia table not found at: %s', json_file);
end

fid = fopen(json_file, 'r');
raw_text = fread(fid, '*char')';
fclose(fid);
data = jsondecode(raw_text);

fprintf('Loaded metadata: %s\n', data.metadata.machine_name);
fprintf('Coordinate System: %s\n', data.metadata.coordinate_system);

%% 2. Verify Existence of all STEP Files
fprintf('\n--- Verifying Rigid Body STEP Files ---\n');
bodies = fieldnames(data.rigid_bodies);
c1_simscape = struct();

for i = 1:numel(bodies)
    bname = bodies{i};
    bdata = data.rigid_bodies.(bname);
    step_path = fullfile(script_dir, bdata.step_file);
    
    if exist(step_path, 'file')
        file_info = dir(step_path);
        fprintf('  [OK] %-20s: %-32s (%8d bytes)\n', bname, bdata.step_file, file_info.bytes);
    else
        warning('Missing STEP file: %s', step_path);
    end
    
    % Pack parameters into MATLAB struct ready for Simscape Multibody blocks
    c1_simscape.(bname).mass = bdata.mass_kg;
    c1_simscape.(bname).com_body = bdata.center_of_mass_body_frame_m';
    c1_simscape.(bname).com_global = bdata.center_of_mass_global_frame_m';
    c1_simscape.(bname).inertia = [bdata.inertia_tensor_about_cg_kg_m2.Ixx, bdata.inertia_tensor_about_cg_kg_m2.Ixy, bdata.inertia_tensor_about_cg_kg_m2.Ixz; ...
                                   bdata.inertia_tensor_about_cg_kg_m2.Ixy, bdata.inertia_tensor_about_cg_kg_m2.Iyy, bdata.inertia_tensor_about_cg_kg_m2.Iyz; ...
                                   bdata.inertia_tensor_about_cg_kg_m2.Ixz, bdata.inertia_tensor_about_cg_kg_m2.Iyz, bdata.inertia_tensor_about_cg_kg_m2.Izz];
    c1_simscape.(bname).step_file = step_path;
end

%% 3. Pack Joint Kinematic Pivots and Axes
fprintf('\n--- Configuring Joint Pivots and Axes ---\n');
joints = fieldnames(data.joints);
for i = 1:numel(joints)
    jname = joints{i};
    jdata = data.joints.(jname);
    fprintf('  Joint %-22s: %s @ [%6.3f, %6.3f, %6.3f] m\n', ...
        jname, jdata.type, jdata.pivot_global_m(1), jdata.pivot_global_m(2), jdata.pivot_global_m(3));
    c1_simscape.joints.(jname) = jdata;
end

%% 4. Summary Table Display
fprintf('\n========================================================================\n');
fprintf('%-20s | %-12s | %-12s | %-8s | %-10s\n', 'Rigid Body', 'CAD Mass (kg)', 'Target (kg)', 'Delta (%)', 'Status');
fprintf('------------------------------------------------------------------------\n');
for i = 1:numel(bodies)
    bname = bodies{i};
    bdata = data.rigid_bodies.(bname);
    status = 'PASS';
    if abs(bdata.delta_percent) > 5.0
        status = 'REVIEW';
    end
    fprintf('%-20s | %12.1f | %12.1f | %+8.2f | %-10s\n', ...
        bname, bdata.mass_kg, bdata.target_mass_kg, bdata.delta_percent, status);
end
fprintf('========================================================================\n');

%% 5. Export Simscape Parameter Struct to Workspace
assignin('base', 'c1_simscape', c1_simscape);
save(fullfile(script_dir, 'c1_simscape_params.mat'), 'c1_simscape');
fprintf('\nSaved Simscape parameter database to: %s\n', fullfile(script_dir, 'c1_simscape_params.mat'));
fprintf('Simscape Multibody Import Pack Ready.\n');
