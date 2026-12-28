# Sensor comparison test: what would the noise seen on a real shovel do to the answer?
# SEEN AFTER THE TEST, NOT PART OF IT: written on 23 Dec 2026, after Parts A and C were known. It changes no answer of results.md.
# Usage: python -I noise_of_a_real_shovel.py       (about 40 s; uses the four Simscape runs of the test)
#
# Source of the levels: my reading of the printed Figure 14 in Hu et al. 2025, Struct Multidisc Optim 68:101 (modified WK-35, empty dipper,
# one motion of 14 s, a value every 0.1 s). Scatter about a local smooth curve: handle speed about 2 mrad/s, drive forces about 15 to 25 kN.
# The paper does not say which sensor gave which curve, and real vibration cannot be told from sensor noise.
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent/'design'))
import sensor_models_and_filters as m   # noqa: E402
from compare_sensors import SETTING, SLOW_RUNS   # noqa: E402
SLOW = m.ROOT/'M2/experiments/09_rope_rack_plant/rev1/results'
SPEED, FORCE, N = 2.2e-3, 20e3, 200      # rad/s, N, records
LEVELS = np.array([0, 0.5, 1, 1.5, 2.2, 3.4, 5.5])*1e-3


def noisy_motor_speed(z, P, level, rng):
    """White noise on the speeds that come from the motors, given as handle speed."""
    e = level*rng.standard_normal((z['q'].shape[0], N)); _, _, _, _, Jq, Jd = m.g.rope(z['q'], z['d'], P)
    return {**z, 'qd': z['qd'] + e, 'vh': z['vh'] + Jq*e, 'vc': z['vc'] - P['Rp']*e}


def one(job):
    name, load = job; P = m.SHOVELS[name]
    path = SLOW/SLOW_RUNS[name] if load == 'slow load' else HERE.parent/'results'/f"run_{name.replace(' ', '_')}_sudden_changes.mat"
    o = m.read_simscape_run(path, P); s = m.at_30Hz(o); rng = lambda k: np.random.default_rng([20251, k]); T = len(s['t'])
    H, M = SETTING[name]['handle'], SETTING[name]['motors']; f = [FORCE*rng(k).standard_normal((T, N)) for k in (1, 2)]
    mid = lambda z, how, noisy=False: float(np.median(m.force_error(s, z, P, *how, **(dict(Fh=s['Fh'] + f[0], Fm=s['Fm'] + f[1]) if noisy else {}))))
    h, h2 = m.sensors_on_the_handle(s, P, rng(3), N), m.sensors_on_the_handle(s, P, rng(3), N, gyro=SPEED)
    e = m.sensors_on_the_motors(s, P, o['setup'], rng(4), N); e2 = noisy_motor_speed(e, P, SPEED, rng(5))
    curve = [mid(noisy_motor_speed(e, P, a, rng(5)), M) for a in LEVELS]; main = mid(h, H)
    rows = [('main case of the test', main, mid(e, M)),
            ('handle speed noise 2.2 instead of 5.5 mrad/s', mid(h2, H), mid(e, M)),
            ('2.2 mrad/s also in the motor speeds', mid(h2, H), mid(e2, M)),
            ('the same, both with the slow Kalman filter', mid(h2, H), mid(e2, H)),
            ('main case with 20 kN noise in both drive forces', mid(h, H, True), mid(e, M, True)),
            ('all three: 2.2 mrad/s on both, 20 kN, slow Kalman filter', mid(h2, H, True), mid(e2, H, True))]
    return rows, 1e3*np.interp(main, curve, LEVELS)


if __name__ == '__main__':
    jobs = [(n, l) for n in m.SHOVELS for l in ('slow load', 'sudden changes')]
    with ProcessPoolExecutor(4) as pool:
        out = list(pool.map(one, jobs))
    print('Seen after the test, not part of it. Force error in kN, middle of 200 records.')
    for (name, load), (rows, even) in zip(jobs, out):
        print(f'\n{name}, {load}' + ' '*(62 - len(name) - len(load)) + 'handle  motors')
        for text, a, b in rows:
            print(f'  {text:62s}{a:6.1f}  {b:6.1f}')
        print(f'  The encoders lose with their own filter when the motor speeds carry more than {even:.1f} mrad/s of noise (as handle speed).')
