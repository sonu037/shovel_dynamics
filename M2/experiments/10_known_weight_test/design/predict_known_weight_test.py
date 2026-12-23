# Known-weight test: predicted numbers for the 16 Simscape runs. DESIGN CALCULATION, writes nothing.
# Usage, from the repository root:  python M2/experiments/10_known_weight_test/design/predict_known_weight_test.py
from concurrent.futures import ProcessPoolExecutor
import numpy as np
import known_weight_model as k
from known_weight_model import g

RUNS = {  # motion, payload [kg], load, load point
    '1 calibration motion, empty': ('calibration', 0, 'none', 'bail'),
    '2 calibration motion, known weight': ('calibration', k.KNOWN, 'none', 'bail'),
    '3 check motion, empty': ('check', 0, 'none', 'bail'),
    '4 check motion, known weight': ('check', k.KNOWN, 'none', 'bail'),
    '5 check motion, full dipper': ('check', k.FULL, 'none', 'bail'),
    '6 work motion, empty': ('work', 0, 'none', 'bail'),
    '7 work motion, test force at the bail': ('work', 0, 'XY', 'bail'),
    '8 work motion, test force at the tooth tip': ('work', 0, 'XY', 'tip')}
SHOVELS = {'geometry only': g.L1, 'with drives': g.L2}
METHODS = {"Rasuli's own form": (k.FIELD, False), 'better sheave point': (None, False), 'balanced equations': (k.FIELD, True)}
W = k.KNOWN*k.G/1e3


def run(job):
    shovel, name = job
    motion, m, load, point = RUNS[name]
    return g.simulate(k.with_payload(SHOVELS[shovel], m), motion, load, point)


if __name__ == '__main__':
    jobs = [(s, n) for s in SHOVELS for n in RUNS]
    with ProcessPoolExecutor(4) as ex:
        O = dict(zip(jobs, ex.map(run, jobs)))
    print(f'Known weight {k.KNOWN:.0f} kg = {W:.2f} kN. Window 24 to 72 s, 300 samples a second. Forces: RMS over the window.')
    print('\nA. What the shovel does')
    for (s, n), o in O.items():
        print(f"  {s:14s}{n:44s} q3 {np.degrees(o['q'].min()):+6.2f} to {np.degrees(o['q'].max()):+5.2f} deg, bail {o['d'].min()+1.5:.3f} to {o['d'].max()+1.5:.3f} m, "
              f"rope {o['T'].min()/1e3:.1f} to {o['T'].max()/1e3:.1f} kN, rope speed to {np.abs(o['vh']).max():.3f}, crowd speed to {np.abs(o['dd']).max():.3f} m/s")
    for s, P in SHOVELS.items():
        for name, (E, balanced) in METHODS.items():
            r = {n[0]: O[s, n] for n in RUNS}
            c = k.fit(r['1'], r['2'], E or k.better_sheave_point(P), balanced)
            print(f'\nB. {s}, {name}: {k.show(c)}')
            print(f"   share of the known load that the fit cannot explain, squared: {100*c['rho2']:.3f} %")
            print('   weight read [kg]          ' + ', '.join(f'run {n} ' + f'{k.weigh(r[n], c):.0f}' for n in '12345') + '   (eq. 96)')
            if balanced:
                print('                             ' + ', '.join(f'run {n} ' + f'{k.weigh(r[n], c, True):.0f}' for n in '12345') + '   (eq. 96, equations balanced)')
            print('                             ' + ', '.join(f'run {n} ' + f'{k.mean_vertical(r[n], c):.0f}' for n in '12345') + '   (mean vertical force)')
            for n, m, pt, txt in (('3', 0, None, 'empty dipper, check motion'), ('4', k.KNOWN, None, 'known weight taken off, check motion'), ('6', 0, None, 'empty dipper, work motion'),
                                  ('7', 0, None, 'test force at the bail'), ('8', 0, None, 'test force at the tip, told the bail'), ('8', 0, 'tip', 'test force at the tip, told the tip')):
                a, h = (g.P0['tip_ahead'], g.P0['ht']) if pt else (0.0, 0.0)
                e = k.force_error(r[n], c, m, a, h)
                al = e[0]*np.cos(r[n]['q']) + e[1]*np.sin(r[n]['q'])
                print(f'   run {n} {txt:38s} error of F_x {np.sqrt(np.mean(e[0]**2))/1e3:6.2f}, F_y {np.sqrt(np.mean(e[1]**2))/1e3:6.2f}, along the handle {np.sqrt(np.mean(al**2))/1e3:6.2f}, '
                      f'vector {k.length(e):6.2f} kN = {100*k.length(e)/W:4.0f} % of the known weight')
            a, b = k.force_error(r['7'], c), k.force_error(r['6'], c)
            print(f'   part that grows with the load (run 7 minus run 6): {k.length((a[0]-b[0], a[1]-b[1])):.2f} kN for a load of 100 kN')
