"""Phase 1 forensic inventory (READ-ONLY on the original checkout).

Reads the main checkout given as argv[1]; writes CSV/markdown to argv[2].
Milestone is assigned from CONTENT evidence (paths read/written, functions called,
models loaded, milestone tags in code/text). Directory location is used only as a
fallback and is then labelled 'location only'.
"""
import csv, os, re, subprocess, sys, json
from collections import defaultdict

ROOT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)

def git(*a):
    return subprocess.run(['git', '-C', ROOT, *a], capture_output=True, text=True, encoding='utf-8', errors='replace').stdout

tracked = set(git('ls-files', '-z').split('\0')) - {''}
st = {}
for line in git('status', '--porcelain', '--ignored', '--untracked-files=all').splitlines():
    code, p = line[:2], line[3:].strip('"')
    if p.startswith('.claude/') or p.startswith('reference/Photos_and_Videos') or 'MATLABDriveTag' in p:
        continue
    st[p] = {'??': 'untracked', '!!': 'ignored'}.get(code, 'modified')
files = sorted(tracked | set(st))

TYPES = {'.m': 'MATLAB script/function', '.mlx': 'MATLAB live script', '.slx': 'Simulink/Simscape model',
         '.mdl': 'Simulink model', '.py': 'Python', '.mat': 'MAT data', '.csv': 'CSV data', '.json': 'JSON',
         '.txt': 'text/log', '.md': 'documentation', '.png': 'figure', '.pdf': 'PDF', '.fig': 'MATLAB figure',
         '.docx': 'Word doc', '.pptx': 'PowerPoint', '.xlsx': 'spreadsheet', '.tex': 'LaTeX', '.html': 'HTML',
         '.svg': 'figure', '.ps1': 'PowerShell', '.bib': 'bibliography', '.zip': 'archive'}
TEXT = {'.m', '.py', '.md', '.txt', '.json', '.csv', '.tex', '.ps1', '.bib', '.html'}

def read(p):
    try:
        with open(os.path.join(ROOT, p), encoding='utf-8', errors='replace') as f:
            return f.read()
    except Exception:
        return ''

base_index = defaultdict(list)          # basename (with and without ext) -> paths
for p in files:
    b = os.path.basename(p)
    base_index[b].append(p)
    base_index[os.path.splitext(b)[0]].append(p)

code_files = [p for p in files if os.path.splitext(p)[1] in ('.m', '.py')]
content = {p: read(p) for p in files if os.path.splitext(p)[1] in TEXT}

R_LOAD = re.compile(r"""(?:load|load_system|open_system|sim|readtable|readmatrix|loadmat|np\.load|open)\s*\(\s*(?:fullfile\(([^)]*)\)|['"]([^'"]+)['"])""")
R_SAVE = re.compile(r"""(?:save|savefig|saveas|exportgraphics|print|writetable|writematrix|savemat|savez|plt\.savefig|fig\.savefig|diary)\s*\(\s*(?:fullfile\(([^)]*)\)|['"]([^'"]+)['"])""")
R_MS = re.compile(r'\b(?:MS0?([2-6])(?:P\d\d|-IND\d)?|M([1-9])(?:_|/|\b))')

def names_in(s):
    out = set()
    for m in re.finditer(r"['\"]([^'\"]+\.(?:mat|slx|csv|txt|png|pdf|fig|json|xlsx))['\"]", s):
        out.add(os.path.basename(m.group(1)))
    return out

def resolve(names):
    res = set()
    for n in names:
        for q in base_index.get(n, []):
            res.add(q)
    return res

# function/script call graph for MATLAB / python
func_names = {os.path.splitext(os.path.basename(p))[0]: p for p in code_files + [p for p in files if p.endswith('.slx')]}
deps, gens = {}, {}
for p in code_files:
    s = content.get(p, '')
    body = '\n'.join(l for l in s.splitlines() if not l.lstrip().startswith(('%', '#')))
    d = set()
    for fn, q in func_names.items():
        if q != p and len(fn) > 3 and re.search(r'\b' + re.escape(fn) + r'\b', body):
            d.add(q)
    lo = set(); sv = set()
    for m in R_LOAD.finditer(body):
        lo |= names_in("'" + (m.group(1) or m.group(2) or '') + "'") | names_in(m.group(0))
    for m in R_SAVE.finditer(body):
        sv |= names_in(m.group(0))
    deps[p] = sorted(d | resolve(lo))
    gens[p] = sorted(resolve(sv) | set(n for n in sv if n not in base_index))

# reverse: data file -> scripts that mention it
mentioned_by = defaultdict(set)
for p in code_files:
    s = content.get(p, '')
    for f in files:
        b = os.path.basename(f)
        if os.path.splitext(b)[1] in ('.mat', '.slx', '.png', '.txt', '.csv', '.json', '.fig') and len(b) > 6 and b in s:
            mentioned_by[f].add(p)

def milestone(p):
    ev = []
    ext = os.path.splitext(p)[1]
    s = content.get(p, '')
    if ext in ('.m', '.py'):
        refs = defaultdict(int)
        for q in deps.get(p, []) + gens.get(p, []):
            m = re.match(r'(M[1-6])/', q)
            if m: refs[m.group(1)] += 1
        for m in re.finditer(r"['\"/\\](M[1-6])['\"/\\]", s):
            refs[m.group(1)] += 1
        for m in re.finditer(r'\bMS0([2-6])', s):
            refs['M' + m.group(1)] += 1
        if refs:
            top = sorted(refs.items(), key=lambda x: -x[1])
            ms = [k for k, v in top if v >= max(1, top[0][1] // 3)]
            return ('shared(' + ','.join(sorted(ms)) + ')' if len(ms) > 1 else ms[0]), 'content: ' + ', '.join(f'{k}x{v}' for k, v in top[:4])
    if ext in ('.mat', '.slx', '.png', '.fig', '.txt', '.csv', '.json') and mentioned_by.get(p):
        ms = {re.match(r'(M[1-6]|[^/]+)/', q).group(1) if re.match(r'(M[1-6]|[^/]+)/', q) else 'root' for q in mentioned_by[p]}
        loc = re.match(r'(M[1-6])/', p)
        tag = loc.group(1) if loc else ('shared(' + ','.join(sorted(ms)) + ')')
        return tag, 'referenced by ' + ', '.join(sorted(mentioned_by[p])[:3]) + (' ...' if len(mentioned_by[p]) > 3 else '')
    loc = re.match(r'(M[1-6])/', p)
    if loc:
        return loc.group(1), 'location only'
    if p.endswith('_README.md') or 'FORENSIC' in p:
        m = re.match(r'(M[1-6])', os.path.basename(p))
        if m: return m.group(1), 'filename + content'
    if p in ('claims.md', 'research_log.md', 'README.md', 'LEARNING.md') or p.endswith(('audit_verify_readonly.m', 'forensic_audit_and_verify_all.m')):
        return 'shared', 'project-wide record'
    return 'other', 'location only'

def purpose(p):
    s = content.get(p, '')
    ext = os.path.splitext(p)[1]
    if ext == '.m':
        m = re.search(r'^\s*%\s*([A-Z0-9_]+\s+.+)$', s, re.M) or re.search(r'^\s*%\s*(.+)$', s, re.M)
        return m.group(1).strip()[:140] if m else ''
    if ext == '.py':
        m = re.search(r'"""\s*\n?(.+)', s)
        return m.group(1).strip()[:140] if m else ''
    if ext == '.md':
        m = re.search(r'^#\s*(.+)$', s, re.M)
        return m.group(1).strip()[:140] if m else ''
    if ext == '.mat':
        return 'data/results archive'
    if ext == '.slx':
        return 'Simulink/Simscape model'
    return TYPES.get(ext, ext)

last = {}
for line in git('log', '--format=@@%H|%ad', '--date=iso', '--name-only').splitlines():
    if line.startswith('@@'):
        cur = line[2:]
    elif line.strip() and line not in last:
        last[line] = cur

rows = []
for p in files:
    ext = os.path.splitext(p)[1]
    ms, ev = milestone(p)
    gen_by = sorted(mentioned_by.get(p, []))
    rows.append({
        'path': p, 'type': TYPES.get(ext, ext or 'none'), 'milestone': ms, 'purpose': purpose(p),
        'depends_on': '; '.join(deps.get(p, [])[:12]) + (' ...' if len(deps.get(p, [])) > 12 else ''),
        'generates': '; '.join(gens.get(p, [])[:12]),
        'mentioned_by_scripts': '; '.join(gen_by[:8]),
        'git_tracked': 'yes' if p in tracked else 'no',
        'status': st.get(p, 'clean'),
        'last_commit': last.get(p, '').split('|')[0][:7], 'last_commit_date': last.get(p, '|').split('|')[1],
        'milestone_evidence': ev})

keys = list(rows[0].keys())
with open(os.path.join(OUT, 'phase1_inventory_all.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, keys); w.writeheader(); w.writerows(rows)
json.dump({'n_files': len(rows), 'by_milestone': {k: sum(1 for r in rows if r['milestone'] == k) for k in sorted({r['milestone'] for r in rows})},
           'by_status': {k: sum(1 for r in rows if r['status'] == k) for k in sorted({r['status'] for r in rows})}},
          open(os.path.join(OUT, 'phase1_summary.json'), 'w'), indent=1)
print(open(os.path.join(OUT, 'phase1_summary.json')).read())
