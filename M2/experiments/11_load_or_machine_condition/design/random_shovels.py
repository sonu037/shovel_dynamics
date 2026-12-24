# Part B: random shovels. Can a change be named from a daily check motion with the empty dipper, before it spoils the load reading?
#   python random_shovels.py limits <start number>              healthy shovels only; sets the alarm limits once, alarm_limits.json
#   python random_shovels.py shares <start number> [shovels]    new shovels; all cases, every case with its own shovels; writes to the current folder
# DESIGN CALCULATION. Set OMP_NUM_THREADS=1 before starting; four processes share the work.
import json, os, sys, time
from multiprocessing import Pool
from condition_model import *
FS = 10.0; MOTIONS_A_DAY = 6                                    # 6 x 48 s, about five minutes
MAIN = dict(model='small errors', friction=0.10, reading=0.5, stuck=0.3, force_noise=20e3, slow_error=5e3, same_motion=False)
CASES = {'main case': {}, 'point at the centre': dict(model='centre'), 'point as drawn': dict(model='as drawn'), 'point at the outer edge': dict(model='outer edge'),
         'friction varies 20 %': dict(friction=0.20), 'friction varies 5 %': dict(friction=0.05), 'force readings drift 2 %': dict(reading=2.0),
         'larger slow error, 12 kN': dict(slow_error=12e3), 'the same motion every day': dict(same_motion=True)}
SIZES = {'hoist loss': [1, 2, 3, 4, 5, 6, 8, 10], 'crowd loss': [2, 4, 6, 8, 10, 12, 16], 'saddle friction': [.25, .5, 1, 1.5, 2, 3, 4],
         'slide friction': [.2, .4, .6, 1, 1.5, 2, 3], 'dead weight': [.5, 1, 1.5, 2, 2.5, 3, 4]}
IN_WORDS = {'hoist loss': (1, 'points'), 'crowd loss': (1, 'points'), 'saddle friction': (20, 'kN m'), 'slide friction': (5, 'kN'), 'dead weight': (1, 't')}

DRAWN = ['Rs', 'Rp', 'hb', 'hM', 'Md', 'c', 'Izz', 'Mh', 'Mc', 'muh', 'muc']                     # the sizes that make one random shovel


def shovel(r):
    u = r.uniform; lu = lambda a, b: float(np.exp(u(np.log(a), np.log(b))))
    return dict(g.L2, Rs=u(.7, 1.2), Rp=u(.25, .45), hb=u(.3, .9), hM=u(0, .5), Md=u(46e3, 62e3), c=u(-1.8, -.9), Izz=lu(1.5e5, 6e5),
                Mh=lu(5.7e3, 5.7e5), Mc=lu(1e5, 4.5e5), muh=u(.03, .12), muc=u(.03, .12))


def model_of(r, P, kind):
    if kind != 'small errors':
        return standard_model(P, kind)
    E = dict(P)
    for k, s in dict(Rs=.02, Rp=.01, hb=.05, hM=.05, LBS=.05, boom=.005, datum=.03, c=.05).items():
        E[k] += r.normal(0, s)
    for k, s in dict(Md=.03, Izz=.1, Mh=.1, Mc=.1, muh=.2, muc=.2).items():
        E[k] *= 1 + r.normal(0, s)
    return E


def check_motion(r):
    while True:
        qa, da, kq, kd = r.uniform(12, 20), r.uniform(.5, .75), int(r.integers(1, 4)), int(r.integers(2, 6))
        z = motion((r.uniform(-40 + qa, -qa), qa, kq, r.uniform(0, 6.283), r.uniform(7 + da, 8.5 - da), da, kd, r.uniform(0, 6.283)), FS)
        if kq != kd and np.abs(z['dd']).max() < 0.7 and np.abs(z['qd']).max() < 0.19:
            return z


def one_day(r, P, E, x, c, motions=None, rope=None):
    """Seven terms read on one day: friction and force readings of this day, six check motions, noise. The smallest rope force goes to the list rope."""
    Q = dict(P); y = np.array(x, float)
    for k in ('muh', 'muc', 'fc3', 'fc4', 'fv3', 'fv4'):
        Q[k] *= float(np.exp(r.normal(0, c['friction'])))
    y[4] += r.normal(0, c['reading']); y[5] += r.normal(0, c['reading']); y[6] += abs(r.normal(0, c['stuck'])); Q = changed(Q, y); runs = []
    for z in motions or [check_motion(r) for _ in range(MOTIONS_A_DAY)]:
        o = forces(z, Q); n = len(z['t'])
        if rope is not None:
            rope.append(o['T'].min())
        o['Fh'] = o['Fh']*(1 + y[4]*UNIT[4]) + r.normal(0, c['force_noise'], n); o['Fm'] = o['Fm']*(1 + y[5]*UNIT[5]) + r.normal(0, c['force_noise'], n)
        runs.append(o)
    slow = lambda n: np.concatenate([np.convolve(r.normal(size=n + 9), np.ones(10)/np.sqrt(10), 'valid') for _ in range(2)])*c['slow_error']
    return read_terms(runs, E, extra=slow)


def digging(r, P, tries=None):
    """One digging motion with a load that resists, peak 200 to 600 kN. Returns the signals, the load and the samples in which it digs.
    A motion and load in which the rope goes slack or a drive passes its stall force is drawn again; the list tries counts them."""
    while True:
        if tries is not None:
            tries.append(1)
        z = check_motion(r); peak = r.uniform(200e3, 600e3)
        Fx, Fy = digging_load(z['q'], z['qd'], z['d'], z['dd'], peak, np.abs(z['qd']).max())
        o = forces(z, P, Fx, Fy, z['d'] + 1.5 + TIP[0], TIP[1])
        if o['T'].min() > 0 and o['Fh'].max() < 1.54e6 and np.abs(o['Fm']).max() < 745e3:       # rope pulls; WK-20 stall forces
            return o, peak, np.hypot(Fx, Fy) > 0.1*peak


def load_error(o, on, E, dx):
    """RMS force at the tooth tip that an unnoticed term dx leaves in the load reading while digging [kN]."""
    s = o['d'] + 1.5; y = columns(o, E) @ dx; m = len(s); e = g.joint_to_load(y[:m]*s, y[m:], s + TIP[0], TIP[1], o['q'])
    return length(e[0][on], e[1][on])


def job(a):
    seed, n, name, healthy_only = a; c = {**MAIN, **CASES[name]}; r = np.random.default_rng(seed); H, R, W = [], [], []
    for _ in range(n):
        rope, tries = [], []; P = shovel(r); E = model_of(r, P, c['model']); same = [check_motion(r) for _ in range(MOTIONS_A_DAY)] if c['same_motion'] else None
        x0 = one_day(r, P, E, np.zeros(7), c, same, rope); H.append(one_day(r, P, E, np.zeros(7), c, same, rope) - x0)
        if healthy_only:
            continue
        o, peak, on = digging(r, P, tries)
        for kind, sizes in SIZES.items():
            i = CHANGES[kind][0]
            for q in sizes:
                x = np.zeros(7); x[i] = q; dx = one_day(r, P, E, x, c, same, rope) - x0
                R.append((i, q, *dx, load_error(o, on, E, x), load_error(o, on, E, x - dx), peak/1e3))
        W.append([P[k] for k in DRAWN] + [min(rope)/1e3, len(tries)])
    return np.array(H), np.array(R), np.array(W)


def interval(k, n):
    """95 % interval of a share (Wilson)."""
    p, z = k/n, 1.96; m = (p + z*z/2/n)/(1 + z*z/n); h = z*np.sqrt(p*(1 - p)/n + z*z/4/n/n)/(1 + z*z/n); return m - h, m + h


def judge(H, R, C, limit):
    """For every change: share named rightly by size, smallest size with a lower end of at least 90 %, what that size costs in load reading."""
    false = int(np.sum(score(H, C).max(1) > limit)); S = score(R[:, 2:9], C); name = np.where(S.max(1) > limit, S.argmax(1), -1)
    out = {'false alarms': (false, len(H), *interval(false, len(H)))}
    for kind, sizes in SIZES.items():
        i = CHANGES[kind][0]; rows = []
        for q in sizes:
            k = (R[:, 0] == i) & (R[:, 1] == q); right = int(np.sum(name[k] == i)); lo, hi = interval(right, k.sum())
            rows.append(dict(size=q, share=right/int(k.sum()), low=lo, high=hi, other_name=float(np.mean((name[k] != i) & (name[k] >= 0))), read=float(np.median(R[k, 2 + i])),
                             error=float(np.median(100*R[k, 9]/R[k, 11])), error_kN=float(np.median(R[k, 9])), after=float(np.median(100*R[k, 10]/R[k, 11])), after_kN=float(np.median(R[k, 10]))))
        found = [w for j, w in enumerate(rows) if all(v['low'] >= 0.90 for v in rows[j:])]
        out[kind] = dict(rows=rows, smallest=found[0]['size'] if found else None, cost=found[0]['error'] if found else None)
    return out


def usable(H, R, W):
    """Shovels that could not be computed or whose rope goes slack in a check motion (numbers from 1)."""
    ok = np.isfinite(H).all(1) & np.isfinite(R).reshape(len(H), -1).all(1) & (W[:, len(DRAWN)] > 0)
    return [int(i) + 1 for i in np.flatnonzero(~ok)]


def show(name, J):
    f = J['false alarms']; print(f"\n{name}: false alarms {f[0]} of {f[1]} ({100*f[2]:.0f} to {100*f[3]:.0f} %)")
    for kind in SIZES:
        a, unit = IN_WORDS[kind]; w = J[kind]
        print(f"  {kind:16s} smallest found {'none' if w['smallest'] is None else f'''{w['smallest']*a:g} {unit}, costs {w['cost']:.1f} % of the digging load'''}")
        if name == 'main case':
            for v in w['rows']:
                print(f"      {v['size']*a:5g} {unit:7s} right {100*v['share']:3.0f} % ({100*v['low']:.0f} to {100*v['high']:.0f}), other name {100*v['other_name']:2.0f} %, read {v['read']*a:6.2f} | load error {v['error_kN']:5.1f} -> {v['after_kN']:5.1f} kN, {v['error']:4.1f} -> {v['after']:4.1f} % of the peak")


if __name__ == '__main__':
    what, start = sys.argv[1], int(sys.argv[2]); N = int(sys.argv[3]) if len(sys.argv) > 3 else 400; t0 = time.time()
    with Pool(4) as p:
        if what == 'limits':
            keep = {}
            for j, name in enumerate(CASES):
                H = np.vstack([a[0] for a in p.map(job, [([start, j, k], 250, name, True) for k in range(4)])]); C = np.cov(H.T)
                keep[name] = dict(spread=C.tolist(), limit=float(np.quantile(score(H, C).max(1), 0.95)), shovels=len(H), start=start)
                print(f"{name:28s} limit {keep[name]['limit']:.2f}, healthy days differ by", np.round(np.sqrt(np.diag(C)), 2))
            json.dump(keep, open('alarm_limits.json', 'w'), indent=1)
        else:
            limits = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'alarm_limits.json'))); keep, every = {}, []
            for j, name in enumerate(CASES):
                out = p.map(job, [([start, j, k], N//4, name, False) for k in range(4)]); H, R, W = (np.vstack([a[i] for a in out]) for i in (0, 1, 2))
                np.savez_compressed(f"shovels_start{start}_{j + 1}.npz", healthy=H, changed=R, shovels=W, shovel_columns=[*DRAWN, 'smallest rope force in the check motions [kN]', 'digging motions drawn'])
                keep[name] = judge(H, R, np.array(limits[name]['spread']), limits[name]['limit']); show(name, keep[name]); every.append(W)
                bad = usable(H, R, W); keep[name]['not usable'] = bad; print(f"  not usable {len(bad)} of {len(W)}: {bad or 'none'}; smallest rope force {W[:, -2].min():.0f} kN; {int(W[:, -1].sum()) - len(W)} digging motions drawn again")
            a = np.vstack(every)[:, :len(DRAWN)]; print(f"\n{len(a)} shovels, {len(np.unique(a, axis=0))} different ones")
            json.dump(keep, open(f'shares_start{start}.json', 'w'), indent=1)
    print(f'{time.time() - t0:.0f} s')
