# R0 comparison

Made by `compare_R0.py` at HEAD `fc7f672`; archive and spec read from commit `811cc66`; new files from `reproduction/R0_2026b_M1M2/out`. Every field of every file: `fields.csv` (13339 rows).

| Experiment | C0 complete | C1 structure | C2 registry | C3 signals | C4 script verdicts | Reproduced | Bit-identical |
|---|---|---|---|---|---|---|---|
| M1-CLOSE | PASS | PASS | PASS | PASS | FAIL | NO | no |
| MS02P01-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P02-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P02-rev3 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P03-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |
| MS02P04-rev2 | PASS | PASS | PASS | PASS | PASS | yes | no |

## M1-CLOSE

- C4 FAIL: S.pass.A is false
- C2 R001 PASS: S.Izz_B = 125803.58017979271 (archived 125803.58017980347; registry 125803.6 +/- 0.126)
- C2 R002 PASS: S.errD[4] = 0.03625777783507855 (archived 0.03625777783495976; registry 0.0363 +/- 0.000363)
- C3: 1 signals compared; closest to its bound: M1_closure_summary.mat S.t_grid max |diff| 0.000000e+00 (bound 1.000e-09)
- Log lines whose PASS/FAIL words differ from the archived log:
  - line 8: 'A  N=365 RMSE 1.3516e-06 Nm / 8.1639e-11 N | m 54300.000000 c -1.32000000 Izz 287900.0000 ' -> 'A  N=365 RMSE 1.3516e-06 Nm / 8.2262e-11 N | m 54300.000000 c -1.32000000 Izz 287900.0000 '
  - line 12: 'SUMMARY G2 PASS | A PASS | B PASS | C PASS | D PASS' -> 'SUMMARY G2 PASS | A FAIL | B PASS | C PASS | D PASS'

## MS02P01-rev2

- C2 R003 PASS: S.floorA[1] = 1.9995495676994324e-06, archived 1.9995495676994324e-06, |diff| 0.000e+00 <= 4.790e-08 (1e-14 x peak tau3 4.79e+06); registered check passes
- C2 R004 PASS: S.floorB[1] = 1.862645149230957e-09 <= 1e-8 N m; archived 1.862645149230957e-09; registered check passes
- Class X (compares with an R2025b file; reported only): A1=PASS
- C3: 42 signals compared; closest to its bound: MS02P01_rev2_A.mat R.sig.e_f4 max |diff| 2.328306e-10 (bound 6.278e-09)
- Log: same PASS/FAIL words on every line as the archived log

## MS02P02-rev2

- C2 R005 PASS: S.D2_oneMinusR2 = 0.9249137897600582 (archived 0.9249137897600582; registry 0.925 +/- 0.000925)
- C2 R006 PASS: S.pass: 5/5 true; class X reported: A1=False
- Class X (compares with an R2025b file; reported only): A1=FAIL
- C3: 105 signals compared; closest to its bound: MS02P02_rev2_D.mat R.sig.e_f4 max |diff| 2.328306e-10 (bound 6.228e-09)
- Log lines whose PASS/FAIL words differ from the archived log:
  - line 15: 'A  q3 intercept  -2.4637584443e-07  archive -2.4637584443e-07  PASS' -> 'A  q3 intercept  -2.4638322929e-07  archive -2.4637584443e-07  FAIL'
  - line 16: 'A  q3 oneMinusR2 7.6733893735e-24  archive 7.6733893735e-24  PASS' -> 'A  q3 oneMinusR2 7.6734204473e-24  archive 7.6733893735e-24  FAIL'
  - line 18: 'A  q3 NRMSE_pct  9.7065911730e-11  archive 9.7065911730e-11  PASS' -> 'A  q3 NRMSE_pct  9.7066050941e-11  archive 9.7065911730e-11  FAIL'
  - line 19: 'A  d4 slope      -1.0000000000e+00  archive -1.0000000000e+00  PASS' -> 'A  d4 slope      -1.0000000000e+00  archive -1.0000000000e+00  FAIL'
  - line 20: 'A  d4 intercept  4.7672565903e-11  archive 4.7672565903e-11  PASS' -> 'A  d4 intercept  4.9707707909e-11  archive 4.7672565903e-11  FAIL'
  - line 21: 'A  d4 oneMinusR2 1.8528855528e-30  archive 1.8528855528e-30  PASS' -> 'A  d4 oneMinusR2 1.6306726536e-30  archive 1.8528855528e-30  FAIL'
  - line 23: 'A  d4 NRMSE_pct  5.0687316989e-14  archive 5.0687316989e-14  PASS' -> 'A  d4 NRMSE_pct  5.1465215825e-14  archive 5.0687316989e-14  FAIL'
  - line 24: 'A1 -> PASS' -> 'A1 -> FAIL'
  - line 31: 'SUMMARY G1 PASS G2 PASS | A1 PASS B1 PASS Bp1 PASS C1 PASS D1 PASS D2 PASS' -> 'SUMMARY G1 PASS G2 PASS | A1 FAIL B1 PASS Bp1 PASS C1 PASS D1 PASS D2 PASS'

## MS02P02-rev3

- C2 R007 PASS: S.pass: 4/4 true; class X reported: P1=False
- C2 R008 PASS: S.G1: 1/1 true
- C2 R009 PASS: S.G2: 1/1 true
- C2 R010 PASS: '7c99be744b15e2f9f86d36b738dddcfbebe34784'
- Class X (compares with an R2025b file; reported only): P1=FAIL
- C3: 189 signals compared; closest to its bound: MS02P02_rev3_E1.mat R.sig.e_f4 max |diff| 2.910383e-10 (bound 6.265e-09)
- Log lines whose PASS/FAIL words differ from the archived log:
  - line 15: 'P1 E0 vs rev2/MS02P02_rev2_D.mat: max diff [0 0 0 0 0 0 0 0] (tau3_meas e_tau3 f4_meas e_f' -> 'P1 E0 vs rev2/MS02P02_rev2_D.mat: max diff [1.63e-09 1.63e-09 2.33e-10 2.33e-10 0 0 0 0] ('
  - line 53: 'SUMMARY G1 PASS G2 PASS | P1 PASS | P2 PASS | P3 PASS | P4 PASS | P5 PASS' -> 'SUMMARY G1 PASS G2 PASS | P1 FAIL | P2 PASS | P3 PASS | P4 PASS | P5 PASS'

## MS02P03-rev2

- C2 R011 PASS: S.ORIG.maxErr_q3[1] = 1.999447704292834e-06, archived 1.999447704292834e-06, |diff| 0.000e+00 <= 4.788e-08 (1e-14 x peak tau3 4.788e+06); registered check passes
- C2 R012 PASS: S.FXY_XY.maxErr_q3[6] = 7.916241884231567e-09 <= 1e-8 N m; archived 7.916241884231567e-09; registered check passes
- C2 R013 PASS: S.pass: 7/7 true; class X reported: P1=False, P6=True
- Class X (compares with an R2025b file; reported only): P1=FAIL, P6=PASS
- C3: 504 signals compared; closest to its bound: MS02P03_rev2_FXY_XY_1000kN.mat R.sig.e_tau3 max |diff| 7.450581e-09 (bound 5.581e-08)
- Log lines whose PASS/FAIL words differ from the archived log:
  - line 30: 'P1    10 kN vs archive M2_03_10kN: signals and q3 slope/intercept/1-R2/max err identical -' -> 'P1    10 kN vs archive M2_03_10kN: signals and q3 slope/intercept/1-R2/max err identical -'
  - line 31: 'P1    50 kN vs archive M2_03_50kN: signals and q3 slope/intercept/1-R2/max err identical -' -> 'P1    50 kN vs archive M2_03_50kN: signals and q3 slope/intercept/1-R2/max err identical -'
  - line 32: 'P1   100 kN vs archive M2_03_100kN: signals and q3 slope/intercept/1-R2/max err identical ' -> 'P1   100 kN vs archive M2_03_100kN: signals and q3 slope/intercept/1-R2/max err identical '
  - line 33: 'P1   200 kN vs archive M2_03_200kN: signals and q3 slope/intercept/1-R2/max err identical ' -> 'P1   200 kN vs archive M2_03_200kN: signals and q3 slope/intercept/1-R2/max err identical '
  - line 34: 'P1   500 kN vs archive M2_03_500kN: signals and q3 slope/intercept/1-R2/max err identical ' -> 'P1   500 kN vs archive M2_03_500kN: signals and q3 slope/intercept/1-R2/max err identical '
  - line 35: 'P1  1000 kN vs archive M2_03_1000kN: signals and q3 slope/intercept/1-R2/max err identical' -> 'P1  1000 kN vs archive M2_03_1000kN: signals and q3 slope/intercept/1-R2/max err identical'
  - line 75: 'SUMMARY G1 PASS G2 PASS | P1 PASS | P2 PASS | P4 PASS | P3 PASS | P5 PASS | P6 PASS | P7 P' -> 'SUMMARY G1 PASS G2 PASS | P1 FAIL | P2 PASS | P4 PASS | P3 PASS | P5 PASS | P6 PASS | P7 P'

## MS02P04-rev2

- C2 R014 PASS: S.ORIG_W.periods(5).R_dyn = 18.633176974583836 (archived 18.633176974583836; registry 18.633 +/- 0.0005)
- C2 R015 PASS: S.ORIG_N.periods(5).R_dyn = 18.661737451841955 (archived 18.661737451841955; registry 18.662 +/- 0.0005)
- C2 R016 PASS: S.ORIG_W.periods(1).one_minus_r_full = 0.21002003343296327 (archived 0.21002003343296327; registry 0.21 +/- 5e-05)
- C2 R017 PASS: S.ORIG_W.periods(5).one_minus_r_full = 0.0007745808473231808 (archived 0.0007745808473229587; registry 0.0007746 +/- 7.75e-07)
- C2 R018 PASS: S.pass: 10/10 true; class X reported: P1=False, P2=True
- Class X (compares with an R2025b file; reported only): P1=FAIL, P2=PASS
- C3: 840 signals compared; closest to its bound: MS02P04_rev2_FXY_XY_N_w0p700.mat R.sig.e_f4 max |diff| 2.328306e-10 (bound 4.464e-09)
- Log lines whose PASS/FAIL words differ from the archived log:
  - line 46: 'P1 WIDE 0.314 vs archive M2_04_w0.314: signals and q3 metrics identical -> PASS' -> 'P1 WIDE 0.314 vs archive M2_04_w0.314: signals and q3 metrics identical -> FAIL'
  - line 47: 'P1 WIDE 0.500 vs archive M2_04_w0.500: signals and q3 metrics identical -> PASS' -> 'P1 WIDE 0.500 vs archive M2_04_w0.500: signals and q3 metrics identical -> FAIL'
  - line 48: 'P1 WIDE 0.700 vs archive M2_04_w0.700: signals and q3 metrics identical -> PASS' -> 'P1 WIDE 0.700 vs archive M2_04_w0.700: signals and q3 metrics identical -> FAIL'
  - line 49: 'P1 WIDE 1.000 vs archive M2_04_w1.000: signals and q3 metrics identical -> PASS' -> 'P1 WIDE 1.000 vs archive M2_04_w1.000: signals and q3 metrics identical -> FAIL'
  - line 50: 'P1 WIDE 1.360 vs archive M2_04_w1.360: signals and q3 metrics identical -> PASS' -> 'P1 WIDE 1.360 vs archive M2_04_w1.360: signals and q3 metrics identical -> FAIL'
  - line 51: 'P1 NARROW 0.314 vs archive M2_04n_w0.314: signals and q3 metrics identical -> PASS' -> 'P1 NARROW 0.314 vs archive M2_04n_w0.314: signals and q3 metrics identical -> FAIL'
  - line 52: 'P1 NARROW 0.500 vs archive M2_04n_w0.500: signals and q3 metrics identical -> PASS' -> 'P1 NARROW 0.500 vs archive M2_04n_w0.500: signals and q3 metrics identical -> FAIL'
  - line 53: 'P1 NARROW 0.700 vs archive M2_04n_w0.700: signals and q3 metrics identical -> PASS' -> 'P1 NARROW 0.700 vs archive M2_04n_w0.700: signals and q3 metrics identical -> FAIL'
  - line 54: 'P1 NARROW 1.000 vs archive M2_04n_w1.000: signals and q3 metrics identical -> PASS' -> 'P1 NARROW 1.000 vs archive M2_04n_w1.000: signals and q3 metrics identical -> FAIL'
  - line 55: 'P1 NARROW 1.360 vs archive M2_04n_w1.360: signals and q3 metrics identical -> PASS' -> 'P1 NARROW 1.360 vs archive M2_04n_w1.360: signals and q3 metrics identical -> FAIL'
  - line 154: 'SUMMARY G1 PASS G2 PASS | P1 PASS | P2 PASS | P3 PASS | P4_W PASS | P5_W PASS | P4_N PASS ' -> 'SUMMARY G1 PASS G2 PASS | P1 FAIL | P2 PASS | P3 PASS | P4_W PASS | P5_W PASS | P4_N PASS '
