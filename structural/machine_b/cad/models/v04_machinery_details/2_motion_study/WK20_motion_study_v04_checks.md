# WK-20 motion model - report (v04)

Built 2026-11-30 19:22 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/wk20_envelope_params_v04.json`.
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
| Ropes | hoist ropes and trip rope pay out and in | rope parts re-lengthened every frame (hoist 1861-10826 mm, trip 3152-10032 mm) |

Not from evidence: no field video shows propel or the door opening. Propel distance (4000 mm), pivot angle (20 deg) and door angle are assumptions to show the mechanism.

## Dig pass through the bank (driven by hoist rope and crowd)

Bank (assumed): toe 14500 mm from the swing axis, face 65 deg, 8000 mm high, cut slot 3940 mm wide (the dipper with its bail arms). The teeth follow a cut 620 mm deep (normal to the face), easing in from the toe over 1500 mm and rising 1500 mm above the top. Each step of the pass takes as long as the slower drive needs at its spec speed (hoist rope 1.58 m/s, crowd 0.54 m/s, both V).

| Row | Tooth tip fwd / up mm | Handle angle deg (from the rope) | Crowd mm | Hoist rope paid out mm | Time s |
|-|-|-|-|-|-|
| 0 | 14500 / 0 | -44.5 | 6895 | 12996 | 0.0 |
| 1 | 14998 / 396 | -41.1 | 6959 | 12562 | 0.3 |
| 2 | 15401 / 792 | -38.1 | 6988 | 12149 | 0.5 |
| 3 | 15708 / 1188 | -35.4 | 6972 | 11748 | 0.8 |
| 4 | 15922 / 1583 | -33.0 | 6903 | 11354 | 1.0 |
| 5 | 16107 / 1979 | -30.7 | 6828 | 10965 | 1.3 |
| 6 | 16292 / 2375 | -28.3 | 6771 | 10584 | 1.5 |
| 7 | 16476 / 2771 | -25.9 | 6732 | 10210 | 1.8 |
| 8 | 16661 / 3167 | -23.5 | 6711 | 9844 | 2.0 |
| 9 | 16845 / 3563 | -21.2 | 6708 | 9485 | 2.2 |
| 10 | 17030 / 3958 | -18.8 | 6724 | 9133 | 2.4 |
| 11 | 17214 / 4354 | -16.4 | 6757 | 8788 | 2.7 |
| 12 | 17399 / 4750 | -14.1 | 6809 | 8450 | 2.9 |
| 13 | 17584 / 5146 | -11.7 | 6878 | 8119 | 3.1 |
| 14 | 17768 / 5542 | -9.5 | 6965 | 7794 | 3.3 |
| 15 | 17953 / 5938 | -7.2 | 7069 | 7475 | 3.5 |
| 16 | 18137 / 6333 | -5.1 | 7189 | 7162 | 3.7 |
| 17 | 18322 / 6729 | -2.9 | 7325 | 6854 | 4.0 |
| 18 | 18507 / 7125 | -0.9 | 7477 | 6553 | 4.3 |
| 19 | 18691 / 7521 | 1.1 | 7643 | 6258 | 4.6 |
| 20 | 18876 / 7917 | 3.1 | 7824 | 5970 | 4.9 |
| 21 | 18961 / 8313 | 5.0 | 7919 | 5664 | 5.1 |
| 22 | 19021 / 8708 | 6.9 | 8001 | 5355 | 5.3 |
| 23 | 19080 / 9104 | 8.8 | 8095 | 5050 | 5.5 |
| 24 | 19140 / 9500 | 10.6 | 8203 | 4748 | 5.7 |

Pass: 5.7 s at the spec drive speeds (hoist rope 8248 mm paid in, crowd 6895 to 8203 mm). Material dug: 20.21 m3 (cut layer removed band by band as the teeth pass), 36377.5 t at 1800.00 t/m3 (rated 36 t in 20 m3). Payload drawn in the dipper at the end of the pass: 19.44 m3. Cutting clearance: the tooth path is at least 31.8 deg steeper than the tooth line inside the bank. In the pass the tooth points touched the bank beyond the cut 35 times (allowed: they lead the cut) and the dipper was inside the cut layer still standing 816 times (allowed: it is digging it); anything else touching the bank counts as a collision above.

## Dump into the truck

Dump pose: swing 90 deg, handle 15 deg, crowd 7000 mm (hoist rope 4382 mm). The trip rope pulls the latch bar out of its catch; the door, hinged under the header, swings open 55 deg under its own weight and the load's, and the load falls into the truck. The opening is 14993 mm from the swing axis (spec maximum dumping radius 17500 mm, V); the open door's lower edge is 7598 mm up, and over the whole working range it reaches 9444 mm at handle 25 deg, crowd 8800 mm (spec maximum dumping height, door open, 9070 mm, V). The truck (generic, assumed sizes: body top 6500 mm) stands under the opening; the least gap from the dipper and open door to the body top is 935 mm. The dipper floor slopes about 47 deg down towards the open door at this pose, so the load slides out.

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
| Pitch braces: dipper-end pins (brace length sets the pitch) | COINCIDENT | ok |
| Door: hinge axis | COINCIDENT | ok |
| Door: centre plane | COINCIDENT | ok |
| Door: opens outwards to its stop | DISTANCE [68..1921 mm] | ok |
| Latch bar: centre plane | COINCIDENT | ok |
| Latch bar: slides in its guide | COINCIDENT | ok |
| Latch bar: travel limit | DISTANCE [2795..3001 mm] | ok |
| Trip bell crank: pivot | COINCIDENT | ok |
| Trip bell crank: centre plane | COINCIDENT | ok |
| Trip bell crank: turn limit | DISTANCE [999..1155 mm] | ok |
| Hoist: the rope holds the dipper (equalizer pin to sheave shaft) | DISTANCE [4267 mm] | ok |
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

## Cycle (153 frames)

| Key frame | Swing deg | q3 deg | d4 mm | Door deg | Machine x / z mm / heading deg | Belt advance L / R mm | Tip radius mm | Hoist rope mm | Collisions |
|-|-|-|-|-|-|-|-|-|-|
| 1 Start: teeth at the toe of the bank | 0 | -45 | 6895 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10826 | none |
| 2 Digging: hoist and crowd drive the teeth through the bank | 0 | -14 | 6809 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17399 | 6389 | none |
| 3 Out of the bank, dipper full | 0 | 11 | 8203 | 0 | 0 / 0 / 0.0 | 0 / 0 | 19140 | 2906 | none |
| 4 Hoisted and retracted to carry | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1861 | none |
| 5 Swung 90 deg over the truck | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1861 | none |
| 6 Trip: the rope pulls the latch bar out of its catch | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1861 | none |
| 7 Dump: the door falls open, the load drops into the truck | 90 | 15 | 7000 | 55 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1861 | none |
| 8 Swung back to the face, door shut | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17816 | 1861 | none |
| 9 Lowered to the toe, latch bar back in its catch | 0 | -45 | 6895 | 0 | 0 / 0 / 0.0 | 0 / 0 | 14500 | 10826 | none |
| 10 Reference pose, latch bar back in its catch | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17539 | 4142 | none |
| 11 Propel back from the face | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 17539 | 4142 | none |
| 12 Pivot left about the left crawler | 0 | 0 | 6500 | 0 | -2736 / -223 / 20.0 | -4000 / -1420 | 17539 | 4142 | none |
| 13 Pivot back | 0 | 0 | 6500 | 0 | -4000 / 0 / 0.0 | -4000 / -4000 | 17539 | 4142 | none |
| 14 Propel forward to the start | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17539 | 4142 | none |

Tooth tip over the cycle (machine frame): height 0 to 10091 mm, largest radius from the swing axis 19140 mm. Shoe-against-wheel/frame checks ran on 44 propel frames.

Collisions (moving groups against each other; pins in their bores, door hinge and the ground excluded): 2 frames.

| Frame | Swing | q3 | d4 | Bodies |
|-|-|-|-|-|
| 94 | 0 | -20 | 6939 | Adapter_7/Bank_main, Tooth_pin_1/Bank_main, Tooth_pin_4/Bank_main, Adapter_2/Bank_main, Tooth_pin_7/Bank_main, Adapter_6/Bank_main, Lip_shroud_3/Bank_main, Adapter_1/Bank_main, Tooth_pin_2/Bank_main, Lip_shroud_6/Bank_main, Adapter_5/Bank_main, Tooth_pin_5/Bank_main, Lip_shroud_4/Bank_main, Lip_shroud_1/Bank_main, Adapter_4/Bank_main, Shroud_L/Bank_main, Tooth_pin_3/Bank_main, Tooth_pin_6/Bank_main, Shroud_R/Bank_main, Adapter_3/Bank_main, Lip_shroud_5/Bank_main, Lip_shroud_2/Bank_main |
| 95 | 0 | -24.7 | 6930 | Adapter_7/Bank_main, Tooth_pin_1/Bank_main, Tooth_pin_4/Bank_main, Adapter_2/Bank_main, Tooth_pin_7/Bank_main, Adapter_6/Bank_main, Lip_shroud_3/Bank_main, Adapter_1/Bank_main, Tooth_pin_2/Bank_main, Lip_shroud_6/Bank_main, Adapter_5/Bank_main, Tooth_pin_5/Bank_main, Lip_shroud_4/Bank_main, Lip_shroud_1/Bank_main, Adapter_4/Bank_main, Shroud_L/Bank_main, Tooth_pin_3/Bank_main, Tooth_pin_6/Bank_main, Shroud_R/Bank_main, Adapter_3/Bank_main, Lip_shroud_5/Bank_main, Lip_shroud_2/Bank_main |

## Checks

| Item | Target | Measured | Tolerance | Result |
|-|-|-|-|-|
| Transforms match the built geometry (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Displayed pose matches the commanded pose (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Frames with collisions (cycle and propel) | 0 | 2 | +/-0 frames | **FAIL** |
| Cached collision check = full check (every key frame) | 0 | 0 | +/-0 key frames | PASS |
| Machine back at the start after propel (position) | 0 | 0 | +/-1 mm | PASS |
| Machine back at the start after propel (heading) | 0 | 0 | +/-0.01 deg | PASS |
| Pivot turn: left crawler centre stays put | 0 | 0 | +/-1 mm | PASS |
| Straight propel: ground-run shoe does not slide (shoe 25 right) | 0 | 0 | +/-1 mm | PASS |
| Hoist rope drives the handle: angle solved from the rope length at every frame (rope length error, worst) | 0 | 0 | +/-0.5 mm | PASS |
| Dig pass: tooth tip on the planned cut at every pass frame (worst, from the transforms) | 0 | 0 | +/-1 mm | PASS |
| Material dug in one pass (cut-layer bands removed, measured) | 20.215 | 20.21 | +/-1.01075233747846 m3 | PASS |
| Dipper payload at the end of the pass = material dug (within one layer, measured) | 0 | 0.765 | +/-2.98300412664876 m3 | PASS |
| Dump: dipper and open door clear the truck body top (least gap 935 mm, at least 300; 1 = yes) | 1 | 1 | +/-0  | PASS |
| Dump: the load leaves the dipper and is in the truck after the door opens (1 = yes) | 1 | 1 | +/-0  | PASS |
| Mates restored without moving the parts (tooth tip at reference pose) | 0 | 0 | +/-1 mm | PASS |
| Saved hoist rope file: length on disk = reference-pose length | 4142.139 | 4142.139 | +/-1 mm | PASS |
| Saved trip rope file: length on disk = reference-pose length | 5693.819 | 5693.819 | +/-1 mm | PASS |

## How to move it yourself

Open `WK20_motion_study_v04.SLDASM`. Drag the house to swing, the dipper to pitch and crowd, the door to open it about its hinge, the wheels to turn them, and the crawlers to slide the machine over the ground (the planar mate allows any direction; the real machine cannot slide sideways). Belt shoes and ropes only follow in the scripted cycle: rerun with `-Mode motion -ParamFile wk20_envelope_params_v04.json -Version v04`.
