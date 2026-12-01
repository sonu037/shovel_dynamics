# WK-20 mass budget without NCL data (2026-12-01)

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: item 2 of the no-data plan, before stress analysis).
Every number here comes from `mass/mass_budget.md` / `.json`, made by `mass/mass_budget.py`. That script reads
`mass/wk20_v04_bodies.csv`, which `mass/export_bodies.ps1` exports read-only from the v04 full-machine assembly.

## What is known (V and D)

| Item | Value | Tag | Source |
|-|-|-|-|
| Working weight, 1321 mm shoes | 779 t | V | NCL spec sheet |
| Working weight, 1778 mm shoes | 792 t | V | NCL spec sheet |
| Counterweight | 135 t | V | NCL spec sheet |
| Nominal payload | 36 t | V | NCL spec sheet |
| Ground pressure | 393 kPa (1321 mm) / 297 kPa (1778 mm) | V | NCL spec sheet; both give the same 7.36 m bearing length, so the sheet is self-consistent |
| Maximum gradient | 13 deg | V | NCL spec sheet |
| Hoist motors, swing motors, auxiliary transformer | 2 x 4.85 t, 2 x 1.955 t, 2.35 t | V | nameplates (M1) |
| Track shoes (1321 mm) | at least about 38 t | D | the 13 t between the two shoe options, scaled by width |
| Crowd and propel motors | about 2.7 t and 3.5 t each | EST | the same maker's nameplates give 7.5-8.1 kg/kW |

## Method

- Every CAD body (982) is put in one of 23 groups: frames, house, gantry, boom, handle, dipper, machinery, ropes and so on.
- The CAD bodies are solid envelopes, five times too heavy, so each group gets a **prior range** instead:
  - plate structures: CAD surface area x an equivalent plate thickness (all plates, stiffeners and diaphragms smeared over the
    outer surface);
  - machinery and cast parts: CAD volume x a fill fraction;
  - fixed V values where they exist.
- Every range is an assumption (A), deliberately wide, and listed in the report.
- 400,000 Monte Carlo draws per variant; a draw is kept only if:
  - **C1** the total is 779 +/- 5 t;
  - **C2** the machine does not tip at any pose: handle angle, crowd and swing 0-180 deg, with the dipper empty or carrying 36 t;
  - **C3** it stands on the 13 deg gradient in the travel pose.
- Centres of mass come from the CAD geometry. The handle, dipper and payload move with the handle; the upper works swing.
- Variants:
  - B0 / B1 / B2: the front-end geometry of v04, of the photo check, and of the fit;
  - C0 / C2: add a design assumption (A, not from a source) that the counterweight centres the upper works' centre-of-mass
    excursion on the swing axis.

## Results (B0, medians with 5-95 %)

| Group | Mass |
|-|-|
| boom (girder) | 45 t [27-87] |
| boom machinery + crowd motor | about 20 t |
| handle | 20 t [10-35] |
| dipper, empty (with door, bail, braces, teeth) | 42 t [27-65] |
| handle + dipper | 64 t [43-89] (M1 estimate 56.5 t; literature 54-90 t, other machines) |
| revolving frame | 95 t [76-146] |
| lower works | 204 t [167-252] |
| upper works without the front end | 437 t [390-484] |

## What it shows

1. **Only the total weight narrows the split.**
   - Only 0.5 % of draws meet 779 t, and those sit in the lower parts of the priors.
   - The stability conditions C2 and C3 never rule out a draw. With a 135 t counterweight the machine is stable for any plausible
     split: the centre of mass stays at least about 2.5 m inside the tipping lines (2.0 m on the 13 deg gradient).
   - So stability says nothing about the individual masses.
2. **The centring assumption narrows the front end a little.** It cuts the upper tail of the boom from 87 to 65 t and of the
   dipper from 65 to 59 t, and keeps about 40 % of the draws. It is a design-practice assumption, not data.
3. **The shaft position barely matters here.** Moving the shipper shaft (B1, B2) hardly changes the masses. It shifts the upper
   works' centre-of-mass excursion forward by about 0.2 m.
4. **The roller circle is not a limit.** Over the working range the upper works' centre of mass moves between about -0.6 m and
   +1.0 m: inside the 2.4 m swing roller circle radius, which is itself unverified.
5. **For loads: self-weight matters.**
   - The front end's self-weight (boom about 45 t, handle + dipper about 64 t, payload 36 t) is a fifth to two fifths of the
     stall hoist force, 1540 kN (about 157 t-force).
   - The +/- 20 t uncertainty on handle + dipper moves the pin loads by up to about 200 kN.
   - So the load-path study should carry these ranges, not single values.
6. **Equivalent densities for the CAD.** The report lists, per group, median mass / CAD volume. Assigning these densities makes
   the CAD's mass properties realistic (v05), until real masses are known.

## Literature-scaled front end (variant L0, 2026-12-01)

- The boom girder, handle and dipper priors are replaced by ranges scaled from other machines (LIT-scaled; sources and scaling in
  `notes/literature_wk_series.md`):
  - boom 18.6-30.5 t, from a 35 m3 shovel's 34.5 t boom;
  - handle 12.4-23.9 t, from the WK-55's 42.5 t handle;
  - dipper 24.7-47.7 t, from the WK-55's 84.4 t dipper.
- The shaft is placed at the 35 m3 proportion (6.15 m along the boom).
- Kept draws: 6,488 of 400,000 (B0: 1,840).
- Results:

| Group | L0 | B0 |
|-|-|-|
| boom girder | 24 t (19-30) | 45 t (27-87) |
| handle | 18 t (13-23) | 20 t (10-35) |
| dipper | 35 t (26-46) | 42 t (27-65) |
| handle + dipper | 53 t (42-66) | 64 t (43-89) |
| front end (boom, its machinery, crowd motor) | 45 t (36-53) | 66 t (46-107) |
| lower works | 216 t (172-270) | 204 t (167-252) |
| upper works without the front end | 461 t (406-505) | 437 t (390-484) |

- **L0 is the better-informed variant for the front end.** Handle + dipper agrees with M1's 56.5 t estimate.
- **The mass the front end gives up moves to the frames and machinery**, which stay prior-driven.

## What would narrow it without NCL paperwork

- **Weigh the front end through the drives.** The project's own method: the hoist motor current while holding or slowly hoisting
  the empty dipper gives handle + dipper mass (M2/M3 observer, with the gear ratio). That needs S120 drive traces, which are
  NCL data.
- **Literature for the WK series.** Taiyuan or university papers on WK-20/WK-35 often give boom and dipper masses (item 5 of the
  no-data plan).
- **The TZ mass list** (component weights in the erection manual) would replace most priors outright.
