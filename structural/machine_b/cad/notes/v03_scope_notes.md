# WK-20 CAD v03 - evidence, scope and what was built

Written by Claude (AI) on 2026-11-25/26 for project MT-189. Build: `build_wk20_envelope.ps1 -ParamFile wk20_envelope_params_v03.json -Version v03 [-Mode motion] [-Brand SONU]` (in `structural/machine_b/cad/`).
Results and checks are in the generated reports: `models/v03_full_detail_parts/1_full_machine/WK20_full_machine_v03_checks.md` and `models/v03_full_detail_parts/2_motion_study/WK20_motion_study_v03_checks.md`.
File names were changed on 2026-11-26 to say what each file is (for example `WK20_lower_v03` became `WK20_lower_works_v03`, and `WK20_GA_v03` became `WK20_full_machine_v03`); see the README.

## Evidence gathered (field videos and the two WK-20 photos)

| Finding | Source | Use in v03 |
|-|-|-|
| 7 teeth on the lip with 6 lip shrouds between them | VID20261008125835.mp4, full-resolution front frame (one frame; confirm on site) | A_teeth_n = 7, six Lip_shroud bodies |
| Bail is a U-yoke pinned to both dipper side walls; hoist ropes end in a central equalizer block on the bail top | same frame | two bail side pins, U-yoke, equalizer and its pin (replaces the single through bail pin) |
| 4 red hoist rope lines bail-to-sheave (the front video resolved only 2); 2 ropes leave the hoist drum through the roof | site photo IMG20261008125059 (full resolution); VID20261009112105/112113/114026 | 4 hoist lines (2 per sheave), 2 back falls |
| Handle runs straight into the dipper's top-back; nothing crosses the dipper top | site photo IMG20261008125059; user review | pitch braces run from the handle top to the dipper's top-back corner (v02 ran them onto the top plate, over the bucket) |
| Cab is on the machine's right side (image left when the machine faces the camera) | front frame | +Z is the machine's right. v01/v02 called the +Z side "_L"; v03 body names follow the machine's own left and right |
| Raised rear house section; blue box at the gantry apex; about 4 suspension strands | photo 1 (left side view) | House_rear (over the counterweight), House_raised, Gantry_apex_box |
| Handle meets the dipper at its top-back | photo 1 (low resolution) | recorded only: moving the dipper would change the tooth-tip envelope, so it needs the OEM GA drawing |
| No clip shows propel or the dipper door opening | all 20 videos | propel and door motion are kinematic assumptions, labelled as such |
| Shoe count cannot be resolved from the photos | photo 1 crop | A_shoe_n = 40 per side (assumed) |

## How v03 is built: component parts + assemblies

- `models/v03_full_detail_parts/3_parts/`: component library (lower works, track shoe, drive tumbler, front idler, upper works, saddle blocks, dipper and handle, dipper door, ground). Each part file has a `.buildinfo` fingerprint of the parameters it read and the code that builds it; a part is rebuilt only when its fingerprint changes, otherwise it is opened from disk (`-Force` rebuilds all).
- `1_full_machine/WK20_full_machine_v03.SLDASM` (static mode): the components assembled at the design pose; all checks, interference, STEP, A1 drawing/PDF and the report run on this assembly. It replaces the single 288-body part of the first v03 builds.
- `2_motion_study/WK20_motion_study_v03.SLDASM` (motion mode): the same component files plus the ground; dig-swing-dump cycle, propel, belts, door.
- Every build first closes the documents earlier builds left open and closes its part windows at the end (SolidWorks had been warning about too many open documents).

## What v03 adds (G_detail = 3; v01 and v02 build exactly as before)

1. **Crawler belts as individual shoes**: 40 shoes per side on the stadium pitch line, trapezoid profile with a grouser, one track pin per joint; one shoe centred on each end, so the OEM 10170 mm length holds. Lugged drive tumbler (rear), holed idler (front).
2. **Propel and belt motion** (motion model): fixed ground plate with checker tiles; lower works on it with a planar mate. Straight travel, a pivot turn about the left crawler, and back. Exact differential-drive kinematics from the two belt advances; shoes follow the belt path (ground-run shoes do not slide), tumblers and idlers turn by belt advance / pitch radius. The lower works carries a closed belt-path sketch on each crawler (hidden in the assemblies) for the **Chain Component Pattern** method of the tank-track tutorial the user supplied (https://youtu.be/jhDZmDTO6tw). Creating that pattern through the API did not work in SolidWorks 2026: `ChainPatternFeatureData.Path` rejects an array of sketch segments, and with the sketch feature, a contour or one segment `CreateFeature` returns nothing; the build then keeps the 40 scripted shoes per crawler. It can be applied by hand in the saved motion assembly: keep one shoe per crawler, Insert > Component Pattern > Chain Pattern, Distance, path = `Belt_path_right`/`_left` in WK20_lower_v03, path link = the shoe's `Pitch_axis`, alignment plane = its Front Plane, 40 instances at the shoe pitch (548.8 mm), Allow dynamic movement.
3. **Dipper structure**: open-backed tube (top plate with back header, floor, side plates); lip; 7 adapters + tooth points + lateral retaining pins; 6 lip shrouds + 2 corner shrouds; door hinged at the top of the back opening (2 hinge pins, 2 coaxial snubbers) with latch; handle-to-dipper lugs and 2 pins; pitch braces from the handle top to the dipper's top-back corner, with 4 end pins; U-yoke bail on 2 side pins; equalizer with its pin (hoist rope anchor, 4 hoist lines); trip rope from the latch to the boom.
4. **Door motion**: opens to A_door_open at the dump key frame, closes on the way back to the face; trip rope re-lengthened every frame.
5. **Other details**: trailing cable at the carbody rear (V: 300 m, 6.6 kV, 6-core); stowed boarding ladder under the right walkway; house carried over the counterweight; raised rear section; blue gantry apex box.
6. **Materials**: one SolidWorks library material per body (stand-ins for the real material classes; table in the static report). Mass is not reported because house, boom and similar parts are solid envelopes.
7. **Schedules in the report**: pins, ropes and cables counted in the model; bolted joints listed by location with counts marked unknown (none invented).
8. **Branding**: name plate with raised letters "SONU" on the right-hand house wall; Author property, drawing note and reports carry the name (`-Brand` changes it).

## SolidWorks API notes

- Per-body material (SolidWorks 2026): `Body2.SetMaterialProperty(configName, db, name)` returns "no error" in every case, but the material is stored only if the part is saved, `db` is the registered full path from `SldWorks.GetMaterialDatabases()`, and the body is **selected** at the time of the call. `""` as the configuration gives error 5. The build sets a part default first, then every body, and reads them all back as a check.
- Speed: about 2-3 s per body on a 300-feature part with graphics on; about 0.5 s with `ModelView.EnableGraphicsUpdate` and `FeatureManager.EnableFeatureTree` off.
- Sketch text for the name plate extrudes only without bold; character spacing 100 (normal) keeps the letters apart (10 overlapped them into one body).
- `SldWorks.GetDocuments()` can return a stale handle for a document closed a moment earlier (RPC_E_DISCONNECTED); the clean-up skips such handles and retries.
- Other references the user suggested: the P&H 4100XPC 360-degree video (Markos3D, commercial model) was used for topology only (door hangs from the top of the back at dump); no sizes taken (Audit Rule V28). The Sketchfab ripping tool was not used (it bypasses creators' download controls).
