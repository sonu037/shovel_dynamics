# G1 design: which handle motions can a rope actually drive? (22 Dec 2026)
# Usage, from the repository root: python -I M2/experiments/09_rope_rack_plant/design/check_rope_can_drive_motion.py
# Static check of the earlier motions E0, E1 (run_MS02P08B_simscape.m) and of the G1 motions C and D.
# Writes nothing. A pose is drivable when (a) the bail station s is inside the handle's travel
# (Rasuli thesis p. 70: s = laser + 5.89 m, laser 0 to 4.91 m, so 5.89 to 10.79 m), (b) the rope pulls
# (T > 0; a rope cannot push), (c) the bail is clear of the sheave, and (d) forces stay finite.
import math
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rope_rack_shovel_model as g   # noqa: E402

SMIN, SMAX = 5.89, 10.79
P = g.P0


def static_forces(q, d, P, Qq=0.0, Qd=0.0):
    r = d + P['c']
    _, _, _, _, Jq, Jd = g.rope(q, d, P)
    a = P['Md']*g.G*(r*np.cos(q) - P['hM']*np.sin(q)) - Qq; b = P['Md']*g.G*np.sin(q) - Qd
    det = Jq + P['Rp']*Jd                     # moment arm of the rope about the rack pitch point
    T = (a + P['Rp']*b)/det
    return T, b - Jd*T, det


def orbit(name):
    w = np.linspace(0, 2*np.pi, 20001)
    if name == 'E0':
        return np.radians(45 + 15*np.sin(w)), 8.75 + 2*np.sin(w)
    if name == 'E1':
        return np.radians(-12 + 9*np.sin(w)), 7.325 + 0.275*np.sin(w)
    qm, qa, kq, dm, da, kd = g.MOTIONS[name]
    return np.radians(qm + qa*np.sin(kq*w)), dm + da*np.sin(kd*w)


if __name__ == '__main__':
    sx, sy = g.sheave(P)
    print(f"sheave centre ({sx:.3f}, {sy:.3f}) m, radius {P['Rs']} m; handle travel s = {SMIN} to {SMAX} m")
    for name in ('E0', 'E1', 'C', 'D'):
        q, d = orbit(name); s = d + P['datum']
        bx, by = s*np.cos(q) - P['hb']*np.sin(q), s*np.sin(q) + P['hb']*np.cos(q)
        D = np.hypot(bx - sx, by - sy)
        inside = D <= P['Rs']
        with np.errstate(invalid='ignore', divide='ignore'):
            T, Fc, det = static_forces(q, d, P)
        bad_s = np.mean((s < SMIN) | (s > SMAX)); push = np.mean(~inside & (T <= 0))
        ok = ~inside
        print(f"{name}: q3 {np.degrees(q.min()):+.0f} to {np.degrees(q.max()):+.0f} deg, s {s.min():.2f} to {s.max():.2f} m | "
              f"s outside the travel {100*bad_s:.0f} % of the cycle, bail inside the sheave {100*inside.mean():.1f} %, rope would have to push {100*push:.0f} %")
        print(f"    least bail-to-sheave-centre distance {D.min():.2f} m | static rope force {np.nanmin(T[ok])/1e3:+.0f} to {np.nanmax(T[ok])/1e3:+.0f} kN | "
              f"crowd {np.nanmin(Fc[ok])/1e3:+.0f} to {np.nanmax(Fc[ok])/1e3:+.0f} kN | rope arm about the rack pitch point {np.nanmin(det[ok]):.2f} to {np.nanmax(det[ok]):.2f} m")
    print("\nE0 with the simplest rope (Rasuli's: bail on the handle axis, sheave as a point, no rack):")
    PR = {**P, **g.STANDARD}
    for w in (-90, -45, -30, -20, 0, 45, 90):
        q, d = math.radians(45 + 15*math.sin(math.radians(w))), 8.75 + 2*math.sin(math.radians(w))
        T, Fc, det = static_forces(q, d, PR)
        print(f"    q3 {math.degrees(q):5.1f} deg, s {d + 1.5:5.2f} m: rope {T/1e3:+9.0f} kN, crowd {Fc/1e3:+9.0f} kN, rope arm about O3 {det:+6.2f} m")
    print("\nLeast rope force on C and D with the worst static 100 kN sine loads (any phase, at the bail or the tip):")
    for name in ('C', 'D'):
        q, d = orbit(name); lo = np.inf
        for sp, hp in ((d + 1.5, P['hb']), (d + 1.5 + P['tip_ahead'], P['ht'])):
            for a in np.linspace(0, 2*np.pi, 73):
                for b in (1.0,):
                    Qq, Qd = g.load_to_joint(1e5*np.sign(np.cos(a)), 1e5*np.sign(np.sin(a)), sp, hp, q)
                    lo = min(lo, static_forces(q, d, P, Qq, Qd)[0].min())
        print(f"    {name}: {lo/1e3:+.0f} kN")
