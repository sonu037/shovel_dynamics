# MS04-NOISE: sensor noise and filter choice for the 30 Hz load observer, on independently integrated data

**LOCKED SPECIFICATION** (22 Dec 2026). Approved by Suhail, 22 Dec 2026, 09:28 UTC (section 11). Nothing had been run when it was locked.
**Experiment ID:** `MS04-NOISE`. **Run kind:** R2 (new). **Evidence class:** VER-IND. **For:** paper B; first part of gap G2.
**Replaces:** MS04P02, MS04P05 (not quotable) and MS04P06 (withdrawn); see `M4/audit/MS04_audit_2026-12-22/AUDIT.md`, sections 7 and 8.
**Folder:** `M4/experiments/noise_p08b/`. Written by Claude (cloud session).

---

## 1. Question

At the 30 Hz logging rate, how large is the load error caused by speed noise and torque noise for each of four causal filters? And
what does each filter cost in delay and in error after an impact?

The old experiments could not answer this. Their Kalman filter was set about 30 times too slow, no document said so, and their test data
came from the observer's own equations. So here the filters are set by **one written rule**, chosen before the run and without
the test data, and the data come from the torque-driven Simscape plant of MS02P08B.

## 2. Data

| Load | Source | State |
|---|---|---|
| Sine: 100 kN at the bail, 1/9 Hz | `MS02P08B_simscape_20261118_130959.mat` (MD5 `5eaa1131…`), used by MS03-IND1 and MS04-IND1 | exists |
| Impact: the same sine plus six 50 kN pulses | **new Simscape run** of the same plant, `run_MS04_NOISE_impact.m` | part 1 of this experiment |

Both loads, each for motions E0 (q3 45 ± 15°, d4 8.75 ± 2 m) and E1 (−12 ± 9°, 7.325 ± 0.275 m); 65 s; every 10th sample of the 300 Hz log.
The pulses start at 10, 18, … 50 s, hold for 2 s, and rise and fall in 0.05 s and 0.5 s in turn. Why a new run is needed: when a real
load jumps, the machine moves and the drive torque follows late. Adding a pulse to the torque by formula, as MS04P06 did, leaves that out.

The impact script adds a source block and a sum to the model **in memory**. The model file is never saved, and its MD5 is
checked before and after. With the pulses off it must give back the saved P08B signals (gate H1).

## 3. Estimators

All read the same two signals of the saddle channel: momentum p = D(d4)·q̇3 and torque balance h = τ3 − gravity − viscous friction. They
differ only in the filter that turns p and h into the load torque. Fy = torque / ((d4 + 1.5) cos q3), as in MS03-IND1.

| Arm | Filter | Setting |
|---|---|---|
| RAW | none: momentum balance over one sample (finite-difference inverse dynamics) | reference only |
| B | M3 Branch B, first-order-hold momentum observer | kO = 20 1/s, as in M3 |
| BW | RAW followed by a causal 2nd-order Butterworth low-pass | cut-off 20 rad/s = 3.183 Hz |
| KE | 3-state Kalman filter [p, τ, τ̇], constant gain | process noise from the rule: λ = q/(D·σ_v) = 1810.190 1/s³ |
| K3 | M3's Kalman filter | M3's numbers, unchanged |

**The rule.** B, BW and KE let a load of 20 rad/s through with the same −3 dB. The number 20 rad/s is M3's kO, in use since November. λ is
the value that gives this −3 dB point for the sampled filter; `noise_lib.lam_for` computes it. No arm is told the noise level, the load, or
anything from the test data. K3 is kept because the audited results MS03-IND1 and MS04-IND1 use it. At D of mid-stroke its λ is about 150 1/s³,
twelve times lower than KE's, so it is a slower filter and is **not** part of the equal-bandwidth comparison.

**Trade-off curves.** B, BW and KE are also run at 5, 10 and 40 rad/s with the same rule (impact load, level C2). All points are reported. No
"best" setting is picked from them.

## 4. Noise

White, normal, independent from sample to sample, added to q̇3 and τ3. Levels are absolute, because "10 %" hid the real size in MS04P02.

| Level | 1 | 2 | 3 |
|---|---|---|---|
| V: speed noise, rms | 1 mrad/s | 3 mrad/s (the M3 level) | 10 mrad/s |
| T: torque noise, rms | 10 kN m | 30 kN m (about 1 % of the torque rms, as in MS04-IND1) | 100 kN m |
| C: both | V1 + T1 | V2 + T2 | V3 + T3 |

200 records per level, motion and load; the same records for every arm and parameter set, so arms are compared pair by pair. Positions are
clean: MS04-IND1 already gave 12-bit encoder steps (0.07 to 0.8 kN with the encoder on the motor, unusable on the joint).
Parameters: the true ones, and the P08B wrong set (Md +5 %, Izz +10 %, c +0.05 m).

**Assumed, without a source from a real machine:** the noise levels, the 50 kN pulse size and its ramps. They must be named as assumptions wherever a
number is quoted.

## 5. What is reported

| Quantity | Definition |
|---|---|
| Noise-induced error | rms over t ≥ 5 s of (estimate with noise − estimate without), kN; median and central 95 % of the 200 records |
| Total error | rms of (estimate − true Fy), kN, over t ≥ 5 s; for impacts also over the 12 windows of 1 s after each edge |
| Lag | from the phase at 1/9 Hz over six whole periods, noise-free. **Positive = the estimate is late** (the sign was wrong in MS04P05) |
| Impact response | per pulse: delay of the 50 % crossing, and overshoot above 50 kN, noise-free |

R² is left out on purpose: it changes with the size of the load, and it made a 389 ms delay look like noise.

**Gates (nothing is computed if one fails).** Part 1: G0 plant read-back; I1 load path; H1 (pulses off = saved P08B signals, 1e-6 relative); I2 logged load
as specified, 0.1 N; G3 wiring and G4 load identity, 1e-6; model file unchanged. Part 2: input MD5, part 1's gates, time grid, load as specified; **G2:** arms B and
K3 give the saved MS03-IND1 estimates within 1e-6 N, with true and with wrong parameters.

## 6. Predictions

They come from a **stand-in**: the closed-loop analytic plant of MS02-HLOAD, which reproduced the P08B results to all printed decimals. The full stand-in
result is `design/MS04_NOISE.json` and `.log`; it used other noise draws than the run will. `run_MS04_NOISE.py` evaluates P1 to P7 itself.

| | Prediction |
|---|---|
| P1 | All 360 noise-induced medians lie within 3 % of the stand-in table |
| P2 | Ten times the noise gives ten times the error, within 1 % (every arm is a linear filter of the noise) |
| P3 | At equal bandwidth the noise is lowest for BW, then KE, then B (level C2, sine: 11.7 / 14.3 / 27.2 kN on E0; 5.8 / 7.1 / 13.3 on E1), in at least 95 % of the records |
| P4 | Lags at 1/9 Hz, E0 / E1: KE 0.7 / 0.6, K3 8.5 / 5.4, RAW 16.7, B 49.9, BW 84.7 / 84.8 ms (± 1 ms); gains within 0.005 of the table; none early |
| P5 | Fast pulses, overshoot: KE 36 %, K3 40 %, BW 4 %, B 0 %; every pulse within 3 points and 5 ms of the table |
| P6 | With wrong parameters and level C1, the total error of B, BW, KE and K3 is between 21 and 25 kN: calibration dominates |
| P7 | At level C2, K3 has the lowest noise of all arms but a larger error than BW and KE in the second after an impact |

**How strong these tests are.** The noise-free sine values of B and K3 are already known from MS03-IND1. The stand-in has the same equations as the Simscape
plant, so P1 to P4 are close to certain; they check the work, not nature. The open part is the Simscape response to the pulses (P5, P7).

## 7. What each outcome allows

| Outcome | Paper B may say |
|---|---|
| P3, P4, P5 hold | At equal bandwidth the Kalman filter is not quieter than a simple low-pass; its gain is the smaller delay, and its price is overshoot after impacts |
| P7 holds | The setting of a Kalman filter is a choice between noise and impact error. A slow filter must not be read as a need for adaptive gating |
| P6 holds | At low sensor noise the calibration error is the largest term, for every filter |
| One is refuted | The measured value is reported and the sentence is dropped or reversed. No setting is changed after the result is seen |

**Limits.** Simulation; Machine A; plant and estimators share the same rigid-body equations (an independent rope-driven plant is gap G1); vertical force at the
bail, not payload; saddle channel only; white noise; ideal torque measurement apart from noise; the motion controller of P08B is not a real drive.

## 8. How it runs

1. **Lock commit** (this file's status line and section 11 only), pushed to GitHub from the laptop.
2. **Part 1, MATLAB Online R2026b** (Claude through Claude in Chrome): `run_MS04_NOISE_impact('SmokeTest', true)`, 12 s of E0; then the full call, four simulations of
   65 s. MS02-HLOAD needed about 8 minutes for more runs than this. The `.mat` and console logs go to `impact_data/`, are checked by MD5 on the laptop, committed and pushed.
3. **Part 2, cloud, Python:** `python -I run_MS04_NOISE.py --data simscape --out results`, from the clean commit of step 2. Under a minute. It refuses a dirty tree and an unlocked spec.
4. **Records:** RESULTS.md with every prediction marked holds or refuted, registry, claims row, figures, research log.

Part 2 is in Python and not in MATLAB so that every step could be tested before the lock, and because it needs no toolbox. Its arms B and K3 agree with the project's
`m3_observer_30Hz.m`, run in GNU Octave on noisy records, to 1.6e-9 N m. Versions: Python 3.13.18, numpy 2.5.5, scipy 1.18.1, h5py 3.16.0; seed 20261222.

**Tests done** (`code_tests/test_noise_output.txt`, all pass): that agreement; KE against the full Kalman recursion; the −3 dB rule; the sign of the lag;
the pulse measures on known signals; noise gains against closed form; the impact script's own functions on stand-in signals, with two planted errors
caught; the predictions code, where a planted change refutes exactly the prediction it concerns. Not testable here: Simulink. The smoke test is the impact
script's first run.

## 9. If something fails or stops

A failed gate or a script error is a result: it is reported, and any correction goes to Suhail as a written amendment before a rerun. A technical stop (lost session, memory)
allows **one** restart of the same commit. No level, bandwidth, window or bound changes after a result is seen.

## 10. Files

| File | Role |
|---|---|
| `run_MS04_NOISE_impact.m` | part 1, impact data |
| `noise_lib.py`, `run_MS04_NOISE.py` | estimators and rule; part 2 with gates and predictions |
| `standin.py`, `design/` | stand-in plant and the predictions made with it |
| `code_tests/` | tests and their output |
| `M3/audit/MS03_audit_2026-12-22/gmo_check.py`, `M2/experiments/08_held_out/hload/hload_predict.py` | used, unchanged |

## 11. Approval

Suhail, typed in the project chat on 22 Dec 2026, 09:28:10 UTC: "both". The question before it was "Do you approve MS04-EIV, MS04-NOISE, or both?", with this spec
attached. It covers the lock commit, its push from the laptop, the smoke test, both parts of the run, the transfer and push of the outputs, and the records.
The push waits until he has said whether this work may appear in the public repository; part 1 waits for the push.
