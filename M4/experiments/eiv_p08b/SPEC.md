# MS04-EIV: how sensor noise biases the calibration, and how much of it reaches the load estimate

**LOCKED SPECIFICATION** (22 Dec 2026). Approved by Suhail, 22 Dec 2026, 09:28 UTC (section 11). Nothing had been run when it was locked.
**Experiment ID:** `MS04-EIV`. **Run kind:** R2 (new). **Evidence class:** VER-IND. **For:** paper B (calibration part of the error budget); may also serve paper A.
**Replaces:** MS04P03 (not quotable); see `M4/audit/MS04_audit_2026-12-22/AUDIT.md`, findings M4A-4, M4A-12 to M4A-14, and sections 7 and 8.
**Folder:** `M4/experiments/eiv_p08b/`. Written by Claude (cloud session).

---

## 1. Question

The seven parameters are found by a linear fit of the measured torques to the measured motion. The measured speeds stand on the
right-hand side of that fit, so their noise does not average out: it pulls the result to one side (errors-in-variables bias). At 30 Hz with realistic noise:

1. How large is this bias, and how large is the scatter of **one** calibration, for each of the seven parameters?
2. Which method removes the bias when the exact motion is **not** known?
3. How many kN of load error does the calibration error cause? This was never asked in MS04P03, and it is what paper B needs.

MS04P03 called its instrument "non-oracle", but it was the exact true motion, which no field campaign has. It reported three of seven parameters, one noise
level, and only the average bias.

## 2. Data

`MS02P08B_simscape_20261118_130959.mat` (MD5 `5eaa1131…`): the torque-driven Simscape plant, motions E0 (q3 45 ± 15°, d4 8.75 ± 2 m, 0.05 Hz) and E1
(−12 ± 9°, 7.325 ± 0.275 m, 0.08 Hz), 30 Hz part, t = 5 to 65 s. **No new simulation of the plant is needed.** The 100 kN bail load is known and is added back, as in
the calibration Test2 rev2. That is the same equation as for an empty dipper making the same motion.

A calibration uses E0 and E1 together (2 × 60 s; the main result), or one of them alone.

## 3. Methods

Fit: `tau = Y θ`, θ = [Md, Md c, Md c² + Izz, fv3, fc3, fv4, fc4], both channels together. After a first fit each channel is divided by its residual rms and fitted once more
(N m and N cannot be pooled as they are). From θ follow Md, c and Izz.

| Arm | Speeds and accelerations in Y | Instrument Z | Meaning |
|---|---|---|---|
| LS | measured speed; its 4th-order difference | none | Test2's calibration, applied to noisy data |
| LSF | as LS after a zero-phase low-pass, 1.5 Hz | none | usual practice |
| LSP | differences of the low-passed encoder **positions** | none | uses the cleaner sensor |
| IV | as LSF | simulated motion, wrong parameters (the P08B set: Md +5 %, Izz +10 %, c +0.05 m) | field case, controller and reference known |
| IVX | as LSF | simulated motion, Md −20 %, Izz +50 %, c +0.20 m, friction doubled, **and a five times slower controller** | field case, badly known machine |
| IVO | as LSF | simulated motion, true parameters | cannot exist in the field; best case, what MS04P03 used |

With an instrument the fit solves `Zᵀ tau = Zᵀ Y θ`. Z is computed without any measured signal, so it is not correlated with the noise. The idea of taking Z from a simulation of the
machine is from Janot, Vandanjon and Gautier (IEEE Trans. Control Systems Technology, 2014); they repeat the simulation with the new parameters until it settles. Here it is done **once**:
repeating it moves IV and IVX towards IVO, so the three arms enclose the repeated method.

**Why IVX is needed.** The controller of P08B holds the reference so tightly that a simulation with the P08B wrong set follows the true motion to 0.004 mrad and 0.05 mm. IV is then
almost the oracle again. IVX is really different: its accelerations differ from the true ones by 39 to 80 % of their size.

**Filter.** The low-pass is a 4th-order Butterworth, run forward and backward, 1.5 Hz (the value of MS04P03, 18 times the fastest motion frequency). For all arms except LS the same filter is applied to every
column of Y, of Z and to tau, so the filter itself causes little error (without noise: 0.6 % in Izz, at most 0.01 % in Md and c for LSF). Cut-offs of 0.75, 3 and 6 Hz are also reported for LSF, LSP and IV at level C2. No best value is picked.

## 4. Noise

White, normal, independent. The same records serve every arm. 1,000 records per level.

| Level | Speeds (rad/s; m/s) | Saddle torque | Crowd force |
|---|---|---|---|
| V2: speed noise only | 3e-3 | 0 | 0 |
| T2: torque noise only | 0 | 30 kN m | 3 kN |
| C1, C2, C3 | 1e-3, 3e-3, 1e-2 | 10, 30, 100 kN m | 1, 3, 10 kN |

Speed and torque levels are those of MS04-NOISE. Positions come from 12-bit encoders on the motors (MS04-IND1, N4). **All levels and the encoder data are assumptions
without a source from a real machine**; they must be named as such wherever a number is quoted.

## 5. What is reported

| Quantity | Definition |
|---|---|
| Bias | mean error of the 1,000 calibrations in % of the true value, with its standard error; also the median |
| Scatter | standard deviation of **one** calibration, and the share of calibrations within 5 % of the truth |
| Load error | rms over t ≥ 5 s of the Fy error that the parameter error alone causes on the noise-free P08B motions, kN; median and 97.5 % of the records. A fit to E0 alone is also judged on E1, and the reverse |

**Gates (nothing is computed if one fails).** G1: input MD5s and time grid. G2: LS without noise gives the saved Test2 rev2 parameters for E0, E1 and both, 1e-6 relative.
G3: the simulation used for the instruments, with true parameters, gives the Simscape motion within 1e-6 rad, m, rad/s and m/s.

## 6. Predictions

From a **stand-in**: the closed-loop analytic plant of MS02-HLOAD, with other noise draws. Full table: `design/MS04_EIV.log` and `.json`. The script evaluates P1 to P8 itself.

| | Prediction (E0 and E1 together unless stated) |
|---|---|
| P1 | All 798 medians lie within 0.25 of the scatter of one calibration of the stand-in table |
| P2 | LS is useless at every level: Izz wrong by more than −500 % (−584 / −914 / −967 % at C1 / C2 / C3), load error above 4 kN |
| P3 | The bias comes from the speed noise: LSF Izz about −27 % at V2, below 2 % at T2 |
| P4 | The filter alone is not enough: LSF Izz −4 / −28 / −234 % at C1 / C2 / C3 |
| P5 | LSP, IV, IVX and IVO have no important bias: Md, c and Izz within 4 % on average at C1 to C3 |
| P6 | What remains in the load is small: in 97.5 % of the calibrations at most 1.0 kN for LSP and IV and 1.8 kN for IVX, against 21 to 22 kN for the uncalibrated P08B wrong set |
| P7 | Saddle friction cannot be identified by any arm: the scatter of one calibration is above 100 % of fv3 and of fc3 at every level |
| P8 | IV equals IVO in every record (Izz within 1 %) |

Also expected, without a bound: scatter of Izz from one calibration about 2.6 / 7.7 / 26 % (IV), so at C2 only about half of the calibrations are within 5 %.

**How strong these tests are.** The stand-in has the same equations as the Simscape plant, and the noise is added by the script. So the numbers are nearly known in advance; P1 checks the work,
not nature. What the run adds is a locked, traceable result on independently integrated data. The statements hold for these motions, not for all.

## 7. What each outcome allows

| Outcome | Paper B may say |
|---|---|
| P2, P3, P4 hold | A regression on differentiated noisy speeds gives a wrong inertia with a small scatter: repeatability does not show the bias |
| P5, P8 hold | The bias is removed by a simulated instrument, also one from a badly known machine, or simply by using the encoder positions. The instrument is not the only cure |
| P6 holds | After a proper calibration, sensor noise leaves below 1 kN (IV, LSP) in the load. The error budget is then set by other errors, not by calibration noise |
| P7 holds | Friction values from such a calibration must not be reported as identified |
| One is refuted | The measured value is reported and the sentence is dropped or reversed. No setting is changed after the result is seen |

**Limits.** Simulation; Machine A; the model structure is exactly right (no rope, gear or structural flexibility: gap G1); known load; white noise; no torque scale error, no encoder offset; slow motions,
which excite Izz weakly.

## 8. How it runs

1. **Lock commit** (this file's status line and section 11 only).
2. **Cloud, Python, one command:** `python -I run_MS04_EIV.py --data simscape --out results`. About ten seconds. It refuses a tree with uncommitted changes, an unlocked spec, another seed or
   number of records, and an existing result. MATLAB, the laptop and Param Shakti are not needed for the run.
3. **Records:** RESULTS.md with every prediction marked holds or refuted, registry, claims row, figure, research log; then push from the laptop.

Versions: Python 3.13.18, numpy 2.5.5, scipy 1.18.1, h5py 3.16.0; seed 20261222.

**Tests done** (`code_tests/test_eiv_output.txt`, all pass): the regressor against the joint equations of MS02-HLOAD; the filter has no delay; noise levels; every arm against plain matrix algebra; a made-up
problem with a known answer (bias 1/2 without an instrument, none with it); load error against a direct computation; three planted errors caught by the gates; one planted change per prediction refutes
exactly that prediction. The script has not read a Simscape signal; only the saved Test2 parameters were read, to set gate G2.

## 9. If something fails or stops

A failed gate or a script error is a result: it is reported, and any correction goes to Suhail as a written amendment before a rerun. A technical stop allows **one** restart of the same commit.
No level, filter, start value or bound changes after a result is seen.

## 10. Files

| File | Role |
|---|---|
| `eiv_lib.py` | model, noise, simulated instrument, the six arms |
| `run_MS04_EIV.py` | gates, study, predictions |
| `design/` | stand-in result with the predictions table |
| `code_tests/` | tests and their output |
| `M2/experiments/08_held_out/hload/hload_predict.py`, `M4/experiments/noise_p08b/standin.py` | used, unchanged |

## 11. Approval

Suhail, typed in the project chat on 22 Dec 2026, 09:28:10 UTC: "both". The question before it was "Do you approve MS04-EIV, MS04-NOISE, or both?", with this spec
attached. It covers the lock commit, the run, the records, and the push of the branch from the laptop. The push waits until he has said whether this work
may appear in the public repository; the run does not need it.
