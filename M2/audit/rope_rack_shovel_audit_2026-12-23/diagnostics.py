# Audit of the rope- and rack-driven shovel experiment: diagnostics. They explain the saved numbers or test how far a
# sentence of RESULTS.md carries. They were NOT planned before the run and may not be quoted as results.
# Usage, from the repository root: python -I M2/audit/rope_rack_shovel_audit_2026-12-23/diagnostics.py
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from recompute_from_signals import (load_run, window, par, fit, error, left_over, to_xy, encoders, rms, rope_length, rope_arms,  # noqa: E402
                                    STANDARD, RIM, KNOWN, G, TRUE, TIP)
R = {n: window(load_run(n)) for n in ('A1', 'A2', 'A3', 'A4', 'A5', 'A6', 'B1', 'B2', 'B3', 'B4', 'B5', 'B6')}
two = lambda e: f'{rms(e[0]):6.2f} / {rms(e[1]):6.2f}'


def weight(o, E):
    """Known weight as one number: mean F_y, and Rasuli's eq. (96), least squares on moment and force together."""
    Mo, Fu = left_over(o, E); s = o['d'] + 1.5
    a = np.concatenate([-(s*np.cos(o['q']) - E['hb']*np.sin(o['q'])), -np.sin(o['q'])]); y = np.concatenate([Mo, Fu])
    return -to_xy(Mo, Fu, 0.0, E['hb'], o['q'], o['d'])[1].mean()/G, (a @ y)/(a @ a)/G


print('1. Load at the tip read as a load at the bail: error of the load, as a share of its size, against its direction')
print('   (formula: moment of the load about the bail / distance shaft to bail; F_along stays right)')
for s in (8.418, 9.25, 10.081):
    f = np.radians(np.arange(0, 180, 15)); e = (1.189*np.cos(f) + 2.318*np.sin(f))/s
    print(f'   bail at {s:6.3f} m: ' + ' '.join(f'{np.degrees(a):.0f}:{100*b:+.0f}%' for a, b in zip(f, e)) + f' | largest {100*np.hypot(1.189, 2.318)/s:.1f} %, zero at {np.degrees(np.arctan2(-1.189, 2.318)):.1f} deg')
o = R['A5']; x, y = error(o, par('A'), 'bail'); s = o['d'] + 1.5
tu = o['Fx']*np.cos(o['q']) + o['Fy']*np.sin(o['q']); tn = -o['Fx']*np.sin(o['q']) + o['Fy']*np.cos(o['q'])
print(f'   check on run A5: formula against the signals, largest difference {np.abs((1.189*tu + 2.318*tn)/s - (-x*np.sin(o["q"]) + y*np.cos(o["q"]))).max():.2f} N')
print(f'   run A5: error of the load vector {rms(np.hypot(x, y)):.2f} kN RMS on a load of {rms(np.hypot(o["Fx"], o["Fy"])):.2f} kN RMS')

print('2. The known weight of 8,420 kg read back by the calibrated standard model [kg]: loaded run, and empty run')
print('   Rasuli, thesis Table 7 and p. 81: 8,310 to 8,402 kg on other days, 176 kg empty')
VAR = (('as run (moment rows divided by s, scales free)', {}), ('rows as in Rasuli eq. 88 (moment not divided)', dict(weigh=False)),
       ('force scales known (fixed at 1)', dict(fixed=dict(kh=1.0, kc=1.0))))
for lay, txt, S in (('A', 'sheave centre', STANDARD), ('A', 'sheave rim', RIM), ('B', 'sheave centre', STANDARD), ('B', 'sheave rim', RIM)):
    print(f'   layer {lay}, {txt}')
    for name, kw in VAR:
        E = fit(R[lay + '1'], R[lay + '2'], par(lay, **S), **kw)
        m, l, e = weight(R[lay + '2'], E), weight(R[lay + '1'], E), weight(R[lay + '3'], E)
        print(f"     {name:48s} mean F_y {m[0]:6.0f}, eq.(96) {m[1]:6.0f} | empty {l[1]:+6.0f}, empty held-out {e[1]:+6.0f} | M {E['M']:6.0f} c {E['c']:+.2f} scales {E['kh']:.3f} {E['kc']:.3f}"
              f" | run 4 {two(error(R[lay + '4'], E, 'bail'))} | run 5 told bail {two(error(R[lay + '5'], E, 'bail'))}, told tip {two(error(R[lay + '5'], E, 'tip'))}")

print('3. Which missing term still hurts AFTER the calibration? Everything else true, model calibrated on runs 1 and 2')
print('   RMS F_x / F_y [kN]: before calibration, run 5 told the tip | after: run 3 empty | run 4 at the bail | run 5 told the tip')
for lay, name, S in (('A', 'nothing', {}), ('A', 'sheave radius', dict(Rs=0.0)), ('A', 'sheave radius, point at the rim', dict(Rs=0.0, sx=RIM['sx'])), ('A', 'offsets', dict(h=0.0, hb=0.0)), ('A', 'rack moment', dict(Rp=0.0)),
                     ('B', 'nothing', {}), ('B', 'losses', dict(lh=0.0, lc=0.0)), ('B', 'crowd inertia', dict(Mc=0.0)), ('B', 'hoist inertia', dict(Mh=0.0)),
                     ('B', 'losses and both inertias', dict(lh=0.0, lc=0.0, Mc=0.0, Mh=0.0))):
    E0 = par(lay, **S)
    for tag, kw in (('as run', {}), ('Rasuli rows', dict(weigh=False)), ('scales known', dict(fixed=dict(kh=1.0, kc=1.0)))):
        E = fit(R[lay + '1'], R[lay + '2'], E0, **kw)
        print(f"   {lay} without {name:32s} {two(error(R[lay + '5'], E0, 'tip'))} | {tag:12s} {two(error(R[lay + '3'], E, 'bail'))} | {two(error(R[lay + '4'], E, 'bail'))} | {two(error(R[lay + '5'], E, 'tip'))} | scales {E['kh']:.3f} {E['kc']:.3f}")

print('4. The two quantities that need no contact point, with the calibrated standard model: error RMS, run 5')
for lay, txt, S in (('A', 'sheave centre', STANDARD), ('A', 'sheave rim', RIM), ('B', 'sheave rim', RIM)):
    E = fit(R[lay + '1'], R[lay + '2'], par(lay, **S)); o = R[lay + '5']; Mo, Fu = left_over(o, E)
    tu = o['Fx']*np.cos(o['q']) + o['Fy']*np.sin(o['q']); tn = -o['Fx']*np.sin(o['q']) + o['Fy']*np.cos(o['q'])
    M = (o['d'] + 1.5 + TIP[0])*tn - TIP[1]*tu
    print(f'   layer {lay}, {txt}: F_along {rms(Fu - tu):6.2f} kN of {rms(tu):.1f}; M_O {rms(Mo - M):7.1f} kN m of {rms(M):.0f}')

print('5. Motor encoders only: does the zero of the drum matter?')
q0, d0 = np.radians([-20.0]), np.array([7.75]); E = par('A'); aq, ad = rope_arms(q0, d0, E); r = d0 - 1.32
T0 = np.linalg.solve([[aq[0], -E['Rp']], [ad[0], 1.0]], [E['M']*G*(r[0]*np.cos(q0[0]) - E['h']*np.sin(q0[0])), E['M']*G*np.sin(q0[0])])[0]
lt = np.sqrt(np.abs((d0 + 1.5)*np.exp(1j*q0) + 1j*E['hb']*np.exp(1j*q0) - E['sx'] - 1j*E['sy'])**2 - E['Rs']**2)[0]; K = 2.71e8/(lt + 14.5)
print(f'   at the start: rope force {T0/1e3:.1f} kN, stiffness {K/1e6:.2f} MN/m, stretch {1e3*T0/K:.1f} mm')
for n in ('A3', 'A5', 'B5'):
    o = dict(R[n], stretch0=T0/K); E = par(n[0]); wh = 'bail' if n == 'A3' else 'tip'
    for tag, zero in (('zeroed on the handle, empty, at the start (as run)', True), ('zeroed on the unloaded rope', False)):
        z = encoders(o, E, zeroed=zero); print(f"   {n} {tag:52s} {two(error(o, E, wh, z=z))} kN, q3 up to {np.degrees(np.abs(z['q'] - o['q'])).max():.3f} deg")

print('6. Once gate G7 holds, can P1 to P3 still fail? Change of the error (RMS, F_x / F_y) when the signals move by the G7 limits')
for n in ('A5', 'B5'):
    o = R[n]; E = par(n[0]); base = error(o, E, 'tip')
    for tag, z in (('q3 + 0.001 deg', dict(o, q=o['q'] + np.radians(1e-3))), ('d4 + 0.1 mm', dict(o, d=o['d'] + 1e-4)), ('rope force + 50 N', dict(o, Fh=o['Fh'] + 50.0))):
        e = error(dict(z), E, 'tip'); print(f'   {n} {tag:18s} {rms(e[0] - base[0])*1e3:6.1f} / {rms(e[1] - base[1])*1e3:6.1f} N')

print('7. The earlier motion E0: can a rope drive it? (statics, empty dipper, Machine A geometry)')
t = (np.arange(200000) + 0.5)/200000*2*np.pi; q, s = np.radians(45 + 15*np.sin(t)), 8.75 + 1.5 + 2*np.sin(t)
for tag, z, rp in (('sheave as a point, no rack (Rasuli)', dict(Rs=0.0, h=0.0, hb=0.0), 0.0), ('with the WK-20 sheave, offsets and pinion', {}, 0.34)):
    E = {**par('A'), **z}; D = np.abs((s + 1j*E['hb'])*np.exp(1j*q) - E['sx'] - 1j*E['sy']); k = D > E['Rs'] + 1e-3
    aq, ad = rope_arms(q[k], s[k] - 1.5, E, h=1e-6)
    T = E['M']*G*((s[k] - 2.82)*np.cos(q[k]) - E['h']*np.sin(q[k]) + rp*np.sin(q[k]))/(aq + rp*ad)
    print(f'   {tag}: rope would have to push for {100*np.sum(T < 0)/len(t):.0f} % of the cycle, bail inside the sheave {100*np.mean(~k):.1f} %, beyond 10.79 m {100*np.mean(s > 10.79):.0f} %; least distance {D.min():.2f} m')
