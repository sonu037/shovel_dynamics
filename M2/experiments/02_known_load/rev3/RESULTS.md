# MS02P02 rev3: results

- **Run:** job 136, 3 December 2026, 12:28:16–12:28:33, MATLAB R2025b Update 5.
- **Commits:** spec frozen in `43b8592`; run script `7c99be7`. G0: the repository was clean at
  `7c99be7`.
- **Settings:** `recover_load` defaults (30 s, RelTol 1e-10, AbsTol 1e-12, trim 5 s). The model
  was closed without saving.
- **Log:** `MS02P02_rev3_log.txt`. The runner job is `job_136.m`.
- **Smoke check:** job 135, 12:25, same settings, outputs to tempdir only. Every log line from G1
  on is identical to this run.

## Verdict

G0, G1, G2 and P1–P5 all **PASS**. No prediction failed.

## Gates

- **G1:** FXIND MD5 82a781c4…, FXY MD5 0f2f8a8b…; the FXIND receipt names both.
- **G2:** in all 9 cases the read-backs of ω_traj, A_d4, B_d4, ω_Fx and φ_Fx equal the set
  values. The logged Fx and Fy equal the commanded sines exactly (largest difference 0 N, limit
  1e-6 N). Each switched-off component is exactly 0.

## Recovery (P1–P3)

Fy = 100 kN · sin(2π/9 · t) when on; Fx = 100 kN · sin(ω_Fx t + φ_Fx).

| Case | Stroke | Fy | ω_Fx, φ_Fx | Slope q3 / d4 | Max error q3 [N m] / d4 [N] | Implied lag [s] |
|---|---|---|---|---|---|---|
| E0 | wide | on | 2π/9, 0 | −1.0000000 / −1.0000000 | 2.328e-09 / 4.075e-10 | 0 |
| E1 | wide | off | π/9, 0 | −1.0000000 / −1.0000000 | 2.095e-09 / 2.965e-10 | 0 |
| E2 | wide | off | 2π/5, 0 | −1.0000000 / −1.0000000 | 1.979e-09 / 3.056e-10 | 0 |
| E3 | wide | on | 2π/9, π/2 | −1.0000000 / −1.0000000 | 1.979e-09 / 3.638e-10 | 0 |
| E4 | wide | on | π/9, π/2 | −1.0000000 / −1.0000000 | 2.532e-09 / 3.492e-10 | NaN |
| E5 | wide | on | 2π/5, 0 | −1.0000000 / −1.0000000 | 1.979e-09 / 3.492e-10 | NaN |
| N3 | narrow | on | 2π/9, π/2 | −1.0000000 / −1.0000000 | 2.445e-09 / 3.783e-10 | 0 |
| N4 | narrow | on | π/9, π/2 | −1.0000000 / −1.0000000 | 2.794e-09 / 4.220e-10 | NaN |
| N5 | narrow | on | 2π/5, 0 | −1.0000000 / −1.0000000 | 2.328e-09 / 3.638e-10 | NaN |

- **P1:** E0 reproduces `../rev2/MS02P02_rev2_D.mat`. τ3, e_τ3, f4, e_f4, q3, d4, Fx and Fy are
  identical (difference 0).
- **P2:** every case has slope −1 and max error ≤ 1e-8 on both channels. The errors,
  1.98–2.79e-09 N m and 2.97–4.22e-10 N, are the same round-off level as in P02, P03 and P04 rev2.
- **P3:** the implied lag is NaN exactly where both components are on and the frequencies differ
  (E4, E5, N4, N5), and 0 elsewhere. In E1 and E2 (Fx alone) it is computed with ω_Fx.

## Negative control (P4)

The second reference replaces Fx with (Fx0/Fy0)·Fy: Fx is assumed to have the shape of Fy. The
regression is the one `recover_load` uses. JᵀF recomputed from the logged force equals
`recover_load`'s Q_pred exactly (difference 0) in every case.

| Case | 1 − R², same-shape reference: saddle / crowd | Slope: saddle / crowd | 1 − R², true reference: saddle / crowd |
|---|---|---|---|
| E0 | 7.316e-30 / 5.041e-31 | −1.0000 / −1.0000 | 7.32e-30 / 5.04e-31 |
| E3 | 0.9858 / 0.4508 | 0.4431 / −0.5327 | 6.09e-31 / 9.5e-31 |
| E4 | 0.9726 / 0.5580 | −0.5696 / −0.4756 | 7.38e-31 / 1.03e-30 |
| E5 | 0.9326 / 0.5220 | 1.0498 / −0.4695 | 4.73e-31 / 1.32e-30 |
| N3 | 0.9996 / 0.4508 | −0.0717 / −0.5327 | 5.83e-31 / 1.07e-30 |
| N4 | 0.9075 / 0.5580 | −1.1344 / −0.4756 | 6.48e-31 / 1.07e-30 |
| N5 | 0.9929 / 0.5220 | 0.3409 / −0.4695 | 5.01e-31 / 1.12e-30 |

In E0 the two references are the same, as they must be. In every other case the same-shape
reference fails clearly: saddle 1 − R² is 0.91–1.00 (limit > 1e-2), and the crowd channel fails
too (0.45–0.56). The slope is no longer −1. So the test separates a right model of Fx from a
wrong one.

## Kinematics (P5)

The kinematics are identical in the 6 wide cases and in the 3 narrow cases.

## Reported, not predicted: separability of the actual load from a dipper-mass error

1 − |r| between the load contribution JᵀF(t) and the dipper-mass column (m3 saddle, m4 crowd),
last whole trajectory period (t ≥ 10 s, 2001 samples):

| | E0 | E1 | E2 | E3 | E4 | E5 | N3 | N4 | N5 |
|---|---|---|---|---|---|---|---|---|---|
| Saddle | 0.6268 | 0.6739 | 0.9987 | 0.3777 | 0.7084 | 0.4046 | 0.9397 | 0.5653 | 0.9986 |
| Crowd | 0.9556 | 0.2827 | 0.9999 | 0.9561 | 0.5239 | 0.9609 | 0.9623 | 0.5187 | 0.9560 |

**How this differs from the P03 rev2 table.** P03 rev2 correlated the mass column with the load
**direction** per unit of a steady force, for example s(cos q3 − sin q3) for Fx = Fy. Here it is
correlated with the **actual time-varying** load contribution, which also carries the force's own
sine. The numbers measure different things, so they differ: E0 (the same load as P03 rev2 Fx = Fy
at 100 kN) gives saddle 0.627 here against 0.556 there.

**What it suggests, without a prediction behind it.** No case comes close to the vertical-load
value on the saddle channel in P03 rev2 (0.210); the lowest here is 0.378 (E3). The lowest crowd
value is E1 (Fx alone at π/9): 0.283. A slow horizontal load looks most like a mass error on the
crowd channel. This is correlation, not identification; P06 covers that.

## Limits

These are as stated in `SPEC.md`:
- noise-free, motion-prescribed, one station, one trajectory frequency (π/10), Machine A
  parameters;
- sine-shaped loads only;
- the force is known: this verifies the mapping, not load identifiability (P06).

The limit "Fx and Fy have the same time shape", stated in P02, P03 and P04 rev2, is closed by
this run for the mapping and the recovery.
