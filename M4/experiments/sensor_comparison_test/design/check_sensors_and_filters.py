# Sensor comparison test: checks of the sensor, estimator and filter code against facts that are known beforehand.
# Usage: python -I check_sensors_and_filters.py > check_sensors_and_filters_output.txt      (about 30 s)
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from scipy import signal
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sensor_models_and_filters as m   # noqa: E402
g = m.g
DATA = m.ROOT/'M2/experiments/09_rope_rack_plant/rev1/results'
fails = 0


def check(text, value, limit, unit=''):
    global fails
    ok = bool(value <= limit); fails += not ok
    print(f"  {'pass' if ok else 'FAIL'}  {text}: {value:.3g} {unit} (limit {limit:g})")


def job(a):
    name, load, change = a
    P = {**m.SHOVELS[name], **change}
    return m.simulate(P, load)


if __name__ == '__main__':
    rng = np.random.default_rng(11)
    todo = [('geometry only', 'XY and pulses', {}), ('with drives', 'XY and pulses', {}), ('geometry only', 'XY', {}), ('with drives', 'XY', {}),
            ('geometry only', 'XY', {'EA': 2.71e8*1e3})]
    with ProcessPoolExecutor(4) as pool:
        O = list(pool.map(job, todo))
    names = [a[0] for a in todo]

    print('1. The sudden changes')
    t = np.arange(21600)/300.0; p = m.pulses(t)
    check('area of the six pulses against size x (hold + edge)', abs(np.trapezoid(p, t) - sum(2.0 + e for e in m.PULSE_EDGE)), 1e-4, 's')
    check('largest and smallest share', max(abs(p.max() - 1), abs(p.min())), 1e-12)
    d = O[0]['Fx'] - O[2]['Fx']
    check('extra force in the simulated shovel against -50 kN x share', np.abs(d + 50e3*p).max(), 1e-6, 'N')

    print('2. The load balance (momentum form) at 300 Hz, all signals exact, no filter')
    keep = (m.TS, m.FS)
    for n, o in zip(names[:4], O[:4]):
        s = {a: v for a, v in o.items() if isinstance(v, np.ndarray)}
        s = {a: s[a][:, None] for a in ('t', 'q', 'qd', 'd', 'dd', 'vh', 'Fh', 'Fm', 'Fx', 'Fy')}
        s['vc'] = s['dd'] - o['P']['Rp']*s['qd']
        m.TS = 1/300.0
        e = float(m.force_error(s, m.exact(s), o['P'], 'none')[0]); m.TS = keep[0]
        # one-sample averaging of the balance delays the estimate by 1/600 s
        slope = np.sqrt(np.mean((np.gradient(o['Fx'], 1/300)**2 + np.gradient(o['Fy'], 1/300)**2)[7200:21600]))/600/1e3
        check(f'{n}: force error minus the half-sample delay ({slope:.3f} kN)', abs(e - slope), 0.03 + 0.1*slope, 'kN')

    print('3. The filters')
    for band in (15.0, 20.0):
        for f in m.FILTERS:
            (b, a), _ = m.filter_pair(f, band)
            want = math.sqrt(.5)*(math.sin(band*m.TS/2)/(band*m.TS/2) if f == 'low-pass' else 1)   # the low-pass follows a one-sample average
            check(f'{f} at {band:g} rad/s: gain against {want:.4f}', abs(abs(signal.freqz(b, a, worN=[band*m.TS])[1][0]/band) - want), 5e-4)
    sys.path.insert(0, str(m.ROOT/'M4/experiments/noise_p08b'))
    import noise_lib as old
    w = np.linspace(0.05, 90, 400)
    for f, f_old in (('observer', 'B'), ('low-pass', 'BW'), ('Kalman', 'KE')):
        new, was = m.filter_pair(f, 20.0), old.arm_filters(f_old, 20.0, **({'lam': old.lam_for(20.0)} if f == 'Kalman' else {}))
        check(f'{f}: same response as in the audited noise experiment', max(np.abs(signal.freqz(*x, worN=w*m.TS)[1] - signal.freqz(*y, worN=w*m.TS)[1]).max() for x, y in zip(new, was)), 1e-6)

    print('4. The sensors')
    o, P, S = O[0], O[0]['P'], O[0]['setup']; s = m.at_30Hz(o)
    x = m.steps(s['d'] + np.zeros((1, 400)), 1e-3, rng.random((1, 400))) - 1e-3*0
    e = x - s['d']; e = e - e.mean(axis=0)
    check('rounding error of the laser against step/sqrt(12)', abs(e.std()/(1e-3/math.sqrt(12)) - 1), 0.03)
    z = m.sensors_on_the_handle(s, P, rng, 400)
    check('speed noise of the handle against 5.5 mrad/s', abs((z['qd'] - s['qd']).std()/5.5e-3 - 1), 0.01)
    check('angle error against 0.5 deg (400 records)', abs(np.degrees((z['q'] - s['q'])[0]).std()/0.5 - 1), 0.12)
    check('one count of the hoist encoder as rope travel, 0.0466 mm', abs(m.STEP_H*1e3 - 0.04664), 1e-4, 'mm')
    check('one count of the crowd encoder as crowd travel, 0.0107 mm', abs(m.STEP_C*1e3 - 0.01073), 1e-4, 'mm')
    o2 = O[4]; s2 = m.at_30Hz(o2); z = m.motor_sensors(s2, o2['P'], o2['setup'], rng, 1, exact_speed=True)
    check('encoders on a rope 1000 times stiffer: handle angle', np.degrees(np.abs(z['q'] - s2['q']).max()), 3e-4, 'deg')
    check('the same: crowd position', np.abs(z['d'] - s2['d']).max()*1e3, 3e-3, 'mm')
    for n, o in zip(names[:2], O[:2]):
        k = o['setup']; hidden = o['xh'] - (g.rope_travel(o['q'], o['d'], o['P']) - k['x00'])
        _, _, _, _, Jq, Jd = g.rope(o['q'], o['d'], o['P'])
        rate = o['vh'] - Jq*o['qd'] - Jd*o['dd']
        check(f'{n}: stretch x stiffness + damping = rope force', np.abs(k['K']*hidden + k['C']*rate + k['T0'] - o['T']).max(), 0.05, 'N')
        s = m.at_30Hz(o); a, b = (m.motor_sensors(s, o['P'], k, rng, 1, K=K) for K in (None, k['K']))
        ra, rb = (float(np.sqrt(np.mean((y['q'] - s['q'])[720:]**2))) for y in (a, b))
        check(f'{n}: stretch correction with the true stiffness leaves this share of the angle error', rb/ra, 0.35)
        c = m.motor_sensors(s, o['P'], k, rng, 1, slack_zero=True); Jq30, Jd30 = (x[::10, None] for x in (Jq, Jd))
        unseen = (s['T']/k['K'])/(Jq30 + Jd30*o['P']['Rp'])                # small-angle value: whole stretch over the lever arm
        check(f'{n}: zero on a slack rope, angle error against T/K over the lever arm', np.abs((c['q'] - s['q']) - unseen)[720:].max()/np.abs(unseen).max(), 0.05)
        e = m.motor_sensors(s, o['P'], k, rng, 1, slack_zero=True, K=k['K'])
        check(f'{n}: the same after the correction, angle error left', np.degrees(np.abs(e['q'] - s['q'])[720:].max()), 0.06, 'deg')

    print('5. Reading the saved Simscape runs (signals only, no force error is computed here)')
    for f, o in (('run_A5_load_in_x_and_y_at_the_tooth_tip.mat', O[2]), ('run_B5_load_in_x_and_y_at_the_tooth_tip.mat', O[3])):
        r = m.read_simscape_run(DATA/f, o['P']); w = slice(7200, 21600)
        xc = o['d'] - o['P']['Rp']*o['q'] - (o['setup']['d0'] - o['P']['Rp']*o['setup']['q0'])
        for a, lim, u, scale in (('q', 1e-3, 'deg', 180/math.pi), ('d', 0.1, 'mm', 1e3), ('xh', 0.1, 'mm', 1e3), ('Fh', 50, 'N', 1), ('Fm', 50, 'N', 1), ('T', 50, 'N', 1), ('Fx', 0.1, 'N', 1)):
            check(f'{f[:6]} {a} against the Python shovel', np.abs(r[a][w] - o[a][w]).max()*scale, lim, u)
        check(f'{f[:6]} crowd travel against the Python shovel', np.abs(r['crowd_travel'][w] - xc[w]).max()*1e3, 0.1, 'mm')
    print(f"\n{'ALL CHECKS PASS' if not fails else str(fails) + ' CHECKS FAIL'}")
