# Code Explainability Protocol

> Sections 6 (end) to 17 added 2026-12-19, approved by Suhail; the earlier text ended inside section 6 since 2026-09-05.

## Purpose

This protocol defines how research code must be written, explained,
reviewed, modified, and validated in the `shovel-dynamics` project.

Research code is not treated as ordinary programming.

Code is part of the scientific method because it implements the
mathematics, physical assumptions, experimental design, and numerical
procedure used to obtain a research result.

Therefore:

> **No scientifically important code should be a black box to the
> researcher using it.**

The researcher must understand what the code does well enough to explain
and defend it in a thesis, presentation, paper, or viva.

---

# 1. Code must come after the scientific question

Before writing substantial research code, state:

### WHAT?

What calculation, experiment, diagnostic, or analysis is being performed?

### WHY?

Why is it scientifically necessary?

### ACHIEVEMENT?

What specific result will the code produce that helps answer the research
question?

The code should implement a previously understood scientific procedure.

---

# 2. Required explanation before code

Before providing a substantial code block, explain:

1. the scientific objective;
2. the physical quantities involved;
3. the mathematical relationship being implemented;
4. the inputs;
5. the outputs;
6. the algorithm;
7. the validation method;
8. the expected result.

Preferred structure:

**Purpose → Definitions → Physics → Mathematics → Algorithm → Code →
Validation → Interpretation**

---

# 3. Define every symbol before using it

Whenever a new mathematical symbol, variable, abbreviation, parameter,
or notation is introduced:

### First define it.

Then explain:

### Physical meaning

What does it represent physically or mathematically?

Then provide:

### Equation

Only after the definition and meaning are clear.

Then:

### Calculation

Show how the code evaluates it.

Then:

### Interpretation

Explain what the calculated value means.

Do not introduce unexplained symbols merely because they are familiar
from another field.

---

# 4. Respect project nomenclature

Before creating a new variable name or symbol:

1. check the project nomenclature;
2. reuse an existing definition where appropriate;
3. determine whether the proposed name conflicts with an existing meaning;
4. explicitly document a new name when necessary.

A variable must not silently acquire a different physical meaning.

For example, if the project distinguishes:

- `omega_traj` — mechanism trajectory angular frequency;
- `omega_F` — external-force angular frequency;

then code must preserve that distinction.

A generic variable such as `omega` must not be introduced in a way that
makes the two frequencies indistinguishable.

See:

`M2/experiments/00_design/M2_nomenclature.md`

---

# 5. Explain scientifically consequential lines

Not every line of programming syntax requires a detailed explanation.

However, every line that can change a scientific result must be explainable.

Examples include:

- assigning model parameters;
- changing trajectory amplitudes;
- changing excitation frequencies;
- changing force magnitude;
- changing force direction;
- changing force application station;
- selecting signals;
- differentiating signals;
- filtering;
- trimming;
- normalising;
- calculating sensitivities;
- calculating correlations;
- fitting regressions;
- calculating error metrics;
- setting solver parameters;
- reading model-workspace variables;
- saving experimental results.

For each such operation explain:

**What it does → Why it is required → Scientific consequence**

---

# 6. Never hide parameter changes inside code

If code changes an experimental parameter, identify it explicitly.

Example:

```matlab
mw.assignin('omega_traj', omega_value);
```

Every such assignment must:

1. be named, with its value or values, in the frozen spec;
2. be written to the run log as it happens, with the value actually assigned;
3. be read back from the model after assignment (section 7).

A parameter set in one place and silently changed later in the same script is a different experiment from the one the
spec describes.

---

# 7. Read back what the model actually used

Assigning a value does not prove that the model uses it.

After setting parameters and before the run, the script reads them back from where the solver will take them (model
workspace, block parameters, compiled values) and compares them with the spec. A mismatch stops the run.

Where possible, also show that each input reaches the block it is meant to drive: for example, a force component set to
zero must change the output when it is set non-zero. [MS02P02 rev2: `F0_x` existed in the model workspace but no block used
it, so no run before 2026-12-02 had applied a horizontal force. MS02P08B gates G0 (plant read-back) and G3 (wiring).]

---

# 8. Write constants from their source expression

A constant is written as the expression its source gives, not as a rounded number typed from it.

```matlab
b_q3 = 3800*pi/180;   % N m/(deg/s), source: <reference>; not 66.322512
```

A rounded literal is a hidden parameter change. [MS02P01 rev2: the saddle damping typed as 66.322512 instead of
3800*pi/180 set the whole M2 zero-force floor, 1.999550e-06 N m instead of 1.862645e-09 N m.]

---

# 9. Hash every input

The script records a hash of every input it reads: scripts, models, data files, parameter files.

New specs use the git blob hash (`git hash-object <file>`), which does not depend on line endings. An old spec keeps the
MD5 it was frozen with, with the platform on which it was computed. [P08B addendum smoke 1, 19 Dec: the frozen MD5 was of a
CRLF copy, the git file is LF; amendment 1, fccaad4.]

---

# 10. Check the repository and the code path before anything is written

The first scientific action of a run script is to check that:

1. the repository is clean on the frozen commit;
2. MATLAB runs the committed file and not a cached copy (`rehash`, `clear functions`, `which -all <name>`);
3. the working folder is an empty temporary folder.

No log, result or figure file is opened before these checks pass, because an output file written first makes the
repository dirty and the check fail, or hides a dirty state. [M1 closure attempt 1 (log opened before the clean check) and
attempt 2 (cached script copy); MS02P08B amendment 2, f433c76; Test2 with Save true always marks itself DIRTY.]

---

# 11. Record provenance automatically

The commit hash, clean flag, MATLAB version and update, model and input hashes, start time and platform are read by the
script at run time and written to the log and the result file. None of them is typed by hand. [MS02P06 noise-weighting
run: the time "22:55" in the .py and .mat is a hard-coded date string; the commit is of 23:56.]

---

# 12. Never overwrite an archived output

A script never writes to a file name that already exists in the repository. Output names carry the run stamp or the
revision, and the script stops if the target exists. [Test2: one fixed result name; the 18 November runs overwrote each
other.]

Results are saved as a v7 summary `.mat` that Python can read (`registry/tools/matflat.py`), plus a v7.3 file for long
signals when needed.

---

# 13. One authoritative implementation

Each calculation has one authoritative implementation, named in the spec. A second implementation in another language is
allowed only as an independent check: it is labelled as such, kept beside the result it checks, and its agreement or
disagreement is reported. [MS03 Test9 and several M4 scripts exist as both .m and .py; which one made the archive is
unknown. P07 rev2: the Python prototype was labelled and committed beside the result.]

---

# 14. A test's expected value comes from outside the code under test

An expected value in a test must come from an independent source: theory, a source paper, or a different implementation.
A value copied from the output of the code under test makes the test pass by construction and proves nothing.
[Python end-to-end harness, `test_tier1_features.py` TC-T1-F11-02: it asserts L_n = 2.80 m within 0.5 m, the value of the
18 November run it is meant to check, not a value from theory or a source.]

---

# 15. Plot code

A figure in a paper, thesis or deck is drawn by a committed plot script that:

1. reads only committed result files and runs no simulation;
2. writes to its log every value it plots, so the figure can be checked against `RESULTS.md`;
3. is listed with its figure in `registry/FIGURES.csv`.

A figure drawn by an uncommitted script is not evidence. [Old P03/P04 deck figures, audit of 3 Dec: drawn by matplotlib
scripts that were never committed.]

---

# 16. Changing code that a frozen spec uses

Code named in a frozen spec is not edited. A change needs either:

- an amendment: the smallest change, with its reason, in its own commit, recorded in the spec before the next run; or
- a new revision (`revK`) with its own spec.

Defects found in frozen code are listed, not silently fixed, when the run must use the code as committed.
[Test2 rev2: 11 script defects listed in SPEC.md, not fixed.]

---

# 17. Checklist before running or committing research code

- [ ] The scientific question, inputs, outputs and validation are stated before the code (sections 1 and 2).
- [ ] Every symbol is defined and matches the project nomenclature (sections 3 and 4).
- [ ] Every consequential line can be explained: what, why, consequence (section 5).
- [ ] Every parameter change is in the spec, logged and read back (sections 6 and 7).
- [ ] Constants are source expressions; inputs are hashed (sections 8 and 9).
- [ ] The clean, cached-copy and working-folder checks come before any output (section 10).
- [ ] Provenance is recorded by the script; no archived file can be overwritten (sections 11 and 12).
- [ ] One authoritative implementation; tests have independent expected values (sections 13 and 14).
- [ ] Figures come from committed plot scripts with value logs (section 15).
- [ ] Frozen code was not edited outside an amendment or a new revision (section 16).
