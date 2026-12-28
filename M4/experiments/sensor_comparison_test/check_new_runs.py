# Sensor comparison test: checks 3 and 4 of test_plan.md, section 8, on the two new Simscape runs. Must pass before any error is read.
# Usage: python -I check_new_runs.py > results/check_new_runs_output.txt        python -I check_new_runs.py --self-test
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE/'design'))
import sensor_models_and_filters as m   # noqa: E402
LIMITS = dict(angle=1e-3, position=0.1, force=50.0, read_force=0.1)     # deg, mm, N, kN: test_plan.md, section 8


def python_run(name):
    return m.simulate(m.SHOVELS[name], 'XY and pulses')


def check(name, o, p):
    """o the Simscape run, p the Python run, both at 300 Hz from t = 0."""
    k = (o['t'] >= 24.0 - 1e-9) & (o['t'] < 72.0 - 1e-9); kp = slice(int(np.argmax(p['t'] >= 24.0 - 1e-9)), None); kp = slice(kp.start, kp.start + int(k.sum()))
    d = lambda a, scale: scale*np.abs(o[a][k] - p[a][kp]).max()
    P = o['P']; s = o['bail'] = o['d'] + P['datum']; fails = []

    def line(text, value, limit, unit):
        good = value <= limit; print(f"  {'pass' if good else 'FAIL'}  {text}: {value:.3g} {unit} (limit {limit:g})")
        if not good:
            fails.append(text)
    print(f'{name}: {int(k.sum())} samples from 24 to 72 s')
    line('handle angle against the Python shovel', d('q', 180/np.pi), LIMITS['angle'], 'deg')
    line('crowd position', d('d', 1e3), LIMITS['position'], 'mm')
    line('hoist travel at the motor', d('xh', 1e3), LIMITS['position'], 'mm')
    for a, text in (('Fh', 'hoist drive force'), ('Fm', 'crowd drive force'), ('T', 'rope force'), ('Fx', 'load in x'), ('Fy', 'load in y')):
        line(text, d(a, 1.0), LIMITS['force'], 'N')
    line('slack rope: minus the smallest rope force', -o['T'].min()/1e3, 0.0, 'kN')
    line('bail outside its travel 5.89 to 10.79 m', max(5.89 - s.min(), s.max() - 10.79), 0.0, 'm')
    # check 4: exact signals, no filter, 300 Hz; the balance averages over one sample, so its reading is 1/600 s late
    z = {a: o[a][:, None] for a in ('t', 'q', 'qd', 'd', 'dd', 'vh', 'Fh', 'Fm', 'Fx', 'Fy')}; z['vc'] = z['dd'] - P['Rp']*z['qd']
    keep = m.TS; m.TS = 1/300.0; Fx, Fy = m.estimate(m.exact(z), z['Fh'], z['Fm'], P, 'none'); m.TS = keep
    late = lambda a: np.interp(o['t'] - 1/600, o['t'], o[a])
    e = np.hypot(Fx[:, 0] - late('Fx'), Fy[:, 0] - late('Fy'))[k]
    line('read force with exact signals and no filter, half a sample late, RMS', np.sqrt(np.mean(e**2))/1e3, LIMITS['read_force'], 'kN')
    return fails


if __name__ == '__main__':
    names = list(m.SHOVELS)
    with ProcessPoolExecutor(2) as pool:
        py = dict(zip(names, pool.map(python_run, names)))
    if '--self-test' in sys.argv:
        good = all(not check(n, dict(py[n]), py[n]) for n in names)
        for a, change in (('q', 2e-5), ('d', 2e-4), ('xh', 2e-4), ('Fh', 60.0), ('Fx', 60.0)):
            print(f'planted mistake in {a}'); good &= bool(check(names[0], {**py[names[0]], a: py[names[0]][a] + change}, py[names[0]]))
        print('SELF-TEST:', 'PASS' if good else 'FAIL'); sys.exit(0 if good else 1)
    fails = [f for n in names for f in check(n, m.read_simscape_run(HERE/'results'/f"run_{n.replace(' ', '_')}_sudden_changes.mat", m.SHOVELS[n]), py[n])]
    print('CHECKS OF THE NEW RUNS:', 'ALL PASS' if not fails else f'FAILED: {fails}'); sys.exit(1 if fails else 0)
