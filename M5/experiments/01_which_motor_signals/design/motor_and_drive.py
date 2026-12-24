# Which motor signals are enough? The motor, its drive, and six ways to read the drive force back from the signals.
# DESIGN CALCULATION in Python, not an experiment and not a result. Plan: ../test_plan.md.
# Units: currents, voltages, flux, resistances and speeds are shares of the rated values (rated peak current, rated peak phase
# voltage, 2 pi 25.4 Hz); torque and drive force are shares of the rated ones. Time is in seconds. Complex numbers: real part along
# the magnetic field that the drive assumes, imaginary part across it.
import numpy as np
from scipy.signal import hilbert

RATED_HZ = 25.4                     # nameplate of the hoist motor
WB = 2*np.pi*RATED_HZ
WAYS = ['one cable', 'one cable, push or pull known', 'torque value of the drive', 'torque value, corrected afterwards for heat', 'currents and voltages',
        'torque value of a drive that corrects for heat']
GAP_HZ = 1.0                        # below this frequency currents and voltages cannot give the torque; a straight line bridges the gap


def motor(im, slip, rs, leak, FN, vN):
    """One motor. im: share of the current that makes the field at rated load; slip: rated slip; rs: stator resistance; leak: leakage.
    FN: drive force at rated torque [N]; vN: speed of the rope or the rack at rated frequency [m/s]. The rated voltage gives the rest."""
    iq = np.sqrt(1 - im*im); vd = rs*im - leak*iq
    Ls = (np.sqrt(1 - vd*vd) - rs*iq)/im; Lm = np.sqrt(Ls*(Ls - leak))
    return dict(im=im, iq=iq, slip=slip, rs=rs, leak=leak, Ls=Ls, Lm=Lm, Rr=slip*Ls*im/iq, TN=Lm*Lm/Ls*im*iq, FN=FN, vN=vN)


def field(speed):
    """The drive keeps the full field up to rated speed and weakens it above."""
    return np.minimum(1.0, 1/np.maximum(np.abs(speed), 1e-9))


# ---------------------------------------------------------------- without the fast parts: for the random shovels
def follow(need, speed, M, hot, warm, dt, before=10.0, n_sub=5):
    """Signals of many drives at once (rows: drives, columns: time, one period of a motion that repeats). The current control is taken as
    immediate and the speed control as perfect: the true torque is what the shovel needs. The magnetic field of the rotor needs one or two
    seconds to change, and that is kept. hot, warm: true rotor and stator resistance / the values the drive uses. "before" seconds of the
    end of the motion are run first, so that the start does not matter."""
    n = need.shape[1]; k = int(round(before/dt)); wrap = lambda u: np.concatenate([u[:, -k:], u, u[:, :1]], 1); h = dt/n_sub; m = 2*n_sub
    fine = lambda u: np.concatenate([(u[:, :-1, None] + (u[:, 1:] - u[:, :-1])[:, :, None]*np.arange(m)/m).reshape(len(u), -1), u[:, -1:]], 1)
    N, W = fine(wrap(need)), fine(wrap(speed)); im, iN = M['im'][:, 0], M['iq'][:, 0]; a = WB*M['Rr'][:, 0]/M['Ls'][:, 0]; hot_ = hot[:, 0]

    def parts(r, F, tn, w):                                           # r, F: true and assumed rotor field, as currents that would make them
        want = im*field(w); id_ = np.clip(want + 2*(want - F), .02, 1.2); i = id_ + 1j*(tn*im*iN + r.imag*id_)/r.real; return i, i.imag/F

    def rate(r, F, tn, w):
        i, ws = parts(r, F, tn, w); return a*(hot_*(i - r) - 1j*ws*r), a*(i.real - F)
    r, F = im + 0j, im + 0.0; out = []
    for j in range(0, N.shape[1], 2):
        if j % m == 0 and j//m >= k:
            i, ws = parts(r, F, N[:, j], W[:, j]); out.append((i, r, a/WB*ws, F*i.imag/im/iN))
        if j + 2 >= N.shape[1]:
            break
        r1, F1 = rate(r, F, N[:, j], W[:, j]); r2, F2 = rate(r + h/2*r1, F + h/2*F1, N[:, j + 1], W[:, j + 1])
        r3, F3 = rate(r + h/2*r2, F + h/2*F2, N[:, j + 1], W[:, j + 1]); r4, F4 = rate(r + h*r3, F + h*F3, N[:, j + 2], W[:, j + 2])
        r, F = r + h/6*(r1 + 2*r2 + 2*r3 + r4), F + h/6*(F1 + 2*F2 + 2*F3 + F4)
    i, r, ws, inside = (np.array(c)[:n].T for c in zip(*out)); f = speed + ws; slope = lambda u: (np.roll(u, -1, 1) - np.roll(u, 1, 1))/(2*dt*WB)
    flux = M['leak']*i + M['Lm']**2/M['Ls']*r; v = warm*M['rs']*i + 1j*f*flux + slope(flux)
    return dict(i=i, v=v, f=f + (slope(i)/i).imag, frame=f, speed=speed, true=need, inside=inside)


# ---------------------------------------------------------------- with all fast parts: solved step by step
def solve(time, need, speed, motors, hot, warm, step=5e-4, every=2):
    """Several motors with their drives, step by step (Runge-Kutta, frame of the drive). need, speed: one row per motor, what the shovel
    needs at the times "time". Drive: current control 50 Hz wide; field and slip from the assumed rotor resistance; a speed control that
    corrects the torque until the shovel gets what it needs. Returns one set of signals per motor, one value per step*every."""
    m = {k: np.array([M[k] for M in motors]) for k in motors[0]}; L, Lm, lk, TN = m['Ls'], m['Lm'], m['leak'], m['TN']; D = L*L - Lm*Lm
    a = 2*np.pi*50; kp = a*lk/WB; ki = a*(m['rs'] + m['Rr']*(Lm/L)**2); rs, rr = np.array(warm)*m['rs'], np.array(hot)*m['Rr']

    def parts(X, tn, w):
        s, r, xi = X[:3]; F, xt = X[3].real, X[4].real; i = (s*L - r*Lm)/D; ir = (r*L - s*Lm)/D; te = Lm/L*(np.conj(r)*i).imag/TN
        want = Lm*m['im']*field(w); id_ = np.clip(want/Lm + 2*(want - F)/Lm, .02, 1.2); iq = np.clip((tn + xt)*TN/(Lm/L*F), -2.5, 2.5)
        e = id_ + 1j*iq - i; ws = m['Rr']/L*Lm*i.imag/F; we = w + ws
        return i, ir, te, F, we, ws, kp*e + xi + 1j*we*(lk*i + Lm/L*F), e

    def rate(X, tn, w):
        i, ir, te, F, we, ws, v, e = parts(X, tn, w)
        return np.array([WB*(v - rs*i - 1j*we*X[0]), WB*(-rr*ir - 1j*ws*X[1]), ki*e, WB*m['Rr']/L*(Lm*i.real - F), 5*(tn - te), WB*we])
    n = int(round((time[-1] - time[0])/step)); half = time[0] + np.arange(2*n + 1)*step/2
    N = np.array([np.interp(half, time, u) for u in need]).T; W = np.array([np.interp(half, time, u) for u in speed]).T
    f0 = Lm*m['im'] + 0j; X = np.array([L*m['im'] + 0j, f0, 0*f0, f0, 0*f0, 0*f0]); out = []
    for k in range(n + 1):
        if k % every == 0:
            i, _, te, F, we, _, v, _ = parts(X, N[2*k], W[2*k]); turn = np.exp(1j*X[5].real)
            out.append(np.array([i, v, we, te, Lm/L*F*i.imag/TN, i*turn, v*turn]))
        if k < n:
            h, mid = step, 2*k + 1; a1 = rate(X, N[2*k], W[2*k]); a2 = rate(X + h/2*a1, N[mid], W[mid]); a3 = rate(X + h/2*a2, N[mid], W[mid])
            X = X + h/6*(a1 + 2*a2 + 2*a3 + rate(X + h*a3, N[mid + 1], W[mid + 1]))
    out = np.array(out); tt = time[0] + np.arange(len(out))*step*every
    return [dict(t=tt, i=out[:, 0, c], v=out[:, 1, c], f=out[:, 2, c].real, speed=np.interp(tt, time, speed[c]), true=out[:, 3, c].real,
                 inside=out[:, 4, c].real, i_fixed=out[:, 5, c], v_fixed=out[:, 6, c]) for c in range(len(motors))]


# ---------------------------------------------------------------- what we know, and what we read
def knowledge(M, e):
    """What we know about a motor, with errors e (standard normal numbers, or 1 for one standard deviation in every item). From the data sheet:
    the share im of the current that makes the field, to 3 %. From the settings file of the drive, exact, because the drive works with them: "settings"."""
    im = M['im']*(1 + .03*e[0])
    return dict(im=im, iq=np.sqrt(1 - im*im), settings=(M['im'], M['iq'], M['slip']), TN=M['TN'], FN=M['FN']*(1 + .01*e[1]), clamp=1 + .01*e[2], volt=1 + .005*e[3], drive=1 + .01*e[4], temp=1 + .03*e[5], rs=M['rs'])


def one_cable(current, fs, n_out, width=.5):
    """Size of the current of one cable: twice the mean square over half a second. n_out evenly spaced values."""
    k = int(width*fs); k += 1 - k % 2; z = np.pad(current, k, mode='reflect'); s = 2*np.real(hilbert(z))**2
    s = np.convolve(s, np.ones(k)/k, 'same')[k:-k]
    return np.sqrt(np.maximum(np.interp(np.linspace(0, 1, n_out, endpoint=False), np.arange(len(s))/len(s), s), 0))


def torque_from_current(A, speed, K):
    """Size of the torque from the size of the current: the part that makes the field is taken off. The speed is known."""
    phi = field(speed); return np.sqrt(np.maximum(A*A - (K['im']*phi)**2, 0))*phi/K['iq']


def torque_with_temperature(inside, speed, K, hot_read, dt):
    """The drive's torque value corrected with a measured rotor temperature: the field of the rotor is followed with the right resistance."""
    im, iq, slip = K['settings']; phi = field(speed); i = im*phi + 1j*inside*iq/phi; a = WB*slip*im/iq; c = a*(hot_read + 1j*i.imag/i.real); b = a*hot_read*i
    c, b = (c[..., 1:] + c[..., :-1])/2, (b[..., 1:] + b[..., :-1])/2; e, r = np.exp(-c*dt), [b[..., 0]/c[..., 0]]
    for k in range(c.shape[-1]):
        r.append(b[..., k]/c[..., k]*(1 - e[..., k]) + r[-1]*e[..., k])
    return (np.conj(np.stack(r, -1))*i).imag/im/iq


def torque_from_power(P, A, f, K):
    """(electric power - heat of the stator) / frequency. Below GAP_HZ the reading is bridged by a straight line."""
    ok = np.abs(f) > GAP_HZ/RATED_HZ; k = np.arange(len(f)); T = (P - K['rs']*A*A)/np.where(ok, f, 1.0)/K['TN']
    return np.interp(k, k[ok], T[ok]) if ok.any() else np.zeros(len(f))


def with_heat_correction(M, hot, temp):
    """The same motor on a drive that corrects its rotor resistance with a measured temperature, wrong by the factor temp. Returns the motor
    as the drive sees it, and the true resistance / the one the drive uses."""
    return dict(M, Rr=M['Rr']*hot/temp), temp


def read(S, inside_corrected, A1, K, hot, noise, dt):
    """The drive force of one motor from its signals S [N], six ways. inside_corrected: torque value of the same motor on a drive with heat
    correction; A1: size of the current of one cable, taken as a push of the crowd or a pull of the rope; noise: 4 arrays; dt: time between readings."""
    size = torque_from_current(A1*K['clamp'], S['speed'], K); P = (S['v']*np.conj(S['i'])).real*K['volt']*K['clamp']; A = np.abs(S['i'])*K['clamp']
    T = {WAYS[0]: size, WAYS[1]: size*np.sign(S['true']), WAYS[2]: S['inside']*K['drive'] + noise[0],
         WAYS[3]: torque_with_temperature(S['inside'], S['speed'], K, hot*K['temp'], dt)*K['drive'] + noise[1], WAYS[4]: torque_from_power(P, A, S['f'], K) + noise[2],
         WAYS[5]: inside_corrected*K['drive'] + noise[3]}
    return {k: x*K['FN'] for k, x in T.items()}
