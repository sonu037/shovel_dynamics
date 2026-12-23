# Known-weight test: are the formulas of this folder right? DESIGN CHECK, writes nothing.
# Usage, from the repository root:  python M2/experiments/10_known_weight_test/design/check_formulas.py
import importlib.util
import os
import numpy as np
import known_weight_model as k
from known_weight_model import g

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location('audit_code', os.path.join(HERE, '..', '..', '..', 'audit', 'rope_rack_shovel_audit_2026-12-23', 'recompute_from_signals.py'))
audit = importlib.util.module_from_spec(spec); spec.loader.exec_module(audit)      # written separately, equations from the Lagrangian


def report(txt, value, limit, unit):
    print(f"  {'pass' if value <= limit else 'FAIL'}  {txt}: {value:.2e} {unit} (limit {limit:g})")
    return value <= limit


def in_audit_names(o):
    P = o['P']
    return dict(q=o['q'], w=o['qd'], a=o['qdd'], d=o['d'], v=o['dd'], b=o['ddd'], Fh=o['Fh'], vh=o['vh'], ah=o['ah'], Fc=o['Fm'],
                vc=o['dd'] - P['Rp']*o['qd'], ac=o['ddd'] - P['Rp']*o['qdd'])


if __name__ == '__main__':
    ok, P = [], g.L1
    slow = {n: g.simulate(k.with_payload(P, m), mo, ln) for n, m, mo, ln in (('1', 0, 'calibration', 'none'), ('2', k.KNOWN, 'calibration', 'none'), ('7', 0, 'work', 'XY'))}

    print('1. The left-over of the fitted standard model against the separately written audit code')
    for name, E in (("Rasuli's own form", k.FIELD), ('better sheave point', k.better_sheave_point(P))):
        c = k.fit(slow['1'], slow['2'], E); p = c['p']; L = p[1]/p[0]
        EA = dict(M=p[0], c=1.5 - L, I=p[2] - p[0]*L*L, h=0.0, hb=0.0, bv=p[3], bc=p[4], dv=p[5], dc=p[6], kh=p[7], kc=p[8], Mh=0.0, Mc=0.0, lh=0.0, lc=0.0,
                  Rs=0.0, Rp=0.0, sx=E['LBS']*np.cos(E['boom']), sy=E['LBS']*np.sin(E['boom']))
        a, b = k.leftover(slow['7'], c), audit.left_over(in_audit_names(slow['7']), EA)
        ok += [report(f'{name}, moment', np.abs(a[0] - b[0]).max(), 5, 'N m'), report(f'{name}, force along the handle', np.abs(a[1] - b[1]).max(), 1, 'N')]

    print('2. The payload as part of one rigid body against a separate point mass from the Lagrangian')
    o = slow['7']; z = [o[n] for n in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')]
    for ahead, height in ((0.0, P['hb']), (0.272, -0.272), (0.5, -0.361)):
        full, empty = g.handle_forces(*z, k.with_payload(P, k.KNOWN, ahead, height)), g.handle_forces(*z, P)
        point = audit.EOM(*z, k.KNOWN, 1.5 + ahead, 0.0, height, k.G)
        ok += [report(f'payload {ahead} m ahead, {height} m high, largest difference', max(np.abs(full[i] - empty[i] - point[i]).max() for i in (0, 1)), 1e-3, 'N or N m')]
    a1, a2 = k.weight_column(o); one = audit.EOM(*z, 1.0, 1.5, 0.0, 0.0, k.G)
    ok += [report('column of 1 kg at the bail, eq. (95)', max(np.abs(a1 - one[0]).max(), np.abs(a2 - one[1]).max()), 1e-9, 'N or N m')]

    print('3. The exact rule: on the calibration data the known weight reads low by (unexplained share) x (known weight)')
    for name, E in (("Rasuli's own form", k.FIELD), ('better sheave point', k.better_sheave_point(P))):
        c = k.fit(slow['1'], slow['2'], E); w = {n: np.sum(np.concatenate(k.weight_column(slow[n]))**2) for n in '12'}
        ok += [report(f'{name}, known weight', abs(k.weigh(slow['2'], c) - k.KNOWN*(1 - c['rho2'])), 1e-3, 'kg'),
               report(f'{name}, empty dipper', abs(k.weigh(slow['1'], c) - k.KNOWN*c['rho2']*w['2']/w['1']), 1e-3, 'kg')]

    print('4. Control: a shovel that really is the standard model. Then weight AND force must come out right')
    S = dict(P, Rs=0.0, Rp=0.0, hb=0.0, hM=0.0, Mh=1.0, Mc=1.0)
    r = {n: k.simulate_quickly(k.with_payload(S, m), mo, ln) for n, m, mo, ln in (
        ('1', 0, 'calibration', 'none'), ('2', k.KNOWN, 'calibration', 'none'), ('3', 0, 'check', 'none'), ('4', k.KNOWN, 'check', 'none'), ('7', 0, 'work', 'XY'))}
    for name, bal in (("Rasuli's own form", False), ('balanced equations', True)):
        c = k.fit(r['1'], r['2'], k.FIELD, bal)
        ok += [report(f'{name}, known weight on the check motion', abs(k.weigh(r['4'], c) - k.KNOWN), 5, 'kg'),
               report(f'{name}, empty dipper on the check motion', abs(k.weigh(r['3'], c)), 5, 'kg'),
               report(f'{name}, force error with the test force', k.length(k.force_error(r['7'], c)), 0.1, 'kN')]

    print('5. The fast solver of the random shovels against the slow one')
    fast = {n: k.simulate_quickly(k.with_payload(P, m), mo, ln) for n, m, mo, ln in (('1', 0, 'calibration', 'none'), ('2', k.KNOWN, 'calibration', 'none'), ('7', 0, 'work', 'XY'))}
    cs, cf = k.fit(slow['1'], slow['2'], k.FIELD), k.fit(fast['1'], fast['2'], k.FIELD)
    ok += [report('force error, run 7', abs(k.length(k.force_error(slow['7'], cs)) - k.length(k.force_error(fast['7'], cf))), 0.05, 'kN'),
           report('known weight, run 2', abs(k.weigh(slow['2'], cs) - k.weigh(fast['2'], cf)), 2, 'kg')]
    print(f'\n{sum(ok)} of {len(ok)} checks pass')
