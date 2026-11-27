# WK-20 motion model - report (v04)

Built 2026-11-27 19:25 with SolidWorks 34.3.2 by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/wk20_envelope_params_v04.json`.
Same geometry as the v03 static model (**NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move. Kinematics only: no masses or forces.
Model by: SONU (name plate on the right-hand house wall).

## Degrees of freedom

| Motion | Real machine | In this model |
|-|-|-|
| Propel | two crawlers, each driven by its own motor through the rear tumbler: travel and steer (non-holonomic: no sideways slide) | lower works on the ground with a planar mate (3 DOF); the script drives the left and right belt advances and moves the machine by exact differential-drive kinematics |
| Belts | each belt circulates round tumbler and idler; ground-run shoes stand still on the ground | 80 shoe parts (with pins) placed on the belt path every frame; tumblers and idlers turn by belt advance / pitch radius |
| Swing | revolute about the vertical centre line, unlimited | revolute mate pair |
| Handle pitch q3 | set by the hoist ropes about the shipper shaft | revolute about the shipper shaft, -45 to +25 deg limit |
| Crowd d4 | rack and pinion through the saddle blocks | prismatic, 4200 to 8800 mm limit |
| Dipper door | hinged at its top; tripped open by the trip rope, closes under gravity when the dipper is lowered | revolute about the hinge axis; opened to 55 deg at dump by the script |
| Ropes | hoist ropes and trip rope pay out and in | rope parts re-lengthened every frame (hoist 2116-11381 mm, trip 2524-9049 mm) |

Not from evidence: no field video shows propel or the door opening. Propel distance (4000 mm), pivot angle (20 deg) and door angle are assumptions to show the mechanism.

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
| Door: hinge axis | COINCIDENT | ok |
| Door: centre plane | COINCIDENT | ok |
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

## Cycle (142 frames)

| Key frame | Swing deg | q3 deg | d4 mm | Door deg | Machine x / z mm / heading deg | Belt advance L / R mm | Tip radius mm | Hoist rope mm | Collisions |
|-|-|-|-|-|-|-|-|-|-|
| 1 Start: teeth at the floor | 0 | -45 | 7250 | 0 | 0 / 0 / 0.0 | 0 / 0 | 13915 | 11381 | none |
| 2 Crowd out | 0 | -20 | 8800 | 0 | 0 / 0 / 0.0 | 0 / 0 | 17875 | 8773 | none |
| 3 Hoisted through the bank | 0 | 15 | 8800 | 0 | 0 / 0 / 0.0 | 0 / 0 | 18506 | 2676 | none |
| 4 Crowd retracted | 0 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 16767 | 2121 | none |
| 5 Swung 90 deg | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 16767 | 2121 | none |
| 6 Trip: the rope pulls the latch bar out of its catch | 90 | 15 | 7000 | 0 | 0 / 0 / 0.0 | 0 / 0 | 16767 | 2121 | none |
| 7 Dump: the door falls open | 90 | 15 | 7000 | 55 | 0 / 0 / 0.0 | 0 / 0 | 16767 | 2121 | none |
| 8 Back at the face, door shut | 0 | -45 | 7250 | 0 | 0 / 0 / 0.0 | 0 / 0 | 13915 | 11381 | none |
| 9 Reference pose, latch bar back in its catch | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 16454 | 4400 | none |
| 10 Propel forward | 0 | 0 | 6500 | 0 | 4000 / 0 / 0.0 | 4000 / 4000 | 16454 | 4400 | none |
| 11 Pivot left about the left crawler | 0 | 0 | 6500 | 0 | 5264 / -223 / 20.0 | 4000 / 6580 | 16454 | 4400 | none |
| 12 Pivot back | 0 | 0 | 6500 | 0 | 4000 / 0 / 0.0 | 4000 / 4000 | 16454 | 4400 | none |
| 13 Propel back to the start | 0 | 0 | 6500 | 0 | 0 / 0 / 0.0 | 0 / 0 | 16454 | 4400 | none |

Tooth tip over the cycle (machine frame): height 455 to 10276 mm, largest radius from the swing axis 18767 mm. Shoe-against-wheel/frame checks ran on 44 propel frames.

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
| Straight propel: ground-run shoe does not slide (shoe 32 right) | 0 | 0 | +/-1 mm | PASS |
| Mates restored without moving the parts (tooth tip at reference pose) | 0 | 0 | +/-1 mm | PASS |
| Saved hoist rope file: length on disk = reference-pose length | 4399.788 | 4399.788 | +/-1 mm | PASS |
| Saved trip rope file: length on disk = reference-pose length | 4451.422 | 4451.422 | +/-1 mm | PASS |

## How to move it yourself

Open `WK20_motion_study_v04.SLDASM`. Drag the house to swing, the dipper to pitch and crowd, the door to open it about its hinge, the wheels to turn them, and the crawlers to slide the machine over the ground (the planar mate allows any direction; the real machine cannot slide sideways). Belt shoes and ropes only follow in the scripted cycle: rerun with `-Mode motion -ParamFile wk20_envelope_params_v04.json -Version v04`.
