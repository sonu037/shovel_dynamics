# Load or machine condition: check the 14 Simscape runs, compare them with the predictions, and give the answers by the fixed rules.
# Plan: test_plan.md in this folder (rules in section 5, predictions in section 6, checks in section 7). The numbers and limits
# below are typed from the plan and must not be edited after results have been seen.
# Usage, from any folder (Python 3 with numpy and scipy):
#   compare_with_predictions.py               reads results/run_*.mat and results/shares_start202612240502.json
#   compare_with_predictions.py --self-test   the same on the Python model's own signals (must pass), then with planted mistakes
#                                             (each must be caught)
# Writes nothing. Exit code 0 only if every check of section 7 passes. A missed prediction is printed, not hidden.
import copy
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.io import loadmat
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'design')); sys.path.insert(0, os.path.join(HERE, '..', '09_rope_rack_plant', 'rev1'))
import predict_simscape_runs as plan              # noqa: E402  sets the three motions
import compare_simscape_with_python as audited    # noqa: E402  the machine checks of the audited experiment, not edited
from condition_model import CHANGES, TERMS, as_load, changed, from_table, g, length, read_terms, score, vector   # noqa: E402

START = 202612240502                               # UTC date and minute of the approval
STATES = {'healthy': 'healthy', 'worn_hoist_drive': 'hoist loss', 'worn_crowd_drive': 'crowd loss', 'saddle_friction': 'saddle friction',
          'slide_friction': 'slide friction', 'stuck_rock': 'dead weight'}         # name of the run: name in the design scripts
RUNS = ['healthy_first_check', *(s + '_second_check' for s in STATES), *(s + '_digging' for s in STATES), 'healthy_twin_load']
TABLES = loadmat(os.path.join(HERE, 'design', 'load_tables.mat'))
TABLES = {k: tuple(TABLES[k].T) for k in ('digging', 'twin')}
audited_load = g.load


def load(t, name):
    """The audited loads, and the two locked tables with the same smooth start."""
    return tuple(g.ramp(t)[0]*from_table(t, f) for f in TABLES[name]) if name in TABLES else audited_load(t, name)


g.load = load
for r_ in RUNS:                                    # tell the audited checks about the new runs: motion, force, point, machine
    motion_, load_, point_ = ('check 1', 'none', 'bail') if r_.endswith('first_check') else ('check 2', 'none', 'bail') if r_.endswith('second_check') \
        else ('digging', 'twin' if r_.endswith('twin_load') else 'digging', 'tip')
    state_ = next(s for s in STATES if r_.startswith(s))
    audited.p.RUNS[r_] = (motion_, load_, point_, changed(plan.P, vector(STATES[state_])))

# ---- limits of section 7 and rules of section 5
TRUTH_KN = 0.05
TWIN_SAME, TWIN_APART = 2.0, 20.0                  # kN RMS
SHARE, COST, FALSE, USABLE = 0.90, 10.0, 0.10, 0.05   # share named rightly, % of the largest digging force, false alarms, not usable
# ---- predictions of section 6; allowed difference 0.2 kN and 0.05 units (a unit is 1 point, 20 kN m, 5 kN or 1 t)
TOL_KN, TOL_UNIT = 0.2, 0.05
TRUE_MODEL = {'hoist loss': (6.0, 48.3, 0.0), 'crowd loss': (8.0, 21.6, 0.0), 'saddle friction': (2.0, 3.5, 0.0), 'slide friction': (2.0, 10.0, 0.0), 'dead weight': (2.0, 17.1, 0.0)}
WRONG_POINT = {'point at the outer edge': (5, 20.7), 'point as drawn': (5, 17.2), 'point at the centre': (4, 64.2)}
TWIN = (0.9, 0.6, 34.5, 48.3)


def with_speeds(o):
    """Adds what the design functions need: speed and acceleration of the crowd drive, and the direction of both drives."""
    P = plan.P; vc = o['dd'] - P['Rp']*o['qd']
    return dict(o, vc=vc, ac=o['ddd'] - P['Rp']*o['qdd'], sh=np.tanh(o['vh']/P['eps']), sc=np.tanh(vc/P['eps']))


def load_error(o, E, x=None):
    k = plan.on(o); f = as_load(o, E, x); return length((f[0] - o['Fx'])[k], (f[1] - o['Fy'])[k])


def truth(O, out):
    for r in ('healthy_second_check', 'healthy_digging'):
        f = as_load(O[r], plan.P); v = length(f[0] - O[r]['Fx'], f[1] - O[r]['Fy'])
        out.check(f'{r} truth', v < TRUTH_KN, f'a model that knows every true value is wrong by {v:.4f} kN ({TRUTH_KN})')


def twin(O):
    w, t = O['worn_hoist_drive_digging'], O['healthy_twin_load']; k = plan.on(w); rms = lambda v: float(np.sqrt(np.mean(v**2)))/1e3
    dx, dy = w['Fx'] - t['Fx'], w['Fy'] - t['Fy']
    return rms(w['Fh'] - t['Fh']), rms(w['Fm'] - t['Fm']), length(dx, dy), length(dx[k], dy[k])


def read_changes(O, E):
    """For every state: named as, score, the seven terms, load error while digging before and after the correction."""
    a = json.load(open(os.path.join(HERE, 'design', 'alarm_limits.json')))['main case']; C, limit = np.array(a['spread']), a['limit']
    x0 = read_terms([O['healthy_first_check']], E, 1); result = {}
    for run, state in STATES.items():
        x = read_terms([O[run + '_second_check']], E, 1) - x0; S = score(x, C)[0]; o = O[run + '_digging']
        result[state] = (TERMS[S.argmax()] if S.max() > limit else 'healthy', float(S.max()), x, load_error(o, E), load_error(o, E, x))
    return result


def predictions(O, out):
    v = twin(O); out.check('twin', all(abs(a - b) <= TOL_KN for a, b in zip(v, TWIN)), 'hoist, crowd, true loads, true loads while digging: ' + ', '.join(f'{a:.2f} ({b})' for a, b in zip(v, TWIN)) + ' kN')
    for label, E in plan.MODELS.items():
        R = read_changes(O, E); named = sum(R[s][0] == s for s in CHANGES)
        if label in WRONG_POINT:
            n, e = WRONG_POINT[label]; out.check(label, named == n and R['healthy'][0] == 'healthy' and abs(R['healthy'][3] - e) <= TOL_KN,
                                                 f"{named} of 5 changes named rightly ({n}), healthy shovel named {R['healthy'][0]}, its load error {R['healthy'][3]:.1f} kN ({e})")
        for s in STATES.values():
            name, S, x, before, after = R[s]; line = f'{s}: named {name}, score {S:.1f}, read {np.round(x, 2) + 0.0}, load error {before:.1f} -> {after:.1f} kN'
            if label not in WRONG_POINT and s in TRUE_MODEL:
                q, b, a = TRUE_MODEL[s]; other = np.delete(x, CHANGES[s][0])
                out.check(f'true {s}', name == s and abs(x[CHANGES[s][0]] - q) <= TOL_UNIT and np.abs(other).max() <= TOL_UNIT and abs(before - b) <= TOL_KN and abs(after - a) <= TOL_KN, f'{line}  (size {q}, {b} -> {a})')
            elif not out.quiet:
                print(f'              {label}, {line}')


def simscape_answers(O):
    """Question 1 with the twin, and the Simscape part of question 2 with the model that knows the true values."""
    v = twin(O); one = max(v[:2]) <= TWIN_SAME and v[2] > TWIN_APART; R = read_changes(O, plan.P)
    return one, all(R[s][0] == s for s in STATES.values())


def shares_answers(J):
    """Part B, main case: changes found in time, and whether Part B may be claimed. None if not."""
    m = J['main case']; claimed = all(len(J[c]['not usable']) <= USABLE*J[c]['false alarms'][1] for c in J); counts = m['false alarms'][3] <= FALSE
    found = [s for s in CHANGES if m[s]['smallest'] is not None and next(r for r in m[s]['rows'] if r['size'] == m[s]['smallest'])['low'] >= SHARE and m[s]['cost'] <= COST]
    return (found, counts) if claimed else None


def answer(simscape, shares):
    """Question 2 by the rule of section 5."""
    if shares is None:
        return 'NOT CLAIMED (more than 5 % of the shovels not usable)'
    found, counts = shares
    if not counts:
        return 'DOES NOT COUNT (too many false alarms)'
    if not found:
        return 'NO'
    return 'YES' if simscape and len(found) == len(CHANGES) else 'IN PART, found in time: ' + ', '.join(found) + ('' if simscape else ' (Simscape did not name every shovel rightly)')


def show_shares(J):
    for c, m in J.items():
        f = m['false alarms']; print(f"  {c}: false alarms {f[0]} of {f[1]} ({100*f[2]:.1f} to {100*f[3]:.1f} %), not usable {len(m['not usable'])}")
        for s in CHANGES:
            w = m[s]; r = next((r for r in w['rows'] if r['size'] == w['smallest']), None)
            helps = [r_['size'] for r_ in w['rows'] if r_['after'] <= r_['error']/2]
            print(f"      {s:16s} " + (f"found from size {r['size']:g}: named rightly {100*r['share']:.1f} % ({100*r['low']:.1f} to {100*r['high']:.1f}), costs {r['error']:.1f} % -> {'in time' if r['error'] <= COST else 'too late'}" if r else 'not found at any size')
                  + f"; correcting halves the load error at the sizes {', '.join(f'{q:g}' for q in helps) or 'none'}")


def python_run(name):
    m, ln, where, P = audited.p.RUNS[name]
    return g.simulate(P, m, ln, where, tw=0.0)


def as_design(raw):
    return {r: with_speeds(audited.as_model(r, raw[r])) for r in RUNS}


def machine(raw, reference, out):
    print('A. Machine checks, load table, agreement with Python, true model (section 7, points 2 to 5)')
    for r in RUNS:
        audited.gates(r, raw[r], reference[r], out)
    O = as_design(raw); truth(O, out); return O


def self_test(whole, reference):
    raw = {r: audited.as_groups(o) for r, o in whole.items()}; out = audited.Report(); O = machine(raw, reference, out); print('B. Predictions'); predictions(O, out)
    ok = not out.failed and simscape_answers(O) == (True, True); print(f'  -> {out.count} checks, failed: {out.failed}\nPlanted mistakes, each must be caught by the named check')
    a = 'worn_hoist_drive_digging'

    def caught(text, run, group, column, change, expect):
        L = copy.deepcopy(raw[run]); L[group][:, column] = change(L[group][:, column]); r = audited.Report(quiet=True)
        audited.gates(run, L, reference[run], r); X = {**O, run: with_speeds(audited.as_model(run, L))}; truth(X, r); predictions(X, r); hit = expect in r.failed
        print(f"  {'PASS' if hit else 'FAIL'}  {text}: caught by {r.failed}"); return hit
    ok &= caught('load table 0.1 % too large in run 9', a, 'load', 0, lambda v: 1.001*v, a + ' G6')
    ok &= caught('hoist force 0.5 % high in run 9', a, 'hoist_drive', 3, lambda v: 1.005*v, 'true hoist loss')
    ok &= caught('hoist force 0.5 % high in run 14', 'healthy_twin_load', 'hoist_drive', 3, lambda v: 1.005*v, 'twin')
    ok &= caught('hoist force 0.5 % high in run 3', 'worn_hoist_drive_second_check', 'hoist_drive', 3, lambda v: 1.005*v, 'true hoist loss')
    ok &= caught('crowd force 2 kN high in run 8', 'healthy_digging', 'crowd_drive', 3, lambda v: v + 2e3, 'healthy_digging truth')
    ok &= caught('handle angle 0.0012 degrees off in run 12', 'slide_friction_digging', 'handle_motion', 0, lambda v: v + np.radians(1.2e-3), 'slide_friction_digging G7')
    r = audited.Report(quiet=True); predictions({**O, 'saddle_friction_second_check': O['slide_friction_second_check'], 'slide_friction_second_check': O['saddle_friction_second_check']}, r)
    hit = {'true saddle friction', 'true slide friction'} <= set(r.failed); ok &= hit; print(f"  {'PASS' if hit else 'FAIL'}  runs 5 and 6 swapped: caught by {r.failed}")
    five = list(CHANGES); rule = [answer(*x) for x in ((True, (five, True)), (False, (five, True)), (True, (five[1:], True)), (True, ([], True)), (True, (five, False)), (True, None))]
    good = [x.split()[0] for x in rule] == ['YES', 'IN', 'IN', 'NO', 'DOES', 'NOT']; ok &= good; print(f"  {'PASS' if good else 'FAIL'}  the rule of question 2 on six made-up outcomes: {rule}")
    print('  the trial (start 1), only to test the reading of the file:'); J = json.load(open(os.path.join(HERE, 'design', 'shares_start1.json'))); show_shares(J)
    s = shares_answers(J); good = s is not None and s[1] and len(s[0]) == 5; ok &= good; print(f"  {'PASS' if good else 'FAIL'}  reading of the trial file: {s}"); return ok


if __name__ == '__main__':
    with ProcessPoolExecutor(4) as pool:
        whole = dict(zip(RUNS, pool.map(python_run, RUNS)))
    late = whole[RUNS[0]]['t'] >= audited.T_FROM - 1e-9
    reference = {r: {n: o[n][late] for n in ('q', 'd', 'T')} for r, o in whole.items()}
    if '--self-test' in sys.argv:
        good = self_test(whole, reference); print('SELF-TEST:', 'PASS' if good else 'FAIL'); sys.exit(0 if good else 1)
    raw = audited.read_runs(os.path.join(HERE, 'results')); missing = [r for r in RUNS if r not in raw]
    if missing:
        sys.exit(f'Missing runs: {missing}')
    out = audited.Report(); O = machine(raw, reference, out); good = not out.failed; print(f'  -> {out.count} checks, failed: {out.failed}')
    if not good:
        sys.exit('A check of section 7 failed. No result is read.')
    print('B. Predictions of section 6, value (prediction)'); pred = audited.Report(); predictions(O, pred); print(f'  -> {pred.count} rows, missed: {pred.failed}')
    one, two = simscape_answers(O); v = twin(O)
    print(f"C. Question 1, while digging: hoist and crowd forces of the twins differ by {v[0]:.2f} and {v[1]:.2f} kN (at most {TWIN_SAME:g}), their true loads by {v[2]:.1f} kN (more than {TWIN_APART:g})"
          f"\n   Can load and wear be told apart from the two drive forces alone?  ANSWER BY THE RULE: {'NO, shown by the twin' if one else 'NOT SHOWN by the twin'}")
    f = os.path.join(HERE, 'results', f'shares_start{START}.json'); print(f'D. Random shovels, start {START}')
    if not os.path.exists(f):
        sys.exit('The random shovels are missing.')
    J = json.load(open(f)); show_shares(J)
    print(f"E. Question 2, empty dipper: Simscape names all five changes and the healthy shovel rightly: {two}\n   Can wear be found before it spoils the load reading?  ANSWER BY THE RULE: {answer(two, shares_answers(J))}")
