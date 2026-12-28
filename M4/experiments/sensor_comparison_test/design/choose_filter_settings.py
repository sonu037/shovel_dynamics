# Sensor comparison test: which filter, at which setting, is best for each sensor case?
# Chosen on the CALIBRATION motion of the audited experiment with the Python shovel. The test itself uses the other motion.
# Usage: python -I choose_filter_settings.py > choose_filter_settings_output.txt        (about 20 s)
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sensor_models_and_filters as m   # noqa: E402

BANDS = (2.5, 5.0, 7.5, 10.0, 15.0, 20.0, 30.0, 40.0)      # rad/s; 40 is below half of the 94 rad/s that 30 Hz can carry
RECORDS, SEED = 200, 1


def table(name):
    P = m.SHOVELS[name]
    o = m.simulate(P, 'XY and pulses', motion='C'); s = m.at_30Hz(o); rng = np.random.default_rng(SEED)
    Z = {'sensors on the handle': m.sensors_on_the_handle(s, P, rng, RECORDS),
         'encoders on the motors': m.sensors_on_the_motors(s, P, o['setup'], rng, RECORDS)}
    return name, {c: {f: [float(np.median(m.force_error(s, z, P, f, b))) for b in BANDS] for f in m.FILTERS} for c, z in Z.items()}


if __name__ == '__main__':
    print(f'Force error, RMS length over 24 to 72 s, kN: median of {RECORDS} noise records (seed {SEED}).')
    print('Python shovel, calibration motion, slow load with six sudden changes at the tooth tip.')
    with ProcessPoolExecutor(2) as pool:
        for name, T in pool.map(table, m.SHOVELS):
            print(f'\nShovel: {name}\n  {"filter setting [rad/s]":36s}' + ''.join(f'{b:8.1f}' for b in BANDS))
            for c, rows in T.items():
                for f, r in rows.items():
                    print(f'  {c:24s}{f:12s}' + ''.join(f'{x:8.2f}' for x in r))
                f, i = min(((f, i) for f in rows for i in range(len(BANDS))), key=lambda a: rows[a[0]][a[1]])
                print(f'  -> best for {c}: {f} at {BANDS[i]:g} rad/s, {rows[f][i]:.2f} kN')
