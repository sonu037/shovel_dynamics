"""Tests of the MS04-NOISE scripts on stand-in data and made-up signals; uses no Simscape data and runs no experiment.

    python -I standin.py DIR ; python -I code_tests/test_noise.py DIR > code_tests/test_noise_output.txt     (needs GNU Octave)
"""
import copy
import json
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import scipy.io as sio

HERE = Path(__file__).resolve().parents[1]; sys.path.insert(0, str(HERE))
import noise_lib as L  # noqa: E402
import run_MS04_NOISE as R  # noqa: E402
import standin as SI  # noqa: E402
from noise_lib import G, ROOT  # noqa: E402

bad = []
def check(name, value, limit, low=False):
    ok = value >= limit if low else value <= limit
    bad.extend([] if ok else [name]); print(f"{'ok  ' if ok else 'FAIL'} {name}: {value:.3g} ({'at least' if low else 'limit'} {limit:g})")

data, lam, t = R.read_standin(sys.argv[1]), L.lam_for(L.WB), G.grid(65)
rng = np.random.default_rng(5)

# 1. arms B and K3 against the project's own observer code, on noisy records, true and wrong parameters
with tempfile.TemporaryDirectory() as tmp:
    X = {}
    for c in R.CASES:
        s = data[c, "impact"]; X[c] = dict(q=s["q"], d=s["d"], qd=s["qd"] + 3e-3 * rng.standard_normal(1951), t3=s["t3"] + 3e4 * rng.standard_normal(1951))
    sio.savemat(f"{tmp}/in.mat", dict(X=X, P=dict(true=dict(L.TRUE, eps3=L.EPS, eps4=L.EPS), wrong=dict(L.WRONG, eps3=L.EPS, eps4=L.EPS))))
    code = (f"addpath('{ROOT}/M3/scripts'); load('{tmp}/in.mat'); O=struct();"
            "for c={'E0','E1'}, for p={'true','wrong'}, x=X.(c{1}); o=m3_observer_30Hz(x.q,x.qd,x.d,0*x.d,x.t3,0*x.t3,P.(p{1}),20,1/30);"
            f"O.(c{{1}}).(p{{1}})=[o.tau_hat_B(1,:);o.tau_hat_KF(1,:)]; end, end; save('-v6','{tmp}/out.mat','O');")
    subprocess.run(["octave-cli", "--norc", "--eval", code], check=True, capture_output=True)
    O = G.struct(f"{tmp}/out.mat", "O"); worst = 0
    for c in R.CASES:
        for p, P in R.PARAMS.items():
            for i, a in enumerate(("B", "K3")):
                worst = max(worst, np.max(np.abs(L.estimate(a, X[c]["q"], X[c]["qd"], X[c]["d"], X[c]["t3"], P) - getattr(getattr(O, c), p)[i])))
check("B and K3 against m3_observer_30Hz.m in Octave, noisy records [N m]", worst, 1e-6)

# 2. KE is the steady state of the general 3-state Kalman filter; the design rule holds; estimates are filters of p and h
s = data["E1", "sine"]; p, h, fc, D = G.momentum_terms(s["q"], s["qd"], s["d"], 0 * s["d"], s["t3"], 0 * s["t3"], L.TRUE, L.EPS)
full = G.kf_gmo(p[0], G.mean_input(h[0] - fc[0]), np.full(1951, 1e4**2), (0.0, 0.0, lam * 1e4), (1e8, 1e10, 1e12))[0]
ke = L.estimate("KE", s["q"], s["qd"], s["d"], s["t3"], L.TRUE, lam=lam)
check("KE against the full Kalman recursion after 5 s [N m]", np.max(np.abs(full - ke)[t >= 5]), 1e-3)
for a in ("B", "BW", "KE"):
    check(f"{a}: |gain at 20 rad/s| - sqrt(1/2)", abs(abs(L.load_response(a, 20.0, **(dict(lam=lam) if a == 'KE' else {}))[0]) - 0.5**0.5), 0.02 if a == "BW" else 1e-3)
for a in ("RAW", "B", "BW", "KE"):
    k = dict(lam=lam) if a == "KE" else {}; fp, fh = L.arm_filters(a, **k); hh = h[0] if a == "B" else h[0] - fc[0]
    y = L.signal.lfilter(*fp, p[0] - p[0][0]) + L.signal.lfilter(*fh, hh - hh[0]) - hh[0] * (np.sum(fh[0]) / np.sum(fh[1]) * -1)
    check(f"{a}: estimate equals its transfer functions after 10 s, relative to peak", np.max(np.abs(y - L.estimate(a, s['q'], s['qd'], s['d'], s['t3'], L.TRUE, **k))[t >= 10]) / 5e5, 1e-4)

# 3. metrics on signals with a known answer
w = 2 * np.pi / 9; g, lag = L.lag_ms(0.9 * np.sin(w * (t - 0.05)), np.sin(w * t), t)
check("lag of a signal delayed by 50 ms is +50 ms: difference [ms]", abs(lag - 50), 0.1); check("its gain is 0.9: difference", abs(g - 0.9), 1e-3)
pul = SI.pulses(t - 0.1) * 1.2
d, o = R.pulse_metrics(pul, None, t)
check("pulse delayed by 100 ms and 20 % too high: overshoot error [points]", max(abs(np.array(o) - 20)), 1e-6)
check("  slow ramps, 50 % level crossed at 100 ms - 1/12 of the ramp: delay error [ms]", max(abs(np.array(d[1::2]) - (100 - 500 / 12))), 1)
check("pulse definition: standin.py, run script, difference [N]", np.max(np.abs(SI.pulses(t) - np.interp(t, *R._trapezoids()))), 0)
check("edge windows: number of samples, 12 windows of 1 s", abs(R.edge_mask(t).sum() - 360), 4)

# 4. noise only enters where it should: Monte Carlo against the closed-form filter gain (torque noise, constant station)
for a in L.ARMS[:4]:
    k = dict(lam=lam) if a == "KE" else {}; z = 1e4 * rng.standard_normal((1951, 200))
    q0, d0 = np.zeros(1951), np.full(1951, 8.75)
    n = L.estimate(a, q0, np.zeros((1951, 200)), d0, z, L.TRUE, **k) - L.estimate(a, q0, np.zeros((1951, 1)), d0, np.zeros((1951, 1)), L.TRUE, **k)
    check(f"{a}: torque-noise gain, Monte Carlo / closed form - 1", abs(G.rms(n[150:], None) / 1e4 / L.noise_gain(L.arm_filters(a, **k)[1]) - 1), 0.02)

# 5. the impact script's own functions, in Octave, on 300 Hz stand-in signals
SI.H.forces = lambda x, _: (1e5 * np.sin(w * x) + SI.pulses(x), 0.0 * x)
S = SI.H.simulate("E1", None, Tend=12.0, trim=0.0, rtol=1e-9, atol=1e-9); T = SI.H.T
c3 = T["fc3"] * np.tanh(S["qd"] / T["eps"])
sig = dict(t=S["t"], q_3=S["q"], q_3_dot=S["qd"], q_3_ddot=S["qdd"], d_4=S["d"], d_4_dot=S["dd"], d_4_ddot=S["ddd"], tau3_cmd=S["u3"], tau3_coul=c3,
           tau_3=S["u3"] - c3, f4_cmd=S["u4"], outF=S["Fy"])
src = (HERE / "run_MS04_NOISE_impact.m").read_text(encoding="utf-8")
with tempfile.TemporaryDirectory() as tmp:
    Path(tmp, "all.m").write_text("1;\n" + src[src.index("function A = local_pulses()"):], encoding="utf-8")
    Path(tmp, "whole.m").write_text(src, encoding="utf-8")
    sio.savemat(f"{tmp}/s.mat", dict(S={k: v[:, None] for k, v in sig.items()}))
    code = (f"__parse_file__('{tmp}/whole.m'); source('{tmp}/all.m'); load('{tmp}/s.mat'); T=struct('Md',54300,'c',-1.32,'Izz',287900,'fv3',{SI.H.FV3_PLANT!r},'fc3',340,"
            "'fv4',1473,'fc4',480,'g',9.80665,'x_ref',1.5,'eps_c',1e-3); A=local_pulses(); [ok,g]=local_gates(S,T,A); B=S; [o1,r1]=local_same(S,B); B.q_3=B.q_3*(1+2e-6);"
            "[o2,r2]=local_same(S,B); S.outF(3100)=S.outF(3100)+1; ok3=local_gates(S,T,A);"
            "printf('%d %g %g %g %d %d %d ', ok, g, o1, o2, ok3); printf('%.10g ', A');")
    out = subprocess.run(["octave-cli", "--norc", "--eval", code], capture_output=True, text=True); assert out.returncode == 0, out.stderr
v = np.array(out.stdout.split(), float); A = v[7:].reshape(-1, 2)
print(f"     impact script: parses; I2 {v[1]:.1e} N, G3 {v[2]:.1e}, G4 {v[3]:.1e}")
check("impact script: gates pass on good signals", v[0], 1, low=True); check("impact script: H1 passes on equal signals", v[4], 1, low=True)
check("impact script: H1 catches a 2e-6 change", v[5], 0); check("impact script: I2 catches a 1 N change", v[6], 0)
check("impact script: pulse table equals the run script's [N]", np.max(np.abs(np.interp(t, *A.T) - np.interp(t, *R._trapezoids()))), 1e-6)
# 6. the predictions code: all hold on the stand-in table itself; one planted change refutes exactly the prediction it concerns
S0 = json.loads(R.STANDIN.read_text())
rec0 = {k: np.array([[v["noise_kN"]["median"]] * 100]) for k, v in S0["noise"].items()}
plant = dict(
    P1=lambda x, r: x["noise"]["E1/impact/wrong/K3/C2"]["noise_kN"].update(median=1.04 * x["noise"]["E1/impact/wrong/K3/C2"]["noise_kN"]["median"]),
    P2=lambda x, r: x["noise"]["E0/sine/true/B/V3"]["noise_kN"].update(median=1.015 * x["noise"]["E0/sine/true/B/V3"]["noise_kN"]["median"]),
    P3=lambda x, r: r["E1/sine/true/KE/C2"][0].__setitem__(slice(6), 0.0),
    P4=lambda x, r: x["clean"]["E0/sine/true/KE"].update(lag_ms=-0.2),
    P5=lambda x, r: x["pulses"]["E1/KE"]["overshoot_pct"].__setitem__(0, x["pulses"]["E1/KE"]["overshoot_pct"][0] + 3.5),
    P6=lambda x, r: x["noise"]["E0/sine/wrong/KE/C1"]["total_kN"].update(median=25.1),
    P7=lambda x, r: x["noise"]["E1/impact/true/K3/C2"]["edge_total_kN"].update(median=0.0))
check("predictions: all seven hold on the table itself", sum(R.predictions(S0, rec0, S0, lambda *_: None).values()), 7, low=True)
for name, change in plant.items():
    x, r = copy.deepcopy(S0), copy.deepcopy(rec0); change(x, r)
    v = R.predictions(x, r, S0, lambda *_: None)
    check(f"predictions: a planted change refutes {name} and nothing else", [k for k in v if not v[k]] != [name], 0)
print("ALL TESTS PASS" if not bad else f"FAILED: {bad}")
raise SystemExit(bool(bad))
