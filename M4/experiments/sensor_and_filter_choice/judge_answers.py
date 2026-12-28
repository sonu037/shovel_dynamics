# Which sensors and which filter? Checks the files, compares everything with the predictions and gives the answers by the rule that was fixed before the run.
# Plan: test_plan.md in this folder (rule in section 5, predictions in section 6, checks in section 7). The limits below are typed from the plan and must
# not be edited after results have been seen.
#   python judge_answers.py <folder with the eight saved Simscape runs>      reads random_shovels.npz, simscape_digging_run.json and matlab_against_python.npz in results/
#   ... --without-matlab                                                     the same while the 59 MATLAB runs are not finished; their part of the rule stays open
#   python judge_answers.py --self-test                                      the rule on made-up outcomes, and planted mistakes that must be caught
# Writes nothing. Exit code 0 only if every check of the files passes. A missed prediction is printed, not hidden.
import copy, hashlib, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.join(HERE, '..', '..', '..')
SHOVELS, LIMIT, ENOUGH, NOT_ENOUGH, CLEARLY = 1000, 10.0, 919, 880, .05       # shovels drawn; % of the largest digging force; shovels that pass; share of the shovels
SETS = ['motors only', 'motors and a gyro on the handle', 'gyro and laser on the handle']                                    # least work first
ALL_SETS = SETS + ['motors only, rope stretch corrected']                      # the last one is looked at only
AT_ONCE, WAITS = ['observer', 'low-pass', 'Kalman, steady load', 'Kalman, steady slope'], 'average that waits'               # simplest first
FILTERS = AT_ONCE + [WAITS]
SETTINGS = [2., 3., 4., 5., 6., 7.5, 10., 12.5, 15., 20., 25., 30., 40., 50.]
NOISE, SIGNALS = ['quiet', 'rough'], ['electric power', 'torque value, drive corrects for heat']
MATLAB_RUNS, MATLAB_LIMIT, MATLAB_EXPECTED = 59, 1.0, .1                       # the first shovels again in Simscape; how far the error may differ, and does by the prediction [% of the largest digging force]
TOL = 1.0                                                                      # prediction of an error in the Simscape run, % of the largest digging force
SAVED = {'run_with_drives_1_empty_dipper_no_force.mat': '1d687ea71585fbf923cc2f1410cd3919', 'run_with_drives_2_known_weight_no_force.mat': 'c7f1a54252e422781285824a98784f4e',
         'run_with_drives_3_empty_dipper_no_force.mat': 'ea12f1c6743aa54eeb71be37cda42e90', 'run_with_drives_4_known_weight_no_force.mat': 'fab1b0b8051a82335076b38ebc0e4a0a',
         'run_with_drives_5_full_dipper_no_force.mat': 'd3f349c6fb1d28d88e3c687dc997b8b6', 'run_with_drives_6_empty_dipper_no_force.mat': '80c06438257ac6101b78061dbd934f85',
         'run_01_healthy_first_check.mat': '5a7ee2b4d9ee63685b4835bf52877fdd', 'run_08_healthy_digging.mat': 'e35ead6e6388e68b5e2321ea212486bc'}


def md5(f):
    return hashlib.md5(open(f, 'rb').read()).hexdigest()


def which_pass(number, E, setting, n=SHOVELS):
    """True where a shovel passes: [shovel, signal, noise case, sensor set, filter], every filter at its fixed setting. A shovel that failed has not passed."""
    ok = np.zeros((n, 2, 2, 4, 5), bool)
    for j, c in enumerate(NOISE):
        for k, s in enumerate(ALL_SETS):
            for f, name in enumerate(FILTERS):
                ok[number, :, j, k, f] = E[:, :, j, k, f, SETTINGS.index(setting[c][s][name])] <= LIMIT
    return ok


def verdict(k):
    return 'enough' if k >= ENOUGH else 'not enough' if k <= NOT_ENOUGH else 'undecided'


def sensors(ok, case, filters):
    """The first set that is enough with at least one of these filters, for both motor signals. A set before it that is undecided is named too."""
    k = ok.sum(0).min(0)[NOISE.index(case)]; best = {}                         # the weaker motor signal
    for i, s in enumerate(SETS):
        v = [verdict(k[i, FILTERS.index(f)]) for f in filters]; best[s] = next(x for x in ('enough', 'undecided', 'not enough') if x in v)
    first = next((s for s in SETS if best[s] == 'enough'), None); return best, first or 'none', [s for s in SETS[:SETS.index(first) if first else 3] if best[s] == 'undecided']


def more(ok, case, a, b):
    """How many more shovels pass with filter b than with filter a, motors only: share and half of its 95 % range, for each motor signal."""
    x = ok[:, :, NOISE.index(case), 0]; d = x[:, :, FILTERS.index(b)].astype(float) - x[:, :, FILTERS.index(a)]; return d.mean(0), 1.96*d.std(0, ddof=1)/np.sqrt(len(d))


def clearly_better(ok, case, a, b):
    m, w = more(ok, case, a, b); return bool((m - w > CLEARLY).all())


def best_filter(ok, cases):
    """The simplest filter for which no other one is clearly better in any of these noise cases, and who beats the others."""
    beaten = {a: [f'{b} ({c})' for c in cases for b in AT_ONCE if b != a and clearly_better(ok, c, a, b)] for a in AT_ONCE}; return next((a for a in AT_ONCE if not beaten[a]), 'none'), beaten


def simscape(S, case, which, name):
    return max(max(v['middle']) for v in S[case][which][name].values())


def compare(ok, S, P, quiet=False):
    """Every count against its predicted range, every Simscape error against its predicted value."""
    missed = []; K = ok.sum(0)
    for j, c in enumerate(NOISE):
        for k, s in enumerate(ALL_SETS):
            for f, name in enumerate(FILTERS):
                p = P['shovels that pass, of 1000'][c][s][name]; n = [int(K[i, j, k, f]) for i in range(2)]; good = [p[q]['low'] <= n[i] <= p[q]['high'] for i, q in enumerate(SIGNALS)]
                a, b = S[c][s][name], P['simscape'][c][s][name]; far = max(abs(x - y) for h in b for x, y in zip(a[h]['middle'], b[h]['middle'])); missed += [] if all(good) and far <= TOL else [f'{c} | {s} | {name}']
                if not quiet: print(f"  {'holds ' if all(good) and far <= TOL else 'MISSED'}  {c:6s}{s:37s}{name:22s}" + ' '.join(f"{x:5d} ({p[q]['low']} to {p[q]['high']})" for x, q in zip(n, SIGNALS)) + f'   Simscape at most {simscape(S, c, s, name):.1f} %, {far:.2f} from the prediction')
    return missed


def checks(folder, z, setting, S, X):
    """Section 7. Returns the checks that fail."""
    bad = []

    def check(name, ok, text):
        bad.extend([] if ok else [name]); print(f"  {'PASS' if ok else 'FAIL'}  {name:24s} {text}")
    L = [x.split(None, 1) for x in open(os.path.join(HERE, 'locked_files_md5.txt')).read().splitlines() if x.strip()]; wrong = [f for m, f in L if md5(os.path.join(TOP, f)) != m]; check('locked files', not wrong, f'{len(L)} files, changed: {wrong or "none"}')
    wrong = [f for f, m in SAVED.items() if md5(os.path.join(folder, f)) != m]; check('saved Simscape runs', not wrong, f'{len(SAVED)} files, not the right ones: {wrong or "none"}')
    different = len(np.unique(z['shovels'], axis=0)); check('random shovels', int(z['drawn']) == SHOVELS == len(z['number']) + len(z['failed']) and different == len(z['number']), f'{int(z["drawn"])} drawn, {different} different ones, {len(z["failed"])} failed')
    check('order of the table', z['errors'].shape[1:] == (2, 2, 4, 5, 14) and list(z['cases']) == NOISE, f'{z["errors"].shape}, {list(z["cases"])}'); e = z['errors']; check('calculations', bool(np.isfinite(e).all()), f'{int((~np.isfinite(e)).sum())} of {e.size} without a number; they would count as not passed')
    n = sum(len(v) for c in S.values() for s in c.values() for v in s.values()); check('saved Simscape cases', n == 2*4*5*4, f'{n} cases')
    if X is None: return bad
    same = list(X['number']) == list(z['number'][:MATLAB_RUNS]) and X['python'].shape == X['matlab'].shape == (MATLAB_RUNS, 2, 2, 4, 5, 3); check('shovels in MATLAB', same, f'{len(X["number"])} shovels')
    far = np.abs(X['python'] - z['fixed'][:MATLAB_RUNS]).max() if same else np.inf; check('the same Python errors', far < 1e-4, f'largest difference {far:.1e}'); check('machine checks, MATLAB', bool(X['machine_checks_pass'].all()), f'{int(X["machine_checks_pass"].sum())} of {len(X["number"])}'); return bad


def chosen(ok, out):
    """Sensors and filters that the rule has chosen, for each noise case: the ones that MATLAB has to confirm. If no set is enough, the motors alone."""
    L = []
    for c in NOISE:
        L.append((c, out[c, 'half a second later'] if out[c, 'half a second later'] != 'none' else SETS[0], WAITS)); s = out[c, 'at once']; k = ok.sum(0).min(0)[NOISE.index(c)]
        if s != 'none': L.append((c, s, next(f for f in AT_ONCE if verdict(k[SETS.index(s), FILTERS.index(f)]) == 'enough')))
        L += [(c, SETS[0], f) for f in (out[c + ' signals'], out['BOTH TOGETHER']) if f != 'none']
    return list(dict.fromkeys(L))


def confirmed(X, L):
    """Largest difference between Simscape and Python for every choice in L, and whether all of them are within the limit in every run."""
    d = np.abs(X['matlab'] - X['python'])[..., 0]; far = {x: float(d[:, :, NOISE.index(x[0]), ALL_SETS.index(x[1]), FILTERS.index(x[2])].max()) for x in L}; return far, bool(len(d) == MATLAB_RUNS and all(v <= MATLAB_LIMIT for v in far.values()))


def report(ok, S, X):
    print('\nSENSORS, by the rule'); out = {}
    for c in NOISE:
        for when, filters in (('half a second later', [WAITS]), ('at once', AT_ONCE)):
            best, first, open_ = sensors(ok, c, filters); out[c, when] = first; print(f'   {c} signals, force {when}: {first.upper()}' + (f'   (undecided before it: {", ".join(open_)})' if open_ else '') + '   ' + '; '.join(f'{s}: {v}' for s, v in best.items()))
    print('\nFILTER for the force at once, motors only, by the rule')
    for name, cases in (('quiet signals', ['quiet']), ('rough signals', ['rough']), ('BOTH TOGETHER', NOISE)):
        a, beaten = best_filter(ok, cases); out[name] = a; print(f'   {name}: {a.upper()}' + ''.join(f'\n        {x} is clearly worse than {", ".join(b)}' for x, b in beaten.items() if b))
    for c in NOISE:
        for i, a in enumerate(AT_ONCE):
            for b in AT_ONCE[i + 1:]:
                m, w = more(ok, c, a, b); print(f'        {c:6s}{a:22s} to {b:22s}: ' + ' | '.join(f'{1000*x:+5.0f} of 1,000 ({1000*(x - y):+.0f} to {1000*(x + y):+.0f})' for x, y in zip(m, w)))
    print('\nCHECK with the saved Simscape run, motors only, largest of all heat cases and both motor signals')
    for name in dict.fromkeys([WAITS, out['quiet signals'], out['rough signals'], out['BOTH TOGETHER']]):
        if name in FILTERS:
            e = {c: simscape(S, c, SETS[0], name) for c in NOISE}; print(f"   {name}: " + ', '.join(f'{c} {x:.1f} %' for c, x in e.items()) + ('   within the limit' if max(e.values()) <= LIMIT else '   NOT SETTLED: above the limit'))
    if X is None: print('\nMATLAB: not there yet, so nothing is confirmed'); return out
    far, yes = confirmed(X, chosen(ok, out)); print(f'\nMATLAB, {len(X["number"])} new runs: largest difference to Python of the error, both motor signals (allowed {MATLAB_LIMIT:g}, expected below {MATLAB_EXPECTED:g} % of the largest digging force)')
    for (c, s, f), v in far.items():
        j, k, h = NOISE.index(c), ALL_SETS.index(s), FILTERS.index(f); a, b = ((X[n][:, :, j, k, h, 0] <= LIMIT).sum(0) for n in ('python', 'matlab')); print(f'   {c:6s}{s:37s}{f:22s}{v:7.3f}   shovels that pass: Python {a[0]} and {a[1]}, MATLAB {b[0]} and {b[1]}' + ('' if v <= MATLAB_EXPECTED else '   MORE THAN EXPECTED'))
    print(f'   ANSWER {"CONFIRMED" if yes else "NOT CONFIRMED"} BY MATLAB'); return out


def self_test(P):
    n = SHOVELS; good = True

    def is_(text, got, want):
        nonlocal good; good &= got == want; print(f"  {'PASS' if got == want else 'FAIL'}  {text}: {got}")

    def world(k):
        """The first k shovels pass; k: number or function of (signal, case, set, filter)."""
        ok = np.zeros((n, 2, 2, 4, 5), bool)
        for i in np.ndindex(2, 2, 4, 5): ok[(slice(0, k(*i) if callable(k) else k),) + i] = True
        return ok
    p = P['shovels that pass, of 1000']; mid = lambda q, c, s, f: (lambda r: (r['low'] + r['high'])//2)(p[NOISE[c]][ALL_SETS[s]][FILTERS[f]][SIGNALS[q]]); S = copy.deepcopy(P['simscape'])
    is_('outcomes in the middle of the predictions are counted as predicted', compare(world(mid), S, P, quiet=True), [])
    is_('919, 918, 881, 880 shovels', [verdict(k) for k in (919, 918, 881, 880)], ['enough', 'undecided', 'undecided', 'not enough'])
    a = lambda k: sensors(world(k), 'quiet', AT_ONCE)[1:]
    is_('nobody passes', a(0), ('none', [])); is_('one motor signal is not enough', a(lambda q, c, s, f: 950 if q == 0 else 700), ('none', [])); is_('one filter that is enough is sufficient', a(lambda q, c, s, f: 919 if f == 2 else 100), (SETS[0], []))
    is_('the average does not count for "at once"', a(lambda q, c, s, f: 990 if f == 4 else 100), ('none', [])); is_('an undecided set before the answer is named', a(lambda q, c, s, f: 919 if s == 1 else 900), (SETS[1], [SETS[0]]))
    is_('the corrected rope stretch cannot be the answer', a(lambda q, c, s, f: 990 if s == 3 else 100), ('none', [])); is_('the other noise case does not count', a(lambda q, c, s, f: 990 if c == 1 else 100), ('none', []))
    b = lambda k, cases=('quiet',): best_filter(world(k), list(cases))[0]
    is_('60 more shovels are not clearly more, 70 are', [b(lambda q, c, s, f: 800 + x*(f == 1)) for x in (60, 70)], ['observer', 'low-pass']); is_('70 more with one motor signal only', b(lambda q, c, s, f: 800 + 70*(f == 1 and q == 0)), 'observer')
    is_('the simplest of two that beat the observer', b(lambda q, c, s, f: (800, 880, 900, 700, 990)[f]), 'low-pass'); is_('a later one beats all before it', b(lambda q, c, s, f: (700, 780, 860, 700, 990)[f]), 'Kalman, steady load')
    is_('beaten in one of two noise cases', b(lambda q, c, s, f: 900 if c == 0 else (700, 800, 800, 800, 990)[f], NOISE), 'low-pass')
    ok = world(mid); ok[:, 1, 1, 0, 0] = True; S['quiet'][SETS[2]]['low-pass']['cold, then hot']['middle'][0] += 1.1
    is_('two planted misses', compare(ok, S, P, quiet=True), [f'quiet | {SETS[2]} | low-pass', f'rough | {SETS[0]} | observer'])
    s = {c: {a: {f: 5. for f in FILTERS} for a in ALL_SETS} for c in NOISE}; E = np.full((3, 2, 2, 4, 5, 14), 9.); E[1, 0, 0, 0, 0, 3] = 10.1; x = which_pass(np.array([0, 5, 9]), E, s)
    is_('missing shovels have not passed, 10.1 % has not passed', (int(x.sum()), bool(x[5, 0, 0, 0, 0]), bool(x[5, 0, 0, 0, 1]), bool(x[1].any())), (3*80 - 1, False, True, False))
    out = {('quiet', 'half a second later'): SETS[0], ('rough', 'half a second later'): 'none', ('quiet', 'at once'): SETS[1], ('rough', 'at once'): 'none', 'quiet signals': 'observer', 'rough signals': 'low-pass', 'BOTH TOGETHER': 'low-pass'}
    L = chosen(world(lambda q, c, s, f: 950 if (c, s, f) == (0, 1, 2) else 100), out)
    is_('what MATLAB has to confirm', L, [('quiet', SETS[0], WAITS), ('quiet', SETS[1], AT_ONCE[2]), ('quiet', SETS[0], 'observer'), ('quiet', SETS[0], 'low-pass'), ('rough', SETS[0], WAITS), ('rough', SETS[0], 'low-pass')])
    X = dict(python=np.full((59, 2, 2, 4, 5, 3), 5.), matlab=np.full((59, 2, 2, 4, 5, 3), 5.9)); y = [confirmed(X, L)[1]]; X['matlab'][7, 0, 0, 2] = 9.; y.append(confirmed(X, L)[1]); X['matlab'][58, 1, 1, 0, 1, 0] = 3.9; y.append(confirmed(X, L)[1])
    is_('0.9 % is confirmed, a set that was not chosen does not count, one run with 1.1 % is not confirmed', y, [True, True, False]); is_('58 runs do not confirm', confirmed({k: v[:58] for k, v in X.items()}, L[:1])[1], False); return bool(good)


if __name__ == '__main__':
    P = json.load(open(os.path.join(HERE, 'design', 'predictions.json'))); P['simscape'] = json.load(open(os.path.join(HERE, 'design', 'predicted_simscape_digging_run.json')))['judged']
    if '--self-test' in sys.argv:
        ok = self_test(P); print('SELF-TEST:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
    setting = json.load(open(os.path.join(HERE, 'design', 'filter_settings.json'))); z = np.load(os.path.join(HERE, 'results', 'random_shovels.npz')); S = json.load(open(os.path.join(HERE, 'results', 'simscape_digging_run.json')))['judged']
    X = None if '--without-matlab' in sys.argv else np.load(os.path.join(HERE, 'results', 'matlab_against_python.npz')); print('A. Checks of section 7'); bad = checks(sys.argv[1], z, setting, S, X)
    if bad:
        sys.exit(f'Failed: {bad}. No result is read.')
    ok = which_pass(z['number'], z['errors'], setting); print('\nB. Predictions of section 6: shovels that pass (prediction), electric power and torque value'); m = compare(ok, S, P); print(f'  -> missed: {m or "none"}'); print('\nC. ANSWERS BY THE RULE OF SECTION 5'); report(ok, S, X)
