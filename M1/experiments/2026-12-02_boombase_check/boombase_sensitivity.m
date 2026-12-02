% Boom Base sensitivity: does the Boom Base mass/COM/inertia affect M1? (in memory only, never saved)
repo = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013';
addpath(fullfile(repo,'M1','scripts')); addpath(fullfile(repo,'M1','model'));
cache = fullfile(tempdir,'m1_closure_slcache');
Simulink.fileGenControl('set','CacheFolder',cache,'CodeGenFolder',cache,'createDir',true);
P = shovel_params("M1"); m = P.model_file;
load_system(fullfile(repo,'M1','model',[m '.slx']));
b = find_system(m,'LookUnderMasks','all','Name','Boom Base');
fprintf('Boom Base block: %s\n', b{1});
dp = get_param(b{1},'DialogParameters'); fn = fieldnames(dp);
for k=1:numel(fn), if contains(fn{k},{'Mass','CenterOfMass','Inertia','Moments','Products','Density'}), fprintf('  %s = %s\n', fn{k}, get_param(b{1},fn{k})); end, end
out0 = sim(m); r0 = validate_and_identify(out0, Variant="M1", SaveTo=fullfile(tempdir,'bb0.mat'));
set_param(b{1},'Mass','1','CenterOfMass','[0 0 0]','MomentsOfInertia','[1 1 1]');
out1 = sim(m); r1 = validate_and_identify(out1, Variant="M1", SaveTo=fullfile(tempdir,'bb1.mat'));
fprintf('tout identical: %d\n', isequal(out0.tout,out1.tout));
f = {'m','c','Izz','fv3','fc3'};
for k=1:5, fprintf('%-4s base %.10g | changed %.10g | diff %.3g\n', f{k}, r0.ident.(f{k}), r1.ident.(f{k}), r1.ident.(f{k})-r0.ident.(f{k})); end
fprintf('RMSE rev %.6e vs %.6e ; pris %.6e vs %.6e\n', r0.fwd_revolute.RMSE, r1.fwd_revolute.RMSE, r0.fwd_prismatic.RMSE, r1.fwd_prismatic.RMSE);
close_system(m,0);
