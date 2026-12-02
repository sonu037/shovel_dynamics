"""Phase 3: provenance matrix for every CURRENT (main) M2..M6 result archive.
argv: ROOT FLAT_CSV HEADERS_TXT OUT_CSV
Chain columns: archive -> writer (MAT header) + real creation time -> embedded provenance fields ->
candidate producing script(s) at main (scripts that contain the archive basename AND a save/savemat) ->
model / parameter / solver fields stored in the archive -> claims.md lines (main) citing it.
'candidate' = name match + write call; it is NOT proof of execution (see report).
"""
import csv, re, subprocess, sys, os
from collections import defaultdict
ROOT, FLAT, HDR, OUT = sys.argv[1:5]
def git(*a): return subprocess.run(['git', '-C', ROOT, *a], capture_output=True).stdout.decode('utf-8', 'replace')
main_files = git('ls-tree', '-r', '--name-only', 'main').splitlines()
mats = [p for p in main_files if p.endswith('.mat') and re.match(r'M[2-6]/', p)]
code = {p: git('show', f'main:{p}') for p in main_files if p.endswith(('.m', '.py')) and not p.startswith(('verification/', 'papers'))}
claims = git('show', 'main:claims.md').splitlines()
hdr = {}
for l in open(HDR, encoding='utf-8', errors='replace'):
    v, f, h = [x.strip() for x in l.split('|', 2)]
    hdr[(f, v)] = h
def last_commit(p): return git('log', '-1', '--format=%h', 'main', '--', p).strip()
flat = defaultdict(dict)
for r in csv.DictReader(open(FLAT, encoding='utf-8')):
    flat[(r['file'], r['version'])][r['key']] = r['value']
PROV = re.compile(r'(commit|dirty|stamp|timestamp|\.date$|model|md5|script|reltol|abstol|solver|seed|rng|matlab|host|smoke|spec)', re.I)
PAR = re.compile(r'\.(P|PA|PB|params|truth|mismatch|T|p)\.(Md|M_d|m|Izz|I_zz|c|fv3|f_v3|fc3|fv4|fc4|eps\w*|x_ref)$')
rows = []
for p in mats:
    key = p[:-4].replace('/', '__'); v = last_commit(p)
    leaves = flat.get((key, v), {})
    base = os.path.basename(p); stem = os.path.splitext(base)[0]
    stem_re = re.escape(stem.split('_2026')[0]) if '_2026' in stem else re.escape(stem)
    producers = []
    for s, txt in code.items():
        body = '\n'.join(l for l in txt.splitlines() if not l.lstrip().startswith(('%', '#')))
        if re.search(stem_re, body) and re.search(r'\b(save|savemat)\s*\(', body):
            producers.append(s)
    readers = [s for s, txt in code.items() if s not in producers and stem in txt]
    prov = {k: val for k, val in leaves.items() if PROV.search(k) and val}
    pars = {k: val for k, val in leaves.items() if PAR.search(k) and val}
    cites = [str(i) for i, l in enumerate(claims, 1) if base in l or stem in l]
    rows.append({'archive': p, 'archive_commit': v, 'writer_and_real_ctime': hdr.get((p, v), 'not read'),
                 'embedded_provenance': '; '.join(f'{k}={val[:60]}' for k, val in list(prov.items())[:12]) or 'NONE',
                 'candidate_producer_scripts_at_main': '; '.join(producers) or 'NONE FOUND',
                 'other_scripts_reading_it': '; '.join(readers[:6]),
                 'parameters_stored': '; '.join(f'{k}={val}' for k, val in list(pars.items())[:14]) or 'none stored',
                 'claims_lines_main': ','.join(cites)})
with open(OUT, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, list(rows[0])); w.writeheader(); w.writerows(rows)
for r in rows:
    print(f"{r['archive'][:66]:66} {r['archive_commit']} | W: {r['writer_and_real_ctime'][:60]} | P: {r['candidate_producer_scripts_at_main'][:70]} | prov: {r['embedded_provenance'][:90]} | claims {r['claims_lines_main']}")
