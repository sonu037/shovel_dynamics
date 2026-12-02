# CHANGELOG — ShovelSimulator.slx

One entry per model version. The authoritative .slx is the one flagged
(AUTHORITATIVE); old versions live in git history. Deviation 2026-07-15:
superseded file copies are temporarily kept in the working tree under a
no-delete policy; archive pass deferred.

## 2026-12-02 — M1 audit decisions (no model changed; MD5s unchanged)
- M1 model ShovelSimulatorr2025b.slx: MD5 6d413436914c49c679a0817ab24cda59.
  M1C model ShovelSimulatorr2025b_M1C.slx: MD5 bb18f3b07a06b3697d110ff5c8c6f626
  (= M1 + Coulomb friction blocks; solver ode15s).
- Name: the rename to ShovelSimulator.slx planned in v5 is **dropped** (user
  decision 2A). ShovelSimulatorr2025b.slx stays the name; it is cited in every
  run record, the closure run and the papers. ShovelSimulator.slx stays the
  pre-wiring v4 file.
- FourDOFShovelSimulator.slx (+ .slx.r2024a): from the user's intern
  (user, 2026-12-02); file metadata: creator Mritunjoy Hazra, created
  2026-07-02. Not used by M1. Kept unchanged. It still holds the v1
  dipper values (90,300 kg, COM 8.344 m, Izz 839,000).
- Boom Base (in every version since the first): mass 135,000 kg, COM
  [8 0 0] m, MoI [0 0 2,500,000] kg m² (Custom). **No source found** (repo
  text, Word/PowerPoint/LaTeX files, research log, doubt register, WK-20
  tech spec, EKATWA report). Present in the original model (creator Mritunjoy
  Hazra, created 2026-06-10, before git tracking). 135,000 kg most likely
  copies the WK-20 counterweight (135 t, OEM spec); 8 m and 2.5e6 are
  unsourced. **No effect on M1**: the body is welded to World; setting it to
  1 kg / [0 0 0] / [1 1 1] changes no estimate or RMSE (bit-identical;
  M1/experiments/2026-12-02_boombase_check/). Must be sourced before the boom
  moves (swing, M6).

## v5 — 2026-07-15 — sensed-acceleration wiring restored (AUTHORITATIVE: ShovelSimulatorr2025b.slx)
- AUTHORITATIVE MODEL = ShovelSimulatorr2025b.slx (name kept per no-delete
  policy; canonical rename to ShovelSimulator.slx deferred — MUST happen
  before any M2 edit begins).
- Defect found and fixed this date: To Workspace block was named q_3ddot
  (missing underscore) → script silently fell back to gradient() on the
  revolute. Renamed to q_3_ddot.
- Wiring verified: q_3_ddot + d_4_ddot SENSED, R² = 1.000000 both equations,
  blind ID exact (validate_and_identify v5.1, self-describing results).
- ShovelSimulator.slx in this folder = PRE-WIRING version, kept unchanged.
- Stray copies preserved per no-delete policy: scripts/ShovelSimulator_1_.slx
  (typo-era Downloads copy), model/FourDOFShovelSimulator.slx (+.slx.r2024a
  autosave; origin to be documented by owner — see research log 2026-07-15
  open questions).

## v4 — 2026-07-06 — planar geometry made consistent
- Rigid Transform1 rotation: reverted to None (superseded by gravity tilt).
- Middle Rigid Transform (the 1.5 m one): rotation StandardAxis +Y 90°
  → prismatic slide axis made RADIAL (was axial along the spin axis).
- Dipper Handle: COM [0 0 −2.82] (moved onto slide axis);
  MomentsOfInertia [287900 0 0] (moved to the axis parallel to spin).
- Mechanism Configuration: gravity [0 −9.80665 0] — in-plane
  ("tilt gravity, not the mechanism" — standard planar-model practice).
- Net lever arm: r = 1.5 + d4 − 2.82 = d4 − 1.32.
- Post-v4 wiring (2026-07-07): revolute 'b' → q_3_ddot, prismatic 'a' →
  d_4_ddot (each via PS-Simulink → To Workspace). Stop time 30 s.
- Validation state: BOTH equations R² = 1.000000 with sensed accelerations.
- LIMITATION to remember: planar trick valid only while the subsystem is
  planar; the 4-DOF extension with swing needs genuine 3-D frames.

## v3 — 2026-07-06 — Rasuli Table II parameters adopted
- Dipper mass 90,300 → 54,300 kg; COM −5 → −2.82 m; Izz 839,000 → 287,900.
- Reason: old values traced to NO source (checked Frimpong 2004/06/08 and all
  project docs — absent); Table II values are published and citable.
- Superseded the same day by v4 (geometry was still wrong).

## v2 — 2026-07-06 — friction + excitation fixes ("withFriction")
- Revolute DampingCoefficient: 0 → 66.322512 N·m/(deg/s) (= 3,800 N·m·s/rad).
  (First patch used 5.934 = 340×π/180 from a MISREAD of Table II; corrected.)
- Prismatic DampingCoefficient: 0 → 1,473 N/(m/s) (same correction history).
- Sine Wave1 (d4) amplitude 0.25 → 2 m — fixed regressor ill-conditioning
  (cond(Y) scaled ~1e4–1e5 → ~85).
- Rigid Transform1 rotation StandardAxis +X 90° added (partial axis fix —
  fixed gravity coupling into the revolute but left the slide axial;
  fully superseded by v4).

## v1 — original — as first built
- 2-DOF chain: World → Boom Base → Revolute (Rz) → Rigid Transform
  [1.5 0 0] → Prismatic (Pz) → Dipper Handle.
- Dipper: 90,300 kg, COM [−5 0 0], Izz 839,000 (provenance unknown).
- Gravity [0 0 −9.80665]; both joint axes on Simscape default Z
  → spin axis vertical (the root geometry bug), slide axial.
- Sine inputs: q3 45°±15°, d4 8.75±0.25 m, both ω = π/10; stop 10 s;
  solver VariableStepAuto.
