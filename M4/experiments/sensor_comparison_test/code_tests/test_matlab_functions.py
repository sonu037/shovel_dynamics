# Code test of Part B, before any Simscape run: the new load function gives the same numbers as the Python shovel, and the
# checks of the run script pass on correct signals and catch planted mistakes. The Simulink parts cannot be tested here.
# Usage: python -I code_tests/test_matlab_functions.py        Needs GNU Octave (octave-cli), numpy and scipy.
# Works in a temporary folder; writes nothing in the repository. About 40 s.
import copy
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from scipy.io import loadmat, savemat
TEST = Path(__file__).resolve().parents[1]; ROOT = TEST.parents[2]
sys.path[:0] = [str(TEST/'design'), str(ROOT/'M2/experiments/09_rope_rack_plant/rev1')]
import sensor_models_and_filters as m          # noqa: E402
import compare_simscape_with_python as c       # noqa: E402
MACHINE, NEW = ROOT/'M2/scripts/rope_rack_shovel', TEST/'matlab'
P = {'A5': m.g.L1, 'B5': m.g.L2}


def octave(folder, code):
    f = Path(folder)/'job.m'; f.write_text(code)
    r = subprocess.run(['octave-cli', '--no-init-file', '-q', str(f)], capture_output=True, text=True, cwd=folder)
    if r.returncode:
        sys.exit(r.stdout + r.stderr)
    return r.stdout


def load_function(folder):
    ts = np.sort(np.r_[np.random.default_rng(1).uniform(0, 72, 300), *(t0 + np.random.default_rng(2).uniform(0, 3.1, 60) for t0 in m.PULSE_START)])
    savemat(Path(folder)/'t.mat', dict(ts=ts))
    octave(folder, f"""addpath('{MACHINE}', '{NEW}'); load('t.mat'); out = zeros(numel(ts), 5, 2); old = zeros(numel(ts), 5);
S = rope_rack_case_settings('A5');
for k = 1:numel(ts)
  q = -0.3 + 0.001*k; [a,b,c,d,e] = load_at_contact_point(ts(k), q, S); old(k,:) = [a b c d e];
  for j = 1:2, S.sudden_change_size = 50e3*(j - 1); [a,b,c,d,e] = load_with_sudden_changes(ts(k), q, S); out(k,:,j) = [a b c d e]; end
end
save('-v7', 'out.mat', 'out', 'old');""")
    r = loadmat(Path(folder)/'out.mat'); zero = np.abs(r['out'][:, :, 0] - r['old']).max(); worst = 0.0
    for k, t in enumerate(ts):
        Fx, Fy = m.g.load(t, 'XY and pulses'); q = -0.3 + 0.001*(k + 1); sp, hp = m.g.contact(t, 'tip', 8.0, P['A5'])
        Mz = m.g.load_to_joint(Fx, Fy, sp, hp, q)[0] - m.g.load_to_joint(Fx, Fy, 8.0 + P['A5']['datum'], P['A5']['hb'], q)[0]
        worst = max(worst, np.abs(r['out'][k, :3, 1] - [Fx, Fy, Mz]).max())
    good = zero == 0 and worst < 1e-6
    print(f"{'PASS' if good else 'FAIL'}  load function, {len(ts)} times: size 0 against the audited load {zero:.1e} N, size 50 kN against the Python shovel {worst:.1e} N and N m")
    return good


def signals(job):
    run, load = job
    return c.as_groups(m.simulate(P[run], load))


def checks(folder):
    text = (NEW/'run_sudden_changes.m').read_text(); limits = re.search(r'LIMIT = struct\(.*?\);', text, re.S).group(0)
    for f in ('check_plant', 'compare_with_saved', 'pulse', 'pf', 'ternary'):
        (Path(folder)/f'{f}.m').write_text(re.search(r'^function [^=\n]*= ' + f + r'\(.*?(?=^function |\Z)', text, re.M | re.S).group(0))
    keys = [('A5', 'XY'), ('A5', 'XY and pulses'), ('B5', 'XY and pulses')]
    with ProcessPoolExecutor(3) as pool:
        L = dict(zip(keys, pool.map(signals, keys)))
    slow, A, B = keys; jobs = []
    # signals, size of the changes [N], time in which they must equal the saved run [s], planted mistake, check that must fail
    for key, size, until, group, column, change, gate in (
            (slow, 0, 12, None, 0, None, ''), (A, 50e3, 26, None, 0, None, ''), (B, 50e3, 26, None, 0, None, ''),
            (slow, 50e3, 26, None, 0, None, 'load'), (A, 0, 26, None, 0, None, 'load'), (A, 50e3, 30, None, 0, None, 'same'),
            (A, 50e3, 26, 'load', 0, lambda v, t: v + 0.2, 'load'), (A, 50e3, 26, 'load', 1, lambda v, t: np.roll(v, 1), 'load'),
            (A, 50e3, 26, 'rope', 0, lambda v, t: v + 1.2e-4, 'rope_path'), (B, 50e3, 26, 'crowd_drive', 0, lambda v, t: v + 1.2e-5, 'rack_path'),
            (B, 50e3, 26, 'hoist_drive', 3, lambda v, t: 1.001*v, 'energy'), (A, 50e3, 26, 'rope', 3, lambda v, t: -v, 'pull_and_range'),
            (A, 50e3, 26, 'handle_motion', 0, lambda v, t: v + 2e-5, 'same'), (B, 50e3, 26, 'crowd_drive', 3, lambda v, t: v + 1e3*(t < 20), 'same')):
        S = copy.deepcopy(L[key])
        if group:
            S[group][:, column] = change(S[group][:, column], S['t'])
        S['t'] = S['t'][:, None]; jobs.append(dict(run=key[0], L=S, size=float(size), until=float(until), gate=gate or 'none'))
    savemat(Path(folder)/'jobs.mat', {f'job{i}': j for i, j in enumerate(jobs)})
    out = octave(folder, f"""addpath('{MACHINE}'); {limits}
J = load('jobs.mat');
for i = 0:{len(jobs) - 1}
  j = J.(sprintf('job%d', i)); saved = load(fullfile('{ROOT}', 'M2/experiments/09_rope_rack_plant/rev1/results', ['run_' j.run '_load_in_x_and_y_at_the_tooth_tip.mat']));
  G = check_plant(j.L, rope_rack_case_settings(j.run), LIMIT, j.size); G.same = compare_with_saved(j.L, saved.signals, j.until, LIMIT);
  f = {{'rope_path','rack_path','energy','pull_and_range','load','same'}}; bad = '';
  for k = 1:6, if ~G.(f{{k}}), bad = [bad ' ' f{{k}}]; end, end
  printf('RESULT %s %g %s :%s\\n', j.run, j.size/1e3, j.gate, bad);
end""")
    print('\n'.join('      ' + x.strip() for x in out.split('RESULT')[2].splitlines()[1:-1])); good = True; n = 0
    for run, size, gate, bad in re.findall(r'RESULT (\S+) (\S+) (\S+) :(.*)', out):
        bad = bad.split(); ok = not bad if gate == 'none' else gate in bad; good &= ok; n += 1
        print(f"{'PASS' if ok else 'FAIL'}  checks of the run script, start {run}, changes {size} kN, planted mistake in {gate}: failed checks {bad}")
    return good and n == len(jobs)


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as a, tempfile.TemporaryDirectory() as b:
        good = load_function(a) & checks(b)
    print('CODE TEST:', 'PASS' if good else 'FAIL')
    sys.exit(0 if good else 1)
