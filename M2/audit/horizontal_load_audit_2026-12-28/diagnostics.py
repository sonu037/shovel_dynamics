# Audit of the horizontal load test: what the answers depend on. DIAGNOSTIC: made after the run, not planned, not quotable.
#
# Uses only the saved signals of the six runs. No simulation. The estimators work sample by sample, so other wrong
# values can be tried on the same signals. Writes nothing.
#
#   python -I M2/audit/horizontal_load_audit_2026-12-28/diagnostics.py
import os

import h5py
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
f = h5py.File(os.path.join(ROOT, 'M2/experiments/08_held_out/hload/MS02_HLOAD_results.mat'), 'r')
T = dict(Md=54300.0, c=-1.32, Izz=287900.0, fv3=3800.0, fc3=340.0, fv4=1473.0, fc4=480.0, g=9.80665, eps=1e-3)


def sig(run):
    s = f[f'R/runs/{run}/signals']
    a = {k: np.asarray(s[k], float).ravel() for k in ('t', 'q_3', 'q_3_dot', 'q_3_ddot', 'd_4', 'd_4_dot', 'd_4_ddot', 'tau3_cmd', 'f4_cmd', 'Fx', 'Fy')}
    k = a['t'] >= 5
    return {n: v[k] for n, v in a.items()}


def est(s, **ch):
    p = dict(T, **ch)
    q, qd, qdd, d, dd, ddd = (s[k] for k in ('q_3', 'q_3_dot', 'q_3_ddot', 'd_4', 'd_4_dot', 'd_4_ddot'))
    r = d + p['c']
    R3 = (p['Izz'] + p['Md']*r*r)*qdd + 2*p['Md']*r*dd*qd + p['Md']*p['g']*r*np.cos(q) + p['fv3']*qd + p['fc3']*np.tanh(qd/p['eps']) - s['tau3_cmd']
    R4 = p['Md']*(ddd - r*qd*qd + p['g']*np.sin(q)) + p['fv4']*dd + p['fc4']*np.tanh(dd/p['eps']) - s['f4_cmd']
    st = d + 1.5
    return R3/(st*np.cos(q)), np.cos(q)*R3/st + np.sin(q)*R4, -np.sin(q)*R3/st + np.cos(q)*R4


rms = lambda e: np.sqrt(np.mean(e*e))/1e3
ALL = dict(Md=T['Md']*1.05, Izz=T['Izz']*1.10, c=T['c'] + .05)
RUNS = ['E0_V', 'E0_XY', 'E0_X', 'E1_V', 'E1_XY', 'E1_X']
S = {r: sig(r) for r in RUNS}

print('1. Is the two-channel estimate better or worse? RMS error in kN, all three wrong values together')
print('   vector = both components together; the saddle-only estimate gives no Fx, so its Fx error is the whole Fx')
for r in RUNS:
    s = S[r]
    a, b, c = est(s, **ALL)
    print(f"   {r:5s} Fy: saddle only {rms(a - s['Fy']):6.2f}, two channels {rms(b - s['Fy']):6.2f} | "
          f"vector: saddle only {np.hypot(rms(a - s['Fy']), rms(s['Fx'])):6.2f}, two channels {np.hypot(rms(b - s['Fy']), rms(c - s['Fx'])):6.2f}")
print('   single wrong values, load V (Fx = 0, the best case for the saddle-only estimate):')
for r in ('E0_V', 'E1_V'):
    for n, ch in (('mass +5 %', dict(Md=ALL['Md'])), ('inertia +10 %', dict(Izz=ALL['Izz'])), ('centre of gravity +0.05 m', dict(c=ALL['c']))):
        s = S[r]
        a, b, c = est(s, **ch)
        print(f"   {r:5s} {n:26s} Fy: saddle only {rms(a - s['Fy']):6.3f}, two channels {rms(b - s['Fy']):6.3f} | two channels, Fy and Fx together {np.hypot(rms(b - s['Fy']), rms(c - s['Fx'])):6.3f}")

print('\n2. From which horizontal force on is the two-channel Fy better (all three values wrong)?')
for r in ('E0_XY', 'E0_X', 'E1_XY', 'E1_X'):
    s = S[r]
    a, b, _ = est(s, **ALL)
    e0 = a - s['Fy'] + s['Fx']*np.tan(s['q_3'])          # part of the wrong values alone
    h = -s['Fx']*np.tan(s['q_3'])/1e5                    # error per N of Fx amplitude
    lim = np.mean((b - s['Fy'])**2)
    for nm, mirror in (('', 1), (' (Fx reversed)', -1)):
        amp = np.linspace(0, 1e5, 100001)
        m = np.mean(e0**2) + 2*amp*mirror*np.mean(e0*h) + amp**2*np.mean(h*h)
        k = np.nonzero(m > lim)[0]
        print(f"   {r}{nm:15s}: from an amplitude of {amp[k[0]]/1e3:5.1f} kN" if k.size and not (m[k[0]:] < lim).any()
              else f"   {r}{nm:15s}: saddle-only worse above {amp[np.nonzero(m < lim)[0][-1]]/1e3:5.1f} kN")

print('\n3. The size of the saddle-only error depends on the window. The two loads XY and X have the same Fx, only shifted in time')
T0 = dict(E0=(45, 15, np.pi/10), E1=(-12, 9, .51))
for m in ('E0', 'E1'):
    a, b, w = T0[m]
    t = np.arange(0, 36000, 1/20)
    q = np.radians(a + b*np.sin(w*t))
    v = [rms(1e5*np.sin(np.pi/9*t + ph)*np.tan(q)) for ph in (0, np.pi/2)]
    win = []
    tt = np.arange(5, 65, 1/50)
    qq = np.radians(a + b*np.sin(w*tt))
    for ph in np.linspace(0, 2*np.pi, 181):
        win.append(rms(1e5*np.sin(np.pi/9*tt + ph)*np.tan(qq)))
    print(f"   {m}: printed RMS {rms(est(S[m+'_XY'])[0] - S[m+'_XY']['Fy']):.1f} (XY) and {rms(est(S[m+'_X'])[0] - S[m+'_X']['Fy']):.1f} (X) kN; "
          f"over ten hours {v[0]:.1f} and {v[1]:.1f} kN; in a 60 s window, by the time shift of Fx, {min(win):.1f} to {max(win):.1f} kN")

print('\n4. Other signs of the wrong values (mass +/-5 %, centre of gravity +/-0.05 m), average two-channel error in kN, load XY')
for m in ('E0_XY', 'E1_XY'):
    s = S[m]
    for a in (1, -1):
        for b in (1, -1):
            x, y, z = est(s, Md=T['Md']*(1 + .05*a), c=T['c'] + .05*b)
            print(f"   {m} mass {5*a:+d} %, centre {5*b:+d} cm: Fy {np.mean(y - s['Fy'])/1e3:+7.2f}, Fx {np.mean(z - s['Fx'])/1e3:+6.2f}")

print('\n5. How constant is the two-channel error during the motion? (kN, smallest to largest)')
for m in ('E0_XY', 'E1_XY'):
    s = S[m]
    for n, ch in (('mass +5 %', dict(Md=ALL['Md'])), ('all three', ALL)):
        _, y, z = est(s, **ch)
        print(f"   {m} {n:10s}: Fy {((y - s['Fy']).min())/1e3:+7.2f} to {((y - s['Fy']).max())/1e3:+7.2f}, Fx {((z - s['Fx']).min())/1e3:+6.2f} to {((z - s['Fx']).max())/1e3:+6.2f}")

print('\n6. Friction, which the test kept exactly right. RMS error in kN')
for m in ('E0_XY', 'E1_XY'):
    s = S[m]
    fr3 = np.abs(T['fv3']*s['q_3_dot'] + T['fc3']*np.tanh(s['q_3_dot']/T['eps'])).max()/1e3
    fr4 = np.abs(T['fv4']*s['d_4_dot'] + T['fc4']*np.tanh(s['d_4_dot']/T['eps'])).max()/1e3
    x, y, z = est(s, fv3=0, fc3=0, fv4=0, fc4=0)
    print(f"   {m}: friction in the model at most {fr3:.2f} kN m (saddle) and {fr4:.2f} kN (crowd), crowd drive force up to {np.abs(s['f4_cmd']).max()/1e3:.0f} kN; "
          f"friction left out completely: two channels Fy {rms(y - s['Fy']):.2f}, Fx {rms(z - s['Fx']):.2f}; saddle only {rms(x - s['Fy'] + s['Fx']*np.tan(s['q_3'])):.2f}")
    for sh in (.05, .10):
        e4 = sh*np.abs(s['f4_cmd'])*np.sign(s['d_4_dot'])          # a drive loss that the model does not know
        print(f"      crowd drive loss of {sh:.0%} that the model does not know: two channels Fy {rms(np.sin(s['q_3'])*e4):6.2f}, Fx {rms(np.cos(s['q_3'])*e4):6.2f}; saddle only 0")

print('\n7. Can a rope drive the motion with these loads? (least saddle torque; below zero the rope would have to push)')
for r in RUNS:
    s = S[r]
    print(f"   {r:5s} saddle torque {s['tau3_cmd'].min()/1e6:+.2f} to {s['tau3_cmd'].max()/1e6:+.2f} MN m")
