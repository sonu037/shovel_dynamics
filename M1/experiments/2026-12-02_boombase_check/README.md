# Boom Base sensitivity check (2026-12-02)

**Question.** The M1 model's Boom Base body has mass 135,000 kg, COM [8 0 0] m
and moments of inertia [0 0 2,500,000] kg m² (Custom). No document gives a
source for these values. Do they affect any M1 result?

**Expected.** No. The Boom Base is welded to the World frame (chain
World → Boom Base → Revolute → Rigid Transform → Prismatic → Dipper Handle),
so it does not move, and the joint torque and force are sensed between the
Boom Base and the Dipper Handle.

**Run.** `boombase_sensitivity.m`, in the user's MATLAB R2025b desktop
through the job runner (job 030, 18:37, 2026-12-02), at commit 1c6699f.
The working tree had one uncommitted change (`research_log.md`, text only);
no script or model differed from 1c6699f. The model was changed **in
memory only** and closed without saving.

1. M1 as committed (MD5 6d413436914c49c679a0817ab24cda59), `validate_and_identify` Variant "M1".
2. Same, with the Boom Base set to mass 1 kg, COM [0 0 0], inertia [1 1 1].

**Result** (`boombase_sensitivity_log.txt`, last lines):

| | as committed | Boom Base changed | difference |
|---|---|---|---|
| m [kg] | 54300 | 54300 | 0 |
| c [m] | −1.32 | −1.32 | 0 |
| Izz [kg m²] | 287900 | 287900 | 0 |
| fv3 [N m s/rad] | 3800.000024 | 3800.000024 | 0 |
| fc3 [N m] | 1.11e-11 | 1.11e-11 | 0 |
| forward RMSE, saddle [N m] | 1.351579e-06 | 1.351579e-06 | 0 |
| forward RMSE, crowd [N] | 8.163867e-11 | 8.163867e-11 | 0 |

Output times identical. **The Boom Base values have no effect on any M1
result.** They are placeholders from the original model (built by Mritunjoy
Hazra, created 2026-06-10, before git tracking); 135,000 kg most likely
copies the WK-20 OEM counterweight (135 t); COM 8 m and Izz 2.5e6 have no
source. They will matter only when the boom moves (swing, M6) and must be
sourced before then.

**Status.** Check run (not a frozen-spec run). The script has the worktree
path written in; change `repo` on line 2 to rerun elsewhere.
