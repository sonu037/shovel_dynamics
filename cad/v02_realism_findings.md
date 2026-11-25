# WK-20 CAD v02: what the 4 reference PDFs and the web add

Written 2026-11-25 by Claude (AI). Basis for the next model version (`-Version v02`); nothing in the model is changed yet.

## Rule that governs this file

`reference/oem_specifications/README.md` (Audit Rule V28, Zero-Borrowing) says parameters from these four documents
are **never copied, borrowed, or scaled into Machine B (TZ WK-20)**. So this file takes from them only:

- **topology**: which parts exist and how they connect;
- **shape**: what each part looks like.

No number from them is used. Every new size in v02 stays an `A_` placeholder, sized from the WK-20 field photos or the WK-20 OEM sheet.
Before any number from these documents is used, the project needs to record an exception (claims.md and research_log).

## Sources read

| Source | Machine | Crowd type | Useful for | Pages |
|-|-|-|-|-|
| `PH_4100XPC_Operating_Specification_XS-3923-1.pdf` | P&H 4100XPC | rack and pinion, **twin-leg handle** (same architecture as WK-20) | side and rear elevations, machinery deck plan, cab position, counterweight box | 1, 3 |
| `PH_4100XPC_Assembly_Procedure_XS-4222.pdf` | P&H 4100XPC | rack and pinion | component list: gantry + 2 tension members, counterweight box + slabs, boom point sheave assembly, 2 saddle blocks, shipper shaft + gear + 2 pinions, handle sheave bracket, adjustable pitch brace, 2 hoist and 2 suspension cables | text, component tables |
| `Bucyrus_495HR_Electric_Mining_Shovel_Manual_10213.pdf` | Bucyrus 495HR | rope crowd, tubular handle (different) | labelled drawings: crawler assembly, truck frame, A-frame and strands, boom, running ropes, saddle block, dipper, padlock, dipper trip | 1-14 to 1-17, 1-34 to 1-39 |
| `Caterpillar_7495_Rope_Crowd_Specification_AEHQ6517.pdf` | Cat 7495 | rope crowd (different) | rope counts: 2 hoist, 4 boom suspension, 1 trip | 3 |
| [TYHI parameter list WK20-WK75 (Sina blog)](https://blog.sina.com.cn/s/blog_6292b7fd0101j8ok.html) | **TZ WK-20** | 齿轮齿条推压 = **rack and pinion** | WK-20 performance figures (below) | WK-20 section |
| [Structural Analysis and Optimization of Mechanical Excavator WK-20 Bucket (AMM 563)](https://www.scientific.net/AMM.563.284) | **TZ WK-20** | - | WK-20 dipper geometry; page refused automated access (403), so get it via the IIT library | - |
| WK-20 field photo `IMG20261008125059.jpg` | **TZ WK-20** | - | colours, cab side, rope counts, overall look | - |

## WK-20 numbers found online (secondary source, not yet used)

| Item | TYHI list (blog) | OEM sheet in `reference/` | Use |
|-|-|-|-|
| Dig depth below floor | **1.64 m** | not given | add as check-only value for the motion envelope |
| Max dig height | 13.58 m | 13.54 m | conflict: keep OEM sheet (13.54) |
| Operating weight | 731 t | 779 / 792 t | conflict: keep OEM sheet |
| Hoist motors | 2 x 560 kW | 2 x 600 kW (nameplates) | conflict: keep OEM sheet and nameplates |
| Travel speed | 1.08 km/h | 1.25 km/h | conflict: keep OEM sheet |
| Dig radius, dump radius and height, hoist and crowd speed and force | same as OEM sheet | - | agreement, no change |

The conflicts suggest the blog lists an earlier WK-20 build. The OEM sheet collected for the Amlohri machine stays the reference.
No WK-20 boom, handle, house, crawler or dipper dimensions were found online.

## Proposed v02 shape upgrades

All new sizes are `A_` values.

| # | Part | v01 | v02 | Basis (shape only) |
|-|-|-|-|-|
| 1 | Crawlers | rounded blocks | crawler frame; rear drive tumbler and front idler as wheels; lower rollers; shoe belt with grousers; propel gearcase and motor at rear inboard | Bucyrus 1-15/1-16; P&H p3; WK-20 photo shows rollers |
| 2 | Truck frame (carbody) | box | box with chamfered ends, swing rack (gear ring), roller circle, centre pintle | Bucyrus 1-15/1-17 |
| 3 | Counterweight | block on deck | counterweight box at the rear, hanging below deck level | P&H p3 (dims H, I); P&H assembly list |
| 4 | Machinery house | plain box | roof with filter housings, walkways with handrails, stairs to the ground at front left | P&H p1/p3; Bucyrus 1-14; WK-20 photo |
| 5 | Operator cab | cube on the roof | raised cab at the front-left corner, window band, platform | P&H p1/p3; **WK-20 photo (cab front left)** |
| 6 | Gantry | 2 A-frames | front compression legs + 2 rear tension members, equalizer links at the apex, **4 suspension strands** (2 per side) | P&H assembly list; Bucyrus 1-35/1-36; Cat p3; WK-20 photo |
| 7 | Boom | tapered box | single box boom (kept, matches rack and pinion), walkway and handrail on top, boom bumper, two foot pins | P&H p1; Bucyrus 1-35 |
| 8 | Boom point | one disc | twin sheaves side by side in a sheave assembly | P&H assembly list; Bucyrus 1-35; WK-20 photo |
| 9 | Shipper shaft / crowd | plain shaft | shaft with 2 crowd pinions under the handle legs; crowd gear case on the boom side | P&H assembly list; WK-20 rack and pinion (TYHI) |
| 10 | Handle | 2 bars | twin legs with rack strips underneath, cross-tie (torsion box) at the dipper end | P&H p2 ("twin leg dipper handle with torsion box and rack and pinion") |
| 11 | Dipper | open box + wedges | lip casting with adapters and teeth, corner shrouds, back door hinged at the top with latch and 2 snubbers, adjustable pitch brace to the handle | Bucyrus 1-38; P&H "bail type dipper" |
| 12 | Bail and ropes | 1 pin, 2 ropes | U-shaped bail to an equalizer; **4 hoist rope lines** ("double twin"); back fall from sheave to a hoist drum at the deck front | Bucyrus 1-36/1-39; P&H deck plan; **WK-20 photo shows 4 red lines** |
| 13 | Dipper trip | none | trip machinery near the boom foot, trip rope to the door latch | Bucyrus 1-39 (optional) |
| 14 | Colours | grey | yellow house, crawlers and cab; black boom and handle; red sheave and hoist ropes; grey dipper | **WK-20 photo** |
| 15 | Checks | 23 static, 4 motion | + dig depth 1.64 m (check only, secondary source); teeth and lip must clear the crawlers at full tuck | TYHI list |

## Still needed for realistic numbers (none of the above fixes the 2 m reach error)

1. The OEM general arrangement drawing (drawing B2) for the WK-20. This is the only source for boom-foot, shipper-shaft and handle geometry.
2. Side-on photos with a known scale (machine stationary, camera square to the side, about 30 m away) of: whole machine, dipper, crawler, house and cab, saddle and handle.
   `reference/media_asset_utilization_plan.md` mislabels at least 3 photos (`IMG20261008113156`, `120446`, `20261009104120`), so new photos should be logged with what they actually show.
3. The AMM 563 WK-20 bucket paper, for dipper proportions.
