# Sensor comparison test: the comparison itself, for the Python shovel (predictions) or for the Simscape runs (the test).
# Usage: python -I compare_sensors.py --shovel python --seed 1 > predict_sensor_comparison_output.txt       (about 40 s)
#        python -I compare_sensors.py --shovel simscape --seed <approval time> ...     only after the plan is LOCKED
import argparse
import json
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sensor_models_and_filters as m   # noqa: E402

RECORDS = 200
# Fixed before the test from choose_filter_settings_output.txt (calibration motion). For the encoders the best value tried
# was the highest one, 40 rad/s, because drive force noise is not in that table. 20 rad/s is used, which is worse for the encoders.
SETTING = {'geometry only': {'handle': ('Kalman', 15.0), 'motors': ('observer', 20.0)},
           'with drives': {'handle': ('Kalman', 7.5), 'motors': ('observer', 20.0)}}
LOADS = {'slow load': 'XY', 'slow load and sudden changes': 'XY and pulses'}
SLOW_RUNS = {'geometry only': 'run_A5_load_in_x_and_y_at_the_tooth_tip.mat', 'with drives': 'run_B5_load_in_x_and_y_at_the_tooth_tip.mat'}


def get_run(name, load, source):
    if source == 'python':
        return m.simulate(m.SHOVELS[name], LOADS[load])
    if load == 'slow load':
        path = m.ROOT/'M2/experiments/09_rope_rack_plant/rev1/results'/SLOW_RUNS[name]
    else:
        path = HERE.parent/'results'/f"run_{name.replace(' ', '_')}_sudden_changes.mat"
    return m.read_simscape_run(path, m.SHOVELS[name])


def summary(e):
    return [float(np.median(e)), *map(float, np.percentile(e, [2.5, 97.5]))]


def one_run(job):
    name, load, source, seed = job
    o = get_run(name, load, source); P, S = o['P'], o['setup']; s = m.at_30Hz(o); n = RECORDS
    rng = lambda k: np.random.default_rng([seed, list(m.SHOVELS).index(name), list(LOADS).index(load), k])
    err = lambda z, how, **k: m.force_error(s, z, P, *how, **k)
    H, M = SETTING[name]['handle'], SETTING[name]['motors']
    zh = m.sensors_on_the_handle(s, P, rng(1), n); zm = m.sensors_on_the_motors(s, P, S, rng(2), n); z0 = m.exact(s)
    R = dict(name=name, load=load, main={}, same_filter={}, swapped={}, handle_parts={}, motor_parts={}, force_noise={})
    for tag, only in (('whole window', None), ('first second after a change', m.edge_seconds)):
        a, b = err(zh, H, only=only), err(zm, M, only=only)
        R['main'][tag] = dict(handle=summary(a), motors=summary(b), ratio=summary(a/b), motors_better=float(np.mean(b < a)),
                              perfect_handle=summary(err(z0, H, only=only))[0], perfect_motors=summary(err(z0, M, only=only))[0])
    R['swapped'] = dict(handle=summary(err(zh, M)), motors=summary(err(zm, H)))
    for f in m.FILTERS:
        R['same_filter'][f] = dict(handle=summary(err(zh, (f, 20.0))), motors=summary(err(zm, (f, 20.0))), perfect=summary(err(z0, (f, 20.0)))[0])
    on, deg = m.handle_sensors, math.radians
    I = m.INERTIAL
    parts = {'perfect sensors': z0, 'speed noise 5.5 mrad/s only': on(s, P, rng(3), n, gyro=I['gyro'], laser_speed=False),
             'laser steps of 1 mm only': on(s, P, rng(4), n, laser=I['laser']), 'angle error 0.5 deg only': on(s, P, rng(5), n, angle=I['angle'], laser_speed=False),
             'all three (main case)': zh, 'all, speed noise 3.4 mrad/s': m.sensors_on_the_handle(s, P, rng(6), n, gyro=3.4e-3),
             'all, speed noise 6.9 mrad/s': m.sensors_on_the_handle(s, P, rng(7), n, gyro=6.9e-3),
             'all, but no speed noise': m.sensors_on_the_handle(s, P, rng(8), n, gyro=0.0), 'all, angle error 2 deg': m.sensors_on_the_handle(s, P, rng(9), n, angle=deg(2.0)),
             'speed from the angle, 0.05 deg noise': m.sensors_on_the_handle(s, P, rng(10), n, gyro=0.0, from_angle=deg(0.05))}
    R['handle_parts'] = {k: summary(err(z, H)) for k, z in parts.items()}
    on = m.sensors_on_the_motors; K = S['K']
    parts = {'perfect sensors': z0, 'rope stretch only, zero set with the empty dipper': m.motor_sensors(s, P, S, rng(11), 1),
             'rope stretch only, zero set on a slack rope': m.motor_sensors(s, P, S, rng(12), 1, slack_zero=True), 'the same with 4096 steps (main case)': zm,
             'main case with 1024 steps': on(s, P, S, rng(13), n, counts=1024), 'main case with 256 steps': on(s, P, S, rng(14), n, counts=256),
             'main case, zero 100 mm further off': on(s, P, S, rng(15), n, zero_error=0.1), 'main case, zero 300 mm further off': on(s, P, S, rng(16), n, zero_error=0.3),
             'main case, stretch corrected': on(s, P, S, rng(18), n, K=K), 'corrected, stiffness 30 % too low': on(s, P, S, rng(19), n, K=0.7*K),
             'corrected, stiffness 30 % too high': on(s, P, S, rng(20), n, K=1.3*K)}
    R['motor_parts'] = {k: summary(err(z, M)) for k, z in parts.items()}
    # random noise of the two drive forces: 1 kN rms each. The filters are linear, so the error grows in proportion.
    N, r = len(s['t']), rng(17); f1, f2 = (1e3*r.standard_normal((N, n)) for _ in range(2)); wide = {k: v + np.zeros((1, n)) for k, v in z0.items()}
    k = (s['t'][:, 0] >= m.WINDOW[0]) & (s['t'][:, 0] < m.WINDOW[1])
    for tag, how in (('handle', H), ('motors', M)):
        a, b = (np.array(m.estimate(wide, s['Fh'] + x1, s['Fm'] + x2, P, *how)) for x1, x2 in ((0.0, 0.0), (f1, f2)))
        R['force_noise'][tag] = summary(np.sqrt(np.mean(np.sum((b - a)[:, k]**2, axis=0), axis=0))/1e3)
    a, b = R['main']['whole window'], R['force_noise']; den = b['motors'][0]**2 - b['handle'][0]**2
    R['force_noise']['equal_at_kN'] = math.sqrt(max(a['handle'][0]**2 - a['motors'][0]**2, 0)/den) if den > 0 else None
    w = (o['t'] >= m.WINDOW[0]) & (o['t'] < m.WINDOW[1])
    R['rope_force_kN'] = [float(o['T'][w].mean())/1e3, float(o['T'][w].max())/1e3]
    return R


def show(R):
    f = lambda x: f'{x[0]:7.2f} ({x[1]:.2f} to {x[2]:.2f})'
    print(f"\n=== Shovel {R['name']}, {R['load']} ===   rope force {R['rope_force_kN'][0]:.0f} kN on average, {R['rope_force_kN'][1]:.0f} kN at most")
    H, M = SETTING[R['name']]['handle'], SETTING[R['name']]['motors']
    print(f"  own filter: handle sensors {H[0]} at {H[1]:g} rad/s, motor encoders {M[0]} at {M[1]:g} rad/s")
    for tag, a in R['main'].items():
        print(f"  {tag:28s} handle {f(a['handle'])} | motors {f(a['motors'])} | handle/motors {f(a['ratio'])} | motors better in {100*a['motors_better']:.0f} % | filter alone {a['perfect_handle']:.2f} and {a['perfect_motors']:.2f}")
    print(f"  filters swapped              handle {f(R['swapped']['handle'])} | motors {f(R['swapped']['motors'])}")
    for k, a in R['same_filter'].items():
        print(f"  both {k:9s} at 20 rad/s   handle {f(a['handle'])} | motors {f(a['motors'])} | filter alone {a['perfect']:.2f}")
    for t in ('handle_parts', 'motor_parts'):
        print('  ' + t.replace('_', ' '))
        for k, a in R[t].items():
            print(f'     {k:52s}{f(a)}')
    a = R['force_noise']; e = a['equal_at_kN']
    print(f"  1 kN rms noise in both drive forces: handle {a['handle'][0]:.3f} kN, motors {a['motors'][0]:.3f} kN" + (f'; both cases equal at {e:.0f} kN rms noise' if e else ''))


if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('--shovel', choices=('python', 'simscape'), required=True)
    p.add_argument('--seed', type=int, required=True); p.add_argument('--json')
    p.add_argument('--loads', nargs='*', default=list(LOADS), choices=list(LOADS)); a = p.parse_args()
    if a.shovel == 'simscape' and 'LOCKED' not in (HERE.parent/'test_plan.md').read_text(encoding='utf-8')[:400]:
        sys.exit('The plan is not locked. The Simscape signals are not read before the approval.')
    print(f'Shovel: {a.shovel}. Force error = RMS length of (estimated - true force) in kN. Median (central 95 %) of {RECORDS} noise records, seed {a.seed}.')
    with ProcessPoolExecutor(4) as pool:
        out = list(pool.map(one_run, [(n, l, a.shovel, a.seed) for n in m.SHOVELS for l in a.loads]))
    for R in out:
        show(R)
    if a.json:
        Path(a.json).write_text(json.dumps(out, indent=1))
