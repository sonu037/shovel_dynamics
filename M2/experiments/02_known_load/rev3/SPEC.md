# MS02P02 rev3: horizontal and vertical loads with different time shapes

**FROZEN, 3 December 2026.** Approved by the user ("Yes, freeze and write") and committed before
the run script and the run. It is not edited after the run; results and any failed prediction go
in `RESULTS.md`.

- Run script: `M2/scripts/run_MS02P02_rev3.m`, 'smoke' and 'run' modes, same structure as
  `run_MS02P03_rev2.m`. It is written after this spec is frozen and committed before the run.
- The script refuses a dirty repository and records the commit, the MATLAB version and the model
  MD5s. Models are loaded, simulated and closed **without saving**.
- User decisions, 3 December 2026: the horizontal force must be included in M2; close the limit
  "Fx and Fy have the same time shape" ("a and b"; "Yes, write and build").

## Why

1. Every horizontal-force run so far (P02 rev2, P03 rev2, P04 rev2) used the Fxy copy, where Fx
   and Fy have the same frequency ω_F and phase 0. All three `RESULTS.md` files list this as a
   limit. A real digging load has different horizontal and vertical time shapes.
2. The P02 rev2 negative control (D2) showed the test can fail when Fx is left out of JᵀF. It did
   not test a reference that gets the **shape** of Fx wrong.

**Question.** Does the residual still recover −JᵀF exactly when Fx has its own frequency and
phase? And does a reference that assumes Fx has the shape of Fy fail clearly?

**What is expected.** `recover_load` uses the logged applied force, so recovery is expected to
pass. The run checks that the model and the pipeline have no hidden same-shape assumption. One
was found and handled before this spec: the implied-lag metric, which uses one force frequency,
is now NaN for cases where the frequencies differ (commit `389d1f0`).

## Models

| Name | File | Notes |
|---|---|---|
| FXIND | `M2/model/M2_LoadInjection_FxInd.slx`, MD5 82a781c4… | Built by `build_M2_LoadInjection_FxInd.m` (job 131, receipt `M2_LoadInjection_FxInd_BUILD.txt`) from FXY. Only change: the Fx sine uses ω_Fx and φ_Fx. Exact damping. |
| FXY | `M2/model/M2_LoadInjection_Fxy.slx`, MD5 0f2f8a8b… | Not simulated. Its MD5 is checked against the FXIND receipt. |

## Setup

- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s), as in P02
  rev2.
- **Trajectory:** q3 = 45° ± 15°, ω_traj = π/10, written and read back by the script.
  - Wide stroke: d4 = 8.75 ± 2 m (the P02 baseline; exceeds the WK-20 crowd-speed limit).
  - Narrow stroke: d4 = 9.77 ± 0.27 m (max crowd speed 0.085 m/s, within WK-20).
- **Force:** at the bail, s = d4 + 1.5. Fy = 100 kN · sin(2π/9 · t) when on.
  Fx = 100 kN · sin(ω_Fx t + φ_Fx), set through `recover_load` 'FxFrequency' and 'FxPhase'.
- **Reference:** the logged applied force [Fx Fy].

| Case | Stroke | Fy | Fx: ω_Fx [rad/s], φ_Fx | What it tests |
|---|---|---|---|---|
| E0 | wide | on | 2π/9, 0 | equivalence: same as P02 rev2 case D |
| E1 | wide | off | π/9, 0 | Fx alone, half the Fy frequency |
| E2 | wide | off | 2π/5, 0 | Fx alone, faster than Fy |
| E3 | wide | on | 2π/9, π/2 | same frequency, quadrature phase |
| E4 | wide | on | π/9, π/2 | different frequency and phase |
| E5 | wide | on | 2π/5, 0 | different frequency, Fx faster |
| N3, N4, N5 | narrow | on | as E3, E4, E5 | the admissible stroke |

That is 9 simulated cases.

**Negative control (analysis only, no extra simulation).** For each case with both components
on (E0, E3–E5, N3–N5): build a second reference in which Fx is replaced by
(Fx0/Fy0)·Fy, that is, Fx assumed to have the shape of Fy. Regress the residual on it.

**Reported, not predicted.** For each case: 1 − |r| between the load contribution JᵀF(t) and the
dipper-mass column (m3 on the saddle channel, m4 on the crowd channel, as in P03 rev2), over the
last whole trajectory period. No prediction is made because these values were never computed
for these force shapes.

## Gates

- **G0:** the repository is clean before any file is written; the commit is recorded.
- **G1:** the FXIND MD5 equals 82a781c4…; the FXY file MD5 equals the source MD5 in the FXIND
  receipt (0f2f8a8b…).
- **G2:** in every case:
  - the read-backs of ω_traj, A_d4, B_d4, ω_Fx and φ_Fx equal the set values;
  - the logged Fx and Fy equal the intended sines to within 1e-6 N at every sample (an "off"
    component exactly 0).

## Predictions

| | Prediction | Basis |
|---|---|---|
| P1 | E0 reproduces `rev2/MS02P02_rev2_D.mat`: τ3, e_τ3, f4, e_f4, q3, d4, Fx, Fy identical (difference 0) | job 132 C3/C4: FXIND at ω_Fx = ω_F, φ 0 equals FXY exactly |
| P2 | Every case: slope −1 on both channels (\|slope + 1\| < 5e-7); max error ≤ 1e-8 N m (q3) and ≤ 1e-8 N (d4) | P02/P03/P04 rev2 floors 1.6–7.9e-09 N m; job 132 C5 (= E4): 2.53e-09 N m, 3.49e-10 N |
| P3 | Implied lag is NaN where both components are on and the frequencies differ (E4, E5, N4, N5). Elsewhere it is a number: in E1 and E2 (Fx alone) it is computed with ω_Fx, otherwise with ω_F. | `recover_load` changes: commit 389d1f0, and the lag-frequency fix (user choice (a), 3 December), committed with this spec |
| P4 | Negative control: in E0 the same-shape reference equals the true one (1 − R² unchanged). In E3–E5 and N3–N5, 1 − R² > 1e-2 on the saddle channel. | The true Fx term is not a multiple of Fy here. Over 25 s, sin(ω_Fx t + φ) and sin(2π/9 t) are far from proportional, and at q3 ≈ 45° the Fx and Fy terms of Q_q3 have similar size. |
| P5 | The kinematics of all wide cases are identical, and the same holds for all narrow cases | motion-prescribed |

A failed prediction is reported as failed, with its value. There is no re-run with changed
settings.

**What these predictions are.** P1–P3 come from the checks run before this spec (jobs 132 and 134; E1 and E4 were run there). P4
comes from analysis only. This is a confirmation run, plus one test that can fail (P4).

**Pre-spec check disclosure.** Job 132 (3 December 2026, 12:16) and, after the lag fix, job 134
(12:20) ran the cases below with the same settings. Job 133 failed to parse and ran nothing.
Outputs went to tempdir only; nothing was written to the repository. Job 134 repeated every job
132 result exactly and added case E1 (Fx alone at π/9): slope −1.0000000 on both channels, max
error 2.095e-09 N m / 2.965e-10 N, implied lag 0 s.
- The edited `recover_load` reproduces the committed P03 rev2 ORIG and FXY_XY 100 kN files
  exactly.
- FXIND at ω_Fx = ω_F, φ 0 and at its defaults equals FXY exactly.
- Case E4 (Fx at π/9, phase π/2, with Fy) was run:
  - logged Fx and Fy equal the intended sines (difference 0 N);
  - slope −1.0000000 on both channels;
  - max error 2.532e-09 N m / 3.492e-10 N;
  - implied lag NaN.

**Lag-frequency fix (decided before freezing).** While drafting, I found that the 389d1f0 change
set the implied lag to NaN only when both components are on. With Fx alone at ω_Fx ≠ ω_F (E1,
E2), `recover_load` still divided by ω_F. The user chose to fix it first (option (a),
3 December): with only Fx on and 'FxFrequency' given, the lag now uses ω_Fx. The fix changes no
number in these noise-free runs, because the correlation is 1 and the lag is 0 with either
frequency (job 134, C7). It makes the formula correct for later runs with noise.

## Outputs (this folder)

- `MS02P02_rev3_{E0..E5,N3..N5}.mat`: `recover_load` R structs, each with `R.traj` (set and
  read-back values, including ω_Fx and φ_Fx), `R.neg` (negative-control regression) and `R.run`
  (commit, MD5)
- `MS02P02_rev3_summary.mat`
- `MS02P02_rev3_log.txt`
- `RESULTS.md`, written after the run

## Limits

- Noise-free, motion-prescribed, one station, one trajectory frequency (π/10), Machine A
  parameters.
- Sine-shaped loads only. A digging load is not a sine; any shape is handled the same way,
  because the reference is the logged force, but only sines are tested here.
- This verifies the mapping, not load identifiability: the force is known (P06 covers noise and
  identification).
