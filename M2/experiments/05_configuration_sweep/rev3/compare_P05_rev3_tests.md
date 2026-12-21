# Tests of compare_P05_rev3.py (21 Dec 2026, cloud, Python 3 with numpy/scipy/h5py)

## 1. The archive against itself

The 18 archived files copied under a new stamp (20991231_000000), plus the R0 batch's `out/MS02P02-rev2/MS02P02_rev2_A.mat` as the baseline file, compared with `--lock 15d918e...` (the commit those files record). Expected: K0 to K3 pass, every value identical; K4 fails only because the archive lacks the four rev3 fields of `R.acc_a`. (The baseline line compares the R0 file with itself here.)

```
| K0 complete | K1 verdicts | K2 summary numbers | K3 signals | K4 structure | Reproduced |
|---|---|---|---|---|---|
| PASS | PASS | PASS | PASS | FAIL | **no** |

## K4 failures

- rev3 field R.acc_a.reference missing in the new file
- rev3 field R.acc_a.reference_md5 missing in the new file
- rev3 field R.acc_a.signals_identical_to_reference missing in the new file
- rev3 field R.acc_a.identical_to_R2025b_file missing in the new file

- K2: 236 summary fields; identical: 236; closest to its bound: `R.acc_b.n` 0.000000e+00 (bound 1.000e-08)
- K3: 252 signals; identical: 252; closest to its bound: MS02P05_20991231_000000_readback.mat `R.sig.Fx` 0.000000e+00 (bound 0.000e+00)
- Bit-identical Simscape files: 12 of 12

## Reported, not gates

Class X, the printed read-back table (rev3 compares with a different reference):

- no difference

Baseline run against the R0 batch's MS02P02-rev2 case A (same model, settings and platform):

- 21 fields (the R.sig channels and R.t); identical: 21; within the R0 bounds: 21

Log summary block, archived -> new:

- (a) read-back + control: PASS
- (b) spot checks: PASS
- (c) det zero locus: PASS
- (d) 12-case code check: PASS
- prediction P1: HOLDS
- prediction P2: HOLDS
- prediction P3: HOLDS
- prediction P4: HOLDS
- prediction P5: HOLDS
- prediction P6: HOLDS
- OVERALL: PASS
```

## 2. Planted differences (`test_compare_P05_rev3.py`)

| Test | Result | What the tool reported |
|---|---|---|
| summary, rev3 form of the archive itself | as expected | no failure |
| det, one cell + 2e-9 x peak | as expected | R.maps.det max |diff| 2.765475e-08 > 1.383e-08 |
| det, one cell + 5e-10 x peak (inside the bound) | as expected | no failure |
| theta_W, one cell + 1e-6 deg | as expected | R.maps.thetaW_deg max |diff| 1.000000e-06 > 2.017e-08 |
| P5 E2 bound + 1e-6 m/s^2 | as expected | R.predictions.P5.E2_ms2 max |diff| 1.000000e-06 > 2.015e-09 |
| spot 1-R^2 changed (round-off field: reported only) | as expected | no failure |
| (b) flag false | as expected | R.acc_b.pass is false |
| spot 7 pass false | as expected | R.spot.pass(7) is false |
| commit is not the lock commit | as expected | R.commit '15d918e' is not the lock commit 0123456789abcdef0123456789abcdef01234567 |
| model MD5 string changed | as expected | summary: string R.model_md5 differs: '436423ca4790698bf4d334679df6ccc4' -> '00000000000000000000000000000000' |
| rev3 field missing | as expected | rev3 field R.acc_a.reference missing in the new file |
| printed read-back table differs (class X: reported only) | as expected | no failure |
| spot table dropped (spots not run) | as expected | field R.spot.d4c(1) missing in the new file; field R.spot.d4c(10) missing in the new file |
| spot file, unchanged but for the stamp | as expected | no failure (bit-identical True) |
| tau3_meas + 2e-9 x peak | as expected | spot_q3p0_d4_7p3: R.sig.tau3_meas max |diff| 8.398e-03 > bound 4.199e-03 |
| tau3_meas + 5e-10 x peak (inside the bound) | as expected | no failure (bit-identical False) |
| e_tau3 + 1e-7 N m | as expected | spot_q3p0_d4_7p3: R.sig.e_tau3 max |diff| 1.000e-07 > bound 4.199e-08 |
| time base + 1e-9 s | as expected | spot_q3p0_d4_7p3: R.t max |diff| 1.000e-09 > bound 1.000e-12 |
| setting R.opt.Amplitude + 1 N | as expected | spot_q3p0_d4_7p3: setting R.opt.Amplitude differs (1.000000e+00) |
| case name differs beyond the stamp | as expected | spot_q3p0_d4_7p3: string R.case differs: 'MS02P05_20261118_145954_spot_q3p0_d4_7p3' -> 'MS02P05_20261118_14595 |
| host and MATLAB version differ (volatile) | as expected | no failure (bit-identical True) |
| recover_load's two new empty options (rev3 addition) | as expected | no failure (bit-identical True) |

22 of 22 tests as expected.
