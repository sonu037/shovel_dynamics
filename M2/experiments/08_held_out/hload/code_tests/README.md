# Code checks of `run_MS02_HLOAD.m` before the first MATLAB run (21 Dec 2026)

Done in the cloud, without MATLAB (SPEC.md section 13). They check the arithmetic of the run script,
not Simulink: `load_system`, `sim`, block parameters and the builder can only be checked by the build
step and the smoke check on MATLAB Online.

| File | What it does |
|---|---|
| `extract_local_functions.py` | Copies each local function of `M2/scripts/run_MS02_HLOAD.m`, unchanged, into `./fns/` |
| `export_sig.py` | Runs the closed loop of `../hload_predict.py` (whole 65 s) for the six runs and saves the signals in the field names of the run script to `./sig.mat` |
| `test_eval.m` | Calls the run script's `local_evaluate`, `local_equivalence`, `local_check_predictions`, `local_check_addendum` and `local_check_loadfree` on those signals |
| `test_neg.m` | Three faults that must fail: F_x logged with the wrong sign; saddle torque 0.1 % high; copy differing from the baseline by 1e-5 in q3 |
| `test_eval_output.txt`, `test_neg_output.txt` | Their output (GNU Octave 8.4.0; Python 3 with numpy 2.5.5, scipy 1.18.1) |

How to repeat (scratch folder outside the repository; `<repo>` is the repository root):

    python3 <repo>/M2/experiments/08_held_out/hload/code_tests/extract_local_functions.py <repo>
    python -I <repo>/M2/experiments/08_held_out/hload/code_tests/export_sig.py <repo>
    cp <repo>/M2/experiments/08_held_out/hload/code_tests/test_*.m .
    octave-cli test_eval.m
    octave-cli test_neg.m

Results: in `test_eval_output.txt` every gate the signals allow (G1 to G4, H1 with the signals compared
with themselves) passes, and P1 to P5 pass (P3 maximum difference 0.00000 kN, P4 spreads 0.00017 and
0.00007 kN, P5 0.00004 kN). In `test_neg_output.txt` the wrong-sign F_x fails G4, P1, P2 and P3
(143.6 kN); the 0.1 % torque error fails G4, P1, P2 and P3 (0.354 kN); the 1e-5 copy difference fails H1.
G1 and G3 pass by construction here (the exported "logged" force is the commanded sine and the
Coulomb split is computed, not simulated), so these two gates are not tested by this check.
