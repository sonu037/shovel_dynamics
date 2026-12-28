# Many random shovels that are driven by their motors: the error of the digging force for every way to read it.
#   python many_shovels.py <start number> <shovels> <output .npz> "<ground>"               the test: "smooth ground" and "hard spots"
#   python many_shovels.py <start number> <shovels> <output .npz> "<ground>" october       looked at only: motors whose field curve would fit the October recordings
#   python many_shovels.py <start number> <shovels> <output .npz> "stuck for 10 seconds"   looked at only
# Saved: 'errors' [shovel, way, motor part alone / quiet / rough signals, (% of the largest force, kN)], the heat that was worked out / the true one, and how hard
# the motors worked. Four processes. The same start number gives the same shovels on every ground. DESIGN CALCULATION.
import sys, time
import shovels_and_readings as R
import numpy as np
from multiprocessing import Pool
SIZES = [*R.D.rs.DRAWN, 'EA', 'yield_speed']


def job(a):
    start, i, ground, share = a
    try:
        s = R.shovel(start, i, ground, share); e, heat = R.errors(s)
        return i, e, heat, R.work(s), np.array([s['P'][k] for k in SIZES] + [s['hot'][k] for k in R.DRIVES] + [s['limit'][k] for k in R.DRIVES] + [s['tries']]), ''
    except Exception as x:                                             # counted and reported, never hidden: it counts as not passed
        return i, None, None, None, None, f'shovel {i}: {x!r}'


def show(errors, work, heat):
    for w, x in zip(R.ROWS, errors.transpose(1, 0, 2, 3)):
        print(f'   {w:40s}' + ' | '.join(f'{c}: {int((x[:, j, 0] <= 10).sum()):4d} pass, middle {np.median(x[:, j, 0]):5.2f} % = {np.median(x[:, j, 1]):5.1f} kN, 90 % {np.quantile(x[:, j, 0], .9):5.2f}' for j, c in enumerate(['motor', *R.NOISE])))
    q = np.quantile(work, [.1, .5, .9], axis=0); print('   10, 50, 90 %: ' + '; '.join(f'{n} {np.round(q[:, j], 2).tolist()}' for j, n in enumerate(R.WORK)))
    print('   heat worked out / true, 10, 50, 90 %:', np.quantile(heat, [.1, .5, .9], axis=0).round(3).tolist())


if __name__ == '__main__':
    start, N, out, ground = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3], sys.argv[4]; share = R.OCTOBER if sys.argv[5:] == ['october'] else 1.; t0 = time.time()
    with Pool(4) as p:
        A = p.map(job, [(start, i, ground, share) for i in range(N)], chunksize=2)
    bad = [a[5] for a in A if a[1] is None]; A = [a for a in A if a[1] is not None]; e, heat, work, sizes = (np.stack([a[k] for a in A]) for k in (1, 2, 3, 4))
    np.savez_compressed(out, number=[a[0] for a in A], errors=e, heat=heat, work=work, shovels=sizes, ways=R.ROWS, cases=['motor part alone', *R.NOISE], work_names=R.WORK,
                        size_names=[*SIZES, 'heat, hoist', 'heat, crowd', 'limit, hoist', 'limit, crowd', 'motions drawn'], start=start, ground=ground, field_curve=share, drawn=N, failed=np.array(bad, str))
    print(f'start {start}, {ground}, field curve {share:g}: {len(A)} shovels, {len(np.unique(sizes, axis=0))} different ones, failed {len(bad)} {bad[:3]}, drawn again {int((sizes[:, -1] > 1).sum())} (up to {int(sizes[:, -1].max())} motions), {time.time() - t0:.0f} s'); show(e, work, heat)
