# Independent check of the main numbers of RESULTS.md. Written after the run, from Newton's laws, without any
# of the project's functions: it reads the Simscape signals and typed values only. It judges nothing.
# Usage, from the repository root: python -I M2/experiments/09_rope_rack_plant/rev1/independent_check.py
import os
import numpy as np
from scipy.io import loadmat
FOLDER = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'results')
M, I, G = 54300.0, 287900.0, 9.80665
SHAFT_TO_SHEAVE, SHEAVE_R, PINION_R = 9.21*np.sqrt(0.5), 1.085, 0.340
BAIL_UP, MASS_UP, TIP_AHEAD, TIP_UP = 0.639, 0.304, 2.318, -0.550
DRIVES = {'A': (1000.0, 1000.0, 0.0, 0.0), 'B': (57345.0, 302396.0, 0.07, 0.08)}   # hoist mass, crowd mass, losses


def errors(run, file, assumed_tip, sheave_r=SHEAVE_R, pinion_r=PINION_R, offsets=1.0, loss=1.0, mh=1.0, mc=1.0):
    """RMS error in kN of Fx and Fy. The factors remove one term from the estimator."""
    S = loadmat(os.path.join(FOLDER, file), simplify_cells=True)['signals']
    k = (S['t'] > 24 - 1e-6) & (S['t'] < 72 - 1e-6)
    q, w, a, d, v, b = S['handle_motion'][k].T
    vh, ah, Fh = S['hoist_drive'][k][:, 1:4].T
    vc, ac, Fc = S['crowd_drive'][k][:, 1:4].T
    Fx, Fy = S['load'][k][:, :2].T
    Mh, Mc, lh, lc = DRIVES[run[0]]
    # force left for the rope and the rack after drive losses and drive inertia
    T = Fh - loss*lh*abs(Fh)*np.tanh(vh/1e-3) - mh*Mh*ah
    R = Fc - loss*lc*abs(Fc)*np.tanh(vc/1e-3) - mc*Mc*ac
    c, s = np.cos(q), np.sin(q)
    bail, hb, hm, r = d + 1.5, offsets*BAIL_UP, offsets*MASS_UP, d - 1.32
    # rope direction: line from the bail to the sheave centre, turned to the outer tangent
    X, Y = SHAFT_TO_SHEAVE - (bail*c - hb*s), SHAFT_TO_SHEAVE - (bail*s + hb*c)
    angle = np.arctan2(Y, X) - np.arcsin(sheave_r/np.hypot(X, Y))
    along, across = T*np.cos(angle - q), T*np.sin(angle - q)
    # Newton along the handle, then moments about the shipper shaft
    F_along = M*(b - hm*a - r*w*w) + M*G*s + 1473*v + 480*np.tanh(v/1e-3) - along - R
    moment = (I + M*(r*r + hm*hm))*a - M*hm*b + 2*M*r*v*w + M*G*(r*c - hm*s) + 3800*w + 340*np.tanh(w/1e-3) \
        - (bail*across - hb*along) + pinion_r*R
    ahead, up = (bail + TIP_AHEAD, TIP_UP) if assumed_tip else (bail, BAIL_UP)
    F_across = (moment + up*F_along)/ahead
    ex, ey = F_along*c - F_across*s - Fx, F_along*s + F_across*c - Fy
    return [np.sqrt(np.mean(e*e))/1e3 for e in (ex, ey)]


if __name__ == '__main__':
    A5, B5 = 'run_A5_load_in_x_and_y_at_the_tooth_tip.mat', 'run_B5_load_in_x_and_y_at_the_tooth_tip.mat'
    for text, result, spec in (
            ('A5, told the tooth tip', errors('A5', A5, True), (0, 0)),
            ('A5, told the bail', errors('A5', A5, False), (9.898, 17.103)),
            ('A5, sheave radius left out', errors('A5', A5, True, sheave_r=0.0), (44.947, 6.622)),
            ('A5, bail and mass offsets left out', errors('A5', A5, True, offsets=0.0), (9.157, 5.505)),
            ('A5, rack moment left out', errors('A5', A5, True, pinion_r=0.0), (1.560, 3.013)),
            ('B5, told the tooth tip', errors('B5', B5, True), (0, 0)),
            ('B5, drive losses left out', errors('B5', B5, True, loss=0.0), (9.800, 24.818)),
            ('B5, crowd drive inertia left out', errors('B5', B5, True, mc=0.0), (22.150, 11.548)),
            ('B5, hoist drive inertia left out', errors('B5', B5, True, mh=0.0), (1.688, 7.546))):
        print(f'{text:36s} F_x {result[0]:7.3f} (spec {spec[0]:6.3f})   F_y {result[1]:7.3f} (spec {spec[1]:6.3f}) kN RMS')
