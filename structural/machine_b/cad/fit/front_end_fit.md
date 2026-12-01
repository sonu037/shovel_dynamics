# WK-20 front end fitted to the OEM working ranges

Generated 2026-12-01 11:49 by `structural/machine_b/cad/fit/fit_front_end.ps1` from `params/wk20_envelope_params_v04.json`. Ranges computed by the build script's own geometry (`WK20.FrontEndRanges`).

Targets: the six ranges of the NCL spec sheet (V), weight 10 mm each, and the dig depth below the floor, 1640 mm from the TYHI list (secondary source), weight 50 mm. Constraints (variants A): the tooth tip reaches the floor within the handle's lower limit, and the straight hoist rope run stays at least 300 mm at the top handle angle.
Definitions (A, to confirm on the OEM drawing): digging radius and height to the tooth tip; floor-level radius = tooth tip on the floor at full crowd; dumping height to the lower edge of the door opened 55 deg; dumping radius to the centre of the dipper's rear opening (variant AD: to the open door's lower edge).

| Variant | RMS of the six ranges, mm | Maximum digging radius | Maximum height of cut | Floor-level radius | Maximum dumping radius | Maximum dumping height | Dumping radius at maximum height | Dig depth below the floor | At bound |
|-|-|-|-|-|-|-|-|-|-|
| F0 | 1567 | -1169 | -897 | +3327 | -653 | +374 | -967 | -231 | - |
| U1 | 572 | -489 | -667 | +83 | +35 | +1123 | +110 | -765 | - |
| A1 | 574 | -491 | -758 | +112 | +34 | +1065 | +118 | -834 | A_q3_min |
| A2 | 410 | -577 | -498 | +77 | +133 | +585 | +249 | -993 | A_q3_min, A_tip_n |
| A3 | 358 | -520 | -347 | +115 | +192 | +519 | +242 | -1166 | A_q3_min, A_d4_max, A_tip_n |
| A4 | 357 | -524 | -322 | +104 | +188 | +536 | +235 | -1169 | A_q3_min, A_d4_max, A_tip_n, A_d5_bail_eq_d |
| P2 | 835 | -1234 | -455 | +1328 | -525 | +333 | -549 | +6 | A_tip_n |
| L2 | 1253 | -1496 | -463 | +2319 | -789 | +139 | -975 | +12 | A_tip_n |
| N1 | 1520 | -361 | -577 | +3560 | +154 | +834 | -60 | -2 | A_d4_max |
| N2 | 1561 | -445 | -273 | +3759 | +260 | +380 | +50 | 0 | A_d4_max, A_tip_n |
| AD | 351 | +188 | -418 | +37 | -319 | +641 | -119 | -1387 | A_q3_min, A_tip_n, A_shipper_n |

Residuals are model minus target, mm.

## F0: no fit: the v04 values

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 19851 | 21020 | -1169 |
| Maximum height of cut | 12643 | 13540 | -897 |
| Floor-level radius | 17097 | 13770 | +3327 |
| Maximum dumping radius | 16847 | 17500 | -653 |
| Maximum dumping height (door open) | 9444 | 9070 | +374 |
| Dumping radius at maximum height | 16333 | 17300 | -967 |
| Dig depth below the floor (secondary source) | 1409 | 1640 | -231 |

Shipper shaft at fwd 7304 / up 7844 mm; dipper pitch 22.1 deg nose-up. Poses: digging radius at q3 2.5 deg; height of cut and dumping height at q3 25.0 / 25.0 deg, d4 8800 / 8800 mm; floor radius at q3 -36.2 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 335 mm (at d4 8000); handle legs' rear end 200 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 849 mm.

## U1: unconstrained: the six ranges only, handle allowed down to -89 deg (shows what the ranges alone ask for)

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 8688 mm | 3000..11500 | +/- 500 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 17.52 deg | 0.00..50.00 | +/- 4.25 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 7224 mm | 6500..8900 | +/- 263 mm |

Held for this variant: `A_q3_min` = -89.

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20531 | 21020 | -489 |
| Maximum height of cut | 12873 | 13540 | -667 |
| Floor-level radius | 13853 | 13770 | +83 |
| Maximum dumping radius | 17535 | 17500 | +35 |
| Maximum dumping height (door open) | 10193 | 9070 | +1123 |
| Dumping radius at maximum height | 17410 | 17300 | +110 |
| Dig depth below the floor (secondary source) | 875 | 1640 | -765 |

Shipper shaft at fwd 9558 / up 10098 mm; dipper pitch 22.1 deg nose-up. Poses: digging radius at q3 2.9 deg; height of cut and dumping height at q3 17.5 / 17.5 deg, d4 7224 / 7224 mm; floor radius at q3 -64.1 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 35 mm (at d4 4594); handle legs' rear end 1776 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 795 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_d4_max); a small value is a combination the ranges hardly see:
- 311.3: [0.059, 0.155, 0.986]
- 245.7: [0.582, 0.797, -0.16]
- 142.4: [0.811, -0.584, 0.044]

## A1: shipper shaft along the boom, handle upper and lower limits, full crowd

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 8675 mm | 3000..11500 | +/- 508 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 17.07 deg | 0.00..50.00 | +/- 4.30 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -80.00 deg **at bound** | -80.00..-30.00 | +/- 172.92 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 7231 mm | 6500..8900 | +/- 267 mm |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20529 | 21020 | -491 |
| Maximum height of cut | 12782 | 13540 | -758 |
| Floor-level radius | 13882 | 13770 | +112 |
| Maximum dumping radius | 17534 | 17500 | +34 |
| Maximum dumping height (door open) | 10135 | 9070 | +1065 |
| Dumping radius at maximum height | 17418 | 17300 | +118 |
| Dig depth below the floor (secondary source) | 806 | 1640 | -834 |

Shipper shaft at fwd 9549 / up 10089 mm; dipper pitch 22.1 deg nose-up. Poses: digging radius at q3 2.9 deg; height of cut and dumping height at q3 17.1 / 17.1 deg, d4 7231 / 7231 mm; floor radius at q3 -63.9 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 94 mm (at d4 4595); handle legs' rear end 1769 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 795 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max); a small value is a combination the ranges hardly see:
- 310.2: [0.064, 0.158, -0.001, 0.985]
- 246.0: [0.579, 0.798, 0.001, -0.166]
- 142.0: [0.812, -0.582, 0.003, 0.04]
- 4.7: [-0.003, 0.001, 1, 0.001]

## A2: A1 plus the dipper pitch

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 8608 mm | 3000..11500 | +/- 478 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 13.56 deg | 0.00..50.00 | +/- 5.80 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -80.00 deg **at bound** | -80.00..-30.00 | +/- 89.31 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 7021 mm | 6500..8900 | +/- 304 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 1357 mm |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20443 | 21020 | -577 |
| Maximum height of cut | 13042 | 13540 | -498 |
| Floor-level radius | 13847 | 13770 | +77 |
| Maximum dumping radius | 17633 | 17500 | +133 |
| Maximum dumping height (door open) | 9655 | 9070 | +585 |
| Dumping radius at maximum height | 17549 | 17300 | +249 |
| Dig depth below the floor (secondary source) | 647 | 1640 | -993 |

Shipper shaft at fwd 9501 / up 10041 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.4 deg; height of cut and dumping height at q3 13.6 / 13.6 deg, d4 7021 / 7021 mm; floor radius at q3 -69.0 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 103 mm (at d4 4507); handle legs' rear end 1979 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 797 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max, A_tip_n); a small value is a combination the ranges hardly see:
- 314.5: [0.115, 0.225, -0.001, 0.942, 0.223]
- 259.4: [0.524, 0.748, 0.002, -0.306, 0.268]
- 141.1: [0.838, -0.537, 0.004, 0.047, -0.087]
- 50.1: [-0.1, -0.319, 0.012, -0.132, 0.933]
- 8.1: [-0.003, 0.005, 1, 0.003, -0.011]

## A3: A2 plus the shipper shaft offset from the boom centre line

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 8775 mm | 3000..11500 | +/- 1799 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 17.10 deg | 0.00..50.00 | +/- 40.55 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -80.00 deg **at bound** | -80.00..-30.00 | +/- 120.42 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 6500 mm **at bound** | 6500..8900 | +/- 4672 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 2971 mm |
| `A_shipper_n` (shipper shaft offset from the boom centre line (+ up)) | 0 mm | -649 mm | -700..700 | +/- 6042 mm |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20500 | 21020 | -520 |
| Maximum height of cut | 13193 | 13540 | -347 |
| Floor-level radius | 13885 | 13770 | +115 |
| Maximum dumping radius | 17692 | 17500 | +192 |
| Maximum dumping height (door open) | 9589 | 9070 | +519 |
| Dumping radius at maximum height | 17542 | 17300 | +242 |
| Dig depth below the floor (secondary source) | 474 | 1640 | -1166 |

Shipper shaft at fwd 10079 / up 9701 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.5 deg; height of cut and dumping height at q3 17.1 / 17.1 deg, d4 6500 / 6500 mm; floor radius at q3 -71.1 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 239 mm (at d4 4250); handle legs' rear end 2500 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 794 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max, A_tip_n, A_shipper_n); a small value is a combination the ranges hardly see:
- 433.0: [-0.132, -0.081, -0.001, 0.721, 0.064, -0.672]
- 272.5: [0.507, 0.686, 0, 0.33, 0.348, 0.205]
- 146.8: [0.83, -0.54, 0.004, 0.011, -0.098, -0.095]
- 49.4: [-0.039, -0.185, 0.016, -0.338, 0.888, -0.248]
- 10.7: [0.174, 0.415, 0.357, -0.471, -0.263, -0.615]
- 7.3: [-0.07, -0.154, 0.934, 0.186, 0.086, 0.239]

## A4: A3 plus the bail length (as many parameters as targets)

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 8775 mm | 3000..11500 | - (as many parameters as targets) |
| `A_q3_max` (handle upper limit) | 25.00 deg | 17.23 deg | 0.00..50.00 | - (as many parameters as targets) |
| `A_q3_min` (handle lower limit) | -45.00 deg | -80.00 deg **at bound** | -80.00..-30.00 | - (as many parameters as targets) |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 6500 mm **at bound** | 6500..8900 | - (as many parameters as targets) |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | - (as many parameters as targets) |
| `A_shipper_n` (shipper shaft offset from the boom centre line (+ up)) | 0 mm | -644 mm | -700..700 | - (as many parameters as targets) |
| `A_d5_bail_eq_d` (bail length, side pins to equalizer pin) | 2250 mm | 1200 mm **at bound** | 1200..2800 | - (as many parameters as targets) |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20496 | 21020 | -524 |
| Maximum height of cut | 13218 | 13540 | -322 |
| Floor-level radius | 13874 | 13770 | +104 |
| Maximum dumping radius | 17688 | 17500 | +188 |
| Maximum dumping height (door open) | 9606 | 9070 | +536 |
| Dumping radius at maximum height | 17535 | 17300 | +235 |
| Dig depth below the floor (secondary source) | 471 | 1640 | -1169 |

Shipper shaft at fwd 10075 / up 9704 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.5 deg; height of cut and dumping height at q3 17.2 / 17.2 deg, d4 6500 / 6500 mm; floor radius at q3 -71.1 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 1271 mm (at d4 4300); handle legs' rear end 2500 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 794 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max, A_tip_n, A_shipper_n, A_d5_bail_eq_d); a small value is a combination the ranges hardly see:
- 433.5: [-0.133, -0.081, -0.001, 0.721, 0.064, -0.672, 0]
- 272.5: [0.507, 0.686, 0, 0.331, 0.348, 0.206, 0]
- 147.0: [0.83, -0.541, 0.004, 0.012, -0.097, -0.096, 0]
- 49.3: [-0.039, -0.184, 0.016, -0.338, 0.888, -0.248, 0]
- 10.7: [0.175, 0.418, 0.349, -0.472, -0.264, -0.617, 0]
- 7.3: [-0.068, -0.151, 0.937, 0.182, 0.084, 0.234, 0]
- 0.0: [0, 0, 0, 0, 0, 0, 1]

## P2: shipper shaft held at 7300 mm along the boom (rough photo check, fit/photo_check_shipper.py: 7.0-7.6 m); the rest as A2

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_q3_max` (handle upper limit) | 25.00 deg | 18.43 deg | 0.00..50.00 | +/- 9.50 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -76.08 deg | -80.00..-30.00 | +/- 109.34 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 7288 mm | 6500..8900 | +/- 614 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 2251 mm |

Held for this variant: `A_shipper_along` = 7300.

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 19786 | 21020 | -1234 |
| Maximum height of cut | 13085 | 13540 | -455 |
| Floor-level radius | 15098 | 13770 | +1328 |
| Maximum dumping radius | 16975 | 17500 | -525 |
| Maximum dumping height (door open) | 9403 | 9070 | +333 |
| Dumping radius at maximum height | 16751 | 17300 | -549 |
| Dig depth below the floor (secondary source) | 1646 | 1640 | +6 |

Shipper shaft at fwd 8577 / up 9117 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.3 deg; height of cut and dumping height at q3 18.4 / 18.4 deg, d4 7288 / 7288 mm; floor radius at q3 -56.7 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 182 mm (at d4 5946); handle legs' rear end 1712 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 819 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_q3_max, A_q3_min, A_d4_max, A_tip_n); a small value is a combination the ranges hardly see:
- 266.1: [0.547, -0.002, 0.768, 0.332]
- 221.8: [0.764, 0.003, -0.62, 0.175]
- 49.2: [-0.341, 0.031, -0.158, 0.926]
- 10.8: [0.01, 0.999, 0.008, -0.029]

## L2: shipper shaft held at 0.397 of the boom length (6153 mm), the proportion of a 35 m3 shovel (Wu et al. 2024, Machines 12:520, Table 1: 7010 of 17678 mm); the rest as A2

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_q3_max` (handle upper limit) | 25.00 deg | 21.75 deg | 0.00..50.00 | +/- 13.70 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -60.06 deg | -80.00..-30.00 | +/- 83.79 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 7838 mm | 6500..8900 | +/- 1023 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 3509 mm |

Held for this variant: `A_shipper_along` = 6153.

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 19524 | 21020 | -1496 |
| Maximum height of cut | 13077 | 13540 | -463 |
| Floor-level radius | 16089 | 13770 | +2319 |
| Maximum dumping radius | 16711 | 17500 | -789 |
| Maximum dumping height (door open) | 9209 | 9070 | +139 |
| Dumping radius at maximum height | 16325 | 17300 | -975 |
| Dig depth below the floor (secondary source) | 1652 | 1640 | +12 |

Shipper shaft at fwd 7766 / up 8306 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.2 deg; height of cut and dumping height at q3 21.7 / 21.7 deg, d4 7838 / 7838 mm; floor radius at q3 -47.1 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 207 mm (at d4 7206); handle legs' rear end 1162 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 838 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_q3_max, A_q3_min, A_d4_max, A_tip_n); a small value is a combination the ranges hardly see:
- 264.1: [0.755, -0.002, 0.549, 0.358]
- 213.4: [-0.575, -0.007, 0.817, -0.042]
- 48.9: [-0.313, 0.13, -0.172, 0.925]
- 21.0: [0.038, 0.991, 0.029, -0.121]

## N1: as A1 without the floor-level radius target (its definition is in doubt: see L2)

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 6502 mm | 3000..11500 | +/- 3569 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 22.90 deg | 0.00..50.00 | +/- 8.21 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -51.18 deg | -80.00..-30.00 | +/- 43.07 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 8900 mm **at bound** | 6500..8900 | +/- 2771 mm |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20659 | 21020 | -361 |
| Maximum height of cut | 12963 | 13540 | -577 |
| Floor-level radius | 17330 | 13770 | +3560 |
| Maximum dumping radius | 17654 | 17500 | +154 |
| Maximum dumping height (door open) | 9904 | 9070 | +834 |
| Dumping radius at maximum height | 17240 | 17300 | -60 |
| Dig depth below the floor (secondary source) | 1638 | 1640 | -2 |

Shipper shaft at fwd 8012 / up 8552 mm; dipper pitch 22.1 deg nose-up. Poses: digging radius at q3 2.5 deg; height of cut and dumping height at q3 22.9 / 22.9 deg, d4 8900 / 8900 mm; floor radius at q3 -40.1 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 298 mm (at d4 6959); handle legs' rear end 100 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 832 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max); a small value is a combination the ranges hardly see:
- 285.4: [0.474, 0.79, 0, 0.388]
- 198.1: [0.408, -0.588, -0.003, 0.698]
- 34.3: [0.532, -0.119, 0.732, -0.408]
- 10.5: [-0.57, 0.125, 0.681, 0.442]

## N2: as A2 without the floor-level radius target

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 6139 mm | 3000..11500 | +/- 3136 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 20.81 deg | 0.00..50.00 | +/- 8.73 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -52.82 deg | -80.00..-30.00 | +/- 35.85 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 8900 mm **at bound** | 6500..8900 | +/- 2504 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 1041 mm |

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 20575 | 21020 | -445 |
| Maximum height of cut | 13267 | 13540 | -273 |
| Floor-level radius | 17529 | 13770 | +3759 |
| Maximum dumping radius | 17760 | 17500 | +260 |
| Maximum dumping height (door open) | 9450 | 9070 | +380 |
| Dumping radius at maximum height | 17350 | 17300 | +50 |
| Dig depth below the floor (secondary source) | 1640 | 1640 | 0 |

Shipper shaft at fwd 7756 / up 8296 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.0 deg; height of cut and dumping height at q3 20.8 / 20.8 deg, d4 8900 / 8900 mm; floor radius at q3 -42.3 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 364 mm (at d4 7163); handle legs' rear end 100 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 838 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max, A_tip_n); a small value is a combination the ranges hardly see:
- 303.6: [0.438, 0.773, 0.001, 0.338, 0.311]
- 200.9: [0.42, -0.558, -0.004, 0.716, 0.018]
- 49.5: [-0.091, -0.25, 0.202, -0.164, 0.928]
- 35.1: [0.539, -0.072, 0.732, -0.363, -0.191]
- 9.4: [-0.577, 0.154, 0.651, 0.463, -0.075]

## AD: as A3, with the dumping radius measured to the open door's lower edge (definition check)

| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |
|-|-|-|-|-|
| `A_shipper_along` (shipper shaft distance along the boom from the foot pin) | 5500 mm | 9430 mm | 3000..11500 | +/- 1836 mm |
| `A_q3_max` (handle upper limit) | 25.00 deg | 13.93 deg | 0.00..50.00 | +/- 47.74 deg |
| `A_q3_min` (handle lower limit) | -45.00 deg | -80.00 deg **at bound** | -80.00..-30.00 | +/- 117.67 deg |
| `A_d4_max` (full crowd (the 9700 mm handle, V, must stay in the saddle)) | 8800 mm | 6709 mm | 6500..8900 | +/- 5913 mm |
| `A_tip_n` (tooth tip below the handle axis line (sets the dipper pitch the braces hold)) | -1200 mm | -200 mm **at bound** | -2400..-200 | +/- 2778 mm |
| `A_shipper_n` (shipper shaft offset from the boom centre line (+ up)) | 0 mm | -700 mm **at bound** | -700..700 | +/- 7772 mm |

Held for this variant: `A_dump_r_point` = 1.

| Target | Model mm | Target mm | Residual mm |
|-|-|-|-|
| Maximum digging radius | 21208 | 21020 | +188 |
| Maximum height of cut | 13122 | 13540 | -418 |
| Floor-level radius | 13807 | 13770 | +37 |
| Maximum dumping radius | 17181 | 17500 | -319 |
| Maximum dumping height (door open) | 9711 | 9070 | +641 |
| Dumping radius at maximum height | 17181 | 17300 | -119 |
| Dig depth below the floor (secondary source) | 253 | 1640 | -1387 |

Shipper shaft at fwd 10578 / up 10128 mm; dipper pitch 36.4 deg nose-up. Poses: digging radius at q3 -2.4 deg; height of cut and dumping height at q3 13.9 / 13.9 deg, d4 6709 / 6709 mm; floor radius at q3 -74.7 deg.
Checks: tip 0 mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle 358 mm (at d4 4200); handle legs' rear end 2291 mm behind the saddle at full crowd; boom half-depth at the shipper shaft 783 mm.

Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (A_shipper_along, A_q3_max, A_q3_min, A_d4_max, A_tip_n, A_shipper_n); a small value is a combination the ranges hardly see:
- 502.4: [-0.215, -0.046, -0.001, 0.719, 0.095, -0.652]
- 288.2: [0.529, 0.664, 0, 0.3, 0.402, 0.168]
- 147.7: [-0.768, 0.599, -0.003, 0.012, -0.078, 0.213]
- 64.9: [-0.248, -0.139, 0.006, -0.346, 0.879, -0.162]
- 9.1: [-0.116, -0.324, -0.646, 0.397, 0.174, 0.526]
- 7.0: [-0.1, -0.271, 0.764, 0.339, 0.139, 0.446]

