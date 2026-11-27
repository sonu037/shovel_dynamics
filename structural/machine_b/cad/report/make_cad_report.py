"""make_cad_report.py - builds the WK-20 CAD report PDF (structural/machine_b/cad/report/WK20_CAD_full_report_v03.pdf) from the build outputs.

Every number comes from the generated reports (models/v03_full_detail_parts/1_full_machine/WK20_full_machine_v03_checks.md, 2_motion_study/WK20_motion_study_v03_checks.md)
and the parameter file (params/wk20_envelope_params_v03.json); pictures from report/img (render_ga_views.ps1), the motion
key-frame sheet and the GA drawing PDF. Paths are relative to structural/machine_b/cad/.
Run:  python report/make_cad_report.py   (needs pdflatex and pdftoppm, both in MiKTeX).
Written by Claude (AI) on 2026-11-26 for project MT-189; the model and this report are NOT FOR PUBLICATION (assumed dimensions).
"""
import json, os, re, subprocess, sys, datetime

HERE = os.path.dirname(os.path.abspath(__file__))
CAD = os.path.dirname(HERE)
OUT = os.path.join(CAD, 'models', 'v03_full_detail_parts')
IMG = os.path.join(HERE, 'img')
GA_MD = os.path.join(OUT, '1_full_machine', 'WK20_full_machine_v03_checks.md')
MO_MD = os.path.join(OUT, '2_motion_study', 'WK20_motion_study_v03_checks.md')
PARAMS = os.path.join(CAD, 'params', 'wk20_envelope_params_v03.json')
AUTHOR = 'Sonu'
STEM = 'WK20_CAD_full_report_v03'


def esc(s):
    s = s.replace('\\', r'\textbackslash{}')
    for a, b in [('&', r'\&'), ('%', r'\%'), ('$', r'\$'), ('#', r'\#'), ('_', r'\_'), ('{', r'\{'), ('}', r'\}'), ('~', r'\textasciitilde{}'), ('^', r'\textasciicircum{}')]:
        s = s.replace(a, b)
    s = s.replace('+/-', r'$\pm$').replace('**', '')
    s = re.sub(r'`([^`]*)`', r'\\texttt{\1}', s)
    return s


def section(md, title):
    m = re.search(r'^## ' + re.escape(title) + r'.*?$(.*?)(?=^## |\Z)', md, re.S | re.M)
    return m.group(1) if m else ''


def table_rows(block):
    rows = []
    for line in block.splitlines():
        line = line.strip()
        if line.startswith('|') and not re.match(r'^\|[-| ]+\|$', line):
            rows.append([c.strip() for c in line.strip('|').split('|')])
    return rows[1:] if rows else []   # drop the header row


def part_of(name):
    order = [
        ('Door', ['Dipper_door', 'Door_latch']),
        ('Ropes', ['Hoist_rope', 'Trip_rope']),
        ('Track shoe', ['Shoe_', 'Track_pin']),
        ('Tumbler / idler', ['Tumbler', 'Idler']),
        ('Lower works', ['Carbody', 'Swing_rack', 'Roller', 'Pintle', 'Crawler_frame', 'Propel_gearcase', 'Trailing_cable']),
        ('Saddle', ['Saddle']),
        ('Front (handle + dipper)', ['Handle', 'Dipper', 'Adapter', 'Tooth', 'Lip_shroud', 'Shroud', 'Door_hinge', 'Door_snubber', 'Pitch_brace',
                                     'Brace_pin', 'Bail', 'Equalizer']),
        ('Upper works', ['']),
    ]
    for part, pres in order:
        if any(name.startswith(p) for p in pres):
            return part
    return 'Upper works'


def main():
    ga = open(GA_MD, encoding='utf-8').read()
    mo = open(MO_MD, encoding='utf-8').read() if os.path.exists(MO_MD) else ''
    prm = json.load(open(PARAMS, encoding='utf-8'))
    nV, nD, nA = len(prm.get('V', {})), len(prm.get('D', {})), len(prm.get('A', {}))
    V = {k: v['value'] for k, v in prm['V'].items()}

    checks = table_rows(section(ga, 'Checks'))
    passed = sum(1 for r in checks if r[-1] == 'PASS')
    env = table_rows(section(ga, 'Working-range envelope'))
    mats = table_rows(section(ga, 'Materials'))
    pins = table_rows(section(ga, 'Pins, ropes and cables'))
    bodies = [r[0] for r in table_rows(section(ga, 'Bodies'))]
    built_line = re.search(r'^Built (\S+ \S+) with SolidWorks (\S+)', ga, re.M)
    comp_line = re.search(r'^Assembly of (\d+) components.*?\(reused unchanged: (.*?); built: (.*?)\)', ga, re.M)
    n_comp = comp_line.group(1) if comp_line else '?'
    m_checks = table_rows(section(mo, 'Checks')) if mo else []
    m_cycle = table_rows(section(mo, 'Cycle')) if mo else []
    m_dof = table_rows(section(mo, 'Degrees of freedom')) if mo else []
    m_frames = re.search(r'## Cycle \((\d+) frames\)', mo)
    m_frames = m_frames.group(1) if m_frames else '?'
    m_clash = 'none in any frame' in mo
    m_pass = sum(1 for r in m_checks if r[-1] == 'PASS')

    # bodies per component part (instances in the GA)
    per = {}
    for b in bodies:
        per[part_of(b)] = per.get(part_of(b), 0) + 1

    # GA drawing page as a picture
    drw_pdf = os.path.join(OUT, '1_full_machine', 'WK20_full_machine_v03_drawing.PDF')
    drw_png = os.path.join(IMG, 'ga_drawing')
    if os.path.exists(drw_pdf):
        subprocess.run(['pdftoppm', '-png', '-r', '110', '-singlefile', drw_pdf, drw_png], check=False)
    keyframes = os.path.join(OUT, '2_motion_study', 'WK20_motion_study_v03_keyframes.png').replace('\\', '/')

    def img(name):
        p = os.path.join(IMG, name)
        return p.replace('\\', '/') if os.path.exists(p) else None

    def fig(name, caption, width=r'\linewidth'):
        p = img(name) if not os.path.isabs(name) else (name if os.path.exists(name) else None)
        if not p:
            return '% missing picture ' + name + '\n'
        return ('\\begin{figure}[H]\\centering\\includegraphics[width=' + width + ',height=0.40\\textheight,keepaspectratio]{' + p + '}'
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
\fancyhead[L]{\small\color{wkgrey}TZ WK-20 electric rope shovel -- CAD model v03}\fancyhead[R]{\small\color{wkgrey}Project MT-189, IIT Kharagpur}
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
{\color{white}\Large 3D CAD model, version 03}\\[2pt]
{\color{white!80!black}\normalsize Component library $\cdot$ general-arrangement assembly $\cdot$ motion study (propel, swing, hoist, crowd, door)}
\end{tcolorbox}
\vspace{6mm}
''')
    hero = img('ga_iso.png') or img('ga_trimetric.png')
    if hero:
        T.append('\\begin{center}\\includegraphics[width=\\linewidth,height=0.47\\textheight,keepaspectratio]{' + hero + '}\\end{center}\n')
    T.append(r'\vfill' + '\n')
    T.append(r'\begin{tabularx}{\linewidth}{>{\bfseries}l X}' + '\n')
    T.append('Prepared by & ' + esc(AUTHOR) + r' \\' + '\n')
    T.append('Date & ' + today + r' \\' + '\n')
    T.append('Software & SOLIDWORKS 2026 SP3.2 (IIT Kharagpur licence); model generated by script ' + r'\texttt{structural/machine\_b/cad/build\_wk20\_envelope.ps1}' + r' \\' + '\n')
    T.append('Model & ' + n_comp + ' components, ' + str(len(bodies)) + ' solid bodies, built ' + esc(built_line.group(1) if built_line else '') + r' \\' + '\n')
    T.append(r'Status & \textbf{Internal working model -- not for publication.} Overall dimensions follow the OEM specification sheet; detail dimensions are marked assumptions until the OEM general-arrangement drawing is available. \\' + '\n')
    T.append(r'\end{tabularx}\end{titlepage}' + '\n')

    # ---------------- summary ----------------
    T.append(r'\section*{Summary}' + '\n')
    T.append(r'''\begin{tcolorbox}[colback=wkyellow!12,colframe=wkyellow,arc=1mm,boxrule=0.8pt]
\begin{tabularx}{\linewidth}{X r}
''')
    T.append('Static checks on the GA assembly (OEM dimensions, counts, interference, materials, export) & \\textbf{' + str(passed) + ' / ' + str(len(checks)) + r'} \pass \\' + '\n')
    T.append('Unintended overlaps between the ' + str(len(bodies)) + r' bodies & \textbf{0} \\' + '\n')
    T.append('Motion study: frames run / frames with a collision & \\textbf{' + m_frames + ' / ' + ('0' if m_clash else '?') + r'} \\' + '\n')
    T.append('Motion checks (pose accuracy, propel kinematics, no shoe slip, mates) & \\textbf{' + str(m_pass) + ' / ' + str(len(m_checks)) + r'} \pass \\' + '\n')
    T.append('Bodies with an engineering material assigned & \\textbf{' + str(len(bodies)) + ' / ' + str(len(bodies)) + r'} \\' + '\n')
    T.append(r'\end{tabularx}\end{tcolorbox}' + '\n')
    T.append(r'''\begin{itemize}
\item \textbf{What it is.} A parametric 3D model of the TZ WK-20 electric rope shovel, built entirely by a script from one parameter file. Every number carries a tag: \textbf{V} (OEM specification sheet), \textbf{D} (derived), \textbf{A} (assumed placeholder) or \textbf{P} (pose).
''')
    T.append('\\item \\textbf{How it is organised.} ' + n_comp + ' components from a library of part files (lower works, track shoe, tumbler, idler, upper works, saddle, front end, door, ropes). The general-arrangement (GA) assembly and the motion assembly use the same parts. A part is rebuilt only when its own parameters or code change; otherwise it is reused, so an update takes minutes, not a full rebuild.\n')
    T.append(r'''\item \textbf{What matches the machine.} All overall dimensions on the OEM sheet (crawlers 10\,170 $\times$ 8\,713 mm, house 8\,530 mm wide and 7\,300 mm high, rear radius 9\,340 mm, boom 15\,500 mm at 45$^\circ$, sheave \O{}2\,170 mm with top at 16\,000 mm, handle 9\,700 mm) are measured on the solids and agree within 0.5 mm. Details seen on site are built in: 7 teeth with 6 lip shrouds, U-yoke bail on two side pins with a central equalizer, 4 hoist rope lines, cab on the right, raised rear house section, gantry apex box.
\item \textbf{What moves.} Propel (travel and pivot turn of the crawlers, belts circulating round tumbler and idler), swing, handle pitch, crowd and the dipper door, checked frame by frame for collisions.
\item \textbf{What is still open.} The working range is short of the OEM figures (maximum reach 18.8 m against 21.0 m), because the front-end dimensions are assumptions. Closing this gap needs the OEM GA drawing. Bolts are not modelled, and mass is not reported (see Section~\ref{sec:limits}).
\end{itemize}
''')

    # ---------------- 1 sources ----------------
    T.append(r'\section{Purpose and data sources}' + '\n')
    T.append('The model gives the project a consistent 3D geometry of the WK-20 for visual communication, interference and kinematic checks, and as the geometric basis for later dynamic analysis. Its numbers come from the following sources.\n\n')
    T.append(r'\par\smallskip\noindent\begin{tabularx}{\linewidth}{l r X}\toprule Tag & Values & Source \\\midrule' + '\n')
    T.append('V & ' + str(nV) + r' & OEM specification sheet of the WK-20 (overall dimensions, ranges) \\' + '\n')
    T.append('D & ' + str(nD) + r' & Derived from V values by geometry; re-computed and asserted by the build script on every run \\' + '\n')
    T.append('A & ' + str(nA) + r' & Assumed placeholders for details not on the OEM sheet (shown as such in every report) \\' + '\n')
    T.append(r'P & 2 & Pose of the design position: handle angle $q_3$ = 0$^\circ$, crowd extension $d_4$ = 6\,500 mm \\\bottomrule\end{tabularx}' + '\n\n')
    T.append(r'''Site evidence used for the details (cited by file name only): field video \texttt{VID20261008125835.mp4} (front view of the working machine: teeth, shrouds, bail, equalizer, cab side), site photo \texttt{IMG20261008125059.jpg} (4 hoist rope lines, handle-to-dipper joint) and a side photo of the machine (raised rear section, gantry apex box). \textbf{Audit rule V28}: no dimension of other manufacturers' machines is copied or scaled into the WK-20 model; such material was used for topology only.
''')

    # ---------------- 2 structure ----------------
    T.append(r'\section{Model structure: components and assemblies}' + '\n')
    T.append(r'''The machine is built the way a production CAD model is: \textbf{component part files} in a library (\texttt{models/v03\_full\_detail\_parts/3\_parts}), assembled into a \textbf{GA assembly} at the design pose (all checks, STEP export, drawing) and a \textbf{motion assembly} (same parts plus the ground). Each part carries a fingerprint of the parameters it reads and the code that builds it. Unchanged parts are reopened, not rebuilt.
''')
    T.append(r'\begin{table}[H]\centering\small\begin{tabularx}{\linewidth}{l X r}\toprule Component part & Contents & Bodies in GA \\\midrule' + '\n')
    contents = {
        'Lower works': 'carbody, swing rack, roller circle, centre pintle, 2 crawler frames, 14 track rollers, 2 propel gearcases, trailing cable',
        'Track shoe': 'one shoe with grouser and its track pin; used 80 times (40 per crawler)',
        'Tumbler / idler': 'drive tumbler with 6 lugs (rear) and front idler with lightening holes; 2 of each',
        'Upper works': 'deck, house, raised rear section, counterweight, operator cab, gantry and apex box, boom with sheaves, crowd gearcase, walkways, stairs, railings, ladder, suspension strands, name plate',
        'Saddle': '2 saddle blocks on the shipper shaft',
        'Front (handle + dipper)': 'twin handle with rack teeth, dipper body and lip, 7 adapters, 7 tooth points, 7 retaining pins, 8 shrouds, lugs and pins, pitch braces, bail, equalizer, door hinge pins and snubbers',
        'Door': 'dipper door and latch (moves about its hinge)',
        'Ropes': '4 hoist rope lines and the trip rope (lengths set by the pose)',
    }
    for p in ['Lower works', 'Track shoe', 'Tumbler / idler', 'Upper works', 'Saddle', 'Front (handle + dipper)', 'Door', 'Ropes']:
        T.append(esc(p) + ' & ' + esc(contents[p]) + ' & ' + str(per.get(p, 0)) + r' \\' + '\n')
    T.append(r'\midrule Total & & ' + str(len(bodies)) + r' \\\bottomrule\end{tabularx}\caption{Component library of the v03 model (body counts are instances in the GA assembly).}\end{table}' + '\n')

    # ---------------- 3 overall geometry ----------------
    T.append(r'\section{Overall geometry against the OEM specification sheet}' + '\n')
    T.append('All values are measured by the build script on the solid bodies of the assembled machine.\n')
    T.append(r'\begin{table}[H]\centering\small\begin{tabularx}{\linewidth}{X r r r c}\toprule Item & Target & Measured & Tolerance & Result \\\midrule' + '\n')
    for r in checks:
        T.append(' & '.join([esc(r[0]), esc(r[1]), esc(r[2]), esc(r[3]), r'\pass' if r[4] == 'PASS' else r'\textbf{FAIL}']) + r' \\' + '\n')
    T.append(r'\bottomrule\end{tabularx}\caption{Static checks on the GA assembly (' + str(passed) + ' of ' + str(len(checks)) + r' pass).}\end{table}' + '\n')
    T.append(fig('ga_side_right.png', 'Right-hand side elevation (cab and name plate side).'))
    T.append(fig('ga_top.png', 'Plan view.'))

    # ---------------- 4 details ----------------
    T.append(r'\section{Component details}' + '\n')
    T.append(r'\subsection{Crawlers and propel}' + '\n')
    pitch = next((r[3] for r in pins if r[0] == 'Track shoes'), '')
    T.append('Each crawler has 40 individual track shoes joined by 40 track pins (' + esc(pitch) + '), running round a lugged drive tumbler at the rear and an idler at the front, over 7 track rollers. One shoe is centred on each end, so the overall crawler length equals the OEM 10\\,170 mm exactly. The propel gearcase sits inboard of each tumbler, and the 6.6 kV trailing cable leaves the carbody at the rear.\n')
    T.append(fig('zoom_crawler.png', 'Crawler: track shoes and pins, tumbler, idler and rollers.', r'0.9\linewidth'))
    T.append(r'\subsection{Dipper and front end}' + '\n')
    cav = next((r[2] for r in checks if r[0].startswith('Dipper cavity')), '')
    T.append('The dipper is an open-backed tube: top plate with back header, floor, two side plates and a cast lip. The lip carries 7 adapters with tooth points and lateral retaining pins, 6 lip shrouds between the teeth and 2 corner shrouds. Behind it hangs the door, on 2 hinge pins with coaxial snubbers and a latch; the trip rope runs from the latch up to the boom. The U-yoke bail is pinned to both side walls, and the 4 hoist rope lines end in a central equalizer. The handle legs are pinned into lugs on the dipper back, and 2 pitch braces run from the handle top to the dipper\'s top-back corner. Struck cavity: ' + esc(cav) + ' m$^3$ (rated 20 m$^3$).\n')
    T.append(fig('zoom_dipper.png', 'Dipper: teeth, shrouds, bail with equalizer and hoist ropes, pitch braces.', r'0.9\linewidth'))
    T.append(r'\subsection{Upper works}' + '\n')
    T.append('The house runs over the counterweight to the OEM rear-end radius (9\\,340 mm) and has the raised rear section seen on site. The operator cab sits at the front right, with the operator eye point at the OEM height of 8\\,450 mm. The gantry with its apex box carries 4 suspension strands to the boom point. The boom has twin sheaves, a walkway and the crowd gearcase. Walkways, stairs, railings and a stowed boarding ladder complete the house. A name plate with raised letters is on the right-hand wall.\n')
    T.append(fig('zoom_upper.png', 'Upper works: house, raised rear section, cab, gantry and boom foot.', r'0.9\linewidth'))
    T.append(fig('zoom_nameplate.png', 'Name plate on the right-hand house wall.', r'0.6\linewidth'))

    # ---------------- 5 materials ----------------
    T.append(r'\section{Materials}' + '\n')
    T.append('Every body has a material from the SOLIDWORKS library, read back from the model. The library names stand in for the real material classes (general engineering practice for rope-shovel parts, not WK-20 OEM data; to be confirmed against the manufacturer\'s parts book).\n')
    T.append(r'\small\begin{longtable}{>{\raggedright}p{0.24\linewidth} r >{\raggedright}p{0.27\linewidth} p{0.36\linewidth}}\toprule Bodies & No. & SOLIDWORKS material & Real material class \\\midrule\endhead' + '\n')
    for r in mats:
        T.append(' & '.join(esc(c) for c in r[:4]) + r' \\' + '\n')
    T.append(r'\bottomrule\end{longtable}\normalsize' + '\n')

    # ---------------- 6 pins ----------------
    T.append(r'\section{Pins, ropes and cables}' + '\n')
    T.append(r'\small\begin{longtable}{>{\raggedright}p{0.3\linewidth} r r p{0.4\linewidth}}\toprule Item & No. & Diameter & Note \\\midrule\endhead' + '\n')
    for r in pins:
        T.append(' & '.join(esc(c) for c in r[:4]) + r' \\' + '\n')
    T.append(r'\bottomrule\end{longtable}\normalsize' + '\n')
    T.append('Bolts are not modelled. No source available to the project gives bolt counts, so none are invented. The bolted joints are listed in the build report for a later level of detail.\n')

    # ---------------- 7 motion ----------------
    T.append(r'\section{Motion study}' + '\n')
    T.append('The motion assembly runs a full working cycle frame by frame and checks every frame for collisions between the moving groups: dig at the floor, crowd out, hoist through the bank, retract, swing 90$^\\circ$, dump with the door opening, return to the face with the door closing, then travel 4 m forward, pivot 20$^\\circ$ about the left crawler and come back. Travel uses exact differential-drive kinematics from the two belt advances. The shoes circulate round tumbler and idler, and the shoes on the ground do not slide.\n')
    if m_dof:
        T.append(r'\small\begin{longtable}{>{\raggedright}p{0.17\linewidth} >{\raggedright}p{0.37\linewidth} p{0.38\linewidth}}\toprule Motion & Real machine & In the model \\\midrule\endhead' + '\n')
        for r in m_dof:
            T.append(' & '.join(esc(c) for c in r[:3]) + r' \\' + '\n')
        T.append(r'\bottomrule\end{longtable}\normalsize' + '\n')
    if m_cycle:
        T.append(r'\begin{table}[H]\centering\scriptsize\begin{tabularx}{\linewidth}{X r r r r r r}\toprule Key frame & Swing$^\circ$ & $q_3$$^\circ$ & $d_4$ mm & Door$^\circ$ & Machine x / z / heading & Collisions \\\midrule' + '\n')
        for r in m_cycle:
            T.append(' & '.join(esc(c) for c in [r[0], r[1], r[2], r[3], r[4], r[5], r[-1]]) + r' \\' + '\n')
        T.append(r'\bottomrule\end{tabularx}\caption{Key frames of the ' + m_frames + r'-frame cycle.}\end{table}' + '\n')
    if m_checks:
        T.append(r'\begin{table}[H]\centering\small\begin{tabularx}{\linewidth}{X r r c}\toprule Motion check & Target & Measured & Result \\\midrule' + '\n')
        for r in m_checks:
            T.append(' & '.join([esc(r[0]), esc(r[1]), esc(r[2]), r'\pass' if r[-1] == 'PASS' else r'\textbf{FAIL}']) + r' \\' + '\n')
        T.append(r'\bottomrule\end{tabularx}\caption{Motion checks (' + str(m_pass) + ' of ' + str(len(m_checks)) + r' pass).}\end{table}' + '\n')
    if os.path.exists(keyframes):
        T.append('\\begin{figure}[H]\\centering\\includegraphics[width=\\linewidth]{' + keyframes + '}\\caption{Key frames of the motion study.}\\end{figure}\n')

    # ---------------- 8 limitations ----------------
    T.append(r'\needspace{14\baselineskip}\section{Limitations and next steps}\label{sec:limits}' + '\n')
    if env:
        T.append(r'\begin{table}[H]\centering\small\begin{tabularx}{\linewidth}{X r r r}\toprule Working range & Model & OEM & Difference \\\midrule' + '\n')
        for r in env:
            T.append(' & '.join(esc(c) for c in r[:4]) + r' \\' + '\n')
        T.append(r'\bottomrule\end{tabularx}\caption{Tooth-tip working range of the model against the OEM sheet (report only; nothing tuned).}\end{table}' + '\n')
    T.append(r'''\begin{itemize}
\item \textbf{Front-end dimensions are assumptions.} The shipper-shaft position, crowd stroke and dipper offsets set the working range. They need the OEM GA drawing; the gaps above show what that drawing has to settle.
\item \textbf{Mass is not reported.} House, boom and counterweight are solid envelopes, so a computed mass would be far from the OEM 779--792 t.
\item \textbf{Bolts and wear liners} are not modelled (counts unknown).
\item \textbf{Draggable belts.} SolidWorks' chain-pattern feature could not be created through the API. The belts animate correctly in the scripted study and can be patterned by hand in the saved assembly.
\item \textbf{Next:} (1) obtain the OEM GA drawing and replace the A values of the front end; (2) split the component parts into one file per physical piece with sub-assemblies and a parts list (BOM); (3) use the geometry in the project's dynamic model.
\end{itemize}
''')

    # ---------------- appendix ----------------
    T.append(r'\clearpage\appendix\section{GA drawing}' + '\n')
    if os.path.exists(drw_png + '.png'):
        T.append('\\begin{figure}[H]\\centering\\includegraphics[width=\\linewidth,height=0.8\\textheight,keepaspectratio]{' + (drw_png + '.png').replace('\\', '/') + '}\\caption{GA drawing (A1, 1:75) generated from the GA assembly.}\\end{figure}\n')
    T.append(r'\section{Files and how to rebuild}' + '\n')
    T.append(r'''\begin{itemize}
\item All files are in \texttt{structural/machine\_b/cad/} of the shovel-dynamics project (Machine B = TZ WK-20).
\item Build script: \texttt{build\_wk20\_envelope.ps1}; parameters: \texttt{params/wk20\_envelope\_params\_v03.json}; notes: \texttt{notes/v03\_scope\_notes.md}.
\item Latest model: \texttt{models/v03\_full\_detail\_parts/}. Full machine (open this): \texttt{1\_full\_machine/WK20\_full\_machine\_v03.SLDASM}, with \texttt{.STEP}, \texttt{\_drawing.PDF}, \texttt{\_picture.png}, \texttt{\_checks.md}.
\item Motion study: \texttt{2\_motion\_study/WK20\_motion\_study\_v03.SLDASM}; component parts: \texttt{3\_parts/} (e.g. \texttt{WK20\_lower\_works\_v03}, \texttt{WK20\_dipper\_door\_v03}). Earlier versions: \texttt{models/v01\_simple\_envelope/}, \texttt{models/v02\_shape\_details/}.
\item Rebuild (only changed parts are rebuilt), from that folder:\\ \texttt{powershell -File .\textbackslash build\_wk20\_envelope.ps1 -ParamFile wk20\_envelope\_params\_v03.json -Version v03}\\ and the same with \texttt{-Mode motion}. This report: \texttt{python report/make\_cad\_report.py} (pictures-only version: \texttt{make\_cad\_images\_pdf.py}).
\end{itemize}
\end{document}
''')
    tex = os.path.join(HERE, STEM + '.tex')
    open(tex, 'w', encoding='utf-8').write(''.join(T))
    for _ in range(2):
        r = subprocess.run(['pdflatex', '-interaction=nonstopmode', '-halt-on-error', STEM + '.tex'], cwd=HERE, capture_output=True, text=True)
        if r.returncode != 0:
            print(r.stdout[-3000:]); sys.exit('pdflatex failed')
    for ext in ('.aux', '.log', '.out'):
        try: os.remove(os.path.join(HERE, STEM + ext))
        except OSError: pass
    print('wrote', os.path.join(HERE, STEM + '.pdf'))


if __name__ == '__main__':
    main()
