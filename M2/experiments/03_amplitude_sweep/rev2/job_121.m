% 121  FROZEN RUN of MS02P03 rev2 (spec committed in 34eacb2, approved by the user 3 Dec 2026).
% recover_load defaults (30 s, RelTol 1e-10); G0 refuses a dirty repository;
% outputs to M2/experiments/03_amplitude_sweep/rev2; models closed without saving.
repo = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013';
addpath(fullfile(repo,'M2','scripts'));
run_MS02P03_rev2('run');
fprintf('DONE 121\n');
