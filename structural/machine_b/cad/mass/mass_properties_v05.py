"""WK-20 v05 mass properties: the masses, centres and inertias the dynamics and stress work should use, for the v05 geometry.

Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: rebuild the CAD as v05 with the fitted front end and the
literature-scaled masses). The CAD keeps its solid-envelope materials (geometry only); masses come from the budget, as the v04
audit decided (notes/v04_electrical_system_and_audit.md, section 9).

Input: mass/wk20_v05_bodies.csv (mass/export_bodies.ps1 on models/v05_front_end_fit/1_full_machine/WK20_full_machine_v05.SLDASM)
and params/wk20_envelope_params_v05.json. Method: the mass budget (mass_budget.py) with the literature-scaled priors for the boom,
handle and dipper (variant L0), on the v05 bodies, limits and shaft position; then, for every kept draw, the handle + dipper
assembly's mass, centre and moment of inertia, with each group's density uniform over its CAD solid (each group's mass times the
mass distribution of its CAD shape: a fair approximation for the slender handle and the plate-walled dipper).
Output: mass/mass_properties_v05.md and .json. Run: python -I mass/mass_properties_v05.py
"""
import csv, json, math, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mass_budget as mb

PARAMS = os.path.join(HERE, "..", "params", "wk20_envelope_params_v05.json")
BODIES = os.path.join(HERE, "wk20_v05_bodies.csv")
p = json.load(open(PARAMS, encoding="utf-8")); v = {k: e["value"] for g in ("V", "A", "P") for k, e in p[g].items() if isinstance(e, dict) and "value" in e}
FOOT = np.array([3415.0, 3955.0])                                     # boom foot pin (fwd, up), from the V boom geometry
U45 = np.array([math.cos(math.radians(v["V_boom_ang"])), math.sin(math.radians(v["V_boom_ang"]))])
SHAFT = FOOT + v["A_shipper_along"] * U45
QLO, QHI, DLO, DHI = v["A_q3_min"], v["A_q3_max"], v["A_d4_min"], v["A_d4_max"]
D4_GA = v["P_d4"]


def body_rows():
    return list(csv.DictReader(open(BODIES, encoding="utf-8")))


def group_inertia(rows, group):
    """volume, volume-weighted centre (mm) and volume inertia J_zz about that centre (m^5), from the CAD bodies of a group"""
    B = [r for r in rows if r["component"] != "payload" and mb.group_of(r["part"], r["body"]) == group]
    V = np.array([float(r["volume_m3"]) for r in B]); C = np.array([[float(r["cx_mm"]), float(r["cy_mm"])] for r in B])
    jzz = np.array([float(r["jzz_m5"]) for r in B])
    c = (V[:, None] * C).sum(0) / V.sum()
    d2 = (((C - c) / 1000) ** 2).sum(1)
    return V.sum(), c, float((jzz + V * d2).sum())


def pct(a): return [float(np.percentile(a, q)) for q in (5, 50, 95)]


def main():
    acc, payload, unmatched = mb.load(BODIES)
    payload_note = "payload part of this version"
    if payload is None:
        # the v05 payload part is made by the motion study; until it exists the v04 payload is moved with the handle frame. At the
        # assembly pose (handle 0 deg, crowd 6500 mm) v04 to v05 is a pure shift of the shipper shaft along the boom: checked on
        # the dipper, door, bail pins and handle bodies, which all moved (708.5, 708.5) mm = 1002 mm x cos 45 deg (2026-12-01)
        _, p04, _ = mb.load(os.path.join(HERE, "wk20_v04_bodies.csv"))
        sh = (v["A_shipper_along"] - 5500.0) * U45
        payload = {"V": p04["V"], "c": p04["c"] + np.array([sh[0], sh[1], 0.0])}
        payload_note = "v04 payload moved %.1f / %.1f mm with the handle frame (the v05 payload part is built by the motion study)" % (sh[0], sh[1])
    lr, lraw = mb.lit_ranges()
    variant = {"id": "V05", "what": "v05 geometry (shaft %.0f mm along the boom; handle %.1f..%.1f deg; crowd %.0f..%.0f mm), literature-scaled priors for boom, handle and dipper" % (v["A_shipper_along"], QLO, QHI, DLO, DHI),
               "shipper": SHAFT, "ga_shipper": SHAFT, "q": (QLO, -20, 0, 15, QHI), "d4": (DLO, (DLO + DHI) / 2, DHI), "travel": (QLO, DLO), "overrides": lr}
    out, K = mb.run(variant, acc, payload, np.random.default_rng(mb.SEED), return_draws=True)
    rows = body_rows(); G = mb.GNAMES
    # handle + dipper (with door, bail, braces, teeth): mass, centre, J about the centre (kg m^2), per kept draw
    fe = {}
    for g in ("handle", "dipper", "saddle", "boom"):
        Vg, cg, Jg = group_inertia(rows, g); fe[g] = {"V": Vg, "c": cg, "J": Jg, "m": K[:, G.index(g)] * 1000.0}
    m_hd = fe["handle"]["m"] + fe["dipper"]["m"]
    c_hd = (fe["handle"]["m"][:, None] * fe["handle"]["c"] + fe["dipper"]["m"][:, None] * fe["dipper"]["c"]) / m_hd[:, None]
    I_hd = np.zeros(len(m_hd))
    for g in ("handle", "dipper"):
        rho = fe[g]["m"] / fe[g]["V"]; d2 = (((fe[g]["c"] - c_hd) / 1000) ** 2).sum(1)
        I_hd += rho * fe[g]["J"] + fe[g]["m"] * d2
    bail = [np.array([float(r["cx_mm"]), float(r["cy_mm"])]) for r in rows if r["body"].startswith("Bail_pin_")]
    bail_c = np.mean(bail, axis=0) if bail else np.array([np.nan, np.nan])
    pay = payload["c"][:2]
    # boom: mass and J about the foot pin (kg m^2)
    rho_b = fe["boom"]["m"] / fe["boom"]["V"]; db = ((fe["boom"]["c"] - FOOT) / 1000) ** 2
    I_boom_foot = rho_b * fe["boom"]["J"] + fe["boom"]["m"] * db.sum()
    res = {
        "variant": out, "shaft_mm": SHAFT.tolist(), "assembly_pose": {"q3_deg": 0.0, "d4_mm": D4_GA}, "bail_pin_centre_mm": bail_c.tolist(),
        "handle_plus_dipper": {
            "mass_kg": pct(m_hd),
            "centre_from_shaft_along_handle_mm": pct(c_hd[:, 0] - SHAFT[0]), "centre_from_shaft_normal_mm": pct(c_hd[:, 1] - SHAFT[1]),
            "centre_from_dipper_back_plane_along_handle_mm": pct(c_hd[:, 0] - SHAFT[0] - D4_GA),
            "centre_from_bail_pins_along_handle_mm": pct(c_hd[:, 0] - bail_c[0]), "centre_from_bail_pins_normal_mm": pct(c_hd[:, 1] - bail_c[1]),
            "Izz_about_centre_kg_m2": pct(I_hd)},
        "payload": {"mass_t_rated": mb.PAYLOAD, "centre_from_bail_pins_mm": (pay - bail_c).tolist(), "centre_from_shaft_mm": (pay - SHAFT).tolist(),
                    "note": "rated 36 t (V); the WK-20 dipper paper reports an in-service fill coefficient of about 0.6", "source": payload_note},
        "saddle_mass_kg": pct(fe["saddle"]["m"]),
        "boom": {"mass_kg": pct(fe["boom"]["m"]), "centre_mm": fe["boom"]["c"].tolist(), "Izz_about_foot_pin_kg_m2": pct(I_boom_foot)},
        "M1_comparison": {"M1_m_kg": 56500, "M1_Izz_kg_m2": 305000, "tag": "M1 values are estimates (shovel_params_wk20.m [ESTIMATE])"},
        "unmatched_bodies": unmatched,
    }
    json.dump(res, open(os.path.join(HERE, "mass_properties_v05.json"), "w"), indent=1)
    f = lambda a, d=0: " / ".join(f"{x:,.{d}f}" for x in a)
    hd = res["handle_plus_dipper"]; L = [
        "# WK-20 v05 mass properties", "",
        "Generated by `structural/machine_b/cad/mass/mass_properties_v05.py` from the v05 CAD bodies and `params/wk20_envelope_params_v05.json`. "
        "Values are 5 % / median / 95 % of the mass-budget draws kept by the constraints (literature-scaled priors for the boom, handle and dipper; other priors as in `mass_budget.md`). Not measurements.", "",
        f"Kept draws: {out['kept_all']:,} of {out['draws']:,}. Shipper shaft at fwd {SHAFT[0]:.0f} / up {SHAFT[1]:.0f} mm. Assembly pose: handle 0 deg, crowd {D4_GA:.0f} mm; bail pins at fwd {bail_c[0]:.0f} / up {bail_c[1]:.0f} mm.", "",
        "## Handle + empty dipper (with door, bail, braces, teeth)", "",
        "| Quantity | 5 % / median / 95 % |", "|-|-|",
        f"| Mass, kg | {f(hd['mass_kg'])} |",
        f"| Centre from the shipper shaft, along the handle, mm | {f(hd['centre_from_shaft_along_handle_mm'])} |",
        f"| Centre from the shipper shaft, normal to the handle (+ up), mm | {f(hd['centre_from_shaft_normal_mm'])} |",
        f"| Centre from the dipper back plane, along the handle, mm | {f(hd['centre_from_dipper_back_plane_along_handle_mm'])} |",
        f"| Centre from the bail pins, along the handle, mm | {f(hd['centre_from_bail_pins_along_handle_mm'])} |",
        f"| Centre from the bail pins, normal, mm | {f(hd['centre_from_bail_pins_normal_mm'])} |",
        f"| Izz about the centre, kg m2 | {f(hd['Izz_about_centre_kg_m2'])} |",
        "", f"M1 estimates for comparison: mass 56,500 kg, Izz 305,000 kg m2 ([ESTIMATE] in shovel_params_wk20.m). Saddle blocks (turn with the handle, do not crowd): {f(res['saddle_mass_kg'])} kg.", "",
        "## Payload", "", f"Rated 36 t (V). Centre (assembly pose) from the bail pins: {res['payload']['centre_from_bail_pins_mm'][0]:.0f} / {res['payload']['centre_from_bail_pins_mm'][1]:.0f} mm (along / normal). In-service fill is reported at about 0.6 (WK-20 dipper paper, page 1). Payload centre from: {payload_note}.", "",
        "## Boom girder", "", f"Mass {f(res['boom']['mass_kg'])} kg; centre fwd {res['boom']['centre_mm'][0]:.0f} / up {res['boom']['centre_mm'][1]:.0f} mm; Izz about the foot pin {f(res['boom']['Izz_about_foot_pin_kg_m2'])} kg m2.", "",
        "## Whole machine (from the budget)", "", "| Sum | 5 % / median / 95 % t |", "|-|-|"]
    for k, a in out["sums"].items(): L.append(f"| {k} | {f(a, 1)} |")
    L += ["", f"Least distance of the centre of mass to a tipping line over the v05 working range: {f(out['tipping_margin_mm'])} mm; on the 13 deg gradient {f(out['grade_margin_mm'])} mm. Bodies not in any group: {len(unmatched)}.", "",
          "Inertia note: each group's density is taken as uniform over its CAD solid. For the slender handle and the plate-walled CAD dipper this is close; for hollow box members a thin-walled shell would give a somewhat larger inertia."]
    open(os.path.join(HERE, "mass_properties_v05.md"), "w", encoding="utf-8").write("\n".join(L) + "\n")
    print("\n".join(L[:22]))


if __name__ == "__main__":
    main()
