# Load or machine condition, code test before any Simscape run: the MATLAB settings and the load table give the same numbers as
# the Python model, and the machine checks of the run script pass on correct signals and catch planted mistakes.
# Usage, from any folder:  python code_tests/test_matlab_functions.py
# Needs GNU Octave (octave-cli), numpy and scipy. Works in a temporary folder; writes nothing in the repository.
import copy
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.io import loadmat, savemat
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
NEW, MACHINE = (os.path.join(ROOT, 'M2', 'scripts', n) for n in ('load_or_machine_condition', 'rope_rack_shovel'))
sys.path.insert(0, os.path.join(HERE, '..'))
import compare_with_predictions as c   # noqa: E402
g, p = c.g, c.audited.p
# settings of the MATLAB struct that are values of the Python machine, or follow from them
VALUE = dict(dipper_mass='Md', mass_along='c', dipper_inertia='Izz', saddle_damping='fv3', saddle_friction='fc3', crowd_damping='fv4', crowd_friction='fc4', friction_speed='eps', bail_along='datum',
             sheave_radius='Rs', pinion_radius='Rp', bail_height='hb', mass_height='hM', tip_ahead='tip_ahead', tip_height='ht', hoist_drive_mass='Mh', crowd_drive_mass='Mc', hoist_loss='muh', crowd_loss='muc', boom_rope='boom_span')
FOLLOWS = dict(q3_mid='q0', d4_mid='d0', rope_force_at_start='T0', crowd_force_at_start='Fc0', rope_stiffness='K', rope_damping='C', hoist_Kp='Kph', hoist_Kd='Kdh', hoist_Ki='Kih', crowd_Kp='Kpc', crowd_Kd='Kdc', crowd_Ki='Kic')


def octave(folder, code):
    f = os.path.join(folder, 'job.m'); open(f, 'w').write(code)
    r = subprocess.run(['octave-cli', '--no-init-file', '-q', f], capture_output=True, text=True, cwd=folder)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    return r.stdout


def settings_motion_load(folder):
    f = os.path.join(folder, 'out.mat')
    octave(folder, f"""addpath('{NEW}', '{MACHINE}'); names = condition_case_settings(); out = struct(); rand('seed', 1); ts = [0 48 rand(1,60)*72];
for i = 1:numel(names)
  [S, info] = condition_case_settings(names{{i}}); r = zeros(numel(ts), 9);
  for k = 1:numel(ts)
    [a,b,c,d] = drive_references(ts(k), S); [Fx,Fy,Mz,ah,ab] = load_from_table(ts(k), -0.3+0.01*k, S); r(k,:) = [a b c d Fx Fy Mz ah ab];
  end
  S = rmfield(S, 'load_table'); out.(names{{i}}) = struct('S',S, 'r',r, 'info',info);
end
save('-v7', '{f}', 'out', 'ts');""")
    m = loadmat(f, simplify_cells=True); worst = 0.0; assert list(m['out']) == c.RUNS
    rel = lambda a, b: abs(a - b)/max(1, abs(b))
    for n, o in m['out'].items():
        mo, ln, wh, P = p.RUNS[n]; S = o['S']; s = g.plant_setup(P, mo)
        worst = max([worst] + [rel(S[a], s[b]) for a, b in FOLLOWS.items()] + [rel(S[a], P[b]) for a, b in VALUE.items()] + [abs(np.hypot(S['sheave_x'], S['sheave_y']) - P['LBS']), abs(S['sheave_x'] - S['sheave_y'])])
        _, _, ex, ey, _, _ = g.rope(s['q0'], s['d0'], P); worst = max(worst, abs(S['pin_angle_at_start'] - (np.arctan2(-ey, -ex) - s['q0'])))
        for i, t in enumerate(m['ts']):
            q, qd, d, dd = g.reference(t, mo); _, _, _, _, Jq, Jd = g.rope(q, d, P)
            want = [g.rope_travel(q, d, P) - s['x00'], Jq*qd + Jd*dd, (d - P['Rp']*q) - (s['d0'] - P['Rp']*s['q0']), dd - P['Rp']*qd]
            Fx, Fy = g.load(t, ln); q = -0.3 + 0.01*(i + 1); d = 8.0; sp, hp = g.contact(t, wh, d, P)
            Mz = g.load_to_joint(Fx, Fy, sp, hp, q)[0] - g.load_to_joint(Fx, Fy, d + P['datum'], P['hb'], q)[0]
            want += [Fx/1e5, Fy/1e5, Mz/1e5, sp - d - P['datum'], hp - P['hb']]
            got = o['r'][i].copy(); got[4:7] /= 1e5; worst = max(worst, np.abs(got - want).max())
        print(f"      {n:32s} {o['info']['machine']:32s} {o['info']['motion']:20s} {o['info']['load']}")
    print(f"{'PASS' if worst < 1e-10 else 'FAIL'}  settings, drive references and load, 14 runs, 62 times: largest difference {worst:.1e}")
    return worst < 1e-10


def machine_checks(folder):
    text = open(os.path.join(NEW, 'run_load_or_machine_condition.m')).read(); limits = re.search(r'LIMIT = struct\(.*?\);', text, re.S).group(0)
    for f in ('check_plant', 'pf', 'ternary'):
        open(os.path.join(folder, f + '.m'), 'w').write(re.search(r'^function [^=\n]*= ' + f + r'\(.*?(?=^function |\Z)', text, re.M | re.S).group(0))
    a, b, d, e = 'saddle_friction_second_check', 'worn_hoist_drive_digging', 'stuck_rock_digging', 'healthy_twin_load'
    with ProcessPoolExecutor(4) as pool:
        keep = {r: c.audited.as_groups(o) for r, o in zip((a, b, d, e), pool.map(c.python_run, (a, b, d, e)))}
    jobs = []
    for run, told, group, column, change, gate in (
            (a, a, None, 0, None, ''), (b, b, None, 0, None, ''), (d, d, None, 0, None, ''), (e, e, None, 0, None, ''),
            (a, a, 'rope', 0, lambda v: v + 1.2e-4, 'rope_path'), (b, b, 'crowd_drive', 0, lambda v: v + 1.2e-5, 'rack_path'), (b, b, 'hoist_drive', 3, lambda v: 1.001*v, 'energy'),
            (a, a, 'rope', 3, lambda v: -v, 'pull_and_range'), (d, d, 'load', 1, lambda v: v + 0.2, 'load'), (e, e, 'load', 3, lambda v: v + 2e-5, 'load'), (d, d, 'load', 0, lambda v: np.roll(v, 1), 'load'),
            (b, 'healthy_digging', None, 0, None, 'energy'), (a, 'healthy_second_check', None, 0, None, 'energy'), (d, 'healthy_digging', None, 0, None, 'energy'), (e, 'healthy_digging', None, 0, None, 'load'), (b, e, None, 0, None, 'load')):
        L = copy.deepcopy(keep[run])
        if group:
            L[group][:, column] = change(L[group][:, column])
        L['t'] = L['t'][:, None]; jobs.append(dict(run=run, told=told, L=L, gate=gate or 'none'))
    savemat(os.path.join(folder, 'jobs.mat'), {f'job{i}': j for i, j in enumerate(jobs)})
    out = octave(folder, f"""addpath('{NEW}', '{MACHINE}'); {limits}
J = load('jobs.mat');
for i = 0:{len(jobs) - 1}
  j = J.(sprintf('job%d', i)); G = check_plant(j.L, condition_case_settings(j.told), LIMIT);
  f = {{'rope_path','rack_path','energy','pull_and_range','load'}}; bad = '';
  for k = 1:5, if ~G.(f{{k}}), bad = [bad ' ' f{{k}}]; end, end
  printf('RESULT %s %s %s :%s\\n', j.run, j.told, j.gate, bad);
end""")
    print('\n'.join('      ' + x.strip() for x in out.split('RESULT')[1].splitlines()[1:])); good, n = True, 0
    for run, told, gate, bad in re.findall(r'RESULT (\S+) (\S+) (\S+) :(.*)', out):
        bad = bad.split(); ok = not bad if gate == 'none' else gate in bad; good &= ok; n += 1
        print(f"{'PASS' if ok else 'FAIL'}  signals of {run}, settings of {told}, planted mistake for {gate}: failed checks {bad}")
    return good and n == len(jobs)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as a_, tempfile.TemporaryDirectory() as b_:
        ok_ = settings_motion_load(a_) & machine_checks(b_)
    print('CODE TEST:', 'PASS' if ok_ else 'FAIL')
    sys.exit(0 if ok_ else 1)
