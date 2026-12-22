# Audit of MS04-EIV and MS04-NOISE

**Accepted by Suhail on 22 December 2026, 11:36 UTC (section 8).** Master plan Phase 2. Tree audited: `9ef5e08`. The draft (`23a3069`) changed no status, claims row, README or RESULTS file; the corrections of section 5
were made after the decision. No project experiment was run for this audit. Calculations that go beyond a recomputation are marked
*diagnostic*: they explain a saved number, were not pre-registered, and may not be quoted.

## Verdict

1. **The numbers are right.** All 268 numbers printed in the two RESULTS files match the archives, and separately written calculations give the same values.
2. **Several sentences built on them go too far.** The most important one: "calibration is the largest error". The two experiments together say the opposite for a machine that **has been calibrated** (M4B-1).
3. **The size of the noise results rests on an assumed speed noise.** The motor encoder that MS04-EIV assumes would be 13 to 130 times better (M4B-2).
4. No rerun is needed. The corrections are to wording (section 5).

| Experiment | Archive recomputed? | Proposed status | Condition |
|---|---|---|---|
| MS04-EIV | Yes | **Audited** (VER-IND), limits in section 6 | corrections of section 5 applied |
| MS04-NOISE | Yes | **Audited** (VER-IND), limits in section 6 | corrections of section 5 applied |

**A limit of this audit:** the same author (Claude) designed, ran and audited both experiments. The checks use other methods and share no code with the project, but they are not a second person's review.

---

## 1. Files and timeline

| | MS04-EIV | MS04-NOISE |
|---|---|---|
| Lock commit | `8f44175` | `66cd59e` |
| Run | 09:29:27 UTC from clean `f01b7d5` | part 1 11:11:34 UTC from clean `8a5c405`; part 2 11:15:48 UTC from clean `d1ab829` |
| Outputs | `4174c71` | `d1ab829`, `64d96a0` |
| Records | `a54172b`, `34ab138` | `0745e11` |

**Were the predictions made before the run?** Yes. In the pushed history the draft (`6915ff7`) and both locks carry the same second (09:28:56 UTC), so that history alone does not show it. The older local commits do:
`1309d39` (NOISE, 08:43:57) and `2160beb` (EIV, 08:47:42), before the approval at 09:28:10. Scripts and stand-in tables are identical in those commits, in the locks and at the run. The spec copies sent to
Suhail at 08:47:53 differ from the locked specs only in the status line and section 11 (M4B-15).

## 2. Checks of MS04-EIV

    python -I audit_EIV.py > output_EIV.txt         (Python 3.13.18, numpy 2.5.5, scipy 1.18.1, sympy 1.14.0, h5py 3.16.0; about one minute)

| Check | Result |
|---|---|
| A. Equations of motion derived again from the Lagrangian | same seven columns as the spec |
| B. 124 printed numbers against the JSON | 0 different |
| B. Load error of all 18 main rows, own equations | within 1e-5 kN |
| Instrument simulation with another integrator, true parameters | Simscape motion within 4.1e-9 |
| C. 400 noisy records pooled into one long calibration | same bias as the mean of the 1,000 calibrations: it is a bias, not scatter |
| D. Own Monte Carlo, six methods, three levels, 200 other records | 126 means, largest difference 2.4 standard errors |

## 3. Checks of MS04-NOISE

    python -I audit_NOISE.py > output_NOISE.txt     (same versions; about 20 seconds)

| Check | Result |
|---|---|
| A. 144 printed numbers against the JSON | 0 different |
| B. Impact load as specified | within 3e-9 N |
| B. Momentum balance of the logged Simscape motion, away from the edges | 0.001 kN rms |
| C. Kalman setting from the rule, own Riccati iteration | λ = 1810.190, as archived |
| D. Noise error computed **without random numbers** (exact response of each filter to an error in every single sample), 180 values | archived medians within 0.9 % (largest 0.845 %) |

The MATLAB script was read, not run. Its output passes check B, and the two pulses-off runs give back the P08B signals (gate H1).

## 4. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### Both experiments

| ID | Severity | Finding |
|---|---|---|
| M4B-1 | **Critical** | **"At low sensor noise the calibration error is the largest term"** (NOISE RESULTS sections 1 and 5; same idea in the claims row and in `registry/PAPERS.md`). The 21 to 24 kN come from the P08B wrong set (mass +5 %, inertia +10 %, lever arm +0.05 m). That set is an **assumed change that nobody corrected** (its spec names carry-back and wear). It is not what a calibration leaves. MS04-EIV gives that: at most 0.09 / 0.26 / 0.89 kN at C1 / C2 / C3 (IV, E0, 97.5 % of the calibrations). The noise of the estimate is larger at every level: 4.8 / 14.3 / 47.7 kN for KE, 1.4 / 4.3 / 14.3 kN for K3. Correct: an **uncorrected parameter change** of that size is the largest term at low noise; after a calibration, sensor noise is. Both statements hold inside a simulation whose model structure is exactly right. |
| M4B-2 | Major | **The speed noise (1, 3, 10 mrad/s) has no source and decides the result**, and it does not fit the sensor of MS04-EIV. The 12-bit motor encoder assumed there would give 0.078 mrad/s. *Diagnostic*, E0: with that encoder the speed part of the load error is 0.80 (B), 0.18 (BW), 0.26 (KE) and 0.05 kN (K3), below the 1.8 to 2.6 kN from the torque noise of level T2. So 11.7 against 14.3 kN describes a machine with a noisy speed signal. The paper 1 draft (line 57) itself says that shovel drives report speed from encoders or resolvers. |

### MS04-EIV

| ID | Severity | Finding |
|---|---|---|
| M4B-3 | Major | **"−914 %" is a small denominator.** Izz is only 8.8 % (E0) and 12.8 % (E1) of the inertia the saddle motor feels, J = Izz + Md (d4 + c)². *Diagnostic*, level C2: the error of J is −80 / −117 % for LS and −2.4 / −3.5 % for LSF. A reviewer will ask for this; both should be shown. |
| M4B-4 | Major | **"Repeating the calibration does not reveal the error" uses the wrong example.** With raw speeds (LS) the inertia is negative in 100 % of the calibrations, so everybody sees the error. The hidden case is LSF at C2: −27 ± 8 %, never negative. |
| M4B-5 | Major | **"A low-pass filter alone does not" remove the bias needs the cut-off beside it.** It holds at 1.5, 3 and 6 Hz (−27, −177 and −638 %, archive's own table). At 0.75 Hz LSF gives −0.86 %, but there two errors of opposite sign cancel, as RESULTS says; IV has +4.30 % there. So LSF depends strongly on the cut-off, IV and LSP hardly. The text also omits that LSF costs at most 0.10 kN in the load at C1 and 0.44 kN at C2: for the **load** the plain filter is good enough at these levels. |
| M4B-6 | Major | **LSP is not a new way.** The spec calls filtered speeds (LSF) "usual practice", without a source. Janot et al. (2014), whom the spec cites for the instrument, describe the usual method as least squares with band-pass filtered joint **positions**, which is LSP, and offer the instrument because one cannot be sure the filter is well tuned (abstract read, full text not). So the sentence "the instrument is not the only cure" is correct but known. |
| M4B-7 | Major | **What the instrument needs is missing from the limits.** It needs the recorded reference motion, the control structure and the load. Janot et al. make the same assumption for the first two. A shovel driven by an operator has no recorded reference. Also, the instrument of arm IV equals the true motion within 0.004 mrad and 0.05 mm (the spec says so, RESULTS does not), so **only IVX shows** that a badly known machine is enough. |
| M4B-8 | Minor | P1 says "all 798 medians". The table has 819; the 21 of V2/LSP are left out because speed noise does not reach LSP and its scatter is zero. Correct, but stated only in a code comment. |
| M4B-9 | Minor | The bounds of P3 and P4 ("about −27 %", "about −4 / −28 / −234 %") are given as ranges only in the script (−6 to −2, −30 to −24, −245 to −220 %; V2 below −20 %). They were fixed before the run. |
| M4B-10 | Minor | Two statements were not tested: that the result "would not hold for a fast motion", and that repeating the instrument simulation moves IVX towards the oracle. *Diagnostic* on 20 records: true with the plant's own controller (within 0.05 points), not with the slow one kept (up to 6.8 points). |
| M4B-11 | Minor | The check in RESULTS section 4 takes plant values and joint equations from `hload_predict.py`, which the study also uses. RESULTS does not say so. Checks A and D above close the gap. |

### MS04-NOISE

| ID | Severity | Finding |
|---|---|---|
| M4B-12 | Major | **The second comparison depends on what is held equal.** RESULTS reads "7 to 9 kN" from four points. *Diagnostic*, computed exactly at level C2: at equal noise-free error over the whole record KE has 7.1 against 11.7 kN on E0 and 3.7 against 5.8 on E1. At equal error in the **second after an edge** it is only 10.6 against 11.7 and 5.4 against 5.8 kN. It was seen after the run. A paper needs it as a planned result. |
| M4B-13 | Major | **"Same bandwidth" is not the same response.** With the −3 dB point at 20 rad/s, KE amplifies loads near 10 rad/s by up to 1.58 times; B and BW never amplify. This belongs beside the 36 % overshoot. Of BW's 85 ms, 17 ms come from the one-sample difference in front of it, not from the low-pass. |
| M4B-14 | Minor | "A Kalman filter" is this one: three states, constant slope of the load, fixed gain. The low-pass is a 2nd-order Butterworth. The sentence is not about Kalman filters in general. |

### Records and novelty

| ID | Severity | Finding |
|---|---|---|
| M4B-15 | Minor | The commits that show the predictions before the approval exist only locally and in a backup (`phase2_hold_drafts.bundle`). Their hashes are now in section 1. Next time the draft should be pushed before the approval. |
| M4B-16 | Major | **Neither result is new by itself.** The bias, the instrument and the noise-against-delay trade-off are known in robotics (for example Janot et al. 2014; Sun et al. 2026, IEEE Trans. Instrumentation and Measurement, momentum observer with a Kalman filter; abstracts read). For a leading journal they are supporting evidence. The new part has to come from the shovel: a sourced sensor model, the rope-driven plant (G1), Monte Carlo intervals (G3) or field data. |

**Sources read (abstracts only):** A. Janot, P. O. Vandanjon, M. Gautier, "A Generic Instrumental Variable Approach for Industrial Robot Identification", IEEE Trans. Control Systems Technology, 2014
([record](https://hal.archives-ouvertes.fr/hal-00941612)). J. Sun et al., "Proprioceptive Estimation of External Wrenches for Legged Robots Using Enhanced Momentum-Based Kalman Filter", IEEE Trans. Instrumentation and Measurement, 2026
([record](https://consensus.app/papers/details/w:f897394c-9138-4647-8aee-c93a86b4865b/)). The full texts must be read before a paper cites them for these points.

## 5. Lines to correct (applied on 22 December 2026 after the decision, as dated notes; nothing deleted)

| Where | Printed | Should be | Finding |
|---|---|---|---|
| NOISE RESULTS, Q4 and section 5, 3rd point; claims row MS04-NOISE | calibration error is the largest term / "calibration dominates" | an uncorrected parameter change of the assumed size is the largest term at low noise; after a calibration (MS04-EIV) sensor noise is larger at every level | M4B-1 |
| `registry/PAPERS.md`, paper B, rows MS03-IND1 and MS04-IND1 | "a calibration error dominates (+21.8 kN)"; "calibration bias" | "an uncorrected parameter error of the assumed size gives +21.8 kN" | M4B-1 |
| NOISE RESULTS, Q1 and section 6; claims row | "the speed sensor dominates" | add: at the assumed speed noise; a 12-bit motor encoder would be 13 to 130 times better | M4B-2 |
| NOISE RESULTS, Q2 and section 5, 1st point | "at equal noise-free error it is quieter" | add: how much depends on which error is held equal; not a planned result | M4B-12 |
| NOISE RESULTS, Q1 | equal bandwidth | add the amplification of 1.58 at 10 rad/s, marked as computed in this audit | M4B-13 |
| EIV RESULTS, Q1 and section 5, 1st point | "repeating the calibration does not reveal the error" (LS) | use LSF at C2; say that LS gives a negative inertia | M4B-4 |
| EIV RESULTS, Q2; claims row | "a low-pass filter alone does not" | "does not at 1.5, 3 and 6 Hz; the small value at 0.75 Hz is a cancellation"; add the small load error of LSF at C1 and C2 | M4B-5 |
| EIV RESULTS, Q2 and section 5, 2nd point | "a second, simpler way (LSP)" | the usual method of robot identification (Janot et al. 2014) | M4B-6 |
| EIV RESULTS, section 6 | limits | add: recorded reference motion and control structure needed; IV is practically the oracle | M4B-7 |
| EIV RESULTS, sections 1, 3 and 4 | | notes on the total inertia, the 798 medians, the bounds and the shared file | M4B-3, 8, 9, 11 |

Paper 1 draft, line 217 (instrument as the cure): already listed for Phase 4.

## 6. What may be quoted

- **MS04-EIV** (simulation, assumed noise, exact model, known load, two slow motions): at noise level C2 (speeds 3 mrad/s and 3 mm/s, saddle torque 30 kN m, crowd force 3 kN) and with speeds low-passed at 1.5 Hz, the inertia Izz is biased by −27 %, with a scatter of 8 % for one
  calibration. With filtered encoder positions, or with an instrument from a simulation of a badly known machine, the mean error stays below 1 %. The parameter error then costs at most 0.5 kN of a 100 kN load in 97.5 % of the calibrations (C2).
  Saddle friction cannot be identified.
- **MS04-NOISE** (simulation, assumed noise and pulses, same rigid-body equations in plant and estimator): at noise level C2 (speed 3 mrad/s and saddle torque 30 kN m) and with all filters at a −3 dB point of 20 rad/s, the load noise is 27.3, 14.3 and 11.7 kN rms on motion E0 for
  the momentum observer, the Kalman filter and the low-pass; the lag at 1/9 Hz is 50, 0.7 and 85 ms; the Kalman filter overshoots a 50 kN pulse by 36 %.
- **Not quotable:** any filter as best; any noise level as typical for a shovel; every *diagnostic* of this report.

## 7. Follow-up (no run is proposed now)

1. **Find a source for the speed and torque noise** of a shovel drive (data sheet, or the field captures of October 2026 once their channels are identified). This matters more than any further simulation of the same kind.
2. Put the equal-error comparison and the encoder case into the spec of G2 as planned results.
3. Report the total inertia J beside Izz, by a small dated script on the saved records.

## 8. Decision

Suhail, decision card, 22 December 2026, 11:36:41 UTC. Question: "Accept the audit of MS04-EIV and MS04-NOISE and mark both Audited?" Chosen: "Accept, with the corrections" ("I correct the wording listed in section 5, mark both
Audited (quotable with limits), and push it to your public repo from the laptop.").

Applied: the corrections of section 5 in both RESULTS files, `claims.md`, `registry/PAPERS.md` and `M4_README.md`; both experiments **Audited** in `registry/EXPERIMENTS.csv`. No archived output was changed.

**Second reading before the push** (11:50 UTC). It compared this report with the run logs and found four slips, corrected above in this commit; the version Suhail accepted is `23a3069`. Section 6 named only the speed noise,
although its numbers are those of level C2, which also has torque and force noise. M4B-5 said "at 1.5 Hz only", although the low-pass fails more at 3 and 6 Hz. Two rounded values were too small (0.8 % and 0.003 mrad).
No number to be quoted, no finding's severity and no status changed.
