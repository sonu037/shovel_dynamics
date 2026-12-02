"""Phase 3: trace every numeric claim in claims.md (as on MAIN, 202ce39) to the archived values.
argv: ROOT FLAT_CSV OUT_CSV OUT_MD
For each table row in the M2..M6 sections: cited files; every number with >= 3 significant digits;
whether that number (at the printed precision) occurs in the CURRENT version of a cited file, only in
an OLDER version, in another archive, or nowhere. Matching is by rounding to the printed digits,
also trying x100 / /100 (percent), /1e3 (kN) and deg/rad conversions; it is a lead generator, every
NOT FOUND / OLD-ONLY is then checked by hand.
"""
import csv, re, subprocess, sys, math
from collections import defaultdict
ROOT, FLAT, OUTCSV, OUTMD = sys.argv[1:5]
def git(*a): return subprocess.run(['git', '-C', ROOT, *a], capture_output=True).stdout.decode('utf-8', 'replace')
claims = git('show', 'main:claims.md').splitlines()

dates = {}
def cdate(v):
    s = v.split('_')[0]
    if s not in dates: dates[s] = git('log', '-1', '--format=%aI', s).strip() or '0000'
    return dates[s]

vals = defaultdict(lambda: defaultdict(list))   # file -> version -> [values]
for r in csv.DictReader(open(FLAT, encoding='utf-8')):
    for c in ('value', 'min', 'max', 'mean'):
        try:
            x = float(r[c])
            if math.isfinite(x): vals[r['file']][r['version']].append(x)
        except: pass
latest = {f: max(v, key=cdate) for f, v in vals.items()}

def matches(tok, xs):
    t = tok.replace(',', '')
    try: target = float(t)
    except: return False
    dec = len(t.split('.')[1].split('e')[0]) if '.' in t else 0
    if 'e' in t.lower():
        mant = t.lower().split('e')[0]; sig = len(mant.replace('-', '').replace('.', '').lstrip('0'))
        tol = abs(target) * 0.5 * 10 ** (1 - sig)
    else:
        tol = 0.5 * 10 ** (-dec)
    for x in xs:
        for y in (x, x * 100, x / 1e3, x / 1e6, math.degrees(x), abs(x), abs(x) * 100, abs(x) / 1e3):
            if abs(abs(y) - abs(target)) <= tol * 1.0000001: return True
    return False

NUM = re.compile(r'(?<![\w.])[-+]?\d[\d,]*\.?\d*(?:e[-+]?\d+)?(?![\w])', re.I)
rows, sec = [], ''
for i, line in enumerate(claims, 1):
    if line.startswith('#'): sec = line.strip('# ').strip()
    if not line.startswith('|') or set(line) <= set('|-: '): continue
    if not re.search(r'\bM[2-6]\b|MS0[2-6]', sec + line): continue
    cited = set(re.findall(r'([A-Za-z0-9_.\-]+)\.mat', line))
    files = [f for f in vals if any(f.endswith('__' + c) or f == c or f.endswith(c) for c in cited)]
    toks = []
    for t in NUM.findall(line):
        d = t.replace(',', '').replace('-', '').replace('+', '').split('e')[0].replace('.', '').lstrip('0')
        if len(d) >= 3 and not re.fullmatch(r'20\d\d', t): toks.append(t)
    toks = list(dict.fromkeys(toks))
    for t in toks:
        cur = [f for f in files if matches(t, vals[f][latest[f]])]
        old = [f + '@' + v for f in files for v in vals[f] if v != latest[f] and matches(t, vals[f][v])]
        if cur: st = 'CURRENT'
        elif old: st = 'OLD VERSION ONLY'
        elif files: st = 'NOT IN CITED FILE'
        else: st = 'NO .MAT CITED'
        rows.append({'line': i, 'section': sec[:50], 'claim': line.split('|')[1].strip()[:80], 'number': t, 'status': st,
                     'cited_mats': ';'.join(sorted(cited)), 'found_current_in': ';'.join(cur)[:200], 'found_old_in': ';'.join(old)[:300]})
with open(OUTCSV, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, list(rows[0])); w.writeheader(); w.writerows(rows)
by = defaultdict(lambda: defaultdict(int))
for r in rows: by[(r['line'], r['claim'])][r['status']] += 1
md = ['| claims.md line (main) | claim | CURRENT | OLD ONLY | NOT IN CITED FILE | NO .MAT CITED |\n|---|---|---|---|---|---|\n']
for (ln, c), d in sorted(by.items()):
    md.append(f"| {ln} | {c.replace('|', '/')} | {d['CURRENT']} | {d['OLD VERSION ONLY']} | {d['NOT IN CITED FILE']} | {d['NO .MAT CITED']} |\n")
open(OUTMD, 'w', encoding='utf-8').write(''.join(md))
print(f'{len(rows)} numbers from {len(by)} rows'); print({s: sum(1 for r in rows if r['status'] == s) for s in ('CURRENT', 'OLD VERSION ONLY', 'NOT IN CITED FILE', 'NO .MAT CITED')})
for r in rows:
    if r['status'] == 'OLD VERSION ONLY': print('OLD:', r['line'], r['claim'][:45], r['number'], '->', r['found_old_in'][:110])
