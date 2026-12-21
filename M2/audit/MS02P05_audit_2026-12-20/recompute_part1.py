# Read-only. Usage (from the repository root): python -I recompute_part1.py M2/experiments/05_configuration_sweep/rev2/MS02P05_20261118_145954.mat
# Read-only recompute of MS02P05 Part 1 maps and predictions from first principles.
import sys, h5py, numpy as np
f = h5py.File(sys.argv[1], 'r'); M = f['R/maps']
q = np.array(M['q3_deg']).ravel(); d = np.array(M['d4_m']).ravel()
g = 9.80665; Q, D = np.meshgrid(np.deg2rad(q), d, indexing='xy')   # shape (71,131): rows d4, cols q3
s = D + 1.5; r = D - 1.32
sF3 = s*np.cos(Q); sF4 = np.sin(Q); sM3 = g*r*np.cos(Q); sM4 = g*np.sin(Q)
det = sF3*sM4 - sM3*sF4
# MATLAB stores (131,71) arrays transposed in HDF5 -> h5py shape (71,131) = MATLAB (131x71)'
st = {k: np.array(M[k]) for k in ['sF3','sF4','sM3','sM4','det']}
print('stored shape', st['det'].shape, 'grid q', q[0], q[-1], len(q), 'd4', d[0], d[-1], len(d))
for k, v in [('sF3',sF3),('sF4',sF4),('sM3',sM3),('sM4',sM4),('det',det)]:
    S = st[k]; S = S if S.shape == v.shape else S.T
    print(f'{k}: max |stored - recomputed| = {np.max(np.abs(S - v)):.3e}  (max |value| {np.max(np.abs(v)):.3g})')
closed = 2.82*g*np.sin(Q)*np.cos(Q)
print('det vs 2.82 g sin cos: max abs diff %.3e; 2.82 g / 2 = %.6f' % (np.max(np.abs(det-closed)), 2.82*g/2))
# theta_W
th = np.array(M['thetaW_deg']); Ln = np.array(M['Ln_m']).ravel()
for k, L in enumerate(Ln):
    a = np.stack([sF3, L*sF4]); b = np.stack([sM3, L*sM4])
    c = np.abs((a*b).sum(0))/np.sqrt((a*a).sum(0)*(b*b).sum(0))
    t = np.rad2deg(np.arccos(np.clip(c, -1, 1)))
    S = th[k]; S = S if S.shape == t.shape else S.T
    print(f'theta_W L_n={L:g}: max |stored - recomputed| {np.max(np.abs(S-t)):.3e} deg; on q3=0 max {t[:, q==0].max():.2e}; at q3=45, d4=7.3: {t[np.argmin(abs(d-7.3)), q==45][0]:.3f} deg; max over grid {t.max():.2f}')
# predictions
i0 = np.where(q == 0)[0][0]; i45 = np.where(q == 45)[0][0]
rel = lambda a: abs(det[0, q == a][0])/abs(det[0, i45])
print('P3 rel det -21/-10/-3/0:', ['%.4f' % rel(a) for a in (-21, -10, -3, 0)], ' det(45) =', det[0, i45])
def env(qr, dr): return (q[None, :] >= qr[0]-1e-9) & (q[None, :] <= qr[1]+1e-9) & (d[:, None] >= dr[0]-1e-9) & (d[:, None] <= dr[1]+1e-9)
E1 = env([-21, -3], [7.05, 7.60]) | env([-22, -18], [7.05, 7.60]); E2 = env([-45, 25], [4.2, 8.8])
print('P1 min |sF3| E1 %.4f  E2 %.4f' % (np.abs(sF3[E1]).min(), np.abs(sF3[E2]).min()))
print('P2 |sF4| at -3 deg %.4f' % abs(np.sin(np.deg2rad(-3))))
rr = d - 1.32
e1 = (d >= 7.05-1e-9) & (d <= 7.60+1e-9); e2 = (d >= 4.2-1e-9) & (d <= 8.8+1e-9)
print('P5 E1 %.4f m/s^2, E2 %.4f m/s^2' % ((0.2 + rr[e1]*0.080**2).max(), (0.5 + rr[e2]*0.45**2).max()))
# zero locus: sign change or zero in each d4 row
zl = [q[np.where(np.diff(np.sign(det[i])) != 0)[0]] for i in range(len(d))]
print('zero locus examples (sign change after q3 =):', zl[0], zl[35], zl[-1])
