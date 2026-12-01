# SS-01 Specification: nominal stress in the Bucyrus 495HR dipper handle (Machine C1)

| Item | Entry |
| --- | --- |
| Work elements covered | SS-1.1, SS-1.2, SS-1.3 (handle only), SS-2.1 |
| Not covered | SS-2.2 natural frequency (separate spec SS-02); weld and notch stresses (need joint drawings) |
| Machine | C1, Bucyrus 495HR (reference machine; see `structural/claims_reference_machines.md`) |
| Status | DRAFT revision 3, 2026-11-25. Adds the literature-review changes and the torsion path from [B1] p. 1-36/1-37. Not frozen. Freeze needs Suhail's written approval. |
| Input rule | Every input comes from `claims_reference_machines.md` or from Step 0 below. No value may be taken from `option_1b/`, `option_1c/` or `machine_c_4100xpc/` (quarantined 2026-11-25). |
| Implementation | MATLAB script in `structural/machine_c1/path1_analytical/`; independent recomputation in Python |

## 1. Question

For the 495HR tubular handle, what nominal axial, bending (in-plane and out-of-plane), shear, torsion, von Mises and Tresca stresses arise along the handle and around its circumference, under:

- (a) unit external forces at the teeth, including off-centre and sideways forces;
- (b) self-weight;
- (c) the static rated load;
- (d) unit swing inertia,

over the range of handle angle and extension? How much does the saddle model (one pivot point versus two liner contacts) change the answer, and does the closed-form solution agree with independent finite-element checks?

## 2. Known, unknown, predicted

**Known (status V or D in the ledger):**

- Tube 863.6 mm × 76.2 mm ([B1] p. 1-40):
  - A = 0.18850 m², I = 0.014745 m⁴, Z = 0.034148 m³, J = 0.029490 m⁴;
  - R_o/t = 5.67, so the tube is thick-walled for shear;
  - Cowper shear factor k = 0.5386 (ν = 0.3, R_i/R_o = 0.8235).
- Handle 10.9 m effective, 14.3 m overall; handle weldment 21,278 kg ([B1] pp. 1-41, 1-45).
- Handle hardware ([B1] p. 1-45):
  - crowd take-up 4,763 kg at the rear end;
  - retract hardware and handle pins 1,702 kg at the front end;
  - pitch braces and their pins 3,166 kg at the dipper connection.
- Dipper attachment ([B1] pp. 1-38, 1-45): handle pins (2) plus adjustable pitch braces. Together they carry moment in and out of the plane.
- Hoist reeving ([B1] p. 1-36):
  - 2 hoist ropes;
  - each rope passes over the boom-point sheave, through one padlock, and back over the boom-point sheave to the drum;
  - the two padlocks attach at the outer edges of the dipper body;
  - so there are 2 rope parts at each padlock and 4 at the dipper;
  - the manual states this arrangement "stabilizes the dipper while digging".
- Saddle ([B1] p. 1-37):
  - sits between the boom side girders in the mid-section of the boom;
  - pivots on manganese-bronze bushings about the shipper shaft;
  - guides the handle through liners at its front and rear ends (drawing sdbk1124);
  - "the free-floating design of the handle in the saddle block eliminates handle torsion".
  - The liner material is not stated.
- Crowd rope acts at the rear end (half-sheave); retract rope at the front end (hydraulic take-up) ([B1] p. 1-37).
- Boom 20.4 m at 45° ([B1] p. 1-41); boom-point sheave 2.4384 m; shipper-shaft sheaves 1.8288 m ([B1] p. 1-40).

**Step 0: values to measure before freeze.** Each result goes into the ledger as EST with its method and range before the spec is frozen.

| Step | Quantity | Method |
| --- | --- | --- |
| S0.1 | Shipper-shaft position along the boom; crowd stroke | Scale from the [B1] p. 1-41 drawing, ±0.3 m; sensitivity ±0.5 m |
| S0.2 | Positions of handle pins, padlock pins, tooth tip and dipper centre of gravity relative to the handle front end | Scale from [B1] p. 1-38 if a reference length can be identified on that drawing; otherwise swept (offset e = 0, 0.5, 1.0 m as in revision 2) |
| S0.3 | Saddle liner stations: front and rear positions a_f, a_r relative to the shaft axis; liner length b; shipper-shaft bushing radius r_s | Scale from [B1] p. 1-37 (drawing sdbk1124), using the 34 in handle in the end view as the scale. Check that the handle bore in the side view also measures about 34 in; if it does not, record U and sweep |
| S0.4 | Hoist, crowd and swing motor ratings and rope or swing speeds | Search [B1] for printed values. If found: rated-speed pull = P η / v with η = 0.85 to 0.95 (EST). Stall pull cannot be derived without motor torque, gearing and drum data, so stall stays per unit |

**Unknown (U), handled as stated:**

| Quantity | Treatment |
| --- | --- |
| Dipper weight | Two bounds: 62.6 t (p. 1-40) and 74.2 t (with padlocks, pitch braces and pins); see ledger open question. "Dipper Body with Liners 105,200 lb" and "Dipper Body Bare 99,771 lb" on p. 1-45 are alternatives, never added |
| Payload | Swept 0, 50, 100, 109 t (100 t standard, 109 t optional per [K1]) |
| Padlock spacing b_p and corner-tooth offset y_t | Not printed. Swept b_p = 2.5, 3.0, 3.5 m and y_t = 1.0, 1.25, 1.5 m. Results are also reported per unit torque, so the sweep only illustrates the rope split |
| Liner friction μ_l | Swept 0, 0.1, 0.2. It sets only the torsion bound |
| Bushing friction μ_b | Swept 0, 0.15. It sets only the pivot-couple sensitivity |
| Digging, stall and swing loads | Not published; results per unit load (S0.4 may add rated-speed bounds) |
| Boom-foot position | EST x = 3.38 to 4.01 m, z ≈ 5.2 to 5.3 m; run at both ends |

**Predictions.** These are hypotheses made by hand before any code, not acceptance criteria.

- **P1. Self-weight:** tube self-weight alone gives bending stress below 10 MPa (wL²/8 with w = 14.5 kN/m over 10.9 m: about 6 MPa).
- **P2. Static rated load:** with e ≤ 1.0 m the peak nominal stress sits near the dipper connection and stays below 70 MPa (1.71 MN × 1.0 m / 0.0341 m³ ≈ 50 MPa, plus about 6 MPa self-weight and 5 MPa axial).
- **P3. Linearity:** within one contact state (no rope going slack, no liner switching sides), doubling every load doubles every stress.
- **P4. Saddle section, single pivot:** below 15 MPa for a rear overhang up to 4 m (revision 2 estimate).
- **P5. Rope tension:** every static rated case keeps all four rope parts in tension.
- **P6. Saddle model:**
  - The two-contact model gives a lower peak in-plane moment inside the saddle than the single pivot.
  - Outside the liner stations the two models agree exactly, because a freely pivoting saddle cannot carry a couple about the shaft.
- **P7. Sideways tooth force:** out-of-plane bending at the front liner is σ = F_z a / Z = 29.3 MPa per MN per metre of lever arm a. For a = 8 m, a 1 MN sideways force gives about 234 MPa. So sideways forces of 0.2 MN are comparable to the static rated case.
- **P8. Torsion:**
  - The torque from an off-centre or sideways tooth force goes into unequal tension in the two padlock ropes: ΔT = 2 T_x / b_p.
  - The tube carries only liner-friction torque, below μ_l (|R_f| + |R_r|) R_o.
  - Torsion shear is 14.6 MPa per MN·m of torque.

## 3. Model

**Coordinates (project convention):**
- q₃ = handle angle from the horizontal, counter-clockwise positive.
- d₄ = extension from the shipper-shaft axis to the padlock pin, along the handle.
- x is along the handle, y is in the boom plane perpendicular to the handle, z is out of the plane.

**Handle:** a straight Timoshenko beam of the tube section (k = 0.5386). Hardware masses are point masses at their stated ends. Internal forces N, V_y, V_z, T_x, M_y, M_z.

**Saddle, two-contact model (main case):**
- The front and rear liner stations at a_f and a_r (S0.3) each react a transverse force F_s of either sign: the top or bottom liner engages in-plane, and a side liner engages out of plane.
- **In-plane:** the saddle pivots freely on the shaft. The two station forces therefore have zero net moment about the shaft axis, and their resultant passes through the shaft. With bushing friction, the net moment equals a pivot couple of magnitude μ_b |R| r_s, with its sign chosen to raise the handle moment.
- **Out of plane:** the saddle cannot rotate about an in-plane axis (it is held on the shaft between the boom side girders). The two stations therefore carry an out-of-plane couple.

**Saddle, single-pivot model (bound):** the revision 2 model is kept and run for every case, with all transverse force at the shaft projection and no moment. It bounds the in-plane moment inside the saddle.

**Dipper:** a rigid body joined to the handle front end through two handle pins and the pitch braces. It carries moment in and out of the plane.

**Hoist ropes:**
- Each padlock carries 2 rope parts.
- Each part runs from the tangent point on the padlock sheave to the tangent point on the boom-point sheave.
- In the plane, the force at each padlock acts through the padlock sheave pin, along the bisector of its two parts.
- Rope part tensions are equal within one padlock (assumption: the rope runs freely over the padlock sheave).
- The two padlocks may carry different tensions; that difference balances the torque about the handle axis.
- A rope carries tension only. A case needing a negative part tension is reported as invalid.
- The small sideways restoring force from inclined ropes is ignored.

**Crowd and retract ropes:** as in revision 2. Forward force at the rear end, backward force at the front end, parallel to the handle, tension only. Neither carries torque.

**Torsion in the tube:**
- T_x is reported as a bound between 0 and μ_l (|R_f| + |R_r|) R_o.
- This follows from [B1] p. 1-37 (free-floating handle) and p. 1-36 (padlocks at the outer edges).

**Equilibrium:**
- In-plane unknowns:
  - hoist part tensions;
  - crowd or retract force;
  - the two liner station forces.
- Equations:
  - three for the handle-dipper body;
  - one for the saddle (moment about the shaft = 0, or the friction couple).
- Out of plane: the two liner station forces from force and moment balance.
- Torque about the handle axis: the padlock tension split.
- The problem is statically determinate in every case.

**Stress recovery around the circumference** (θ measured from the top fibre, 15° steps):

| Quantity | Formula |
| --- | --- |
| Normal stress | σ(θ) = N/A + (M_z cos θ + M_y sin θ) R_o / I. The peak equals N/A + M_res R_o / I with M_res = √(M_y² + M_z²) |
| Transverse shear | τ_V(θ) = 1.988 (V_res/A) sin(θ − θ_V), where θ_V is the direction of the resultant shear V_res. The factor 1.988 is exact at the neutral axis; the sin shape elsewhere is the thin-wall approximation, labelled as such |
| Torsion shear | τ_T = T_x R_o / J, uniform around the circumference |
| Combined shear | τ(θ) = \|τ_V(θ)\| + \|τ_T\| (conservative: the two are added without regard to direction) |
| von Mises | √(σ² + 3τ²) |
| Tresca | √(σ² + 4τ²) |

Both von Mises and Tresca are reported, with their maxima and the θ where each occurs. Peak bending and peak shear are never combined at points where they do not coexist.

**Exclusion zones:**
- Beam stresses are not reported within one diameter (0.86 m) of each load introduction point:
  - liner stations;
  - handle pins;
  - crowd take-up;
  - crowd half-sheave.
- Those zones go to the local check below.

**Local check at the liner stations (separate output, not nominal stress):**
- Ring bending of the tube wall under liner contact: Roark ring formulas for a ring loaded over an arc ±β, with β = 15°, 30° and 60°, on liner length b from S0.3.
- Reported as stress per unit station force.
- Labelled "Roark estimate, unverified" until V3b runs.
- Brazier ovalisation is not checked; it was found negligible in the literature-review step.

## 4. Experimental matrix

| Factor | Values |
| --- | --- |
| q₃ | −20°, 0°, +20°, +40° |
| d₄ | Minimum, mid, maximum stroke (from S0.1) |
| Saddle model | Two-contact (main); single pivot (bound) |

Load sets:

| Set | Description |
| --- | --- |
| (i) | Unit tangential force, 1 MN along the handle toward the machine, at the centre tooth |
| (ii) | Unit normal force, 1 MN perpendicular to the handle in the plane, upward, at the centre tooth |
| (iii) | Self-weight of handle, hardware and dipper |
| (iv) | Static rated load: dipper (62.6 t and 74.2 t) + payload 0 / 50 / 100 / 109 t, no tooth force |
| (v) | Off-centre normal force: 1 MN as in (ii), at a corner tooth (y_t) |
| (vi) | Sideways force: 1 MN out of the plane at a corner tooth tip |
| (vii) | Swing inertia per unit: angular acceleration 1 rad/s² (sideways inertia force m r α) and angular velocity 1 rad/s (centripetal force m r ω²), on handle, hardware, dipper (both bounds) and 100 t payload. Radius r is measured from the swing axis using the boom-foot EST |
| (viii) | Rated-speed drive pulls, only if S0.4 finds the data |

Sensitivity sweeps:

| Factor | Values |
| --- | --- |
| Shipper-shaft position | ±0.5 m |
| Offset e | 0, 0.5, 1.0 m |
| Boom foot | Both ends of its EST range |
| Liner stations a_f, a_r | ±20 % around S0.3 |
| Bushing friction μ_b | 0, 0.15 |
| Liner friction μ_l | 0, 0.1, 0.2 |
| Padlock spacing b_p and corner offset y_t | As in §2 |

Output stations: 21 equally spaced stations along the handle, plus the front and rear liner stations, the shaft projection and the dipper connection. Stations inside exclusion zones are flagged.

## 5. Outputs

- N, V_y, V_z, T_x (bound), M_y, M_z and M_res along the handle.
- Hoist part tensions at each padlock, the crowd or retract force (and which rope carries it), liner station forces in and out of plane, and the pivot reaction.
- At every station outside the exclusion zones: σ_axial, σ_bending, τ_V, τ_T, von Mises and Tresca around the circumference, with maxima and their θ.
- Single-pivot versus two-contact: ratio of peak in-plane moment inside the saddle.
- Local ring-bending estimate per unit station force (separate table).
- Validity flags: slack rope part, liner switching sides, station inside an exclusion zone.

## 6. Verification (before any result is interpreted)

| Check | Test | Pass threshold |
| --- | --- | --- |
| V1 Equilibrium closure | All six force and moment sums on the handle-dipper body and the saddle moment about the shaft, every case | Below 1e-9 of the largest applied load |
| V2 Section constants | A, I, Z, J, k = 0.5386 and the shear factor 1.988, from the code, against the ledger formulas | Exact to 1e-12 relative |
| V3a Independent beam FE | Timoshenko beam FE with 10, 20 and 50 elements, same supports and loads, against the closed form for N, V, M, T | Within 1 % at every station outside exclusion zones at 50 elements, with convergence shown |
| V3b 3D check | Shell or solid FE of the tube through the saddle, with the liners as contact or distributed supports. Compare nominal stresses outside the exclusion zones and the local stresses at the stations against the Roark estimate | Nominal stresses within 5 %. The local comparison is reported, not pass/fail. If no 3D tool is set up at freeze, V3b is deferred and the local output keeps the label "unverified" |
| V4 Mass | Tube mass against the listed handle weldment | Already −0.55 %; pass if within 5 % |
| V5 Linearity | Scale all loads by 2, only for cases whose contact state does not change | Stresses scale by 2 to 1e-12 relative |
| V6 Zero load | All loads and gravity zero | All stresses zero |
| V7 Independent recomputation | Python recomputation from the saved inputs | Same stresses to 1e-9 relative |
| V8 Saddle bound | Two-contact against single pivot | Peak in-plane moment inside the saddle no higher for two-contact; outside the liner stations, internal forces equal to 1e-9 |
| V9 Mirror symmetry | Off-centre and sideways sets at +y_t and −y_t | In-plane results identical; rope split and out-of-plane results mirrored, to 1e-9 |

## 7. Acceptance

- SS-01 passes when V1 to V9 pass (V3b may be deferred as stated).
- P1 to P8 are predictions, not acceptance criteria. If a result falls outside a prediction, investigate in the order of protocol §20 (input, model, signal, numerics, design, physics) before interpreting it, and keep the result.

## 8. Limits of the result

- **Nominal stress only:** no weld, hot-spot or notch stress (needs joint drawings, which only Caterpillar holds for this machine). The ring-bending output is a local estimate, unverified until V3b.
- **Boom not analysed.**
- **Loads:** digging, stall and swing limits are not published, so results are per unit load, plus the static rated case and any S0.4 rated-speed bounds.
- **Torsion:** a bound that depends on an unknown liner friction coefficient. It rests on the OEM statement that the handle is free-floating.
- **Geometry and masses:** EST items, the dipper-weight bounds and the swept unknowns carry the stated uncertainty.
- **Scope:** the result describes the 495HR handle. It is not a WK-20 result, and no value transfers to the WK-20 files.

## 9. Receipt

Save with the run:
- script name and git hash;
- the C1 parameter file and its hash;
- this spec's revision;
- every input value read back from the parameter structure, with its ledger status;
- Step 0 measurements with their method notes;
- output tables (`.mat` and `.json`) and the figure list;
- V1 to V9 results;
- date and MATLAB version.

## Change log

| Revision | Date | Change |
| --- | --- | --- |
| 1 | 2026-11-23 | First draft |
| 2 | 2026-11-23 | After external audit: dipper connection made moment-carrying (handle pins + pitch braces); "bail" replaced by padlock; hoist reeving (4 parts) stated; crowd force at the rear end and retract force at the front end; unit loads redefined as external tooth-tip forces so equilibrium closes; handle hardware masses added (4.76 t rear take-up) and P4 revised from 5 to 15 MPa before any run; dipper weight run at two bounds and P2 revised from 60 to 70 MPa; von Mises evaluated around the circumference with the exact thick-walled shear factor 1.988; natural frequency moved to SS-02; P5 added |
| 3 | 2026-11-25 | Literature-review changes: two-contact saddle (main) with the single pivot kept as a bound; hoist force per padlock along the bisector of its two rope parts, with the reeving taken from [B1] p. 1-36; off-centre and sideways tooth sets (v, vi) and swing inertia set (vii); torsion path through the padlock rope split, with tube torsion bounded by liner friction ([B1] pp. 1-36, 1-37); biaxial resultant moment; Tresca added beside von Mises; beam stresses excluded within one diameter of load points; local ring-bending estimate at the liners; Euler-Bernoulli FE check replaced by Timoshenko beam FE (V3a) plus a 3D check (V3b); V8 saddle bound and V9 symmetry added; Step 0 measurements listed (S0.1 to S0.4); predictions P6 to P8 added and all predictions stated as hypotheses; input rule excludes the quarantined folders; liner material recorded as not stated (the manganese-bronze parts are the shipper-shaft bushings) |
