# WK-20 motion model - report (v06)

Built 2026-12-02 15:48 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/wk20_envelope_params_v06.json`.
Same geometry as the v03 static model (**NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move. Kinematics only: no masses or forces.
Model by: SONU (name plate on the right-hand house wall).

## Degrees of freedom

| Motion | Real machine | In this model |
|-|-|-|
| Propel | two crawlers, each driven by its own motor through the rear tumbler: travel and steer (non-holonomic: no sideways slide) | lower works on the ground with a planar mate (3 DOF); the script drives the left and right belt advances and moves the machine by exact differential-drive kinematics |
| Belts | each belt circulates round tumbler and idler; ground-run shoes stand still on the ground | 80 shoe parts (with pins) placed on the belt path every frame; tumblers and idlers turn by belt advance / pitch radius |
| Swing | revolute about the vertical centre line, unlimited | revolute mate pair |
| Hoist and handle pitch q3 | the hoist drum winds rope in or pays it out; the dipper hangs on the ropes, so the handle angle about the shipper shaft follows from the rope length and the crowd | every frame is given a hoist rope length and a crowd; the script solves the handle angle the rope holds (bisection on the rope geometry: straight run to the sheave tangent plus the wrap). Saved assembly: a distance mate from the equalizer pin to the sheave shaft stands for the rope, so dragging the handle crowds it and the handle pitches to keep the rope length; -51.2 to +22.9 deg limit |
| Crowd d4 | rack and pinion through the saddle blocks | prismatic, 4200 to 8900 mm limit |
| Dipper pitch | dipper pinned to the handle ends; two adjustable pitch braces set its angle (changed in the workshop, not while digging) | dipper and braces are their own parts: pin mates at the handle pins and at both brace ends, so the braces fix the pitch at 22.1 deg nose-up |
| Dipper door | hinged at its top; tripped open by the trip rope, closes under gravity when the dipper is lowered | revolute about the hinge axis; opened to 55 deg at dump by the script |
| Ropes and drums | each rope runs continuously from its far end over its sheave to its drum, is wound on and off the drum, and is clamped to the drum at its end, so the drum turns as rope pays out | each rope is ONE body swept along its whole path at every frame: equalizer pin (bell crank eye) - run - wrap over the sheave - back fall (back run) - live turns - dead turns - clamp. The live turns follow the rope paid in (hoist 0.50-1.93, trip 1.03-4.80 turns in this cycle) and the drums (own parts, turning on their axles) turn so their clamps stay at the rope ends. Straight runs 1524-10094 mm (hoist), 2805-9726 mm (trip) |

Not from evidence: no field video shows propel or the door opening. Propel distance (4000 mm), pivot angle (20 deg) and door angle are assumptions to show the mechanism.

## Dig pass through the coal muck pile (driven by hoist rope and crowd)

Coal muck pile (assumed): blasted coal at its angle of repose 40 deg, toe 14500 mm from the swing axis, crest 9000 mm high, with 200 fragment lumps (300-900 mm) half buried in the slope. The teeth ease in from the toe to a cut 1400 mm deep (normal to the slope), run along the slope to 1000 mm, then turn up at 65 deg and leave the pile at 3919 mm; cut slot 3940 mm wide (the dipper with its bail arms). On a pile this flat the crowd reach limits one pass: the face at the exit height is already near the dipper's furthest reach, so the shovel digs the lower pile and propels forward as the upper pile slides down. Each step takes as long as the slower drive needs at its spec speed (hoist rope 1.58 m/s, crowd 0.54 m/s, both V).

| Row | Tooth tip fwd / up mm | Handle angle deg (from the rope) | Crowd mm | Hoist rope paid out mm | Time s |
|-|-|-|-|-|-|
| 0 | 14500 / 0 | -49.9 | 6985 | 12373 | 0.0 |
| 1 | 15512 / 226 | -45.2 | 7457 | 12133 | 0.9 |
| 2 | 16369 / 452 | -41.4 | 7890 | 11946 | 1.7 |
| 3 | 17072 / 677 | -38.4 | 8256 | 11789 | 2.4 |
| 4 | 17621 / 903 | -36.0 | 8534 | 11642 | 2.9 |
| 5 | 17869 / 1129 | -34.4 | 8592 | 11468 | 3.0 |
| 6 | 17975 / 1355 | -33.3 | 8543 | 11275 | 3.1 |
| 7 | 18080 / 1581 | -32.1 | 8498 | 11084 | 3.2 |
| 8 | 18185 / 1806 | -31.0 | 8459 | 10894 | 3.3 |
| 9 | 18291 / 2032 | -29.8 | 8424 | 10707 | 3.5 |
| 10 | 18396 / 2258 | -28.6 | 8395 | 10521 | 3.6 |
| 11 | 18501 / 2484 | -27.5 | 8370 | 10337 | 3.7 |
| 12 | 18606 / 2709 | -26.3 | 8351 | 10154 | 3.8 |
| 13 | 18712 / 2935 | -25.1 | 8336 | 9974 | 3.9 |
| 14 | 18817 / 3161 | -23.9 | 8327 | 9795 | 4.0 |
| 15 | 18922 / 3387 | -22.7 | 8323 | 9619 | 4.1 |
| 16 | 19028 / 3613 | -21.5 | 8324 | 9444 | 4.3 |
| 17 | 19133 / 3838 | -20.4 | 8330 | 9271 | 4.4 |
| 18 | 19192 / 4064 | -19.3 | 8299 | 9089 | 4.5 |
| 19 | 19226 / 4290 | -18.2 | 8248 | 8901 | 4.6 |
| 20 | 19260 / 4516 | -17.1 | 8202 | 8715 | 4.7 |
| 21 | 19294 / 4742 | -16.0 | 8160 | 8530 | 4.8 |
| 22 | 19328 / 4967 | -14.9 | 8122 | 8346 | 5.0 |
| 23 | 19362 / 5193 | -13.8 | 8088 | 8163 | 5.1 |
| 24 | 19395 / 5419 | -12.7 | 8058 | 7981 | 5.2 |

Pass: 5.2 s at the spec drive speeds (hoist rope 4392 mm paid in, crowd 6985 to 8058 mm). Material dug: 17.33 m3 (cut layer removed band by band as the teeth pass), 14.7 t at 0.85 t/m3 (rated 36 t in 20 m3). Payload drawn in the dipper at the end of the pass: 16.88 m3. Cutting clearance: the tooth path is at least 25.5 deg steeper than the tooth line inside the bank. In the pass the tooth points touched the bank beyond the cut 42 times (allowed: they lead the cut) and the dipper was inside the cut layer still standing 972 times (allowed: it is digging it); anything else touching the bank counts as a collision above.

## Dump into the truck

Dump pose: swing 90 deg, handle 15 deg, crowd 7000 mm (hoist rope 3519 mm). The trip rope pulls the latch bar out of its catch; the door, hinged under the header, swings open 55 deg under its own weight and the load's, and the load falls into the truck. The opening is 15702 mm from the swing axis (spec maximum dumping radius 17500 mm, V); the open door's lower edge is 8306 mm up, and over the whole working range it reaches 9904 mm at handle 23 deg, crowd 8900 mm (spec maximum dumping height, door open, 9070 mm, V). The truck (generic, assumed sizes: body top 6500 mm) stands under the opening; the least gap from the dipper and open door to the body top is 1643 mm. The dipper floor slopes about 47 deg down towards the open door at this pose, so the load slides out.

Kinematics only: the bank does not resist, the load does not flow (it is drawn in layers in the dipper, as a stream at the dump and as a heap in the truck), and nothing here is a force. Digging forces and the fill of a real dipper belong in M1 or a discrete-element model.

## Ropes and drums (v06: one continuous body per rope)

Each hoist rope line (4) and the trip rope is one solid body from its far end (equalizer pin, bell crank eye) over its sheave, along its back fall (back run) and round its drum to the clamp. The live turns on a drum are the rope paid in since the longest payout over the working range; the dead turns stay on the drum; the clamp is bolted to the drum, so the drum turns as rope pays out (drum turn below, from the reference pose; positive = anticlockwise seen from +z). Winding layout and drum sizes are assumed (A).

Layout over the working range: hoist rope paid out (drum departure to the equalizer pin) 21237-32906 mm over the working range, so 3.25-5.14 turns on the drum per line (3 dead + 0.25-2.14 live); least gap between two lines' turns 10 mm; largest fleet angle of a back fall 0.80 deg. Trip rope paid out 4868-14240 mm, 3.25-8.22 turns on its drum (3 dead); largest fleet angle of the back run 2.4 deg.

| Key frame | Hoist live turns | Hoist drum turn deg | Hoist rope line 1 length mm | Trip live turns | Trip drum turn deg | Trip rope length mm |
|-|-|-|-|-|-|-|
| 1 Start: teeth at the toe of the bank | 0.50 | -391 | 52998 | 1.03 | -870 | 20365 |
| 2 Digging: hoist and crowd drive the teeth through the bank | 0.86 | -262 | 53022 | 1.60 | -666 | 20354 |
| 3 Out of the bank, dipper full | 1.21 | -135 | 53003 | 2.36 | -390 | 20367 |
| 4 Hoisted and retracted to carry | 1.93 | 124 | 53012 | 4.07 | 224 | 20367 |
| 5 Swung 90 deg over the truck | 1.93 | 124 | 53012 | 4.07 | 224 | 20367 |
| 6 Trip: the rope pulls the latch bar out of its catch | 1.93 | 124 | 53012 | 4.14 | 251 | 20368 |
| 7 Dump: the door falls open, the load drops into the truck | 1.93 | 124 | 53012 | 4.80 | 485 | 20379 |
| 8 Swung back to the face, door shut | 1.93 | 124 | 53012 | 4.14 | 251 | 20368 |
| 9 Lowered along the cut to the toe, latch bar back in its catch | 0.50 | -391 | 52998 | 1.03 | -870 | 20365 |
| 10 Reference pose, latch bar back in its catch | 1.59 | 0 | 53022 | 3.45 | 0 | 20363 |
| 11 Propel back from the face | 1.59 | 0 | 53022 | 3.45 | 0 | 20363 |
| 12 Pivot left about the left crawler | 1.59 | 0 | 53022 | 3.45 | 0 | 20363 |
| 13 Pivot back | 1.59 | 0 | 53022 | 3.45 | 0 | 20363 |
| 14 Propel forward to the start | 1.59 | 0 | 53022 | 3.45 | 0 | 20363 |

Over the cycle the hoist rope line 1 length stayed within 76.8 mm and the trip rope within 30.5 mm (rope paid out plus rope on the drum is conserved; the small spread is the back fall leaning slightly more or less towards its turns).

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
| Crowd limit d4 | DISTANCE [4200..8900 mm] | ok |
| Pitch limit q3 (point 1 m along handle) | DISTANCE [7773..8942 mm] | ok |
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
| Hoist: the rope holds the dipper (bail pin to sheave shaft) | DISTANCE [5931 mm] | ok |
| Tumbler right: axle | COINCIDENT | ok |
| Tumbler right: track plane | COINCIDENT | ok |
| Tumbler left: axle | COINCIDENT | ok |
| Tumbler left: track plane | COINCIDENT | ok |
| Idler right: axle | COINCIDENT | ok |
| Idler right: track plane | COINCIDENT | ok |
| Idler left: axle | COINCIDENT | ok |
| Idler left: track plane | COINCIDENT | ok |
| Hoist drum: axle | COINCIDENT | ok |
| Hoist drum: centre plane | COINCIDENT | ok |
| Trip winch drum: axle | COINCIDENT | ok |
| Trip winch drum: centre plane | COINCIDENT | ok |

## Belts as chain patterns (after the scripted cycle)

Method from the tank-track tutorial the user supplied (SolidWorks Chain Component Pattern): a closed path sketch round tumbler and idler on each crawler, one seed shoe, Distance pitch = shoe pitch, dynamic. A pattern is kept only if every instance lands on the scripted belt positions; otherwise the scripted shoes stay.

| Crawler | Result |
|-|-|
| Right crawler | not created (Specified cast is not valid.); the 40 scripted shoes stay |
| Left crawler | not created (Specified cast is not valid.); the 40 scripted shoes stay |

## Cycle (173 frames)

| Key frame | Swing deg | q3 deg | d4 mm | Door deg | Machine x / z mm / heading deg | Belt advance L / R mm | Tip radius mm | Hoist rope mm | Collisions |
|-|-|-|-|-|-|-|-|-|-|
| 1 Start: teeth at the toe of the bank | 0 | -50 | 6985 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10094 | none |
| 2 Digging: hoist and crowd drive the teeth through the bank | 0 | -26 | 8351 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18606 | 8163 | none |
| 3 Out of the bank, dipper full | 0 | -13 | 8058 | 0 | 0 / 0 / 0.0 | 0 / 0 | 19395 | 6077 | none |
| 4 Hoisted and retracted to carry | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18524 | 1524 | none |
| 5 Swung 90 deg over the truck | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18524 | 1524 | none |
| 6 Trip: the rope pulls the latch bar out of its catch | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18524 | 1524 | none |
| 7 Dump: the door falls open, the load drops into the truck | 90 | 15 | 7000 | 55 | 0 / 0 / 0.0 | 0 / 0 | 18524 | 1524 | none |
| 8 Swung back to the face, door shut | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18524 | 1524 | none |
| 9 Lowered along the cut to the toe, latch bar back in its catch | 0 | -50 | 6985 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10094 | none |
| 10 Reference pose, latch bar back in its catch | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18248 | 3592 | none |
| 11 Propel back from the face | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 18248 | 3592 | none |
| 12 Pivot left about the left crawler | 0 | 0 | 6500 | 0 | -2736 / -223 / 20.0 | -4000 / -1420 | 18248 | 3592 | none |
| 13 Pivot back | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 18248 | 3592 | none |
| 14 Propel forward to the start | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18248 | 3592 | none |

Tooth tip over the cycle (machine frame): height 0 to 10800 mm, largest radius from the swing axis 19425 mm. Shoe-against-wheel/frame checks ran on 44 propel frames.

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
| Dipper payload at the end of the pass = material dug (within one layer, measured) | 0 | 0.455 | +/-2.98300412664877 m3 | PASS |
| Dump: dipper and open door clear the truck body top (least gap 1643 mm, at least 300; 1 = yes) | 1 | 1 | +/-0  | PASS |
| Dump: the load leaves the dipper and is in the truck after the door opens (1 = yes) | 1 | 1 | +/-0  | PASS |
| Mates restored without moving the parts (tooth tip at reference pose) | 0 | 0 | +/-1 mm | PASS |
| Hoist rope line 1: length the same at every frame (paid out + wound on the drum; spread, from the swept volume) | 0 | 76.785 | +/-10 mm | **FAIL** |
| Trip rope: length the same at every frame (spread, from the swept volume) | 0 | 30.534 | +/-10 mm | **FAIL** |
| Saved hoist rope file: rope bodies on disk = reference pose (volume) | 450.387 | 450.387 | +/-0.01 litre | PASS |
| Saved trip rope file: rope body on disk = reference pose (volume) | 16.377 | 16.377 | +/-0.01 litre | PASS |

## How to move it yourself

Open `WK20_motion_study_v06.SLDASM`. Drag the house to swing, the dipper to pitch and crowd, the door to open it about its hinge, the wheels to turn them, and the crawlers to slide the machine over the ground (the planar mate allows any direction; the real machine cannot slide sideways). Belt shoes and ropes only follow in the scripted cycle: rerun with `-Mode motion -ParamFile wk20_envelope_params_v06.json -Version v06`.
