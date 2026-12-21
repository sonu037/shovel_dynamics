# compare_R0.py tests, 2026-12-19 (cloud, Python 3.13.18, numpy 2.5.5, h5py 3.16.0)

## Test 1: the archive against itself (--self-test)

Run as `python3 -I compare_R0.py --commit <commit of this folder> --self-test`, with the archived files used as the new files. Every field of every file is compared (13339 rows in `fields.csv`).

| Experiment | C0 complete | C1 structure | C2 registry | C3 signals | C4 script verdicts | Reproduced | Bit-identical |
|---|---|---|---|---|---|---|---|
| M1-CLOSE | PASS | PASS | PASS | PASS | PASS | yes | yes |
| MS02P01-rev2 | PASS | PASS | PASS | PASS | PASS | yes | yes |
| MS02P02-rev2 | PASS | PASS | PASS | PASS | PASS | yes | yes |
| MS02P02-rev3 | PASS | PASS | PASS | PASS | PASS | yes | yes |
| MS02P03-rev2 | PASS | PASS | PASS | PASS | PASS | yes | yes |
| MS02P04-rev2 | PASS | PASS | PASS | PASS | PASS | yes | yes |

### M1-CLOSE

- C2 R001 PASS: S.Izz_B = 125803.58017980347 (archived 125803.58017980347; registry 125803.6 +/- 0.126)
- C2 R002 PASS: S.errD[4] = 0.03625777783495976 (archived 0.03625777783495976; registry 0.0363 +/- 0.000363)
- C3: 1 signals compared; closest to its bound: M1_closure_summary.mat S.t_grid max |diff| 0.000000e+00 (bound 1.000e-09)
- Log: same PASS/FAIL words on every line as the archived log

### MS02P01-rev2

- C2 R003 PASS: S.floorA[1] = 1.9995495676994324e-06, archived 1.9995495676994324e-06, |diff| 0.000e+00 <= 4.790e-08 (1e-14 x peak tau3 4.79e+06); registered check passes
- C2 R004 PASS: S.floorB[1] = 1.862645149230957e-09 <= 1e-8 N m; archived 1.862645149230957e-09; registered check passes
- Class X (compares with an R2025b file; reported only): A1=PASS
- C3: 42 signals compared; closest to its bound: MS02P01_rev2_A.mat R.sig.Fx max |diff| 0.000000e+00 (bound 0.000e+00)
- Log: same PASS/FAIL words on every line as the archived log

### MS02P02-rev2

- C2 R005 PASS: S.D2_oneMinusR2 = 0.9249137897600582 (archived 0.9249137897600582; registry 0.925 +/- 0.000925)
- C2 R006 PASS: S.pass: 5/5 true; class X reported: A1=True
- Class X (compares with an R2025b file; reported only): A1=PASS
- C3: 105 signals compared; closest to its bound: MS02P02_rev2_A.mat R.sig.Fx max |diff| 0.000000e+00 (bound 0.000e+00)
- Log: same PASS/FAIL words on every line as the archived log

### MS02P02-rev3

- C2 R007 PASS: S.pass: 4/4 true; class X reported: P1=True
- C2 R008 PASS: S.G1: 1/1 true
- C2 R009 PASS: S.G2: 1/1 true
- C2 R010 PASS: '7c99be744b15e2f9f86d36b738dddcfbebe34784'
- Class X (compares with an R2025b file; reported only): P1=PASS
- C3: 189 signals compared; closest to its bound: MS02P02_rev3_E0.mat R.sig.Fx max |diff| 0.000000e+00 (bound 1.000e-04)
- Log: same PASS/FAIL words on every line as the archived log

### MS02P03-rev2

- C2 R011 PASS: S.ORIG.maxErr_q3[1] = 1.999447704292834e-06, archived 1.999447704292834e-06, |diff| 0.000e+00 <= 4.788e-08 (1e-14 x peak tau3 4.788e+06); registered check passes
- C2 R012 PASS: S.FXY_XY.maxErr_q3[6] = 7.916241884231567e-09 <= 1e-8 N m; archived 7.916241884231567e-09; registered check passes
- C2 R013 PASS: S.pass: 7/7 true; class X reported: P1=True, P6=True
- Class X (compares with an R2025b file; reported only): P1=PASS, P6=PASS
- C3: 504 signals compared; closest to its bound: MS02P03_rev2_ED_1000kN.mat R.sig.Fx max |diff| 0.000000e+00 (bound 0.000e+00)
- Log: same PASS/FAIL words on every line as the archived log

### MS02P04-rev2

- C2 R014 PASS: S.ORIG_W.periods(5).R_dyn = 18.633176974583836 (archived 18.633176974583836; registry 18.633 +/- 0.0005)
- C2 R015 PASS: S.ORIG_N.periods(5).R_dyn = 18.661737451841955 (archived 18.661737451841955; registry 18.662 +/- 0.0005)
- C2 R016 PASS: S.ORIG_W.periods(1).one_minus_r_full = 0.21002003343296327 (archived 0.21002003343296327; registry 0.21 +/- 5e-05)
- C2 R017 PASS: S.ORIG_W.periods(5).one_minus_r_full = 0.0007745808473229587 (archived 0.0007745808473229587; registry 0.0007746 +/- 7.75e-07)
- C2 R018 PASS: S.pass: 10/10 true; class X reported: P1=True, P2=True
- Class X (compares with an R2025b file; reported only): P1=PASS, P2=PASS
- C3: 840 signals compared; closest to its bound: MS02P04_rev2_ED_N_w0p314.mat R.sig.Fx max |diff| 0.000000e+00 (bound 0.000e+00)
- Log: same PASS/FAIL words on every line as the archived log


## Test 2: a pair known to be identical (P02 rev3 P1: rev3 E0 equals rev2 D)

```
R.sig.Fx                                      f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.000e-04 C3       ok 1
R.sig.Fy                                      f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.000e-04 C3       ok 1
R.sig.Qd4_pred                                f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.414e-04 C3       ok 1
R.sig.Qq3_pred                                f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.457e-04 C3       ok 1
R.sig.d4                                      f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.075e-08 C3       ok 1
R.sig.d4d                                     f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  6.282e-10 C3       ok 1
R.sig.d4dd                                    f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.623e-09 C3       ok 1
R.sig.e_f4                                    f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  6.228e-09 C3       ok 1
R.sig.e_tau3                                  f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.790e-08 C3       ok 1
R.sig.f4_meas                                 f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  6.228e-04 C3       ok 1
R.sig.f4_model                                f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  6.278e-04 C3       ok 1
R.sig.q3                                      f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.047e-09 C3       ok 1
R.sig.q3d                                     f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  8.223e-11 C3       ok 1
R.sig.q3dd                                    f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  6.051e-10 C3       ok 1
R.sig.r                                       f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  9.430e-09 C3       ok 1
R.sig.ref3                                    f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.457e-04 C3       ok 1
R.sig.ref4                                    f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.414e-04 C3       ok 1
R.sig.s                                       f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.225e-08 C3       ok 1
R.sig.tau3_meas                               f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.790e-03 C3       ok 1
R.sig.tau3_model                              f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  4.790e-03 C3       ok 1
R.t                                           f   (3001, 1)  exact 1 max|d|  0.000000e+00 bound  1.000e-12 C3       ok 1
C3: PASS
bit-identical: False
```

Every R.sig channel and R.t: exact 1. C1 lists only fields that exist in rev3 alone and the case/model names, as expected.

## Test 3: planted errors in a copy of MS02P03_rev2_ORIG_100kN.mat

tau3_meas +2e-9 x peak at one sample (bound 1e-9 x peak); e_tau3 +1e-7 N m at one sample (bound 1e-14 x peak tau3 = 4.8e-8); q3 +1e-14 x peak (within bound); R.case first letter changed.

```
R.case                                        str            exact 0 max|d|               bound            C1       ok 0
R.sig.e_tau3                                  f   (3001, 1)  exact 0 max|d|  1.000008e-07 bound  4.765e-08 C3       ok 0
R.sig.q3                                      f   (3001, 1)  exact 0 max|d|  1.043610e-14 bound  1.047e-09 C3       ok 1
R.sig.tau3_meas                               f   (3001, 1)  exact 0 max|d|  9.530078e-03 bound  4.765e-03 C3       ok 0
C1: ["new.mat: string R.case differs: 'MS02P03_rev2_ORIG_100kN' -> 'XS02P03_rev2_ORIG_100kN'"]
C3: ['new.mat: R.sig.e_tau3 max |diff| 1.000e-07 > bound 4.765e-08', 'new.mat: R.sig.tau3_meas max |diff| 9.530e-03 > bound 4.765e-03']
bit-identical: False
```

All three planted errors are caught; the planted change inside its bound is accepted and marked not exact.

## Test 4: a planted change in the recorded run commit (copy of MS02P03_rev2_ORIG_100kN.mat)

The driver runs each script at the archived run's commit, so the commit each script records must
come out equal. `commit` is therefore not a volatile string, and a changed commit is a C1 failure.
First character of `R.run.commit` changed from 3 to 0:

```
R.run.commit                                  str            exact 0 max|d|               bound            C1       ok 0
C1: ["new.mat: string R.run.commit differs: '34eacb2297ec2891dd444c6976d7e5182c4ddaac' -> '04eacb2297ec2891dd444c6976d7e5182c4ddaac'"]
C3: PASS
```

Caught. Every other field of the copy compared exact.

## Test 5 (amendment 3, 21 Dec 2026): a text field that is empty in one file

`R.prov.host` is `'DESKTOP-SO0ECD5'` in the archived M2 files and empty on MATLAB Online; `matflat` reads an
empty text of a v7.3 file as an empty numeric array, and the frozen `compare_flat` stopped on it (SPEC.md
section 17). After the change, the self-test output (`summary.md`, `fields.csv`, printed lines) is byte for byte
the same as before. Cases on made-up fields (`compare_flat(a, b, 'T.mat')`; rows are field, gate, ok, exact):

```
U1 volatile host str vs empty -> ([('R.prov.host', 'volatile', 1, 0)], [], True)
U2 volatile host empty vs str -> ([('R.prov.host', 'volatile', 1, 0)], [], True)
U3 non-volatile str vs empty -> ([('R.commit', 'C1', 0, 0)], ["T.mat: string R.commit differs: 'abc' -> ''"], False)
U4 non-volatile str vs number -> ([('R.commit', 'C1', 0, 0)], ['T.mat: R.commit is a string in one file and a number in the other'], False)
U5 volatile str vs number -> ([('R.prov.host', 'C1', 0, 0)], ['T.mat: R.prov.host is a string in one file and a number in the other'], False)
U6 strings equal (unchanged path) -> ([('R.commit', 'C1', 1, 1)], [], True)
U7 numbers (unchanged path) -> ([('R.x', 'reported', 1, 0)], [], False)
```

The volatile text is accepted as intended, every other mismatch of kind is a C1 failure, and the unchanged
paths behave as before.
