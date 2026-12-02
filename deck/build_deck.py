"""Build deck/research_progress.pptx from deck/register.json in the CMPDI house style.

Style source: deck/template/cmpdi_base.pptx = the user's first CMPDI progress deck
(Nov 2026) reduced to its title slide and masters (IIT header bar + logo, orange rule,
navy footer, Arial / Arial Narrow, panel colours, peach source strip).

Rules
- Only closed results (register entries) appear; nothing is typed here.
- Every entry's `checks` are verified against the archived summary .mat files first.
  Any mismatch stops the build (exit code 1).
- Result figures come from deck/figures/ (make_deck_figures.m, drawn from archives);
  equations are typeset here with matplotlib mathtext (Computer Modern).
- Text markup in the register: x_{sub} and x^{sup} become real sub/superscripts.

Usage:  python deck/build_deck.py
"""
import copy
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import scipy.io as sio
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt

DECK = Path(__file__).resolve().parent
ROOT = DECK.parent
OUT = DECK / "research_progress.pptx"
EQDIR = DECK / "figures" / "equations"

# CMPDI house palette (measured from the Nov 2026 deck)
NAVY = RGBColor(0x1F, 0x4E, 0x9C)
ORANGE = RGBColor(0xE8, 0x75, 0x1A)
BODY = RGBColor(0x33, 0x33, 0x33)
BLUE_P = RGBColor(0xE3, 0xEE, 0xFA)
GREEN_P = RGBColor(0xE4, 0xF3, 0xE6)
PEACH_P = RGBColor(0xFD, 0xEB, 0xDD)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)
DARK = RGBColor(0x0A, 0x1E, 0x4A)
STATE = {
    "closed": (RGBColor(0x2E, 0x7D, 0x32), "Closed"),
    "in_audit": (ORANGE, "In audit"),
    "not_reaudited": (RGBColor(0x5F, 0x6B, 0x7A), "Not re-audited"),
    "draft": (RGBColor(0x5F, 0x6B, 0x7A), "Draft"),
    "planned": (RGBColor(0x8A, 0x94, 0xA3), "Planned"),
    "blocked": (RGBColor(0xC6, 0x28, 0x28), "Blocked"),
}
SANS, NARROW = "Arial", "Arial Narrow"


# ---------------------------------------------------------------- number checks
def _get(S, path):
    m = re.fullmatch(r"(\w+)(?:\[(\d+)\])?", path)
    v = getattr(S, m.group(1))
    return v[int(m.group(2))] if m.group(2) else v


def verify(reg):
    cache, bad, n = {}, [], 0
    for e in reg["entries"]:
        for c in e["checks"]:
            n += 1
            f = ROOT / c["file"]
            if f not in cache:
                cache[f] = sio.loadmat(f, squeeze_me=True, struct_as_record=False)
            v = _get(cache[f][c["var"]], c["field"])
            if c["value"] == "all":
                ok = all(bool(getattr(v, k)) for k in v._fieldnames)
                got = {k: int(getattr(v, k)) for k in v._fieldnames}
            else:
                got = float(v)
                ok = abs(got - c["value"]) <= c["rtol"] * abs(c["value"])
            if not ok:
                bad.append(f"{e['id']}: {c['file']} {c['field']} = {got}, register says {c['value']}")
    return n, bad


# ---------------------------------------------------------------- rich text
TOK = re.compile(r"([_^])\{([^}]*)\}")


def add_runs(par, s, size, color=BODY, bold=False, font=SANS):
    """Write s into paragraph par, turning _{..} / ^{..} into sub/superscript runs."""
    pos = 0
    for m in TOK.finditer(s):
        if m.start() > pos:
            _run(par, s[pos:m.start()], size, color, bold, font)
        _run(par, m.group(2), size, color, bold, font, baseline="-25000" if m.group(1) == "_" else "30000")
        pos = m.end()
    if pos < len(s):
        _run(par, s[pos:], size, color, bold, font)


def _run(par, t, size, color, bold, font, baseline=None):
    r = par.add_run()
    r.text = t
    f = r.font
    f.size, f.bold, f.name = Pt(size), bold, font
    f.color.rgb = color
    if baseline:
        r._r.get_or_add_rPr().set("baseline", baseline)


def textbox(slide, x, y, w, h, paras, anchor=MSO_ANCHOR.TOP, margin=0.08):
    """paras: list of dicts {t, size, color, bold, font, bullet, align, after}."""
    tb = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Inches(margin)
    tf.margin_top = tf.margin_bottom = Inches(0.04)
    for i, p in enumerate(paras):
        par = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        par.alignment = p.get("align", PP_ALIGN.LEFT)
        par.space_after = Pt(p.get("after", 4))
        if p.get("bullet"):
            pPr = par._p.get_or_add_pPr()
            pPr.set("marL", str(int(Inches(0.22))))
            pPr.set("indent", str(-int(Inches(0.2))))
            bu = pPr.makeelement(qn("a:buChar"), {"char": "•"})
            pPr.append(bu)
        add_runs(par, p["t"], p.get("size", 14), p.get("color", BODY), p.get("bold", False), p.get("font", SANS))
    return tb


def panel(slide, x, y, w, h, fill, line=NAVY):
    s = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    s.fill.solid()
    s.fill.fore_color.rgb = fill
    s.line.color.rgb = line
    s.line.width = Pt(1)
    s.shadow.inherit = False
    return s


def title(slide, t):
    textbox(slide, 0.4, 0.62, 12.4, 0.7, [{"t": t.upper(), "size": 30, "bold": True, "color": ORANGE, "font": NARROW}],
            anchor=MSO_ANCHOR.MIDDLE, margin=0.02)


def source_strip(slide, t, y=6.55, h=0.55):
    panel(slide, 0.4, y, 12.5, h, PEACH_P, ORANGE)
    textbox(slide, 0.5, y, 12.3, h, [{"t": t, "size": 11}], anchor=MSO_ANCHOR.MIDDLE)


def slide_no(slide, n):
    textbox(slide, 12.5, 7.17, 0.6, 0.3, [{"t": str(n), "size": 10, "color": WHITE, "align": PP_ALIGN.RIGHT}],
            anchor=MSO_ANCHOR.MIDDLE, margin=0.02)


def chip(slide, x, y, w, label, value, color):
    panel(slide, x, y, w, 0.36, WHITE, color)
    tb = textbox(slide, x, y, w, 0.36, [{"t": "", "size": 12}], anchor=MSO_ANCHOR.MIDDLE)
    par = tb.text_frame.paragraphs[0]
    par.alignment = PP_ALIGN.CENTER
    add_runs(par, label + ": ", 12, BODY)
    add_runs(par, value, 12, color, bold=True)


def table(slide, x, y, w, rows, colw, head=None, size=12, rowh=0.36):
    allrows = ([head] if head else []) + rows
    t = slide.shapes.add_table(len(allrows), len(colw), Inches(x), Inches(y), Inches(w), Inches(rowh * len(allrows))).table
    tblPr = t._tbl.tblPr
    for a in ("bandRow", "firstRow"):
        tblPr.set(a, "0")
    for j, cw in enumerate(colw):
        t.columns[j].width = Inches(cw)
    for i, row in enumerate(allrows):
        t.rows[i].height = Inches(rowh)
        for j, val in enumerate(row):
            cell = t.cell(i, j)
            cell.margin_left = cell.margin_right = Inches(0.07)
            cell.margin_top = cell.margin_bottom = Inches(0.03)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            is_head = bool(head) and i == 0
            cell.fill.solid()
            cell.fill.fore_color.rgb = NAVY if is_head else WHITE
            par = cell.text_frame.paragraphs[0]
            col = WHITE if is_head else (val[1] if isinstance(val, tuple) else BODY)
            txt = val[0] if isinstance(val, tuple) else str(val)
            add_runs(par, txt, size, col, bold=is_head or j == 0 or isinstance(val, tuple))
    return t


def equation(tex, name, fontsize=22):
    EQDIR.mkdir(parents=True, exist_ok=True)
    f = EQDIR / f"{name}.png"
    plt.rcParams.update({"mathtext.fontset": "cm"})
    fig = plt.figure(figsize=(0.01, 0.01))
    fig.text(0, 0, f"${tex}$", fontsize=fontsize, color="#1a1a1a")
    fig.savefig(f, dpi=300, bbox_inches="tight", pad_inches=0.03, transparent=True)
    plt.close(fig)
    return f


def picture_fit(slide, path, x, y, w, h, center=True):
    from PIL import Image
    iw, ih = Image.open(path).size
    s = min(w / iw, h / ih)
    pw, ph = iw * s, ih * s
    px = x + (w - pw) / 2 if center else x
    py = y + (h - ph) / 2
    return slide.shapes.add_picture(str(path), Inches(px), Inches(py), Inches(pw), Inches(ph))


# ---------------------------------------------------------------- slides
def set_title_slide(s, d, built):
    """Edit the template's title slide in place (keeps artwork and logos)."""
    for sh in s.shapes:
        if not sh.has_text_frame:
            continue
        ps = sh.text_frame.paragraphs
        if ps and ps[0].runs and ps[0].runs[0].text.startswith("Payload estimation"):
            ps[0].runs[0].text = d["subtitle"]
        if len(ps) >= 4 and ps[0].runs and ps[0].runs[0].text == d["author"]:
            ps[3].runs[0].text = f"{d['event']}  |  {built}"


def set_footer(prs, text):
    for lay in prs.slide_layouts:
        if lay.name == "M":
            for sh in lay.shapes:
                if sh.has_text_frame and sh.text_frame.text.startswith("Dynamic Modelling"):
                    sh.text_frame.paragraphs[0].runs[0].text = text
            return lay
    raise RuntimeError("layout M not found in template")


def build(reg, commit):
    d = reg["deck"]
    prs = Presentation(DECK / d["template"])
    built = date.today().strftime("%d %B %Y").lstrip("0")
    M = set_footer(prs, d["footer"])
    set_title_slide(prs.slides[0], d, built)
    n = 1

    def new(t):
        nonlocal n
        s = prs.slides.add_slide(M)
        n += 1
        title(s, t)
        slide_no(s, n)
        return s

    # 2 problem and objectives
    s = new("Problem and objectives")
    syn = d["synopsis"]
    if syn.get("pending"):
        panel(s, 0.4, 1.45, 12.5, 4.9, BLUE_P)
        textbox(s, 0.8, 3.2, 11.7, 1.4, [
            {"t": "Synopsis text pending", "size": 22, "bold": True, "color": NAVY, "align": PP_ALIGN.CENTER},
            {"t": "Problem statement and objectives will be taken verbatim from the approved synopsis.",
             "size": 16, "align": PP_ALIGN.CENTER}])
    else:
        panel(s, 0.4, 1.45, 6.1, 4.9, BLUE_P)
        textbox(s, 0.52, 1.53, 5.86, 4.74, [{"t": "Problem", "size": 20, "bold": True, "color": NAVY}] +
                [{"t": x, "size": 16, "bullet": True} for x in syn["problem"]])
        panel(s, 6.8, 1.45, 6.1, 4.9, GREEN_P)
        textbox(s, 6.92, 1.53, 5.86, 4.74, [{"t": "Objectives", "size": 20, "bold": True, "color": NAVY}] +
                [{"t": x, "size": 16, "bullet": True} for x in syn["objectives"]])
    source_strip(s, "Source: approved synopsis (to be added).")

    # 3 method
    s = new("How each result is produced and checked")
    steps = [("1", "Frozen spec", "question, gates and predictions committed before the run"),
             ("2", "Clean-commit run", "script refuses a dirty repository; logs commit, MATLAB, MD5"),
             ("3", "Gates + predictions", "pass/fail written in advance; failures reported, not re-run"),
             ("4", "Archive + claims", "run files, log, claims.md row; only then onto these slides")]
    for i, (k, h, t) in enumerate(steps):
        x = 0.4 + i * 3.17
        panel(s, x, 1.5, 2.95, 2.3, WHITE)
        circ = s.shapes.add_shape(MSO_SHAPE.OVAL, Inches(x + 0.15), Inches(1.65), Inches(0.55), Inches(0.55))
        circ.fill.solid(); circ.fill.fore_color.rgb = ORANGE; circ.line.fill.background(); circ.shadow.inherit = False
        textbox(s, x + 0.15, 1.65, 0.55, 0.55, [{"t": k, "size": 18, "bold": True, "color": WHITE, "align": PP_ALIGN.CENTER}],
                anchor=MSO_ANCHOR.MIDDLE, margin=0)
        textbox(s, x + 0.8, 1.65, 2.1, 0.55, [{"t": h, "size": 16, "bold": True, "color": NAVY}], anchor=MSO_ANCHOR.MIDDLE)
        textbox(s, x + 0.15, 2.35, 2.7, 1.4, [{"t": t, "size": 14}])
        if i < 3:
            a = s.shapes.add_shape(MSO_SHAPE.RIGHT_ARROW, Inches(x + 2.98), Inches(2.5), Inches(0.17), Inches(0.3))
            a.fill.solid(); a.fill.fore_color.rgb = ORANGE; a.line.fill.background(); a.shadow.inherit = False
    panel(s, 0.4, 4.05, 12.5, 2.3, GREEN_P)
    textbox(s, 0.52, 4.13, 12.26, 2.14, [{"t": "What the status words mean", "size": 16, "bold": True, "color": NAVY}] +
            [{"t": x, "size": 14, "bullet": True} for x in reg["method"]])
    source_strip(s, "Procedure: deck/README.md and each experiment's SPEC.md. Numbers on result slides are checked "
                    "automatically against the archived summary files before this deck is written.")

    # 4 roadmap
    s = new("Milestones M1–M9: where each one stands")
    rows = []
    for m in reg["roadmap"]:
        col, lab = STATE[m["state"]]
        rows.append([m["id"], m["name"], (lab, col), m["audit"]])
    table(s, 0.4, 1.45, 12.5, rows, [0.75, 4.6, 1.75, 5.4], head=["", "Milestone", "Status", "Audit note"], size=14, rowh=0.5)
    source_strip(s, "Source: claims.md roadmap table; audits of 18–19 Nov 2026 and 2 Dec 2026. "
                    "‘Not re-audited’ = earlier results stand as recorded but have not been re-run in this round.")

    # result slides: (a) question, model and setup; (b) results and figure
    for e in reg["entries"]:
        status = "Verified in simulation" if e["status"] == "VERIFICATION" else e["status"]
        s = new(e["title"])
        chip(s, 0.4, 1.4, 4.2, "Status", status, STATE["closed"][0])
        chip(s, 4.8, 1.4, 3.0, "Closed", e["closed"], NAVY)
        panel(s, 0.4, 1.95, 12.5, 0.75, BLUE_P)
        textbox(s, 0.52, 1.95, 12.26, 0.75, [{"t": "Question:  " + e["question"], "size": 16, "bold": True, "color": NAVY}],
                anchor=MSO_ANCHOR.MIDDLE)
        y = 2.85
        for k, tex in enumerate(e.get("equations", [])):
            panel(s, 0.4, y, 12.5, 0.85, WHITE)
            textbox(s, 0.52, y + 0.02, 12.2, 0.3, [{"t": e.get("eq_label", "Model"), "size": 12, "bold": True, "color": NAVY}])
            picture_fit(s, equation(tex, f"{e['id']}_{k}"), 0.7, y + 0.28, 11.9, 0.5)
            y += 1.0
        panel(s, 0.4, y, 7.6, 6.4 - y, GREEN_P)
        textbox(s, 0.52, y + 0.08, 7.36, 6.25 - y, [{"t": "Setup", "size": 16, "bold": True, "color": NAVY}] +
                [{"t": x, "size": 15, "bullet": True, "after": 6} for x in e["setup"]])
        panel(s, 8.2, y, 4.7, 6.4 - y, PEACH_P)
        textbox(s, 8.32, y + 0.08, 4.46, 6.25 - y, [{"t": "Limits", "size": 16, "bold": True, "color": NAVY},
                                                   {"t": e["limits"], "size": 15}])
        source_strip(s, "Source: " + e["sources"])

        s = new(e["title"] + ": results")
        chip(s, 0.4, 1.4, 4.2, "Status", status, STATE["closed"][0])
        chip(s, 4.8, 1.4, 3.0, "Closed", e["closed"], NAVY)
        table(s, 0.4, 1.95, 5.3, [list(r) for r in e["results"]], [1.6, 3.7],
              head=["Case", "Result"], size=13, rowh=0.62)
        picture_fit(s, DECK / e["figure"], 5.9, 1.95, 7.0, 4.5)
        source_strip(s, "Source: " + e["sources"] + ".  Figure drawn from the archived run files by deck/make_deck_figures.m.")

    # open items
    s = new("Open items and next steps")
    panel(s, 0.4, 1.45, 12.5, 4.9, BLUE_P)
    textbox(s, 0.52, 1.55, 12.26, 4.7, [{"t": x, "size": 18, "bullet": True, "after": 10} for x in reg["open_items"]])
    source_strip(s, f"Deck generated from the repository (commit {commit[:7]}) on {built}; "
                    "each closed milestone or sub-part adds its slide in the same commit.")

    prs.save(OUT)
    return n


def main():
    reg = json.loads((DECK / "register.json").read_text(encoding="utf-8"))
    n, bad = verify(reg)
    if bad:
        print("NUMBER CHECK FAILED - deck not built:")
        print("\n".join("  " + b for b in bad))
        sys.exit(1)
    print(f"Number checks: {n}/{n} match the archived summaries")
    missing = [e["figure"] for e in reg["entries"] if not (DECK / e["figure"]).exists()]
    if missing:
        print("Missing figures (run make_deck_figures.m):", missing)
        sys.exit(1)
    commit = subprocess.run(["git", "-C", str(ROOT), "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
    slides = build(reg, commit)
    print(f"Wrote {OUT.relative_to(ROOT)} ({slides} slides)")


if __name__ == "__main__":
    main()
