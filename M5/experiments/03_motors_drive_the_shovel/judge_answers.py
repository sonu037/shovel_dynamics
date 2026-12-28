# Which motor signals still give the digging force? Checks the files, compares everything with the predictions and gives the answers by the rule that was fixed
# before the run. Plan: test_plan.md in this folder (rule in section 5, predictions in section 6, checks in section 7). The limits below are typed from the plan
# and must not be edited after results have been seen.
#   python judge_answers.py                      reads the five files of the 1,000 shovels and matlab_against_python.npz in results/
#   python judge_answers.py --without-matlab     the same while the MATLAB runs are not finished; their part of the rule stays open
#   python judge_answers.py --self-test          the rule on made-up outcomes, and planted mistakes that must be caught
# Writes nothing. Exit code 0 only if every check of the files passes. A missed prediction is printed, not hidden.
import hashlib, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.join(HERE, '..', '..', '..')
START, SHOVELS, LIMIT, ENOUGH, NOT_ENOUGH = 202612281626, 1000, 10.0, 919, 880                   # start number; shovels drawn; % of the largest digging force; shovels that pass
WAYS = ['electric power', 'plain torque value', 'torque value, drive corrects for heat', 'torque value and power together']
ALL_WAYS = WAYS + ['exact motor forces', 'together, field curve not known']    # the last two are looked at only
NOISE = ['quiet', 'rough']                                                     # columns 1 and 2 of the table; column 0 is the motor part alone, looked at only
JUDGED = {'smooth': ('smooth ground', 1.), 'hard': ('hard spots', 1.)}         # file: ground, field curve
WHAT_IF = {'smooth_october': ('smooth ground', .2), 'hard_october': ('hard spots', .2), 'stuck': ('stuck for 10 seconds', 1.)}
AT_LIMIT = {'hoist': (.07, .28), 'crowd': (.135, .54)}                         # share of the time at the torque limit with hard spots: half to double of the published 14 % and 27 %
MATLAB_RUNS, MATLAB_HEAT_RUNS, MATLAB_LIMIT, MATLAB_EXPECTED = 59, 10, 1.0, .1 # plain drives; drives that correct for heat; how far the error may differ, and does by the prediction [% of the largest digging force]


def md5(f):
    return hashlib.md5(open(f, 'rb').read()).hexdigest()


def passed(z):
    """Shovels that pass: [way, noise]. A shovel whose calculation failed has not passed."""
    return (z['errors'][:, :, 1:, 0] <= LIMIT).sum(0)


def verdict(k):
    return 'enough' if k >= ENOUGH else 'not enough' if k <= NOT_ENOUGH else 'undecided'


def answers(Z):
    """The worst of the four cases counts, for every way."""
    k = {(g, c): passed(Z[g])[:4, j] for g in JUDGED for j, c in enumerate(NOISE)}; out = {}
    for i, w in enumerate(WAYS):
        case = min(k, key=lambda x: k[x][i]); out[w] = (int(k[case][i]), case, verdict(k[case][i]))
    return out


def hard_enough(work, names):
    """Do the simulated motors work as hard as real ones? The middle shovel on ground with hard spots."""
    m = {k: float(np.median(work[:, names.index(f'share of the time at the limit, {k}')])) for k in AT_LIMIT}; return m, {k: AT_LIMIT[k][0] <= m[k] <= AT_LIMIT[k][1] for k in m}


def matlab(X):
    """Largest difference of the error between Simscape and Python for every way, and whether it is confirmed."""
    d = np.abs(X['matlab'] - X['python'])[:, :4, 1:, 0]; far, yes = {}, {}
    for i, w in enumerate(WAYS):
        k = X['corrected'] == (i == 2); need = MATLAB_HEAT_RUNS if i == 2 else MATLAB_RUNS; x = d[k, i]; far[w] = float(x.max()) if len(x) else np.inf; yes[w] = bool(len(x) >= need and np.isfinite(x).all() and (x <= MATLAB_LIMIT).all())
    return far, yes


def compare(Z, P, quiet=False):
    """Every count against its predicted range."""
    missed = []
    for f in {**JUDGED, **WHAT_IF}:
        k = passed(Z[f])
        for i, w in enumerate(ALL_WAYS):
            p = P['shovels that pass, of 1000'][f][w]; ok = [p[c]['low'] <= k[i, j] <= p[c]['high'] for j, c in enumerate(NOISE)]; missed += [] if all(ok) else [f'{f} | {w}']
            if not quiet: print(f"  {'holds ' if all(ok) else 'MISSED'}  {f:15s}{w:39s}" + '   '.join(f"{c} {k[i, j]:5d} ({p[c]['low']} to {p[c]['high']})" for j, c in enumerate(NOISE)))
    return missed


def checks(Z, X):
    """Section 7. Returns the checks that fail."""
    bad = []

    def check(name, ok, text):
        bad.extend([] if ok else [name]); print(f"  {'PASS' if ok else 'FAIL'}  {name:26s} {text}")
    L = [x.split(None, 1) for x in open(os.path.join(HERE, 'locked_files_md5.txt')).read().splitlines() if x.strip()]; wrong = [f for m, f in L if md5(os.path.join(TOP, f)) != m]; check('locked files', len(L) > 0 and not wrong, f'{len(L)} files, changed: {wrong or "none"}')
    for f, (ground, curve) in {**JUDGED, **WHAT_IF}.items():
        z = Z[f]; n = len(z['number']); different = len(np.unique(z['shovels'], axis=0))
        check(f'shovels, {f}', int(z['start']) == START and str(z['ground']) == ground and float(z['field_curve']) == curve and int(z['drawn']) == SHOVELS == n + len(z['failed']) and different == n, f"{int(z['drawn'])} drawn, {different} different ones, {len(z['failed'])} failed")
        e = z['errors']; check(f'table, {f}', e.shape[1:] == (6, 3, 2) and [str(x) for x in z['ways']] == ALL_WAYS and [str(x) for x in z['cases']][1:] == NOISE and bool(np.isfinite(e).all()), f'{e.shape}, {int((~np.isfinite(e)).sum())} without a number')
    a, b = Z['smooth']['shovels'], Z['hard']['shovels']; j = [i for i, n in enumerate(Z['hard']['size_names']) if str(n) not in ('yield_speed', 'motions drawn')]; both = np.intersect1d(Z['smooth']['number'], Z['hard']['number'])
    x, y = (z['shovels'][np.isin(z['number'], both)][:, j] for z in (Z['smooth'], Z['hard'])); check('same shovels on both', bool(np.array_equal(x, y)), f'{len(both)} shovels, {len(j)} sizes each')
    if X is None: return bad
    p, h = X['number'][X['corrected'] == 0], X['number'][X['corrected'] == 1]; check('shovels in MATLAB', list(p) == list(range(MATLAB_RUNS)) and list(h) == list(range(MATLAB_HEAT_RUNS)) and int(X['start']) == START, f'{len(p)} with plain drives, {len(h)} with drives that correct for heat')
    where = {int(n): i for i, n in enumerate(Z['hard']['number'])}; far = max(np.abs(X['python'][i] - Z['hard']['errors'][where[int(n)]]).max() if int(n) in where else np.inf for i, n in enumerate(X['number'])); check('the same Python errors', far < 1e-4, f'largest difference {far:.1e}')
    check('machine checks, MATLAB', bool(X['machine_checks_pass'].all()), f"{int(X['machine_checks_pass'].sum())} of {len(X['number'])}"); return bad


def report(Z, X):
    print('\nANSWER FOR EVERY WAY, by the rule: the worst of four cases counts'); A = answers(Z); far, yes = matlab(X) if X is not None else ({}, {})
    for w, (n, (g, c), v) in A.items():
        print(f'   {w:39s}{v.upper():11s} {n} of 1,000 ({JUDGED[g][0]}, {c} signals)' + (f'   MATLAB: at most {far[w]:.3f} % from Python, {"CONFIRMED" if yes[w] else "NOT CONFIRMED"}' + ('' if far[w] <= MATLAB_EXPECTED else ', more than expected') if X is not None else '   MATLAB: open'))
    m, ok = hard_enough(Z['hard']['work'], [str(x) for x in Z['hard']['work_names']]); print('\nREAL-SHOVEL CHECK, share of the time at the torque limit, middle shovel, hard spots'); [print(f'   {k}: {100*m[k]:.1f} % (allowed {100*AT_LIMIT[k][0]:g} to {100*AT_LIMIT[k][1]:g} %) -> {"PASS" if ok[k] else "NOT REACHED"}') for k in m]
    print('\nMIDDLE ERROR, % of the largest digging force and kN (90 % of the shovels below), and what the motor part alone costs')
    for f in {**JUDGED, **WHAT_IF}:
        e = Z[f]['errors']
        for i, w in enumerate(ALL_WAYS): print(f'   {f:15s}{w:39s}' + '   '.join(f'{c} {np.median(e[:, i, j, 0]):5.2f} % {np.median(e[:, i, j, 1]):6.1f} kN ({np.quantile(e[:, i, j, 0], .9):5.2f} %)' for j, c in enumerate(['motor part'] + NOISE)))
    return A


def self_test(P):
    good = True

    def is_(text, got, want):
        nonlocal good; good &= got == want; print(f"  {'PASS' if got == want else 'FAIL'}  {text}: {got}")

    def world(k):
        """The first k shovels pass. k: number or function of (file, way, noise)."""
        Z = {}
        for f in {**JUDGED, **WHAT_IF}:
            e = np.full((SHOVELS, 6, 3, 2), 11.)
            for i, j in np.ndindex(6, 2): e[:k(f, i, j) if callable(k) else k, i, j + 1, 0] = 9.9
            Z[f] = dict(errors=e)
        return Z
    p = P['shovels that pass, of 1000']; mid = lambda f, i, j: (p[f][ALL_WAYS[i]][NOISE[j]]['low'] + p[f][ALL_WAYS[i]][NOISE[j]]['high'])//2
    is_('outcomes in the middle of the predictions are counted as predicted', compare(world(mid), P, quiet=True), [])
    is_('919, 918, 881, 880 shovels', [verdict(k) for k in (919, 918, 881, 880)], ['enough', 'undecided', 'undecided', 'not enough'])
    a = lambda k: [v for _, _, v in answers(world(k)).values()]
    is_('all pass', a(1000), ['enough']*4); is_('one bad case is enough to fail', a(lambda f, i, j: 700 if (f, i, j) == ('hard', 0, 1) else 950), ['not enough', 'enough', 'enough', 'enough'])
    is_('the worst case is named', answers(world(lambda f, i, j: 900 if (f, i, j) == ('smooth', 3, 0) else 950))[WAYS[3]], (900, ('smooth', 'quiet'), 'undecided'))
    is_('a what-if case does not count', a(lambda f, i, j: 100 if f in WHAT_IF else 950), ['enough']*4); is_('the motor part alone does not count', a(lambda f, i, j: 950), ['enough']*4)
    Z = world(mid); Z['hard']['errors'][:, 2, 1, 0] = 11.; Z['stuck']['errors'][:, 1, 2, 0] = 1.; is_('two planted misses', compare(Z, P, quiet=True), ['hard | ' + WAYS[2], 'stuck | ' + WAYS[1]])
    Z = world(1000); Z['hard']['errors'][:90, 0, 1, 0] = np.nan; is_('a missing number has not passed', answers(Z)[WAYS[0]][::2], (910, 'undecided')); Z['hard']['errors'][0, 1, 1, 0] = 10.; Z['hard']['errors'][1, 1, 1, 0] = 10.001; is_('10 % passes, 10.001 % does not', answers(Z)[WAYS[1]][0], 999)
    names = [f'share of the time at the limit, {k}' for k in AT_LIMIT]; h = lambda a, b: list(hard_enough(np.array([[a, b]]*3), names)[1].values())
    is_('as hard as a real shovel: 14 and 27 %, 6.9 and 27 %, 14 and 13 %, 29 and 55 %', [h(.14, .27), h(.069, .27), h(.14, .13), h(.29, .55)], [[True, True], [False, True], [True, False], [False, False]])
    X = dict(python=np.full((69, 6, 3, 2), 5.), matlab=np.full((69, 6, 3, 2), 5.9), corrected=np.r_[np.zeros(59, int), np.ones(10, int)]); y = lambda: list(matlab(X)[1].values()); is_('0.9 % is confirmed', y(), [True]*4)
    X['matlab'][58, 3, 2, 0] = 6.1; X['matlab'][3, 2, 1, 0] = 99.; X['matlab'][5, 5, 1, 0] = 99.; is_('1.1 % in one run; the heat-correcting way does not count in runs with plain drives, looked-at ways never', y(), [True, True, True, False])
    is_('58 runs do not confirm', list(matlab({k: v[1:] for k, v in X.items()})[1].values()), [False, False, True, False]); is_('no run with a drive that corrects for heat', matlab({k: v[:59] for k, v in X.items()})[1][WAYS[2]], False); return bool(good)


if __name__ == '__main__':
    P = json.load(open(os.path.join(HERE, 'design', 'predictions.json')))
    if '--self-test' in sys.argv:
        ok = self_test(P); print('SELF-TEST:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
    Z = {f: dict(np.load(os.path.join(HERE, 'results', f'shovels_{f}.npz'))) for f in {**JUDGED, **WHAT_IF}}; X = None if '--without-matlab' in sys.argv else dict(np.load(os.path.join(HERE, 'results', 'matlab_against_python.npz')))
    print('A. Checks of section 7'); bad = checks(Z, X)
    if bad: sys.exit(f'Failed: {bad}. No result is read.')
    print('\nB. Predictions of section 6: shovels that pass (prediction)'); m = compare(Z, P); print(f'  -> missed: {m or "none"}'); print('\nC. ANSWERS BY THE RULE OF SECTION 5'); report(Z, X)
