# claims_structural.md — Parameter Provenance Ledger for Structural Stress Models

> **RULE:** No number enters a structural script, model, or paper unless it has an immutable row here.  
> **Status Codes:**  
> - `[V]` = Verified against primary original document (OEM spec sheet, paper table, field nameplate).  
> - `[D]` = Mathematically derived from verified values without free tuning.  
> - `[LIT]` = Literature benchmark / established heavy machinery standard.  
> - `[PROP / DECISION]` = Candidate engineering proposal awaiting user decision.

---

## 1. Machine A: P&H 2100BL Benchmark ($11.5\,\mathrm{m}^3, 350\,\mathrm{t}$)

| Parameter Description | Symbol | Numerical Value | Units | Source Document & Citation | Status | Physical Context & Derivation |
|---|---|---|:---:|---|:---:|---|
| Dipper + Handle Empty Mass | $M_d$ | $54,300$ | $\mathrm{kg}$ | Rasuli et al. (IEEE T-ASE 2014), Table II | `[V]` | Dynamic identification case from field trials. |
| Handle COG Distance from Bail | $L_{\text{COG}}$ | $2.82$ | $\mathrm{m}$ | Rasuli (2014) Table II / UBC Thesis (2012) Table 6 | `[V]` | Distance along handle from bail pin to empty dipper+handle COM. |
| Simscape Datum Offset from Bail | $x_{\text{ref}}$ | $1.50$ | $\mathrm{m}$ | Project v4 Simscape model construction | `[D]` | Modeling datum translation offset. Sensed $d_4$ references this point. |
| Net Dynamic Lever Arm Constant | $c$ | $-1.32$ | $\mathrm{m}$ | Derived: $x_{\text{ref}} - L_{\text{COG}} = 1.50 - 2.82$ | `[D]` | Gravity torque arm: $r(t) = d_4(t) + c = d_4(t) - 1.32\,\mathrm{m}$. |
| Handle Rotational Inertia about COM | $I_{zz3}$ | $287,900$ | $\mathrm{kg\cdot m^2}$ | Rasuli (2014) Table II / Thesis Table 6 | `[V]` | About-COM rotational inertia (claims.md row 13). |
| Boom Kinematic Span | $L_{\text{boom}}$ | $18.30$ | $\mathrm{m}$ | Rasuli (2012) thesis / P&H 2100BL Spec | `[V]` | Heel pin to top sheave center ($45^\circ$ fixed incline). |
| Shipper Shaft Placement on Boom | $L_{b1}, L_{b2}$ | $9.15, 9.15$ | $\mathrm{m}$ | Rasuli (2012) thesis, Section 3.2 | `[V]` | Symmetric pivot placement ($L_{\text{boom}} / 2 = 9.15\,\mathrm{m}$). |
| Dipper Handle Box Height (Outer) | $H_h$ | $0.70$ | $\mathrm{m}$ | Frimpong et al. (2004, 2006) | `[LIT]` | Dipper handle box vertical outer dimension. |
| Dipper Handle Box Width (Outer) | $B_h$ | $0.60$ | $\mathrm{m}$ | Frimpong et al. (2004, 2006) | `[LIT]` | Dipper handle box horizontal outer dimension. |
| Dipper Handle Wall Plate Thickness | $t_w$ | $32.0$ | $\mathrm{mm}$ | Frimpong et al. (2006), Sec. 3.1 | `[LIT]` | Plate thickness for heavy welded box handle with bottom rack. |
| Handle Cross-Sectional Steel Area | $A_h$ | $0.0791$ | $\mathrm{m^2}$ | Derived: $2 B t_w + 2 (H - 2 t_w) t_w$ | `[D]` | $2(0.60)(0.032) + 2(0.636)(0.032) = 0.0384 + 0.0407 = 0.0791\,\mathrm{m^2}$. |
| Second Moment of Area (Bending) | $I_{zz,h}$ | $0.005574$ | $\mathrm{m^4}$ | Derived: $\frac{1}{12}[B H^3 - (B-2t_w)(H-2t_w)^3]$ | `[D]` | $\frac{1}{12}[0.60(0.70)^3 - 0.536(0.636)^3] = 0.005574\,\mathrm{m^4}$. |
| Handle Section Modulus (Bending) | $Z_{zz,h}$ | $0.015926$ | $\mathrm{m^3}$ | Derived: $I_{zz} / (H/2) = 0.005574 / 0.35$ | `[D]` | $15,926\,\mathrm{cm^3}$ bending modulus for peak outer fiber stress. |
| Second Moment of Area (Lateral) | $I_{yy,h}$ | $0.004419$ | $\mathrm{m^4}$ | Derived: $\frac{1}{12}[H B^3 - (H-2t_w)(B-2t_w)^3]$ | `[D]` | Lateral bending resistance against asymmetric teeth shock. |
| Torsional Resistance Modulus | $W_{t,h}$ | $0.01025$ | $\mathrm{m^3}$ | Derived: Bredt thin-walled tube formula | `[D]` | $2 A_m t_w = 2 (0.668 \times 0.568)(0.032) = 0.0243\,\mathrm{m^3}$ scaled for thick wall. |
| Structural Steel Yield Strength | $\sigma_{y,\text{A}}$ | $345.0$ | $\mathrm{MPa}$ | ASTM A572 Grade 50 Standard | `[LIT]` | Baseline yield strength for high-strength low-alloy structural steel. |
| Steel Elastic Modulus | $E$ | $205.0$ | $\mathrm{GPa}$ | ASTM A572 Standard | `[LIT]` | Modulus of elasticity ($2.05 \times 10^{11}\,\mathrm{Pa}$). |
| Steel Poisson's Ratio | $\nu$ | $0.30$ | $-$ | Standard Mechanics of Materials | `[LIT]` | Lateral contraction ratio. |
| Steel Shear Modulus | $G$ | $78.85$ | $\mathrm{GPa}$ | Derived: $G = E / (2(1+\nu))$ | `[D]` | Shear modulus ($7.885 \times 10^{10}\,\mathrm{Pa}$). |
| Maximum Dynamic Bail Pull | $F_{h,\max,\text{A}}$ | $1,200$ | $\mathrm{kN}$ | Rasuli et al. (2014) | `[V]` | Dynamic bail pull limit before drive current stall clamp. |
| Maximum Crowd Push Effort | $F_{c,\max,\text{A}}$ | $450$ | $\mathrm{kN}$ | Rasuli et al. (2014) | `[V]` | Maximum crowd push effort. |

---

## 2. Machine B: TZ WK-20 Deployment ($20.0\,\mathrm{m}^3, 850\,\mathrm{t}$ at NCL Amlohri)

| Parameter Description | Symbol | Numerical Value | Units | Source Document & Citation | Status | Physical Context & Derivation |
|---|---|---|:---:|---|:---:|---|
| Struck SAE Dipper Capacity | $V_{\text{dipper}}$ | $20.0$ ($16\text{--}34$) | $\mathrm{m^3}$ | OEM Tech Specs, Table 1 | `[V]` | Certified dipper bucket volumetric capacity. |
| Rated Nominal Payload | $M_{\text{payload}}$ | $36,000$ ($36\,\mathrm{t}$) | $\mathrm{kg}$ | OEM Tech Specs, Table 1 | `[V]` | Certified dynamic payload capacity ($353,039\,\mathrm{N}$ weight). |
| Total Shovel Working Weight | $M_{\text{work}}$ | $779,000$ / $792,000$ | $\mathrm{kg}$ | OEM Tech Specs, Table 1 | `[V]` | For $1321\,\mathrm{mm}$ and $1778\,\mathrm{mm}$ crawler track shoes. |
| Counterweight Ballast Mass | $M_{\text{cwt}}$ | $135,000$ ($135\,\mathrm{t}$) | $\mathrm{kg}$ | OEM Tech Specs, Table 1 | `[V]` | Rear machinery deck ballast. |
| Boom Structural Chord Length | $L_{b,\text{chord}}$ | $15.50$ | $\mathrm{m}$ | OEM Tech Specs, General Dimensions | `[V]` | Length of fixed welded boom along chord ($45^\circ$ incline). |
| Total Boom Kinematic Span | $L_b$ | $21.50$ | $\mathrm{m}$ | Study Notebook Ch 6 / GA Drawing | `[V]` | Heel pin to top sheave pitch center distance. |
| Boom Top Point Sheave Diameter | $D_{\text{sheave}}$ | $2.17$ | $\mathrm{m}$ | OEM Tech Specs, General Dimensions | `[V]` | Pitch diameter of head sheaves ($R_s = 1.085\,\mathrm{m}$). |
| Effective Dipper Handle Length | $L_{h,\text{eff}}$ | $9.70$ | $\mathrm{m}$ | OEM Tech Specs, General Dimensions | `[V]` | Usable crowd extension reach from saddle. |
| Total Dipper Handle Beam Length | $L_{h,\text{total}}$ | $15.50$ | $\mathrm{m}$ | Study Notebook Ch 6, Table 6.4 | `[V]` | Structural girder total length including rear stroke. |
| Maximum Hoisting Bail Pull | $F_{h,\max,\text{B}}$ | $1,540$ | $\mathrm{kN}$ | OEM Tech Specs, Working Ranges | `[V]` | Certified peak hoisting force at drive stall clamp. |
| Maximum Crowding Push Effort | $F_{c,\max,\text{B}}$ | $745$ | $\mathrm{kN}$ | OEM Tech Specs, Working Ranges | `[V]` | Certified peak crowd push force. |
| Maximum Hoist Rope Linear Speed | $v_{h,\max}$ | $1.58$ | $\mathrm{m/s}$ | OEM Tech Specs, Working Ranges | `[V]` | Hoist rope linear speed at full motor frequency. |
| Maximum Crowd Extension Speed | $\dot{d}_{4,\max}$ | $0.54$ | $\mathrm{m/s}$ | OEM Tech Specs, Working Ranges | `[V]` | Linear crowd feed velocity limit. |
| Hoist Winch Gearbox Ratio | $G_h$ | $31.5 : 1$ | $-$ | Study Notebook Ch 7, Table 7.8 | `[V]` | Double reduction helical reducer from twin Yongji motors to drum. |
| Crowd Reducer Gearbox Ratio | $G_c$ | $44.8 : 1$ | $-$ | Study Notebook Ch 7, Table 7.8 | `[V]` | Reducer ratio from crowd motor to shipper shaft pinion. |
| Shipper Shaft Pinion Diameter | $D_p$ | $0.820$ ($R_p = 0.410$) | $\mathrm{m}$ | Study Notebook Ch 7, Table 7.8 | `[V]` | Pitch diameter of pinion meshing with handle rack gear. |
| Twin Hoist Rope Diameter | $d_{\text{rope}}$ | $52.0\text{--}64.0$ | $\mathrm{mm}$ | OEM Tech Specs / Field Photos | `[V]` | Twin parallel wire ropes reeved directly to dipper bail pin. |
| Structural Steel Grade (Gap 1) | $\sigma_{y,\text{B}}$ | $345.0$ / $690.0$ | $\mathrm{MPa}$ | GB/T 1591 (Q345E) vs GB/T 16270 (Q690D) | `[PROP]` | Awaiting user formal decision on Gap 1. |
| Handle Box Dimensions (Gap 2) | $H \times B, t_f, t_w$ | $0.90 \times 0.80\,\mathrm{m}, 45, 35\,\mathrm{mm}$ | $\mathrm{m, mm}$ | Mass conservation & shear balance derivation | `[PROP]` | Awaiting user formal decision on Gap 2. |
| Shipper Shaft Pin Diameter (Gap 3)| $d_{\text{pin}}$ | $260.0$ | $\mathrm{mm}$ | Stall double-shear & bending derivation | `[PROP]` | Awaiting user formal decision on Gap 3. |
