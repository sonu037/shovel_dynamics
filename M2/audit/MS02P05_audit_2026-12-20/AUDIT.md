# Audit of MS02P05 (configuration sweep), run 20261118_145954

Date: 20 December 2026 (master plan Phase 1, step 2). Branch `claude/project-thread-azacd6`.
Method: the M1 method, as in the 3 Dec audit of P03/P04. Every file connected to the experiment is listed
and read; every number the records quote is recomputed from the saved archives by our own read-only scripts
(in this folder); the cited source figures are read again from the PDF. Nothing in `M2/experiments/`,
`claims.md` or `M2_README.md` is changed by this audit. No simulation was run.

## Verdict in one paragraph

The archived run is sound and every quoted number is correct. All four acceptance items and all six
predictions recompute from the saved data exactly as logged; the read-back is not only identical in its
18 printed metrics but bit-identical in all 20 saved signals and the time base; the Rasuli 2014 figure
readings behind the field envelope E1 are confirmed. Proposed status of `MS02P05-run1118`: **Audited**
(it can be quoted), with three scope notes that change how the result is worded in a paper (findings
P05-3, P05-4, P05-5) and one gap: the run has **never been reproduced** (the 20 Nov forensic rerun
stalled), so a rerun on MATLAB Online R2026b is proposed as a separate small spec (finding P05-6); an unchanged rerun would skip the spot checks there (finding P05-10, added 21 Dec).

---

## 1. Every file connected to P05

### 1a. Results (data), all in `M2/experiments/05_configuration_sweep/rev2/`, committed in `d28d698`

| File | What it holds | Written by |
|---|---|---|
| `MS02P05_20261118_145954.mat` | `R`: commit, dirty flag, MATLAB version, model MD5, Part 1 maps on the grid (`sF3, sF4, sM3, sM4, det, thetaW_deg`, zero locus, map 4), predictions P1–P6, acceptance (a)–(d), spot-check table, envelopes, Module-01 floor | `run_MS02P05_configuration.m` |
| `..._readback.mat`, `..._control_Aq3_10.mat` | `recover_load` archives at 45 ± 15 deg and at 45 ± 10 deg (trim 5 s) | `recover_load.m` via the run script |
| `..._spot_q3{m40,m20,m10,m3,p0,p10,p20,p45}_d4_7p3.mat`, `..._spot_q3p0_d4_{4p5,8p5}.mat` | Ten `recover_load` archives, ±2 deg / ±0.25 m about each centre, ω_traj 0.5 rad/s, trim 0 s | same |
| `MS02P05_log_20261118_145954.txt` | Full console log (393 lines) | run script |
| `MS02P05_map{1..4}_20261118_145954.png` | Maps 1–4 with envelopes E0, E1, E2 | run script, `local_figures` |

The three pilot files in the parent folder (`M2_05_d4bias_*.mat`, 9 Nov) were run before the spec was
filled; they are marked Superseded (claims row 104, registry row `MS02P05`) and are not part of this audit.

### 1b. Code and model

| File | Role | State at the run |
|---|---|---|
| `M2/scripts/run_MS02P05_configuration.m` | Part 1 (analytic maps, P1–P5, (c), (d)); Part 2 (read-back, control, 10 spots through `recover_load`); summary | committed in `15d918e`; the run refuses a dirty tree unless told otherwise, and the log header carries no `[DIRTY]` tag |
| `M2/scripts/recover_load.m` | One Simscape case; residual = τ_meas − τ_model of the frozen M1 equations | version of `d9d2e3a` (16 Nov), the same file the P01–P04 rev2 runs used; changed later (3 Dec, `389d1f0`, `43b8592`) |
| `M2/scripts/build_M2_LoadInjection_P05.m` | Makes the model copy and its receipt | `15d918e` |
| `M2/model/M2_LoadInjection_P05.slx` | Copy of `M2_LoadInjection.slx` with the q3 Sine Wave (SID 34) Amplitude 15 → `A_q3`, Bias 45 → `B_q3` | MD5 `436423ca4790698bf4d334679df6ccc4` = receipt = repository today |
| `M2/model/M2_LoadInjection.slx` | Source of the copy | MD5 `f17dcb99da107e28bae416fc79d4f5ec` = receipt = repository today (byte-identical, as amendment 1 required) |
| `M2/experiments/01_zero_force/M2_null.mat` | Module-01 relative floor for (b): q3 7.037e-13, d4 6.461e-16 | archive of Sep |
| `M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat` | Baseline for the read-back (a) | archive of Sep |
| `M2/experiments/06_identifiability/M2_formal_svd_summary.mat` | 12-case table for the code check (d) | archive |

### 1c. Documents and records

| Document | P05 content |
|---|---|
| `M2/experiments/00_design/M2_Experiment_Design_Specification.md`, section `05_configuration_sweep` | Frozen 17 Nov (`2dd61f7`); amendment 1 recorded 18 Nov (`15d918e`) before the run |
| `claims.md` rows 104–106 (pilot, Part 2, Part 1) and 124–126 (envelope E1 sources) | Quoted numbers; all checked in section 3 |
| `M2_README.md` line 11 | "CLOSED (Simulation-Verified)" |
| `research_log.md`, 18 Nov afternoon (two entries) | Preparation and run |
| `registry/EXPERIMENTS.csv` row `MS02P05-run1118` (Recorded); `registry/RUNS.csv` row `MS02P05-run1118/1`; `registry/PAPERS.md` paper A row | Index |
| `forensic/FORENSIC_PHASE_8_TIER1_RESULTS.md`, item A09 | The 20 Nov rerun attempt (section 5, P05-6) |

## 2. Timeline (from git and the files)

| When (IST) | What | Evidence |
|---|---|---|
| 17 Nov 19:20 | Spec section filled and frozen by Suhail | `2dd61f7` |
| 18 Nov 14:56:34 | Model copy built | receipt |
| 18 Nov 14:57:05 | Amendment 1, builder, run script, model copy committed (smoke test passed before) | `15d918e`, research log |
| 18 Nov 14:59:54 | Frozen run from clean `15d918e`, R2025b Update 5, lab PC | log header, `R.commit`, `R.dirty` = false |
| 18 Nov 15:05:45 | Results committed | `d28d698` |

The amendment was recorded before the first run, as it says. Its two disclosures are in section 5
(P05-1, P05-2).

## 3. Recomputation from the saved data

Scripts in this folder (read-only, Python 3 with numpy and h5py), run from the repository root:

    python -I M2/audit/MS02P05_audit_2026-12-20/recompute_part1.py M2/experiments/05_configuration_sweep/rev2/MS02P05_20261118_145954.mat
    python -I M2/audit/MS02P05_audit_2026-12-20/recompute_spots.py M2/experiments/05_configuration_sweep/rev2
    python -I M2/audit/MS02P05_audit_2026-12-20/compare_readback.py

All three were run again on 21 Dec 2026 (cloud copy of the branch at `d96cd2a`) and printed the numbers below.

**Part 1 (analytic maps).** On the stored grid (q3 −60…70 deg in 1 deg steps, 131 points; d4 4.0…11.0 m in
0.1 m steps, 71 points) the four columns and the determinant were recomputed from the spec's formulas:

| Quantity | max \|stored − recomputed\| | Largest value |
|---|---|---|
| s_F3 = (d4 + 1.5) cos q3 | 1.8e-15 m | 12.5 m |
| s_F4 = sin q3 | 1.1e-16 | 0.94 |
| s_M3 = g r cos q3 (quasi-static) | 1.4e-14 m²/s² | 94.9 |
| s_M4 = g sin q3 (quasi-static) | 8.9e-16 m/s² | 9.22 |
| det | 1.4e-14 m²/s² | 13.83 |

det equals 2.82 g sin q3 cos q3 to 2.1e-14; 2.82 g / 2 = 13.827376 m²/s². θ_W agrees to 1.2e-6 deg (the
rounding of our arccos form near zero; the stored value on q3 = 0 is exactly 0). P1 (7.9738 m in E1,
4.0305 m in E2), P2 (0.0523), P3 (0.6691, 0.3420, 0.1045, 0), P5 (0.2402 and 2.0147 m/s²) and (c) (det
changes sign between −1 and 0 deg, and is exactly zero at 0 deg, in every d4 row) equal the log. Part 1 is
therefore reproduced by a second, independent implementation.

**Part 2 (Simscape spot checks).** From the saved signals of all ten spots, the read-back and the control:

| Centre q3 / d4 | slope q3, d4 | max\|e + Q_pred\| / max\|model effort\|, q3 and d4 (× Module-01 floor) |
|---|---|---|
| −40 / 7.3 | −1.000000000, −1.000000000 | 1.56e-13 (0.22×), 7.83e-16 (1.21×) |
| −20 / 7.3 | −1.000000000, −1.000000000 | 1.30e-13 (0.18×), 6.12e-16 (0.95×) |
| −10 / 7.3 | −1.000000000, −1.000000000 | 1.24e-13 (0.18×), 6.10e-16 (0.94×) |
| −3 / 7.3 | −1.000000000, −1.000000000 | 1.23e-13 (0.17×), 5.71e-16 (0.88×) |
| 0 / 7.3 | −1.000000000, −1.000000000 | 1.23e-13 (0.17×), 2.55e-16 (0.39×) |
| +10 / 7.3 | −1.000000000, −1.000000000 | 1.24e-13 (0.18×), 4.72e-16 (0.73×) |
| +20 / 7.3 | −1.000000000, −1.000000000 | 1.30e-13 (0.18×), 5.33e-16 (0.82×) |
| +45 / 7.3 | −1.000000000, −1.000000000 | 1.67e-13 (0.24×), 6.48e-16 (1.00×) |
| 0 / 4.5 | −1.000000000, −1.000000000 | 2.34e-13 (0.33×), 3.18e-16 (0.49×) |
| 0 / 8.5 | −1.000000000, −1.000000000 | 1.01e-13 (0.14×), 2.20e-16 (0.34×) |

All equal the log. Realised half-ranges are 1.9988 deg and 0.2498 m (commanded 2 deg and 0.25 m; the
second-order input filter, as the log says). Peak crowd-channel load: 3.49 kN at the three q3 = 0 centres,
66.02 kN at −40 deg, 73.13 kN at +45 deg (claims row 105 quotes 3.49 and 66.0: correct).

**Read-back (a).** All 20 saved signals and the time base of `..._readback.mat` are **bit-identical** to
`M2_100kN_0p1111Hz_sp1p50.mat`, which is stronger than the spec's printed-digit test. The control differs
(q3 by up to 0.087 rad, τ3 by up to 6.6e5 N m; d4 by only 1.4e-14 m, as expected when only A_q3 changes).

## 4. Source check: envelope E1 (Rasuli 2014)

`papers_library/01_payload_dynamic_rosoli2014.pdf` has no text layer; page 8 was rendered at 300 dpi and
read. Fig. 7 (dipper lifting, 8420 kg): θ3 from about −21 deg to about −3 deg over 6 s, peak θ̇3 about
4.6 deg/s, peak θ̈3 about 3.5 deg/s². Fig. 8: d4 from about 8.55 to 9.1 m, peak ḋ4 about 0.27 m/s,
d̈4 about ±0.2 m/s². Fig. 9 (swing): θ3 from −22 to −18 deg. All agree with the spec and claims rows
124–126. The datum conversion is also consistent: Rasuli's payload column is m_load (d4 g cos θ3 + …)
(page 6), so his d4 is the distance to the payload point, our s = d4 + 1.5; his L_COG offset 2.82 m
(Table II) is our s − r. Hence E1 d4 = 8.55–9.10 − 1.5 = 7.05–7.60 m.

## 5. Findings

| ID | Kind | Finding | Effect |
|---|---|---|---|
| P05-1 | Disclosed choice | The factor 10 in (b) was set after seeing the baseline (1.0× and 1.15× the floor) and before any P05 run (amendment 1 (iv)). | None: every spot sits at or below 1.21× the floor, so (b) would also pass with a factor of 2. |
| P05-2 | Disclosed pre-run | Part 1 and (d) were run in GNU Octave before the amendment (amendment 1 (vii)). | None: Part 1 is arithmetic, now also reproduced independently (section 3). |
| P05-3 | Scope (paper wording) | Part 2 tests only the **load** columns. The **mass-error** columns s_M3, s_M4, half of the determinant, are never exercised in Simscape in P05. They are the M_d-derivatives of the frozen M1 equations used by `recover_load` (lines 163–170 at `15d918e`: τ3 = (I_zz + M_d r²) q̈3 + 2 M_d r ḋ4 q̇3 + M_d g r cos q3 + …; f4 = M_d d̈4 − M_d r q̇3² + M_d g sin q3 + …), whose agreement with the Simscape plant rests on the M1 closure. | The separability result is "analytic, from the verified rigid model", not "simulated". A direct Simscape check (a mass-perturbed run beside a load run near q3 = 0) would close this; it is an R2 item, not part of this audit. |
| P05-4 | Scope (paper wording) | The model puts the load point and the dipper centre of mass on the handle axis. With perpendicular offsets h_F and h_M the determinant becomes det = g sin q3 [(s − r) cos q3 − (h_F − h_M) sin q3]. The zero on q3 = 0 **survives any offset** (at q3 = 0 the static crowd channel sees no vertical force at all); offsets add a second zero line at tan q3 = (s − r)/(h_F − h_M) (45 deg when h_F − h_M = 2.82 m). This is the P05 face of M1 findings M1-03 (centre of mass exactly on the handle axis) and M1-11 (Rasuli defines L_COG as a perpendicular distance but uses it along the handle), 19 Nov register, branch `audit/m1-m6-register`. | The q3 = 0 blind spot is a robust claim; "zero only on q3 = 0" holds only for the on-axis geometry. |
| P05-5 | New number | θ_W, the whitened angle between the load and mass columns, is at most 19.2 deg (L_n = 1 m) and 20.2 deg (L_n = 3 and 10 m) anywhere on the grid; at q3 = 45 deg, d4 = 7.3 m it is 3.0, 7.8 and 10.5 deg. | Separation is weak everywhere, not only near q3 = 0; a paper should report θ_W beside det. |
| P05-6 | Reproducibility gap | The forensic Phase 8 rerun of P05 at `15d918e` on the lab PC (20 Nov, item A09) stalled three times (900 s each) right after the (d) code check, so the archives were "neither reproduced nor refuted". P05 has never been re-run. | Proposed: R0 rerun on MATLAB Online R2026b, same commit, unchanged, as its own small spec for a typed yes. |
| P05-7 | Inherited | The model copy carries the saddle damping typed as 66.322512 instead of 3800π/180 (MS02P01 rev2 finding). | Sets the q3 residual floor (about 1e-13 of the effort); slopes and every P05 conclusion are unaffected. |
| P05-8 | Parameter note | Rasuli's static fit (Table I) gives L_COG = 3.27 m, his dynamic fit (Table II, the project's value) 2.82 m. det scales with s − r = L_COG. | With 3.27 m the amplitude would be 16.03 sin 2q3 (+16 %); the zero set is unchanged. |
| P05-9 | Records | `M2_README.md` says "CLOSED (Simulation-Verified)"; the registry says Recorded. | After this audit: Audited in the registry; the README line gets a dated note pointing here. |
| P05-10 | Platform-bound gate (added 21 Dec, after R0-M1M2-26b) | Acceptance (a) compares the read-back with the R2025b file `M2_100kN_0p1111Hz_sp1p50.mat` in printed digits, including 1 − R² to 7 digits, a round-off-sized quantity; if any digit differs the script prints STOP and **skips all ten spot checks** (lines 252–296 at `15d918e`). On R2025b the read-back is bit-identical to MS02P02-rev2 case A in all 20 signals. On R2026b that case (R0 run, `out/MS02P02-rev2/MS02P02_rev2_A.mat`) prints 1 − R² as 7.673420e-24 (q3) and 1.630673e-30 (d4) against 7.673389e-24 and 1.852886e-30 in the file; the 16 other metrics print the same. | An unchanged R0 rerun of P05 on R2026b is therefore predicted to fail (a) on these two digits and run no spot check; it could reproduce Part 1 and the read-back runs only. A rerun that includes the spot checks needs (a) to compare against a reference made on the same platform: an R1 revision with its own spec. |

## 6. What may be quoted, and how

- **Quotable (Audited):** the load is recovered with slope −1.000000 on both channels at all ten
  centres, including a horizontal handle, in the noise-free motion-prescribed Simscape model (VER-MM).
- **Quotable (analytic, from the verified rigid model):** quasi-static two-channel separability of a
  vertical bail load from a dipper-mass error, det = 2.82 g sin q3 cos q3 = 13.83 sin 2q3 m²/s², is zero
  on q3 = 0 for every d4 and every noise weighting; this zero survives off-axis geometry (P05-4); the
  column angle never exceeds about 20 deg on the grid (P05-5); Rasuli's lifting pass runs from 0.67 to
  0.10 of the separability at 45 deg.
- **Not quotable as such:** "verified in simulation" for the separability (P05-3); "zero only on q3 = 0"
  without the on-axis condition (P05-4).

## 7. Proposed status and next step

- Registry: `MS02P05-run1118` → **Audited** (dated note pointing to this file); `claims.md` rows 105–106
  and `M2_README.md` line 11 get dated notes with the wording of section 6. These edits are made only
  after Suhail agrees with this audit.
- Rerun (P05-6, P05-10; choice put to Suhail on 21 Dec): either an R1 revision whose acceptance (a) uses a same-platform reference, so the spot checks run, or an R0 rerun of the unchanged script, which is predicted to stop before the spot checks (P05-10). As first drafted (20 Dec), this item read: an R0 rerun as a short spec in the R0 batch format (worktree at `15d918e`, model MD5 checks,
  script unchanged, comparison bounds fixed beforehand), brought for a typed yes. Lesson from
  R0-M1M2-26b (21 Dec): the platform change (R2025b Windows to R2026b Linux) moved some saved signals at
  round-off size (up to about 1e-15 of their peak), so every bound in that spec must allow round-off,
  and any criterion with a fixed absolute tolerance (like M1-CLOSE case A, ±5e-15 N) must be named in
  the spec as one that may fail for that reason alone.
- R2 (optional, for paper A): a Simscape check of the mass-error columns near q3 = 0 (P05-3).

## Dated note, 21 Dec 2026: rerun result (MS02P05 rev3)

Suhail chose the R1 revision (card, 09:11 UTC) and approved its spec with a typed yes (13:29 UTC). rev3
(`M2/experiments/05_configuration_sweep/rev3/`, locked `c5475c5`, outputs `d522434`) changes only the reference
of acceptance (a), to the original model run in the same session. On MATLAB Online R2026b Update 2 the run
passes its own acceptance ((a) to (d), P1 to P6; "OVERALL acceptance: PASS") and the frozen comparison with the
18 Nov run passes all gates K0 to K4: the 18 Nov results reproduce to round-off (summary numbers within
1.34e-14 relative, physics signals within 5.24e-16 of peak; no Simscape file bit-identical). Against the R2025b
file, exactly the two 1−R² metrics of finding P05-10 differ. This answers the reproducibility gap of finding
P05-6 (P05 now re-run and reproduced, with the rev3 change to (a)). The findings, their wording and section 7's
status proposal are unchanged and still wait for Suhail's agreement. Details: `rev3/RESULTS.md`.

## Dated note, 22 Dec 2026: agreed

Suhail agreed on 22 Dec 2026 ("yes", 06:30:28 UTC, project chat, in reply to the question whether to mark P05 Audited with its three limits on paper wording and whether he agrees with the proposed M1 finding statuses). The status proposal of section 7 takes effect: `MS02P05-run1118` is **Audited** in the registry, and
`claims.md` (rows "MS02P05 Part 2" and "MS02P05 Part 1") and `M2_README.md` (the MS02P05 line) carry dated notes
with the wording of section 6. The rerun item of section 7 is done (MS02P05 rev3, dated note of 21 Dec). The
optional R2 Simscape check of the mass-error columns near q3 = 0 (P05-3) is not scheduled. The findings and
sections 1 to 7 are unchanged.
