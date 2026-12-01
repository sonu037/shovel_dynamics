# WK-20 (Machine B) CAD model

SolidWorks model of the TZ WK-20 electric rope shovel (Machine B). It is built entirely by one script from parameter files.

Written by Claude (AI) for project MT-189, 2026-11-25 to 2026-11-26.

**Not for publication.** Many dimensions are still A-tagged placeholders (see below).

## Why this folder is under structural/

The `structural/` notice tells AI assistants not to write or run code there until Suhail lifts it in writing.

On 2026-11-26 Suhail was asked where the CAD should live. The answer, given in the Claude Code chat, was "structural/machine_b/cad (lift for this)".

- That lift covers **only this folder** (`structural/machine_b/cad/`).
- Everything else under `structural/` is still off limits.

## Layout

| Path | What it holds |
|---|---|
| `build_wk20_envelope.ps1` | The build script (SolidWorks API through C# compiled by PowerShell). |
| `params/` | One JSON file per version: `wk20_envelope_params.json` (v01), `_v02.json`, `_v03.json`. Every number is tagged V / D / A / P; each file's `_about` explains the tags. |
| `notes/` | `WK20_CAD_MEGA_PROMPT.md` (original brief), `v02_realism_findings.md`, `v03_scope_notes.md` (evidence, structure, API notes, manual chain-pattern steps), `v04_scope_notes.md` (v04 steps and evidence), `v04_electrical_system_and_audit.md` (WK-20 electrical system from the NCL spec and nameplates; dimension, material and mass audit for stress analysis). |
| `report/` | The PDFs for the supervisor: `WK20_CAD_full_report_v03.pdf` (full write-up) and `WK20_CAD_pictures_v03.pdf` (pictures and drawings only). Also the scripts that make them: `render_ga_views.ps1` (pictures into `report/img/`), `make_cad_report.py` and `make_cad_images_pdf.py` (LaTeX to PDF). For v04 step 3: `render_drive_views.ps1` (machinery pictures with the roof and walls hidden) and `make_drive_diagrams.py` (one-line power diagram and control diagram). For the v04 dipper, bail, hoist ropes, coal pile and boom foot: `render_v04_dipper_boom_views.ps1` (close-ups into `report/img/v04_*`). `audit_connections.ps1` checks which bodies touch, rest or float. |
| `models/` | All SolidWorks models, one folder per version (details below). |
| `mass/` | Mass budget without NCL data: `export_bodies.ps1` (volume, area and centre of every body of the full-machine assembly, read-only, into `wk20_v04_bodies.csv`), `mass_budget.py` (priors per group, Monte Carlo constrained by the 779 t working weight, no tipping and the 13 deg gradient; writes `mass_budget.md` and `.json`). `mass_properties_v05.py`: the v05 masses, centres and inertias to use (handle + dipper, payload, boom). Findings in `notes/mass_budget_notes.md`. |
| `fit/` | `fit_front_end.ps1`: least-squares fit of the front-end A values (shipper shaft position, handle and crowd limits, dipper pitch) to the six OEM working ranges, using the build script's own geometry; it writes `front_end_fit.md` and `.json`. `photo_check_shipper.py`: rough check of the shipper shaft position from site photo IMG20261008125059; `video_check_dipper.py`: what the site videos show of the dipper. Findings in `notes/front_end_fit_notes.md`; literature behind the later variants in `notes/literature_wk_series.md`. |

### What is in models/

Each version folder has the same three numbered folders:

| Folder | What it holds | Open this |
|---|---|---|
| `1_full_machine/` | The whole machine at the design pose, plus its `.STEP`, `_drawing.SLDDRW` / `_drawing.PDF`, `_picture.png` and `_checks.md` (checks, materials, pins). | `WK20_full_machine_<ver>` |
| `2_motion_study/` | The motion assembly with its rope parts, `_keyframes.png` and `_checks.md`. | `WK20_motion_study_<ver>.SLDASM` |
| `3_parts/` | The separate component parts used by the assemblies. | any part |

The version folders are:
- **`v05_front_end_fit/` (latest).** v04 with the front end fitted to the OEM working ranges (`notes/front_end_fit_notes.md`, variant N1):
  - the shipper shaft sits 6502 mm along the boom (v04: 5500 mm);
  - the handle limits are -51.2..+22.9 deg and the crowd 4200..8900 mm (now parameters `A_q3_min/max`, `A_d4_min/max`);
  - the crowd gearcase moved with the shaft.
  - Results: full machine 59/59 checks, 0 unintended overlaps; motion study 173 frames, 0 collisions, all checks passed.
  - Working ranges against the spec: digging radius -0.36 m, cut height -0.58 m, dump radius +0.16 m, dump height +0.83 m, dig depth met; the floor-level radius is reported, not fitted.
  - The CAD materials are still for geometry only. The masses to use are in `mass/mass_properties_v05.md`.
  - Build: `-ParamFile wk20_envelope_params_v05.json -Version v05` (add `-Mode motion` for the motion study).
- `v04_machinery_details/`.
  - Fixed so far: rope files keep their real length, and the rope checks are measured on the built rope bodies.
  - Added so far:
    - an open stair with a landing beside the cab, handrails, a gate in the roof railing and a cab door;
    - pins and bolts at the joints (160 bolt heads, 10 keeper plates, 12 new pins);
    - drives and electrical inside a hollow house: the hoist drum with 2 motors and brakes, 2 swing drives with pinions on the rack, the crowd motor, 2 propel motors, collector rings, drive cabinets, transformers and switchgear. Motor counts come from M1; every position is assumed;
    - hoist ropes wrapped over spoked, grooved sheaves; each rope is one body from the drum, over the sheave, to the bail equalizer;
    - the handle carried on shipper pinions, with saddle sleeves per Rasuli 2013 (CAD only; M1 not yet changed);
    - connections for parts that floated or only rested, from `report/audit_connections.ps1`: bearing plates, roller brackets and shafts, caliper posts, a crowd motor cradle, and bolted base flanges;
    - a dipper trip latch bar and catch, released in the motion study before the door opens;
    - a one-way access route on the cab side: ladder, walkway, stair, landing, cab door;
    - joints as on the real machine: hoist rope dead wraps and clamps on the drum, a motor-driven trip winch and guide sheave under the boom, a bell crank on the door that pulls the latch bar, door and latch limit mates, bolts on resting parts;
    - a shaped dipper hanging below the handle, with a door over the whole rear opening. The handle, dipper and pitch braces are separate parts joined by pins; the braces hold the dipper 22.1° nose-up (CAD only; M1 not yet changed);
    - adjustable pitch braces (a rod sliding in a tube with an adjuster sleeve): changing the brace length turns the dipper about the handle pins;
    - the bail as its own part, free on its side pins, so it hangs in line with the hoist rope;
    - the boom as a hollow box girder with a forked foot: each eye is pinned in double shear between two clevis lugs welded into the revolving frame;
    - a rope-driven dig and dump in the motion study: each frame is set by hoist rope length and crowd, and the handle angle is solved from the rope. One pass through an assumed coal muck pile (40°, with loose lumps) digs about 17 m³, and the door dumps it into a generic haul truck.
  - See `notes/v04_scope_notes.md`. Its front end is fitted in v05.
- `v03_full_detail_parts/`. The full machine is an assembly (`.SLDASM`) of the parts in `3_parts/`. Its motion study adds propel with moving belts and the dipper door. Known fault: its rope files are 1 m stubs when reopened (fixed in v04).
- `v02_shape_details/` (older). The full machine is one part (`.SLDPRT`) with shape details.
- `v01_simple_envelope/` (oldest). The full machine is one simple envelope part.

The v03 parts in `3_parts/`:

| File | What it is |
|---|---|
| `WK20_lower_works_v03` | Carbody, crawler frames, rollers, swing rack, propel gearcases |
| `WK20_track_shoe_v03` | One track shoe with its pin (used 80 times) |
| `WK20_crawler_drive_tumbler_v03` | Rear drive tumbler (used twice) |
| `WK20_crawler_front_idler_v03` | Front idler (used twice) |
| `WK20_upper_works_house_boom_v03` | Deck, house, cab, counterweight, gantry, boom, sheaves, walkways, name plate |
| `WK20_saddle_blocks_v03` | Saddle blocks on the shipper shaft |
| `WK20_dipper_and_handle_v03` | Handle, dipper, teeth, shrouds, bail, pins |
| `WK20_dipper_door_v03` | Dipper door and latch |
| `WK20_ground_v03` | Ground plane (motion study only) |

Each part (v03 and later) has a `<part>.SLDPRT.buildinfo` fingerprint: a hash of the parameters the part reads and of the code that builds it. A part whose fingerprint is unchanged is opened from disk instead of being sketched again. A new version first looks in the earlier version folders and copies an identical part (same fingerprint) instead of rebuilding it.

The rope parts have the assembly in their name, for example `WK20_hoist_ropes_full_machine_v03` and `WK20_hoist_ropes_motion_v03`. SolidWorks cannot open two files with the same name at once, so the two copies need different names.

## How to build

Run from this folder, with SolidWorks 2026 installed. The script starts SolidWorks or reuses an open session.

```powershell
powershell -ExecutionPolicy Bypass -File .\build_wk20_envelope.ps1 -ParamFile wk20_envelope_params_v04.json -Version v04
```

```powershell
powershell -ExecutionPolicy Bypass -File .\build_wk20_envelope.ps1 -ParamFile wk20_envelope_params_v04.json -Version v04 -Mode motion
```

Options:
- `-Brand <text>`: name plate on the house (default `SONU`; `''` for none).
- `-Force`: rebuild every part.
- `-PauseMs`: pause between steps, for watching the build.
- `-OutDir`: build somewhere else, for example a scratch folder.

v01 and v02 build the same way with their own parameter files and `-Version v01` / `v02`.

To rebuild the two PDFs:
1. Build the full machine (the first command above).
2. Run `powershell -File report\render_ga_views.ps1`.
3. Run `python report\make_cad_report.py` for the full report. This needs pdflatex (MiKTeX).
4. Run `python report\make_cad_images_pdf.py` for the pictures-only PDF.

## Ground rules followed

- **Audit Rule V28 (zero borrowing).** No dimension comes from P&H, Bucyrus or Cat documents. Those machines were used for topology only.
- **Sources.** Shape evidence comes from the project's own site photos and field video. The report and notes cite these by file name only; no pictures of people or of the site are included.
- **A values.** Every A value is a placeholder until the TZ GA drawing and parts book are available. Envelope numbers in the reports compare the model against the TYHI list. They are not validated dimensions.
- **Provenance.** Every file here was written or generated by Claude (AI) in this session series. See `research_log.md` entries dated 2026-11-25 and 2026-11-26.
