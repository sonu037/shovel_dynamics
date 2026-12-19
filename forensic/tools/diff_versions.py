"""Phase 4: diff consecutive Git versions of each result file (from flat_versions.csv).
argv: ROOT FLAT_CSV VERSIONS_DIR OUT_MD OUT_CSV
"""
import csv, os, subprocess, sys, math, difflib
from collections import defaultdict
ROOT, FLAT, VDIR, OUTMD, OUTCSV = sys.argv[1:6]
def git(*a): return subprocess.run(['git', '-C', ROOT, *a], capture_output=True).stdout.decode('utf-8', 'replace').strip()
date_cache = {}
def cdate(v):
    sha = v.split('_')[0]
    if sha not in date_cache:
        date_cache[sha] = git('log', '-1', '--format=%aI|%s', sha) or '9999|UNREACHABLE'
    return date_cache[sha]

data = defaultdict(lambda: defaultdict(dict))
for r in csv.DictReader(open(FLAT, encoding='utf-8')):
    data[r['file']][r['version']][r['key']] = r

def num(x):
    try: return float(x)
    except: return None

rows, md = [], ['# Phase 4: result-file version diffs (load-only)\n',
                'Each block compares consecutive Git versions of one result file, in commit order. ',
                '`changed scalar` lists every scalar whose value changed (relative change shown). ',
                '`changed array` lists arrays whose bytes changed (MD5), with old and new max |value|.\n']
for f in sorted(data):
    vers = sorted(data[f], key=lambda v: cdate(v))
    if len(vers) < 2: continue
    md.append(f'\n## `{f.replace("__", "/")}` ({len(vers)} versions)\n')
    for a, b in zip(vers, vers[1:]):
        A, B = data[f][a], data[f][b]
        added, removed = sorted(set(B) - set(A)), sorted(set(A) - set(B))
        sc, ar, st = [], [], []
        for k in sorted(set(A) & set(B)):
            x, y = A[k], B[k]
            if x['value'] != y['value'] and x['numel'] == '1' == y['numel']:
                vx, vy = num(x['value']), num(y['value'])
                rel = (vy - vx) / abs(vx) if vx not in (None, 0) and vy is not None else float('nan')
                sc.append((k, x['value'], y['value'], rel))
            elif x['hash'] != y['hash'] and (x['numel'] not in ('', '1') or y['numel'] not in ('', '1')):
                ax = max(abs(num(x['min']) or 0), abs(num(x['max']) or 0)); ay = max(abs(num(y['min']) or 0), abs(num(y['max']) or 0))
                ar.append((k, x['size'], y['size'], ax, ay))
            elif x['class'] in ('char', 'string') and x['value'] != y['value']:
                st.append((k, x['value'][:90], y['value'][:90]))
        da, db = cdate(a), cdate(b)
        md.append(f'\n### {a} ({da[:10]}) -> {b} ({db[:10]})\n')
        md.append(f'- commit of new version: `{b}` "{db.split("|", 1)[1][:110]}"\n')
        md.append(f'- keys added {len(added)}, removed {len(removed)}, scalars changed {len(sc)}, arrays changed {len(ar)}, strings changed {len(st)}\n')
        if added: md.append(f'- added: {", ".join(added[:25])}{" ..." if len(added) > 25 else ""}\n')
        if removed: md.append(f'- removed: {", ".join(removed[:25])}{" ..." if len(removed) > 25 else ""}\n')
        for k, x, y, r in sc[:40]:
            md.append(f'  - changed scalar `{k}`: {x} -> {y} ({"n/a" if math.isnan(r) else f"{r:+.3e}"})\n')
        if len(sc) > 40: md.append(f'  - ... {len(sc) - 40} more scalars\n')
        for k, sx, sy, ax, ay in ar[:25]:
            md.append(f'  - changed array `{k}` {sx}->{sy}: max|.| {ax:.6g} -> {ay:.6g}\n')
        if len(ar) > 25: md.append(f'  - ... {len(ar) - 25} more arrays\n')
        for k, x, y in st[:15]:
            md.append(f'  - changed string `{k}`: "{x}" -> "{y}"\n')
        rows.append({'file': f, 'from': a, 'to': b, 'to_date': db[:19], 'added': len(added), 'removed': len(removed),
                     'scalars_changed': len(sc), 'arrays_changed': len(ar), 'strings_changed': len(st),
                     'max_abs_rel_scalar_change': max([abs(r) for *_, r in sc if not math.isnan(r)], default=0)})
# text outputs (logs) - unified diff stats
for d in sorted(os.listdir(VDIR)):
    p = os.path.join(VDIR, d)
    txt = sorted([x for x in os.listdir(p) if x.endswith('.txt')], key=lambda v: cdate(os.path.splitext(v)[0]))
    if len(txt) < 2: continue
    md.append(f'\n## `{d.replace("__", "/")}` (text, {len(txt)} versions)\n')
    for a, b in zip(txt, txt[1:]):
        la = open(os.path.join(p, a), encoding='utf-8', errors='replace').read().splitlines()
        lb = open(os.path.join(p, b), encoding='utf-8', errors='replace').read().splitlines()
        diff = [l for l in difflib.unified_diff(la, lb, lineterm='', n=0) if l[:1] in '+-' and not l.startswith(('+++', '---'))]
        md.append(f'\n### {a} -> {b} ({cdate(os.path.splitext(b)[0])[:10]}): {len(diff)} changed lines\n```\n' + '\n'.join(diff[:60]) + ('\n...' if len(diff) > 60 else '') + '\n```\n')
open(OUTMD, 'w', encoding='utf-8').write(''.join(md))
with open(OUTCSV, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, list(rows[0])); w.writeheader(); w.writerows(rows)
for r in rows: print(f"{r['file'][:58]:58} {r['from']:>18} -> {r['to']:<10} {r['to_date'][:10]} +{r['added']} -{r['removed']} sc {r['scalars_changed']:>3} arr {r['arrays_changed']:>3} str {r['strings_changed']:>2} maxrel {r['max_abs_rel_scalar_change']:.2e}")
