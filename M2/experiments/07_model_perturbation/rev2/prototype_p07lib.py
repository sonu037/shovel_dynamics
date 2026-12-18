"""Functions for the MS02P07 rev2 Python prototype (see SPEC.md in this folder).

STATUS: written on the laptop on 18 December 2026 from SPEC.md and NOT RUN there
(no Python installed). It is not the cloud-session prototype that produced the
numbers in the Predictions section; that script is not in this repository.

Needs numpy and h5py (the inputs are MATLAB v7.3 files). Analysis only.
"""
import os
import re

import h5py
import numpy as np

SRC = os.path.join("M2", "experiments", "04_frequency_sweep", "rev2")
CAL = {"W": "MS02P04_rev2_ED_W_w0p314.mat", "N": "MS02P04_rev2_ED_N_w0p314.mat"}
VAL = ["MS02P04_rev2_FXY_XY_%s_w%s.mat" % (s, w)
       for s in ("N", "W") for w in ("0p314", "0p500", "0p700", "1p000", "1p360")]
SIG = ("q3", "q3d", "q3dd", "d4", "d4d", "d4dd", "tau3_meas", "f4_meas",
       "Fx", "Fy", "Qq3_pred", "Qd4_pred")


def params(path=os.path.join("M1", "scripts", "shovel_params.m")):
    """Read the numeric assignments 'P.name = value' from shovel_params.m."""
    out = {}
    with open(path, encoding="utf-8") as fh:
        for line in fh:
            m = re.match(r"\s*\w+\.(\w+)\s*=\s*([-+0-9.eE]+)\s*;", line)
            if m and m.group(1) not in out:
                out[m.group(1)] = float(m.group(2))
    c = out["x_ref"] - out["L_COG"] if "L_COG" in out else out["c"]
    return dict(Md=out["m"], Izz=out["Izz"], c=c, fv3=out["fv3"], fv4=out["fv4"],
                g=out["g"], xref=out["x_ref"])


def load(name):
    """Trimmed signals of one MS02P04 rev2 case as 1-D arrays."""
    with h5py.File(os.path.join(SRC, name), "r") as f:
        keep = np.array(f["R"]["trimIdx"]).ravel().astype(bool)
        return {k: np.array(f["R"]["sig"][k]).ravel()[keep] for k in SIG}


def columns(x, c, g):
    """Saddle and crowd regressors for theta = [Md, Izz, fv3, fv4], c fixed."""
    r, z = x["d4"] + c, np.zeros_like(x["d4"])
    s = np.column_stack([r**2*x["q3dd"] + 2*r*x["d4d"]*x["q3d"] + g*r*np.cos(x["q3"]),
                         x["q3dd"], x["q3d"], z])
    w = np.column_stack([x["d4dd"] - r*x["q3d"]**2 + g*np.sin(x["q3"]), z, z, x["d4d"]])
    return s, w


def lsq(a, y):
    """Ordinary least squares, columns normalised for conditioning only."""
    n = np.linalg.norm(a, axis=0)
    return np.linalg.lstsq(a/n, y, rcond=None)[0]/n


def identify(data, c, p, choice, ln=1.0):
    """theta = [Md, Izz, fv3, fv4]; parameters not identified stay nominal."""
    cols = [columns(x, c, p["g"]) for x in data]
    s, w = np.vstack([k[0] for k in cols]), np.vstack([k[1] for k in cols])
    y3 = np.concatenate([x["tau3_meas"] + x["Qq3_pred"] for x in data])
    y4 = np.concatenate([x["f4_meas"] + x["Qd4_pred"] for x in data])
    th = np.array([p["Md"], p["Izz"], p["fv3"], p["fv4"]])
    if choice == "S":
        th[:3] = lsq(s[:, :3], y3)
    elif choice == "C":
        th[[0, 3]] = lsq(w[:, [0, 3]], y4)
    else:
        th = lsq(np.vstack([s, ln*w]), np.concatenate([y3, ln*y4]))
    return th


def load_error(x, th, c, p):
    """Recovered minus applied force [kN]: (Fy error, Fx error)."""
    a, b = columns(x, c, p["g"])
    q3, q4 = a @ th - x["tau3_meas"], b @ th - x["f4_meas"]
    s, cq, sq = x["d4"] + p["xref"], np.cos(x["q3"]), np.sin(x["q3"])
    return ((q3/s*cq + q4*sq - x["Fy"])/1e3, (-q3/s*sq + q4*cq - x["Fx"])/1e3)


def pooled(val, th, c, p):
    """Bias and RMS over all validation files: (Fy bias, rms, Fx bias, rms)."""
    e = [load_error(x, th, c, p) for x in val]
    ey, ex = (np.concatenate([k[i] for k in e]) for i in (0, 1))
    return ey.mean(), np.sqrt((ey**2).mean()), ex.mean(), np.sqrt((ex**2).mean())


def control(data, p, ln=1.0):
    """Identify c too: theta_b = [Md, Md c, Izz + Md c^2, fv3, fv4]."""
    g, a, y = p["g"], [], []
    for x in data:
        d, z = x["d4"], np.zeros_like(x["d4"])
        a.append(np.column_stack([
            d**2*x["q3dd"] + 2*d*x["d4d"]*x["q3d"] + g*d*np.cos(x["q3"]),
            2*d*x["q3dd"] + 2*x["d4d"]*x["q3d"] + g*np.cos(x["q3"]), x["q3dd"], x["q3d"], z]))
        a.append(ln*np.column_stack([
            x["d4dd"] - d*x["q3d"]**2 + g*np.sin(x["q3"]), -x["q3d"]**2, z, z, x["d4d"]]))
        y += [x["tau3_meas"] + x["Qq3_pred"], ln*(x["f4_meas"] + x["Qd4_pred"])]
    b = lsq(np.vstack(a), np.concatenate(y))
    c = b[1]/b[0]
    return dict(Md=b[0], c=c, Izz=b[2] - b[0]*c**2, fv3=b[3], fv4=b[4])
