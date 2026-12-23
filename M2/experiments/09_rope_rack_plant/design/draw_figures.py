# G1 design figures (22 Dec 2026): (1) the geometry to scale, (2) predicted errors. DESIGN CALCULATION.
# Usage, from the repository root: python -I M2/experiments/09_rope_rack_plant/design/draw_figures.py
# Writes figure1_machine_geometry.png and figure2_predicted_load_errors.png beside this file.
import math
import os
import sys
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt   # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rope_rack_shovel_model as g   # noqa: E402

BLUE, ORANGE, AQUA, INK, MUTE, GRID = '#257de0', '#f47230', '#00b894', '#191919', '#666666', '#dddddd'
plt.rcParams.update({'font.size': 10, 'text.color': INK, 'axes.edgecolor': MUTE, 'axes.labelcolor': INK,
                     'xtick.color': MUTE, 'ytick.color': INK, 'font.family': 'DejaVu Sans'})


def geometry():
    P = g.P0; q, d = math.radians(-20.0), 7.75
    u, n = np.array([math.cos(q), math.sin(q)]), np.array([-math.sin(q), math.cos(q)])
    s = d + P['datum']; S = np.array(g.sheave(P)); Rs, Rp = P['Rs'], P['Rp']
    B = s*u + P['hb']*n; C = (d + P['c'])*u + P['hM']*n; tip = (s + P['tip_ahead'])*u + P['ht']*n
    _, th, ex, ey, _, _ = g.rope(q, d, P, math)
    tan = S + Rs*np.array([math.cos(th), math.sin(th)]); e = np.array([ex, ey])
    fig, ax = plt.subplots(figsize=(10.4, 7.6), dpi=200); ax.set_aspect('equal'); ax.axis('off')
    ax.plot([0, S[0]], [0, S[1]], color='#b8b8b8', lw=9, solid_capstyle='round', zorder=1)           # boom
    ax.text(2.3, 3.5, 'boom, 45°', color=MUTE, rotation=45, ha='center')
    a = np.linspace(th, math.radians(135), 60)
    ax.add_patch(plt.Circle(S, Rs, fc='white', ec=INK, lw=1.4, zorder=2)); ax.plot(*S, 'o', color=INK, ms=4, zorder=3)
    ax.plot(S[0] + Rs*np.cos(a), S[1] + Rs*np.sin(a), color=BLUE, lw=3, zorder=4)
    lead = S + Rs*np.array([math.cos(a[-1]), math.sin(a[-1])]); v = np.array([-math.sin(a[-1]), math.cos(a[-1])])
    ax.plot([lead[0], lead[0] + 2.4*v[0]], [lead[1], lead[1] + 2.4*v[1]], color=BLUE, lw=3, zorder=4)
    ax.text(*(lead + 2.6*v + [-0.1, -0.2]), 'to the hoist drum', color=INK, ha='right', va='center')
    ax.plot([tan[0], B[0]], [tan[1], B[1]], color=BLUE, lw=3, zorder=4)
    ax.text(*(0.5*(tan + B) + [0.25, 0.4]), 'hoist rope: can only pull,\nstretches with load', color=INK, va='center')
    ax.text(S[0] + 1.4, S[1] + 0.35, 'boom-point sheave,\nradius R$_s$', color=INK, va='center')
    h0, h1 = -1.2*u + 0.34*n, (s - 0.9)*u + 0.34*n; dep = 0.7                                       # handle with rack below
    ax.add_patch(plt.Polygon([h0, h1, h1 + dep*n, h0 + dep*n], fc='#ececec', ec=INK, lw=1.2, zorder=3))
    for k in np.arange(-1.1, s - 1.0, 0.22):
        ax.plot(*zip(k*u + 0.34*n, (k + 0.08)*u + 0.22*n, (k + 0.16)*u + 0.34*n), color=INK, lw=0.8, zorder=4)
    back = (s - 0.9)*u
    dip = np.array([back + 1.15*n, B + 0.35*n, B + 0.9*u + 0.25*n, tip, back - 1.5*n])
    ax.add_patch(plt.Polygon(dip, fc='#ececec', ec=INK, lw=1.2, zorder=3))
    ax.add_patch(plt.Circle((0, 0), Rp, fc='white', ec=INK, lw=1.4, zorder=5)); ax.plot(0, 0, 'o', color=INK, ms=4, zorder=6)
    ax.plot([0, 12.3*u[0]], [0, 12.3*u[1]], color=MUTE, lw=0.9, ls=(0, (6, 4)), zorder=2)
    ax.text(-0.45, -0.75, 'O$_3$: shipper shaft and pinion,\nradius R$_p$\nhandle angle q$_3$ = −20°', color=INK, ha='right', va='center')

    def arrow(p, vec, col, txt, off, **k):
        ax.annotate('', xy=p + vec, xytext=p, arrowprops=dict(arrowstyle='-|>', color=col, lw=2.4, shrinkA=0, shrinkB=0), zorder=8)
        ax.text(*(p + vec + np.array(off)), txt, color=INK, zorder=9, **k)
    arrow(Rp*n, 1.9*u, AQUA, '', (0, 0))
    ax.annotate('crowd force F$_c$ on the rack:\nmoves the handle and also\nturns it by −R$_p$F$_c$', xy=Rp*n + 1.3*u, xytext=(0.6, -3.0), color=INK, va='center',
                arrowprops=dict(arrowstyle='-', color=MUTE, lw=0.8), zorder=9)
    arrow(B, 1.9*e, BLUE, '', (0, 0)); ax.text(*(B + 1.35*e + [-0.45, 0.0]), 'T', color=INK, va='center', fontsize=12)
    arrow(C, np.array([0, -1.7]), MUTE, 'weight M$_d$g', (0, -0.3), ha='center')
    ax.plot(*C, 'o', color=INK, ms=6, zorder=9)
    arrow(tip, np.array([-1.6, 0]), ORANGE, '', (0, 0)); arrow(tip, np.array([0, -1.5]), ORANGE, 'F$_y$ (here downward)', (0.15, 0.1))
    ax.text(*(tip + [-1.3, -0.45]), 'F$_x$ (here inward)', color=INK, ha='right')
    ax.plot(*tip, 'o', color=ORANGE, ms=8, zorder=10); ax.text(*(tip + [0.25, 0.1]), 'tooth tip\n(load at the lip)', color=INK, va='center', bbox=dict(fc='white', ec='none', pad=1))
    ax.plot(*B, 'o', color=INK, ms=6, zorder=10); ax.text(*(B + [0.35, 0.45]), 'bail (load point\nof all earlier tests)', color=INK, va='bottom')
    ax.set_xlim(-5.2, 14.6); ax.set_ylim(-7.0, 9.2)
    ax.set_title('Rope- and rack-driven front end, drawn to scale in the middle of the test motion', loc='left', fontsize=12, color=INK)
    ax.text(-5.2, -6.9, 'Outline of handle and dipper is schematic. Sheave, pinion, bail, centre of mass and tip positions are the values of SPEC.md section 6.', color=MUTE, fontsize=8.5)
    fig.savefig(os.path.join(HERE, 'figure1_machine_geometry.png'), bbox_inches='tight', facecolor='white'); plt.close(fig)


def errors():
    a5, a6, b5 = (g.simulate(P, 'D', 'XY', w) for P, w in ((g.L1, 'tip'), (g.L1, 'moving'), (g.L2, 'tip')))
    r = lambda e: (g.stats(e[0])[1], g.stats(e[1])[1])
    out = lambda o, n: r(g.estimate(o, {**o['P'], **g.TERMS[n]}, 'tip'))
    P = g.L1
    groups = [('Where the load acts', [
                  ('load at the lip, estimator assumes the bail', r(g.estimate(a5, P, 'bail'))),
                  ('contact point moves 1 m, estimator assumes the tip', r(g.estimate(a6, P, 'tip'))),
                  ('contact point 0.3 m wrong along the handle', r(g.estimate(a5, P, 'tip', dpoint=(0.3, 0))))]),
              ('Rope and rack term left out', [(t, out(a5, n)) for t, n in (
                  ('sheave radius', 'sheave radius'), ('offsets of bail and mass from the handle line', 'normal offsets'), ('rack moment', 'rack moment'))]
                  + [('rope stretch (motor encoders only)', r(g.estimate(a5, P, 'tip', sensors='drive')))]),
              ('Drive term left out (sizes are placeholders)', [(t, out(b5, n)) for t, n in (
                  ('losses in the drives', 'drive losses'), ('inertia of the crowd drive', 'crowd drive inertia'), ('inertia of the hoist drive', 'hoist drive inertia'))]),
              ('For comparison', [('earlier wrong values: M$_d$ +5 %, I$_{zz}$ +10 %, c +0.05 m', r(g.estimate(
                  a5, {**P, 'Md': 1.05*P['Md'], 'Izz': 1.1*P['Izz'], 'c': P['c'] + 0.05}, 'tip')))])]
    fig, ax = plt.subplots(figsize=(10.4, 7.4), dpi=200); y = 0.0; ticks = []
    for title, rows in groups:
        ax.text(-0.6, y - 0.15, title, ha='right', va='center', fontweight='bold', transform=ax.transData)
        y += 0.8
        for name, (fx, fy) in rows:
            for dy, v, col in ((-0.17, fx, BLUE), (0.17, fy, ORANGE)):
                ax.barh(y + dy, v, height=0.29, color=col, zorder=3); ax.text(v + 0.5, y + dy, f'{v:.1f}', va='center', fontsize=8.5)
            ticks.append((y, name)); y += 0.95
        y += 0.35
    ax.set_yticks([t[0] for t in ticks], [t[1] for t in ticks]); ax.invert_yaxis(); ax.tick_params(length=0)
    ax.set_xlim(0, 50); ax.xaxis.grid(True, color=GRID, lw=0.7); ax.set_axisbelow(True)
    for k in ('top', 'right', 'left'):
        ax.spines[k].set_visible(False)
    ax.set_xlabel('predicted error of the load estimate, RMS over 48 s, kN (load: 100 kN sine in x and in y)')
    ax.legend([plt.Rectangle((0, 0), 1, 1, color=c) for c in (BLUE, ORANGE)], ['horizontal force F$_x$', 'vertical force F$_y$'],
              loc='lower right', frameon=False)
    ax.set_title('What each missing piece would cost: predictions before the experiment', loc='left', fontsize=12, x=-0.62, pad=12)
    fig.savefig(os.path.join(HERE, 'figure2_predicted_load_errors.png'), bbox_inches='tight', facecolor='white'); plt.close(fig)


if __name__ == '__main__':
    geometry(); errors()
