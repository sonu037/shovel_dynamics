# Check with separate code: the motor errors of the random shovels, calculated a second time in another way.
#   python separate_check.py <random_shovels_start....npz> <start number> [shovels per process]
# The same random numbers are drawn again (that part has to be the same), but the motor, the readings and the way from drive force to digging force are
# written again: the field of the rotor as size and angle in its own frame, the electric power from an energy balance, the force at the teeth from
# the work the forces do. The measuring noise is left out, so single shovels differ a little.
import os, sys
import numpy as np
from scipy.integrate import solve_ivp
from scipy.interpolate import CubicSpline
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import random_shovels_with_motors as rm                                # noqa: E402  only for the draws
from condition_model import forces                                     # noqa: E402
rs, W0 = rm.rs, 2*np.pi*25.4


def draws(start, n):
    """The same draws in the same order as job() in random_shovels_with_motors.py."""
    out = []
    for k in range(4):
        r = np.random.default_rng([start, k])
        for _ in range(n):
            P = rs.shovel(r); rs.model_of(r, P, 'small errors'); M = {c: rm.random_motor(r, c) for c in ('hoist', 'crowd')}; hot = {c: r.uniform(.8, 1.2) for c in M}
            o, peak, on = rs.digging(r, P); forces(rs.check_motion(r), P); e = {c: r.normal(size=6) for c in M}; [r.uniform(0, 1, 3) for c in M]
            out.append((P, M, hot, o, peak, on, e))
    return out


def rotor(need, speed, im, iN, a, heat, T=48.0, ahead=12.0):
    """Rotor field as size R and angle g against the field F that the drive assumes. need, speed: smooth functions of time (many drives at once).
    Returns at ten times per second: R, g, F, current along and across the drive's field."""
    n = len(im); weak = lambda w: 1/np.maximum(1, np.abs(w)); t = np.arange(480)/10

    def currents(time, y):
        R, g, F = y.reshape(3, -1); across = need(time % T)*im*iN/R; ph = weak(speed(time % T)); drive_d = np.clip(3*im*ph - 2*F, .02, 1.2)
        along = (drive_d + across*np.sin(g))/np.cos(g); return R, g, F, along, across, drive_d, along*np.sin(g) + across*np.cos(g)

    def rate(time, y):
        R, g, F, along, across, dd, dq = currents(time, y); return np.concatenate([a*heat*(along - R), a*heat*across/R - a*dq/F, a*(dd - F)])
    s = solve_ivp(rate, (T - ahead, 2*T), np.concatenate([im, 0*im, im]), method='RK45', t_eval=T + t, rtol=1e-7, atol=1e-9, max_step=.1)
    y = np.array([np.array(currents(time, x)) for time, x in zip(s.t, s.y.T)]); return y.transpose(1, 2, 0)      # quantity, drive, time


def tip_error(o, P, dh, dc):
    """Force at the teeth that the errors dh, dc of the drive forces look like. Virtual work with a rope length measured on the drawing."""
    q, d, h = o['q'], o['d'], 1e-6; s0 = np.array([P['LBS']*np.cos(P['boom']), P['LBS']*np.sin(P['boom'])]); tip = np.array([P['datum'] + 2.318, -.55])

    def rope(q, d):
        b = np.array([(d + P['datum'])*np.cos(q) - P['hb']*np.sin(q) - s0[0], (d + P['datum'])*np.sin(q) + P['hb']*np.cos(q) - s0[1]]); D = np.hypot(*b)
        return np.sqrt(D*D - P['Rs']**2) - P['Rs']*(np.arctan2(b[1], b[0]) + np.arccos(P['Rs']/D))                # free rope, less the part on the wheel
    where = lambda q, d: np.array([(d + tip[0])*np.cos(q) - tip[1]*np.sin(q), (d + tip[0])*np.sin(q) + tip[1]*np.cos(q)])
    dT = dh*(1 - P['muh']*np.sign(o['Fh'])*np.tanh(o['vh']/P['eps'])); dR = dc*(1 - P['muc']*np.sign(o['Fm'])*np.tanh(o['vc']/P['eps'])); G = []
    for u in ((h, 0), (0, h)):                                        # work of the drives for a small turn and a small slide
        pull = -(rope(q + u[0], d + u[1]) - rope(q - u[0], d - u[1]))/2/h; push = (u[1] - P['Rp']*u[0])/h; G.append((pull*dT + push*dR, (where(q + u[0], d + u[1]) - where(q - u[0], d - u[1]))/2/h))
    (w1, a), (w2, b) = G; det = a[0]*b[1] - a[1]*b[0]; return -(w1*b[1] - w2*a[1])/det, -(a[0]*w2 - b[0]*w1)/det


def main(file, start, n):
    S = draws(start, n); Z = np.load(file)['ways']; first = np.concatenate([np.arange(n) + k*(len(Z)//4) for k in range(4)]); Z = Z[first, :6, 0]; rows = [(s, c) for s in S for c in ('hoist', 'crowd')]
    g = lambda key: np.array([s[1][c][key] for s, c in rows]); hot = np.array([s[2][c] for s, c in rows]); e = np.array([s[6][c] for s, c in rows]); im, iN, slip, Rs, leak, FN, vN = (g(k) for k in ('im', 'iq', 'slip', 'rs', 'leak', 'FN', 'vN'))
    a = W0*slip*im/iN; t = np.arange(481)/10; loop = lambda u: CubicSpline(t, np.r_[u, u[:1]], bc_type='periodic')
    need_ = np.array([s[3]['Fh' if c == 'hoist' else 'Fm'] for s, c in rows])/FN[:, None]; speed_ = np.array([s[3]['vh' if c == 'hoist' else 'vc'] for s, c in rows])/vN[:, None]
    need, speed = loop(need_.T), loop(speed_.T); q = lambda x: x[:, None]; one = lambda k, s: 1 + s*e[:, k]
    R, ang, F, along, across, dd, dq = rotor(need, speed, im, iN, a, hot); inside = F*dq/q(im*iN); size2 = along**2 + across**2; force = {}
    # one cable: its current 500 times per second with a start angle of its own, twice the mean square over half a second, the part that makes the
    # field taken off. At slow turning one cable cannot show the size of the current; this is part of the error.
    fine = np.arange(24000)/500; up = lambda u: loop(u.T)(fine).T; r = np.random.default_rng(5); angle = np.cumsum(up(speed_ + q(a/W0)*dq/F), 1)*W0/500 + r.uniform(0, 2*np.pi, (len(rows), 1))
    wire2 = 2*(up(dd)*np.cos(angle) - up(dq)*np.sin(angle) + r.normal(0, .01, angle.shape))**2; c = np.cumsum(np.concatenate([wire2[:, -125:], wire2, wire2[:, :126]], 1), 1); size2_ = ((c[:, 250:-1] - c[:, :-251])/250)[:, ::50]
    ph = 1/np.maximum(1, np.abs(speed_)); K = im*one(0, .03); cable = np.sqrt(np.maximum(size2_*q(one(2, .01))**2 - (q(K)*ph)**2, 0))*ph/q(np.sqrt(1 - K*K)); force[0] = cable; force[1] = cable*np.sign(need_)
    force[2] = inside*q(one(4, .01))
    # corrected afterwards: the drive's own currents (field current as set, torque current from its torque value), the rotor field with the measured resistance
    di, qi = q(im)*ph, inside*q(iN)/ph; fd, fq = loop(di.T), loop(qi.T); heat = hot*one(5, .03)

    def follow(time, y):
        x, z = y.reshape(2, -1); d_, q_ = fd(time % 48), fq(time % 48); ws = a*q_/d_; return np.concatenate([a*heat*(d_ - x) + ws*z, a*heat*(q_ - z) - ws*x])
    s = solve_ivp(follow, (36, 96), np.concatenate([im, 0*im]), t_eval=48 + np.arange(480)/10, rtol=1e-7, atol=1e-9, max_step=.1).y.reshape(2, len(im), 480); force[3] = (s[0]*qi - s[1]*di)/q(im*iN)*q(one(4, .01))
    # currents and voltages: electric power from the energy balance (heat of stator and rotor, mechanical power, change of the stored energy)
    Ls = g('Ls'); Lm2 = Ls*(Ls - leak); rotor_i2 = q(Lm2/Ls**2)*((along - R)**2 + across**2); stored = .5*(q(leak)*size2 + q(Lm2/Ls)*(R*R)); d_dt = lambda u: (np.roll(u, -1, 1) - np.roll(u, 1, 1))/.2
    power = q(hot*Rs)*size2 + speed_*need_*q(Lm2/Ls*im*iN) + q(hot*g('Rr'))*rotor_i2 + d_dt(stored)/W0; turn = np.unwrap(np.arctan2(dq, dd)); f = speed_ + q(a/W0)*dq/F + d_dt(turn)/W0
    A2 = size2*q(one(2, .01))**2; T = (power*q(one(3, .005)*one(2, .01)) - q(Rs)*A2)/f/q(Lm2/Ls*im*iN); x = np.arange(480)
    force[4] = np.array([np.interp(x, x[ok], u[ok]) for u, ok in zip(T, np.abs(f)*25.4 > 1)])
    y = rotor(need, speed, im, iN, a*hot/one(5, .03), one(5, .03)); force[5] = y[2]*y[6]/q(im*iN)*q(one(4, .01)); mine = np.empty((len(S), 6))
    for w in range(6):
        d = (force[w]*q(one(1, .01)) - need_)*q(FN)
        for j, (P, _, _, o, peak, on, _) in enumerate(S):
            x_, y_ = tip_error(o, P, d[2*j], d[2*j + 1]); mine[j, w] = 100*np.sqrt(np.mean((x_**2 + y_**2)[on]))/peak
    print(f'{len(S)} shovels. Load error in % of the largest digging force; shovels with at most 10 %'); good = True
    for w, name in enumerate(rm.WAYS):
        diff = np.abs(mine[:, w] - Z[:, w]); ok = np.median(diff) < .5 if w > 1 else abs(np.median(Z[:, w]) - np.median(mine[:, w])) < 2; good &= ok
        print(f"  {name:48s} middle {np.median(Z[:, w]):5.2f}, here {np.median(mine[:, w]):5.2f}; pass {np.sum(Z[:, w] <= 10):3d}, here {np.sum(mine[:, w] <= 10):3d}; single shovels differ by {np.median(diff):.2f} (middle), {np.quantile(diff, .95):.2f} (95 % below)  {'PASS' if ok else 'FAIL'}")
    return good


if __name__ == '__main__':
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 100; sys.exit(0 if main(sys.argv[1], int(sys.argv[2]), n) else 1)
