# R0-M3M4-26b comparison

Made by `compare_R0_M3M4.py` at HEAD `9f870ca`. Every field of every results file: `fields.csv`.

| Experiment | C0 complete | C1 structure | C2 numbers | C3 values | C4 verdicts | Reproduced |
|---|---|---|---|---|---|---|
| MS03-SUITE | PASS | PASS | PASS | PASS | PASS | yes |
| MS03-IND1 | PASS | PASS | PASS | PASS | PASS | yes |
| MS04-IND1 | PASS | PASS | PASS | PASS | PASS | yes |

## MS03-SUITE

- 153 fields, 141 numeric; 136 of these identical to the last bit; 1 verdict(s) checked
- Largest signal difference: M3_DISC.cases.M3_DISC_NOISY_RESOLVER.tau_hat_A, 1.16e-09 (N m or N; bound 1.000e-06, archived peak 1.227e+06)
- M3_DISC.cases.M3_DISC_NOISY_RESOLVER.coverage.CovFricPct_q3: change 0.00e+00 (bound 2.663e-01)
- C2, printed numbers:
  - ok `M3_DISC.cases.M3_DISC_ZERO_LOAD.branch_A.rmse_q3_Nm` printed 53.47, new 53.470792
  - ok `M3_DISC.cases.M3_DISC_ZERO_LOAD.branch_B.rmse_q3_Nm` printed 300.43, new 300.430987
  - ok `M3_DISC.cases.M3_DISC_ZERO_LOAD.branch_B.rmse_d4_N` printed 472.84, new 472.841257
  - ok `M3_DISC.cases.M3_DISC_ZERO_LOAD.kf_gmo.rmse_q3_Nm` printed 1.36, new 1.356178
  - ok `M3_DISC.cases.M3_DISC_ZERO_LOAD.kf_gmo.rmse_d4_N` printed 0.07, new 0.069645
  - ok `M3_DISC.cases.M3_DISC_SIN_100kN.branch_B.rmse_q3_Nm` printed 16662, new 16662.064762
  - ok `M3_DISC.cases.M3_DISC_SIN_100kN.kf_gmo.rmse_q3_Nm` printed 16256, new 16256.203186
  - ok `M3_DISC.cases.M3_DISC_SIN_100kN.coverage.CovFricPct_q3` printed 100.00, new 100.000000
  - ok `M3_DISC.cases.M3_DISC_SIN_100kN.coverage.CovLagPct_q3` printed 75.37, new 75.366178
  - ok `M3_DISC.cases.M3_DISC_SIN_100kN.coverage.CovRawPct_q3` printed 0.80, new 0.798935
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.branch_B.rmse_q3_Nm` printed 193153, new 193152.999767
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.kf_gmo.rmse_q3_Nm` printed 36104, new 36104.015442
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.coverage.CovCompPct_q3` printed 34.22, new 34.221039
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.coverage.CovCompPct_d4` printed 67.64, new 67.643142
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.coverage.CovKFCompPct_q3` printed 97.47, new 97.470040
  - ok `M3_DISC.cases.M3_DISC_NOISY_RESOLVER.coverage.CovKFCompPct_d4` printed 98.93, new 98.934754

## MS03-IND1

- MATLAB of the new file: 26.2.0.3468271 (R2026b) Update 2
- 65 fields, 60 numeric; 60 of these identical to the last bit; 7 verdict(s) checked
- Largest signal difference: R.results.E0.Fy, 0.00e+00 (N m or N; bound 1.000e-06, archived peak 9.999e+04)
- R.G1.detail.relB: largest value 0.00e+00 (bound 1.000e-09)
- R.G1.detail.relKF: largest value 0.00e+00 (bound 1.000e-09)
- C2, printed numbers:
  - ok `R.results.E0.control.B_bias_kN` printed -0.129, new -0.128638
  - ok `R.results.E1.control.B_bias_kN` printed -0.107, new -0.106818
  - ok `R.results.E0.control.B_rms_kN` printed 2.468, new 2.467752
  - ok `R.results.E1.control.B_rms_kN` printed 2.463, new 2.462598
  - ok `R.results.E0.control.B_rmsLag_kN` printed 0.044, new 0.044030
  - ok `R.results.E1.control.B_rmsLag_kN` printed 0.033, new 0.033205
  - ok `R.results.E0.mismatch.B_bias_kN` printed 21.768, new 21.768311
  - ok `R.results.E1.mismatch.B_bias_kN` printed 21.213, new 21.213339
  - ok `R.results.E0.mismatch.B_rms_kN` printed 21.922, new 21.922290
  - ok `R.results.E1.mismatch.B_rms_kN` printed 21.363, new 21.362724
  - ok `R.results.E0.control.KF_bias_kN` printed -0.175, new -0.175232
  - ok `R.results.E1.control.KF_bias_kN` printed -0.077, new -0.077497
  - ok `R.results.E0.mismatch.KF_bias_kN` printed 21.710, new 21.709948
  - ok `R.results.E1.mismatch.KF_bias_kN` printed 21.238, new 21.238460
  - ok `R.results.E0.mismatch.B_crowd_rms_kN` printed 18.65, new 18.654607
  - ok `R.results.E1.mismatch.B_crowd_rms_kN` printed 6.33, new 6.326192
- Log lines whose verdict words differ: none

## MS04-IND1

- MATLAB of the new file: 26.2.0.3468271 (R2026b) Update 2
- 101 fields, 97 numeric; 97 of these identical to the last bit; 10 verdict(s) checked
- Largest signal difference: R.results.E0.N0.FyB, 0.00e+00 (N m or N; bound 1.000e-06, archived peak 1.002e+05)
- R.gates.G1_detail.relB: largest value 0.00e+00 (bound 1.000e-09)
- R.gates.G1_detail.relKF: largest value 0.00e+00 (bound 1.000e-09)
- R.results.E0.N0.G3diff_N: largest value 0.00e+00 (bound 1.000e-06)
- R.results.E1.N0.G3diff_N: largest value 0.00e+00 (bound 1.000e-06)
- Largest signal difference by condition [N]: N0 0.0e+00, N1 0.0e+00, N2 0.0e+00, N3 0.0e+00, N4 0.0e+00, N5 0.0e+00
- C2, printed numbers:
  - ok `R.results.E0.N1.B_noise_kN` printed 27.53, new 27.530141
  - ok `R.results.E1.N1.B_noise_kN` printed 13.35, new 13.347409
  - ok `R.results.E0.N2.B_noise_kN` printed 1.947, new 1.947492
  - ok `R.results.E1.N2.B_noise_kN` printed 1.785, new 1.785308
  - ok `R.results.E0.N3.B_noise_kN` printed 196.9, new 196.863240
  - ok `R.results.E1.N3.B_noise_kN` printed 97.5, new 97.491178
  - ok `R.results.E0.N4.B_noise_kN` printed 0.805, new 0.805441
  - ok `R.results.E1.N4.B_noise_kN` printed 0.393, new 0.392896
  - ok `R.results.E0.N5.B_noise_kN` printed 2.070, new 2.069797
  - ok `R.results.E1.N5.B_noise_kN` printed 1.806, new 1.806332
  - ok `R.results.E0.N1.KF_noise_kN` printed 4.08, new 4.082762
  - ok `R.results.E1.N1.KF_noise_kN` printed 2.55, new 2.550555
  - ok `R.results.E0.N2.KF_noise_kN` printed 1.69, new 1.692141
  - ok `R.results.E1.N2.KF_noise_kN` printed 1.65, new 1.653783
  - ok `R.results.E0.N3.KF_noise_kN` printed 11.42, new 11.417439
  - ok `R.results.E1.N3.KF_noise_kN` printed 7.88, new 7.877382
  - ok `R.results.E0.N4.KF_noise_kN` printed 0.073, new 0.072684
  - ok `R.results.E1.N4.KF_noise_kN` printed 0.073, new 0.073132
  - ok `R.results.E0.N5.KF_noise_kN` printed 1.60, new 1.597265
  - ok `R.results.E1.N5.KF_noise_kN` printed 1.54, new 1.536595
  - ok `R.results.E0.N5.B_rms_truth_kN` printed 3.18, new 3.181310
  - ok `R.results.E1.N5.B_rms_truth_kN` printed 3.00, new 2.997636
  - ok `R.results.E0.N5.KF_rms_truth_kN` printed 2.65, new 2.646622
  - ok `R.results.E1.N5.KF_rms_truth_kN` printed 2.24, new 2.239177
- Log lines whose verdict words differ: none
