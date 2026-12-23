# Code test, before any Simscape run: the MATLAB functions of M2/scripts/rope_rack_shovel give the same numbers
# as the Python model, and the plant checks of the run script pass on correct signals and catch planted mistakes.
# Usage, from the repository root:  python -I .../rev1/code_tests/test_matlab_functions.py
# Needs GNU Octave (octave-cli), numpy and scipy. Works in a temporary folder; writes nothing in the repository.
import os
import re
import subprocess
import sys
import tempfile
import numpy as np
from scipy.io import loadmat, savemat
HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', 'scripts', 'rope_rack_shovel'))
sys.path.insert(0, os.path.join(HERE, '..'))
import compare_simscape_with_python as c   # noqa: E402
g, p = c.g, c.p

EXPORT = """addpath('%s'); names = rope_rack_case_settings(); out = struct(); rand('seed', 1); ts = [0 rand(1,40)*72];
for i = 1:numel(names)
  S = rope_rack_case_settings(names{i}); r = zeros(numel(ts), 9);
  for k = 1:numel(ts)
    [a,b,c,d] = drive_references(ts(k), S); [Fx,Fy,Mz,ah,ab] = load_at_contact_point(ts(k), -0.3+0.01*k, S);
    r(k,:) = [a b c d Fx Fy Mz ah ab];
  end
  out.(names{i}) = struct('S',S, 'r',r);
end
save('-v7', '%s', 'out', 'ts');"""
SAME = dict(rope_force_at_start='T0', crowd_force_at_start='Fc0', rope_stiffness='K', rope_damping='C', hoist_travel_at_start='x00',
            hoist_Kp='Kph', hoist_Kd='Kdh', hoist_Ki='Kih', crowd_Kp='Kpc', crowd_Kd='Kdc', crowd_Ki='Kic', q3_mid='q0', d4_mid='d0')
VALUE = dict(dipper_mass='Md', mass_along='c', dipper_inertia='Izz', saddle_damping='fv3', saddle_friction='fc3', crowd_damping='fv4',
             crowd_friction='fc4', friction_speed='eps', bail_along='datum', sheave_radius='Rs', pinion_radius='Rp', bail_height='hb',
             mass_height='hM', tip_height='ht', tip_ahead='tip_ahead', hoist_drive_mass='Mh', crowd_drive_mass='Mc', hoist_loss='muh',
             crowd_loss='muc', boom_rope='boom_span')


def octave(folder, code):
    f = os.path.join(folder, 'job.m'); open(f, 'w').write(code)
    r = subprocess.run(['octave-cli', '--no-init-file', '-q', f], capture_output=True, text=True, cwd=folder)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    return r.stdout


def settings_motion_load(folder):
    f = os.path.join(folder, 'out.mat'); octave(folder, EXPORT % (SCRIPTS, f))
    m = loadmat(f, simplify_cells=True); worst = 0.0
    for n, o in m['out'].items():
        mo, ln, wh, P = p.RUNS[n]; S = o['S']; s = g.plant_setup(P, mo)
        worst = max([worst] + [abs(S[a]/s[b] - 1) for a, b in SAME.items()] + [abs(S[a] - P[b]) for a, b in VALUE.items()])
        for k, t in enumerate(m['ts']):
            q, qd, d, dd = g.reference(t, mo); _, _, _, _, Jq, Jd = g.rope(q, d, P)
            want = [g.rope_travel(q, d, P) - s['x00'], Jq*qd + Jd*dd, (d - P['Rp']*q) - (s['d0'] - P['Rp']*s['q0']), dd - P['Rp']*qd]
            Fx, Fy = g.load(t, ln); q = -0.3 + 0.01*(k + 1); d = 8.0; sp, hp = g.contact(t, wh, d, P)
            Mz = g.load_to_joint(Fx, Fy, sp, hp, q)[0] - g.load_to_joint(Fx, Fy, d + P['datum'], P['hb'], q)[0]
            want += [Fx/1e5, Fy/1e5, Mz/1e5, sp - d - P['datum'], hp - P['hb']]
            got = o['r'][k].copy(); got[4:7] /= 1e5
            worst = max(worst, np.abs(got - want).max())
    print(f"{'PASS' if worst < 1e-12 else 'FAIL'}  settings, drive references and load, 13 runs, 41 times: largest difference {worst:.1e}")
    return worst < 1e-12


def plant_checks(folder):
    """check_plant and its helpers, cut out of the run script, on the Python signals and on planted mistakes."""
    text = open(os.path.join(SCRIPTS, 'run_rope_rack_shovel_experiment.m')).read()
    limits = re.search(r'LIMIT = struct\(.*?\);', text, re.S).group(0)
    for f in ('check_plant', 'local_model', 'pf', 'ternary'):
        m = re.search(r'^function [^=\n]*= ' + f + r'\(.*?(?=^function |\Z)', text, re.M | re.S)
        open(os.path.join(folder, f + '.m'), 'w').write(m.group(0))
    jobs = []
    for run, group, column, change, gate in (
            ('A5', None, 0, None, ''), ('B6', None, 0, None, ''), ('Z', None, 0, None, ''), ('A2', None, 0, None, ''),
            ('A5', 'rope', 0, lambda v, t: v + 1.2e-4, 'rope_path'), ('A5', 'rope', 3, lambda v, t: 1.0002*v, 'rope_path'),
            ('B5', 'crowd_drive', 0, lambda v, t: v + 1.2e-5, 'rack_path'), ('Z', 'rack_force', 0, lambda v, t: v + 10, 'M1_equations'),
            ('B5', 'hoist_drive', 3, lambda v, t: 1.001*v, 'energy'), ('A5', 'rope', 3, lambda v, t: -v, 'pull_and_range'),
            ('B6', 'load', 1, lambda v, t: v + 0.2, 'load'), ('B6', 'load', 3, lambda v, t: v + 2e-5, 'load'), ('A5', 'load', 2, lambda v, t: v + 0.2, 'load')):
        L = c.as_groups(whole(run))
        if group:
            L[group][:, column] = change(L[group][:, column], L['t'])
        L['t'] = L['t'][:, None]; jobs.append(dict(run=run, L=L, gate=gate or 'none'))
    savemat(os.path.join(folder, 'jobs.mat'), {f'job{i}': j for i, j in enumerate(jobs)})
    out = octave(folder, f"addpath('{SCRIPTS}'); {limits}\nJ = load('jobs.mat');\nfor i = 0:{len(jobs) - 1}\n j = J.(sprintf('job%d', i)); "
                 "G = check_plant(j.L, rope_rack_case_settings(j.run), LIMIT, j.run);\n"
                 " f = {'rope_path','rack_path','M1_equations','energy','pull_and_range','load'}; bad = '';\n"
                 " for k = 1:6, if ~G.(f{k}), bad = [bad ' ' f{k}]; end, end\n printf('RESULT %s %s :%s\\n', j.run, j.gate, bad);\nend")
    good = True
    for line in re.findall(r'RESULT (\S+) (\S+) :(.*)', out):
        run, gate, bad = line[0], line[1], line[2].split(); ok = not bad if gate == 'none' else gate in bad; good &= ok
        print(f"{'PASS' if ok else 'FAIL'}  plant checks of the run script, run {run}, planted mistake in {gate}: failed gates {bad}")
    return good


KEEP = {}


def whole(run):
    if run not in KEEP:
        KEEP[run] = c.python_run(run, True)
    return KEEP[run]


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
        good = settings_motion_load(a) & plant_checks(b)
    print('CODE TEST:', 'PASS' if good else 'FAIL')
    sys.exit(0 if good else 1)
