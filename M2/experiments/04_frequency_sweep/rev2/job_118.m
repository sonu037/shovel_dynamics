% 118  FROZEN RUN of MS02P04 rev2 (spec committed in ad90608, approved by the user 3 Dec 2026).
% recover_load defaults (30 s, RelTol 1e-10); G0 refuses a dirty repository;
% outputs to M2/experiments/04_frequency_sweep/rev2; models closed without saving.
repo = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics\.claude\worktrees\dynamic-modelling-milestones-772013';
addpath(fullfile(repo,'M2','scripts'));
run_MS02P04_rev2('run');
fprintf('DONE 118\n');
