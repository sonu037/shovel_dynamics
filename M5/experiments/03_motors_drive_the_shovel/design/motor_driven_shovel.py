# A rope and rack shovel that is really driven by its two motors, and the ground that pushes back.
# DESIGN CALCULATION in Python, not an experiment and not a result. Plan: ../test_plan.md.
# In all earlier tests the motors followed a motion that was given. Here the motors pull and push: a speed control asks for a torque, the drive gives it only up
# to its limit, the magnetic field needs time, the rotor may be hot, the rope stretches, and the tooth moves only as far as the ground lets it.
# The shovel (M2/experiments/09_rope_rack_plant) and the motor (M5/experiments/01_which_motor_signals) are the audited ones, written out again for numba.
# check_with_separate_code.py solves the same shovel with the audited functions and another solver.
# Units: metre, kilogram, newton, radian, second. Motor quantities are shares of the rated ones, as in motor_and_drive.py.
import math
import numpy as np
from numba import njit

WB = 2*math.pi*25.4                                                    # rated frequency of the motors [rad/s]
G = 9.80665
PERIOD, RAMP, W0 = 48.0, 10.0, 2*math.pi/48.0                          # the motion repeats after 48 s and starts smoothly within 10 s
CONTROL = 6.0                                                          # speed control of both drives [rad/s]
FOLLOW = 1.0                                                           # how fast the operator corrects a position that lags behind [1/s]
FASTEST = (1.6, 0.7)                                                   # largest speed that is asked for: rope and crowd [m/s]
SIZES = ('Md', 'hM', 'Rp', 'Mh', 'Mc', 'muh', 'muc', 'Izz', 'c', 'fv3', 'fc3', 'fv4', 'fc4', 'datum', 'LBS', 'boom', 'Rs', 'hb', 'tip_ahead', 'ht', 'eps', 'yield_speed')
# yield_speed: tooth speed at which the ground gives 71 % of its strength [m/s]
SETUP = ('x00', 'T0', 'K', 'C', 'ml', 'Fc0', 'q0', 'd0')
MOTOR = ('FN', 'vN', 'im', 'iq', 'a', 'hot', 'limit', 'curve')         # a: rate of the rotor field [1/s]; hot: true rotor resistance / the one the drive uses
OUT = ('T', 'Fh', 'Fm', 'Fx', 'Fy', 'uh', 'uc', 'idh', 'iqh', 'idc', 'iqc', 'slip_h', 'slip_c', 'vh', 'vc')
START = ('q', 'qd', 'd', 'dd', 'xh', 'vh_', 'sum_h', 'sum_c', 'rrh', 'rih', 'Fluxh', 'rrc', 'ric', 'Fluxc')      # names of the 14 states


@njit(cache=True)
def rope(q, d, P):
    """Rope travel (up to a constant) and its change with the handle angle and with the crowd travel. Same as rope() of the audited shovel."""
    datum, LBS, boom, Rs, hb = P[13], P[14], P[15], P[16], P[17]
    c, s = math.cos(q), math.sin(q); S = d + datum
    cx, cy = S*c - hb*s - LBS*math.cos(boom), S*s + hb*c - LBS*math.sin(boom)
    lt = math.sqrt(cx*cx + cy*cy - Rs*Rs); th = math.atan2(cy, cx) + math.atan2(lt, Rs)
    ex, ey = -math.sin(th), math.cos(th); along, normal = ex*c + ey*s, -ex*s + ey*c
    return Rs*th - lt, S*normal - hb*along, along


@njit(cache=True)
def from_table(t, f):
    """Straight lines through a table that covers one period."""
    n = len(f); x = (t % PERIOD)*n/PERIOD; i = int(x); u = x - i
    return f[i % n]*(1 - u) + f[(i + 1) % n]*u


@njit(cache=True)
def smooth_start(t):
    x = min(max(t/RAMP, 0.), 1.); return x*x*x*(10 - 15*x + 6*x*x), 30*x*x*(1 - x)**2/RAMP


@njit(cache=True)
def wanted(t, mm, push):
    """Handle angle and crowd travel that the operator wants, with their speeds. While digging the crowd is asked to go further out (push)."""
    a, ad = smooth_start(t); u, v = mm[2]*W0*t + mm[3], mm[6]*W0*t + mm[7]; qa = math.radians(mm[1])
    return (math.radians(mm[0]) + a*qa*math.sin(u), ad*qa*math.sin(u) + a*qa*mm[2]*W0*math.cos(u),
            mm[4] + a*mm[5]*math.sin(v) + a*from_table(t, push), ad*mm[5]*math.sin(v) + a*mm[5]*mm[6]*W0*math.cos(v))


@njit(cache=True)
def curve(y, share):
    """Current that is needed for a field y (share of the rated field). share = 1: a straight line. Below 1 the iron fills up: share*y + (1 - share)*y^4."""
    return y*(share + (1 - share)*y*y*y)


@njit(cache=True)
def motor(rr, ri, F, u, w, m):
    """One motor. rr, ri: true rotor field; F: field that the drive believes in (as currents that would make them); u: torque that the drive aims at; w: speed.
    Returns the rates of rr, ri, F, then the true torque, the two parts of the current and the slip. All as shares of the rated values."""
    im, iq0, a, hot, share = m[2], m[3], m[4], m[5], m[7]
    want = im*min(1., 1/max(abs(w), 1e-9))
    id_ = min(max(im*curve(want/im, share) + 2*(want - F), .02), 1.2); iq = u*im*iq0/F; ws = iq/F
    size = math.sqrt(rr*rr + ri*ri); k = curve(size/im, share)*im/max(size, 1e-9)
    return (a*(hot*(id_ - rr*k) + ws*ri), a*(hot*(iq - ri*k) - ws*rr), a*(id_ - im*curve(F/im, share)), (rr*iq - ri*id_)/im/iq0, id_, iq, a/WB*ws)


@njit(cache=True)
def control(total, speed, asked, start, mass, m):
    """Speed control of one drive. Returns the torque that the drive aims at and the rate of its sum. The torque has a limit; above the rated speed the power has it."""
    u = (start + mass*CONTROL*(asked - speed) + total)/m[0]; top = m[6]*min(1., m[1]/max(abs(speed), 1e-9)); s = min(max(u, -top), top)
    return s, mass*CONTROL*CONTROL/4*(asked - speed) - 4*(u - s)*m[0]


@njit(cache=True)
def rate(t, x, P, S, mm, strength, push, H, C, dx, y):
    """Rates of the 14 states and the 15 values of OUT."""
    Md, h, Rp, Mh, Mc, mu, muc, Izz, c, fv3, fc3, fv4, fc4 = P[:13]; ahead, high, eps, v0 = P[18], P[19], P[20], P[21]; x00, T0, K, D, ml, Fc0 = S[:6]
    q, w, d, v, xh, vh = x[:6]; X, Jq, Jd = rope(q, d, P); T = T0 + K*(xh - X + x00) + D*(vh - Jq*w - Jd*v); vc = v - Rp*w
    # what the operator asks of the two drives
    qs, qsd, ds, dsd = wanted(t, mm, push); Xs, Jqs, Jds = rope(qs, ds, P)
    ask_h = min(max(Jqs*qsd + Jds*dsd + FOLLOW*(Xs - x00 - xh), -FASTEST[0]), FASTEST[0]); ask_c = min(max(dsd - Rp*qsd + FOLLOW*(ds - Rp*qs - d + Rp*q), -FASTEST[1]), FASTEST[1])
    uh, dx[6] = control(x[6], vh, ask_h, T0, Mh + ml, H); uc, dx[7] = control(x[7], vc, ask_c, Fc0, Mc + Md, C)
    a = motor(x[8], x[9], x[10], uh, vh/H[1], H); b = motor(x[11], x[12], x[13], uc, vc/C[1], C); Fh, Fm = a[3]*H[0], b[3]*C[0]
    # the ground pushes against the motion of the tooth
    sp, cq, sq = d + P[13] + ahead, math.cos(q), math.sin(q); out, up = v - w*high, w*sp      # speed of the tooth along and across the handle
    size = smooth_start(t)[0]*from_table(t, strength)/math.sqrt(out*out + up*up + v0*v0); al, pe = -size*out, -size*up
    Fx, Fy = al*cq - pe*sq, al*sq + pe*cq; r = d + c; Fr = Fm - muc*abs(Fm)*math.tanh(vc/eps)
    bq = Jq*T - Rp*Fr + sp*pe - high*al - 2*Md*r*v*w - Md*G*(r*cq - h*sq) - fv3*w - fc3*math.tanh(w/eps)
    bd = Jd*T + Fr + al + Md*r*w*w - Md*G*sq - fv4*v - fc4*math.tanh(v/eps)
    a11 = Izz + Md*(r*r + h*h) + Mc*Rp*Rp; a12 = -Md*h - Mc*Rp; a22 = Md + Mc; det = a11*a22 - a12*a12
    dx[0] = w; dx[1] = (a22*bq - a12*bd)/det; dx[2] = v; dx[3] = (a11*bd - a12*bq)/det; dx[4] = vh; dx[5] = (Fh - mu*abs(Fh)*math.tanh(vh/eps) - T)/Mh
    dx[8:11] = a[:3]; dx[11:14] = b[:3]; y[:] = (T, Fh, Fm, Fx, Fy, uh, uc, a[4], a[5], b[4], b[5], a[6], b[6], vh, vc)


@njit(cache=True)
def run(x, P, S, mm, strength, push, H, C, n, sub, h):
    """Runge-Kutta of fourth order with a fixed step h; every sub-th step is kept, n of them."""
    N = len(x); X = np.empty((n, N)); Y = np.empty((n, 15)); k1, k2, k3, k4, y = np.empty(N), np.empty(N), np.empty(N), np.empty(N), np.empty(15)
    for i in range(n):
        for j in range(sub):
            t = (i*sub + j)*h; rate(t, x, P, S, mm, strength, push, H, C, k1, y)
            if j == 0:
                X[i] = x; Y[i] = y
            rate(t + h/2, x + h/2*k1, P, S, mm, strength, push, H, C, k2, y); rate(t + h/2, x + h/2*k2, P, S, mm, strength, push, H, C, k3, y)
            rate(t + h, x + h*k3, P, S, mm, strength, push, H, C, k4, y); x = x + h/6*(k1 + 2*k2 + 2*k3 + k4)
    return X, Y


@njit(cache=True)
def follow_rate(r, F, tn, w, m, out):
    """The motor when the true torque tn is given: the drive aims at what is needed. Used for the slow check motions with a known weight."""
    im, iq0 = m[2], m[3]; want = im*min(1., 1/max(abs(w), 1e-9)); id_ = min(max(im*curve(want/im, m[7]) + 2*(want - F), .02), 1.2)
    iq = (tn*im*iq0 + r.imag*id_)/r.real; u = F*iq/im/iq0; a = motor(r.real, r.imag, F, u, w, m); out[:] = (u, id_, iq, a[6]); return complex(a[0], a[1]), a[2]


@njit(cache=True)
def follow(need, speed, m, dt, sub=5, before=10.0):
    """Signals of one motor for a torque and a speed that repeat after len(need) readings. "before" seconds of the end are run first."""
    n = len(need); k = int(round(before/dt)); h = dt/sub; r, F = complex(m[2], 0.), m[2]; Y = np.empty((n, 4)); R = np.empty(n, np.complex128); y, z = np.empty(4), np.empty(4)
    for i in range(-k, n):
        a, b = i % n, (i + 1) % n
        for j in range(sub):
            at = lambda u, s: u[a] + (u[b] - u[a])*s
            s0, s1, s2 = j/sub, (j + .5)/sub, (j + 1)/sub
            r1, F1 = follow_rate(r, F, at(need, s0), at(speed, s0), m, y)
            if j == 0 and i >= 0:
                Y[i] = y; R[i] = r
            r2, F2 = follow_rate(r + h/2*r1, F + h/2*F1, at(need, s1), at(speed, s1), m, z); r3, F3 = follow_rate(r + h/2*r2, F + h/2*F2, at(need, s1), at(speed, s1), m, z)
            r4, F4 = follow_rate(r + h*r3, F + h*F3, at(need, s2), at(speed, s2), m, z); r, F = r + h/6*(r1 + 2*r2 + 2*r3 + r4), F + h/6*(F1 + 2*F2 + 2*F3 + F4)
    return Y, R


@njit(cache=True)
def torque_with_heat(u, id_, im, iq0, a, hot, share, dt, wrap, sub=8):
    """True torque from the torque value u and the field current id_ that the drive records, for a rotor resistance "hot" times the one the drive uses. The drive's
    own belief about the field follows from id_; the true field follows from both parts of the current. wrap: the signals repeat (the end is run first)."""
    n = len(u); T = np.empty(n); F = max(id_[0], .05); r = complex(F, 0.); d = dt/sub; start = int(12/dt)
    for i in range(-start, n):
        p = (i % n) if wrap else max(i, 0); e = (p + 1) % n if wrap else min(max(i, 0) + (1 if i >= 0 else 0), n - 1)
        for k in range(sub):
            s = (k + .5)/sub if k else 0.                              # values in the middle of the small step; at k = 0 first the reading itself
            if k == 0 and i >= 0:
                iq = u[p]*im*iq0/F; T[i] = (r.real*iq - r.imag*id_[p])/im/iq0
            s = (k + .5)/sub; uu, dd = u[p] + (u[e] - u[p])*s, id_[p] + (id_[e] - id_[p])*s
            F_ = max(F + d/2*a*(dd - im*curve(F/im, share)), .02); iq = uu*im*iq0/F_; ws = iq/F_; size = abs(r); y = curve(size/im, share)*im/max(size, 1e-9)
            z = -a*(hot*y + 1j*ws); ex = np.exp(z*d); r = r*ex + a*hot*complex(dd, iq)*(ex - 1)/z; F = max(F + d*a*(dd - im*curve(F_/im, share)), .02)
    return T
