# WK-20 motion model - report (v02)

Built 2026-11-25 19:03 with SolidWorks 34.3.2 by `cad/build_wk20_envelope.ps1 -Mode motion` from `cad/wk20_envelope_params.json`.
Same geometry as the static envelope model (LOD 200, **NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move.

## Moving groups and joints

| Part | Contents | Moves by |
|-|-|-|
| WK20_lower_v02 | crawlers, carbody, swing circle | fixed to ground |
| WK20_upper_v02 | deck, house, counterweight, cab, gantry, boom, sheave, shipper shaft, suspension ropes | swing (revolute, vertical axis, unlimited) |
| WK20_saddle_v02 | saddle blocks | handle pitch q3 (revolute about the shipper shaft, -45 to +25 deg) |
| WK20_front_v02 | handle legs, dipper, teeth, bail | crowd d4 (prismatic through the saddle, 4200 to 8800 mm) |
| WK20_hoist_rope_v02 (x4) | hoist rope line | follows bail and sheave in the scripted cycle (length 2862 to 11847 mm) |

Not modelled: propel (tracks), dipper door, rope stretch, rack-and-pinion teeth, hoist drum. Masses and forces are not part of this kinematic model.

## Mates

| Mate | Type | Result |
|-|-|-|
| Swing: vertical axis | COINCIDENT | ok |
| Swing: deck on carbody | COINCIDENT | ok |
| Pitch: shipper shaft axis | COINCIDENT | ok |
| Pitch: machine centre plane | COINCIDENT | ok |
| Crowd: handle axis | COINCIDENT | ok |
| Crowd: machine centre plane | COINCIDENT | ok |
| Crowd limit d4 | DISTANCE [4200..8800 mm] | ok |
| Pitch limit q3 (point 1 m along handle) | DISTANCE [7137..8267 mm] | ok |

## Duty cycle (92 frames)

| Key frame | Swing deg | q3 deg | d4 mm | Tooth tip fwd / up / lat mm | Tip radius mm | Hoist rope mm | Collisions |
|-|-|-|-|-|-|-|-|
| 1 Start: teeth at the floor | 0 | -45 | 7250 | 13456 / -5 / 0 | 13456 | 11847 | none |
| 2 Crowd out | 0 | -20 | 8800 | 17653 / 2800 / 0 | 17653 | 9298 | none |
| 3 Hoisted through the bank | 0 | 15 | 8800 | 18674 / 9648 / 0 | 18674 | 3298 | none |
| 4 Crowd retracted | 0 | 15 | 7000 | 16936 / 9182 / 0 | 16936 | 2866 | none |
| 5 Swung 90 deg | 90 | 15 | 7000 | 0 / 9182 / -16936 | 16936 | 2866 | none |
| 6 Dump | 90 | 15 | 7000 | 0 / 9182 / -16936 | 16936 | 2866 | none |
| 7 Back at the face | 0 | -45 | 7250 | 13456 / -5 / 0 | 13456 | 11847 | none |
| 8 Reference pose | 0 | 0 | 6500 | 16454 / 6644 / 0 | 16454 | 5100 | none |

Tooth tip over the cycle: height -5 to 9648 mm, largest radius from the swing axis 18816 mm.

Collisions (moving groups against the machine, pins in bores excluded): none in any frame.

## Checks

| Item | Target | Measured | Tolerance | Result |
|-|-|-|-|-|
| Transforms match the built geometry (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Displayed pose matches the commanded pose (tooth tip, worst key frame) | 0 | 0 | +/-1 mm | PASS |
| Frames with collisions in the duty cycle | 0 | 0 | +/-0 frames | PASS |
| Mates restored without moving the parts (tooth tip at reference pose) | 0 | 0 | +/-1 mm | PASS |

## How to move it yourself

Open `WK20_motion_v02.SLDASM`. Drag the house to swing; drag the dipper to pitch the handle and to crowd it in and out (the limit mates stop it at the ranges above). The hoist ropes only follow in the scripted cycle: rerun with `-Mode motion`.
