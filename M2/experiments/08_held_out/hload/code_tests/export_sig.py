# Code check of run_MS02_HLOAD.m (SPEC.md section 13). Exports the closed-loop signals of
# hload_predict.py, whole 65 s, to sig.mat in the CURRENT folder (a scratch folder, not the repository).
# Usage: python -I <repo>/M2/experiments/08_held_out/hload/code_tests/export_sig.py <repo>
import sys, os
sys.path.insert(0, os.path.join(sys.argv[1], 'M2', 'experiments', '08_held_out', 'hload'))
import numpy as np, scipy.io as sio
import hload_predict as H
T = H.T
D = {}
for case in H.CASES:
    for ln in H.LOADS:
        S = H.simulate(case, H.LOADS[ln], Tend=65.0, trim=0.0)
        coul3 = T['fc3']*np.tanh(S['qd']/T['eps']); coul4 = T['fc4']*np.tanh(S['dd']/T['eps'])
        D[f'{case}_{ln}'] = dict(t=S['t'][:,None], q_3=S['q'][:,None], q_3_dot=S['qd'][:,None], q_3_ddot=S['qdd'][:,None],
            d_4=S['d'][:,None], d_4_dot=S['dd'][:,None], d_4_ddot=S['ddd'][:,None],
            tau3_cmd=S['u3'][:,None], f4_cmd=S['u4'][:,None], tau3_coul=coul3[:,None], f4_coul=coul4[:,None],
            tau_3=(S['u3']-coul3)[:,None], f_4=(S['u4']-coul4)[:,None], Fx=S['Fx'][:,None], Fy=S['Fy'][:,None],
            outF=S['Fy'][:,None])
sio.savemat('sig.mat', D, do_compression=True)
print('saved', list(D))
