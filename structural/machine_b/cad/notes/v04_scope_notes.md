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
