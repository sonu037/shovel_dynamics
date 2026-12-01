# WK-20 motion model - report (v04)

Built 2026-12-01 02:54 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/wk20_envelope_params_v04.json`.
Same geometry as the v03 static model (**NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move. Kinematics only: no masses or forces.
Model by: SONU (name plate on the right-hand house wall).

## Degrees of freedom

| Motion | Real machine | In this model |
|-|-|-|
| Propel | two crawlers, each driven by its own motor through the rear tumbler: travel and steer (non-holonomic: no sideways slide) | lower works on the ground with a planar mate (3 DOF); the script drives the left and right belt advances and moves the machine by exact differential-drive kinematics |
| Belts | each belt circulates round tumbler and idler; ground-run shoes stand still on the ground | 80 shoe parts (with pins) placed on the belt path every frame; tumblers and idlers turn by belt advance / pitch radius |
| Swing | revolute about the vertical centre line, unlimited | revolute mate pair |
| Hoist and handle pitch q3 | the hoist drum winds rope in or pays it out; the dipper hangs on the ropes, so the handle angle about the shipper shaft follows from the rope length and the crowd | every frame is given a hoist rope length and a crowd; the script solves the handle angle the rope holds (bisection on the rope geometry: straight run to the sheave tangent plus the wrap). Saved assembly: a distance mate from the equalizer pin to the sheave shaft stands for the rope, so dragging the handle crowds it and the handle pitches to keep the rope length; -45 to +25 deg limit |
| Crowd d4 | rack and pinion through the saddle blocks | prismatic, 4200 to 8800 mm limit |
| Dipper pitch | dipper pinned to the handle ends; two adjustable pitch braces set its angle (changed in the workshop, not while digging) | dipper and braces are their own parts: pin mates at the handle pins and at both brace ends, so the braces fix the pitch at 22.1 deg nose-up |
| Dipper door | hinged at its top; tripped open by the trip rope, closes under gravity when the dipper is lowered | revolute about the hinge axis; opened to 55 deg at dump by the script |
| Ropes | hoist ropes and trip rope pay out and in | rope parts re-lengthened every frame (hoist 1996-10171 mm, trip 3152-10032 mm) |

Not from evidence: no field video shows propel or the door opening. Propel distance (4000 mm), pivot angle (20 deg) and door angle are assumptions to show the mechanism.

## Dig pass through the coal muck pile (driven by hoist rope and crowd)

Coal muck pile (assumed): blasted coal at its angle of repose 40 deg, toe 14500 mm from the swing axis, crest 9000 mm high, with 200 fragment lumps (300-900 mm) half buried in the slope. The teeth ease in from the toe to a cut 1400 mm deep (normal to the slope), run along the slope to 1000 mm, then turn up at 65 deg and leave the pile at 3919 mm; cut slot 3940 mm wide (the dipper with its bail arms). On a pile this flat the crowd reach limits one pass: the face at the exit height is already near the dipper's furthest reach, so the shovel digs the lower pile and propels forward as the upper pile slides down. Each step takes as long as the slower drive needs at its spec speed (hoist rope 1.58 m/s, crowd 0.54 m/s, both V).

| Row | Tooth tip fwd / up mm | Handle angle deg (from the rope) | Crowd mm | Hoist rope paid out mm | Time s |
|-|-|-|-|-|-|
| 0 | 14500 / 0 | -44.5 | 6895 | 12468 | 0.0 |
| 1 | 15512 / 226 | -40.1 | 7450 | 12228 | 1.0 |
| 2 | 16369 / 452 | -36.5 | 7949 | 12038 | 2.0 |
| 3 | 17072 / 677 | -33.7 | 8367 | 11877 | 2.7 |
| 4 | 17621 / 903 | -31.4 | 8687 | 11728 | 3.3 |
| 5 | 17869 / 1129 | -29.9 | 8771 | 11554 | 3.5 |
| 6 | 17975 / 1355 | -28.8 | 8742 | 11364 | 3.6 |
| 7 | 18080 / 1581 | -27.6 | 8717 | 11175 | 3.7 |
| 8 | 18185 / 1806 | -26.5 | 8697 | 10987 | 3.8 |
| 9 | 18291 / 2032 | -25.3 | 8682 | 10802 | 4.0 |
| 10 | 18396 / 2258 | -24.2 | 8672 | 10617 | 4.1 |
| 11 | 18501 / 2484 | -23.0 | 8667 | 10435 | 4.2 |
| 12 | 18606 / 2709 | -21.9 | 8667 | 10254 | 4.3 |
| 13 | 18712 / 2935 | -20.7 | 8672 | 10075 | 4.4 |
| 14 | 18817 / 3161 | -19.6 | 8682 | 9897 | 4.5 |
| 15 | 18922 / 3387 | -18.5 | 8696 | 9721 | 4.6 |
| 16 | 19028 / 3613 | -17.3 | 8716 | 9547 | 4.7 |
| 17 | 19133 / 3838 | -16.2 | 8741 | 9375 | 4.9 |
| 18 | 19192 / 4064 | -15.1 | 8727 | 9193 | 5.0 |
| 19 | 19226 / 4290 | -14.1 | 8693 | 9007 | 5.1 |
| 20 | 19260 / 4516 | -13.0 | 8663 | 8822 | 5.2 |
| 21 | 19294 / 4742 | -12.0 | 8637 | 8638 | 5.3 |
| 22 | 19328 / 4967 | -10.9 | 8616 | 8455 | 5.4 |
| 23 | 19362 / 5193 | -9.8 | 8598 | 8273 | 5.6 |
| 24 | 19395 / 5419 | -8.8 | 8585 | 8092 | 5.7 |

Pass: 5.7 s at the spec drive speeds (hoist rope 4376 mm paid in, crowd 6895 to 8585 mm). Material dug: 17.33 m3 (cut layer removed band by band as the teeth pass), 14.7 t at 0.85 t/m3 (rated 36 t in 20 m3). Payload drawn in the dipper at the end of the pass: 16.88 m3. Cutting clearance: the tooth path is at least 20.6 deg steeper than the tooth line inside the bank. In the pass the tooth points touched the bank beyond the cut 42 times (allowed: they lead the cut) and the dipper was inside the cut layer still standing 932 times (allowed: it is digging it); anything else touching the bank counts as a collision above.

## Dump into the truck

Dump pose: swing 90 deg, handle 15 deg, crowd 7000 mm (hoist rope 4183 mm). The trip rope pulls the latch bar out of its catch; the door, hinged under the header, swings open 55 deg under its own weight and the load's, and the load falls into the truck. The opening is 14993 mm from the swing axis (spec maximum dumping radius 17500 mm, V); the open door's lower edge is 7598 mm up, and over the whole working range it reaches 9444 mm at handle 25 deg, crowd 8800 mm (spec maximum dumping height, door open, 9070 mm, V). The truck (generic, assumed sizes: body top 6500 mm) stands under the opening; the least gap from the dipper and open door to the body top is 935 mm. The dipper floor slopes about 47 deg down towards the open door at this pose, so the load slides out.

Kinematics only: the bank does not resist, the load does not flow (it is drawn in layers in the dipper, as a stream at the dump and as a heap in the truck), and nothing here is a force. Digging forces and the fill of a real dipper belong in M1 or a discrete-element model.

## Mates

| Mate | Type | Result |
|-|-|-|
| Propel: crawlers on the ground (planar) | COINCIDENT | ok |
| Swing: vertical axis | COINCIDENT | ok |
| Swing: deck on carbody | COINCIDENT | ok |
| Pitch: shipper shaft axis | COINCIDENT | ok |
| Pitch: machine centre plane | COINCIDENT | ok |
| Crowd: handle axis | COINCIDENT | ok |
| Crowd: machine centre plane | COINCIDENT | ok |
| Crowd limit d4 | DISTANCE [4200..8800 mm] | ok |
| Pitch limit q3 (point 1 m along handle) | DISTANCE [7137..8267 mm] | ok |
| Dipper: handle-to-dipper pins | COINCIDENT | ok |
| Dipper: centre plane | COINCIDENT | ok |
| Pitch braces: handle-end pins | COINCIDENT | ok |
| Pitch braces: centre plane | COINCIDENT | ok |
| Pitch brace tubes: dipper-end pins | COINCIDENT | ok |
| Pitch braces: rod slides in its tube | CONCENTRIC [0 mm] | ok |
| Pitch braces: length between pins (sets the pitch; change it to re-pitch the dipper) | DISTANCE [0..0 mm] | ok |
| Bail: turns on its side pins | COINCIDENT | ok |
| Bail: centre plane | COINCIDENT | ok |
| Door: hinge axis | COINCIDENT | ok |
| Door: centre plane | COINCIDENT | ok |
| Door: opens outwards to its stop | DISTANCE [68..1921 mm] | ok |
| Latch bar: centre plane | COINCIDENT | ok |
| Latch bar: slides in its guide | COINCIDENT | ok |
| Latch bar: travel limit | DISTANCE [2795..3001 mm] | ok |
| Trip bell crank: pivot | COINCIDENT | ok |
| Trip bell crank: centre plane | COINCIDENT | ok |
| Trip bell crank: turn limit | DISTANCE [999..1155 mm] | ok |
| Hoist: the rope holds the dipper (bail pin to sheave shaft) | DISTANCE [6488 mm] | ok |
| Tumbler right: axle | COINCIDENT | ok |
| Tumbler right: track plane | COINCIDENT | ok |
| Tumbler left: axle | COINCIDENT | ok |
| Tumbler left: track plane | COINCIDENT | ok |
| Idler right: axle | COINCIDENT | ok |
| Idler right: track plane | COINCIDENT | ok |
| Idler left: axle | COINCIDENT | ok |
| Idler left: track plane | COINCIDENT | ok |

## Belts as chain patterns (after the scripted cycle)

Method from the tank-track tutorial the user supplied (SolidWorks Chain Component Pattern): a closed path sketch round tumbler and idler on each crawler, one seed shoe, Distance pitch = shoe pitch, dynamic. A pattern is kept only if every instance lands on the scripted belt positions; otherwise the scripted shoes stay.

| Crawler | Result |
|-|-|
| Right crawler | not created (Specified cast is not valid.); the 40 scripted shoes stay |
| Left crawler | not created (Specified cast is not valid.); the 40 scripted shoes stay |

## Cycle (173 frames)

| Key frame | Swing deg | q3 deg | d4 mm | Door deg | Machine x / z mm / heading deg | Belt advance L / R mm | Tip radius mm | Hoist rope mm | Collisions |
|-|-|-|-|-|-|-|-|-|-|
| 1 Start: teeth at the toe of the bank | 0 | -45 | 6895 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10171 | none |
| 2 Digging: hoist and crowd drive the teeth through the bank | 0 | -22 | 8667 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18606 | 8246 | none |
| 3 Out of the bank, dipper full | 0 | -9 | 8585 | 0 | 0 / 0 / 0.0 | 0 / 0 | 19395 | 6171 | none |
| 4 Hoisted and retracted to carry | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1996 | none |
| 5 Swung 90 deg over the truck | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1996 | none |
| 6 Trip: the rope pulls the latch bar out of its catch | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1996 | none |
| 7 Dump: the door falls open, the load drops into the truck | 90 | 15 | 7000 | 55 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1996 | none |
| 8 Swung back to the face, door shut | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1996 | none |
| 9 Lowered along the cut to the toe, latch bar back in its catch | 0 | -45 | 6895 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10171 | none |
| 10 Reference pose, latch bar back in its catch | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17539 | 4156 | none |
| 11 Propel back from the face | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 17539 | 4156 | none |
| 12 Pivot left about the left crawler | 0 | 0 | 6500 | 0 | -2736 / -223 / 20.0 | -4000 / -1420 | 17539 | 4156 | none |
| 13 Pivot back | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 17539 | 4156 | none |
| 14 Propel forward to the start | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17539 | 4156 | none |

Tooth tip over the cycle (machine frame): height 0 to 10091 mm, largest radius from the swing axis 19395 mm. Shoe-against-wheel/frame checks ran on 44 propel frames.

Collisions (moving groups against each other; pins in their bores, door hinge and the ground excluded): none in any frame.

## Checks

| Item | Target | Measured | Tolerance | Result |
|-|-|-|-|-|
| Transforms match the built geometry (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Displayed pose matches the commanded pose (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Frames with collisions (cycle and propel) | 0 | 0 | +/-0 frames | PASS |
| Cached collision check = full check (every key frame) | 0 | 0 | +/-0 key frames | PASS |
| Machine back at the start after propel (position) | 0 | 0 | +/-1 mm | PASS |
| Machine back at the start after propel (heading) | 0 | 0 | +/-0.01 deg | PASS |
| Pivot turn: left crawler centre stays put | 0 | 0 | +/-1 mm | PASS |
| Straight propel: ground-run shoe does not slide (shoe 25 right) | 0 | 0 | +/-1 mm | PASS |
| Hoist rope drives the handle: angle solved from the rope length at every frame (rope length error, worst) | 0 | 0 | +/-0.5 mm | PASS |
| Dig pass: tooth tip on the planned cut at every pass frame (worst, from the transforms) | 0 | 0 | +/-1 mm | PASS |
| Material dug in one pass (cut-layer bands removed, measured) | 17.341 | 17.334 | +/-0.867050389069388 m3 | PASS |
| Dipper payload at the end of the pass = material dug (within one layer, measured) | 0 | 0.455 | +/-2.98300412664876 m3 | PASS |
| Dump: dipper and open door clear the truck body top (least gap 935 mm, at least 300; 1 = yes) | 1 | 1 | +/-0  | PASS |
| Dump: the load leaves the dipper and is in the truck after the door opens (1 = yes) | 1 | 1 | +/-0  | PASS |
| Mates restored without moving the parts (tooth tip at reference pose) | 0 | 0 | +/-1 mm | PASS |
| Saved hoist rope file: length on disk = reference-pose length | 4156.133 | 4156.133 | +/-1 mm | PASS |
| Saved trip rope file: length on disk = reference-pose length | 5693.819 | 5693.819 | +/-1 mm | PASS |

## How to move it yourself

Open `WK20_motion_study_v04.SLDASM`. Drag the house to swing, the dipper to pitch and crowd, the door to open it about its hinge, the wheels to turn them, and the crawlers to slide the machine over the ground (the planar mate allows any direction; the real machine cannot slide sideways). Belt shoes and ropes only follow in the scripted cycle: rerun with `-Mode motion -ParamFile wk20_envelope_params_v04.json -Version v04`.
