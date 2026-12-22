"""Make a 600 dpi PNG and a PDF next to every SVG of export_M2_presentation_figures.m.

    python3 convert_M2_presentation_figures.py <figure folder> <chrome program> [width_mm]

The overview is drawn width_mm wide (183 mm, a full two-column page). The other views use the
same scale, so text and lines have one size; a wider view is reduced to width_mm. Needs
Pillow and any Chrome, Edge or Chromium.
"""
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image

DPI = 600
Image.MAX_IMAGE_PIXELS = None


def size(svg):
    w, h = re.search(r'viewBox="0 0 ([\d.]+) ([\d.]+)"', svg).groups()
    return float(w), float(h)


def main(folder, chrome, width_mm=183.0):
    files = sorted(Path(folder).glob('M2_*.svg'))
    svgs = {f: f.read_text(encoding='utf-8') for f in files}
    widest = max(size(s)[0] for f, s in svgs.items() if f.stem.endswith('_overview'))
    mm = float(width_mm) / widest                       # millimetres per drawing unit
    with tempfile.TemporaryDirectory() as tmp:
        run = [chrome, '--headless', '--no-sandbox', '--disable-gpu', f'--user-data-dir={tmp}/profile',
               '--hide-scrollbars', '--no-pdf-header-footer']
        for f, svg in svgs.items():
            w, h = size(svg)
            k = min(mm, float(width_mm) / w)
            w, h = w * k, h * k
            body = re.sub(r'<svg width="[^"]*" height="[^"]*"', f'<svg width="{w}mm" height="{h}mm"',
                          svg[svg.index('<svg'):], count=1)
            page = Path(tmp) / 'page.html'
            page.write_text('<!doctype html><meta charset="utf-8"><style>'
                            f'@page{{size:{w + 0.1}mm {h + 0.3}mm;margin:0}}'
                            f'body{{margin:0}}svg{{display:block}}</style>{body}', encoding='utf-8')
            png = f.with_suffix('.png').resolve()
            subprocess.run(run + [f'--force-device-scale-factor={DPI / 96}', '--window-size=900,900',
                                  f'--screenshot={png}', page.as_uri()], check=True, capture_output=True)
            box = (0, 0, round(w / 25.4 * DPI), round(h / 25.4 * DPI))
            Image.open(png).convert('RGB').crop(box).save(png, dpi=(DPI, DPI))
            subprocess.run(run + [f'--print-to-pdf={f.with_suffix(".pdf").resolve()}', page.as_uri()],
                           check=True, capture_output=True)
            print(f'{f.stem}: {w:.0f} x {h:.0f} mm')


if __name__ == '__main__':
    main(*sys.argv[1:4])
