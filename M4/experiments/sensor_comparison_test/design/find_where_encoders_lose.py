# Sensor comparison test: how wrong may the encoder zero be, and how soft the rope, before the encoders lose?
# DESIGN CALCULATION on the Python shovel with sudden changes, not a result. Usage: python -I find_where_encoders_lose.py   (about 40 s)
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sensor_models_and_filters as m   # noqa: E402
from compare_sensors import SETTING     # noqa: E402
ZERO = (-.4, -.3, -.25, -.2, -.1, 0, .1, .2, .25, .3, .4)       # further error of the encoder zero [m of rope]
SOFTER = (1, 2, 3, 4, 5, 6)                                      # rope this many times softer than assumed


def one(job):
    name, softer, zeros = job
    P = {**m.SHOVELS[name], 'EA': m.SHOVELS[name]['EA']/softer}
    o = m.simulate(P, 'XY and pulses'); s = m.at_30Hz(o); r = lambda: np.random.default_rng(3)
    handle = np.median(m.force_error(s, m.sensors_on_the_handle(s, P, r(), 100), P, *SETTING[name]['handle']))
    return handle, [np.median(m.force_error(s, m.sensors_on_the_motors(s, P, o['setup'], r(), 20, zero_error=z), P, *SETTING[name]['motors'])) for z in zeros]


if __name__ == '__main__':
    with ProcessPoolExecutor(4) as pool:
        for name in m.SHOVELS:
            out = list(pool.map(one, [(name, 1, ZERO)] + [(name, f, (0,)) for f in SOFTER]))
            print(f'Shovel {name}: force error in kN, sudden changes, sensors on the handle {out[0][0]:.1f}')
            print('  encoder zero further off by [mm]   ' + ''.join(f'{1000*z:7.0f}' for z in ZERO))
            print('  encoders on the motors             ' + ''.join(f'{x:7.1f}' for x in out[0][1]))
            print('  rope softer than assumed by factor ' + ''.join(f'{f:7d}' for f in SOFTER))
            print('  sensors on the handle              ' + ''.join(f'{x[0]:7.1f}' for x in out[1:]))
            print('  encoders on the motors             ' + ''.join(f'{x[1][0]:7.1f}' for x in out[1:]))
