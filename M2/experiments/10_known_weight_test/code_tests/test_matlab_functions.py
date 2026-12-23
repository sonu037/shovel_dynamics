# Known-weight test, code test before any Simscape run: the MATLAB settings give the same numbers as the Python
# model, and the machine checks of the run script pass on correct signals and catch planted mistakes.
# Usage, from the repository root:  python -I M2/experiments/10_known_weight_test/code_tests/test_matlab_functions.py
# Needs GNU Octave (octave-cli), numpy and scipy. Works in a temporary folder; writes nothing in the repository.
import importlib.util
import os
import re
import sys
import tempfile
import numpy as np
from scipy.io import loadmat, savemat
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
NEW, MACHINE = (os.path.join(ROOT, 'M2', 'scripts', n) for n in ('known_weight_test', 'rope_rack_shovel'))
sys.path.insert(0, os.path.join(HERE, '..'))
import compare_with_predictions as c   # noqa: E402
spec = importlib.util.spec_from_file_location('old_test', os.path.join(ROOT, 'M2', 'experiments', '09_rope_rack_plant', 'rev1', 'code_tests', 'test_matlab_functions.py'))
old = importlib.util.module_from_spec(spec); spec.loader.exec_module(old)      # octave(), SAME and VALUE of the audited code test
g, p = c.g, c.audited.p

EXPORT = """addpath('%s', '%s'); names = known_weight_case_settings(); out = struct(); rand('seed', 1); ts = [0 rand(1,40)*72];
for i = 1:numel(names)
  [S, info] = known_weight_case_settings(names{i}); r = zeros(numel(ts), 9);
  for k = 1:numel(ts)
    [a,b,c,d] = drive_references(ts(k), S); [Fx,Fy,Mz,ah,ab] = load_at_contact_point(ts(k), -0.3+0.01*k, S);
    r(k,:) = [a b c d Fx Fy Mz ah ab];
  end
  out.(names{i}) = struct('S',S, 'r',r, 'info',info);
end
save('-v7', '%s', 'out', 'ts');"""


def settings_motion_load(folder):
    f = os.path.join(folder, 'out.mat'); old.octave(folder, EXPORT % (NEW, MACHINE, f)); m = loadmat(f, simplify_cells=True); worst = 0.0
    assert list(m['out']) == c.RUNS
    for n, o in m['out'].items():
        mo, ln, wh, P = p.RUNS[n]; S = o['S']; s = g.plant_setup(P, mo)
        rel = lambda a, b: abs(a - b)/max(1, abs(b))
        worst = max([worst] + [rel(S[a], s[b]) for a, b in old.SAME.items()] + [rel(S[a], P[b]) for a, b in old.VALUE.items()])
        _, _, ex, ey, _, _ = g.rope(s['q0'], s['d0'], P); worst = max(worst, abs(S['pin_angle_at_start'] - (np.arctan2(-ey, -ex) - s['q0'])))
        for i, t in enumerate(m['ts']):
            q, qd, d, dd = g.reference(t, mo); _, _, _, _, Jq, Jd = g.rope(q, d, P)
            want = [g.rope_travel(q, d, P) - s['x00'], Jq*qd + Jd*dd, (d - P['Rp']*q) - (s['d0'] - P['Rp']*s['q0']), dd - P['Rp']*qd]
            Fx, Fy = g.load(t, ln); q = -0.3 + 0.01*(i + 1); d = 8.0; sp, hp = g.contact(t, wh, d, P)
            Mz = g.load_to_joint(Fx, Fy, sp, hp, q)[0] - g.load_to_joint(Fx, Fy, d + P['datum'], P['hb'], q)[0]
            want += [Fx/1e5, Fy/1e5, Mz/1e5, sp - d - P['datum'], hp - P['hb']]
            got = o['r'][i].copy(); got[4:7] /= 1e5; worst = max(worst, np.abs(got - want).max())
        print(f"      {n:16s} {o['info']['layer'][:13]:13s} {o['info']['motion']:18s} {o['info']['inside']:13s} {o['info']['load']}")
    print(f"{'PASS' if worst < 1e-11 else 'FAIL'}  settings, drive references and load, 16 runs, 41 times: largest difference {worst:.1e}")
    return worst < 1e-11


def machine_checks(folder):
    text = open(os.path.join(NEW, 'run_known_weight_test.m')).read(); limits = re.search(r'LIMIT = struct\(.*?\);', text, re.S).group(0)
    for f in ('check_plant', 'pf', 'ternary'):
        open(os.path.join(folder, f + '.m'), 'w').write(re.search(r'^function [^=\n]*= ' + f + r'\(.*?(?=^function |\Z)', text, re.M | re.S).group(0))
    keep, jobs = {}, []
    for run, group, column, change, gate in (
            ('geometry_only_4', None, 0, None, ''), ('with_drives_5', None, 0, None, ''), ('geometry_only_7', None, 0, None, ''), ('with_drives_8', None, 0, None, ''),
            ('geometry_only_4', 'rope', 0, lambda v: v + 1.2e-4, 'rope_path'), ('with_drives_5', 'crowd_drive', 0, lambda v: v + 1.2e-5, 'rack_path'),
            ('with_drives_5', 'hoist_drive', 3, lambda v: 1.001*v, 'energy'), ('geometry_only_4', 'rope', 3, lambda v: -v, 'pull_and_range'),
            ('geometry_only_7', 'load', 1, lambda v: v + 0.2, 'load'), ('with_drives_8', 'load', 3, lambda v: v + 2e-5, 'load')):
        if run not in keep:
            keep[run] = c.python_run(run)
        L = c.audited.as_groups(keep[run])
        if group:
            L[group][:, column] = change(L[group][:, column])
        L['t'] = L['t'][:, None]; jobs.append(dict(run=run, L=L, gate=gate or 'none'))
    savemat(os.path.join(folder, 'jobs.mat'), {f'job{i}': j for i, j in enumerate(jobs)})
    out = old.octave(folder, f"addpath('{NEW}', '{MACHINE}'); {limits}\nJ = load('jobs.mat');\nfor i = 0:{len(jobs) - 1}\n j = J.(sprintf('job%d', i)); "
                     "G = check_plant(j.L, known_weight_case_settings(j.run), LIMIT, j.run);\n f = {'rope_path','rack_path','energy','pull_and_range','load'}; bad = '';\n"
                     " for k = 1:5, if ~G.(f{k}), bad = [bad ' ' f{k}]; end, end\n printf('RESULT %s %s :%s\\n', j.run, j.gate, bad);\nend")
    lines = re.findall(r'RESULT (\S+) (\S+) :(.*)', out); good = len(lines) == len(jobs)
    for run, gate, bad in lines:
        ok = not bad.split() if gate == 'none' else gate in bad.split(); good &= ok
        print(f"{'PASS' if ok else 'FAIL'}  machine checks, run {run}, planted mistake in {gate}: failed checks {bad.split()}")
    return good


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
        good = settings_motion_load(a) & machine_checks(b)
    print('CODE TEST:', 'PASS' if good else 'FAIL'); sys.exit(0 if good else 1)
