# Audit of milestone M4 (sensor noise, quantisation, errors in variables)

Date: 22 December 2026 (master plan Phase 2). Branch `claude/project-thread-n7ihiq`, tree audited: `7e13549`.
Method: as in the P05 audit of 20 Dec and the M3 audit of today
(`M3/audit/MS03_audit_2026-12-22/`, whose `gmo_check.py` is used here). **Accepted by Suhail on 22 December 2026, 08:22 UTC; see
section 8.** (Until then: draft, no status, `claims.md` row or README changed.) No project experiment was run. Calculations that go beyond a recomputation are marked
*diagnostic*: they explain a saved number, were not pre-registered, and may not be quoted.

## Verdict

Every number saved in the current archives is reproduced by our own implementation. The problems are in what
was tested and in what the records say about it.

1. **The Kalman filter of P02, P05 and P06 was set about 30 times too slow.** M3 and MS04-IND1 use a different setting. This one
   choice explains the poor KF results (R² 0.73 at 10 % noise), the 333 ms delay, and the gain credited to "adaptive gating".
2. **Seven claims rows quote numbers that are not in the file they cite** (rows 165, 166, 167, 169, 171, 172, 173).
3. P01, P02 and P05 miss their written design targets, and P03 misses its original one. Only P01's miss is recorded in full.
4. MS04-IND1 is sound. One sentence about it is wrong (M4A-20).

| Experiment | Archive recomputed? | Original target | Proposed status | Run? |
|---|---|---|---|---|
| MS04P01 | Exact | KF floor < 5 N m at 12 bit: **missed** (2,419.66) | **Superseded** by MS04-IND1, with note | No |
| MS04P02 | Yes, as distributions | R² > 0.95 and NRMSE < 2.5 % at 10 %: **missed** (0.726; 18.9 %) | Stays **Recorded**, not quotable | New experiment (R2), not R0 |
| MS04P03 | Exact | IV bias < 2 % on all five parameters: **missed** | Stays **Recorded**, not quotable | R2 with a realistic instrument |
| MS04P04 | Exact | Quantify false impact triggers: not done | Stays **Recorded** as a design note, corrected | No |
| MS04P05 | Yes, as distributions | > 12 dB with delay ≤ 33.3 ms: **missed** (333 ms) | Stays **Recorded**, not quotable | R2, same experiment as P02 |
| MS04P06 | Exact | Independent forward models: not used | **Withdrawn** | No |
| MS04-IND1 | Exact where possible | All six predictions hold | **Audited** (VER-IND), limits in section 6 | R0 |

---

## 1. Files

Blob = first 8 characters of the git blob hash at `7e13549`. Folders are under `M4/experiments/`.

| Result file | Blob | Last commit | Really written by (MAT header, IST) | Log beside it |
|---|---|---|---|---|
| `01_quantization/MS04P01_quantization_results.mat` | `18e6262a` | `202ce39` | `run_MS04P01_QuantizationSweep.py`, 18 Nov 23:47:46 | same run; typed date 22:30:00 |
| `02_awgn/MS04P02_awgn_results.mat` | `1ea1fc79` | `fc749e2` | `run_MS04P02_AWGNSweep.m`, 16 Nov 13:20:15 | **older runs** (10 Nov 19:58 and 20:00) |
| `03_eiv_bias/MS04P03_eiv_results.mat` | `007de763` | `202ce39` | `run_MS04P03_MonteCarlo_EIV_Bias.py`, 18 Nov 23:48:02 | same run; typed date 22:35:00 |
| `04_harmonics/MS04P04_harmonics_results.mat` | `428759b6` | `202ce39` | `run_MS04P04_InverterHarmonics.py`, 18 Nov 23:47:54 | same run; typed date 22:45:00 |
| `05_ablation/MS04P05_ablation_results.mat` | `35243ed4` | `fc749e2` | `run_MS04P05_FilterAblation.m`, 16 Nov 13:20:49 | **older run** (10 Nov) |
| `05_ablation/MS04P05_lead_investigation_results.mat` | `aa84a053` | `202ce39` | `run_MS04P05_LeadInvestigation.py`, 18 Nov 23:47:47 | report `14111fa9` |
| `06_heldout/MS04P06_heldout_results.mat` | `d182c8c5` | `202ce39` | `run_MS04P06_HeldOutValidation.py`, 18 Nov 23:47:53 | same run; typed date |
| `ind1_p08b_noise/MS04_IND1_20261118_164446.{mat,png}` | `5331c4ba`, `b7e468c6` | `2fd00f4` | `run_MS04_IND1_noise_on_P08B.m` (`08c105f0`), clean `1afd1e3`, 18 Nov 16:44:47 | `c342c3a8`, same run |
| `ind1_p08b_noise/*_182422.*`, `*_182450.*` | `2f94039d`, `ef9d09bf` | `30e0688` | same script, unplanned, DIRTY | `106daba8`, `1d92a5a1` |

- The six drivers in `M4/scripts/drivers/` start the **MATLAB** scripts. P01, P03, P04 and P06 archives come from the
  **Python** scripts, which for P03, P04 and P06 are different experiments. Running a driver would overwrite the archive with
  other numbers.
- Design: `M4/00_design/M4_LITERATURE_REVIEW_AND_EXPERIMENT_DESIGN.md` (`242dc8f0`), first committed in `cdb6b2e` on 10 Nov 20:16,
  the same commit as the first results. No experiment P01 to P06 has a spec committed before its run.
- Documents that quote M4: `claims.md` rows 162 to 175, 196, 292; `M4_README.md`; `M4/reports/M4_FINAL_EXPERIMENTAL_VERIFICATION_REPORT.*`;
  `papers/paper1_identifiability_gmo/paper1_tmech.tex` (lines 72, 215, 414, 505); `research_log.md`.

## 2. Timeline

| When | What |
|---|---|
| 10 Nov | First runs of P01 to P06 (`cdb6b2e`) |
| 11 Nov | P03 rerun with SNR diagnostics (`ff450a4`) |
| 13 Nov | P06 with adaptive gate (`2053bd1`) |
| 16 Nov | Observer equations changed; P02 and P05 rerun, logs not replaced (`fc749e2`) |
| 18 Nov 16:44 | MS04-IND1 from a clean commit, spec first |
| 18 Nov 23:47 to 23:48 | Python batch overwrites P01, P03, P04, P06 (`202ce39`); claims rows for P03 and P06 not updated |
| 19 to 20 Nov | Forensic reruns on R2025b reproduce the current P01 to P06 archives, and the older MATLAB versions of P03 and P06, from their committed scripts. MS04-IND1 (E09) stalled at the figure: **neither reproduced nor refuted** |

## 3. Recomputation

    python -I M4/audit/MS04_audit_2026-12-22/recompute_M4_P01_P06.py [P01 ... P06]
    python -I M4/audit/MS04_audit_2026-12-22/recompute_M4_IND1.py

Largest relative difference from the saved values: P01 9e-14 (32 numbers); P03 8e-11 (all 600 trial values); P04 2e-12 N m
(both curves); P06 2e-15 (24 numbers). MS04-IND1: all three files hold identical estimates, and conditions N0, N3 and N4 agree
to 3e-10 N. MATLAB's random numbers cannot be repeated in Python, so P02, P05 and IND1's N1, N2, N5 were compared with 1,000 new noise
records each. Every saved value falls inside the central 95 % range.

**P02, R² of the load F_y** (saved value; median and 95 % range of 1,000 records; last column *diagnostic*):

| Noise | Branch B saved | Branch B range | KF saved | KF range | KF with M3's setting, median R² / NRMSE |
|---|---|---|---|---|---|
| 1 % | 0.9929 | 0.9922 to 0.9938 | 0.9876 | 0.9875 to 0.9878 | 0.9993 / 0.96 % |
| 5 % | 0.8374 | 0.831 to 0.870 | 0.8949 | 0.890 to 0.895 | 0.9957 / 2.38 % |
| 10 % | 0.3986 | 0.334 to 0.491 | 0.7261 | 0.718 to 0.737 | **0.9902 / 3.57 %** |
| 20 % | −1.4335 | −1.66 to −1.07 | 0.3428 | 0.309 to 0.368 | 0.9781 / 5.34 % |
| 25 % | −2.6316 | −3.14 to −2.19 | 0.1137 | 0.091 to 0.187 | 0.9709 / 6.15 % |

**P05** (10 % noise; delay measured at the 1/9 Hz load frequency on noise-free signals):

| Arm | R² saved | Median [95 %] | Delay |
|---|---|---|---|
| 1 Finite difference | 0.1036 | 0.061 [−0.077, 0.194] | 0 ms |
| 2 Causal Butterworth, 4 Hz | 0.8619 | 0.855 [0.825, 0.881] | 45 ms |
| 3 Zero-phase filtfilt | 0.9255 | 0.922 [0.903, 0.938] | 0 ms (not causal) |
| 4 Branch B | 0.4360 | 0.415 [0.335, 0.481] | 50 ms |
| 5 KF as run | 0.7213 | 0.728 [0.719, 0.737] | **389 ms** (333 ms by cross-correlation) |
| KF with M3's setting (*diagnostic*) | | 0.990 | 16 ms |

As run, the KF beats the causal Butterworth filter in 0 of 1,000 records. With M3's setting it would beat every arm.

**Why the setting matters.** The filter's third state is the rate of change of the load torque. The process noise says how much that
rate may change per sample. The 100 kN test load needs about 12 kN m/s per sample. P02, P05 and P06 allow 1.7 kN m/s
(5·10⁴ · T_s); M3 and IND1 allow 50 kN m/s (1.5·10⁶ · T_s). With 1.7 the filter's natural frequency is 1.38 rad/s, too close to the
load's 0.70 rad/s. The steady-state filter equations give a delay of 386 ms at that frequency, which matches the 389 ms measured.

**P06, impact load.** Saved: fixed 0.203, adaptive 0.776 (Machine A). *Diagnostic:* a **fixed** filter with M3's setting and no gate gives
0.960 [0.947, 0.968] over 200 records. Without any noise the P06 fixed filter still scores 0.187, so its error is delay, not noise.

**P03** (100 trials, saved; then 4,000 new trials):

| | OLS I_zz bias | IV I_zz bias | IV scatter of one trial | One IV trial within 5 % |
|---|---|---|---|---|
| Saved, 100 trials | −210.4 ± 3.8 % | −4.73 ± 2.07 % | | |
| 4,000 trials | −208.5 ± 0.6 % | **−0.75 ± 0.33 %** | **20.7 %** | **19 %** |

**MS04-IND1 figure:** the plotted points, predictions, axis label and 100 kN line match the table in the log.

## 4. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used;
**minor** = record keeping or wording.

| ID | Severity | Item | Finding |
|---|---|---|---|
| M4A-1 | Critical | P02, P05, P06 | KF process noise 30 times (in the root) below M3's, not stated in any document. All KF conclusions of these three experiments describe this setting, not the method (section 3). |
| M4A-2 | Critical | P06 | The benefit of "adaptive innovation gating" is shown only against that slow filter. *Diagnostic:* a fixed filter with M3's setting does better than the gate. The statement that P06 "motivates M5 adaptive gating" (claims 172, both READMEs) loses its basis. |
| M4A-3 | Critical | P06 records | Claims 172 and 173 and the README quote 0.1755 / 0.8920 and 0.9094 / 0.9941. The cited file holds 0.2033 / 0.7757 (A) and 0.2032 / 0.7534 (B). The quoted values exist only in the version of `2053bd1`. |
| M4A-4 | Critical | P03 records | Claims 166, 167 and 169 and the README quote −1459.87 %, +2.34 %, −696.29 %, +572.09 %. The cited file holds a different experiment (OLS −210.37 %, IV −4.73 %, friction not saved). The quoted values are in the version of `ff450a4`. |
| M4A-5 | Critical | Paper draft | `paper1_tmech.tex` lines 72, 414 and 505 present the old P06 numbers, including "R² = 0.9941" and "250 to < 33 ms", as results, and call Machine B a "120-tonne" shovel (README: about 800 t). Line 215 uses −1459.9 %. None may stay. |
| M4A-6 | Major | P02 records | Claims 165 and README 18 give the KF 0.3580 (20 %) and 0.1323 (25 %). Those are from 10 Nov. The cited file holds **0.3428 and 0.1137**. |
| M4A-7 | Major | P05 records | NRMSE 18.98 % (claims 171, README 40) and 27.28 % (README 39) are in **no** version of the archive. The file holds **19.05 %** and **27.10 %**. |
| M4A-8 | Major | P05 | The "−333 ms lead" is a real **lag**: the script stores −lag (line 301). Claims 171, README 41 and the registry still call it unexplained. The lead report found the sign error, but its delay formula drops the numerator of the transfer function (its 50° would be 1.25 s) and it uses 3 mrad/s noise, while the run used 5.8. The full explanation is in section 3. |
| M4A-9 | Major | P02, P05, P01 | Written targets missed: P02 (table above); P05 (> 12 dB with ≤ 33.3 ms); P01 (< 5 N m, disclosed). The P02 script prints "PASS" for every tier but 10 %, even at R² = −4.75. |
| M4A-10 | Major | P02 | "10 % noise" is 10 % of the **variation** of each signal. For the saddle torque this is 39.4 kN m, only 1.5 % of its rms, because gravity is constant. In speed it is 5.8 mrad/s and 44.5 mm/s, which is large. The label must be spelled out. |
| M4A-11 | Major | P02 | Two runs on 10 Nov, 1 min 44 s apart, changed the 10 % result from R² −3.22 / −4.64 to 0.6985 / 0.7333 (Branch B / KF). The log keeps both; nothing records what was changed. |
| M4A-12 | Critical | P03 | The archive's log calls its instrument "Non-Oracle Digital Twin", and the script says it has a "10% prior parameter offset" (line 99). The code builds it from the exact true motion and applies no offset (line 101). It is the **oracle** instrument: a best case that cannot exist in the field. |
| M4A-13 | Major | P03 | IV is nearly unbiased here (−0.75 %), but only on average: one data set gives I_zz with ±20.7 % scatter and lands within 5 % one time in five. A field campaign has few data sets, so the bias alone is misleading. |
| M4A-14 | Major | P03 | The original gate, < 2 % on **all five** parameters, became 1 / 5 / 5 % on three. Friction is estimated but not saved or printed: one IV trial gives f_v3 = 6,200 ± 54,900 (true 3,800). Only one noise level was run instead of five. |
| M4A-15 | Major | P04 | The log says peak ripple falls "from 89.0 to 89.00 kN m (> 98% reduction)". That is no reduction: the maximum is at 0 Hz, where no filter helps. From 5 Hz up the worst case falls 91.7 %, from 10 Hz up 97.9 %. |
| M4A-16 | Major | P04 | Formulas only, no simulation. The two harmonics' rms values are added instead of combined as a root sum of squares (27.4 against 21.2 kN m at 11.5 Hz). Where a harmonic folds to 0 Hz the result is a constant between −84 and +84 kN m set by phase, not a ripple. The observer gain at 9 Hz is 0.230 in the real discrete observer, 0.333 in the formula used. |
| M4A-17 | Minor | P04 | Claims 170 says one motor speed; the archive now sweeps 0 to 60 Hz. The attenuations −33.56 and −45.60 dB and the 9 and 12 Hz aliases are correct. In the 11 Nov simulation the pre-filter did not help the load estimate (R² 0.9960 without, 0.9957 with). |
| M4A-18 | Major | P06 | Not held-out evidence. Loads and torques come from the observer's own equations and true parameters; both machines get the **same** noise (seed 42), so A and B agree within 0.0007 in R² for the fixed filter whatever the machine. Machine B's parameters differ between the .py and .m scripts and have no source. |
| M4A-19 | Major | P01 | Speeds come from central differences, which need the next sample, so this is not a real-time result (IND1 uses backward differences). At 14 and 16 bit the KF is worse than Branch B; the "Q tuned for 12-bit" explanation is untested, and the Q is simply M3's. |
| M4A-20 | Major | IND1 wording | "All sensor errors are about ten times smaller than the +21.8 kN calibration bias" (README 48, claims 174) holds only for the motor-side conditions N2, N4, N5 (≤ 2.07 kN). Branch B gives 27.5 kN under N1 and 197 kN under N3. |
| M4A-21 | Major | IND1 limits | True parameters only; one noise record per condition (typical of 1,000, section 3); in N1 the KF is told exactly the injected noise level; gear ratios 240 and 109.3 rad/m are unsourced, and M5 uses 142.9 rad/m for the crowd. |
| M4A-22 | Major | Reproducibility | MS04-IND1 has never been re-run to the end since 18 Nov (forensic E09 stalled at the figure). |
| M4A-23 | Major | Final report | `M4_FINAL_EXPERIMENTAL_VERIFICATION_REPORT` (.md, .html, .pdf) quotes 10 to 11 Nov values throughout and says the suite ran "against physical plant models"; they are the observer's equations. It should carry a "superseded" banner. |
| M4A-24 | Minor | Scripts | Typed verdicts ("PASSED", "Online optimal filter!", "without phase distortion!") and typed dates in P01, P03, P04, P05, P06. |

## 5. Lines to correct (only after agreement)

| Where | Printed | Should be |
|---|---|---|
| claims 165; `M4_README.md` 18 | 0.3580, 0.1323 | 0.3428, 0.1137 |
| claims 171; README 39, 40 | 18.98 %; 27.28 % | 19.05 %; 27.10 % |
| claims 171; README 41; registry MS04P05 | unexplained 333 ms lead | 333 ms lag from the slow filter setting (M4A-1, M4A-8) |
| claims 166 to 169; README 22 to 25 | cites current archive | cite `ff450a4` version, status "older experiment, not quotable"; add a row for the current archive |
| claims 170; README 29 | one motor speed | sweep 0 to 60 Hz, formulas only |
| claims 172, 173; README 43 to 46; `M3/README.md` 54 | 0.1755 / 0.8920; 0.9094 / 0.9941; "motivates M5 gating" | withdrawn |
| claims 174; README 48 | all sensor errors ten times smaller | only N2, N4, N5 |
| M4 final report | title page | dated "superseded" banner |
| registry MS04P01 to P06 | notes | point to this audit |

## 6. What may be quoted once Audited

- **MS04-IND1 (independently integrated Simscape data, true parameters):** claims row 174, with the sentence of M4A-20 corrected.
  Short form: with a 12-bit encoder on the motor shaft and 1 % torque noise, the noise-induced load error is 2.1 / 1.8 kN rms for Branch B and
  1.6 / 1.5 kN for the KF on a 100 kN load; with the encoder on the joint and 30 Hz differencing it is 197 / 97 kN and 11.4 / 7.9 kN. Say that the gear ratios
  and noise levels are assumed.
- **Not quotable:** any P01 to P06 result as evidence for or against the Kalman filter, the IV method or adaptive gating.

## 7. Recommended runs (each needs its own approved spec)

1. **R0 batch, MATLAB Online R2026b, unchanged scripts:** MS03-SUITE, MS03-IND1, MS04-IND1. Closes M3A-11 and M4A-22.
2. **New noise experiment for paper B (replaces P02, P05 and P06; part of G2):** on the P08B Simscape data, not on the observer's own equations.
   Arms: Branch B, causal Butterworth, KF. The rule that sets the KF is written down before the run and does not use the test data. Absolute noise
   levels, 100 or more noise records per level, true and wrong parameters, sine and impact loads, delay reported as a lag.
   The plan's **R0 of P02 is not worth doing**: the archive has already been reproduced twice (forensic run, and here), and it would reproduce a mis-set filter.
3. **New EIV experiment (replaces P03):** the instrument is built from a simulation with wrong parameters; all seven parameters reported; scatter of a
   single data set reported beside the bias; several noise levels. 4,000 trials took seconds here, so **Param Shakti is not needed**.
4. **P01, P04, P06:** no run. P04's plan entry (R0) can be dropped for the same reason as P02's.

## 8. Decision (added 22 December 2026)

Suhail chose "Accept statuses and rerun plan" on the decision card (08:22 UTC, for this report and the M3 report together). This accepts
the proposed statuses, the corrections of section 5 and the rerun plan. It does **not** approve any run: each run waits for a typed yes to its own spec.

| Applied | Where |
|---|---|
| MS04-IND1 Audited with limits; P01 Superseded by MS04-IND1; P06 Withdrawn; P02 to P05 stay Recorded, not quotable | `registry/EXPERIMENTS.csv` |
| Section 5, all lines | `claims.md`, `M4_README.md`, `M3/README.md`, dated 2026-12-22 |
| "Superseded" banner on the final report: first lines of the .md and .html, new first page of the .pdf; the nine old pages are unchanged | `M4/reports/` |
| Results commits of P01 to P06, now from the full history | `registry/EXPERIMENTS.csv` |
| New experiments named MS04-NOISE (replaces P02, P05, P06) and MS04-EIV (replaces P03) | draft specs written on 22 December 2026 in `M4/experiments/noise_p08b/` and `M4/experiments/eiv_p08b/`; approved by Suhail at 09:28 UTC the same day |
| Not yet done: the paper draft, M4A-5 (Phase 4) | |

## 9. Rerun (added 22 December 2026)

The rerun of section 7 was approved by Suhail (typed, 08:42 UTC), run unchanged on MATLAB Online R2026b and compared the same day: **MS04-IND1 is reproduced (97 of 97 stored numbers identical to the last bit, the seeded noise included)**.
Finding M4A-22 is closed. Details: `reproduction/R0_2026b_M3M4/RESULTS.md`.
