# Check with separate code: the motor-driven shovel solved again, and the way from the motor signals to the digging force calculated again.
#   python check_with_separate_code.py run <start number> <first> <last> "<ground>"                                       shovels first to last - 1: the digging run with its motors, another form of the equations and another solver
#   python check_with_separate_code.py readings <start number> <first> <last> <shovels_....npz>                           every error of the four judged ways, for these shovels of a results file
#   python check_with_separate_code.py matlab <matlab_shovels_60_per_second.mat> <matlab_against_python.npz>              the same with the digging runs of Simscape
# The shovels, their calibration and the random numbers are drawn with the code of the test. Written again here: the equations of the shovel (momentum of one rigid body, from the
# drawing, complex numbers), both motors (one complex equation), the ground, the electric power, the heat of the rotor, the corrected torque. The handle position from the motors, the
# momentum balance and the average that waits come from the separate check of the sensor and filter test, which was audited (M4/experiments/sensor_and_filter_choice/check_with_separate_code.py).
import importlib.util, os, sys, time
from multiprocessing import Pool
os.environ.setdefault('OMP_NUM_THREADS', '1')
import numba as nb                                                     # noqa: E402
import numpy as np                                                     # noqa: E402
from scipy.integrate import solve_ivp                                  # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import shovels_and_readings as R                                       # noqa: E402  only for the draws
q_ = importlib.util.spec_from_file_location('m4_check', os.path.join(HERE, '..', '..', '..', 'M4', 'experiments', 'sensor_and_filter_choice', 'check_with_separate_code.py')); M4 = importlib.util.module_from_spec(q_); sys.modules['m4_check'] = M4; q_.loader.exec_module(M4)
OMEGA, GRAVITY, DT = 2*np.pi*25.4, 9.80665, 1/30


# ------------------------------------------------------------------ the shovel with its motors, solved again
@nb.njit(cache=True)
def rope_left(q, d, datum, hb, boom, Rs):
    """Rope from the bail to the wheel at the end of the boom, plus the part on the wheel (up to a constant). boom: end of the boom, x + iy."""
    a = (d + datum + 1j*hb)*np.exp(1j*q) - boom; D = abs(a); return np.sqrt(D*D - Rs*Rs) - Rs*(np.angle(a) + np.arccos(Rs/D))


@nb.njit(cache=True)
def between(t, y):
    x = (t/48 - np.floor(t/48))*len(y); i = int(np.floor(x)); return y[i % len(y)] + (x - i)*(y[(i + 1) % len(y)] - y[i % len(y)])


@nb.njit(cache=True)
def one_motor(r, F, total, travel_gap, speed_asked, v, m, start, mass, fastest):
    """Speed control and motor. Returns torque aimed at, rate of the sum, force [N], current, slip, rates of the true field and of the field that the drive believes in."""
    FN, vN, im, iq0, a, hot, limit, share = m; goal = max(-fastest, min(fastest, speed_asked + travel_gap)); w = v/vN
    ask = start + 6*mass*(goal - v) + total; most = FN*limit*(1. if abs(w) <= 1 else 1/abs(w)); give = max(-most, min(most, ask)); u = give/FN
    field = im if abs(w) <= 1 else im/abs(w); need = lambda y: im*(share*(y/im) + (1 - share)*(y/im)**4); along = max(.02, min(1.2, need(field) + 2*(field - F))); across = u*im*iq0/F; slip = across/F
    i = along + 1j*across; size = abs(r); return u, 9*mass*(goal - v) - 4*(ask - give), FN*(np.conj(r)*i).imag/im/iq0, i, slip, a*(hot*(i - r*need(size)/size) - 1j*slip*r), a*(along - need(F))


@nb.njit(cache=True)
def equations(t, x, S, mm, strength, push, H, C, out):
    """States: angle, slide, two momenta, rope travel of the hoist and its speed, then for each motor: sum, true field (2), believed field."""
    Md, hM, Rp, Mh, Mc, muh, muc, Izz, c, fv3, fc3, fv4, fc4, datum, LBS, angle, Rs, hb, ahead, ht, eps, slow = S[:22]; T0, K, damp, ml, Fc0, q0, d0 = S[22:29]; boom = LBS*np.exp(1j*angle)
    q, d, p1, p2, xh, vh = x[:6]; turn = np.exp(1j*q); L = lambda a, b: rope_left(a, b, datum, hb, boom, Rs); h = 1e-5; lever = lambda a, b: (-(L(a + h, b) - L(a - h, b))/2/h, -(L(a, b + h) - L(a, b - h))/2/h)
    # speeds from the two momenta
    r = d + c; A, B, D = Izz + Md*(r*r + hM*hM) + Mc*Rp*Rp, -Md*hM - Mc*Rp, Md + Mc; w, u = (D*p1 - B*p2)/(A*D - B*B), (A*p2 - B*p1)/(A*D - B*B); la, lb = lever(q, d); T = T0 + K*(xh - L(q0, d0) + L(q, d)) + damp*(vh - la*w - lb*u)
    # what the operator wants
    s = min(max(t/10, 0.), 1.); a = 6*s**5 - 15*s**4 + 10*s**3; ad = (30*s**4 - 60*s**3 + 30*s**2)/10; b = 2*np.pi/48; f1, f2 = mm[2]*b, mm[6]*b; half = np.radians(mm[1]); qs = np.radians(mm[0]) + a*half*np.sin(f1*t + mm[3]); qr = half*(ad*np.sin(f1*t + mm[3]) + a*f1*np.cos(f1*t + mm[3]))
    ds = mm[4] + a*(mm[5]*np.sin(f2*t + mm[7]) + between(t, push)); dr = mm[5]*(ad*np.sin(f2*t + mm[7]) + a*f2*np.cos(f2*t + mm[7])); ja, jb = lever(qs, ds); vc = u - Rp*w
    h1 = one_motor(x[7] + 1j*x[8], x[9], x[6], L(q0, d0) - L(qs, ds) - xh, ja*qr + jb*dr, vh, H, T0, Mh + ml, 1.6); c1 = one_motor(x[11] + 1j*x[12], x[13], x[10], ds - Rp*qs - d + Rp*q, dr - Rp*qr, vc, C, Fc0, Mc + Md, .7)
    # the ground, at the tooth, against its motion
    tip = (d + datum + ahead + 1j*ht)*turn; vt = u*turn + 1j*w*tip; F = -a*between(t, strength)*vt/np.sqrt(abs(vt)**2 + slow*slow)
    arm = (r + 1j*hM)*turn; mv = Md*(u*turn + 1j*w*arm); weight = -1j*Md*GRAVITY; rack = c1[2] - muc*abs(c1[2])*np.tanh(vc/eps)
    y = np.empty(14); y[0] = w; y[1] = u; y[2] = la*T - Rp*rack + (np.conj(arm)*weight).imag + (np.conj(tip)*F).imag - fv3*w - fc3*np.tanh(w/eps)
    y[3] = lb*T + rack + (np.conj(turn)*(weight + F)).real + w*(np.conj(turn)*mv).imag - fv4*u - fc4*np.tanh(u/eps); y[4] = vh; y[5] = (h1[2] - muh*abs(h1[2])*np.tanh(vh/eps) - T)/Mh
    y[6], y[7], y[8], y[9] = h1[1], h1[5].real, h1[5].imag, h1[6]; y[10], y[11], y[12], y[13] = c1[1], c1[5].real, c1[5].imag, c1[6]
    out[:] = (T, h1[2], c1[2], F.real, F.imag, h1[0], c1[0], h1[3].real, h1[3].imag, c1[3].real, c1[3].imag, h1[4], c1[4]); return y


def solved_again(s, corrected):
    o, P, m = s['o'][corrected], s['P'], s['motors'][corrected]; e = o['setup']; S = np.array([P[k] for k in ('Md', 'hM', 'Rp', 'Mh', 'Mc', 'muh', 'muc', 'Izz', 'c', 'fv3', 'fc3', 'fv4', 'fc4', 'datum', 'LBS', 'boom', 'Rs', 'hb', 'tip_ahead', 'ht', 'eps', 'yield_speed')] + [e[k] for k in ('T0', 'K', 'C', 'ml', 'Fc0', 'q0', 'd0')], float)
    a = (S, np.array(s['motion'], float), *(np.ascontiguousarray(x) for x in s['tables']), m['hoist'], m['crowd']); y = np.empty(13); im = [m[k][2] for k in R.DRIVES]; x0 = np.array([e['q0'], e['d0'], 0, 0, 0, 0, 0, im[0], 0, im[0], 0, im[1], 0, im[1]], float)
    size = np.array([1, 1, 1e6, 1e6, 1, 1, 1e6, 1, 1, 1, 1e6, 1, 1, 1.]); z = solve_ivp(lambda t, x: equations(t, x, *a, y), (0, o['t'][-1]), x0, method='LSODA', t_eval=o['t'], rtol=1e-8, atol=1e-9*size, max_step=.005); assert z.success, z.message
    Y = np.array([(equations(t, x, *a, y), y.copy())[1] for t, x in zip(o['t'], z.y.T)]).T; return dict(zip(('T', 'Fh', 'Fm', 'Fx', 'Fy', 'uh', 'uc', 'idh', 'iqh', 'idc', 'iqc', 'slip_h', 'slip_c'), Y)), z.y


def run_job(a):
    start, i, ground = a; s = R.shovel(start, i, ground); out = []
    for c in (False, True):
        new, _ = solved_again(s, c); o = s['o'][c]; k = (o['t'] >= 24) & (o['t'] < 72); big = np.hypot(o['Fx'], o['Fy'])[k].max()
        out.append([100*np.sqrt(np.mean((new['Fx'] - o['Fx'])[k]**2 + (new['Fy'] - o['Fy'])[k]**2))/big, max(np.abs(new[n] - o[n])[k].max() for n in ('Fh', 'Fm'))/1e3, max(np.abs(new[n] - o[n])[k].max() for n in ('uh', 'uc', 'idh', 'iqh', 'idc', 'iqc'))])
    return out


# ------------------------------------------------------------------ from the motor signals to the digging force, again
@nb.njit(cache=True)
def heat_free_torque(u, along, im, iq0, a, hot):
    """Torque of a rotor whose resistance is 'hot' times the one that the drive uses. The two parts of the current follow from what the drive records; fourth-order steps, eight between two readings."""
    n = len(u); h = DT/8; F = max(along[0], .05); r = F + 0j; T = np.empty(n)
    def rate(r, F, b, j0, j1):
        uu, al = u[j0] + (u[j1] - u[j0])*b, along[j0] + (along[j1] - along[j0])*b; i = al + 1j*uu*im*iq0/F; return a*(hot*(i - r) - 1j*(i.imag/F)*r), a*(al - F)
    for k in range(-360, n):
        j0 = max(k, 0); j1 = min(j0 + (1 if k >= 0 else 0), n - 1)
        if k >= 0: T[k] = (np.conj(r)*(along[k] + 1j*u[k]*im*iq0/F)).imag/im/iq0
        for s in range(8):
            b0, b1, b2 = s/8, (s + .5)/8, (s + 1)/8; r1, F1 = rate(r, F, b0, j0, j1); r2, F2 = rate(r + h/2*r1, F + h/2*F1, b1, j0, j1); r3, F3 = rate(r + h/2*r2, F + h/2*F2, b1, j0, j1); r4, F4 = rate(r + h*r3, F + h*F3, b2, j0, j1)
            r = r + h/6*(r1 + 2*r2 + 2*r3 + r4); F = max(F + h/6*(F1 + 2*F2 + 2*F3 + F4), .02)
    return T


def heat(u, along, power, f, im, iq0, a):
    """The rotor heat with which the torque value and the power agree best: a parabola through the three best values of a grid."""
    use = (np.abs(f)*25.4 > 5) & (np.abs(u) > .1); use[:300] = False; g = .6 + .1*np.arange(9); e = np.array([np.mean((heat_free_torque(u, along, im, iq0, a, x)[use] - power[use])**2) if use.any() else 0. for x in g]) + 4e-4*(g - 1)**2
    j = min(max(int(e.argmin()), 1), 7); p = np.polyfit(g[j - 1:j + 2] - g[j], e[j - 1:j + 2], 2); return g[j] + min(max(-p[1]/2/p[0], -.1), .1)


def power_as_torque(o, h, M, K, hot):
    """Electric power without the heat of the stator, divided by the frequency; slow turning is bridged with a straight line."""
    step = 1/60; i = o['id' + h] + 1j*o['iq' + h]; r = o['rr' + h] + 1j*o['ri' + h]; flux = M['leak']*i + M['Lm']**2/M['Ls']*r; grow = lambda x: np.r_[(x[1] - x[0])/step, (x[2:] - x[:-2])/2/step, (x[-1] - x[-2])/step]
    f = o['vh' if h == 'h' else 'vc']/M['vN'] + o['slip_' + h]; P = hot*M['rs']*np.abs(i)**2 + (np.conj(i)*(1j*f*flux + grow(flux)/OMEGA)).real; shown = f + np.imag(grow(i)/i)/OMEGA; P, i, shown = P[::2]*K['volt']*K['clamp'], np.abs(i[::2])*K['clamp'], shown[::2]
    ok = np.abs(shown) > 1/25.4; T = np.where(ok, (P - K['rs']*i*i)/np.where(ok, shown, 1)/K['TN'], np.nan); where = np.flatnonzero(ok)
    for n in np.flatnonzero(~ok):
        a, b = where[where < n], where[where > n]; T[n] = T[b[0]] if not len(a) else T[a[-1]] if not len(b) else T[a[-1]] + (T[b[0]] - T[a[-1]])*(n - a[-1])/(b[0] - a[-1])
    return T, shown


def force_again(o, E, Fh, Fc, scatter, seed, tilt):
    """Digging force from the two drive forces and the two motor speeds [N, complex], with the separate code of the sensor and filter test."""
    setup, n = o['setup'], len(Fh); d0, q0 = setup['d0'], setup['q0']; gyro, hoist, crowd, _ = scatter; r = np.random.default_rng(seed); counts = r.choice((1024, 2048, 4096, 8192)); zero = r.uniform(-.1, .1); ph, pc = r.random(), r.random(); nh, nc = r.standard_normal(n), r.standard_normal(n)
    ch, cc = M4.COUNT_H/counts, M4.COUNT_C/counts; xh = ch*np.rint(o['xh'][::2]/ch + ph) + setup['T0']/setup['K'] + zero; xc = cc*np.rint(o['xc'][::2]/cc + pc); vh = M4.back(xh) + M4.levers(o['q'][::2], o['d'][::2], E)[0]*hoist*nh; vc = M4.back(xc) + crowd*nc
    q, d = M4.angle_from_motors(xh, xc, E, q0, d0); la, lb = M4.levers(q, d, E); w = (vh - lb*vc)/(la + lb*E['Rp']); u = vc + E['Rp']*w
    turn = np.exp(1j*q); arm = (d + E['c'] + 1j*E['hM'])*turn; mv = E['Md']*(u*turn + 1j*w*arm); eps = E['eps']; p1 = E['Izz']*w + (np.conj(arm)*mv).imag + la*E['Mh']*vh - E['Rp']*E['Mc']*vc; p2 = (np.conj(turn)*mv).real + lb*E['Mh']*vh + E['Mc']*vc
    rope, rack = Fh - E['muh']*np.abs(Fh)*np.tanh(vh/eps), Fc - E['muc']*np.abs(Fc)*np.tanh(vc/eps); weight = -1j*np.exp(1j*tilt)*E['Md']*GRAVITY
    k1 = la*rope - E['Rp']*rack + (np.conj(arm)*weight).imag - E['fv3']*w - E['fc3']*np.tanh(w/eps) + M4.back(la)*E['Mh']*vh; k2 = lb*rope + rack + (np.conj(turn)*weight).real + w*(np.conj(turn)*mv).imag - E['fv4']*u - E['fc4']*np.tanh(u/eps) + M4.back(lb)*E['Mh']*vh
    about, along = (M4.load('average that waits', 5., p, k) for p, k in ((p1, k1), (p2, k2))); tip = d + 1.5 + 2.318 - .55j; F = along + 1j*(about + tip.imag*along)/tip.real; return F*turn      # force along the handle and across it, from the moment about the shaft


def errors_again(s):
    """Error of the digging force [%] of the four judged ways with quiet and rough signals."""
    out = np.full((4, 2), np.nan); n = len(s['o'][False]['t'][::2])
    for c in (False, True):
        o = s['o'][c]; t = o['t'][::2]; true = (o['Fx'] + 1j*o['Fy'])[::2]; on = (t > 24 - 1e-6) & (t < 72 - 1e-6); big = np.abs(true)[on].max(); on &= np.abs(true) > .1*big
        for j, scatter in enumerate(M4.SCATTER.values()):
            r = np.random.default_rng([*s['seed'], 8, j + 1]); draw = r.standard_normal((2, 3, n)); seed = int(r.integers(1 << 62)); F = np.zeros((4, 2, n))
            for m, (k, h) in enumerate((('hoist', 'h'), ('crowd', 'c'))):
                M, K = s['M'][k], s['K'][k]; sd = np.sqrt(.005**2 + (scatter[3]/K['FN'] if scatter[3] > 1 else 0)**2); u = o['u' + h][::2]*K['drive'] + sd*draw[m, 0]
                if c: F[2, m] = u; continue
                T, f = power_as_torque(o, h, M, K, s['hot'][k]); along = o['id' + h][::2]*K['drive'] + sd*draw[m, 1]; T = T + sd*draw[m, 2]; im, iq0, slip = K['settings']; a = OMEGA*slip*im/iq0
                F[0, m], F[1, m], F[3, m] = T, u, heat_free_torque(u, along, im, iq0, a, heat(u, along, T, f, im, iq0, a))
            for w in ((2,) if c else (0, 1, 3)):
                E = s['Q'][R.WAYS[w]]; Fh, Fc = (F[w, m]*s['K'][k]['FN']*s['wrong'][k]*E[g] for m, (k, g) in enumerate((('hoist', 'kh'), ('crowd', 'kc')))); got = force_again(o, E, Fh, Fc, scatter, seed, s['tilt']); out[w, j] = 100*np.sqrt(np.mean(np.abs(got - true)[on]**2))/big
    return out


def readings_job(a):
    start, i, ground = a; return errors_again(R.shovel(start, i, ground))


def matlab_job(a):
    start, i, c, S, names = a; s = R.shovel(start, i, 'hard spots'); o = s['o'][bool(c)]; s['o'][bool(c)] = dict(o, **{n: S[:len(o['t']), names.index(n)].astype(float) for n in names if n != 't'}); return errors_again(s)


def verdict(A, B, t0):
    gap = np.abs(A - B); gap = gap[np.isfinite(gap)]; far = np.abs((A <= 10).sum(0) - (B <= 10).sum(0)).max(); print(f'{len(A)} runs, {gap.size} errors: largest difference {gap.max():.4f}, 99 % below {np.quantile(gap, .99):.4f} (in % of the largest digging force); shovels that pass differ by at most {far}')
    for i, w in enumerate(R.WAYS): print(f'   {w:39s} largest difference {np.nanmax(np.abs(A - B)[:, i]) if np.isfinite(np.abs(A - B)[:, i]).any() else np.nan:.4f}')
    ok = np.quantile(gap, .99) <= .05 and far <= max(1, .002*len(A)); print(f"{'PASS' if ok else 'FAIL'}   {time.time() - t0:.0f} s"); sys.exit(0 if ok else 1)


if __name__ == '__main__':
    t0, what = time.time(), sys.argv[1]
    if what == 'run':
        start, first, last, ground = int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
        with Pool(4) as p: A = np.array(p.map(run_job, [(start, i, ground) for i in range(first, last)], chunksize=1)).reshape(-1, 3)
        print(f'{ground}: {last - first} shovels, both kinds of drive, solved again. Digging force: RMS difference at most {A[:, 0].max():.4f} % of the largest one; motor forces: at most {A[:, 1].max():.3f} kN; torque value and currents: at most {A[:, 2].max():.1e}'); ok = A[:, 0].max() < .05; print('PASS' if ok else 'FAIL', f'  {time.time() - t0:.0f} s'); sys.exit(0 if ok else 1)
    if what == 'readings':
        start, first, last, z = int(sys.argv[2]), int(sys.argv[3]), int(sys.argv[4]), np.load(sys.argv[5]); k = np.flatnonzero((z['number'] >= first) & (z['number'] < last)); assert int(z['start']) == start and float(z['field_curve']) == 1
        with Pool(4) as p: B = np.array(p.map(readings_job, [(start, int(i), str(z['ground'])) for i in z['number'][k]], chunksize=2))
        verdict(z['errors'][k][:, :4, 1:, 0], B, t0)
    from scipy.io import loadmat
    M, X = loadmat(sys.argv[2], simplify_cells=True), np.load(sys.argv[3]); names = [str(x) for x in M['names']]
    with Pool(4) as p: B = np.array(p.map(matlab_job, [(int(X['start']), int(i), c, M['signals'][:, :, k], names) for k, (i, c) in enumerate(zip(X['number'], X['corrected']))], chunksize=1))
    A = X['matlab'][:, :4, 1:, 0].copy(); same = X['corrected'][:, None] == (np.arange(4) == 2)[None]; A[~same] = np.nan; B[~same] = np.nan; verdict(A, B, t0)
