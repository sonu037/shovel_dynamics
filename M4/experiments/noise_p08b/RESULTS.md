# MS04-NOISE: results

**Experiment:** MS04-NOISE, sensor noise and filter choice for the 30 Hz load observer. Run kind R2 (new experiment), evidence class VER-IND, paper B. Spec `SPEC.md` (draft `6915ff7`,
locked `66cd59e`).

- **Part 1**, impact-load data: 22 Dec 2026, 11:11:34 to 11:12:02 UTC, MATLAB Online R2026b Update 2, clean clone at `8a5c405`; smoke test 11:10:21 UTC, PASS. Committed unchanged in `d1ab829` (`impact_data/`).
- **Part 2**, the study: 22 Dec 2026, 11:15:48 UTC, from the clean commit `d1ab829`, `python -I run_MS04_NOISE.py --data simscape --out results` (cloud, Python 3.13.18, numpy 2.5.5, scipy 1.18.1,
  h5py 3.16.0; 200 noise records per case, seed 20261222). Committed unchanged in `64d96a0` (`results/`).
- One run of each part, no restart. "Log" below is `results/MS04_NOISE.log`.

All numbers are simulation numbers. The noise levels, the 50 kN pulses and their ramps are **assumptions without a source from a real machine**.

**Status: Audited, 22 December 2026** (`M4/audit/MS04_new_experiments_audit_2026-12-22/AUDIT.md`, accepted by Suhail, card, 11:36 UTC). Only the statements in section 6 of that report may be quoted.
Corrections of that audit are marked *[Correction 2026-12-22, M4B-…]* below. No number was changed and nothing was run again. Values marked *diagnostic* were computed in the audit and may not be quoted.

## 1. Answers

![MS04-NOISE: pulse response, trade-off and total error of four load estimators](MS04_NOISE_figure.png)

**Q1. At the same bandwidth (20 rad/s), which filter is quietest, and what does it cost?** Noise-induced load error at level C2 (3 mrad/s and 30 kN m), sine load, true parameters: median of 200 records
(central 95 %), kN rms. Lag at 1/9 Hz; overshoot and delay for the fast 50 kN pulses, mean of three, noise-free.

| Arm | Noise, E0 | Noise, E1 | Lag E0 / E1, ms | Overshoot E0 / E1 | Pulse delay E0 / E1, ms |
|---|---|---|---|---|---|
| RAW, no filter | 68.65 | 33.41 | 16.7 / 16.7 | 0 / 0 % | 16.4 / 16.3 |
| B, momentum observer | 27.26 (26.22 to 28.29) | 13.29 (12.84 to 13.73) | 49.9 / 49.9 | 0 / 0 % | 36.9 / 36.8 |
| BW, 2nd-order Butterworth low-pass | **11.67** (10.95 to 12.56) | **5.83** (5.56 to 6.09) | 84.7 / 84.8 | 4 / 4 % | 88.4 / 88.5 |
| KE, Kalman filter at the same bandwidth | 14.31 (13.42 to 15.23) | 7.14 (6.82 to 7.42) | **0.7 / 0.6** | 36 / 36 % | 61.9 / 61.9 |
| K3, Kalman filter with M3's numbers (slower, not at equal bandwidth) | 4.30 (3.98 to 4.66) | 2.94 (2.74 to 3.18) | 8.5 / 5.4 | 40 / 40 % | 170.3 / 137.0 |

- **At equal bandwidth the Kalman filter is not the quietest.** The simple low-pass is, in 100 % of the records. The Kalman filter follows a slow load almost without delay, and overshoots a sudden one by a third.
- The small "lag" of KE holds for the slow sine only. For a sudden pulse its 50 % point comes 62 ms late.
- The speed sensor dominates: on E0, 3 mrad/s alone (V2) gives 27.15 kN with B, and 30 kN m alone (T2) gives 2.14 kN.
  *[Correction 2026-12-22, M4B-2: this holds at the assumed speed noise, which has no source. The 12-bit motor encoder assumed in MS04-EIV would give 0.078 mrad/s, 13 to 130 times less than C1 to C3;
  the torque noise would then be the larger part (diagnostic).]*
- *[Correction 2026-12-22, M4B-13: "equal bandwidth" means the same −3 dB point (20 rad/s), not the same response. KE amplifies loads near 10 rad/s by up to 1.58 times (diagnostic); B and BW never amplify.
  "The Kalman filter" is the one tested here: three states, constant slope of the load, fixed gain (M4B-14).]*

**Q2. Does the filter setting matter more than the filter type?** Yes, at these levels. Trade-off on the impact load, level C2, motion E0: error from noise / error without noise, kN rms.

| Bandwidth | B | BW | KE |
|---|---|---|---|
| 5 rad/s | 7.85 / 11.37 | 2.09 / 17.42 | 2.27 / 13.26 |
| 10 rad/s | 14.95 / 6.19 | 4.96 / 9.88 | 5.45 / 7.01 |
| 20 rad/s (main) | 27.23 / 3.41 | 11.72 / 5.89 | 14.37 / 3.84 |
| 40 rad/s | 44.96 / 1.91 | 26.15 / 3.59 | 37.25 / 2.04 |

- **An observation that was not predicted, and that limits Q1:** figure panel b. "Same bandwidth" is one way to compare. At the same error **without** noise, the Kalman filter is the quieter one: at the 5.89 kN of BW
  (20 rad/s), interpolation between the KE points gives 7 to 9 kN of noise against 11.72 kN. The same order holds on E1. A paper must state both comparisons.
  *[Correction 2026-12-22, M4B-12: how much quieter depends on which error is held equal. At C2 it is 7.1 against 11.7 kN (E0) and 3.7 against 5.8 kN (E1) at equal error over the whole record, but only 10.6 against 11.7
  and 5.4 against 5.8 kN at equal error in the second after an edge (diagnostic). This was seen after the run; a paper needs it as a planned result.]*
- In total error on this load BW is better than KE at 20 rad/s (13.14 against 14.86 kN) and worse at 10 rad/s (11.06 against 8.89 kN). No best setting was picked; that would need the real noise level and load.

**Q3. What happens after an impact?** Total error in the second after each edge, level C2, true parameters, median, kN rms:

| | B | BW | KE | K3 |
|---|---|---|---|---|
| E0 | 26.89 | 15.17 | 16.29 | 17.11 |
| E1 | 14.51 | 11.69 | 11.14 | 15.28 |

K3 has the lowest noise of all but loses this advantage after an impact. At the highest level C3 noise dominates again, and K3 is the best also after impacts (21.84 kN on E0 against 38.63 for BW).

**Q4. How large is all this beside a calibration error?** Total error, sine load, median, kN rms, E0 / E1, with true parameters and with the P08B wrong set (Md +5 %, Izz +10 %, c +0.05 m):

| Arm | C1 true | C1 wrong | C2 true | C2 wrong | C3 true | C3 wrong |
|---|---|---|---|---|---|---|
| B | 9.41 / 5.07 | 23.96 / 21.88 | 27.37 / 13.52 | 36.37 / 25.67 | 90.90 / 44.38 | 99.21 / 52.03 |
| BW | 5.72 / 4.61 | 22.49 / 21.66 | 12.40 / 7.18 | 25.35 / 22.44 | 39.12 / 19.89 | 46.91 / 29.93 |
| KE | 4.79 / 2.41 | 22.47 / 21.47 | 14.32 / 7.15 | 26.66 / 22.64 | 47.71 / 23.81 | 55.25 / 33.14 |
| K3 | 2.70 / 1.97 | 21.90 / 21.35 | 4.88 / 3.40 | 22.30 / 21.53 | 14.52 / 9.95 | 26.40 / 23.55 |

At the lowest noise level C1 the wrong parameters set the error of every filter (21.4 to 24.0 kN). At C3 the noise is larger than the calibration error for B, BW and KE on E0. So "calibration dominates" is a statement
about low sensor noise or a slow filter, not a general one.

*[Correction 2026-12-22, M4B-1 (critical): the wrong set is an **assumed parameter change that nobody corrected**. It is not what a calibration leaves. MS04-EIV gives that: at most 0.09 / 0.26 / 0.89 kN at C1 / C2 / C3
(method IV, E0, 97.5 % of the calibrations). So an uncorrected change of this size is the largest term at low noise, and after a calibration the sensor noise is larger at every level. "Calibration error" in this question and
in section 5 must be read as "uncorrected parameter change of the assumed size". Both statements hold inside a simulation whose model structure is exactly right.]*

## 2. Gates (SPEC section 5)

| Gate | Result | Source |
|---|---|---|
| G0 plant read-back; I1 load path; model file unchanged on disk | **PASS** | `impact_data/run_console_20261222.txt` |
| H1 pulses off = saved P08B signals (1e-6 relative) | **PASS**, 1.54e-8 (E0), 2.59e-8 (E1) | same |
| I2 load as specified (0.1 N); G3 wiring; G4 load identity (1e-6 of peak) | **PASS**, 1.5e-11 N; 0; 1.8e-12 | same |
| G1 input MD5, part 1's gates, 30 Hz grid, load as specified | **PASS** | log |
| G2 arms B and K3 = saved MS03-IND1 estimates, true and wrong parameters (1e-6 N) | **PASS**, largest difference 3.2e-10 N | log |

## 3. Predictions (SPEC section 6), marked by the script

| | Bound | Measured | Result |
|---|---|---|---|
| P1 | 360 noise medians within 3 % of the stand-in table | largest 1.32 % | **holds** |
| P2 | Ten times the noise gives ten times the error, within 1 % | largest 0.015 % | **holds** |
| P3 | Noise BW < KE < B in at least 95 % of the records (C2) | 100 % | **holds** |
| P4 | Lags within 1 ms and gains within 0.005 of the table, none early | 0.00 ms, 0.0000 | **holds** |
| P5 | Every pulse within 5 ms and 3 points of the table | 0.00 ms, 0.00 points | **holds** |
| P6 | Wrong parameters, C1: total error of B, BW, KE, K3 between 21 and 25 kN | 21.35 to 23.96 kN | **holds** |
| P7 | C2: K3 has the lowest noise but a larger error than BW and KE after an impact | on both motions | **holds** |

**This is weaker evidence than seven correct predictions sound.** The stand-in has the same rigid-body equations as the Simscape plant. P1 to P4 were close to certain. P5 and P7 were called the open part; there, two
different solvers (Simscape Multibody and an analytic plant in Python) give the same pulse response to all printed digits. That checks the simulation. It does not check whether a real shovel answers an impact this way.

## 4. Independent check

`check_NOISE_tables.py` (written after the lock and developed on stand-in data; it uses nothing from `noise_lib.py`, `run_MS04_NOISE.py` or `gmo_check.py`), output `check_NOISE_tables_output.txt`:

1. **All 3,240 table values** (median, 2.5 % and 97.5 %) recomputed from the 72,000 saved single records: identical.
2. **Own observers**, written sample by sample from the spec, on the Simscape data: noise-free bias, rms, gain and lag agree to 1e-11 or better, pulse delays within 0.1 ms, overshoots within 0.002 points. With 150 other
   noise records at five levels, both loads and both parameter sets, all medians agree within 2.2 %. That is the size expected from other random numbers.

The value of λ for KE was taken from the saved result, not derived again; its −3 dB point was tested before the lock (`code_tests/`). The check was written by the same author as the study and does not replace the protocol's
audit; the status stays **Recorded** until then.
*[Update 2026-12-22: audited, see the top of this file.]*

## 5. What paper B may say (SPEC section 7)

- At equal bandwidth a Kalman filter is not quieter than a simple low-pass; its gain is the smaller delay on slow loads, and its price is overshoot after impacts. Add the second comparison (Q2): at equal noise-free error it is quieter.
  *[Correction 2026-12-22, M4B-12: the second comparison was not planned and its size depends on which error is held equal. It may not be quoted from this run.]*
- The setting of a Kalman filter is a choice between noise and impact error. A slow filter must not be read as a need for adaptive gating.
- At low sensor noise the calibration error is the largest term, for every filter.
  *[Correction 2026-12-22, M4B-1: **wrong as worded, do not use.** Correct: at low sensor noise an uncorrected parameter change of the assumed size is the largest term; after a calibration, sensor noise is.]*
- It may **not** say that the Kalman filter, or any arm, is "best" or "optimal", nor name a noise level as typical for a shovel.

**Earlier statements.** MS04P02 and MS04P05 stay not quotable and MS04P06 stays withdrawn; this experiment replaces them. The MS04P05 result "the causal Butterworth beats the Kalman filter" came from a Kalman setting that was too slow.
At equal bandwidth the low-pass is indeed quieter, but slower, and the order of the total error depends on the bandwidth.

## 6. Limits

Simulation, Machine A. Plant and estimators share the same rigid-body equations; no rope, gear or structural flexibility (gap G1). Vertical force at the bail, not payload; saddle channel only. White, normal, independent noise; ideal
torque measurement apart from noise; clean positions. The motion controller of P08B is not a real drive, so the torque response to an impact may differ on a machine. Two motions, one pulse size.
*[Added 2026-12-22, M4B-2: the speed noise has no source and sets the size of the results. M4B-16: the trade-off between noise and delay is known; this run is supporting evidence, not a new result by itself.]*

## 7. Files

| File | Content |
|---|---|
| `impact_data/` | part 1: `MS04_NOISE_impact.mat`, consoles of preparation, smoke and run, MD5 list; unchanged |
| `results/MS04_NOISE.log`, `.json`, `_records.npz` | part 2: outputs of the locked run, unchanged |
| `check_NOISE_tables.py`, `check_NOISE_tables_output.txt` | independent check (section 4) |
| `plot_NOISE.py`, `MS04_NOISE_figure.png`, `.pdf`, `plot_NOISE_output.txt` | figure and its plotted values |
