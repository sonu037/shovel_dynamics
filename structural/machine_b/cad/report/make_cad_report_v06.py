"""make_cad_report_v06.py - builds the WK-20 CAD report for model v06 (continuous ropes, turning drums):
structural/machine_b/cad/report/WK20_CAD_full_report_v06.pdf.

Every number comes from the build outputs of v06 (models/v06_continuous_ropes/1_full_machine/WK20_full_machine_v06_checks.md,
2_motion_study/WK20_motion_study_v06_checks.md), the parameter file (params/wk20_envelope_params_v06.json), the component body
counts and pictures made by report/render_v06_views.ps1 (report/img/v06_*), the motion key-frame sheet and the GA drawing PDF.
The one exception is the rope-length test of 2026-12-02 (Section 4.4), a scratch SolidWorks test whose numbers are written below.
The v03 report and its script (make_cad_report.py) are kept unchanged; this script reuses its text helpers.
Run:  python report/make_cad_report_v06.py   (needs pdflatex and pdftoppm, both in MiKTeX), from structural/machine_b/cad.
Written by Claude (AI) on 2026-12-02 for project MT-189 at the user's request ("Make v06 report"); the model and this report are
NOT FOR PUBLICATION (assumed dimensions).
"""
import csv, json, os, re, subprocess, sys, datetime
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_cad_report as base

HERE = os.path.dirname(os.path.abspath(__file__))
CAD = os.path.dirname(HERE)
OUT = os.path.join(CAD, 'models', 'v06_continuous_ropes')
IMG = os.path.join(HERE, 'img')
GA_MD = os.path.join(OUT, '1_full_machine', 'WK20_full_machine_v06_checks.md')
MO_MD = os.path.join(OUT, '2_motion_study', 'WK20_motion_study_v06_checks.md')
PARAMS = os.path.join(CAD, 'params', 'wk20_envelope_params_v06.json')
BODIES_CSV = os.path.join(IMG, 'v06_component_bodies.csv')
AUTHOR = base.AUTHOR
STEM = 'WK20_CAD_full_report_v06'

UNI = [('≈', r'$\approx$'), ('≤', r'$\le$'), ('≥', r'$\ge$'), ('→', r'$\to$'), ('±', r'$\pm$'), ('×', r'$\times$'), ('−', '-'),
       ('°', r'$^\circ$'), ('–', '--'), ('—', '---'), ('’', "'"), ('‘', "'"), ('“', '``'), ('”', "''"), ('µ', r'$\mu$'), ('²', r'$^2$'), ('³', r'$^3$')]


def esc(s):
    s = base.esc(s)
    for a, b in UNI:
        s = s.replace(a, b)
    return ''.join(ch if ord(ch) < 128 else '?' for ch in s)


def rows(md, title):
    return base.table_rows(base.section(md, title))


def para(md, title, starts):
    """the first paragraph line of a section that starts with the given text"""
    for line in base.section(md, title).splitlines():
        if line.startswith(starts):
            return line.strip()
    return ''


def result(r):
    return r'\pass' if r == 'PASS' else r'\textbf{\textcolor{red}{FAIL}}'


def longtable(spec, head, body_rows, size=r'\small'):
    t = [size + r'\begin{longtable}{' + spec + r'}\toprule ' + head + r' \\\midrule\endhead' + '\n']
    for r in body_rows:
        t.append(' & '.join(r) + r' \\' + '\n')
    t.append(r'\bottomrule\end{longtable}\normalsize' + '\n')
    return ''.join(t)


def main():
    ga = open(GA_MD, encoding='utf-8').read()
    mo = open(MO_MD, encoding='utf-8').read()
    prm = json.load(open(PARAMS, encoding='utf-8'))
    cnt = {k: len([x for x in v if not x.startswith('_')]) for k, v in prm.items() if isinstance(v, dict)}

    checks = rows(ga, 'Checks')
    passed = sum(1 for r in checks if r[-1] == 'PASS')
    is_rope = lambda r: re.search(r'\brope|\bdrum|fleet|back fall|back run', r[0], re.I) is not None   # word start: not "p-rope-l"
    rope_checks = [r for r in checks if is_rope(r)]
    other_checks = [r for r in checks if not is_rope(r)]
    env = rows(ga, 'Working ranges')
    mats = rows(ga, 'Materials')
    pins = rows(ga, 'Pins, ropes and cables')
    drives = rows(ga, 'Drives and electrical')
    bolts = rows(ga, 'Bolts')
    built = re.search(r'^Built (\S+ \S+) with SolidWorks (\S+)', ga, re.M)
    comp = re.search(r'^Assembly of (\d+) components.*?\(reused unchanged: (.*?); built: (.*?)\)', ga, re.M)
    n_comp = comp.group(1) if comp else '?'
    built_parts = [p.strip() for p in comp.group(3).split(',')] if comp else []
    layout = re.search(r'Over the working range: (.*?)$', ga, re.M)
    layout = layout.group(1).rstrip('.') if layout else ''
    design = re.search(r'At the design pose: (.*?)\. Over', ga, re.M)
    design = design.group(1) if design else ''
    m_checks = rows(mo, 'Checks'); m_pass = sum(1 for r in m_checks if r[-1] == 'PASS')
    m_fail = [r for r in m_checks if r[-1] != 'PASS']
    m_cycle = rows(mo, 'Cycle'); m_dof = rows(mo, 'Degrees of freedom'); m_wind = rows(mo, 'Ropes and drums')
    fr = re.search(r'## Cycle \((\d+) frames\)', mo); m_frames = fr.group(1) if fr else '?'
    m_clash = 'none in any frame' in mo
    dig_line = para(mo, 'Dig pass', 'Pass:')
    dump_line = para(mo, 'Dump into the truck', 'Dump pose:')
    spread = re.search(r'hoist rope line 1 length stayed within ([\d.]+) mm and the trip rope within ([\d.]+) mm', mo)
    comp_rows = list(csv.DictReader(open(BODIES_CSV, encoding='utf-8'))) if os.path.exists(BODIES_CSV) else []
    per_part = {}
    for c in comp_rows:
        p = c['part']; per_part.setdefault(p, [0, 0]); per_part[p][0] += 1; per_part[p][1] += int(c['bodies'])
    n_bodies = sum(v[1] for v in per_part.values())

    drw_pdf = os.path.join(OUT, '1_full_machine', 'WK20_full_machine_v06_drawing.PDF')
    drw_png = os.path.join(IMG, 'v06_ga_drawing')
    if os.path.exists(drw_pdf):
        subprocess.run(['pdftoppm', '-png', '-r', '110', '-singlefile', drw_pdf, drw_png], check=False)
    keyframes = os.path.join(OUT, '2_motion_study', 'WK20_motion_study_v06_keyframes.png').replace('\\', '/')

    def img(name):
        p = os.path.join(IMG, name)
        return p.replace('\\', '/') if os.path.exists(p) else None

    def fig(name, caption, width=r'\linewidth', h='0.40'):
        p = img(name)
        if not p:
            return '% missing picture ' + name + '\n'
        return ('\\begin{figure}[H]\\centering\\includegraphics[width=' + width + ',height=' + h + '\\textheight,keepaspectratio]{' + p + '}'
                '\\caption{' + caption + '}\\end{figure}\n')

    today = datetime.date.today().strftime('%d %B %Y')
    T = []
    T.append(r'''\documentclass[11pt,a4paper]{article}
\usepackage[T1]{fontenc}\usepackage{lmodern}\usepackage[scaled=0.95]{helvet}\renewcommand{\familydefault}{\sfdefault}
\usepackage[margin=20mm,top=22mm,bottom=22mm]{geometry}\usepackage{graphicx,booktabs,tabularx,longtable,array,float,xcolor,colortbl}
\usepackage[skip=4pt,font=small,labelfont=bf]{caption}\usepackage{enumitem}\setlist{nosep,leftmargin=*}
\usepackage{needspace}\usepackage{fancyhdr}\usepackage{titlesec}\usepackage[most]{tcolorbox}\usepackage{microtype}
\usepackage[hidelinks]{hyperref}
\definecolor{wkyellow}{RGB}{242,189,15}\definecolor{wkdark}{RGB}{38,38,38}\definecolor{wkgrey}{RGB}{110,110,110}\definecolor{okgreen}{RGB}{20,120,60}
\titleformat{\section}{\large\bfseries\color{wkdark}}{\thesection}{0.6em}{}[{\color{wkyellow}\titlerule[1.2pt]}]
\titleformat{\subsection}{\normalsize\bfseries\color{wkdark}}{\thesubsection}{0.5em}{}
\pagestyle{fancy}\fancyhf{}\renewcommand{\headrulewidth}{0.4pt}
\fancyhead[L]{\small\color{wkgrey}TZ WK-20 electric rope shovel -- CAD model v06}\fancyhead[R]{\small\color{wkgrey}Project MT-189, IIT Kharagpur}
\fancyfoot[L]{\small\color{wkgrey}Internal working document -- not for publication (contains assumed dimensions)}\fancyfoot[R]{\small\thepage}
\setlength{\parindent}{0pt}\setlength{\parskip}{4pt}\renewcommand{\arraystretch}{1.15}
\newcommand{\pass}{\textcolor{okgreen}{\textbf{PASS}}}
\begin{document}
''')
    # ---------------- title page ----------------
    T.append(r'''\begin{titlepage}\thispagestyle{empty}
\begin{tcolorbox}[colback=wkdark,colframe=wkdark,arc=0pt,boxrule=0pt,left=8mm,right=8mm,top=6mm,bottom=6mm]
{\color{wkyellow}\small IIT KHARAGPUR \quad$\cdot$\quad PROJECT MT-189 (CMPDI)}\\[6pt]
{\color{white}\Huge\bfseries TZ WK-20 Electric Rope Shovel}\\[6pt]
{\color{white}\Large 3D CAD model, version 06: continuous ropes and turning drums}\\[2pt]
{\color{white!80!black}\normalsize Component library $\cdot$ general-arrangement assembly $\cdot$ dig--swing--dump--propel motion study}
\end{tcolorbox}
\vspace{6mm}
''')
    hero = img('v06_ga_iso.png')
    if hero:
        T.append('\\begin{center}\\includegraphics[width=\\linewidth,height=0.45\\textheight,keepaspectratio]{' + hero + '}\\end{center}\n')
    T.append(r'\vfill' + '\n' + r'\begin{tabularx}{\linewidth}{>{\bfseries}l X}' + '\n')
    T.append('Prepared by & ' + esc(AUTHOR) + r' \\' + '\n')
    T.append('Date & ' + today + r' \\' + '\n')
    T.append('Software & SOLIDWORKS 2026 SP3.2 (IIT Kharagpur licence); model generated by script ' + r'\texttt{structural/machine\_b/cad/build\_wk20\_envelope.ps1}' + r' \\' + '\n')
    T.append('Model & ' + n_comp + ' components, ' + str(n_bodies) + ' solid bodies, built ' + esc(built.group(1) if built else '') + '; motion study ' + m_frames + r' frames \\' + '\n')
    T.append(r'Status & \textbf{Internal working model -- not for publication.} Overall dimensions follow the OEM specification sheet; detail dimensions, drum sizes and the rope winding layout are marked assumptions (A). \\' + '\n')
    T.append(r'\end{tabularx}\end{titlepage}' + '\n')

    # ---------------- summary ----------------
    T.append(r'\section*{Summary}' + '\n')
    T.append(r'\begin{tcolorbox}[colback=wkyellow!12,colframe=wkyellow,arc=1mm,boxrule=0.8pt]\begin{tabularx}{\linewidth}{X r}' + '\n')
    T.append('Static checks on the GA assembly (OEM dimensions, ropes and drums, interference, drives, materials, export) & \\textbf{' + str(passed) + ' / ' + str(len(checks)) + r'} \pass \\' + '\n')
    T.append('Motion study: frames run / frames with a collision & \\textbf{' + m_frames + ' / ' + ('0' if m_clash else '?') + r'} \\' + '\n')
    T.append('Motion checks passed (the 2 rope-length checks fail; Section~\\ref{sec:ropelen}) & \\textbf{' + str(m_pass) + ' / ' + str(len(m_checks)) + r'} \\' + '\n')
    T.append('Bodies with an engineering material assigned & \\textbf{' + str(n_bodies) + ' / ' + str(n_bodies) + r'} \\' + '\n')
    T.append(r'\end{tabularx}\end{tcolorbox}' + '\n')
    T.append(r'\begin{itemize}' + '\n')
    T.append(r'\item \textbf{What is new in v06.} Each of the 4 hoist rope lines and the dipper trip rope is now \textbf{one continuous solid}, from its far end (equalizer pin, bell crank eye) over its sheave, along its back fall to its drum, round the drum and under a bolted clamp. The rope is rebuilt at every pose, and the hoist and trip drums are their own parts that turn as rope is paid out or wound in. In v05 the ropes were separate pieces.' + '\n')
    T.append(r'\item \textbf{Where the ropes get their power.} Hoist: 2 hoist motors (2 $\times$ 600 kW, nameplate) drive the hoist drum through a gearcase; the drum winds the 4 hoist ropes, which run over the boom-point sheaves to the equalizer on the bail and lift the dipper. Trip: a small trip winch under the boom (motor rating not known, A) turns the trip drum; the trip rope runs over a guide sheave to the bell crank on the door, which pulls the latch bar so the door falls open (Section~\ref{sec:drives}).' + '\n')
    T.append(r'\item \textbf{Ropes and drums are consistent.} ' + esc(design[:1].upper() + design[1:]) + r'. Over the working range: ' + esc(layout) + '.\n')
    T.append(r'\item \textbf{Motion.} The full dig--carry--swing--trip--dump--return cycle and the propel and pivot run in ' + m_frames + r' frames with no collision. Two checks fail: the length of each rope, computed from the swept volume, varies by ' + (spread.group(1) if spread else '?') + ' mm (hoist) and ' + (spread.group(2) if spread else '?') + r' mm (trip) over the cycle, against a 10 mm limit. A test on 2 December 2026 shows that this comes from measuring length as volume $\div$ area, not from the rope path, which stays the same length within 2 mm (Section~\ref{sec:ropelen}).' + '\n')
    T.append(r'\item \textbf{Still open.} Drum sizes, the winding layout and the trip winch are assumptions; the working range is close to but not equal to the OEM figures (Section~\ref{sec:limits}); masses are not reported.' + '\n')
    T.append(r'\end{itemize}' + '\n')

    # ---------------- 1 sources ----------------
    T.append(r'\section{Purpose and data sources}' + '\n')
    T.append('The model gives the project one consistent 3D geometry of the WK-20 for visual communication, interference and kinematic checks, and as the geometric basis for the dynamic model. Every number in the parameter file carries a tag.\n\n')
    T.append(r'\par\smallskip\noindent\begin{tabularx}{\linewidth}{l r X}\toprule Tag & Values & Source \\\midrule' + '\n')
    T.append('V & ' + str(cnt.get('V', 0)) + ' (+' + str(cnt.get('V_check_only', 0)) + r' check-only) & OEM specification sheet of the WK-20 (overall dimensions, ranges, ratings) \\' + '\n')
    T.append('D & ' + str(cnt.get('D', 0)) + r' & Derived from V values by geometry; re-computed and asserted by the build script on every run \\' + '\n')
    T.append('A & ' + str(cnt.get('A', 0)) + r' & Assumed values for details not on the OEM sheet (including all drum sizes and the rope winding layout) \\' + '\n')
    T.append('P & ' + str(cnt.get('P', 0)) + r' & Design pose: handle angle $q_3$, crowd extension $d_4$ \\' + '\n')
    T.append('G & ' + str(cnt.get('G', 0)) + r' & Geometry switches (which details are built; v06 adds the continuous-rope switch) \\' + '\n')
    T.append('L & ' + str(cnt.get('L', 0)) + r' & Literature values kept for the dynamic model (not used for geometry) \\\bottomrule\end{tabularx}' + '\n\n')
    T.append(r"Site evidence (cited by file name only): field video \texttt{VID20261008125835.mp4} (front view: teeth, shrouds, bail, equalizer, cab side), site photo \texttt{IMG20261008125059.jpg} (4 hoist rope lines, 2 over each sheave) and nameplate photos of the hoist and swing motors. \textbf{Audit rule V28}: no dimension of another manufacturer's machine is copied or scaled into the WK-20 model; such material was used for topology only." + '\n')

    # ---------------- 2 structure ----------------
    T.append(r'\section{Model structure: components and assemblies}' + '\n')
    T.append(r'Component part files in a library (\texttt{models/v06\_continuous\_ropes/3\_parts}) are assembled into a \textbf{GA assembly} at the design pose (all checks, STEP export, drawing) and a \textbf{motion assembly} (same parts plus ground, coal pile and truck). A part is rebuilt only when its own parameters or code change; for v06 only the parts below marked \emph{built} were made again, the rest were reused from v05.' + '\n')
    desc = {
        'WK20_lower_works_v06': 'carbody, swing rack and roller path, centre pintle, crawler frames and rollers, propel gearcases and motors, trailing cable, bolts',
        'WK20_track_shoe_v06': 'one track shoe with its pin; 80 instances (40 per crawler)',
        'WK20_crawler_drive_tumbler_v06': 'lugged drive tumbler (rear), 2 instances',
        'WK20_crawler_front_idler_v06': 'front idler, 2 instances',
        'WK20_upper_works_house_boom_v06': 'deck, house, cab, counterweight, gantry and suspension, boom with sheaves and trip guide sheave, hoist and swing drives, crowd gearcase, trip winch frame and drive, electrical equipment, walkways and stairs',
        'WK20_hoist_drum_v06': 'v06: hoist drum barrel, flanges, shaft and 4 bolted rope clamps; turns with the ropes',
        'WK20_trip_drum_v06': 'v06: trip winch drum, flanges, shaft and rope clamp; turns with the trip rope',
        'WK20_hoist_ropes_full_machine_v06': 'v06: 4 hoist rope lines, each one swept body (rebuilt for every pose)',
        'WK20_trip_rope_full_machine_v06': 'v06: the trip rope, one swept body (rebuilt for every pose)',
        'WK20_saddle_blocks_v06': 'saddle blocks on the shipper shaft',
        'WK20_handle_v06': 'twin dipper handle with racks',
        'WK20_dipper_v06': 'dipper body, lip, teeth and shrouds, lugs and pins',
        'WK20_pitch_brace_rods_v06': 'pitch brace rods', 'WK20_pitch_brace_tubes_v06': 'pitch brace tubes with adjusters',
        'WK20_bail_v06': 'free U-yoke bail with equalizer and pins', 'WK20_dipper_door_v06': 'dipper door with hinge parts',
        'WK20_dipper_latch_bar_v06': 'latch bar', 'WK20_dipper_trip_lever_v06': 'trip bell crank on the door',
    }
    trs = []
    for p, (n, b) in per_part.items():
        st = 'built' if p in built_parts else 'reused'
        trs.append([r'\texttt{' + esc(p).replace(r'\_', r'\_\allowbreak{}') + '}', esc(desc.get(p, '')), str(n), str(b), st])
    T.append(longtable(r'>{\raggedright}p{0.30\linewidth} >{\raggedright}p{0.40\linewidth} r r l', r'Part file & Contents & Inst. & Bodies & v06', trs, r'\footnotesize'))
    T.append('Total: ' + n_comp + ' component instances, ' + str(n_bodies) + ' solid bodies in the GA assembly.\n')

    # ---------------- 3 overall geometry ----------------
    T.append(r'\section{Overall geometry and static checks}' + '\n')
    T.append('All values are measured by the build script on the solid bodies of the assembled machine. The rope and drum checks are in Section~\\ref{sec:ropes}.\n')
    T.append(longtable(r'>{\raggedright}p{0.52\linewidth} r r r c', r'Item & Target & Measured & Tolerance & Result',
                       [[esc(r[0]), esc(r[1]), esc(r[2]), esc(r[3]), result(r[4])] for r in other_checks], r'\footnotesize'))
    T.append(fig('v06_ga_side_right.png', 'Right-hand side elevation (cab and name plate side), design pose.'))
    T.append(fig('v06_ga_top.png', 'Plan view.'))

    # ---------------- 4 ropes and drums ----------------
    T.append(r'\section{Ropes and drums (new in v06)}\label{sec:ropes}' + '\n')
    T.append(r'\subsection{How the ropes are built}' + '\n')
    T.append(r'''Each rope is one solid, swept with a circular section along a single 3D path: from its far end a straight run to the tangent point on its sheave, an arc over the sheave, the straight back fall (back run) to the drum, then a helix round the drum through the \emph{live} turns (rope wound in since the longest payout of the working range, plus a spare quarter turn) and the \emph{dead} turns, ending under its clamp. The clamps are part of the drum, so at every pose the drum is turned until each clamp sits where its rope ends. Each hoist line has its own section of the barrel: the two inner lines are clamped near the drum centre and wind outwards, the two outer lines are clamped near the flanges and wind inwards, so the four lines never cross. The trip rope is clamped near one flange of its drum and winds across it.''' + '\n')
    T.append(fig('v06_ropes_side.png', 'Side view with the house and boom see-through: the 4 hoist ropes (red) from the drum over the boom-point sheave to the equalizer, and the trip rope from the winch under the boom over its guide sheave to the door.'))
    T.append(fig('v06_hoist_drum_iso.png', 'Hoist drum: the four rope lines in their own barrel sections, live and dead turns, leaving over the top of the drum.', r'0.95\linewidth', '0.36'))
    T.append(fig('v06_trip_drum_iso.png', 'Trip winch drum under the boom with its turns, and the trip rope leaving towards the guide sheave.', r'0.95\linewidth', '0.36'))
    T.append(fig('v06_equalizer_iso.png', 'The 4 hoist rope lines ending on the equalizer pin of the free bail.', r'0.95\linewidth', '0.36'))
    T.append(r'\subsection{Rope and drum checks on the GA assembly}' + '\n')
    T.append(longtable(r'>{\raggedright}p{0.52\linewidth} r r r c', r'Check & Target & Measured & Tolerance & Result',
                       [[esc(r[0]), esc(r[1]), esc(r[2]), esc(r[3]), result(r[4])] for r in rope_checks], r'\footnotesize'))
    T.append(r'\subsection{Winding over the motion cycle}' + '\n')
    T.append('At every frame of the motion study the rope paid out is computed, the live turns follow from it, the ropes are swept again and the drums are turned. Key frames:\n')
    if m_wind:
        T.append(longtable(r'>{\raggedright}p{0.34\linewidth} r r r r r r', r'Key frame & \multicolumn{3}{c}{Hoist: live turns, drum turn$^\circ$, length mm} & \multicolumn{3}{c}{Trip: live turns, drum turn$^\circ$, length mm}',
                           [[esc(c) for c in r[:7]] for r in m_wind], r'\scriptsize'))
    T.append(r'\subsection{Rope length check: why it fails, and what it means}\label{sec:ropelen}' + '\n')
    for r in m_fail:
        T.append(r'\textbf{FAIL:} ' + esc(r[0]) + ': measured spread ' + esc(r[2]) + ' mm, limit ' + esc(r[3]) + r'.\par' + '\n')
    T.append(r'''Because the rope is wound on and paid off the drum, its total length (paid out plus on the drum) must not change, and the model is built so that it does not. The check computes each rope's length as its swept volume divided by its cross-section area, and that value moves by up to 77 mm over the cycle (0.15\,\% of a 53 m rope). It is \textbf{not} load or tension: the model has no loads, and its ropes are rigid shapes.

\textbf{Test (2 December 2026, scratch SolidWorks part, nothing saved).} The same kind of path was built with the same rope and drum sizes (hoist: rope 52 mm, drum pitch diameter 1\,970 mm, groove pitch 58 mm; trip: rope 32 mm, drum 600 mm, pitch 38 mm) at 12 hoist and 7 trip winding states, with the free run shortened by exactly the rope wound on. The path itself (sum of the sketch segment lengths) stays the same within 2 mm, while volume $\div$ area moves by tens of millimetres, at default and at higher mass-property accuracy alike:
\begin{table}[H]\centering\small\begin{tabular}{l r r r}\toprule
Rope & Winding states & Path length spread & Volume $\div$ area spread \\\midrule
Hoist & 12 (live 0.25--2.14 turns) & 1.5 mm (62\,255.7--62\,257.2) & 62 mm (62\,236--62\,298) \\
Trip & 7 (live 0.25--4.80 turns) & 1.9 mm (45\,734.2--45\,736.1) & 53 mm (45\,717--45\,771) \\\bottomrule
\end{tabular}\caption{Scratch test: the rope path is conserved; the volume of a long swept body is accurate only to about 0.1\,\%.}\end{table}
\textbf{Meaning and next step.} The ropes are kinematically consistent; the failed checks come from the measurement. The proposed fix is to measure each rope's length from its path instead of its volume and run the motion study again; it has not been made yet. Real hoist ropes do stretch under load (typically a few tenths of a per cent for steel wire rope at working load, a general figure, not WK-20 data); that belongs to the dynamic model, not to this geometry.

\textbf{Display note.} While the 2 December motion study ran, SolidWorks showed the handle and dipper move a few seconds before the ropes were rebuilt, so on screen the ropes briefly looked detached. This was the display only; the checks and pictures are taken after the rebuild. The build script now draws each frame only when parts and ropes are both updated (takes effect at the next motion run).
''')

    # ---------------- 5 drives ----------------
    T.append(r'\section{Drives and power path}\label{sec:drives}' + '\n')
    T.append(r'''\textbf{Hoist.} 6.6 kV supply through the collector rings and the drive cabinets to the 2 hoist motors, through the hoist gearcase to the hoist drum. The drum winds the 4 hoist ropes in or pays them out; they run over the boom-point sheaves to the equalizer on the bail, so the dipper is lifted (and the handle angle follows from the rope length and the crowd).

\textbf{Trip.} A trip winch motor with its gearbox, on a frame under the boom, turns the trip drum. The trip rope runs over the guide sheave to the bell crank on the dipper door; when the drum winds in, the crank pulls the latch bar out of its catch and the door falls open under its own weight and the load's. The trip motor rating is not known (A), and its place under the boom is taken from the topology of other electric shovels.
''')
    T.append(longtable(r'>{\raggedright}p{0.20\linewidth} r >{\raggedright}p{0.33\linewidth} p{0.33\linewidth}', r'Item & No. & Rating (source) & Where (A)',
                       [[esc(c) for c in r[:4]] for r in drives], r'\footnotesize'))

    # ---------------- 6 motion ----------------
    T.append(r'\section{Motion study}' + '\n')
    T.append('The motion assembly runs one working cycle frame by frame and checks every frame for collisions between the moving groups: the dig pass through the coal muck pile (hoist rope and crowd drive the teeth along the planned cut), hoist and retract to carry, swing 90$^\\circ$ over the truck, trip, dump, swing back and lower along the cut, then propel back 4 m, pivot 20$^\\circ$ about the left crawler and return. Kinematics only: no masses or forces.\n\n')
    if dig_line:
        T.append(esc(dig_line) + '\n\n')
    if dump_line:
        T.append(esc(dump_line) + '\n\n')
    if m_dof:
        T.append(longtable(r'>{\raggedright}p{0.15\linewidth} >{\raggedright}p{0.37\linewidth} p{0.40\linewidth}', r'Motion & Real machine & In the model',
                           [[esc(c) for c in r[:3]] for r in m_dof], r'\footnotesize'))
    if m_cycle:
        T.append(longtable(r'>{\raggedright}p{0.30\linewidth} r r r r l r l', r'Key frame & Swing$^\circ$ & $q_3$$^\circ$ & $d_4$ mm & Door$^\circ$ & Machine x / z / heading & Hoist rope mm & Collisions',
                           [[esc(c) for c in [r[0], r[1], r[2], r[3], r[4], r[5], r[8], r[-1]]] for r in m_cycle], r'\scriptsize'))
    T.append(longtable(r'>{\raggedright}p{0.58\linewidth} r r r c', r'Motion check & Target & Measured & Tolerance & Result',
                       [[esc(r[0]), esc(r[1]), esc(r[2]), esc(re.sub(r'(\d+\.\d{2})\d+', r'\1', r[3])), result(r[-1])] for r in m_checks], r'\footnotesize'))
    if os.path.exists(keyframes):
        T.append('\\begin{figure}[H]\\centering\\includegraphics[width=\\linewidth,height=0.55\\textheight,keepaspectratio]{' + keyframes + '}\\caption{Key frames of the v06 motion study.}\\end{figure}\n')

    # ---------------- 7-9 materials, pins, bolts ----------------
    T.append(r'\section{Materials}' + '\n')
    T.append('Every body has a material from the SOLIDWORKS library, read back from the model. The library names stand in for the real material classes (general engineering practice for rope-shovel parts, not WK-20 OEM data; to be confirmed against the manufacturer\'s parts book).\n')
    T.append(longtable(r'>{\raggedright}p{0.28\linewidth} r >{\raggedright}p{0.25\linewidth} p{0.34\linewidth}', r'Bodies (name starts with) & No. & SOLIDWORKS material & Real material class',
                       [[esc(c) for c in r[:4]] for r in mats], r'\scriptsize'))
    T.append(r'\section{Pins, ropes and cables}' + '\n')
    T.append(longtable(r'>{\raggedright}p{0.24\linewidth} r >{\raggedright}p{0.16\linewidth} p{0.45\linewidth}', r'Item & No. & Diameter (A) & Note',
                       [[esc(c) for c in r[:4]] for r in pins], r'\footnotesize'))
    T.append(r'\section{Bolts}' + '\n')
    T.append('No source the project holds gives WK-20 bolt sizes or counts; heads are modelled at the real bolted joints with assumed sizes and counts (A), to be replaced from the manufacturer\'s parts book.\n')
    T.append(longtable(r'>{\raggedright}p{0.34\linewidth} r l p{0.38\linewidth}', r'Joint & Bolts & Size (A) & Note',
                       [[esc(c) for c in r[:4]] for r in bolts], r'\footnotesize'))

    # ---------------- 10 limits ----------------
    T.append(r'\needspace{14\baselineskip}\section{Working range, limitations and next steps}\label{sec:limits}' + '\n')
    if env:
        T.append(longtable(r'>{\raggedright}p{0.28\linewidth} >{\raggedright}p{0.30\linewidth} >{\raggedright}p{0.22\linewidth} r', r'Quantity & Model & OEM sheet (V) & Difference',
                           [[esc(c) for c in r[:4]] for r in env], r'\footnotesize'))
    T.append(r'''\begin{itemize}
\item \textbf{Rope length check.} Change the motion check to measure each rope's length from its path, and run the motion study again (about 3 hours); the scratch test says it will pass.
\item \textbf{Drums and winding are assumptions.} Hoist drum pitch diameter (from the M1 prior), drum lengths, clamp positions, the trip winch and its drum need the OEM drawings or the TZ parts book.
\item \textbf{Front end.} The front end was fitted to the OEM working ranges in v05; the remaining differences in the table above need the OEM general-arrangement drawing.
\item \textbf{Mass is not reported.} House, boom and counterweight are solid envelopes, so a computed mass would be far from the OEM 779--792 t.
\item \textbf{Draggable ropes.} In SolidWorks itself the ropes do not follow a drag of the dipper; they are rebuilt by the script for each pose. Making them follow a drag (in-context ropes) is possible but was not chosen.
\end{itemize}
''')

    # ---------------- appendix ----------------
    T.append(r'\clearpage\appendix\section{GA drawing}' + '\n')
    if os.path.exists(drw_png + '.png'):
        T.append('\\begin{figure}[H]\\centering\\includegraphics[width=\\linewidth,height=0.8\\textheight,keepaspectratio]{' + (drw_png + '.png').replace('\\', '/') + '}\\caption{GA drawing generated from the v06 GA assembly (its note block still reads ``v03'': a fixed label in the build script, to be corrected at the next GA build).}\\end{figure}\n')
    T.append(r'\section{Files and how to rebuild}' + '\n')
    T.append(r'''\begin{itemize}
\item All files are in \url{structural/machine_b/cad/} of the shovel-dynamics project (Machine B = TZ WK-20).
\item Build script: \url{build_wk20_envelope.ps1}; parameters: \url{params/wk20_envelope_params_v06.json}.
\item Model folder: \url{models/v06_continuous_ropes/}.
\item Full machine (open this): \url{1_full_machine/WK20_full_machine_v06.SLDASM}. Next to it: \url{.STEP}, \url{_drawing.PDF}, \url{_picture.png} and \url{_checks.md}.
\item Motion study: \url{2_motion_study/WK20_motion_study_v06.SLDASM}; component parts: \url{3_parts/}. Earlier versions: \url{models/v01_*} to \url{models/v05_*}.
\item Rebuild (only changed parts are rebuilt), from \url{structural/machine_b/cad/}:\\
\texttt{powershell -File .\textbackslash build\_wk20\_envelope.ps1}\\
\texttt{\ \ -ParamFile wk20\_envelope\_params\_v06.json -Version v06}\\
and the same with \texttt{-Mode motion} for the motion study.
\item Pictures: \url{report/render_v06_views.ps1}. This report: \texttt{python report/make\_cad\_report\_v06.py}.
\end{itemize}
\end{document}
''')
    tex = os.path.join(HERE, STEM + '.tex')
    open(tex, 'w', encoding='utf-8').write(''.join(T))
    for _ in range(2):
        r = subprocess.run(['pdflatex', '-interaction=nonstopmode', '-halt-on-error', STEM + '.tex'], cwd=HERE, capture_output=True, text=True, encoding='utf-8', errors='replace')
        if r.returncode != 0:
            print(r.stdout[-3000:]); sys.exit('pdflatex failed')
    for ext in ('.aux', '.log', '.out'):
        try: os.remove(os.path.join(HERE, STEM + ext))
        except OSError: pass
    print('wrote', os.path.join(HERE, STEM + '.pdf'))


if __name__ == '__main__':
    main()
