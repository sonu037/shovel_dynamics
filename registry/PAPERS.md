# Papers

Decision D7 (approved 19 Dec 2026): two papers from this round, A and B. C and D wait for data the project does not have.
A paper may quote a number only through a `RESULTS.json` entry and a figure only through a `FIGURES.csv` row whose
provenance is `from-data` (or `schematic` for drawings). The manuscript build must fail if a number differs from its file,
as `deck/build_deck.py` already does for the deck.

Evidence classes (column `evidence_class` in `EXPERIMENTS.csv`):

| Class | Meaning | How a paper may use it |
|---|---|---|
| VER-MM | The same equations generate the data and estimate it | Code check only; never called validation |
| VER-IND | Independently integrated plant of the same model class (Simscape torque-driven) | Verification under parameter mismatch |
| VAL-SIM | Independent plant of higher fidelity (rope/rack-driven, gap G1) | Simulation validation |
| VAL-FIELD | Real machine data | Validation |

Today every result is VER-MM or VER-IND. Neither paper may use the word "validation" for its own results until G1 is done.

## Paper A: identifiability and geometry-first calibration (M1 + M2)

Question: when can a two-channel drive model tell an external load from a payload or geometry error, and what must be calibrated first?
Candidate journals: Mechanical Systems and Signal Processing; IEEE/ASME Transactions on Mechatronics.
Existing draft: `papers/paper1_identifiability_gmo/` (TMECH template). Its figures 1 and 4 are not drawn from data (audit 3 Dec)
and the draft mixes in observer results that belong to paper B; it is rebuilt from the registry.

| Claim (short) | Experiments | Status today |
|---|---|---|
| The M1 identifier recovers the planar parameters; friction-law mismatch leaks a few per cent into fv3/fc3 | M1-CLOSE (cases A-D), M1-TRIM, M1-BOOMBASE (limits) | Audited; R0 on R2026b planned |
| The zero-force floor is a damping-rounding artefact, not numerical noise | MS02P01-rev2 | Audited; R0 planned |
| Q = J'F recovers vertical and horizontal loads exactly in the model class, with any time shape | MS02P02-rev2, MS02P02-rev3, MS02P03-rev2, MS02P04-rev2 | Audited; R0 planned (one batch) |
| Where load is separable from a dipper-mass error across configurations (q3 = 0 blind spot for vertical load only) | MS02P05-run1118, MS02P03-rev2 (grid) | P05 not yet re-audited |
| Load column vs nuisance columns: angle and conditioning; the crowd channel helps | MS02P06-rev2 | Audited; 36 values not checkable (job 138 log lost) |
| A wrong COG lever arm c shifts identified I_zz with trajectory-dependent size and biases the load | MS02P07-rev2 | Audited |
| Under parameter mismatch the load bias is about +21.9 kN on an independent Simscape plant, almost all from the mass error | MS02P08B-rev2, MS02P08B-ADD | Audited |
| With a horizontal load the hoist side alone reads it as a vertical load; hoist and crowd together read both *[wording corrected 28 Dec 2026; was: The same with a horizontal load]* (supporting check, known method; quote E1 only) | MS02-HLOAD | Audited 28 Dec with limits |
| Holds on a rope/rack-driven plant, with intervals, on Machine B | G1, G3, G4 | Planned |

Not for paper A: MS02-TEST2 and MS02-TEST2-rev2 (consistency check only), MS02P08-TD (code check), all superseded rows.

## Paper B: acceleration-free 30 Hz observer and its error budget (M3 + M4)

Question: how accurate is an acceleration-free 30 Hz load observer, and which error dominates: calibration, sensors, sampling or filtering?
Candidate journals: IEEE Transactions on Industrial Electronics; ISA Transactions; IEEE Transactions on Instrumentation and Measurement.

| Claim (short) | Experiments | Status today |
|---|---|---|
| On independent Simscape data the observer error is the 50 ms lag (about 2.47 kN rms); an uncorrected parameter error of the assumed size gives +21.8 kN *[wording corrected 22 Dec 2026, M4B-1; was: a calibration error dominates]* | MS03-IND1 | Audited 22 Dec; reproduced on R2026b the same day (R0-M3M4-26b) |
| With a motor-shaft encoder and 1 % torque noise the sensor error is about ten times smaller than the error of an uncorrected parameter change of the assumed size *[wording corrected 22 Dec 2026, M4B-1; was: the calibration bias]* (conditions N2, N4, N5 only; not N1 or N3) | MS04-IND1 | Audited 22 Dec; reproduced on R2026b the same day (R0-M3M4-26b) |
| Noise and filtering effects | MS04-NOISE (new, part of G2; replaces MS04P02, P05, P06) | Audited 22 Dec with limits (assumed speed noise without a source, M4B-2; known trade-off, supporting evidence only, M4B-16) |
| How large a load error does a noisy calibration leave, and which method removes the bias | MS04-EIV (new; replaces MS04P03) | Audited 22 Dec with limits (exact model, known load; bias and cures known in robotics, supporting evidence only, M4B-16) |
| Inverter harmonics | MS04P04 | Design note from formulas; not quotable as a result |
| Observer equations are implemented as derived | MS03-SUITE | Audited 22 Dec, code check only (VER-MM) |
| Friction-law smoothing mismatch | MS03-TEST9 | Audit done: not quotable; may become one case of MS04-NOISE |
| Which sensors to use: with an old gyro and a laser on the handle, encoders on the motors read the force better (7.2 instead of 11.7 kN, geometry only) | SENSOR-COMPARISON | Audited 23 Dec with limits (two named sensor sets, right rope geometry, loads of 100 kN; not "encoders are better" in general; the basic comparison is not new) |
| Comparison with Rasuli inverse dynamics, GMO, KF-GMO, filtered inverse dynamics on the same data | G2 | Planned |
| Holds on a rope/rack-driven plant with Monte Carlo intervals | G1, G3 | G1: shovel model run and audited 23 Dec with limits (no noise; calibration part held back). G3: planned |

Not for paper B: MS04P01 (superseded by MS04-IND1), MS04P02 and MS04P05 (Kalman filter setting about 30 times too slow), MS04P03 (oracle
instrument; replaced by MS04-EIV, which may also serve A), MS04P06 (withdrawn), MS03-TEST1 (M7 scope). Status of 22 Dec 2026, after the M3 and M4 audits and the audit of MS04-EIV and MS04-NOISE.

Open for the error budget (22 Dec 2026, `M4/audit/MS04_new_experiments_audit_2026-12-22/AUDIT.md`): the levels of speed and torque noise need a source (data sheet or field record) before a paper can say which error is largest.
*[23 Dec 2026: the sensor comparison test uses two sensor sets with sources instead; its audit names the noise of a working shovel as still missing.]*

## Paper C: drive-side model, motor current to rope force (M5)

Waits for OEM drive data. M5 is a frozen model draft whose results are not verified (`M5_FORENSIC_AUDIT_RECEIPT.txt`).
The draft `papers/paper2_electromechanical_drive/` is built on it and cannot be submitted as is.

## Paper D: field validation (M8)

Waits for NCL field telemetry. The oscilloscope captures of 8-9 Oct 2026 (FIELD-DSO-20261008, gap G5) are the first real data;
their channels must be identified before any use.
