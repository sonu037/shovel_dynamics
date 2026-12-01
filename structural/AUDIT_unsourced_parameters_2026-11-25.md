# Audit: parameter values in `option_1b/`, `option_1c/` and `machine_c_4100xpc/`

| Item | Entry |
| --- | --- |
| Date | 2026-11-25 |
| Requested by | Suhail |
| Scope | Every `.m` file in `structural/option_1b/`, `structural/option_1c/` and `structural/machine_c_4100xpc/` (parameter files, shared core code, run scripts; tests only for hard-coded loads) |
| Sources checked against | P&H 4100XPC brochure XS-3923-1 (form 2AG-207), P&H 4100XPC assembly procedure XS-4222, Bucyrus 495HR manual No. 10213, TZ WK-20 spec sheet (`reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx`) |
| Not checked | `machine_a/`, `machine_b/`, `tests/` at the `structural/` root, `shared_fatigue/`. A few things found there are listed in section 8 |
| Files changed by this audit | None. The folders are quarantined (see `QUARANTINE.md` in each folder and the notice in `structural/README.md`) |

**Status codes** (as in `claims_reference_machines.md`):
- **V:** printed in the cited source at the cited page.
- **D:** calculated from V values with a stated formula.
- **EST:** an estimate with a stated method and range.
- **U:** no basis.

**Decision column:** for Suhail to fill. Use Keep, Relabel, Replace (with the suggested value), Delete, or Get data.

## 1. Summary

1. **Citations to pages that do not contain the value.** Most structural values for the 4100XPC boom and handle cite "XS-4222, p. 4" or "XS-3923-1, p. 1/2", but those pages do not print them. Examples: section depths, plate thicknesses, inertias, torsion constants, Timoshenko factors, notch factors, stall forces, rope angles, dipper width.
2. **The 4100XPC boom is modelled with the wrong structure and the wrong loads:**
   - **Structure:** twin girders 4.24 m apart, but the plan view on XS-4222 p. 4 shows a single box about 2.1 m wide with a forked foot.
   - **Shipper shaft:** placed at mid-span, but both drawings put it about 5.3 m from the foot pin.
   - **Depth:** the foot-end overall height (9'-5") is used as mid-span depth.
   - **Steel area:** calculated as if the whole bare-boom mass were plate.
3. **Hoist power is doubled.** The 1,887 kW and 2,770 kW in the brochure are totals for both hoist motors; the code multiplies them by two.
4. **The WK-20 files break the no-borrowing rule:**
   - The 20.5 m boom is not in the TZ spec sheet, which gives 15.50 m.
   - The 62° drum angle, the 0.45 and 0.35 shear factors and the 40 mm plates are identical to the 4100XPC file.
   - The shared core code applies 4100XPC notch factors, hub inertias and load cases to every machine. That includes a 2,400 kN stall pull on the WK-20, whose OEM maximum hoist force is 1,540 kN.
5. **Notch factors and Neuber plasticity** (2.00 to 3.00) are labelled "Certified" with no joint geometry behind them. They should be deleted.
6. **The test reports (57/57 and 50/50 passed) check internal maths only.** The "Zero-Borrowing verified" check passes even though values are shared between machines, so it cannot detect copying.

## 2. Machine C, P&H 4100XPC

Files:
- **C** = `machine_c_4100xpc/00_design/params_machine_c_4100xpc.m` (last changed 23 Nov);
- **1B** = `option_1b/machine_c_4100xpc/params_option_1b_machine_c.m` (25 Nov);
- **1C** = `option_1c/machine_c_4100xpc/params_option_1c_machine_c.m` (25 Nov).

Values are the same in C and 1B unless noted.

### 2.1 Wrong or unsupported

| # | Parameter (file:line) | Code value and citation | What the source shows | Status | Suggested | Decision |
| --- | --- | --- | --- | --- | --- | --- |
| C1 | `L_boom` (C:83, 1B:58) | 20.726 m, "foot-pin to sheave", XS-3923-1 p. 1; XS-4222 p. 4 | 68'-0" (20.73 m) spans the whole boom outline in the p. 4 plan view. Foot pin to point-sheave pin scales to about 20.0 m (p. 4 side view) and 20.2 m (p. 1 grid) | V as overall length only | Overall 20.73 m (V); pin span 20.1 ± 0.2 m (EST, scaled) | |
| C2 | `theta_boom_deg` (C:84, 1B:59) | 45°, XS-3923-1 p. 1 | No angle is printed. Scaled on the p. 1 grid: foot pin ≈ (3.9, 6.4) m, sheave centre ≈ (18.6, 20.2) m, so about 43°. 45° is the Bucyrus figure ([B1] p. 1-41) | U as cited | 43° ± 2° (EST, scaled; brochure illustration, not a scaled drawing) | |
| C3 | `L_b1`, `L_b2` (C:88-89, 1B:66-67) | 10.363 m each ("midspan"), XS-4222 p. 4 | Not printed. The shipper-shaft bore sits about 26 % along the boom in both drawings (p. 1 elevation: 5.25 m from the foot pin; p. 4 side view: 5.3 m) | U, and contradicted | L_b1 ≈ 5.3 ± 0.5 m (EST, scaled) | |
| C4 | `H_boom_mid` (C:87, 1B:62) | 2.870 m, "midspan depth (9'-5")" | 9'-5" (2.86 m) is the overall height at the foot end, including the lug hump. Section depth scaled from the p. 4 side view: about 1.0 m at the foot pin, about 2.1 m at the shipper-shaft bore, about 1.0 m near the point | U as used | Depth profile EST from p. 4, with the scaling method recorded | |
| C5 | `H_b_ends` (C:178, 1B:63) | 1.600 m, XS-4222 p. 4 | Not printed; scales to about 1.0 m | U | Replace by the C4 profile | |
| C6 | Twin-girder section: `B_b_girder` 0.900 m (C:179, 1B:64), `W_spread` 4.242 m (C:86, 1B:61), `Iyy_boom_total` 1.8837 m⁴ (C:189, 1B:94) | "per girder", "stance spread", XS-4222 p. 4 | The p. 4 plan view shows one box, about 2.1 m wide, with a forked foot. 13'-11" (4.24 m) is the width of the foot fork only. Treating it as girder spacing over the whole length inflates the sideways stiffness many times over | Wrong model | Single box: width about 2.1 m (EST, scaled from the plan view); 4.24 m only at the foot | |
| C7 | `t_boom` (C:180, 1B:65) | 0.040 m, XS-4222 p. 4 | Not printed | U | Unknown: sweep under the mass constraint (boom sweep spec) | |
| C8 | `Izz_boom_total` 0.1850 m⁴, `J_boom_total` 0.1250 m⁴, `Wt_boom_total` 0.3500 m³ (C:183, 193-194; 1B:88, 98-99) | XS-4222 p. 4 | Not printed and not derived from anything in the file | U | Delete; compute from the swept section | |
| C9 | `A_boom_total` = m_boom_bare / (ρ · L_boom) (1B:86) | 0.407 m² | Puts the whole bare-boom mass (castings, housings, diaphragms, lube material) into the plates, and divides by the overall length | Method error | Mass constraint with a swept plate fraction (boom sweep spec) | |
| C10 | `kappa_y_b` 0.450, `kappa_z_b` 0.350 (C:206-207, 1B:104-105) | "Cowper", XS-4222 | XS-4222 gives no shear factors; these are not computed from a section | U | Compute from the section once it is defined | |
| C11 | `theta_drum_deg` 62°, `theta_susp_deg` 21° (C:105, 107; 1B:77, 79) | XS-3923-1 p. 1 | Not printed | U | Scale on p. 1 with the method recorded (EST), or derive from geometry | |
| C12 | `k_susp` 6.13e7 N/m (1B:81; also hard-coded in `option_1b/core/sim_cb_transient_shock.m:56` and `solve_static_cb.m:183`) | "4×102 mm strands", XS-3923-1 p. 2 | Brochure p. 2: suspension (bridge strand) 102 mm. XS-4222 items 106/107: 2 pieces of 11,500 lb. Not 4 | U (wrong count; rope modulus unsourced) | Recompute with 2 pieces once the length and modulus have a source | |
| C13 | `E_rope` 110 GPa, `E_susp` 165 GPa (C:116-117) | XS-3923-1 p. 2 | Not printed | U | Literature value with citation (EST) or delete | |
| C14 | `P_hoist_cont` 3,774 kW, `P_hoist_peak` 5,540 kW (C:120-121; 1B:120) | "2 DC motors, 1,887 kW each" | Brochure p. 2: hoist motors (two used), continuous **total** 1,887 kW, peak developed **total** 2,770 kW. The code doubles both | Wrong | 1,887 kW and 2,770 kW totals (V) | |
| C15 | `F_hoist_max` 2,600 kN, `F_crowd_max` 1,100 kN (C:126-127, 1B:118-119) | "drive envelope", "slip clutch limit", XS-3923-1 p. 2 | Not printed. No line speed, gearing or drum torque is printed either | U | Per-unit loads only | |
| C16 | `d4_min` 6.5 m, `d4_max` 11.5 m (C:99-100) | XS-3923-1 p. 1; XS-4222 p. 4 | Not printed | U | Scale (EST) or sweep | |
| C17 | `y_tooth` 1.85 m (C:101); `B_dipper` 3.90 m "12 ft 9 in" (1C:21) | XS-3923-1 p. 1 / p. 2 | No dipper width on either page. The XS-4222 p. 3 dipper figure gives only 20'-0" height and 17'-5" length | U | Sweep | |
| C18 | `z_tooth` 1.50 m (C:102) | XS-4222 p. 3 | Not printed | U | Sweep | |
| C19 | `x_bail_geom` 11.00 m, `x_ref` 1.50 m (C:97-98, 1B:73-74) | XS-4222 p. 4 | Not printed | U | Scale (EST) or sweep | |
| C20 | `W_legs` 3.200 m (C:95) | "leg centre-to-centre (10'-6")" | 10'-6" (3.20 m) is the overall handle width on p. 4 | V as overall width only | Centre spacing < 3.20 m (EST if scaled) | |
| C21 | Handle box `H_h_leg` 0.95, `B_h_leg` 0.70, `t_h_leg` 0.045, `Am_rear_box` 3.08, `t_rear_box` 0.040 (C:139-141, 167-168) | XS-4222 p. 4 | p. 4 prints only 40'-11" length, 10'-6" width, 7'-7" front-end height and the centre of gravity 14'-4" from the front lift point | U | Delete, or set up a handle mass sweep like the boom sweep | |
| C22 | `m_machinery` 46,040 kg (C:48, 1B:37) | "crowd machinery" | Equals dressed minus bare boom (247,500 − 146,000 lb). p. 4 says this covers the boom point assembly, crowd machinery, hoist rope guide, dipper trip machinery and catwalks. The code lumps all of it at mid-span, although the boom point assembly sits at the tip | D, mislabelled and misplaced | Relabel as "dressing items"; distribute by location or report as a bound | |
| C23 | `W_tip` 2.40 m (1C:22) | XS-4222 p. 4 | Not printed | U | Scale from the plan view (EST) or delete | |
| C24 | Material: `sigma_yield` 345 MPa, `sigma_ultimate` 450 MPa, "ASTM A572 Gr 50" (C:211-212, 1B:111-112); `K_prime` 780 MPa, `n_prime` 0.14 (C) / 0.150 (1C); `E` 205 GPa | ASTM A572; SAE J1099 | The 4100XPC steel grade is not documented. A572 Gr 50 minimums are 345 and 450 MPa, but that is a choice, not a fact about this boom. The cyclic constants differ between C (0.14) and 1C (0.150) | U (material choice) | State the material as an assumption, or delete until known | |
| C25 | `Kt_trunnion` 2.85, `Kt_saddle` 2.50, `Kt_sheave` 2.10, `Kt_handle` 2.00, `Kt_torsion` 3.00 (C:222-226, 1B:125-127), labelled "Certified" | XS-4222 p. 4, pp. 6 & 8; XS-3923-1 p. 2; Pilkey, IIW, Peterson, Johnson, Radaj | No page cited contains a notch factor. No joint geometry exists to compute one | U | Delete; also remove `kt_notch_scaling_c.m` from any run path | |
| C26 | `P_cr_eff` 85 MN (C:232) | XS-4222 | Not printed | U | Delete | |
| C27 | `rated_suspended_load_kg` 188,694 (C:33, 1B:25) | "208 short tons" | Brochure p. 1 prints 188 mt and 208 st; 188.7 t is converted from the rounded short-ton figure | Minor | 188 t (V) | |
| C28 | `working_mass_kg` 1,459,000 (C:34) | XS-3923-1 p. 1 | Printed on p. 4: 1,459,200 kg (3,217,000 lb), 76 in shoes, "subject to 5 % variation" | Page wrong | 1,459,200 kg, p. 4 (V) | |
| C29 | `m_ballast_slabs` 180,457 kg, "7 slabs 397,840 lb" (C:79) | XS-4222 p. 4 | The p. 4 slab weights add to 348,880 lb (158,249 kg); Table 1 lists 7 × 50,000 lb | Unsupported total | 348,880 lb (D from p. 4) | |
| C30 | `m_dipper` 79,380 kg (C:72, 1B:55) | XS-4222 p. 3 | Printed, with the note "Typical values only; there is no standard dipper" | V (typical) | Keep, with the note | |

### 2.2 Checked and correct (V)

- Bare boom 66,226 kg (p. 4), list value 67,133 kg (Table 1 item 19).
- Boom hitch loads 28,804 and 37,422 kg; dressed boom 112,266 kg.
- Shipper shaft 7,530 kg; shipper gear 3,447 kg; shipper pinions 2,091 kg.
- Saddle blocks 2 × 5,216 kg (Table 1; Table 2 gives 2 × 5,443 kg); shipper bushings 1,209 kg.
- Foot pin assembly 1,010 kg; point sheave assembly 6,124 kg; hoist cable 2,830 kg each.
- Handle 44,226 kg (p. 4) and 45,301 kg (list); handle length 12.47 m; centre of gravity 4.36 m from the front lift point; handle lift loads 16,407 and 27,819 kg.
- Revolving frame 96,617 kg; carbody 89,493 kg; counterweight box 43,568 kg.
- Dipper capacity 58.6 / 64.8 m³; payload 104.3 t.
- Sheave 96 in; drum 68 in.
- Rope diameters 70, 102 and 19 mm.
- Swing 1,119 kW continuous total and 1,340 kW peak; crowd 537 kW.

P&H states that all weights are approximate: ±10 % in XS-4222 and 5 % in XS-3923-1.

## 3. Machine B, TZ WK-20

Files:
- **B1** = `option_1b/machine_b_wk20/params_option_1b_machine_b.m` (24 Nov);
- **B1C** = `option_1c/machine_b_wk20/params_option_1c_machine_b.m` (25 Nov).

Both headers claim "zero numbers borrowed".

The TZ spec sheet prints these, and the code matches them:
- payload 36 t; dipper 20 m³ (16 to 34 m³ range); working weight 779 / 792 t; counterweight 135 t;
- boom 15.50 m at 45°; boom-top sheave diameter 2.17 m; effective handle length 9.70 m;
- maximum hoist force 1,540 kN; maximum crowd force 745 kN;
- hoist motors 2 × 600 kW rated / 2 × 750 kW peak; crowd 350 / 437.5 kW;
- hoist speed 1.58 m/s; crowd speed 0.54 m/s.

| # | Parameter (file:line) | Code value and citation | Finding | Status | Suggested | Decision |
| --- | --- | --- | --- | --- | --- | --- |
| B1 | `L_boom`, `L_boom_span` (B1:47, 49) | 20.500 m, "[TZ Tech Specs]" | The spec sheet gives a boom length of 15.50 m at 45°; 20.5 m is not in it. The FE span uses 20.5 m. The original `machine_b/00_design/params_machine_b.m` uses a third value, 21.50 m | U (citation false) | 15.50 m is the printed boom length (V). Its definition (pin to pin or overall) must be confirmed with TZ or NCL | |
| B2 | `L_b1`, `L_b2` (B1:52-53) | 10.25 m each (mid-span) | Not printed | U | Get data (NCL drawing or field measurement) | |
| B3 | `m_boom_bare` (B1:36) | 49,012 kg, "Study Notebook Ch 6" | In `params_machine_b.m` this number is ρ × A × L from assumed twin-girder sections and the 21.5 m span, so it is circular, not a source | U | Get data | |
| B4 | `m_machinery` 32,000; `m_shipper_shaft` 4,200; `m_shipper_gear` 2,100; `m_shipper_pinions` 1,400; `m_saddle_blocks` 5,400; `m_point_sheaves` 3,800 kg (B1:37-43) | No citation | Not in the spec sheet. The saddle-block value is close to the 4100XPC's 5,443 kg | U, possible borrowing | Get data | |
| B5 | `rated_suspended_load_kg` = 56,500 + 36,000 (B1:44) | "Dipper + rated payload" | The 56.5 t dipper has no source. The study notebook gives 38,000 kg for the same machine | U, conflicting | Get data | |
| B6 | `W_spread` 3.6, `H_boom_mid` 1.5, `B_b_girder` 0.75, `t_boom` 0.040, `t_wb` 0.030 (B1:56-67) | "Study Notebook Ch 6" | Not in the spec sheet; the boom construction (single or twin box) is unknown | U | Get data | |
| B7 | `A_boom_total` 0.125, `Izz` 0.038, `Iyy` 0.027, `J` 0.022, `Wt` 0.088 (B1:78-84) | "Certified baseline" | No source | U | Delete | |
| B8 | `theta_drum_deg` 62° (B1:70), `kappa_y_b` 0.450 / `kappa_z_b` 0.350 (B1:85-86), `t_boom` 0.040 | — | Identical to the 4100XPC file | U, borrowed | Delete | |
| B9 | `theta_susp_deg` 25°, `k_susp` 5.0e7 N/m (B1:72-74) | — | No source | U | Get data or scale from photos (EST) | |
| B10 | Material Q345E or Q690D (B1:90-96); `sigma_yield` 345 MPa (B1C:25) | GB/T 1591-2018, GB/T 16270 | The spec sheet names no steel | U | Get data (TZ or NCL) | |
| B11 | `Kt_trunnion` 2.45, `Kt_saddle` 2.80, `Kt_sheave` 2.10 (B1:109-111) | "IIW 2016, Radaj 1996" | No joint geometry | U | Delete | |
| B12 | `B_dipper` 3.10 m, `W_tip` 2.10 m, `H_prime` 780 MPa, `n_prime` 0.150 (B1C:23-27) | No citation | Not in the spec sheet; the cyclic constants equal the 4100XPC values | U, borrowed | Delete or get data | |
| B13 | `F_hoist_max` 1,540 kN, `F_crowd_max` 745 kN (B1:103-104) | "OEM Tech Specs, Table 4" | Printed in the spec sheet as maximum hoist force and maximum crowding force | V (keep the OEM wording; "stall" is not stated) | Keep | |

## 4. Machine A, P&H 2100BL

Files:
- **A1** = `option_1b/machine_a_2100bl/params_option_1b_machine_a.m`;
- **A1C** = `option_1c/machine_a_2100bl/params_option_1c_machine_a.m`.

The header cites Rasuli et al. 2014, Rasuli 2012 (thesis) and Frimpong et al. 2004/2006, but no line names a table or page. This audit did not check those papers line by line.

| # | Finding | Status | Decision |
| --- | --- | --- | --- |
| A1 | The cross-section is credited to Frimpong et al. Frimpong's boom papers model the P&H **4100A**, not the 2100BL (Frimpong & Li 2007, Table 1: boom 20.57 m at 44.3°, boom mass 164,000 kg). The values used (A 0.0920, Izz 0.0210, Iyy 0.0150, J 0.0120 m⁴, "Option 1A Benchmark Table 3") are not from those tables | U (wrong machine or internal reference) | |
| A2 | Boom mass 32,000 kg "[Frimpong 2006]"; machinery 16,000; shipper 2,400 / 1,200 / 800; saddle 3,200; sheaves 2,500 kg; stall 1,200 / 450 kN "[Rasuli 2014]"; dipper width 2.40 m; tip width 1.80 m | Source not shown at line level; not checked here | |
| A3 | Suspension angle 21°, shear factors 0.45 / 0.35, Kt 2.50 and 2.10: identical to the 4100XPC file. Kt_trunnion 2.45 is identical to the WK-20 file | U, borrowed | |
| A4 | Shipper shaft at mid-span (9.15 / 9.15 m) | U | |

## 5. Values hard-coded in shared code (applied to every machine)

| # | File:line | Value | Finding | Decision |
| --- | --- | --- | --- | --- |
| S1 | `option_1b/core/assemble_boom_fea_100elem.m:157` | `L_b1 = L_boom / 2` | Shipper shaft forced to mid-span for all machines; contradicted for the 4100XPC (C3) | |
| S2 | `assemble_boom_fea_100elem.m:226, 240` | `J_mid` = 14,200 kg·m², `J_tip` = 4,409 kg·m² | No source; applied to the 2100BL and WK-20 as well | |
| S3 | `assemble_boom_fea_100elem.m:51-84, 139-154` and `build_modal_stress_matrix.m:64-141` | Fallback defaults (20.726 m, 45°, 2.870 m, 1.600 m, 0.900 m, 40 mm, 4.242 m, Kt 2.85 / 2.50 / 2.10, …) | 4100XPC values used silently whenever a machine file lacks a field | |
| S4 | `option_1c/core/build_3d_stress_transfer_tensor.m:322-324` | Kt mask 2.85 at the foot, 2.50 at the saddle | Applied to every machine, regardless of the machine file | |
| S5 | `build_3d_stress_transfer_tensor.m:70` | `r_teeth = d_4 + 2.50` | 2.5 m dipper reach for every machine; no source | |
| S6 | `option_1c/core/calc_vlasov_warping_properties.m:73-86` | Defaults t = 0.040, b = 0.900, W_tip = 2.400 | 4100XPC fallbacks | |
| S7 | `option_1c/core/simulate_load_case_gauntlet.m:28-80` | ST-01: T_h 1,646 kN, F_c 480 kN, cut forces 150 / 1,000 kN. ST-02: 2,400 / 950 / 400 / 2,400 kN. ST-03: 1,200 / 400 / 100 / 800 / 280 kN. ST-04: 1,046 / 200 kN, swing radius 18.5 m, ω 0.35 rad/s, α 0.14 rad/s². Kt 2.85 / 2.50; H' 780 MPa; n' 0.150 | Same loads for every machine. For the WK-20, the 2,400 kN stall pull is 56 % above the OEM maximum hoist force (1,540 kN). No source for any value | |
| S8 | `option_1b/core/sim_cb_transient_shock.m:65-143` | Lateral spring 1e11 N/m; damping ζ 2.5 %; release time 50 ms; trip amplification 1.4; dump time 150 ms | No source; the stall-release exponential is an invented load shape | |
| S9 | `option_1b/core/solve_static_cb.m:74-76` against `assemble_boom_fea_100elem.m:217` | Mid-span mass | The static solver uses dressing mass only (46,040 kg); the mass matrix adds the shipper parts as well. The two files disagree | |
| S10 | `option_1c/core/solve_neuber_notch_plasticity.m:41-44` | E 207 GPa (205 or 206 GPa elsewhere), H' 780 MPa, n' 0.150 | Inconsistent across files; no source for the cyclic constants | |

## 6. Method problems (not single values)

1. **Hoist pull on the boom:** applied as a vertical point load at the boom tip. The boom actually takes the resultant of both rope runs over the point sheave plus the suspension tension, and their directions depend on dipper position. That needs a front-end free body.
2. **Boom stress:** recovered mainly from bending. The boom is mostly a compression member, so stress needs axial plus biaxial bending, a beam-column check and a plate-buckling check.
3. **Notch stress:** Kt plus Neuber plasticity are applied with no joint geometry. The resulting "plastic strain" numbers have no basis.
4. **Tests:** they check orthonormality, convergence, parity with "Option 1A" and run time. None compares an input with a source document, and the "Zero-Borrowing" test passes despite the shared values above.

## 7. What lifting the quarantine needs

1. Every value is V with a page, D with a formula, EST with a method and range, or deleted.
2. Notch factors and the plasticity path are removed until joint drawings exist.
3. Shared core code takes every machine value from the machine's file, with no fallback defaults.
4. A test that reads each parameter's status and fails if any input used in a run is U.
5. Suhail approves in writing; the README notice and the `QUARANTINE.md` files are then removed.

## 8. Found outside the scope (not audited)

- **`machine_b/00_design/params_machine_b.m`** (changed 24 Nov):
  - `L_boom_span` is 21.50 m "[V: Ch 6 / GA Drawing]" (spec sheet: 15.50 m);
  - `theta_drum_deg` is 62° "[Study Notebook Ch 7]";
  - the boom mass 49,012 kg is calculated from assumed twin-girder sections.
- **`structural/README.md`:**
  - §2 states the WK-20 is 850 t (spec sheet: 779 / 792 t);
  - §5 ST-03 cites GB/T 36696-2018 for F_z = 0.35 F_y, which was not checked.
- **Study notebook master synthesis:** lists the WK-20 as 850 t, 40 to 45 t payload and a 21.50 m boom, each marked "Source-Supported". The spec sheet gives 779 t, 36 t and 15.50 m.
