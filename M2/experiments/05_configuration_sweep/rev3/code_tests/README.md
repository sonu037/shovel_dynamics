# Code tests of the rev3 change (21 Dec 2026, cloud, GNU Octave 8.4)

The rev3 script changes one block of `run_MS02P05_configuration.m`: acceptance (a). That block needs
no Simulink once its two `recover_load` results exist, so Octave can run its exact text on saved
results. `run_tests.sh` cuts the block out of `M2/scripts/run_MS02P05_rev3.m` (and the committed block
out of the script at `15d918e`), replaces `recover_load` and `local_run` with stubs that return saved
results, and runs it. Command (repository root; Python with numpy, scipy, h5py):

    PY=/path/to/python sh M2/experiments/05_configuration_sweep/rev3/code_tests/run_tests.sh

Inputs (all read from git or the repository, exported to Octave-readable v7 files in a temporary folder
by `export_v7.py`): the R2025b file `M2_100kN_0p1111Hz_sp1p50.mat`; the 18 Nov read-back and control
files (`d28d698`); MS02P02-rev2 case A as archived (R2025b) and as written by the R0 batch on R2026b
(`reproduction/R0_2026b_M1M2/out/MS02P02-rev2/MS02P02_rev2_A.mat`).

## `test_a.m`: the rev3 block (output `test_a_output.txt`)

| Scenario | Baseline (reference) | Read-back | Expected (a) | Result |
|---|---|---|---|---|
| S1 what rev3 should see on R2026b | R0 P02 rev2 A (R2026b) | the same | PASS; signals identical; R2025b file differs in 2 digits | as expected |
| S2 the lab PC on R2025b | archived P02 rev2 A | 18 Nov read-back | PASS; identical to the R2025b file too | as expected |
| S3 negative: references from two platforms | R0 P02 rev2 A (R2026b) | 18 Nov read-back (R2025b) | FAIL | as expected |
| S4 negative: control run equal to the read-back | R0 P02 rev2 A | the same | FAIL (control must differ) | as expected |

## `test_a_committed.m`: the committed block (output `test_a_committed_output.txt`)

The committed (a) block, given the R2026b result of the same simulation as its read-back, prints
`DIFFERENT` for q3 1 − R² (7.673389e-24 → 7.673420e-24) and d4 1 − R² (1.852886e-30 → 1.630673e-30),
then `(a) -> FAIL` and `Spot checks are not run.` Given the 18 Nov read-back it passes. This is the
evidence for audit finding P05-10 and for the rev3 change.

What these tests cannot check: anything that needs Simulink (loading the two models together, the
baseline run itself, the spot runs). The smoke run on MATLAB Online covers those (SPEC.md section 8).
