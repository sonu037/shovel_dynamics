# Audit of the sensor comparison test: the main findings once more, with the test's own locked code and the saved Simscape runs.
# DIAGNOSTIC, not quotable. Usage: python confirm_with_project_code.py > confirm_with_project_code_output.txt        (about 1 minute)
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/'M4/experiments/sensor_comparison_test/design'))
import sensor_models_and_filters as m   # noqa: E402
from compare_sensors import SETTING, get_run   # noqa: E402
g = m.g; N = 200
med = lambda x: float(np.median(x))


def point(P, radii, deg):
    """The same estimator with the rope wheel as a point (radii from the centre, angle above the horizontal)."""
    x, y = g.sheave(P); a = math.radians(deg); x += radii*P['Rs']*math.cos(a); y += radii*P['Rs']*math.sin(a); return {**P, 'Rs': 0.0, 'LBS': math.hypot(x, y), 'boom': math.atan2(y, x)}


def pair(s, S, P, E, name):
    H, M = SETTING[name]['handle'], SETTING[name]['motors']; r = lambda k: np.random.default_rng([31, k]); SE = {**S, 'x00': g.rope_travel(S['q0'], S['d0'], E)}
    return med(m.force_error(s, m.sensors_on_the_handle(s, E, r(1), N), E, *H)), med(m.force_error(s, m.sensors_on_the_motors(s, E, SE, r(2), 20), E, *M))


def mixed(s, S, P, gyro, crowd_encoder, r):
    """Gyro on the handle; motor speeds from the motor encoders; crowd position from the laser or from the crowd motor encoder."""
    z = m.sensors_on_the_handle(s, P, r, N, gyro=gyro); n = np.zeros((1, N))
    vh, xc = m.difference(m.steps(s['xh'] + n, m.STEP_H, r.random((1, N)))), m.steps(s['xc'] + n, m.STEP_C, r.random((1, N))); z.update(vh=vh, vc=m.difference(xc))
    if crowd_encoder:
        z['d'] = xc + S['d0'] + P['Rp']*(z['q'] - S['q0']); z['dd'] = z['vc'] + P['Rp']*z['qd']
    return z


def one(name):
    o = get_run(name, 'slow load and sudden changes', 'simscape'); P, S = o['P'], o['setup']; s = m.at_30Hz(o); out = [f'{name}: Simscape run with sudden changes (handle, motors, handle/motors)']
    def add(t, a, b): out.append(f'  {t:86s}{a:7.1f}{b:7.1f}{a/b:7.2f}')
    plan = pair(s, S, P, P, name); add('as in the plan', *plan)
    add('force calculation with the wheel as a point at its centre', *pair(s, S, P, point(P, 0, 0), name)); add('force calculation with the point 60 deg up on the rim', *pair(s, S, P, point(P, 1, 60), name)); add('force calculation with the point at the outer edge', *pair(s, S, P, point(P, 1, 0), name))
    r = lambda k: np.random.default_rng([32, k]); add('gyro 5.5 mrad/s and laser, drive inertia from the motor encoders, Kalman 15', med(m.force_error(s, mixed(s, S, P, 5.5e-3, False, r(1)), P, 'Kalman', 15.0)), plan[1])
    x = med(m.force_error(s, mixed(s, S, P, .77e-3, True, r(2)), P, 'Kalman', 30.0)); add('gyro 0.77 mrad/s, crowd motor encoder, drive inertia from the motor encoders, Kalman 30', x, plan[1])
    add('the same against encoders with a faster filter (observer 40)', x, med(m.force_error(s, m.sensors_on_the_motors(s, P, S, r(3), 20), P, 'observer', 40.0)))
    a = math.radians(60); x0, y0 = g.sheave(P); x0 -= P['Rs']*math.cos(a); y0 -= P['Rs']*math.sin(a); Q = {**P, 'LBS': math.hypot(x0, y0), 'boom': math.atan2(y0, x0)}
    o = m.simulate(Q, 'XY and pulses'); out.append('  Python shovel of the test instead of Simscape:'); add('shovel and calculation both with 9.21 m reaching the rim at 60 deg', *pair(m.at_30Hz(o), o['setup'], Q, Q, name))
    keep = g.F0, m.PULSE_SIZE; g.F0, m.PULSE_SIZE = 300e3, 150e3; o = m.simulate(P, 'XY and pulses'); g.F0, m.PULSE_SIZE = keep; add(f"loads of the plan three times larger (rope force down to {o['T'].min()/1e3:.0f} kN)", *pair(m.at_30Hz(o), o['setup'], P, P, name))
    return '\n'.join(out)


if __name__ == '__main__':
    with ProcessPoolExecutor(2) as pool:
        print(*pool.map(one, m.SHOVELS), sep='\n')
