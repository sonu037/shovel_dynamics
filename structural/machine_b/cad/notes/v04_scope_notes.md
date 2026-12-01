# WK-20 CAD v04 - scope, evidence and what was built

Written by Claude (AI) on 2026-11-26 for project MT-189.

Build from `structural/machine_b/cad/`:

```
build_wk20_envelope.ps1 -ParamFile wk20_envelope_params_v04.json -Version v04 [-Mode motion]
```

Output folder: `models/v04_machinery_details/`. v03 stays unchanged in `models/v03_full_detail_parts/`.

## Plan for v04 (agreed with the user, 2026-11-26)

1. **Rope fix, stairs, landing and gate.** Done; see below.
2. **Pins and bolts at the joints.** Done; see step 2 below. Bolt sizes and counts are A values until the TZ parts book is available.
3. **Drives and electrical.** Built; see step 3 below. Model motors, gearcases, hoist drum, swing pinions, collector rings, transformer and cabinets. Add a one-line power diagram and a control diagram to the report.
   - Motor counts and powers are V values from the M1 parameters and the 9 October nameplate photos.
   - Positions are A values.
4. **Motor-driven motion.** Each joint is driven from its motor through its gear ratio. The front end is driven by hoist rope length and crowd, as on the real machine, instead of setting the handle angle directly.
5. **Real dipper detail.** Search WK-20 sources first. Use other rope shovels for topology only (V28).

## Step 1 findings (user review, 2026-11-26)

| Finding | Cause | v04 fix |
|-|-|-|
| Hoist ropes too short when the saved model is opened (1 m stubs above the equalizer); trip rope also a stub | Each rope part was saved at its first 1000 mm length. The pose length was set only in memory, and saving the assembly does not save modified parts. Pictures taken during the build looked right because SolidWorks still held the new length. | Rope parts are saved after the pose sets their length (full machine and motion study; also in the v01/v02 motion builder). |
| The check "Hoist rope tangent to sheave" passed anyway | It compared a formula with itself and never looked at the rope bodies. | New checks measured on the built bodies: hoist ropes found, length vs tangent length, lower end at the equalizer pin, upper end on the sheave circle, tangency, and trip rope ends. The saved rope files are also reopened from disk and their length is checked. The old check now runs only for v01/v02 and is labelled "computed". |
| The stair to the cab ended at a closed roof railing, with no landing ("no deck, grills closed") | The roof railing ran the full length; the stair was one solid block. | Open stair: two stringers and 14 grating treads. It reaches a landing (2 m) beside the cab, with a handrail along the stair and railings round the landing. The roof railing stops at the stair top, leaving a gate about 800 mm wide onto the roof. A cab door opens onto the landing. Switch: `G_stair_landing = 1`; all sizes are A values. |

## Sources

- **User review of the v03 model**, 2026-11-26 (the rope and stair findings above).
- **Two generic rope-shovel drawings the user shared in chat, 2026-11-26.** Used for topology and names only; no dimensions taken (Audit Rule V28).
  - NCL schematic citing S.P. Mathur and N.K. Singh, *Coal Mining and Management*: gantry compression and tension members, boom-point equalizer, dipper trip assembly, swing roller circle and swing gear, propel machinery, machinery deck.
  - A labelled motion drawing (swing, hoist, crowd, propel). It shows the stair climbing from the deck walkway to a platform at the upper level, with an opening in the railing.
- **An ANSYS transient front-end model** (boom, handle, dipper with joints and forces), also shared by the user. It is a later use for the STEP export, not a CAD input.

## Unchanged parts carried over between versions

A new version starts from the earlier versions' parts. When a part's fingerprint (parameters read plus building code) matches an earlier version's part, the file is copied and renamed instead of being rebuilt.

In this step, 7 of the 8 full-machine parts came over from v03 unchanged. Only the upper works (stairs, landing, door) was rebuilt.

## Step 2: pins and bolts at the joints (switch `G_pins_bolts = 1`)

No source we hold gives WK-20 bolt sizes or counts, or pin sizes beyond the ones already modelled. Every value below is an A value placed at the real joint. Replace them from the TZ parts book when it is available.

- **Bolts:**
  - Modelled as hexagon heads standing on the face they clamp: across flats 1.5 d, height 0.62 d, close to ISO 4014.
  - Shanks, nuts and holes are not modelled, so bolts never cut into other bodies.

### Added, by part

| Part | Item | Count | Size (A) | Where |
|-|-|-|-|-|
| Lower works | Ring gear (swing rack) bolts | 48 | M36 | one ring on the rack flange, mid-way across it |
| Lower works | Roller path bolts | 36 | M30 | carbody top, radius 1650, inside the roller circle |
| Lower works | Crawler mounting pads | 2 | 4000 x 800 mm | carbody side face to crawler frame inner face, between the belt runs |
| Lower works | Crawler frame bolts | 24 | M48 | 2 rows of 6 on each frame's outer face, into the pad |
| Lower works | Propel gearcase cover bolts | 16 | M30 | ring of 8 on each gearcase's inner end |
| Lower works | Tumbler and idler axles | 4 | 350 mm | the wheels turn on these |
| Upper works | Sheave shaft (boom point pin) | 1 | 300 mm | through both sheaves and the cheek plates |
| Upper works | Sheave shaft keeper plates and bolts | 2 + 8 | M24 | on the cheek plates' outer faces |
| Upper works | Boom foot lugs | 2 | 600 mm long | on the deck, either side of the boom; the foot pin runs through them |
| Upper works | Boom foot keeper plates and bolts | 2 + 8 | M24 | on the lugs, kept clear of the deck |
| Upper works | Gantry foot pins | 4 | 220 mm | compression and tension members, 400 mm above the roof |
| Upper works | Suspension rope pins | 3 | 200 mm | one across the gantry top; one per side at the boom point, outboard of the sheaves |
| Dipper and handle | Keeper plates and bolts | 6 + 20 | M24 | equalizer pin (2 bolts per plate), bail side pins and handle pins (4 per plate) |

Totals: 160 bolt heads, 10 keeper plates and 12 new pins.

### Problems found by the interference check and fixed

1. **A single suspension pin across the boom point ran through both sheaves (9.4 litres each).** The strands end 960 mm from the sheave centre, inside the 1085 mm sheave radius. Fixed with one short pin per side, outboard of the sheaves, as the ropes are bracketed on real machines.
2. **The handle-pin keeper plates poked 10 mm into the back of the dipper.** The plate's half size is now capped at the pin's distance from the dipper back minus 10 mm.

### Cost

- Changing the materials table and the colour table changes every part's fingerprint, so all 8 parts were rebuilt once.
- After that, the fix build rebuilt only the upper works and the dipper-and-handle part; the other 6 were reused.

## Step 3: drives and electrical (switch `G_drives = 1`)

### What the photos and videos show (checked 2026-11-27)

I looked at every machinery photo named in `reference/media_asset_utilization_plan.md` and at still frames from the videos. Several captions in that plan do not match the pictures:

| File | Plan says | Picture shows |
|-|-|-|
| IMG20261008113831-113841 | hoist winch: drum, gearbox, twin 600 kW motors | the IIT KGP logging set-up on the floor beside grey louvred drive cabinets |
| IMG20261008115639-115730 | swing bull gear, swing motor mounts | current clamps on cables in a cabinet terminal area |
| IMG20261009111046 | SIMATIC S7-300 PLC rack | two temperature and humidity controllers below a transformer plate |
| IMG20261009111054 | PLC rack, PROFIBUS connectors | another view of the transformer plate |
| VID20261009112113 (frames at 20, 60 and 90 s) | drum, ropes, motors | the hoist drum behind a guard; **two ropes rise from it through a slot in the roof** with guide bars; a large disc beside the drum; a **small winch drum with a thinner rope** to one side |
| VID20261009104340 (frame at 10 s) | - | power modules in a cabinet with terminal labels and warning stickers |

So the only layout evidence is the drum video: drum inside the house, the ropes leaving upward through the roof, a big disc next to it, and a small winch nearby. The swing, crowd and propel machinery are not in any photo.

The auxiliary transformer plate (IMG20261009111026-111030) reads: Hainan Jinpan, cast-resin dry type, **three windings**: primary 6600 V, 300 kVA, 26.2 A; secondary 690 V, 50 kVA, 41.8 A; tertiary 415 V, 250 kVA, 347 A; made 2016. M1 records it as 6600 / 415 V only; the 690 V winding is new.

The S120 drive modules, the DC-link values and the S7-300 PLC are in M1, but I could not confirm them from the photos checked here. The diagrams tag them "M1".

### Built (all positions and sizes A; counts V from M1)

| Item | Count | Where |
|-|-|-|
| House as walls and a roof | 1 + 1 | 100 mm walls, 150 mm roof; opening in the roof where the hoist back falls pass (computed from the rope line plus 150 mm) |
| Hoist drum | 1 | across the house at x = -2000, y = 5300; pitch diameter 1970 (M1 R_drum, a Table II prior); flanges, stub shafts, pedestal |
| Hoist gearcase | 1 | on the machine-left end of the drum, reaching back to the motors |
| Hoist motors with disc brakes | 2 | behind the drum on a plinth, axes across the house; disc and U-caliper on each free end |
| Hoist back falls | 2 | now start on the drum's pitch circle, tangent to it and to the sheave, and pass through the roof opening |
| Dipper trip winch (drum and motor) | 1 + 1 | beside the hoist drum (small winch in the drum video) |
| Swing drives | 2 | vertical motor on a planetary gearcase, shaft down through a hole in the deck to a pinion; the pinion is drawn as its root cylinder at the meshing distance, 15 mm clear of the rack tooth tips |
| Collector rings | 6 | on the swing axis, from the pintle top up through a hole in the deck into a housing that turns with the house |
| Drive cabinets | 8 | line-up on the machine-right wall |
| Auxiliary transformer, main drive transformer, 6.6 kV switchgear | 1 each | machine-left wall. The main transformer and switchgear are needed for 690 V drives but were not photographed |
| Crowd motor | 1 | on the crowd gearcase on the boom |
| Propel motors | 2 | inboard of each propel gearcase, on an adapter clear of the cover bolts |

### Problems found by the first build and fixed

1. **The two hoist brake discs overlapped (2.7 litres).** The 1300 mm discs sat on motors only 1200 mm apart. The motor spacing `A_hmotor_pitch` is now 1450 mm.
2. **The crowd motor touched its gearcase along a line**, which leaves a numerical sliver in the interference check. It now sits 5 mm clear.
3. **Colours on cast parts (a fault since v03).** Bodies with Cast Carbon Steel or Gray Cast Iron lost their colour when the part was saved, because those materials carry a textured appearance. Affected: red sheaves, the yellow counterweight, the black crowd gearcase, track shoes, tumblers and idlers, and the new gearcases and motors; all showed light grey. The colour is now also set on every face, which survives saving; tested on the saved upper part before the rebuild. Because the colour code is shared, every part rebuilt once.

### Ropes over the sheaves (user review 2026-11-27; switch `G_rope_wrap = 1`)

The user saw 4 hoist rope lines in front of the sheaves but only 2 behind, and ropes that ran into solid sheave discs. Photo IMG20261008125059, read at full resolution, shows two red **spoked** sheaves, each carrying **two ropes side by side**. More red lines run back towards the house, partly hidden by the boom.

- **Back falls:** 4 instead of 2, one per front line, in the same groove at lat ±130 and ±270.
- **Sheaves:** spoked pulleys with a rim, one groove per rope (3 mm clear all round), flanges, a web with 8 lightening holes, and a hub bored for the sheave shaft.
- **Sheave diameter:** the OEM clearances (top 16.00 m, front 15.46 m) are to the outside of the sheave. So the 2.17 m sheave diameter is the flange diameter, and the ropes run on a 2050 mm pitch circle, `A_sheave_flange_h` = 60 mm inside it. The first build had used 2170 mm as the pitch and failed both clearance checks by 60 mm.
- **Rope wrap:** each hoist rope part now has its origin at the front tangent point. It is a straight run back to the equalizer plus a revolve over the top of its groove, ending where its back fall starts. The pose drives both the length and the wrap angle.
- **New measured checks:** the straight run is tangent to the sheave (from the bail end face), the wrap ends on the pitch circle, and the wrap meets its back fall. All gaps are 0; the full machine passes 47/47.

### Connection audit (user question 2026-11-27: "is any component only sitting on another without a proper connection?")

`report/audit_connections.ps1` opens the full machine read-only. It asks SolidWorks' interference check, with touching faces counted, about every pair of bodies within 1 mm: 958 pairs among 552 bodies. The report is `models/v04_machinery_details/1_full_machine/WK20_full_machine_v04_connections.md`. Findings:

- **Floating** (touching nothing in their own part):
  - the propel gearcases with their motors and cover bolts (150 mm from the crawler frame; the tumbler axle stops 90 mm short);
  - all 14 bottom rollers (20 mm below the frame, no shafts or brackets);
  - the 4 wheel axles (the crawler frame stops short of the wheel centres);
  - the crowd motor (5 mm above its gearcase);
  - both hoist brake calipers.
- **Resting without fasteners:** drive cabinets, transformers, switchgear, gearcases, motors on gearcases and plinths, collector housing, crowd gearcase, roof filters and cab.
- **Track shoes against the carbody sides:** zero clearance, 18 shoes touching.
- **Front end:** the dipper and handle touch nothing in the saddles; only the hoist ropes and the mates hold them. There are no shipper (crowd) pinions.

### Saddle structure (Rasuli 2013, UBC thesis, Fig. 8, in `papers_library/`)

The saddle block is a sleeve round the dipper handle that also wraps down round the **shipper pinion** and pivots on the shipper shaft, with a bolted cap across the top. The handle's rack rides on top of the pinion. Rasuli's handle axis is offset from the pinion axis (his a3).

The CAD (following M1) puts the handle axis through the shaft centre and has no pinions. Adding real pinions raises the handle by about the pinion pitch radius (0.34 m, M1 prior) plus half the leg depth. That changes the front kinematics, so the user is to decide: CAD only, or CAD and M1.

**User decision (2026-11-27): CAD now, M1 later.**

### Front end on shipper pinions (switch `G_shipper_pinions = 1`)

- **Handle offset (D):** `HOFF` = pinion pitch radius + leg depth/2 − rack tooth/2 = 340 + 350 − 40 = **650 mm**. The handle axis runs 650 mm above the shipper shaft (Rasuli's a3). Every handle and dipper point moves with it.
- **Shipper pinions:** `Shipper_pinion_L/R` on the shipper shaft under each handle leg. Their diameter is the pitch circle less the rack tooth and `A_pinion_clear` (10 mm), so the rack teeth clear the pinion root circle. The shaft is lengthened to 1500 mm half-length (`A_shipper_half`), so it runs through the boom, both saddles and both pinions.
- **Saddles:** a cap across the top of each leg (touching it) and inner and outer side plates. Each side plate is the leg rectangle plus a lobe round the shaft (pitch radius + `A_saddle_lobe` 150 mm), merged into `Saddle_L/R`.
- **New checks:** shipper pinions under the handle legs = 2, and rack teeth clear of the pinion root circle (measured, error 0).
- **Envelope (report only; still short of the spec):**

  | Item | Before HOFF (mm) | After HOFF (mm) | Spec (mm) |
  |-|-|-|-|
  | Reach | 18817 | 18767 | 21020 |
  | Tip height | 11595 | 12184 | 13540 |
  | Floor radius | 15731 | 15663 | 13770 |

  The front-end A values have not been fitted to the spec yet.
- **M1:** not changed. M1 still runs the handle axis through the shaft (to do later, on approval).

### Connections fixed (switch `G_connections = 1`)

Each finding of the audit above, and its fix:

| Audit finding | Fix |
|-|-|
| Wheel axles and propel gearcases floating | Bearing plates `Crawler_frame_end_{tumbler,idler}_{in,out}` (100 mm, D-shaped boss round the axle). The axles run from the outer plate to the inner plate, and the propel gearcase starts at the inner plate face. |
| Bottom rollers floating | `Crawler_roller_bracket_{in,out}` hang from the frame, `Crawler_roller_shaft_*` run through the rollers, and the rollers are narrowed by the bracket thickness. |
| Shoes touching the carbody | The carbody is narrowed by `A_carbody_clear` (50 mm) each side. |
| Crowd motor 5 mm above its gearcase | It now sits on a cradle, `Base_motor_crowd` (150 mm), 10 mm into it (intended overlap). |
| Brake calipers floating | Each caliper now has a front U round the disc and a `Brake_post_*` down to the deck. |
| Equipment resting without fasteners | Bolted base flanges (`Flange_*` + `Bolt_flange_*`, M24) on the drive cabinets, transformers, HV switchgear, hoist gearcase, hoist motor plinth, trip winch plinth, drum pedestal and roof filters. There are rings on the swing gearcases, swing motors and collector housing. In all, 37 flange pieces and 130 bolt heads. |

**Audit rerun after the fixes (781 bodies, 1535 close pairs):**

- **Floating:** none that are real.
  - The audit lists `Saddle_R` because the saddle part holds two saddles that never touch each other.
  - Each saddle rides on the shipper shaft and holds its handle leg. The load path is now handle → saddle → shipper shaft → boom.
- **Track shoes:** none touch the carbody now.
- **Equipment:** 29 of 43 items now have a bolt, flange or pin touching them. The 14 that still only touch their support are listed below. In a stress model each needs a bolted or bonded contact; none of them floats.

| Item | What it touches |
|-|-|
| Hoist brake calipers | their posts |
| Crowd gearcase | the boom |
| Crowd motor | its cradle |
| Trip winch drum and motor | their plinth |
| Operator cab | the house |
| Collector housing lid | the collector housing |
| Crawler mounting pads | the carbody and crawler frames |
| Propel motors and couplings | the propel gearcases |

### Dipper trip (switch `G_trip_mech = 1`)

The door is held shut by a **latch bar**, a separate moving part (`WK20_dipper_latch_bar`), sliding in the door's latch housing. Its end engages a catch, `Latch_keeper`, under the dipper floor. The motion study now includes:

1. **"Trip: the rope pulls the latch bar out of its catch":** the bar moves back by `A_latch_travel` (200 mm).
2. **"Dump: the door falls open".**
3. When the door is shut again, the bar returns into its catch.

The latch bar is in the motion clash checks.

**Result:** the motion study with pinions, trip and connections passes 11/11. There are 142 frames, none with a collision, and the cycle takes 647 s. The cached check matched the full check at every key frame.

### Access route from the ground to the cab (user review 2026-11-27; switch `G_access_route = 1`)

The user noticed that the boarding ladder and the stair to the cab ran in different directions, with no logical way from one to the other. The model confirmed it:

- The ladder hung under the **front** of the right walkway, next to the boom foot.
- The stair foot was 8.4 m behind it, and the stair climbed forward.
- The stair fills the walkway (800 mm stair, 835 mm walkway). Someone walking back from the ladder met the underside of the stair, with less than 2 m of headroom from 1 m before its foot.
- There was no opening in the walkway above the ladder top.

**Now, one way on the cab side:**

1. Boarding ladder on the outer edge of the right walkway, 300 mm behind the stair foot (`A_ladder_to_stair`). The climber faces the house and steps over the top rung (level with the walkway) between two grab handles, which run 1 m above the walkway (`A_ladder_grab`).
2. Walkway, then the stair foot straight ahead.
3. Stair climbing forward to the landing beside the cab.
4. Cab door on the landing.

Boarding is now behind the swing axis, away from the dipper and boom. New walkway edge railings run on both sides. On the ladder side they are open at the ladder top and stop where the stair handrail takes over.

**Ladder height:** the ladder is drawn lowered, with its lowest rung 450 mm above the ground (`A_ladder_bot_route`). Outboard of the walkway edge, it stays outside the crawler plan at every swing angle: 7.0 m from the swing axis against 6.7 m to the crawler corner. A GA check measures this, and also checks that the top rung is level with the walkway.

### Diagrams

`report/make_drive_diagrams.py` draws `report/img/WK20_power_one_line_v04.png` and `report/img/WK20_control_v04.png`. Every box is tagged V (nameplate or OEM sheet, via M1), M1 (in M1, not confirmed in the photos) or A (assumed).

### Pictures

`report/render_drive_views.ps1` opens the full-machine assembly read-only, hides the roof, walls and cab for the view only, and writes the house plan, an iso view, a side elevation and the lower works with the propel motors and collector rings to `report/img/`.

## Joints like the real machine (user review 2026-11-28; switch `G_joints = 1`)

The user's points:

1. Components were stacked on each other without the joint a real machine uses.
2. The hoist ropes only touched the hoist drum, so how would power reach them?
3. The bucket door motion did not work.
4. The door's trip rope was tied to the rigid boom, so what powers it?

What the assemblies showed before the fix:

- The latch bar had no mates and floated.
- The door had only a hinge axis and a centre plane, so in SolidWorks it swung 360° with no stops and nothing holding it shut.
- The saved motion study was empty. The duty cycle is scripted by the build and saved as key-frame pictures and a report; it is not a SolidWorks timeline.
- The trip rope ended at a fixed point under the boom.
- The hoist back falls ended on the drum surface with no turns and no anchor.

### Joint audit and fixes

| Load path | Real machine | CAD before | CAD now |
|-|-|-|-|
| Hoist motor to gearcase | coupling on the motor and gearcase input shafts | motor face touching the gearcase | `Coupling_hoist_*` and `Hoist_motor_shaft_*` into the gearcase (motors moved back 300 mm) |
| Hoist motor to plinth | bolted feet | resting on the plinth | `Flange_motor_hoist_*` feet with bolts |
| Gearcase to drum | enclosed gear stage, drum shaft in the gearcase bearing | shaft into the gearcase | unchanged (gears inside the case, not drawn) |
| Drum shaft to pedestal | bearing housing bolted to the pedestal | shaft lying on the pedestal | `Bearing_drum_hoist` round the shaft, 4 bolts; pedestal lowered 100 mm |
| Hoist rope to drum | dead wraps in the grooves, end clamped to the barrel | rope end touching the drum | 2–3 dead wraps per rope (`Drum_rope_wrap_*`, 10 turns) and a bolted clamp per rope (`Rope_clamp_drum_*`) |
| Door release | trip motor, rope over a sheave, lever on the dipper pulls the latch | rope from the door latch to a fixed point on the boom | trip winch (motor, gearbox, drum with dead wraps and clamp) on a frame bolted under the boom; rope over a guide sheave on its pin and brackets, down to a bell crank on the door; the crank pulls the latch bar out of its catch; torsion spring returns it |
| Door to dipper | hinge pins, door stop (snubbers) | free 360° hinge in SolidWorks | limit mate: the door opens only outwards, up to 55° |
| Latch bar to door | slides in its guide | no mates | guide mates and a 0–200 mm travel limit |
| Bell crank to door | pivot pin in lugs | – | pin and lugs on the door; pivot mate and a 0–30° turn limit |
| Brake calipers | bolted to their posts | resting | `Bolt_joint_caliper_hoist_*` |
| Crowd gearcase to boom | bolted base | resting | `Flange_crowd_gearcase_*` strips with bolts |
| Crowd motor to cradle | bolted feet | seated in the cradle | `Flange_motor_crowd` feet with bolts |
| Propel motor to gearcase | flange motor bolted to an adapter | motor touching the adapter | motor flange ring with 8 bolts; the adapter is now `Flange_adapter_propel_*` |
| Crawler frame to carbody | through-bolts in the mounting pads | bolt heads only, pad held by nothing | `Bolt_joint_crawler_shank_*` through frame and pad to the carbody (12 per side) |
| Collector lid, operator cab | bolted | resting | lid bolts; cab base flange on the roof |

**The winch in the house.** The small winch beside the hoist drum (drum video VID20261009112113) stays in the model as an auxiliary winch (`*_aux_winch`), now bolted down. The video does not show where its thin rope goes, so its rope is not drawn. If it is the trip winch, the trip rope would run up through the roof slot and over the boom point; that cannot reach the door latch without passing through the dipper at high hoist (checked at q3 = 15°, crowd 7000 mm). So the trip winch is drawn under the boom, the topology of boom-mounted trip motors on other electric shovels.

**Motion.** The bell crank is its own moving part (`WK20_dipper_trip_lever`). At the trip key frame it turns 30° (lower arm 400 mm), pulling the latch bar back 200 mm. The trip rope part is pose-driven like the hoist ropes: a straight run from the crank eye to its tangent point on the guide sheave, plus a wrap over the sheave to where the run to the winch starts. The crank is in the motion clash checks.

### Results of the joints build (2026-11-30)

- **First build stopped**, for two reasons:
  - A missing-key error: the wrapped trip rope's merged body keeps the revolve's name (`Trip_rope_wrap`), and the check looked for `Trip_rope`. The checks now accept either name.
  - The door's limit mate was solved on the wrong side of its reference: it put the door's lower edge 80 mm on the dipper side and swung the door about 10° into the dipper (19 litres of overlap). Every limit reference (door, latch bar, crank) now sits far enough away (2 m, 3 m, 1 m) that the other-side solution cannot be reached.
- **Full machine:** 56/56 checks, 0 unintended overlaps; 969 body instances, all with a material. New checks:
  - each of the 4 hoist back falls continues into its dead wraps on the drum (10 turns);
  - one bolted clamp per hoist rope;
  - the trip rope runs from 3 dead wraps on the winch drum, over the guide sheave, to the crank eye, with every join gap measured at 0.
- **Fasteners:** 53 flange pieces and 185 flange bolt heads. The new joint bolts (`Bolt_joint_*`) are counted apart from the 160 original bolt heads, which still check exactly.
- **Connection audit** (969 bodies, 2122 close pairs): every one of the 47 equipment items now has a bolt, flange, pin or shaft touching it. The propel motors show "rests on nothing" because they are flange-mounted motors held by their flange and adapter, as on the real machine. The only floating line left is the saddle part, which holds two separate saddles by design.
- **Motion study, first run:** 142 frames, 0 collisions, and the trip and dump frames run as planned. One check failed: at key frame 8 (back at the face, door shut), SolidWorks drew the handle and dipper about 16 m from where the script had placed them. The script's own geometry check passed, so the motion itself was right. The cycle now reads every moving component back after each rebuild, puts back any that SolidWorks moved, and logs it. The new limit mates also carry a 1–10 mm margin, so the scripted poses never sit exactly on a limit.
- **Motion study, rerun:** 11/11 checks, 142 frames, 0 collisions. The displayed pose matches the commanded pose at every key frame (0 mm), and no component had to be put back (0 frames). The trip key frame turns the crank and pulls the latch bar; the dump frame opens the door to 55°.

## Shaped dipper and boom foot joint (user review 2026-11-30; switches `G_dipper5 = 1`, `G_boom_joint = 1`)

The user's points:
- The dipper was a square box.
- The door covered only part of the back; on a real dipper the bottom (rear) opening is complete.
- The handle and dipper were one rigid piece.
- Added mid-task: the boom-to-revolving-frame joint should be built as on the machine, because it is a key element in the stress analysis.

**Site photo IMG20261008125059** (dipper resting on the ground, seen from the front): the handle joins the top of the dipper's back; the bail is a U-yoke pinned to the side walls; the side walls are curved, not square. The door and the pitch braces cannot be seen from this side. Every size below is an assumed (A) value; only the topology follows the photo and general rope-shovel practice (Audit Rule V28: no P&H, Bucyrus or Cat dimensions).

### Dipper

- **Hangs below the handle.** A header (600 × 300 mm) runs across the top of the dipper's back, 70 mm under the handle legs. The handle-to-dipper lugs stand on it, either side of each leg end, and carry the handle pins. The door hinge pins and snubbers sit under its rear edge.
- **Full rear door.** The door covers the whole rear opening, from the heel up to the header: 2280 mm high. In v03 it covered 880 mm of a 2840 mm back. The latch catch, latch bar, bell crank, return spring, trip rope and limit mates are the same mechanism, moved to the new heel and hinge line.
- **Shape (side profile).**
  - The floor is flat for 350 mm at the heel (the latch catch sits under it).
  - It bends up through a 600 mm radius heel and slopes 10° up to the lip (heel clearance).
  - The front is raked: the top-front corner is 600 mm behind the lip edge and rounded to 450 mm.
  - The top plate rises from the header to that corner.
  - Side plates cover the whole profile and merge the floor, top plate and header into one body.
  - Lip, adapters, teeth, retaining pins and shrouds follow the floor slope.
- **Separate parts and joints.** `WK20_handle`, `WK20_dipper` and `WK20_pitch_braces`, in place of the one rigid `WK20_dipper_and_handle`.
  - The dipper turns on the two handle pins (pin mate and centre plane).
  - Each pitch brace is pinned to lugs on a handle leg top and to lugs on the dipper top plate, so the braces close a triangle with the handle pins and fix the pitch.
  - The brace length (2276 mm between pins) sets the pitch; each brace has an adjuster sleeve (turnbuckle) for that. The brace pins stand 300 mm above the leg top and the top plate on their lugs.
  - The door hangs on the dipper.
- **Pitch.** The dipper is turned 20.4° nose-up about the handle pins. That puts the tooth tip at the M1 tooth height (n = A_dip_n_bot + A_tooth_ht/2 = −1200 mm from the handle axis). The tooth line is 30.4° above the handle.
- **Bail.** A U-yoke on two side pins on the side walls, with arms set to stand along the handle normal once the dipper is pitched, and the equalizer on its cross-bar. The keepers on the equalizer pin clear the bar.
- **Capacity.** 20.1 m³ struck, from the inner profile (sizing sketch). The build checks the cavity as the side-plate profile area × width minus the shell volume; that measure also counts the thin strip between the side plates' front edge and the strike line.

**M1 consequence (not changed; needs approval).**
- The CAD tooth tip is now 3633 mm ahead of the handle end along the handle (v03 and M1: 2650 mm, `x_tip`); its height is unchanged.
- The equalizer pin (rope anchor) moved from (1500, 2000) to about (1418, 2193) mm in the handle frame.
- The CAD envelope (report only) therefore grows: reach about +1 m.
- M1 still uses the v03 tip and bail offsets.

### Boom foot joint

- **Box girder.** The boom is now a hollow box: 50 mm top and bottom flanges, 40 mm webs, end plates at the foot and the point, and 30 mm internal diaphragms every 3 m (none within 800 mm of the shipper shaft). The shipper shaft bearing housings sit inside the box on each web. The outside of the boom is unchanged, so every part mounted on it stays where it was.
- **Forked foot, double shear.**
  - The box ends 700 mm from the foot pins. From there one eye plate per side (200 mm thick, under each web, 330 mm outer radius) runs to the pin.
  - Each eye sits between an inner and an outer clevis lug (120 mm thick, rounded over the pin), welded 400 mm down into the revolving frame.
  - One 300 mm pin per side passes through lug, eye and lug, with a keeper plate and 4 bolts on the outer lug.
  - Load path: webs → eye → pin (two shear planes) → clevis lugs → revolving frame.
- **Deck slots.** The pin centre is only 155 mm above the deck top, so the eyes reach 175 mm below it. The deck plate is slotted under each eye, between its two lugs.
- In v03 and before, a solid boom sat on one through pin between two lugs outside the boom.

### Results (2026-11-30)

- **Full machine:** 57/57 checks, 0 unintended overlaps, 984 body instances from 98 components, all with a material.
  - Rebuilt: upper works, handle, dipper, pitch braces, door, latch bar and bell crank. Reused: lower works, shoes, wheels and saddles.
  - Measured: the tooth tip and the equalizer pin each sit where the pitch formulas put them (0 mm); the two boom foot pins share one axis (0 mm); foot pin to sheave is 15500 mm at 45°.
  - All 30 mates were made without error, including the 5 new ones (dipper on the handle pins, braces at both ends).
  - Cavity check: 20.45 m³ (target 20 ± 2). This is the side-plate profile area × width minus the shell; it includes the strip at the mouth, and the struck capacity is 20.1 m³.
- **Fixed during the build:**
  - My sizing sketch had walked the rounded top-front corner the long way round, which made the dipper about 1.4 m³ larger than planned (first build: 21.4 m³ struck, 21.8 m³ by the check). The corner was lowered to 550 mm and the rake raised to 600 mm.
  - The STEP check counted 820 of 821 bodies. The boom box is a solid with closed cells, which STEP writes as a solid with voids; the check now counts those too.
  - The connection audit found each brace's adjuster sleeve 21 mm into the handle leg top. The GA had not flagged it, because a blanket v02 rule treated any brace-to-handle overlap as intended. The brace pins now stand 300 mm (was 200) above their plates. With the shaped dipper, only pins in their lugs and lugs welded to their plates count as intended.
- **Connection audit** (984 bodies, 2158 close pairs):
  - The braces touch the handle and the dipper only through their pins in the lugs.
  - The dipper touches the handle through its lugs and the handle pins; the door touches the dipper through its hinge pins and snubbers.
  - The pitch braces part, like the saddle part, holds two separate pieces, so each shows as "floating" in its own part by design.
  - The clevis lugs show as "resting" on the deck: they are welded 400 mm into the revolving frame, and the audit lists every lug with a pin through it.
- **Envelope** (report only): reach 19749 mm vs 21020 mm spec (v04 before: 18767), tip height 12600 vs 13540 (12184), floor radius 16966 vs 13770 (15663). The pitched dipper moves the teeth about 1 m forward.
- **Motion study:** 11/11 checks, 142 frames, 0 collisions, 463 s.
  - The dipper and braces move with the handle; the door, latch bar and crank move with the dipper. Trip, dump (door 55°), door shut and propel all run.
  - The displayed pose matches the commanded pose at every key frame (0 mm), and no component had to be put back.
  - The dipper is pitched by an extra transform about the handle pins, so the collision cache treats the handle, dipper and braces as one group in the handle's frame.
- **What the motion study did not do yet (fixed by the dig motion below):** the script commanded the handle angle q3 and the crowd d4 at each key frame, and the hoist ropes were re-lengthened to fit. On the real machine the hoist drum pays rope in or out and the crowd motor runs the rack, and q3 follows from those two. There was no bank in the model and no material in the dipper.

## Rope-driven dig and dump (user, 2026-11-30; switch `G_dig = 1`)

The user asked whether the bucket really moves with the hoist ropes and the handle and picks material from the bank, and how the bottom plate (door) puts the material into the trucks.

- **Driven by rope and crowd.** Every frame of the motion study is given a hoist rope length and a crowd. The script solves the handle angle the rope holds, by bisection on the rope geometry: the straight run to the sheave tangent plus the wrap.
  - In the saved assembly, a distance mate from the equalizer pin to the sheave shaft stands for the rope, so dragging the handle crowds it and the handle pitches.
- **The pass, planned at the spec speeds** (hoist rope 1.58 m/s, crowd 0.54 m/s, both V from M1).
  - The bank: an assumed 65° face 8 m high, with its toe 14.5 m from the swing axis.
  - The teeth ease in from the toe to a 620 mm cut parallel to the face, then rise out of the top.
  - The pass takes 5.7 s; the rope pays in from 14.1 m to 5.8 m.
  - The cut layer (20.2 m³) is removed in 10 height bands as the teeth pass them, and a payload fills the dipper in 8 layers.
- **Wear parts reshaped for cutting clearance.** The teeth, adapters and lip have flat undersides (tooth tip 30 mm below the floor line), so nothing hangs more than about 10° below the tooth line behind the tip.
  - The pitch re-solved to 22.1° to keep the M1 tooth height. The tooth tip is now 3737 mm ahead of the handle end.
  - Full machine still 57/57.
- **Dump.** A generic haul truck (assumed sizes, body top 6.5 m) stands under the dipper at swing 90°.
  - The trip rope pulls the latch bar; the door, hinged under the header, swings open 55°.
  - The load leaves the dipper as a stream into the truck body and is shown there as a heap.
  - The dipper and open door clear the body top by 935 mm.
- **Propel** now goes back from the face and returns, because propelling forward would drive the dipper into the bank.
- **Motion result:** 153 frames. Passed:
  - rope fit (0 mm);
  - teeth on the planned cut (0 mm);
  - material dug 20.21 m³ (target 20.215), payload drawn 19.44 m³;
  - dump clearance;
  - the load in the truck after the dump.
- **Open:** one check failed. In 2 frames (94–95) of the move "lowered to the toe", the adapters, tooth pins, lip shrouds and corner shrouds cut into the uncut bank. Lowering at a nearly fixed crowd swings the dipper in an arc about 250 mm past the dug face. The fix (next build) is to lower the dipper back along its own cut path.
- **User review of this result (2026-11-30), next build:**
  - the bank as a fragmented coal muck pile at its angle of repose;
  - the bail free on its pins and always in line with the rope;
  - each hoist rope one body from the drum;
  - telescoping pitch braces, so the pitch can be adjusted about the handle pins.

## Free bail, one-piece ropes, adjustable braces, coal pile (user review 2026-11-30; switches `G_bail_free`, `G_rope_single`, `G_brace_adjust`, `G_coal_pile`)

- **Bail in line with the rope.** On the machine the bail hangs free on its two side pins, and the rope tension pulls it into line: rope, equalizer pin and bail pins are one straight line (the user's "180°").
  - The bail, cross-bar, equalizer, equalizer pin and its keepers are now their own part (`WK20_bail`), turning on the bail pins (hinge mate).
  - Every frame the script sets it along the tangent from the bail pins to the sheave pitch circle.
  - The hoist rope length is solved with that geometry, and the rope mate holds the bail pins (not the equalizer) at the rope's distance from the sheave shaft.
  - In the saved assembly the bail swings freely, as it does when the ropes are slack.
  - Its largest swing in the cycle is about 36° back, at the toe of the pass; the cross-bar stays about 1 m above the braces.
- **One rope per line.** The back fall to the drum is extruded from the end face of the rope's wrap over the sheave, with its fixed length.
  - Each rope line is one body from the drum, over the sheave, to the equalizer, and the back fall follows the wrap at every pose.
  - The upper works no longer carries separate back falls. The dead wraps on the drum stay as rings beside the rope's drum end (the turns on the drum).
- **Adjustable pitch braces.** Each brace is a rod (pinned to its lug on the handle leg) sliding in a tube with the adjuster sleeve (pinned to its lug on the dipper), as two parts: rods and tubes.
  - Mates: rod in tube (concentric) and a distance mate for the brace length between the end pins.
  - Changing that length turns the dipper about the handle pins, which is how the pitch is set on the machine (in the workshop, not while digging). The handle pin keepers stay bolted to the lugs.
- **Coal muck pile** (all values assumed: no coal-pile data for the benches; site photo IMG20261009105630 shows an overburden pile).
  - Blasted coal at its angle of repose (40°), crest 9 m, toe 14.5 m from the swing axis.
  - 200 fragment lumps (300–900 mm) half buried in the slope from toe to crest; lumps in the cut go with their band. (The first run had 160 lumps placed only up to 7 m, which left the top 2 m of the slope bare.)
  - The pass eases in from the toe to a 1.4 m cut along the slope, runs to 1 m height, then turns up at 65° and leaves the pile.
  - **Crowd reach limits one pass on a flat pile.** At the exit height the face is already at the dipper's furthest reach, so a pass takes about 17 m³, not 20. The shovel digs the lower pile and propels forward as the upper pile slides down; a 45° pile would allow about 23 m³.
  - Loose coal is assumed at 0.85 t/m³, so the dipper fills by volume at about 15 t, well below the 36 t rated payload, which is for overburden.
- **Fixes from the previous run:**
  - The dipper is lowered back along its own cut (the pass in reverse) instead of on an arc.
  - The bank and truck checks cover only the front end (dipper, door, latch, crank, bail).
  - The full machine-frame collision check runs at the picture frames.
  - The dig report printed the payload density in kg/m³ as t/m³; fixed.
- **Full machine: 59/59 checks**, 0 unintended overlaps, 100 components. New checks, all passing:
  - each hoist rope one body from the drum pitch circle (0 mm) to the equalizer (0 mm), leaving the drum on a tangent (0.0°);
  - bail pins, equalizer pin and rope in one line (0.0°);
  - the dipper re-pitched ±5° about the handle pins clears the handle, with a 52 mm brace length change inside the ±250 mm adjuster.
  - Rebuilt 2026-12-01 with the rope bodies named `Hoist_rope_1..4`; the first build listed each one-piece rope as `Hoist_rope_backfall_n`, because SolidWorks names a body after its last feature. Still 59/59, 0 unintended overlaps.
- **Connection audit** (`WK20_full_machine_v04_connections.md`, 982 body instances, 2161 pairs):
  - the bail touches the dipper only at its two pins, and the ropes only at the equalizer and its pin;
  - the brace rods touch the handle only through their pins in the handle lugs, the tubes touch the dipper only through theirs, and each rod touches its tube;
  - each rope touches the upper works at its drum wraps.
  - The rods and tubes are listed as "floating" inside their own part only because the left and right braces of each part meet nothing but the handle and dipper lugs; the saddle blocks were listed the same way before.
- **Motion study (2026-12-01): 173 frames, 0 with collisions, all checks passed.** The 2 colliding frames of the previous run are gone.
  - Rope fit 0 mm at every frame (handle angle solved from the rope length, with the free bail); tooth tip on the planned cut 0 mm.
  - Material dug in one pass 17.33 m³ (target 17.34, measured from the removed bands); payload drawn 16.88 m³, within one layer.
  - In the pass, the tooth points touch the uncut pile (42 pairs, allowed: that is the cut) and the dipper body is only in the cut layer (932 pairs with the 200 lumps up to the crest; 902 with the first 160, allowed); nothing else touches the pile.
  - Dump: dipper and open door 935 mm above the truck body top (at least 300); the load is in the truck after the door opens.
  - Transforms match the built geometry (0 mm); propel returns to the start (0 mm, 0°); mates restored without moving the parts; saved rope lengths match the reference pose.
  - The cycle took 7584 s for 173 frames (2025 collision checks computed, 2127 reused from identical relative poses). Rerun 2026-12-01 after the lump and rope-name change: same results, all checks passed.
  - The belts stay as 40 scripted shoes per crawler: the chain pattern still cannot be made through the API (see the v03 notes).
- **Pictures:** `report/img/v04_dipper_side.png`, `v04_dipper_iso.png`, `v04_dipper_trimetric.png` (with the bail and the brace rods and tubes), `v04_bail_iso.png`, `v04_hoist_rope_side.png`, `v04_coal_pile_side.png`, `v04_coal_pile_face.png` (the slope seen from the machine, with the slot one pass cuts; no lumps in the slot), `v04_boom_foot_side.png`, `v04_boom_foot_fork_side.png` (outer lug hidden), `v04_boom_foot_fork_iso.png`; made by `report/render_v04_dipper_boom_views.ps1`. Key frames: `models/v04_machinery_details/2_motion_study/WK20_motion_study_v04_keyframes.png`.
- The one-piece braces part `WK20_pitch_braces_v04.SLDPRT` is no longer used (replaced by the rods and tubes) and was removed from `3_parts`; the build makes it again only with `G_brace_adjust = 0`.
- **Reference sketches hidden (2026-12-01, user report: belt path lines showing when the assembly opens).**
  - `Belt_path_right` and `Belt_path_left` (lower works) and `Eye_point` (upper works) are sketches that no feature uses, so SolidWorks showed them in both assemblies.
  - The motion build had tried to hide the belt paths from the assembly; that did not stay.
  - The build now hides each one in its part when it makes it. They were also hidden in the saved part files (a display change only; geometry, features and mates unchanged), so both assemblies now open with no sketches showing.
  - Because the part code changed, the next build rebuilds the lower works and upper works parts once.
