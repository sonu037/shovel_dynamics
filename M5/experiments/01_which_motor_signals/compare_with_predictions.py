# Which motor signals are enough? Checks the four Simulink runs, compares everything with the predictions and gives the answers by the fixed rules.
# Plan: test_plan.md in this folder (rules in section 5, predictions in section 6, checks in section 7). The limits below are typed from the plan
# and must not be edited after results have been seen.
#   python compare_with_predictions.py <folder with the saved runs of the first test>                reads results/run_*.mat and results/random_shovels_start*.json
#   python compare_with_predictions.py <folder with the saved runs of the first test> --self-test    the same on the Python model's own signals and a trial draw (must
#                                                                                                    pass), then with planted mistakes (each must be caught)
# Writes nothing. Exit code 0 only if every check of section 7 passes. A missed prediction is printed, not hidden.
import copy, glob, json, os, sys
import numpy as np
from scipy.io import loadmat
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import four_runs as fr                                                 # noqa: E402
from random_shovels_with_motors import CASES, MISSING, WAYS, show      # noqa: E402

START = 202612240848                                                   # UTC date and minute of the approval
LIMIT, AGREE, NEED, SHOVELS = 10.0, 2.0, 372, 400                      # % of the largest digging force, the same, shovels that must pass, shovels drawn
SAME = 0.005                                                           # largest difference of a signal between Simulink and Python, share of the rated value
TOL = 0.5                                                              # prediction of a load error in the four runs, % of the largest digging force
GROUPS = {('hoist', False): 'hoist', ('hoist', True): 'hoist_heat_corrected', ('crowd', False): 'crowd', ('crowd', True): 'crowd_heat_corrected'}


class Report:
    def __init__(self, quiet=False):
        self.failed, self.count, self.quiet = [], 0, quiet

    def check(self, name, ok, text):
        self.count += 1
        if not ok:
            self.failed.append(name)
        if not self.quiet:
            print(f"  {'PASS' if ok else 'FAIL'}  {name:44s} {text}")


def read_simulink(folder):
    """Signals of the four runs under the names of the design functions, and the settings the model has used."""
    out, settings = {}, {}
    for f in sorted(glob.glob(os.path.join(folder, 'run_*.mat'))):
        m = loadmat(f, simplify_cells=True); settings[m['name']] = m['settings']
        for key, g in GROUPS.items():
            x = np.asarray(m['signals'][g], float); out[(m['name'], *key)] = dict(t=m['signals']['t'], i=x[:, 0] + 1j*x[:, 1], v=x[:, 2] + 1j*x[:, 3], inside=x[:, 4], true=x[:, 5], speed=x[:, 6], need=x[:, 7])
    return out, settings


def check_settings(settings, out):
    """The numbers in the model are those of the plan. Order: Ls, Lm, leak, rated torque, im, true Rs, true Rr, Rs in the drive, Rr in the drive."""
    for (run, k, corrected), _, M, hot, warm in fr.drive_settings():
        s = settings[run]; name = 'with_heat_correction' if corrected else 'without_heat_correction'
        want = [M['Ls'], M['Lm'], M['leak'], M['TN'], M['im'], warm*M['rs'], hot*M['Rr'], M['rs'], M['Rr'], M['FN'], M['vN']]
        out.check(f'{run} {GROUPS[k, corrected]} values', np.allclose(np.r_[s[name], s[k]], want, rtol=1e-12), 'the model used the numbers of the plan')


def check_machine(S, P, saved, out):
    for (run, k, corrected), s in S.items():
        o = saved[fr.RUNS[run][0]]; M = fr.MOTORS[k]; p = P[run, k, corrected]; F, v = ('Fh', 'vh') if k == 'hoist' else ('Fm', 'vc'); at = s['t'][::10], o['t'][::3]
        same_grid = len(s['t']) == 72001 and len(at[0]) == len(at[1]) and np.abs(at[0] - at[1]).max() < 1e-9
        wanted = max(np.abs(s['need'][::10] - o[F][::3]/M['FN']).max(), np.abs(s['speed'][::10] - o[v][::3]/M['vN']).max()) if same_grid else np.inf
        out.check(f'{run} {GROUPS[k, corrected]} shovel', wanted < 1e-9, f'the motor got the force and speed of the saved shovel run, largest difference {wanted:.0e}')
        d = {q: float(np.abs(s[q] - p[q]).max()) for q in ('i', 'v', 'inside', 'true')} if same_grid else {'time': np.inf}
        out.check(f'{run} {GROUPS[k, corrected]} Python', max(d.values()) <= SAME, 'largest difference from Python: ' + ', '.join(f'{q} {x:.0e}' for q, x in d.items()) + f' ({SAME})')


def answers(E, J, predicted):
    """The rule of section 5 for every way, and for every piece of data."""
    ways = {}
    for w in WAYS:
        one = J['ways'][w][CASES[0]]['passed'] >= NEED; two = all(E[r][w] <= LIMIT and abs(E[r][w] - predicted[r][w]) <= AGREE for r in fr.RUNS)
        ways[w] = 'ENOUGH' if one and two else 'NOT SETTLED' if one else 'NOT ENOUGH'
    data = {}
    for m in MISSING[1:]:
        a, b = (J['missing'][m][c]['passed'] >= NEED for c in ('without it', 'after the empty dipper')); data[m] = 'not needed for this limit' if a else 'useful, repaired by the empty dipper' if b else 'MUST'
    return ways, data


def compare_four(E, P, out):
    for r in fr.RUNS:
        d = max(abs(E[r][w] - P['four runs'][r][w]) for w in WAYS); out.check(f'{r}, six ways', d <= TOL, 'load error (prediction): ' + ', '.join(f"{E[r][w]:.2f} ({P['four runs'][r][w]:.2f})" for w in WAYS))


def compare_random(J, P, out):
    rows = [(f'{w}', J['ways'][w][CASES[0]], P['ways'][w][CASES[0]]) for w in WAYS] + [(f'missing: {m}', J['missing'][m]['without it'], P['missing'][m]['without it']) for m in MISSING] \
        + [(f'{m}, after empty dipper', J['missing'][m]['after the empty dipper'], P['missing'][m]['after the empty dipper']) for m in MISSING]
    for name, j, p in rows:
        out.check(name, p['low'] <= j['passed'] <= p['high'], f"{j['passed']} of {j['shovels']} shovels pass ({p['low']} to {p['high']}), middle {j['middle']:.1f} ({p['middle']:.1f})")


def self_test(saved, P, reference):
    S = {n: dict(s, need=np.interp(s['t'], saved[fr.RUNS[n[0]][0]]['t'], saved[fr.RUNS[n[0]][0]]['Fh' if n[1] == 'hoist' else 'Fm'])/fr.MOTORS[n[1]]['FN']) for n, s in reference.items()}
    J = json.load(open(os.path.join(HERE, 'design', 'random_shovels_start1.json'))); E = fr.load_errors(saved, S); out = Report(); check_machine(S, reference, saved, out); compare_four(E, P, out); compare_random(J, P, out)
    good = not out.failed; print(f'  -> {out.count} checks, failed: {out.failed}\nPlanted mistakes, each must be caught by the named check')

    def caught(text, key, change, expect):
        X = dict(S); X[key] = change(dict(S[key])); r = Report(quiet=True); check_machine(X, reference, saved, r); compare_four(fr.load_errors(saved, X), P, r); hit = expect in r.failed
        print(f"  {'PASS' if hit else 'FAIL'}  {text}: caught by {r.failed}"); return hit
    a = ('digging_hot', 'hoist', False); b = ('digging_cold', 'crowd', False); c = ('empty_hot', 'hoist', True)
    good &= caught('hoist current 1 % too large, hot digging', a, lambda s: dict(s, i=1.01*s['i']), 'digging_hot hoist Python')
    good &= caught('voltage 1 % too large, hot digging', a, lambda s: dict(s, v=1.01*s['v']), 'digging_hot hoist Python')
    good &= caught('torque value of the crowd drive without its sign', b, lambda s: dict(s, inside=np.abs(s['inside'])), 'digging_cold, six ways')
    good &= caught('shovel run shifted by 0.01 s', b, lambda s: dict(s, need=np.roll(s['need'], 10)), 'digging_cold crowd shovel')
    good &= caught('drive without instead of with heat correction', c, lambda s: S['empty_hot', 'hoist', False], 'empty_hot hoist_heat_corrected Python')
    # the rule on made-up outcomes
    J2 = copy.deepcopy(J); w = WAYS[4]; m = MISSING[3]; ok_E = {r: dict(P['four runs'][r]) for r in fr.RUNS}; bad_E = copy.deepcopy(ok_E); bad_E['empty_hot'][w] += 2.1; seen = []
    for k, e in ((372, ok_E), (371, ok_E), (372, bad_E)):
        J2['ways'][w][CASES[0]]['passed'] = k; seen.append(answers(e, J2, P['four runs'])[0][w])
    for k in ((372, 0), (371, 372), (371, 371)):
        J2['missing'][m]['without it']['passed'], J2['missing'][m]['after the empty dipper']['passed'] = k; seen.append(answers(ok_E, J2, P['four runs'])[1][m][:6])
    rule = seen == ['ENOUGH', 'NOT ENOUGH', 'NOT SETTLED', 'not ne', 'useful', 'MUST']; print(f"  {'PASS' if rule else 'FAIL'}  the rules on six made-up outcomes: {seen}"); return good and rule


if __name__ == '__main__':
    saved = fr.shovel_runs(sys.argv[1]); P = json.load(open(os.path.join(HERE, 'design', 'predictions.json'))); reference = fr.python_runs(saved)
    if '--self-test' in sys.argv:
        ok = self_test(saved, P, reference); print('SELF-TEST:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
    S, settings = read_simulink(os.path.join(HERE, 'results'))
    if {n[0] for n in S} != set(fr.RUNS):
        sys.exit('A run is missing.')
    f = os.path.join(HERE, 'results', f'random_shovels_start{START}.json'); J = json.load(open(f)); z = np.load(f.replace('.json', '.npz')); out = Report()
    print('A. Checks of section 7'); check_settings(settings, out); check_machine(S, reference, saved, out)
    out.check('random shovels', len(np.unique(z['shovels'], axis=0)) == SHOVELS and all(np.isfinite(z[k]).all() for k in z.files), f"{len(np.unique(z['shovels'], axis=0))} different shovels, all numbers finite")
    print(f'  -> {out.count} checks, failed: {out.failed}')
    if out.failed:
        sys.exit('A check of section 7 failed. No result is read.')
    E = fr.load_errors(saved, S); print('B. Four Simulink runs'); fr.show(E); print(f'C. Random shovels, start {START}'); show(J)
    print('D. Predictions of section 6, value (prediction)'); pred = Report(); compare_four(E, P, pred); compare_random(J, P, pred); print(f'  -> {pred.count} rows, missed: {pred.failed}')
    ways, data = answers(E, J, P['four runs']); print('E. ANSWERS BY THE RULE OF SECTION 5'); [print(f'   {w:48s} {a}') for w, a in ways.items()]; print('   Data that is missing:'); [print(f'   {m:52s} {a}') for m, a in data.items()]
