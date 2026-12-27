# Which calibration does the shovel model need? Checks the files, compares everything with the predictions and gives the answers by the fixed rule.
# Plan: test_plan.md in this folder (rule in section 5, predictions in section 6, checks in section 7). The limits below are typed from the plan and must
# not be edited after results have been seen.
#   python compare_with_predictions.py <folder with the eight saved runs>       reads results/random_shovels_start<START>.* and results/simscape_shovel.json
#   python compare_with_predictions.py --self-test                              the rule on made-up outcomes, and planted mistakes that must be caught
# Writes nothing. Exit code 0 only if every check of section 7 passes. A missed prediction is printed, not hidden.
import copy, hashlib, json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.join(HERE, '..', '..', '..')
START, SHOVELS, NEED, LIMIT = 202612271441, 400, 372, 10.0             # UTC minute of the approval; shovels drawn, shovels that must pass; % of the largest digging force
ORDER = ['1. none', '2. empty dipper, simple', '3. empty dipper, full', '4. steel weight', '5. full dipper', '6. full dipper and a daily check']      # least work first
TEXTBOOK, DATA, SIGNALS = 'number 5 with the simple textbook model', ('good', 'rough'), ('electric power', 'torque value, drive corrects for heat')
TROUBLE = ['tilt 1 degree', 'friction 20 %', 'distances twice as bad']
TOL = 1.0                                                              # prediction of an error of the Simscape shovel, % of the largest digging force
SAVED = {'run_with_drives_1_empty_dipper_no_force.mat': '1d687ea71585fbf923cc2f1410cd3919', 'run_with_drives_2_known_weight_no_force.mat': 'c7f1a54252e422781285824a98784f4e', 'run_with_drives_3_empty_dipper_no_force.mat': 'ea12f1c6743aa54eeb71be37cda42e90', 'run_with_drives_4_known_weight_no_force.mat': 'fab1b0b8051a82335076b38ebc0e4a0a',
         'run_with_drives_5_full_dipper_no_force.mat': 'd3f349c6fb1d28d88e3c687dc997b8b6', 'run_with_drives_6_empty_dipper_no_force.mat': '80c06438257ac6101b78061dbd934f85', 'run_01_healthy_first_check.mat': '5a7ee2b4d9ee63685b4835bf52877fdd', 'run_08_healthy_digging.mat': 'e35ead6e6388e68b5e2321ea212486bc'}


def md5(f):
    return hashlib.md5(open(f, 'rb').read()).hexdigest()


def passed(J, case, calibration):
    """Shovels that pass with the weaker of the two motor signals (points 1 and 2 of the rule)."""
    return min(J[case][s][calibration]['passed'] for s in SIGNALS)


def verdict(J, S, data, c):
    """The rule of section 5 for one calibration."""
    if passed(J, data, c) < NEED:
        return 'NOT ENOUGH'
    return 'ENOUGH' if max(max(S[data][s][c].values()) for s in SIGNALS) <= LIMIT else 'NOT SETTLED'


def answer(J, S, data):
    """The first calibration that is enough. One before it that is not settled is named too, because it could have been the answer."""
    v = {c: verdict(J, S, data, c) for c in ORDER}; first = next((c for c in ORDER if v[c] == 'ENOUGH'), None); open_ = [c for c in ORDER[:ORDER.index(first) if first else 6] if v[c] == 'NOT SETTLED']
    return v, first or ('not settled' if open_ else 'none'), open_


def control(J, data, c):
    """What must be controlled: the case falls below the limit because of it."""
    return {t: ('MUST be controlled' if passed(J, f'{data}, {t}', c) < NEED else 'not critical') for t in TROUBLE}


def compare(J, S, P, quiet=False):
    """Every count against its predicted range, every Simscape error against its predicted value."""
    missed = []
    for case, d in P['random shovels'].items():
        for s, rows in d.items():
            for c, p in rows.items():
                k = J[case][s][c]['passed']; ok = p['low'] <= k <= p['high']; missed += [] if ok else [f'{case} | {s} | {c}']
                if not quiet: print(f"  {'holds ' if ok else 'MISSED'}  {case:32s}{s:42s}{c:42s}{k:4d} ({p['low']} to {p['high']})")
    for data in DATA:
        for s in SIGNALS:
            for c, p in P['simscape shovel'][data][s].items():
                e = S[data][s][c]; ok = max(abs(e[h] - p[h]) for h in p) <= TOL; missed += [] if ok else [f'Simscape {data} | {s} | {c}']
                if not quiet: print(f"  {'holds ' if ok else 'MISSED'}  Simscape, {data:22s}{s:42s}{c:42s}" + ', '.join(f'{e[h]:.2f} ({p[h]:.2f})' for h in p))
    return missed


def checks(folder, J, z, R):
    """Section 7. Returns the checks that fail."""
    bad = []

    def check(name, ok, text):
        bad.extend([] if ok else [name]); print(f"  {'PASS' if ok else 'FAIL'}  {name:28s} {text}")
    L = [x.split(None, 1) for x in open(os.path.join(HERE, 'locked_files_md5.txt')).read().splitlines() if x.strip()]; wrong = [f for m, f in L if md5(os.path.join(TOP, f)) != m]; check('locked files', not wrong, f'{len(L)} files, changed: {wrong or "none"}')
    wrong = [f for f, m in SAVED.items() if md5(os.path.join(folder, f)) != m]; check('saved Simscape runs', not wrong, f'{len(SAVED)} files, not the right ones: {wrong or "none"}')
    different = len(np.unique(z['shovels'], axis=0)); check('random shovels', different == len(z['shovels']) == SHOVELS, f'{different} different shovels'); e = z['results'][..., 0]
    check('calculations', True, f'{int((~np.isfinite(e)).sum())} of {e.size} failed; they count as not passed')
    again = all(int((e[:, i, j, k] <= LIMIT).sum()) == J[c][s][n]['passed'] for i, c in enumerate(J) for j, s in enumerate(J[c]) for k, n in enumerate(J[c][s])); check('counts', again, 'counted again from the saved errors')
    n = sum(len(v) for d in R['judged'].values() for s in d.values() for v in s.values()); check('Simscape cases', n == 2*2*7*4, f'{n} errors'); return bad


def report(J, S):
    for data in DATA:
        v, a, open_ = answer(J, S, data); print(f'\n   {data.upper()} MACHINE DATA. ANSWER: {a}' + (f' (not settled before it: {open_})' if open_ else ''))
        for c in ORDER + [TEXTBOOK]:
            print(f"     {c:42s} shovels {' and '.join(str(J[data][s][c]['passed']) for s in SIGNALS):12s} Simscape at most {max(max(S[data][s][c].values()) for s in SIGNALS):5.1f} %   {verdict(J, S, data, c)}" + ('   (looked at, not in the list)' if c == TEXTBOOK else ''))
        if a in ORDER:
            for t, w in control(J, data, a).items():
                print(f"     with {a}, {t:26s} {passed(J, f'{data}, {t}', a):4d} pass   {w}")


def self_test(P):
    J = {case: {s: {c: dict(passed=(p['low'] + p['high'])//2) for c, p in rows.items()} for s, rows in d.items()} for case, d in P['random shovels'].items()}; S = copy.deepcopy(P['simscape shovel']); good = compare(J, S, P, quiet=True) == []
    print(f"  {'PASS' if good else 'FAIL'}  outcomes in the middle of the predictions are all counted as predicted")

    def is_(text, got, want):
        nonlocal good; good &= got == want; print(f"  {'PASS' if got == want else 'FAIL'}  {text}: {got}")
    for d in DATA:
        for s in SIGNALS:
            for c in ORDER: J[d][s][c]['passed'] = 300; S[d][s][c] = {h: 5. for h in S[d][s][c]}
    a = lambda: answer(J, S, 'good')[1:]
    is_('nobody passes', a(), ('none', [])); J['good'][SIGNALS[0]][ORDER[3]]['passed'] = 372; is_('one motor signal is not enough', a(), ('none', []))
    J['good'][SIGNALS[1]][ORDER[3]]['passed'] = 372; is_('372 of 400 with both signals', a(), (ORDER[3], [])); J['good'][SIGNALS[1]][ORDER[3]]['passed'] = 371; is_('371 of 400', a(), ('none', [])); J['good'][SIGNALS[1]][ORDER[3]]['passed'] = 372
    S['good'][SIGNALS[1]][ORDER[3]]['hot, then cold'] = 10.1; is_('one Simscape case at 10.1 %', a(), ('not settled', [ORDER[3]]))
    for s in SIGNALS: J['good'][s][ORDER[5]]['passed'] = 390
    is_('a later one is enough', a(), (ORDER[5], [ORDER[3]])); J['good, tilt 1 degree'][SIGNALS[0]][ORDER[5]]['passed'] = 371; J['good, friction 20 %'][SIGNALS[0]][ORDER[5]]['passed'] = J['good, friction 20 %'][SIGNALS[1]][ORDER[5]]['passed'] = 372
    x = control(J, 'good', ORDER[5]); is_('tilt at 371, friction at 372', (x[TROUBLE[0]], x[TROUBLE[1]]), ('MUST be controlled', 'not critical'))
    K = copy.deepcopy(P['simscape shovel']); K['rough'][SIGNALS[0]][ORDER[2]]['cold, then hot'] += 1.1; J2 = {case: {s: {c: dict(passed=p['high']) for c, p in rows.items()} for s, rows in d.items()} for case, d in P['random shovels'].items()}; J2['rough'][SIGNALS[1]][ORDER[1]]['passed'] += 1
    is_('two planted misses', compare(J2, K, P, quiet=True), [f'rough | {SIGNALS[1]} | {ORDER[1]}', f'Simscape rough | {SIGNALS[0]} | {ORDER[2]}']); return good


if __name__ == '__main__':
    P = json.load(open(os.path.join(HERE, 'design', 'predictions.json')))
    if '--self-test' in sys.argv:
        ok = self_test(P); print('SELF-TEST:', 'PASS' if ok else 'FAIL'); sys.exit(0 if ok else 1)
    f = os.path.join(HERE, 'results', f'random_shovels_start{START}'); J = json.load(open(f + '.json')); z = np.load(f + '.npz'); R = json.load(open(os.path.join(HERE, 'results', 'simscape_shovel.json'))); S = R['judged']
    print('A. Checks of section 7'); bad = checks(sys.argv[1], J, z, R)
    if bad:
        sys.exit(f'Failed: {bad}. No result is read.')
    print('B. Predictions of section 6, value (prediction)'); m = compare(J, S, P); print(f'  -> missed: {m or "none"}'); print('C. ANSWERS BY THE RULE OF SECTION 5'); report(J, S)
