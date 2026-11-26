# Mega prompt: 3D CAD model of the TZ WK-20 rope shovel (HeyPuter Parametric)

Written 2026-11-25. It builds a **general-arrangement envelope model (LOD 200)** of the
NCL Amlohri TZ WK-20 in HeyPuter **Parametric** (browser 3D CAD; exports STEP, STL, PDF drawing).
It does not produce a manufacturing model, because the OEM GA drawing ("drawing B2") has not arrived.

## How to use it

1. Start the app: double-click **HeyPuter Apps** on the desktop, type `cad`, press Enter
   (it opens http://localhost:5581). Keep the black window open.
2. **With the AI assistant** (Ctrl+J or the sparkle button): it runs on Puter AI, so it needs a
   Puter sign-in and **sends the prompt and any attached files to Puter**. The numbers below come from the
   OEM spec sheet. Before attaching any mine-site photo, check that CMPDI/NCL allow it, and never
   attach photos that show people.
   Copy everything between `PROMPT START` and `PROMPT END` into the assistant.
   It stops after each stage; check the screenshot and the check table, then type `next`.
3. **Without signing in**: build it by hand. Stages 0 to 6 below work as a step-by-step build
   sheet (Sketch, Smart Dimension, Extruded Boss, global variables).
4. Save the exports into this folder (`cad/`) with the file names given in Stage 6.

Tags used for every number:

- **V**: from the OEM sheet `reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx`.
- **D**: derived from V values by the stated formula.
- **A**: assumed placeholder, taken from `M1/scripts/shovel_params_wk20.m` [ESTIMATE] values where one exists.

The model is **not for publication** while any A value is in it (claims.md rules).

Known differences from the repo:

- `reference/media_asset_utilization_plan.md` gives a 21.5 m boom and 64 to 72 mm hoist ropes.
  This prompt follows the OEM sheet (15.5 m boom) and `shovel_params_wk20.m` (52 mm ropes).
- The M1 planar model puts the bail on the handle axis and adds a 1.15 m sheave offset normal to the
  boom. The CAD model puts the bail pin on top of the dipper and the sheave centre on the boom axis.
- Expect the Stage 6 reach check to fail with the current A values. A hand calculation gives:

  | Quantity | Model | OEM |
  |-|-|-|
  | Maximum reach | about 18.8 m | 21.02 m |
  | Cut height at q3 = +25° | about 11.6 m | 13.54 m |
  | Floor-level radius | about 15.7 m | 13.77 m |

  The front-end A values (shipper-shaft position, crowd stroke, dipper offsets) need the GA drawing.

---

```text
===================== PROMPT START =====================

ROLE AND GOAL
You are building a simplified but dimensionally correct 3D CAD model of one machine:
the Taiyuan Heavy Industry (TZ) WK-20 electric rope shovel (20 m3 dipper, 779 t working weight).
Level of detail: general-arrangement envelope (LOD 200). Use boxes, cylinders and extruded
side profiles. Do not model bolts, internal machinery, walkways or crawler shoes. The model will be
used for reach envelopes, clearance checks and figures in a research project, so correct overall
dimensions matter more than appearance.

RULES
1. Units: millimetres and degrees. Set the document units to mm.
2. Use only the numbers in Tables 1 to 3. Every variable name starts with its tag:
   V_ = manufacturer specification sheet. Never change it.
   D_ = derived from V_ values by the formula shown. Never change it.
   A_ = assumed placeholder. You may refine an A_ value only from an attached photo or drawing,
        by scaling against a V_ dimension visible in the same image (e.g. crawler length 10170,
        boom length 15500, sheave diameter 2170). Report every refinement: image, scale
        reference, old value, new value.
   P_ = pose input (handle angle and crowd extension).
   If you need a dimension that is not in the tables, create a new A_ variable with a sensible
   value and list it in your report. Never present an A_ value as a manufacturer fact.
3. Create every table entry as a global variable with exactly the given name. Drive every sketch
   dimension and feature value from these variables (type =Name). Changing a variable and
   rebuilding must give a correct model.
4. Work through Stages 0 to 6 in order. At the end of each stage: rebuild, measure that stage's
   checks, show a screenshot (isometric and side view), print a check table
   (item | target | measured | pass/fail), then STOP and wait until I type "next".
5. Name every feature after its component (Crawler_L, Crawler_R, Carbody, Boom, Dipper_shell, ...).
   Keep components as separate bodies when the app allows it (turn off "merge result").
   If it cannot, merging is acceptable, but say so.
6. If a feature fails to rebuild, undo it and tell me why. Do not silently change dimensions to
   make it work.

COORDINATES
- Origin: on the ground, on the swing (slew) axis of the machine.
- up  = height above ground. In this app that is the Y axis (SolidWorks convention); the ground
        is the Top Plane.
- fwd = horizontal distance forward from the swing axis, toward the boom and digging face (+X).
- lat = sideways distance from the machine centreline, + = operator's left (Z). The machine
        centreline is the Front Plane.
- Sketch side-elevation shapes (crawler outline, boom, handle, dipper) on the Front Plane and
  extrude them mid-plane (symmetric) to their width, or offset to their lat position.
- If the app's up axis is not Y, keep the physical meanings above and tell me which axes you used.
- Handle stations: s = distance along the handle axis from the shipper-shaft centre (+ toward
  the dipper); n = distance perpendicular to the handle in the side plane (+ = upward when the
  handle is horizontal).

TABLE 1 - MANUFACTURER DATA (V_), from the OEM technical specification sheet
| Variable            | Value | Meaning |
| V_crawler_len       | 10170 | overall length of crawlers |
| V_crawler_wid       | 8713  | overall width of crawlers (1321 mm shoes) |
| V_shoe_wid          | 1321  | crawler shoe width = width of one track |
| V_ground_clear      | 670   | ground clearance (drive device): lowest point of the carbody |
| V_house_wid         | 8530  | width of machinery house ("main cab" in the spec sheet) |
| V_house_top         | 7300  | machinery house height above ground |
| V_rear_rad          | 9340  | rear end radius: farthest rear point of the revolving upper works from the swing axis |
| V_eye_up            | 8450  | operator eye height above ground |
| V_boom_len          | 15500 | boom length, foot pin to boom-point sheave centre |
| V_boom_ang          | 45    | boom angle from horizontal (deg) |
| V_sheave_dia        | 2170  | boom-point sheave diameter |
| V_sheave_clear_up   | 16000 | clearance height of boom-point sheave (top of sheave above ground) |
| V_sheave_clear_fwd  | 15460 | clearance radius of boom-point sheave (front of sheave from swing axis) |
| V_handle_len        | 9700  | effective dipper handle length |
Check-only values (do not create variables):
dipper struck capacity 20 m3; working weight 779 t; counterweight 135 t;
max digging radius 21020; max height of cut 13540; floor-level radius 13770;
max dumping radius 17500; max dumping height (door open) 9070 at radius 17300.

TABLE 2 - DERIVED (D_). Use equations if the app supports cos/sin in degrees, otherwise type the number.
| Variable        | Value | Formula |
| D_track_cl_lat  | 3696  | V_crawler_wid/2 - V_shoe_wid/2   (each track centreline at lat = +/-3696) |
| D_carbody_wid   | 6071  | V_crawler_wid - 2*V_shoe_wid     (space between the tracks) |
| D_boom_foot_fwd | 3415  | V_sheave_clear_fwd - V_sheave_dia/2 - V_boom_len*cos(V_boom_ang) |
| D_boom_foot_up  | 3955  | V_sheave_clear_up  - V_sheave_dia/2 - V_boom_len*sin(V_boom_ang) |
| D_sheave_fwd    | 14375 | V_sheave_clear_fwd - V_sheave_dia/2 |
| D_sheave_up     | 14915 | V_sheave_clear_up  - V_sheave_dia/2 |
| D_shipper_fwd   | 7304  | D_boom_foot_fwd + A_shipper_along*cos(V_boom_ang) |
| D_shipper_up    | 7844  | D_boom_foot_up  + A_shipper_along*sin(V_boom_ang) |
Assumption behind the boom-foot formula: the two sheave "clearance" values are measured to the top
and to the front of the sheave, and the boom length runs from the foot pin to the sheave centre.
D_shipper_* also depend on an A_ value.

TABLE 3 - ASSUMED PLACEHOLDERS (A_) AND POSE (P_)
Lower works
| A_track_ht        | 2100  | crawler track height; side outline = rectangle with semicircular ends of radius A_track_ht/2 |
| A_carbody_len     | 5000  | carbody length (fwd), centred on the swing axis |
| A_carbody_top     | 2400  | carbody top height; carbody bottom = V_ground_clear |
| A_swing_dia       | 4800  | swing circle diameter (cylinder on top of the carbody) |
| A_swing_top       | 2800  | swing circle top = underside of the revolving frame |
Revolving upper works
| A_deck_top        | 3800  | revolving frame (deck) top |
| A_deck_front      | 4300  | deck front edge (must be > D_boom_foot_fwd) |
| A_cw_front        | -6800 | counterweight front face; counterweight runs from here back to the rear arc |
| A_cw_top          | 6300  | counterweight top |
| A_house_front     | 2600  | machinery house front; house rear = A_cw_front, bottom = A_deck_top, top = V_house_top |
| A_cab_fwd_min     | -200  | operator cab, rear face |
| A_cab_fwd_max     | 2600  | operator cab, front face |
| A_cab_lat_min     | 2000  | operator cab, inner side (cab on the left; confirm the side from photos) |
| A_cab_lat_max     | 4265  | operator cab, outer side (= V_house_wid/2) |
| A_cab_top         | 10000 | cab roof; cab floor = V_house_top |
| A_gantry_apex_fwd | -1500 | gantry (A-frame) apex |
| A_gantry_apex_up  | 13000 | gantry apex height |
| A_gantry_ffoot    | 1800  | gantry front leg foot (fwd), on the house roof |
| A_gantry_rfoot    | -5500 | gantry rear leg foot (fwd), on the house roof |
| A_gantry_lat      | 1200  | the two A-frames stand at lat = +/-A_gantry_lat |
| A_gantry_leg      | 600   | square section of the gantry legs |
Boom
| A_boom_wid        | 1500  | boom width (lat) |
| A_boom_dep_foot   | 1800  | boom depth perpendicular to its axis, at the foot |
| A_boom_dep_point  | 1400  | boom depth at the point |
| A_footpin_dia     | 400   | boom foot pin diameter |
| A_sheave_wid      | 700   | sheave width |
| A_shipper_along   | 5500  | shipper shaft (saddle pivot) distance along the boom from the foot pin |
| A_shipper_dia     | 500   | shipper shaft diameter; length = A_leg_gap + 2*A_leg_wid + 400 |
Handle and saddle (twin-leg handle straddling a single boom, rack-and-pinion crowd. If photos show
a single handle running between two boom legs instead, tell me before you model it.)
| A_leg_gap         | 1700  | clear gap between the two handle legs (the boom passes through) |
| A_leg_wid         | 500   | lateral width of each leg |
| A_leg_dep         | 700   | depth of each leg (perpendicular to the handle axis) |
| A_saddle_len      | 1400  | saddle block length along the handle; section = leg section + 200 all round |
| Handle legs run from s = P_d4 - V_handle_len to s = P_d4, centred on n = 0, at lat = +/-(A_leg_gap/2 + A_leg_wid/2). |
Dipper
| A_dip_len         | 2250  | dipper body runs from s = P_d4 to s = P_d4 + A_dip_len |
| A_dip_wid         | 3600  | dipper outer width = lip width |
| A_dip_n_bot       | -1300 | dipper body bottom (n) |
| A_dip_n_top       | 1540  | dipper body top (n) |
| A_dip_wall        | 80    | shell wall; the front face (s = P_d4 + A_dip_len) is open |
| A_teeth_n         | 6     | number of teeth (count them in the photos) |
| A_tooth_len       | 400   | tooth length forward of the lip; tip at s = P_d4 + 2650, n = -1200 |
| A_tooth_wid       | 250   | tooth width at the lip (wedge tapering to the tip) |
| A_tooth_ht        | 200   | tooth height at the lip |
| A_bail_s_off      | 1500  | bail pin at s = P_d4 + A_bail_s_off |
| A_bail_n          | 1940  | bail pin at n = A_bail_n; pin diameter 300 across the dipper width, two side links down to the dipper sides |
Ropes
| A_hoist_rope_dia  | 52    | twin hoist ropes at lat = +/-250 |
| A_susp_rope_dia   | 90    | twin boom-suspension ropes at lat = +/-600 |
Pose
| P_q3              | 0     | handle angle from horizontal (deg, + = front end up); project digging range -45 to +25 |
| P_d4              | 6500  | crowd extension; project range 4200 to 8800 |

STAGE 0 - SETUP
Set units to mm. Create every variable in Tables 1 to 3 (not the check-only values).
Print the full variable list grouped by tag.
Checks: every D_ value equals Table 2 within 1 mm.

STAGE 1 - LOWER WORKS (does not swing)
- Crawler_L and Crawler_R: side outline on the Front Plane, length V_crawler_len centred at
  fwd = 0, height A_track_ht, bottom touching up = 0, semicircular ends. Extrude V_shoe_wid,
  centred at lat = +D_track_cl_lat and -D_track_cl_lat.
- Carbody: box fwd +/-A_carbody_len/2, lat +/-D_carbody_wid/2, up V_ground_clear to A_carbody_top.
- Swing_circle: cylinder, diameter A_swing_dia, vertical axis on the swing axis,
  up A_carbody_top to A_swing_top.
Checks: overall length 10170; overall width 8713; lowest carbody point 670; tracks touch the ground.

STAGE 2 - REVOLVING UPPER WORKS
- Deck: from the rear arc forward to A_deck_front, lat +/-V_house_wid/2, up A_swing_top to
  A_deck_top. The rear edge is an arc of radius V_rear_rad centred on the swing axis.
- Counterweight: from the same rear arc forward to A_cw_front, up A_swing_top to A_cw_top,
  full house width.
- House: fwd A_cw_front to A_house_front, lat +/-V_house_wid/2, up A_deck_top to V_house_top.
- Operator_cab: box from the A_cab_* values, floor at V_house_top. Add a reference point
  Eye_point at fwd = A_cab_fwd_max - 600, lat = middle of the cab, up = V_eye_up.
- Gantry: two A-frames at lat = +/-A_gantry_lat. Each has a front leg from (A_gantry_ffoot,
  V_house_top) and a rear leg from (A_gantry_rfoot, V_house_top), both to the apex
  (A_gantry_apex_fwd, A_gantry_apex_up). Square section A_gantry_leg. Add a cross-member
  joining the two apexes.
Checks: house width 8530; house top 7300; farthest rear point of any upper-works body from the
swing axis = 9340 (measure in top view); Eye_point lies inside the cab; no body overlaps another.

STAGE 3 - BOOM AND SHEAVE
- On the Front Plane draw the boom axis as a construction line from the foot pin
  (D_boom_foot_fwd, D_boom_foot_up) at angle V_boom_ang, length V_boom_len.
- Boom: side outline is a tapered quadrilateral symmetric about the axis, depth A_boom_dep_foot
  at the foot and A_boom_dep_point at the point. Extrude mid-plane A_boom_wid. End it so the
  sheave stays visible (cut a slot for the sheave or stop the boom 300 mm short of the sheave
  centre and add two side cheek plates).
- Foot_pin: lateral cylinder, diameter A_footpin_dia, at the foot pin.
- Sheave: lateral cylinder, diameter V_sheave_dia, width A_sheave_wid, centre
  (D_sheave_fwd, D_sheave_up).
Checks: foot pin to sheave centre 15500; boom angle 45.0 deg; top of sheave up = 16000 (+/-5);
front of sheave fwd = 15460 (+/-5); the boom does not hit the operator cab or the gantry.

STAGE 4 - SHIPPER SHAFT, SADDLE BLOCKS AND HANDLE
- Shipper_shaft: lateral cylinder, diameter A_shipper_dia, centre (D_shipper_fwd, D_shipper_up).
- Handle axis: construction line through the shipper-shaft centre at angle P_q3 from horizontal.
  Drive this angle dimension with =P_q3.
- Handle_L and Handle_R: rectangular legs (A_leg_wid x A_leg_dep) along the handle axis, from
  s = P_d4 - V_handle_len to s = P_d4, at lat = +/-(A_leg_gap/2 + A_leg_wid/2).
- Saddle_L and Saddle_R: blocks around each leg at the shipper shaft, length A_saddle_len.
Checks: leg length 9700; handle angle = P_q3; each leg clears the boom side by at least 100.
Then set P_q3 = -30 and then +20, and P_d4 = 4200 and then 8800, rebuilding each time. Report
whether every rebuild succeeds and any body the handle hits at each pose; do not move other parts to
avoid a clash. Return to P_q3 = 0 and P_d4 = 6500.

STAGE 5 - DIPPER, TEETH, BAIL AND ROPES
- Dipper_shell: box from s = P_d4 to P_d4 + A_dip_len, n = A_dip_n_bot to A_dip_n_top,
  width A_dip_wid, shelled with wall A_dip_wall and the front face open.
- Teeth: A_teeth_n wedges, equally spaced across the lip width, along the bottom front edge.
  Each tip at s = P_d4 + 2650, n = -1200. Use a linear pattern.
- Bail: pin (diameter 300, length A_dip_wid) at s = P_d4 + A_bail_s_off, n = A_bail_n, with two
  side links down to the dipper sides.
- Hoist_ropes: in a side-plane sketch draw a line from the bail pin tangent to the sheave circle,
  on the forward side, so the rope comes over the top of the sheave from behind and drops
  straight to the bail. Make two ropes (diameter A_hoist_rope_dia) at lat = +/-250. Extend them
  back over the top of the sheave and along the boom toward the house as straight ropes;
  this part is optional.
- Suspension_ropes: two ropes (diameter A_susp_rope_dia) at lat = +/-600, from the gantry apex
  to the point on the boom axis 600 mm behind the sheave centre.
Checks, at P_q3 = 0 and P_d4 = 6500:
- dipper cavity volume 20 m3 +/-10% (inner dimensions or mass properties);
- tooth tip at fwd 16454, up 6644 (+/-20);
- bail pin at fwd 15304, up 9784 (+/-20);
- the ropes are tangent to the sheave and pass through no body except at their end attachments.

STAGE 6 - ENVELOPE REPORT, DRAWING, EXPORT
a) Envelope, report only. Do not change any V_ or D_ value, and do not tune A_ values to make
   this pass. Sweep P_q3 from -45 to +25 and P_d4 from 4200 to 8800. Report:
   - the maximum fwd reached by a tooth tip (OEM max digging radius 21020);
   - the maximum up reached by a tooth tip (OEM max height of cut 13540);
   - the fwd where the tooth tip reaches up = 0 at P_d4 = 8800 (OEM floor-level radius 13770).
   For each, give the difference from the OEM value and the A_ values that most affect it.
b) Drawing sheet A1 or A2 with these views: side elevation, top, front, isometric. Dimensions:
   crawler length and width, house width and height, rear end radius, sheave height and radius,
   boom angle. Title block:
   "TZ WK-20 electric rope shovel - GA envelope model, LOD 200, v01 /
    Project MT-189 (CMPDI), IIT Kharagpur / NOT FOR PUBLICATION: contains assumed (A_) dimensions /
    <today's date>".
c) Export WK20_GA_LOD200_v01.step, WK20_GA_LOD200_v01.stl, WK20_GA_LOD200_v01_drawing.pdf and
   .svg, and the native part file WK20_GA_LOD200_v01.
d) Final report:
   - every A_ value with its final value and source ("default", or image + scale reference);
   - all stage check tables;
   - the envelope comparison;
   - anything you could not model.

ATTACHMENTS (optional, only if I attach them)
Photos of this machine. Use them only to refine A_ values (rule 2) and to confirm:
- the operator-cab side;
- the handle type;
- the number of teeth;
- the gantry shape.
Scale only against V_ dimensions.

===================== PROMPT END =====================
```

## Photos worth attaching (only with permission; none of these should show people)

From `reference/Photos_and_Videos/` in the main repo folder (git-ignored):

| Photo | Shows | Refines |
|-|-|-|
| IMG20261008125059.jpg | whole front end, side elevation | boom depth, shipper-shaft position, gantry apex, handle type |
| IMG20261008113156.jpg, 113158, 113206 | crawler assembly and shoes | A_track_ht, carbody |
| IMG20261008120446.jpg, 120454, 120528 | deck side skirt, counterweight box | A_cw_front, A_cw_top, A_deck_top |
| IMG20261009104120.jpg to 104125 | dipper lip and teeth | A_teeth_n, A_dip_wid, tooth size |

Open each photo yourself before attaching it. The descriptions above come from
`reference/media_asset_utilization_plan.md` and have not been re-checked.
