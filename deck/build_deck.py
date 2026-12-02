"""Build deck/research_progress.pptx from deck/register.json.

Rules
- Only closed results (register entries) appear; nothing is typed here.
- Before building, every entry's `checks` are verified against the archived
  summary .mat files. Any mismatch stops the build (exit code 1).
- Figures come from deck/figures/, drawn by make_deck_figures.m from archives.

Usage:  python deck/build_deck.py          (from the repository root or anywhere)
"""
import json
import re
import subprocess
import sys
from datetime import date
from pathlib import Path

import scipy.io as sio
from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.util import Emu, Inches, Pt

DECK = Path(__file__).resolve().parent
ROOT = DECK.parent
OUT = DECK / "research_progress.pptx"

INK = RGBColor(0x1F, 0x29, 0x37)
MUTED = RGBColor(0x5B, 0x65, 0x73)
ACCENT = RGBColor(0x0B, 0x5F, 0xA5)
RULE = RGBColor(0xD8, 0xDE, 0xE6)
PALE = RGBColor(0xF3, 0xF6, 0xF9)
STATE = {  # roadmap / status colours
    "closed": (RGBColor(0x1E, 0x7B, 0x34), "CLOSED"),
    "in_audit": (RGBColor(0xB2, 0x6A, 0x00), "IN AUDIT"),
    "not_reaudited": (RGBColor(0x6B, 0x72, 0x80), "NOT RE-AUDITED"),
    "draft": (RGBColor(0x6B, 0x72, 0x80), "DRAFT"),
    "planned": (RGBColor(0x9C, 0xA3, 0xAF), "PLANNED"),
    "blocked": (RGBColor(0xB4, 0x23, 0x18), "BLOCKED"),
}
VERIF = RGBColor(0x1E, 0x7B, 0x34)
FONT = "Calibri"
W, H = Inches(13.333), Inches(7.5)


# ---------------------------------------------------------------- checks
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


# ---------------------------------------------------------------- helpers
def text(slide, x, y, w, h, s, size=16, bold=False, color=INK, align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP):
    tb = slide.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = tf.margin_right = Inches(0.05)
    lines = s if isinstance(s, list) else [s]
    for i, line in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        r = p.add_run()
        r.text = line
        r.font.size, r.font.bold, r.font.color.rgb, r.font.name = Pt(size), bold, color, FONT
    return tb


def bullets(slide, x, y, w, h, items, size=15, gap=6):
    tb = slide.shapes.add_textbox(x, y, w, h)
    tf = tb.text_frame
    tf.word_wrap = True
    for i, it in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.space_after = Pt(gap)
        r = p.add_run()
        r.text = "•  " + it
        r.font.size, r.font.color.rgb, r.font.name = Pt(size), INK, FONT
    return tb


def rect(slide, x, y, w, h, fill, line=None):
    s = slide.shapes.add_shape(MSO_SHAPE.RECTANGLE, x, y, w, h)
    s.fill.solid()
    s.fill.fore_color.rgb = fill
    if line is None:
        s.line.fill.background()
    else:
        s.line.color.rgb = line
    s.shadow.inherit = False
    return s


def badge(slide, x, y, label, color, w=Inches(1.7)):
    s = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, x, y, w, Inches(0.36))
    s.fill.solid()
    s.fill.fore_color.rgb = color
    s.line.fill.background()
    s.shadow.inherit = False
    tf = s.text_frame
    tf.margin_top = tf.margin_bottom = 0
    p = tf.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = label
    r.font.size, r.font.bold, r.font.color.rgb, r.font.name = Pt(11), True, RGBColor(255, 255, 255), FONT


def header(slide, title, num):
    rect(slide, 0, 0, W, Inches(0.12), ACCENT)
    text(slide, Inches(0.5), Inches(0.3), Inches(10.6), Inches(0.7), title, size=26, bold=True)
    rect(slide, Inches(0.5), Inches(1.0), Inches(12.33), Emu(9525), RULE)
    text(slide, Inches(12.2), Inches(7.05), Inches(0.9), Inches(0.3), str(num), size=10, color=MUTED, align=PP_ALIGN.RIGHT)


def footer(slide, s):
    text(slide, Inches(0.5), Inches(7.0), Inches(11.5), Inches(0.4), s, size=10, color=MUTED)


def table(slide, x, y, w, rows, colw, size=13, head=None, rowh=Inches(0.42)):
    nr = len(rows) + (1 if head else 0)
    t = slide.shapes.add_table(nr, len(colw), x, y, w, rowh * nr).table
    for j, cw in enumerate(colw):
        t.columns[j].width = cw
    allrows = ([head] if head else []) + rows
    for i, row in enumerate(allrows):
        for j, val in enumerate(row):
            cell = t.cell(i, j)
            cell.margin_left = cell.margin_right = Inches(0.08)
            cell.margin_top = cell.margin_bottom = Inches(0.04)
            cell.fill.solid()
            is_head = head and i == 0
            cell.fill.fore_color.rgb = ACCENT if is_head else (PALE if i % 2 else RGBColor(255, 255, 255))
            tf = cell.text_frame
            tf.word_wrap = True
            p = tf.paragraphs[0]
            r = p.add_run()
            r.text = str(val)
            r.font.size, r.font.name = Pt(size), FONT
            r.font.bold = bool(is_head) or j == 0
            r.font.color.rgb = RGBColor(255, 255, 255) if is_head else INK
    return t


# ---------------------------------------------------------------- slides
def build(reg, commit):
    prs = Presentation()
    prs.slide_width, prs.slide_height = W, H
    blank = prs.slide_layouts[6]
    d = reg["deck"]
    today = date.today().isoformat()
    n = 0

    # 1 title
    s = prs.slides.add_slide(blank); n += 1
    rect(s, 0, 0, Inches(0.35), H, ACCENT)
    text(s, Inches(1.0), Inches(2.0), Inches(11.3), Inches(1.6), d["title"], size=38, bold=True)
    text(s, Inches(1.0), Inches(3.75), Inches(11.3), Inches(0.6), d["subtitle"], size=20, color=ACCENT)
    text(s, Inches(1.0), Inches(4.9), Inches(11.3), Inches(1.0), [d["author"], d["affiliation"]], size=16, color=MUTED)
    text(s, Inches(1.0), Inches(6.6), Inches(11.3), Inches(0.4),
         f"Built {today} from repository commit {commit[:7]}; every result traced to an archived run", size=11, color=MUTED)

    # 2 problem and objectives
    s = prs.slides.add_slide(blank); n += 1
    header(s, "Problem and objectives", n)
    syn = d["synopsis"]
    if syn.get("pending"):
        rect(s, Inches(0.5), Inches(1.4), Inches(12.33), Inches(5.2), PALE, RULE)
        text(s, Inches(0.8), Inches(3.4), Inches(11.7), Inches(1.0),
             ["[Synopsis text pending]", "Problem statement and objectives will be taken verbatim from the approved synopsis."],
             size=20, color=MUTED, align=PP_ALIGN.CENTER)
    else:
        text(s, Inches(0.5), Inches(1.25), Inches(6), Inches(0.4), "Problem", size=18, bold=True, color=ACCENT)
        bullets(s, Inches(0.5), Inches(1.7), Inches(5.9), Inches(5), syn["problem"])
        text(s, Inches(6.9), Inches(1.25), Inches(6), Inches(0.4), "Objectives", size=18, bold=True, color=ACCENT)
        bullets(s, Inches(6.9), Inches(1.7), Inches(5.9), Inches(5), syn["objectives"])

    # 3 method
    s = prs.slides.add_slide(blank); n += 1
    header(s, "How results are produced and checked", n)
    steps = ["Frozen spec", "Clean-commit run", "Gates + predictions", "Archive + claims"]
    for i, st in enumerate(steps):
        x = Inches(0.5 + i * 3.15)
        b = rect(s, x, Inches(1.4), Inches(2.85), Inches(0.9), ACCENT)
        text(s, x, Inches(1.4), Inches(2.85), Inches(0.9), st, size=17, bold=True,
             color=RGBColor(255, 255, 255), align=PP_ALIGN.CENTER, anchor=MSO_ANCHOR.MIDDLE)
    bullets(s, Inches(0.5), Inches(2.8), Inches(12.3), Inches(4), reg["method"], size=17, gap=12)

    # 4 roadmap
    s = prs.slides.add_slide(blank); n += 1
    header(s, "Milestones M1–M9: where each one stands", n)
    t = s.shapes.add_table(len(reg["roadmap"]) + 1, 4, Inches(0.5), Inches(1.3), Inches(12.33), Inches(5.4)).table
    cw = [Inches(0.8), Inches(4.6), Inches(1.9), Inches(5.03)]
    for j, c in enumerate(cw):
        t.columns[j].width = c
    for j, hd in enumerate(["", "Milestone", "Status", "Audit note"]):
        cell = t.cell(0, j); cell.fill.solid(); cell.fill.fore_color.rgb = ACCENT
        r = cell.text_frame.paragraphs[0].add_run(); r.text = hd
        r.font.size, r.font.bold, r.font.color.rgb, r.font.name = Pt(13), True, RGBColor(255, 255, 255), FONT
    for i, m in enumerate(reg["roadmap"], start=1):
        col, lab = STATE[m["state"]]
        vals = [m["id"], m["name"], lab, m["audit"]]
        for j, v in enumerate(vals):
            cell = t.cell(i, j); cell.fill.solid()
            cell.fill.fore_color.rgb = PALE if i % 2 else RGBColor(255, 255, 255)
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            r = cell.text_frame.paragraphs[0].add_run(); r.text = v
            r.font.size, r.font.name = Pt(13), FONT
            r.font.bold = j in (0, 2)
            r.font.color.rgb = col if j == 2 else INK
    footer(s, "Status from claims.md roadmap table and the 2026-11-18/19 and 2026-12-02 audits")

    # one slide per closed entry
    for e in reg["entries"]:
        s = prs.slides.add_slide(blank); n += 1
        header(s, e["title"], n)
        badge(s, Inches(11.13), Inches(0.42), e["status"], VERIF)
        text(s, Inches(0.5), Inches(1.12), Inches(12.3), Inches(0.6), "Q: " + e["question"], size=15, bold=True, color=ACCENT)
        bullets(s, Inches(0.5), Inches(1.75), Inches(5.6), Inches(1.9), e["setup"], size=12, gap=3)
        table(s, Inches(0.5), Inches(3.3), Inches(5.6), [list(r) for r in e["results"]],
              [Inches(1.9), Inches(3.7)], size=11, rowh=Inches(0.5))
        pic = DECK / e["figure"]
        if pic.exists():
            im = s.shapes.add_picture(str(pic), Inches(6.35), Inches(1.75), width=Inches(6.5))
            if im.height > Inches(4.6):  # keep inside the slide
                ratio = Inches(4.6) / im.height
                im.height, im.width = Inches(4.6), int(im.width * ratio)
        text(s, Inches(6.35), Inches(6.3), Inches(6.5), Inches(0.6), "Limits: " + e["limits"], size=11, color=MUTED)
        footer(s, f"Closed {e['closed']}  |  Source: {e['sources']}")

    # open items
    s = prs.slides.add_slide(blank); n += 1
    header(s, "Open items and next steps", n)
    bullets(s, Inches(0.5), Inches(1.4), Inches(12.3), Inches(5.4), reg["open_items"], size=18, gap=14)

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
