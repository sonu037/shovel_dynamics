"""Export the fields the (a) block uses (q3.*, d4.*, sig.*, t, opt.*) of v7.3 recover_load files to v7 files Octave can load."""
import sys
from pathlib import Path
import numpy as np, scipy.io as sio
sys.path.insert(0, str(Path(__file__).resolve().parents[5] / 'registry' / 'tools'))
import matflat
def nest(flat):
    out = {}
    for k, v in flat.items():
        if '(' in k or not k.startswith('R.'):
            continue
        parts = k.split('.')[1:]
        if parts[0] not in ('q3', 'd4', 'sig', 't', 'opt'):
            continue
        d = out
        for p in parts[:-1]:
            d = d.setdefault(p, {})
        d[parts[-1]] = v if isinstance(v, str) else np.asarray(v, dtype=float)
    return out
for src, dst in zip(sys.argv[1::2], sys.argv[2::2]):
    sio.savemat(dst, {'R': nest(matflat.load(src))}, format='5', oned_as='column')
    print('wrote', dst)
