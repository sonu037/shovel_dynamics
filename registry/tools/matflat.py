"""Read any MATLAB .mat file (v5/v7 or v7.3/HDF5) into a flat {field path: value} map.

Paths use MATLAB field names joined by '.', and 1-based element numbers in round
brackets for struct and cell arrays, e.g. 'S.ORIG.maxErr_q3' or 'R.cases(2).Fy_bias'.
Numeric values are numpy arrays in MATLAB shape; elements of a numeric array are
addressed in checks with a 1-based linear index in MATLAB (column-major) order.

Read-only: nothing is written. Used by check_registry.py and find_value.py.
"""
import numpy as np


def _v5(path):
    import scipy.io as sio
    d = sio.loadmat(path, squeeze_me=False, struct_as_record=False, mat_dtype=False)
    out = {}

    def walk(v, p):
        if hasattr(v, "_fieldnames"):
            for k in v._fieldnames:
                walk(getattr(v, k), f"{p}.{k}")
        elif isinstance(v, np.ndarray) and v.dtype == object:
            flat = v.flatten(order="F")
            if flat.size == 1:
                walk(flat[0], p)
            else:
                for i, x in enumerate(flat, 1):
                    walk(x, f"{p}({i})")
        elif isinstance(v, np.ndarray) and v.dtype.kind in "US":
            out[p] = "".join(np.atleast_1d(v).astype(str).tolist())
        else:
            out[p] = np.asarray(v)

    for k, v in d.items():
        if not k.startswith("__"):
            walk(v, k)
    return out


def _v73(path):
    import h5py
    out = {}
    with h5py.File(path, "r") as h:
        def walk(obj, p):
            cls = obj.attrs.get("MATLAB_class", b"")
            cls = cls.decode() if isinstance(cls, bytes) else str(cls)
            if isinstance(obj, h5py.Group):
                for k in obj.keys():
                    if k.startswith("#"):
                        continue
                    walk(obj[k], f"{p}.{k}" if p else k)
                return
            if obj.attrs.get("MATLAB_empty", 0):
                out[p] = np.array([])
                return
            if obj.dtype == h5py.ref_dtype or obj.dtype.kind == "O":
                refs = np.array(obj).T.flatten(order="F")
                if len(refs) == 1:
                    walk(h[refs[0]], p)
                else:
                    for i, r in enumerate(refs, 1):
                        walk(h[r], f"{p}({i})")
                return
            arr = np.array(obj).T
            if cls == "char":
                out[p] = "".join(chr(c) for c in arr.flatten(order="F") if c)
            elif cls == "logical":
                out[p] = arr.astype(bool)
            else:
                out[p] = arr
        for k in h.keys():
            if not k.startswith("#"):
                walk(h[k], k)
    return out


def load(path):
    with open(path, "rb") as f:
        head = f.read(20)
    if head.startswith(b"MATLAB 7.3"):
        return _v73(path)
    return _v5(path)


def value_at(flat, field):
    """Return a scalar/str/array for 'path' or 'path[k]' (k = 1-based linear MATLAB index)."""
    idx = None
    if field.endswith("]") and "[" in field:
        field, k = field[:-1].rsplit("[", 1)
        idx = int(k)
    if field not in flat:
        raise KeyError(field)
    v = flat[field]
    if idx is None:
        return v
    return np.asarray(v).flatten(order="F")[idx - 1]
