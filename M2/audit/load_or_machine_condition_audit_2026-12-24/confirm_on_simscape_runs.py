# Audit of the wear test: the two main findings on the saved Simscape runs, with the functions of the separate check of the test. DIAGNOSTIC, not quotable.
#   1. The random shovels take the cost of a loss from the forces of the HEALTHY drive. How far is that from the cost in Simscape?
#   2. What the correction leaves in Simscape, where the first and the second day have no other difference.
# Usage, from the repository root:  python M2/audit/load_or_machine_condition_audit_2026-12-24/confirm_on_simscape_runs.py FOLDER_WITH_THE_RAW_FILES
import os
import sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'experiments', '11_load_or_machine_condition'))
import check_numbers_with_separate_code as sep   # noqa: E402
RAW = sys.argv[1]; O = {f[7:-4]: sep.load_run(os.path.join(RAW, f)) for f in os.listdir(RAW) if f.startswith('run_') and f.endswith('.mat')}
TRUE = {**sep.audit.par('B'), 'bail': 1.5, 'rock': 0.0}; h = O['healthy_digging']; on = np.hypot(h['Fx'], h['Fy']) > 40e3; one = sep.one_unit_each(h, TRUE)
read = lambda o, x=None: np.array(sep.as_force(o, np.array(sep.left_over(o, TRUE)) - (0 if x is None else np.tensordot(x, sep.one_unit_each(o, TRUE), 1))))
gap = lambda o, x=None: sep.rms(*(read(o, x) - np.array([o['Fx'], o['Fy']]))[:, on]); first = sep.fit([O['healthy_first_check']], TRUE)
print('DIAGNOSTIC, not quotable. Load error while digging [kN RMS], largest digging force 400 kN\n   change               in Simscape   formula of the random shovels (healthy forces)   Simscape is larger by   after the correction in Simscape')
for s, i, q in (('worn_hoist_drive', 0, 6), ('worn_crowd_drive', 1, 8), ('saddle_friction', 2, 2), ('slide_friction', 3, 2), ('stuck_rock', 6, 2)):
    o = O[s + '_digging']; a, b = gap(o), sep.rms(*np.array(sep.as_force(h, q*one[i]))[:, on]); x = sep.fit([O[s + '_second_check']], TRUE) - first
    print(f'   {s:18s} {a:8.1f} {b:22.1f} {100*(a/b - 1):37.1f} % {gap(o, x):20.2f}')
m = TRUE['lh']; print(f'   for the hoist drive theory gives (1 - {m:.2f})/(1 - {m + .06:.2f}) = {100*((1 - m)/(1 - m - .06) - 1):.1f} %')
