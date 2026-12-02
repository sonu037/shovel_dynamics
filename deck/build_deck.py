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
INK2 = RGBColor(0x26, 0x32, 0x38)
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
SUB, SUP = "-25000", "30000"

# Typesetting convention (ISO 80000-2, as in journals): quantity symbols italic
# (Latin and lower-case Greek); digits, descriptive labels (\mathrm), function
# names, constants (pi), upper-case Greek operators and units upright; true minus.
GREEK = {"alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ϵ", "varepsilon": "ε",
         "theta": "θ", "lambda": "λ", "mu": "μ", "rho": "ρ", "sigma": "σ", "tau": "τ", "phi": "φ",
         "omega": "ω", "Delta": "Δ", "Sigma": "Σ", "Omega": "Ω", "Theta": "Θ", "pi": "π"}
UPRIGHT_GREEK = {"Delta", "Sigma", "Omega", "Theta", "pi"}
SYMB = {"cdot": "·", "times": "×", "pm": "±", "approx": "≈", "le": "≤", "ge": "≥", "to": "→",
        ",": " ", ";": " ", "quad": " ", "prime": "′"}
FUNCS = {"sin", "cos", "tan", "tanh", "sign", "exp", "ln", "log", "max", "min", "cond"}


def _group(s, i):
    """Return (content, next_index) for a {...} group or a single char at s[i]."""
    if i < len(s) and s[i] == "{":
        depth, j = 1, i + 1
        while j < len(s) and depth:
            depth += {"{": 1, "}": -1}.get(s[j], 0)
            j += 1
        return s[i + 1:j - 1], j
    if i < len(s) and s[i] == "\\":
        m = re.match(r"\\([A-Za-z]+|.)", s[i:])
        return m.group(0), i + m.end()
    return s[i:i + 1], i + 1


def math_runs(s, base=None, upright=False):
    """Inline TeX subset -> [(text, italic, baseline)]."""
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\":
            m = re.match(r"\\([A-Za-z]+|.)", s[i:])
            name, i = m.group(1), i + m.end()
            if name.isalpha() and i < len(s) and s[i] == " ":
                i += 1  # TeX: a space after a control word is not printed
            if name in ("mathrm", "text"):
                g, i = _group(s, i)
                out += math_runs(g, base, upright=True)
            elif name in ("dot", "ddot"):
                g, i = _group(s, i)
                acc = "̇" if name == "dot" else "̈"
                inner = math_runs(g, base, upright)
                if inner:
                    t, it, b = inner[0]
                    inner[0] = (t[0] + acc + t[1:], it, b)
                out += inner
            elif name in GREEK:
                out.append((GREEK[name], not upright and name not in UPRIGHT_GREEK, base))
            elif name in SYMB:
                out.append((SYMB[name], False, base))
            elif name in FUNCS:
                out.append((name + " ", False, base))
            else:
                out.append((name, False, base))
        elif c in "_^":
            g, i = _group(s, i + 1)
            out += math_runs(g, SUB if c == "_" else SUP, upright)
        elif c in "{}":
            i += 1
        elif c == "-":
            out.append(("−", False, base)); i += 1
        elif c.isalpha():
            out.append((c, not upright, base)); i += 1
        else:
            out.append((c, False, base)); i += 1
    merged = []
    for t, it, b in out:
        if merged and merged[-1][1] == it and merged[-1][2] == b:
            merged[-1] = (merged[-1][0] + t, it, b)
        else:
            merged.append((t, it, b))
    return merged


def add_runs(par, s, size, color=BODY, bold=False, font=SANS):
    """Write s into paragraph par. $...$ is inline math; outside it x_{..}/x^{..} are
    upright sub/superscripts (units, powers of ten)."""
    for k, part in enumerate(s.split("$")):
        if not part:
            continue
        if k % 2:
            for t, it, b in math_runs(part):
                _run(par, t, size, color, bold, font, baseline=b, italic=it)
            continue
        pos = 0
        for m in TOK.finditer(part):
            if m.start() > pos:
                _run(par, part[pos:m.start()], size, color, bold, font)
            _run(par, m.group(2), size, color, bold, font, baseline=SUB if m.group(1) == "_" else SUP)
            pos = m.end()
        if pos < len(part):
            _run(par, part[pos:], size, color, bold, font)


SUBCH = dict(zip("0123456789+−-()aeoxhklmnpstvruij", "₀₁₂₃₄₅₆₇₈₉₊₋₋₍₎ₐₑₒₓₕₖₗₘₙₚₛₜᵥᵣᵤᵢⱼ"))
SUPCH = dict(zip("0123456789+−-()nTi", "⁰¹²³⁴⁵⁶⁷⁸⁹⁺⁻⁻⁽⁾ⁿᵀⁱ"))


def _script(t, table, mark):
    if all(ch in table for ch in t):
        return "".join(table[ch] for ch in t)
    return f"{mark}{t}" if len(t) == 1 else f"{mark}({t})"


def plain(s):
    """Markup -> readable Unicode for speaker notes (f_v3 -> f_(v3) when no glyph exists)."""
    out = []
    for k, part in enumerate(s.split("$")):
        if k % 2:
            runs = math_runs(part)
            i = 0
            while i < len(runs):
                t, _, b = runs[i]
                if b is None:
                    out.append(t); i += 1; continue
                grp = t
                while i + 1 < len(runs) and runs[i + 1][2] == b:
                    i += 1; grp += runs[i][0]
                out.append(_script(grp, SUBCH, "_") if b == SUB else _script(grp, SUPCH, "^"))
                i += 1
        else:
            out.append(TOK.sub(lambda m: _script(m.group(2), SUBCH if m.group(1) == "_" else SUPCH,
                                                 "_" if m.group(1) == "_" else "^"), part))
    return "".join(out)


def _run(par, t, size, color, bold, font, baseline=None, italic=False):
    r = par.add_run()
    r.text = t
    f = r.font
    f.size, f.bold, f.name = Pt(size), bold, font
    f.italic = italic or None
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


def notes(slide, text):
    slide.notes_slide.notes_text_frame.text = text


def reset_notes_master(prs):
    """The template's notes master has no body placeholder; drop it (and any old notes
    slides) so python-pptx creates its standard one and notes show in Presenter View."""
    from pptx.opc.constants import RELATIONSHIP_TYPE as RT
    for rId, rel in list(prs.part.rels.items()):
        if rel.reltype == RT.NOTES_MASTER:
            prs.part.drop_rel(rId)
    lst = prs.part._element.find(qn("p:notesMasterIdLst"))
    if lst is not None:
        prs.part._element.remove(lst)
    for sl in prs.slides:
        for rId, rel in list(sl.part.rels.items()):
            if rel.reltype == RT.NOTES_SLIDE:
                sl.part.drop_rel(rId)


def numbers_note(e):
    lines = ["EVERY NUMBER ON THESE SLIDES AND WHERE IT COMES FROM"]
    for r in e["results"]:
        lines.append(f"- {plain(r[0])}: {plain(r[1])}")
    lines.append("Automatically checked against the archive before this deck was built:")
    for c in e["checks"]:
        v = "all PASS flags true" if c["value"] == "all" else f"{c['value']} (tolerance {c['rtol']:g} relative)"
        lines.append(f"  {c['file']} -> {c['var']}.{c['field']} = {v}")
    lines.append("Full numbers: the run log named in the source line; claims.md row for this experiment.")
    return "\n".join(lines)


def qa_note(e):
    return "\n".join(["LIKELY QUESTIONS"] + [f"Q: {plain(q)}\nA: {plain(a)}" for q, a in e["qa"]])


# ---------------------------------------------------------------- infographic cards
# Card language: outlined frame, filled inner card, darker number disc, white text,
# small connector rings between cards, dotted foot. Palette below; CMPDI frame kept.
PAL = [RGBColor(0x3D, 0x6A, 0x96), RGBColor(0x8A, 0x1C, 0x5C), RGBColor(0xE0, 0x9A, 0x2E), RGBColor(0xB3, 0x3B, 0x2E),
       RGBColor(0x2E, 0x7D, 0x6E), RGBColor(0x5A, 0x4E, 0x8C)]
SCOL = {"closed": RGBColor(0x2E, 0x7D, 0x32), "in_audit": RGBColor(0xE0, 0x9A, 0x2E),
        "not_reaudited": RGBColor(0x3D, 0x6A, 0x96), "draft": RGBColor(0x8A, 0x1C, 0x5C),
        "planned": RGBColor(0x7F, 0x8C, 0x99), "blocked": RGBColor(0xB3, 0x3B, 0x2E)}


def shade(c, f=0.72):
    return RGBColor(int(c[0] * f), int(c[1] * f), int(c[2] * f))


def rrect(slide, x, y, w, h, fill=None, line=None, lw=1.5, radius=0.1):
    s = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(y), Inches(w), Inches(h))
    s.adjustments[0] = radius
    if fill is None:
        s.fill.background()
    else:
        s.fill.solid(); s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line; s.line.width = Pt(lw)
    s.shadow.inherit = False
    return s


def disc(slide, cx, cy, d, fill, text, size=16, line=None):
    s = slide.shapes.add_shape(MSO_SHAPE.OVAL, Inches(cx - d / 2), Inches(cy - d / 2), Inches(d), Inches(d))
    s.fill.solid(); s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line; s.line.width = Pt(1.5)
    s.shadow.inherit = False
    if text:
        textbox(slide, cx - d / 2, cy - d / 2, d, d, [{"t": text, "size": size, "bold": True, "color": WHITE,
                                                      "align": PP_ALIGN.CENTER}], anchor=MSO_ANCHOR.MIDDLE, margin=0)
    return s


def ring(slide, cx, cy, color, d=0.13):
    disc(slide, cx, cy, d, WHITE, None, line=color)


def hline(slide, x1, x2, y, color, w=1.5):
    ln = slide.shapes.add_connector(1, Inches(x1), Inches(y), Inches(x2), Inches(y))
    ln.line.color.rgb = color; ln.line.width = Pt(w)
    return ln


def card(slide, x, y, w, h, color, num, head, body, hsize=15, bsize=12, align=PP_ALIGN.CENTER, dd=0.58):
    """Collidu-style card: outline frame, filled inner card, number disc, white text."""
    rrect(slide, x, y, w, h, WHITE, color, 1.5, 0.12)
    rrect(slide, x + 0.1, y + 0.1, w - 0.2, h - 0.32, color, None, radius=0.1)
    disc(slide, x + w / 2, y + 0.18 + dd / 2, dd, shade(color), num, size=17 if dd > 0.5 else 14)
    paras = []
    if head:
        paras.append({"t": head, "size": hsize, "bold": True, "color": WHITE, "align": align, "after": 4})
    if body:
        for b in (body if isinstance(body, list) else [body]):
            paras.append({"t": b, "size": bsize, "color": WHITE, "align": align, "after": 3})
    textbox(slide, x + 0.16, y + 0.27 + dd, w - 0.32, h - 0.55 - dd, paras)
    for k in range(5):  # dotted foot
        disc(slide, x + w / 2 + (k - 2) * 0.16, y + h - 0.11, 0.045, color, None)


def card_row(slide, items, x, y, w, h, gap=0.32, colors=None, **kw):
    """items: [(num, head, body)]; cards joined by connector rings like the reference."""
    n = len(items)
    cw = (w - gap * (n - 1)) / n
    for i, (num, head, body) in enumerate(items):
        col = (colors or PAL)[i % len(colors or PAL)]
        cx = x + i * (cw + gap)
        card(slide, cx, y, cw, h, col, num, head, body, **kw)
        if i < n - 1:
            nxt = (colors or PAL)[(i + 1) % len(colors or PAL)]
            ym = y + h / 2
            hline(slide, cx + cw, cx + cw + gap / 2, ym, col)
            hline(slide, cx + cw + gap / 2, cx + cw + gap, ym, nxt)
            ring(slide, cx + cw + 0.02, ym, col)
            ring(slide, cx + cw + gap - 0.02, ym, nxt)


def tab_row(slide, x, y, w, h, color, label, body, lsize=13, bsize=13, lw=1.75):
    """Horizontal result card: coloured label tab with disc, outlined body."""
    rrect(slide, x, y, w, h, WHITE, color, 1.5, 0.18)
    rrect(slide, x, y, lw, h, color, None, radius=0.18)
    textbox(slide, x + 0.08, y, lw - 0.12, h, [{"t": label, "size": lsize, "bold": True, "color": WHITE}],
            anchor=MSO_ANCHOR.MIDDLE)
    textbox(slide, x + lw + 0.08, y, w - lw - 0.14, h, [{"t": body, "size": bsize}], anchor=MSO_ANCHOR.MIDDLE)


def subtitle_line(slide, t):
    textbox(slide, 0.4, 1.22, 12.4, 0.35, [{"t": t, "size": 15, "color": RGBColor(0x59, 0x59, 0x59)}], margin=0.02)


# ---------------------------------------------------------------- build
def build(reg, commit):
    d = reg["deck"]
    prs = Presentation(DECK / d["template"])
    reset_notes_master(prs)
    built = date.today().strftime("%d %B %Y").lstrip("0")
    M = set_footer(prs, d["footer"])
    set_title_slide(prs.slides[0], d, built)
    notes(prs.slides[0], "Title slide from the November 2026 CMPDI deck (same artwork and logos). "
                         f"This deck is generated from the repository at commit {commit[:7]} on {built}; "
                         "every number on a result slide was checked against the archived run files before the file was written.")
    n = 1

    def new(t, sub=None):
        nonlocal n
        s = prs.slides.add_slide(M)
        n += 1
        title(s, t)
        if sub:
            subtitle_line(s, sub)
        slide_no(s, n)
        return s

    # 2 project and contribution
    pj = reg["project"]
    s = new(pj["title"], "What MT-189 is, and which part of it is mine")
    for k, (head, items, col) in enumerate(((pj["left_head"], pj["left"], PAL[0]), (pj["right_head"], pj["right"], PAL[1]))):
        x = 0.4 + k * 6.4
        rrect(s, x, 1.7, 6.1, 4.7, WHITE, col, 1.5, 0.06)
        rrect(s, x + 0.1, 1.8, 5.9, 0.62, col, None, radius=0.2)
        disc(s, x + 0.45, 2.11, 0.48, shade(col), f"0{k + 1}", size=14)
        textbox(s, x + 0.8, 1.8, 5.1, 0.62, [{"t": head, "size": 19, "bold": True, "color": WHITE}], anchor=MSO_ANCHOR.MIDDLE)
        textbox(s, x + 0.2, 2.55, 5.7, 3.8, [{"t": t, "size": 16, "bullet": True, "after": 7} for t in items])
    source_strip(s, pj["source"])
    notes(s, plain(pj["notes"]))

    # 3 method
    s = new("How each result is produced and checked", "Four steps every number on the result slides has passed")
    card_row(s, [("01", "Frozen spec", "Question, gates and predictions committed to git before the run"),
                 ("02", "Clean-commit run", "Script refuses a dirty repository; logs commit, MATLAB version and model MD5"),
                 ("03", "Gates + predictions", "Pass/fail written in advance; failures reported, not re-run"),
                 ("04", "Archive + claims", "Run files, log and claims.md row; only then onto these slides")],
             0.5, 1.75, 12.3, 2.75, hsize=17, bsize=13)
    rrect(s, 0.4, 4.7, 12.5, 1.7, WHITE, NAVY, 1.0, 0.08)
    textbox(s, 0.55, 4.76, 12.2, 1.6, [{"t": x, "size": 14, "bullet": True, "after": 3} for x in reg["method"]])
    source_strip(s, "Procedure: deck/README.md and each experiment's SPEC.md. Numbers on result slides are checked "
                    "automatically against the archived summary files before this deck is written.")
    notes(s, "Why this slide: it answers ‘how do I know these numbers are real?’ before anyone asks. "
             "Frozen spec = the question, gates and predictions are committed to git before the run, so they cannot be adjusted afterwards. "
             "Clean-commit run = the script stops if any file is uncommitted, so every result maps to exact code. "
             "Failed predictions are kept and reported (e.g. the two M1 closure attempts that stopped at gate G0 are logged). "
             "Verification vs validation: everything so far is verification in simulation; no real-machine validation is claimed.")

    # 4 roadmap: nine milestone cards coloured by status
    s = new("Milestones M1–M9: where each one stands", "Colour = status after the re-audit of 2 December 2026")
    rm = reg["roadmap"]
    rows = [rm[:5], rm[5:]]
    for r, row in enumerate(rows):
        cw, gap = 2.3, 0.25
        x0 = 0.4 + (12.5 - (len(row) * cw + (len(row) - 1) * gap)) / 2
        y = 1.72 + r * 2.38
        for i, m in enumerate(row):
            col = SCOL[m["state"]]
            x = x0 + i * (cw + gap)
            rrect(s, x, y, cw, 2.2, WHITE, col, 1.5, 0.1)
            rrect(s, x + 0.08, y + 0.08, cw - 0.16, 0.62, col, None, radius=0.25)
            textbox(s, x + 0.1, y + 0.08, 0.9, 0.62, [{"t": m["id"], "size": 20, "bold": True, "color": WHITE}],
                    anchor=MSO_ANCHOR.MIDDLE)
            textbox(s, x + 0.85, y + 0.08, cw - 0.95, 0.62, [{"t": STATE[m["state"]][1], "size": 12, "bold": True,
                                                             "color": WHITE, "align": PP_ALIGN.RIGHT}], anchor=MSO_ANCHOR.MIDDLE)
            textbox(s, x + 0.08, y + 0.75, cw - 0.16, 1.4, [{"t": m["name"], "size": 13, "bold": True, "color": INK2, "after": 3},
                                                            {"t": m["audit"], "size": 10.5}])
            if i < len(row) - 1:
                ring(s, x + cw + gap / 2, y + 1.1, col, 0.1)
    source_strip(s, "Source: claims.md roadmap table; audits of 18–19 Nov 2026 and 2 Dec 2026. "
                    "‘Not re-audited’ = earlier results stand as recorded but have not been re-run in this round.")
    notes(s, "Only M1 is closed after the re-audit; M2 is being re-audited experiment by experiment (P01 and P02 done). "
             "M3 and M4 have earlier results that have not been re-run in this round, so they are not shown as results here. "
             "M5 and M6 are frozen model drafts; their results were not verified in the 18 Nov audit. M8 waits for NCL telemetry and weighbridge data.")

    # result slides
    for e in reg["entries"]:
        status = "Verified in simulation" if e["status"] == "VERIFICATION" else e["status"]
        s = new(e["title"])
        chip(s, 0.4, 1.4, 4.2, "Status", status, STATE["closed"][0])
        chip(s, 4.8, 1.4, 3.0, "Closed", e["closed"], NAVY)
        chip(s, 8.0, 1.4, 4.9, "Evidence", "backup slides, " + e.get("short", e["id"]), NAVY)
        rrect(s, 0.4, 1.92, 12.5, 0.66, BLUE_P, NAVY, 1.0, 0.15)
        textbox(s, 0.55, 1.92, 12.2, 0.66, [{"t": "Question:  " + e["question"], "size": 16, "bold": True, "color": NAVY}],
                anchor=MSO_ANCHOR.MIDDLE)
        y = 2.68
        for k, tex in enumerate(e.get("equations", [])):
            rrect(s, 0.4, y, 12.5, 0.82, WHITE, NAVY, 1.0, 0.1)
            textbox(s, 0.55, y + 0.02, 12.2, 0.3, [{"t": e.get("eq_label", "Model"), "size": 12, "bold": True, "color": NAVY}])
            picture_fit(s, equation(tex, f"{e['id']}_{k}"), 0.7, y + 0.28, 11.9, 0.48)
            y += 0.92
        items = [(f"0{i + 1}", None, t) for i, t in enumerate(e["setup"])]
        items += [("?", "Why", e["why"]), ("!", "Limits", e["limits"])]
        card_row(s, items, 0.45, y + 0.05, 12.4, 6.42 - y - 0.05, gap=0.22,
                 colors=[PAL[0], PAL[0], PAL[0], PAL[4], PAL[3]], bsize=12, hsize=14, dd=0.44)
        source_strip(s, "Source: " + e["sources"])
        notes(s, "SAY\n" + plain(e["say"]) + "\n\nWHY THIS EXPERIMENT\n" + plain(e["why"]) +
              "\n\nLIMITS (say them before anyone asks)\n" + plain(e["limits"]) + "\n\n" + qa_note(e))

        s = new(e["title"] + ": results")
        chip(s, 0.4, 1.4, 4.2, "Status", status, STATE["closed"][0])
        chip(s, 4.8, 1.4, 3.0, "Closed", e["closed"], NAVY)
        k = len(e["results"])
        rh, rg = min(1.0, (4.45 - 0.15 * (k - 1)) / k), 0.15
        for i, (lab, body) in enumerate(e["results"]):
            tab_row(s, 0.4, 1.98 + i * (rh + rg), 5.5, rh, PAL[i % 4], lab, body, lsize=12, bsize=12, lw=1.55)
        picture_fit(s, DECK / e["figure"], 6.1, 1.95, 6.8, 4.5)
        source_strip(s, "Source: " + e["sources"] + ".  Figure drawn from the archived run files by deck/make_deck_figures.m.")
        notes(s, numbers_note(e) + "\n\n" + qa_note(e))

    # open items
    s = new("Open items and next steps", "What is still open, in the order it will be done")
    oi = reg["open_items"]
    card_row(s, [(f"0{i + 1}", None, t) for i, t in enumerate(oi)], 0.5, 1.8, 12.3, 3.2, hsize=15, bsize=14)
    source_strip(s, f"Deck generated from the repository (commit {commit[:7]}) on {built}; "
                    "each closed milestone or sub-part adds its slides in the same commit.")
    notes(s, "Each item is recorded in the repository (claims.md, M1/M1_CLOSURE.md, M2_README.md). "
             "The 19 Nov audit corrections are brought in experiment by experiment as each M2 protocol is re-run.")

    # backup divider
    s = prs.slides.add_slide(M); n += 1
    slide_no(s, n)
    card_row(s, [("A", "Evidence trail", "Every gate and prediction as frozen before the run, the measured value, the files and the commit"),
                 ("B", "Likely questions", "The questions a reviewer is likely to ask, with answers from the experiment's own records")],
             2.4, 2.75, 8.5, 2.6, gap=0.5, colors=[PAL[0], PAL[1]], hsize=18, bsize=14)
    textbox(s, 0.4, 1.0, 12.5, 1.2, [{"t": "BACKUP: EVIDENCE TRAIL AND LIKELY QUESTIONS", "size": 34, "bold": True,
                                      "color": ORANGE, "font": NARROW, "align": PP_ALIGN.CENTER}], anchor=MSO_ANCHOR.MIDDLE)
    notes(s, "Use these slides when asked how a number was obtained or why a choice was made.")

    for e in reg["entries"]:
        sh = e.get("short", e["id"])
        s = new(sh + " evidence trail: gates and predictions", "Written before the run, then measured")
        rows = [[g[0], g[1], g[2], (g[3], STATE["closed"][0] if g[3] == "PASS" else STATE["blocked"][0])]
                for g in e["gates"] + e["predictions"]]
        rh = min(0.42, 4.75 / (len(rows) + 1))
        table(s, 0.4, 1.7, 8.3, rows, [0.6, 3.85, 3.0, 0.85],
              head=["", "Written before the run", "Measured", "Result"], size=12, rowh=rh)
        rrect(s, 8.9, 1.7, 4.0, 4.7, WHITE, PAL[4], 1.5, 0.06)
        rrect(s, 9.0, 1.8, 3.8, 0.5, PAL[4], None, radius=0.25)
        textbox(s, 9.0, 1.8, 3.8, 0.5, [{"t": "Files and identity", "size": 15, "bold": True, "color": WHITE,
                                         "align": PP_ALIGN.CENTER}], anchor=MSO_ANCHOR.MIDDLE)
        textbox(s, 9.0, 2.4, 3.8, 3.95, [{"t": x, "size": 11, "bullet": True, "after": 4} for x in e["files"]])
        source_strip(s, "Gates G0–G2 run before any case. Each row is copied from the run log; the deck build re-checks the key "
                        "numbers against the archived summary file.")
        notes(s, numbers_note(e))

        s = new(sh + ": likely questions", "Answers from this experiment's own records")
        qa = e["qa"]
        ncol = 2
        nrow = (len(qa) + 1) // 2
        ch = (4.65 - 0.15 * (nrow - 1)) / nrow
        for i, (q, a) in enumerate(qa):
            col, row = i % ncol, i // ncol
            x, y = 0.4 + col * 6.35, 1.72 + row * (ch + 0.15)
            c = PAL[i % 4]
            rrect(s, x, y, 6.15, ch, WHITE, c, 1.5, 0.08)
            disc(s, x + 0.38, y + 0.38, 0.5, c, f"Q{i + 1}", size=13)
            textbox(s, x + 0.72, y + 0.08, 5.35, ch - 0.12, [{"t": q, "size": 14, "bold": True, "color": shade(c, 0.9), "after": 3},
                                                             {"t": a, "size": 12}])
        source_strip(s, "Answers use only this experiment's frozen spec, run log, closure note and claims.md row, "
                        "and the Stage-1 report (model geometry and parameters).")
        notes(s, qa_note(e))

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
