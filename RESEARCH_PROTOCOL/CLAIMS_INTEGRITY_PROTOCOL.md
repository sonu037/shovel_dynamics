# Claims Integrity Protocol

> Sections 9 (end) to 19 added 2026-12-19, approved by Suhail; the earlier text ended inside section 9 since 2026-09-05.

## Purpose

`claims.md` is the scientific claim ledger for the `shovel-dynamics`
project.

It is not a general notes file.

A claim may eventually appear in:

- the thesis;
- a research paper;
- a presentation;
- an experiment conclusion;
- a literature review;
- a design decision;
- a future research direction.

Therefore, changing a claim can change the scientific record.

This protocol prevents accidental strengthening, weakening, deletion,
duplication, or misattribution of scientific claims.

---

# 1. Core principle

> **Never change a scientific claim merely because it looks wrong,
> redundant, outdated, or inconvenient. First establish what the existing
> claim means, where it came from, and what evidence supports it.**

The correct workflow is:

**Source → Evidence → Existing claim → Git history → Proposed change →
Diff → Review → Commit**

---

# 2. Every claim must have provenance

For every important claim, identify where it came from.

Possible provenance includes:

- published paper;
- equation;
- table;
- figure;
- experimental artifact;
- MATLAB result;
- Simulink model;
- independent calculation;
- previous milestone;
- project design decision.

A claim without identifiable provenance should not silently be treated as
verified.

---

# 3. Distinguish source fact from project interpretation

A source may report one physical quantity while the project uses another
quantity derived from it.

These must remain separate.

For example:

### Source fact

A paper reports a crowd velocity and crowd acceleration.

### Project interpretation

The project may use those values as a reference for trajectory design.

### Incorrect transformation

The project must not relabel an unrelated source quantity as a machine
stroke or coordinate merely because the numerical range appears useful.

The original physical meaning must always be preserved.

---

# 4. Literature claims require exact verification

When a claim comes from a paper, verify:

1. paper identity;
2. machine/system;
3. section/table/equation/figure;
4. reported quantity;
5. units;
6. operating condition;
7. whether the value is measured, calculated, assumed, or optimised;
8. whether it applies to the same machine/model;
9. whether the project is using it as a fact, reference, or design choice.

Do not transfer a quantity from one physical definition to another without
explicit justification.

---

# 5. Numerical claims require artifact provenance

For a computational claim, identify:

- experiment identifier;
- code;
- model;
- parameter values;
- relevant trajectory;
- excitation;
- saved artifact;
- calculation used to obtain the reported value.

Where possible, a reader should be able to reproduce the claim from the
repository.

---

# 6. Claim strength must match evidence

A useful status vocabulary is:

| Status | Meaning |
|---|---|
| **V — verified** | Directly supported by checked evidence |
| **D — diagnostic** | A measured diagnostic result, not necessarily a validated scientific conclusion |
| **H — hypothesis** | A proposition being tested |
| **I — interpretation** | An interpretation of evidence |
| **C — corrected** | Previous wording was scientifically incorrect and has been corrected |
| **U — unverified** | Evidence has not yet been adequately checked |

Do not promote a claim from diagnostic to verified merely because the
result looks convincing.

---

# 7. Correlation claims require special caution

A correlation is evidence of statistical association between two quantities.

It does not automatically prove:

- causality;
- independence;
- physical equivalence;
- identifiability;
- model correctness.

When recording a correlation claim, identify:

- the two quantities;
- their definitions;
- preprocessing;
- whether means were removed;
- the correlation method;
- trajectory;
- experimental conditions;
- interpretation;
- limitation.

A statement such as "high correlation proves non-identifiability" is too
strong unless the experimental design and theoretical argument support
that conclusion.

---

# 8. Existing claims must be checked before editing

Before editing an existing claim:

### Step 1 — Locate it

Find the exact row or passage.

### Step 2 — Understand it

Determine exactly what it currently claims.

### Step 3 — Find its evidence

Locate the source, artifact, equation, or previous result.

### Step 4 — Check Git history

Determine whether the claim is already committed.

Use Git history to answer:

> Was this claim already intentionally recorded?

Do not infer the answer from the current working-tree diff alone.

---

# 9. Git history and working-tree state are different

A file can appear in:

```text
git diff
git status
```

and still be committed: the working copy differs from the last commit, but an earlier version of the claim may already
be in history. Equally, a clean `git status` does not prove that the file on disk is the committed blob: line-ending
conversion, for example, can leave a CRLF working copy that Git reports as unchanged.

Therefore, to learn the history of a claim, ask Git directly:

```text
git log -p -S"<number or phrase>" -- claims.md
git blame claims.md
git show <commit>:claims.md
```

Use the committed version as the record. Use the working copy only as a proposal.

---

# 10. Annotate; never delete

A claim row is never deleted, shortened or rewritten in place, even when it is wrong.

A correction is added to the existing row as a dated note:

```text
*[Correction YYYY-MM-DD: what was wrong, what is right, and the evidence (file, commit, audit finding).]*
```

The original wording stays readable, so a reader can see what was believed, when, and why it changed.

---

# 11. Superseding a claim

When a new run replaces an old result:

1. add a new row for the new result, with its own evidence;
2. set the status of the old row to **SUPERSEDED -> see <new row>**, with the reason;
3. keep the old value and evidence in the old row;
4. never copy an old number into the new row unless the new run reproduced it.

A superseded value must not be quoted in a paper, thesis or presentation.

A status may change only together with the evidence for the change. Changing a status to PASS while keeping an old value
and old evidence is not allowed. [MS02P08-TD row: commit 581d494 set PASS on the Rev-1 value; corrected 2026-11-18.]

---

# 12. Evidence class and the word "validation"

Every numerical claim states its evidence class:

| Class | Meaning |
|---|---|
| **VER-MM** | The same equations generate and estimate the data (model-matched code check) |
| **VER-IND** | An independently integrated plant of the same model class |
| **VAL-SIM** | An independent plant of higher fidelity |
| **VAL-FIELD** | Real machine data |

Only VAL-SIM and VAL-FIELD may be called validation. A VER-MM result is quoted only as a code check, never as evidence
that the method works on a machine. [Master plan, 19 Dec 2026; audit of 3 Dec, finding 9: MS02P08-TD Rev 1 was a code check.]

---

# 13. Numbers come from archived files, not from memory or logs typed by hand

A number enters `claims.md` only when:

1. it is read from a committed result file (`.mat`, log or receipt) by a committed script or by `registry/tools/find_value.py`;
2. the result file came from a run of a frozen spec on a clean commit, or the row says otherwise;
3. the number has a `registry/RESULTS.json` entry naming the file and field;
4. `registry/tools/check_registry.py` passes.

Rounding in the claim must match the stored value. A number printed in a chat, a command window or an AI summary is not
a source. [Study notebook synthesis (AI-written) gives a boom length of 21.5 m; the OEM figure is 15.5 m.]

---

# 14. Criteria are fixed before the result is seen

Acceptance criteria, predictions and targets are written in the frozen spec before the run.

If a criterion is found to be wrong after the run, the result is still reported against the original criterion, and the
correction is recorded as a finding with its reason. A target revised after the run is labelled as revised after the run.
[MS04P01: target revised after the run.]

---

# 15. Failed predictions and negative results stay in the ledger

A failed prediction is recorded as failed, with the measured value, in the same row format as a passed one.

A failed or stopped run is kept with its log and listed in `registry/RUNS.csv`. It is not rerun with changed settings
unless a new frozen spec, with a scientific reason, says so. [M1 closure attempts 1 and 2; Test2 log 215547 FAIL;
MS04-IND1 dirty reruns 182422 and 182450, kept and marked not quotable.]

---

# 16. Placeholder and unsourced values

A parameter value without a source is a placeholder. A claim that depends on it says so in the row, and the value is
never described as machine data. [Boom Base mass, COM and inertia: unsourced placeholders, claims row of 2026-12-02.]

A sourced value, once recorded with its source, is not re-decided in later sessions. It changes only when a better source
is found, through a dated correction under section 10.

---

# 17. Claims from AI assistants and external files

An AI assistant may draft a claim, never establish one.

Before any externally produced file (an AI summary, a report, a spreadsheet, a slide) is used as evidence:

1. a provenance line goes into `research_log.md`: what it is, who or what made it, when, from which inputs;
2. every number taken from it is traced back to a committed result or a cited source;
3. if it cannot be traced, the claim is **U — unverified**.

---

# 18. When claims change

`claims.md` changes in the **record** step of an experiment, in the same commit as its `RESULTS.md`, its
`registry/RESULTS.json` entries and its research log entry, so that the claim, the evidence and the index never disagree.

The commit message names the experiment and what the claim now says. Push only when explicitly authorized.

---

# 19. Checklist before committing a claims change

- [ ] The existing row was located, read and its Git history checked (sections 8 and 9).
- [ ] Nothing was deleted; corrections are dated notes (section 10).
- [ ] Superseded rows point to their replacement (section 11).
- [ ] The evidence class is stated and "validation" is used only for VAL-SIM or VAL-FIELD (section 12).
- [ ] Every number is in `registry/RESULTS.json` and the registry check passes (section 13).
- [ ] Criteria are the frozen ones; failures are reported as failures (sections 14 and 15).
- [ ] Placeholders and external sources are labelled (sections 16 and 17).
- [ ] The staged diff was read line by line before the commit.
