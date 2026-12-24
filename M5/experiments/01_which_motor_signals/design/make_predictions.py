# The predictions, made before the lock from twenty trial draws (start numbers 1 to 20, never the start of the test) and the Python solution of the
# four runs. DESIGN CALCULATION.     python make_predictions.py <folder with the saved runs of the first test>      writes predictions.json here
import json, os, sys
from multiprocessing import Pool
import numpy as np
from four_runs import load_errors, python_runs, shovel_runs, show
from random_shovels_with_motors import CASES, MISSING, WAYS, answers, job

if __name__ == '__main__':
    with Pool(4) as p:
        parts = p.map(job, [([s, k], 100) for s in range(1, 21) for k in range(4)], chunksize=1)
    J = [answers(*(np.concatenate([x[i] for x in parts[4*s:4*s + 4]]) for i in (0, 1))) for s in range(20)]

    def spread(pick):
        """Range in which the number of passing shovels should be: mean of the twenty draws, three standard deviations up and down."""
        k = np.array([pick(j)['passed'] for j in J]); w = max(3*k.std(ddof=1), 3); lo, hi = max(0, int(np.floor(k.mean() - w))), min(400, int(np.ceil(k.mean() + w)))
        return dict(low=lo, high=hi, trials=[int(k.min()), int(k.max())], middle=float(np.mean([pick(j)['middle'] for j in J])), ninety=float(np.mean([pick(j)['ninety'] for j in J])),
                    verdict='passes' if lo >= 372 else 'fails' if hi < 372 else 'too close to say')
    out = dict(ways={w: {c: spread(lambda j: j['ways'][w][c]) for c in CASES} for w in WAYS}, missing={m: {c: spread(lambda j: j['missing'][m][c]) for c in ('without it', 'after the empty dipper')} for m in MISSING})
    out['shovel model alone'] = spread(lambda j: j['shovel model alone'])
    saved = shovel_runs(sys.argv[1]); out['four runs'] = load_errors(saved, python_runs(saved)); show(out['four runs'])
    json.dump(out, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'predictions.json'), 'w'), indent=1)
    line = lambda d: f"{d['low']:4d} to {d['high']:3d} of 400 (trials {d['trials'][0]} to {d['trials'][1]}), middle {d['middle']:5.1f}, 90 % below {d['ninety']:5.1f}: {d['verdict']}"
    for w in WAYS: print(f"{w:48s} {line(out['ways'][w][CASES[0]])}")
    for m in MISSING: print(f"{m:52s} {line(out['missing'][m]['without it'])} | after the empty dipper {line(out['missing'][m]['after the empty dipper'])}")
    print(f"{'true drive forces, shovel model with small errors':52s} {line(out['shovel model alone'])}")
