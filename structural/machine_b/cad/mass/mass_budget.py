"""WK-20 mass budget: component masses consistent with the OEM data and the physics, with their uncertainty.

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: a mass budget without NCL data, before stress analysis).

Input: mass/wk20_v04_bodies.csv (mass/export_bodies.ps1: volume, surface area and centroid of every CAD body at the full-machine
pose, plus the payload). Output: mass/mass_budget.md and mass/mass_budget.json. Run: python -I mass/mass_budget.py

Method
- Every CAD body is put in a group. The CAD bodies are solid envelopes, so their volume times steel density overstates the mass
  about five times. Each group's mass is therefore given a prior range from what is physical for that kind of part (tags: V = OEM
  spec or nameplate, D = derived from V, EST = estimated from V of similar items, A = assumed):
    plate structures (frames, house, boom, handle): CAD surface area x an equivalent plate thickness (all plates, stiffeners and
      diaphragms smeared over the outer surface), range A;
    machinery, cast and machined parts: CAD solid volume x a fill fraction, range A;
    fixed values where the spec or a nameplate gives them (V).
- Monte Carlo: masses are drawn from the priors (uniform). A draw is kept only if
    C1 the working weight is 779 t (V, 1321 mm shoes), +/- TOL_T;
    C2 the machine does not tip: at every pose of the working range (handle angle, crowd, swing angle, dipper empty or with the
       36 t payload, V) the centre of mass stays inside the crawler support (fore-aft between the tumbler and idler centres,
       sideways inside the shoes' outer edges, V width);
    C3 it can stand on its 13 deg maximum gradient (V) in the travel pose (A: dipper low and retracted, empty), up or down hill.
  The kept draws show which masses the data and physics pin down and which stay as wide as their priors.
- The centres of mass come from the CAD geometry (body centroids weighted by area for plate groups, by volume otherwise). The
  handle, dipper and payload move with the handle (angle and crowd about the shipper shaft); the upper works swing.
"""
import csv, json, math, os, re, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
RHO = 7.85                     # t/m3, steel
W_TOTAL, TOL_T = 779.0, 5.0    # t: working weight with 1321 mm shoes (V); tolerance for fluids, cables and rounding (A)
PAYLOAD = 36.0                 # t (V)
X_TIP, Z_TIP = 4035.0, 8713.0 / 2   # mm: tumbler / idler centres (CAD, from V crawler length) and the crawlers' outer edges (V width)
GRADE = 13.0                   # deg, maximum gradeability (V)
SHIPPER_V04 = np.array([7304.0, 7844.0])   # shipper shaft (fwd, up) in v04 (fit/front_end_fit.md, F0)
Q_GA, D4_GA = 0.0, 6500.0      # full-machine assembly pose (params P_q3, P_d4)
N_DRAWS, SEED = 400_000, 20261201

# ---- groups: (name, kind, prior, tag, note). kind: 'area' -> prior is equivalent plate thickness in mm; 'solid' -> fill fraction;
# 'fixed' -> mass in t; 'range' -> mass in t
GROUPS = [
    ("counterweight", "fixed", 135.0, "V", "spec sheet"),
    ("shoes", "range", (37.6, 92.6), "D", "lower bound from the 13 t between 1321 mm and 1778 mm shoes (V), scaled by width; upper bound the solid CAD shoes"),
    ("crawler_wheels", "solid", (0.25, 0.75), "A", "tumblers and idlers, cast with webs"),
    ("lower_structure", "area", (30, 120), "A", "carbody and crawler frames"),
    ("lower_solid", "solid", (0.5, 1.0), "A", "rollers, roller circle, swing rack, axles, propel gearcases, collector"),
    ("propel_motors", "range", (5.0, 10.0), "EST", "2 x 450 kW; same maker's nameplates give 7.5-8.1 kg/kW (3.4-3.6 t each), widened"),
    ("revolving_frame", "area", (40, 150), "A", "deck (revolving frame)"),
    ("house", "area", (5, 20), "A", "house walls and roof, cab, walkways, stairs, railings"),
    ("gantry", "area", (15, 60), "A", "A-frame and its pins"),
    ("hoist_motors", "fixed", 9.7, "V", "2 x 4.85 t nameplate (M1)"),
    ("hoist_machinery", "solid", (0.3, 0.8), "A", "drum, gearcase, brakes, couplings, shafts, plinths, clamps"),
    ("swing_motors", "fixed", 3.91, "V", "2 x 1.955 t nameplate (M1)"),
    ("swing_machinery", "solid", (0.4, 0.9), "A", "swing gearcases, pinions, shafts"),
    ("aux_transformer", "fixed", 2.35, "V", "nameplate (M1)"),
    ("electrical", "range", (10.0, 35.0), "A", "drive cabinets, main transformer, switchgear, collector housing"),
    ("winches", "solid", (0.3, 0.8), "A", "auxiliary and trip winches"),
    ("ropes", "solid", (0.50, 0.65), "A", "hoist, suspension and trip ropes: metal fill of a stranded rope"),
    ("boom", "area", (15, 60), "A", "boom girder, foot lugs, walkway"),
    ("boom_machinery", "solid", (0.4, 0.9), "A", "sheaves, shafts, shipper shaft and pinions, crowd gearcase, pins"),
    ("crowd_motor", "range", (2.0, 4.0), "EST", "350 kW; same maker's kg/kW gives about 2.7 t, widened"),
    ("saddle", "solid", (0.5, 1.0), "A", "saddle blocks"),
    ("handle", "area", (20, 80), "A", "twin handle legs and tie"),
    ("dipper", "solid", (0.6, 1.6), "A", "dipper, door, bail, braces, lip, teeth (CAD walls already plate-thick)"),
]
GNAMES = [g[0] for g in GROUPS]

# ---- literature values for other WK-series / 35 m3-class shovels (read 2026-12-01; notes/literature_wk_series.md), scaled to the WK-20.
# Tag LIT-scaled: other machines, so ranges, never WK-20 values. Scaling bounds: geometric (mass ~ L^3), plate thickness kept (~ L^2),
# and for the boom the bending demand (~ hoist force x L); each range is then widened by 15 % each way for machine-to-machine spread.
LIT = {
    "boom_35m3_kg": 34505.6, "boom_35m3_len_m": 17.678, "hoist_35m3_kN": 2126.04,   # Wu et al. 2024, Machines 12:520, Eq. (8)/(11) and Tables 1, 4
    "handle_wk55_kg": 42514.0, "dipper_wk55_kg": 84421.0, "dipper_wk55_m3": 58.0,     # Bi et al. 2020, Energies 13:3118, Table 4
    "handle_wk55_len_m": 1.98 * 7,                                                      # Long et al. 2025, JMST 39(6), doi 10.1007/s12206-025-0502-0, Table 6 (1:7 scale model)
}
WK20 = {"boom_len_m": 15.5, "hoist_kN": 1540.0, "handle_len_m": 9.7, "dipper_m3": 20.0}   # V, NCL spec sheet


def lit_ranges():
    kb = WK20["boom_len_m"] / LIT["boom_35m3_len_m"]; b = LIT["boom_35m3_kg"] / 1000
    boom = [b * kb ** 3, b * kb ** 2, b * kb * WK20["hoist_kN"] / LIT["hoist_35m3_kN"]]
    kh = WK20["handle_len_m"] / LIT["handle_wk55_len_m"]; h = LIT["handle_wk55_kg"] / 1000
    handle = [h * kh ** 3, h * kh ** 2]
    c = WK20["dipper_m3"] / LIT["dipper_wk55_m3"]; d = LIT["dipper_wk55_kg"] / 1000
    dipper = [d * c, d * c ** (2 / 3)]
    w = lambda v: (round(min(v) * 0.85, 1), round(max(v) * 1.15, 1))
    return {"boom": w(boom), "handle": w(handle), "dipper": w(dipper)}, {"boom": boom, "handle": handle, "dipper": dipper}


def group_of(part, body):
    b = body
    if part.startswith("WK20_track_shoe"): return "shoes"
    if part.startswith("WK20_crawler_drive_tumbler") or part.startswith("WK20_crawler_front_idler"): return "crawler_wheels"
    if part.startswith("WK20_handle"): return "handle"
    if part.startswith("WK20_saddle"): return "saddle"
    if re.match(r"WK20_(dipper_v|dipper_door|bail|pitch_brace|dipper_latch|dipper_trip_lever)", part): return "dipper"
    if part.startswith("WK20_hoist_ropes") or part.startswith("WK20_trip_rope"): return "ropes"
    if part.startswith("WK20_lower_works"):
        if re.match(r"(Carbody|Crawler_frame|Crawler_mount)", b) and not b.startswith("Crawler_frame_end") or b.startswith("Crawler_frame_end"): return "lower_structure"
        if b.startswith("Motor_propel"): return "propel_motors"
        return "lower_solid"
    if part.startswith("WK20_upper_works"):
        rules = [
            ("counterweight", r"Counterweight"), ("revolving_frame", r"Deck$"),
            ("house", r"(House|Operator_cab|Cab_|Walkway|Railing|Stairs|Boarding_ladder|Brand_|Flange_house|Bolt_flange_house|Flange_operator_cab|Bolt_flange_operator_cab)"),
            ("gantry", r"(Gantry|Susp_pin_gantry)"),
            ("boom", r"(Boom$|Boom_walkway|Boom_foot_lug)"),
            ("crowd_motor", r"(Motor_crowd|Flange_motor_crowd|Bolt_flange_motor_crowd)"),
            ("boom_machinery", r"(Boom_foot_pin|Keeper_boom_foot|Bolt_keeper_boom_foot|Sheave|Keeper_sheave|Bolt_keeper_sheave|Shipper|Bearing_shipper|Crowd_gearcase|Flange_crowd_gearcase|Bolt_flange_crowd_gearcase|Base_motor_crowd|Susp_pin_boom|Trip_sheave|Bolt_joint_trip_sheave)"),
            ("ropes", r"(Suspension_strand|Drum_rope_wrap|Trip_rope)"),
            ("hoist_motors", r"Motor_hoist"),
            ("swing_motors", r"Motor_swing"),
            ("aux_transformer", r"(Transformer_auxiliary|Flange_transformer_auxiliary|Bolt_flange_transformer_auxiliary)"),
            ("electrical", r"(Cabinet_drive|Flange_drive_cabinets|Bolt_flange_drive_cabinets|Transformer_main|Flange_transformer_main|Bolt_flange_transformer_main|Switchgear|Flange_switchgear|Bolt_flange_switchgear|Collector_housing|Flange_collector|Bolt_flange_collector|Bolt_joint_collector)"),
            ("swing_machinery", r"(Gearcase_swing|Swing_pinion|Flange_gearcase_swing|Bolt_flange_gearcase_swing|Flange_motor_swing|Bolt_flange_motor_swing)"),
            ("winches", r"(Plinth_aux|Flange_plinth_aux|Bolt_flange_plinth_aux|Flange_aux|Bolt_flange_aux|Drum_aux|Aux_winch|Motor_aux|Drum_trip|Gearcase_trip|Motor_trip|Trip_drum|Trip_motor|Trip_winch|Bolt_joint_trip_winch|Rope_clamp_trip|Bolt_joint_rope_clamp_trip)"),
            ("hoist_machinery", r"(Drum_hoist|Bearing_drum|Gearcase_hoist|Flange_gearcase_hoist|Bolt_flange_gearcase_hoist|Brake_|Coupling_hoist|Hoist_motor_shaft|Plinth_hoist|Flange_plinth_hoist|Bolt_flange_plinth_hoist|Flange_drum_hoist|Bolt_flange_drum_hoist|Rope_clamp_drum|Bolt_joint_rope_clamp|Bolt_joint_drum|Bolt_joint_caliper|Flange_motor_hoist|Bolt_flange_motor_hoist)"),
        ]
        for g, pat in rules:
            if re.match(pat, b): return g
    return None


def load(path=None):
    rows = list(csv.DictReader(open(path or os.path.join(HERE, "wk20_v04_bodies.csv"), encoding="utf-8")))
    acc = {g: {"V": 0.0, "A": 0.0, "wsum": 0.0, "c": np.zeros(3), "n": 0} for g in GNAMES}
    unmatched, payload = [], None
    kind = {g[0]: g[1] for g in GROUPS}
    for r in rows:
        V, A = float(r["volume_m3"]), float(r["area_m2"]); c = np.array([float(r["cx_mm"]), float(r["cy_mm"]), float(r["cz_mm"])])
        if r["component"] == "payload": payload = {"V": V, "c": c}; continue
        g = group_of(r["part"], r["body"])
        if g is None: unmatched.append(r["part"] + ":" + r["body"]); continue
        w = A if kind[g] == "area" else V
        a = acc[g]; a["V"] += V; a["A"] += A; a["wsum"] += w; a["c"] += w * c; a["n"] += 1
    for g in GNAMES:
        a = acc[g]; a["c"] = a["c"] / a["wsum"] if a["wsum"] > 0 else np.zeros(3)
    return acc, payload, unmatched


def draw_masses(acc, rng, n, overrides=None):
    M = np.zeros((n, len(GROUPS)))
    for j, (g, kind, prior, tag, note) in enumerate(GROUPS):
        a = acc[g]
        if overrides and g in overrides: kind, prior = "range", overrides[g]
        if kind == "fixed": M[:, j] = prior
        elif kind == "range": M[:, j] = rng.uniform(prior[0], prior[1], n)
        elif kind == "solid": M[:, j] = a["V"] * RHO * rng.uniform(prior[0], prior[1], n)
        elif kind == "area": M[:, j] = a["A"] * rng.uniform(prior[0], prior[1], n) / 1000 * RHO
    return M


def rot_q(v, q):   # rotate (fwd, up) by the handle angle q (rad)
    return np.array([v[0] * math.cos(q) - v[1] * math.sin(q), v[0] * math.sin(q) + v[1] * math.cos(q)])


def positions(acc, payload, q_deg, d4, swing_deg, shipper, ga_shipper=SHIPPER_V04):
    """machine-frame centre of each group (and the payload) at a pose; shipper = shaft position (fwd, up) for this geometry,
    ga_shipper = the shaft position in the assembly the bodies were exported from (v04 by default)"""
    dO = shipper - ga_shipper
    q = math.radians(q_deg); P = {}
    for g in GNAMES + ["payload"]:
        c = (payload["c"] if g == "payload" else acc[g]["c"]).copy()
        if g in ("handle", "dipper", "payload", "saddle"):
            l = c[:2] - ga_shipper                       # handle frame at the assembly pose (q = 0)
            if g != "saddle": l = l + np.array([d4 - D4_GA, 0.0])
            xy = shipper + rot_q(l, q - math.radians(Q_GA))
            c = np.array([xy[0], xy[1], c[2]])
        elif g == "boom_machinery":
            c = c.copy(); c[:2] += 0.5 * dO                 # about half of it (shipper shaft, pinions, gearcase) moves with the shaft
        if g not in ("shoes", "crawler_wheels", "lower_structure", "lower_solid", "propel_motors"):
            s = math.radians(swing_deg); x, z = c[0], c[2]
            c = np.array([x * math.cos(s) - z * math.sin(s), c[1], x * math.sin(s) + z * math.cos(s)])
        P[g] = c
    return P


def run(variant, acc, payload, rng, return_draws=False):
    M = draw_masses(acc, rng, N_DRAWS, variant.get("overrides")); tot = M.sum(1)
    keep = np.abs(tot - W_TOTAL) <= TOL_T
    margin_min = np.full(N_DRAWS, np.inf); worst_pose = [None] * 1
    qs, ds = variant["q"], variant["d4"]
    for q in qs:
        for d4 in ds:
            for sw in (0, 45, 90, 135, 180):
                Pp = positions(acc, payload, q, d4, sw, variant["shipper"], variant.get("ga_shipper", SHIPPER_V04))
                R = np.array([Pp[g] for g in GNAMES])                       # G x 3
                for load in (0.0, PAYLOAD):
                    num = M @ R + load * Pp["payload"]; den = tot + load
                    x, z = num[:, 0] / den, num[:, 2] / den
                    m = np.minimum(X_TIP - np.abs(x), Z_TIP - np.abs(z))    # distance to the nearest tipping line, mm
                    margin_min = np.minimum(margin_min, m)
    keep2 = keep & (margin_min > 0)
    # upper-works centre of mass (swing 0) over the working range, empty and loaded: its most rearward and most forward positions
    up = [g for g in GNAMES if g not in ("shoes", "crawler_wheels", "lower_structure", "lower_solid", "propel_motors")]; idx = [GNAMES.index(g) for g in up]
    mu = M[:, idx]; tu = mu.sum(1); ux_min = np.full(N_DRAWS, np.inf); ux_max = np.full(N_DRAWS, -np.inf)
    for q in qs:
        for d4 in ds:
            Pp = positions(acc, payload, q, d4, 0, variant["shipper"], variant.get("ga_shipper", SHIPPER_V04)); Ru = np.array([Pp[g][0] for g in up])
            for load in (0.0, PAYLOAD):
                ux = (mu @ Ru + load * Pp["payload"][0]) / (tu + load); ux_min = np.minimum(ux_min, ux); ux_max = np.maximum(ux_max, ux)
    if variant.get("centre_tol") is not None: keep2 = keep2 & (np.abs((ux_min + ux_max) / 2) <= variant["centre_tol"])
    # C3: travel pose on the maximum gradient (fore-aft, up or down hill)
    Pt = positions(acc, payload, variant["travel"][0], variant["travel"][1], 0, variant["shipper"], variant.get("ga_shipper", SHIPPER_V04))
    R = np.array([Pt[g] for g in GNAMES]); num = M @ R; x, y = num[:, 0] / tot, num[:, 1] / tot
    grade_margin = X_TIP - (np.abs(x) + y * math.tan(math.radians(GRADE)))
    keep3 = keep2 & (grade_margin > 0)
    out = {"variant": variant["id"], "what": variant["what"], "centre_tol_mm": variant.get("centre_tol"), "overrides_t": variant.get("overrides"), "draws": N_DRAWS, "kept_C1": int(keep.sum()), "kept_C1_C2": int(keep2.sum()), "kept_all": int(keep3.sum())}
    K = M[keep3]
    def pct(a): return [float(np.percentile(a, p)) for p in (5, 50, 95)] if len(a) else [float("nan")] * 3
    out["groups"] = {g: {"prior_t": [float(M[:, j].min()), float(M[:, j].max())], "kept_t": pct(K[:, j])} for j, g in enumerate(GNAMES)}
    sums = {"front end: boom + boom machinery + crowd motor": ["boom", "boom_machinery", "crowd_motor"], "handle": ["handle"], "dipper (empty)": ["dipper"],
            "handle + dipper (M1 estimate 56.5 t; literature 54.3-90.3 t, other machines)": ["handle", "dipper"],
            "lower works": ["shoes", "crawler_wheels", "lower_structure", "lower_solid", "propel_motors"],
            "upper works without the front end": [g for g in GNAMES if g not in ("shoes", "crawler_wheels", "lower_structure", "lower_solid", "propel_motors", "boom", "boom_machinery", "crowd_motor", "handle", "dipper", "saddle")]}
    out["sums"] = {k: pct(K[:, [GNAMES.index(g) for g in v]].sum(1)) for k, v in sums.items()}
    out["tipping_margin_mm"] = pct(margin_min[keep3]); out["grade_margin_mm"] = pct(grade_margin[keep3])
    out["prior_kept_fraction_by_constraint"] = {"C1 weight": float(keep.mean()), "C2 no tipping, of C1": float(keep2.sum() / max(keep.sum(), 1)), "C3 gradient, of C1+C2": float(keep3.sum() / max(keep2.sum(), 1))}
    # upper-works centre (swing 0, front end at the assembly pose, empty) and its excursion over the working range, for the roller circle
    out["upper_works_com_fwd_mm"] = {"most rearward (5/50/95 %)": pct(ux_min[keep3]), "most forward (5/50/95 %)": pct(ux_max[keep3]), "midpoint (5/50/95 %)": pct(((ux_min + ux_max) / 2)[keep3])}
    return (out, K) if return_draws else out


def main():
    acc, payload, unmatched = load()
    rng = np.random.default_rng(SEED)
    sh = lambda s: np.array([3415.0, 3955.0]) + s * np.array([math.cos(math.pi / 4), math.sin(math.pi / 4)])   # shaft along the boom from the foot (V boom geometry)
    variants = [
        {"id": "B0", "what": "v04 front end (shaft 5.5 m along the boom; handle -45..25 deg, crowd 4200..8800 mm)", "shipper": SHIPPER_V04,
         "q": (-45, -20, 0, 15, 25), "d4": (4200, 6500, 8800), "travel": (-45, 4200)},
        {"id": "B1", "what": "shaft 7.3 m along the boom (rough photo check), same limits", "shipper": sh(7300.0),
         "q": (-45, -20, 0, 15, 25), "d4": (4200, 6500, 8800), "travel": (-45, 4200)},
        {"id": "B2", "what": "front end of fit A1 (shaft 8.675 m; handle -80..17 deg, crowd 4200..7231 mm)", "shipper": sh(8675.0),
         "q": (-80, -45, -20, 0, 17), "d4": (4200, 5700, 7231), "travel": (-80, 4200)},
        {"id": "C0", "what": "as B0, plus the design assumption (A, not from a source) that the counterweight centres the upper works' centre-of-mass excursion on the swing axis within 300 mm", "shipper": SHIPPER_V04,
         "q": (-45, -20, 0, 15, 25), "d4": (4200, 6500, 8800), "travel": (-45, 4200), "centre_tol": 300.0},
        {"id": "C2", "what": "as B2 (fit A1 front end), plus the same centring assumption", "shipper": sh(8675.0),
         "q": (-80, -45, -20, 0, 17), "d4": (4200, 5700, 7231), "travel": (-80, 4200), "centre_tol": 300.0},
    ]
    lr, lraw = lit_ranges()
    variants.append({"id": "L0", "what": "literature-scaled priors for the boom girder, handle and dipper (LIT-scaled, other machines; see LIT in the script), shaft at 0.397 of the boom (6153 mm, 35 m3 proportion), v04 limits",
                     "shipper": sh(6153.0), "q": (-45, -20, 0, 15, 25), "d4": (4200, 6500, 8800), "travel": (-45, 4200), "overrides": lr})
    results = [run(v, acc, payload, rng) for v in variants]
    report = {"groups": {g: {"kind": k, "prior": p, "tag": t, "note": nt, "cad_volume_m3": acc[g]["V"], "cad_area_m2": acc[g]["A"], "bodies": acc[g]["n"],
                             "centre_mm_at_assembly_pose": [float(v) for v in acc[g]["c"]]} for g, k, p, t, nt in GROUPS},
              "payload_centre_mm_at_assembly_pose": [float(v) for v in payload["c"]], "unmatched_bodies": unmatched, "results": results,
              "literature_scaled": {"inputs": LIT, "wk20": WK20, "scaled_t": lraw, "prior_ranges_t": lr}}
    json.dump(report, open(os.path.join(HERE, "mass_budget.json"), "w"), indent=1)
    write_md(report)
    for r in results: print(r["variant"], "kept", r["kept_all"], "of", r["draws"], "| fractions", {k: round(v, 3) for k, v in r["prior_kept_fraction_by_constraint"].items()})
    print("unmatched bodies:", len(unmatched), unmatched[:10])


def f(v, d=0): return "-" if v != v else f"{v:.{d}f}"


def write_md(rep):
    L = ["# WK-20 mass budget (no NCL data)", "",
         "Generated by `structural/machine_b/cad/mass/mass_budget.py` from `mass/wk20_v04_bodies.csv` (`mass/export_bodies.ps1`, v04 full-machine assembly). "
         "Masses in t, centres in mm (X forward, Y up, Z lateral; swing axis at X = Z = 0).", "",
         f"Constraints: C1 working weight {W_TOTAL:.0f} +/- {TOL_T:.0f} t (V); C2 no tipping at any pose of the working range, swing 0-180 deg, dipper empty or with {PAYLOAD:.0f} t (V); "
         f"C3 standing on the {GRADE:.0f} deg maximum gradient (V) in the travel pose. Draws: {N_DRAWS:,} per variant from the priors below.", "",
         "## Groups and priors", "", "| Group | Prior | Tag | CAD volume m3 | CAD area m2 | Centre at assembly pose (fwd, up) mm | Note |", "|-|-|-|-|-|-|-|"]
    for g, d in rep["groups"].items():
        k, p = d["kind"], d["prior"]
        pr = f"{p:.2f} t" if k == "fixed" else (f"{p[0]}-{p[1]} t" if k == "range" else (f"plate {p[0]}-{p[1]} mm x area" if k == "area" else f"fill {p[0]}-{p[1]} x solid"))
        c = d["centre_mm_at_assembly_pose"]
        L.append(f"| {g} | {pr} | {d['tag']} | {d['cad_volume_m3']:.2f} | {d['cad_area_m2']:.1f} | {c[0]:.0f}, {c[1]:.0f} | {d['note']} |")
    ls = rep["literature_scaled"]
    L += ["", "Literature-scaled priors (variant L0; other machines, so ranges only): " + "; ".join(f"{g} {ls['prior_ranges_t'][g][0]}-{ls['prior_ranges_t'][g][1]} t (scaled values " + ", ".join(f"{v:.1f}" for v in ls['scaled_t'][g]) + " t)" for g in ls['prior_ranges_t']) + "."]
    L += ["", f"Payload centre at the assembly pose: {rep['payload_centre_mm_at_assembly_pose'][0]:.0f}, {rep['payload_centre_mm_at_assembly_pose'][1]:.0f} mm. Bodies not in any group: {len(rep['unmatched_bodies'])}.", ""]
    for r in rep["results"]:
        L += [f"## {r['variant']}: {r['what']}", "",
              *( [f"Priors replaced for this variant: " + ", ".join(f"{g} {v[0]}-{v[1]} t" for g, v in r['overrides_t'].items()) + ".", ""] if r.get('overrides_t') else [] ),
              f"Kept {r['kept_all']:,} of {r['draws']:,} draws (C1: {r['kept_C1']:,}; C1 and C2: {r['kept_C1_C2']:,}).", "",
              "| Group | Prior range t | Kept: 5 % | median | 95 % | Equivalent density for the CAD solids, kg/m3 (median / CAD volume) |", "|-|-|-|-|-|-|"]
        for g, d in r["groups"].items():
            vol = rep["groups"][g]["cad_volume_m3"]
            L.append(f"| {g} | {f(d['prior_t'][0], 1)}-{f(d['prior_t'][1], 1)} | {f(d['kept_t'][0], 1)} | {f(d['kept_t'][1], 1)} | {f(d['kept_t'][2], 1)} | {f(d['kept_t'][1] / vol * 1000) if vol > 0 else '-'} |")
        L += ["", "| Sum | 5 % | median | 95 % |", "|-|-|-|-|"]
        for k, v in r["sums"].items(): L.append(f"| {k} | {f(v[0], 1)} | {f(v[1], 1)} | {f(v[2], 1)} |")
        tm, gm = r["tipping_margin_mm"], r["grade_margin_mm"]; uc = r["upper_works_com_fwd_mm"]
        L += ["", f"Least distance of the centre of mass to a tipping line over all poses: {f(tm[0])} / {f(tm[1])} / {f(tm[2])} mm (5/50/95 %). "
              f"On the {GRADE:.0f} deg gradient: {f(gm[0])} / {f(gm[1])} / {f(gm[2])} mm.",
              f"Upper works' centre of mass over the working range (swing 0): most rearward {f(uc['most rearward (5/50/95 %)'][1])} mm, most forward {f(uc['most forward (5/50/95 %)'][1])} mm, midpoint {f(uc['midpoint (5/50/95 %)'][0])} / {f(uc['midpoint (5/50/95 %)'][1])} / {f(uc['midpoint (5/50/95 %)'][2])} mm (medians; midpoint 5/50/95 %); "
              "the swing roller circle (A_swing_dia 4800 mm, unverified) has radius 2400 mm.", ""]
    open(os.path.join(HERE, "mass_budget.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()
