"""Picture book of the WK-20 CAD model (v03): only images and drawings, one per landscape page with a one-line label.
Uses the pictures from render_ga_views.ps1 (report/img), the motion key-frame sheet and the GA drawing PDF.
Run:  python report/make_cad_images_pdf.py   (needs pdflatex, MiKTeX).  Output: report/WK20_CAD_pictures_v03.pdf
Written by Claude (AI) on 2026-11-26 for project MT-189."""
import os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
CAD = os.path.dirname(HERE)
OUT = os.path.join(CAD, 'models', 'v03_full_detail_parts')
STEM = 'WK20_CAD_pictures_v03'

def p(path):
    return os.path.relpath(path, HERE).replace('\\', '/')

IMG = lambda n: os.path.join(HERE, 'img', n)
PAGES = [  # (file, label)
    (IMG('ga_iso.png'), 'Complete machine, isometric view'),
    (IMG('ga_trimetric.png'), 'Complete machine, trimetric view'),
    (IMG('ga_side_right.png'), 'Right-hand side (cab and name plate side)'),
    (IMG('ga_side_left.png'), 'Left-hand side'),
    (IMG('ga_top.png'), 'Plan view'),
    (IMG('zoom_upper.png'), 'Upper works: house, cab, gantry, boom'),
    (IMG('zoom_crawler.png'), 'Crawlers: track shoes, tumbler, idler and rollers'),
    (IMG('zoom_dipper.png'), 'Dipper: teeth, lip shrouds, bail, equalizer and hoist ropes'),
    (IMG('zoom_nameplate.png'), 'Name plate on the house'),
    (os.path.join(OUT, '2_motion_study', 'WK20_motion_study_v03_keyframes.png'), 'Motion study: key frames of the working cycle (dig, hoist, swing, dump, propel)'),
    (os.path.join(OUT, '1_full_machine', 'WK20_full_machine_v03_drawing.PDF'), 'General-arrangement drawing'),
]

def main():
    missing = [f for f, _ in PAGES if not os.path.exists(f)]
    if missing:
        sys.exit('missing pictures (build the GA and run render_ga_views.ps1 first): ' + ', '.join(missing))
    T = [r'''\documentclass[11pt]{article}
\usepackage[T1]{fontenc}\usepackage{lmodern}\usepackage[scaled=0.95]{helvet}\renewcommand{\familydefault}{\sfdefault}
\usepackage[a4paper,landscape,margin=12mm,bottom=14mm]{geometry}\usepackage{graphicx}\usepackage{xcolor}
\pagestyle{empty}\setlength{\parindent}{0pt}
\begin{document}
''']
    for i, (f, label) in enumerate(PAGES):
        if i == 0:
            T.append(r'{\Large\bfseries TZ WK-20 Electric Rope Shovel -- 3D CAD model (v03)}\hfill{\large Sonu}\par\vspace{2mm}' + '\n')
        else:
            T.append(r'\newpage' + '\n')
        h = r'0.86\textheight' if i == 0 else r'0.91\textheight'
        T.append(r'\vspace*{\fill}\centering\includegraphics[width=\linewidth,height=' + h + r',keepaspectratio]{' + p(f) + '}\\par\\vspace{3mm}\n')
        T.append(r'{\large ' + label + r'}\vspace*{\fill}' + '\n')
    T.append(r'\end{document}' + '\n')
    with open(os.path.join(HERE, STEM + '.tex'), 'w', encoding='utf-8') as fh:
        fh.write(''.join(T))
    r = subprocess.run(['pdflatex', '-interaction=nonstopmode', '-halt-on-error', STEM + '.tex'], cwd=HERE, capture_output=True, text=True)
    if r.returncode:
        print(r.stdout[-3000:]); sys.exit('pdflatex failed')
    print('wrote', os.path.join(HERE, STEM + '.pdf'))

if __name__ == '__main__':
    main()
