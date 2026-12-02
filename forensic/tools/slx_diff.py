"""Phase 4: block-parameter diff of every committed version of each .slx (and ignored safety backups).
argv: ROOT BACKUP_DIR OUT_MD
Reads blobs with `git show` (read-only), unzips in memory, parses <Block> elements in every
systems/*.xml and the model-workspace / configset XML; key = system/BlockType/Name/SID : param.
"""
import io, os, re, subprocess, sys, zipfile, hashlib
import xml.etree.ElementTree as ET
ROOT, BK, OUT = sys.argv[1:4]
def git(*a, raw=False):
    r = subprocess.run(['git', '-C', ROOT, *a], capture_output=True).stdout
    return r if raw else r.decode('utf-8', 'replace')

def params(blob):
    d = {}
    try: z = zipfile.ZipFile(io.BytesIO(blob))
    except Exception as e: return {'__error__': str(e)}
    for n in z.namelist():
        if not n.endswith('.xml'): continue
        data = z.read(n)
        if n.startswith('simulink/systems/'):
            try: root = ET.fromstring(data)
            except ET.ParseError: continue
            for b in root.iter('Block'):
                key = f"{os.path.basename(n)}/{b.get('BlockType')}/{b.get('Name')}#{b.get('SID')}"
                for p in b.findall('P'):
                    d[f"{key} : {p.get('Name')}"] = (p.text or '').strip()[:200]
                for ip in b.iter('InstanceData'):
                    for p in ip.findall('P'):
                        d[f"{key} : inst.{p.get('Name')}"] = (p.text or '').strip()[:200]
        elif 'modelworkspace' in n.lower() or 'configset' in n.lower() or n.endswith('blockdiagram.xml'):
            try: root = ET.fromstring(data)
            except ET.ParseError: continue
            for p in root.iter('P'):
                nm = p.get('Name')
                if nm and nm.lower() in ('stoptime', 'reltol', 'abstol', 'solver', 'solvertype', 'fixedstep', 'maxstep', 'refine', 'outputtimes', 'refineoutputtimes', 'zerocrossctrl', 'solvername'):
                    d[f"{os.path.basename(n)} : {nm}"] = (p.text or '').strip()[:200]
        if 'modelworkspace' in n.lower():
            d[f'modelworkspace : sha1'] = hashlib.sha1(data).hexdigest()[:12]
    return d

models = [l for l in git('ls-tree', '-r', '--name-only', 'main').splitlines() if l.endswith('.slx') and re.match(r'M[1-6]/', l)]
md = ['# Phase 4: Simulink/Simscape model version diffs (block parameters)\n\n',
      'Own-path history only (no --follow). "+"/"-" = block parameter added/removed, "~" = value changed.\n']
summary = []
for m in models:
    shas = git('log', '--all', '--format=%h|%aI|%s', '--', m).splitlines()[::-1]
    md.append(f'\n## `{m}` ({len(shas)} committed versions)\n')
    prev, pname = None, None
    for s in shas:
        h, d, subj = s.split('|', 2)
        blob = git('show', f'{h}:{m}', raw=True)
        cur = params(blob)
        if prev is None:
            md.append(f'\n### {h} {d[:10]} (first) - {len(cur)} block parameters - "{subj[:90]}"\n')
        else:
            add = sorted(set(cur) - set(prev)); rem = sorted(set(prev) - set(cur))
            chg = sorted(k for k in set(cur) & set(prev) if cur[k] != prev[k])
            md.append(f'\n### {pname} -> {h} {d[:10]} "{subj[:90]}": +{len(add)} -{len(rem)} ~{len(chg)}\n')
            for k in chg[:40]: md.append(f'  - ~ `{k}`: `{prev[k][:70]}` -> `{cur[k][:70]}`\n')
            if len(chg) > 40: md.append(f'  - ... {len(chg) - 40} more changed\n')
            blocks_add = sorted({k.split(' : ')[0] for k in add}); blocks_rem = sorted({k.split(' : ')[0] for k in rem})
            for b in blocks_add[:20]: md.append(f'  - + block `{b}`\n')
            for b in blocks_rem[:20]: md.append(f'  - - block `{b}`\n')
            summary.append((m, pname, h, d[:10], len(add), len(rem), len(chg)))
        prev, pname = cur, h
# safety backups vs nearest committed model
md.append('\n## Ignored `_safety_backups/*.slx` compared with committed models\n')
pairs = {'M2_LoadInjection_HEAD_460d872.slx': ('M2/model/M2_LoadInjection.slx', '460d872'),
         'M2_LoadInjection_modified_20261109_backup.slx': ('M2/model/M2_LoadInjection.slx', 'main'),
         'ShovelSimulatorr2025b_M1C_before_adding_fc4.slx': ('M1/model/ShovelSimulatorr2025b_M1C.slx', 'main'),
         'ShovelSimulatorr2025b_M1C_before_wiring_fc4.slx': ('M1/model/ShovelSimulatorr2025b_M1C.slx', 'main')}
for f in sorted(os.listdir(BK)):
    if not f.endswith('.slx'): continue
    b = open(os.path.join(BK, f), 'rb').read()
    tgt, ref = pairs.get(f, (None, None))
    md.append(f'\n### `{f}` ({len(b)} bytes, sha256 {hashlib.sha256(b).hexdigest()[:16]})\n')
    if not tgt: continue
    A = params(git('show', f'{ref}:{tgt}', raw=True)); B = params(b)
    same = git('show', f'{ref}:{tgt}', raw=True) == b
    add = sorted(set(B) - set(A)); rem = sorted(set(A) - set(B)); chg = sorted(k for k in set(A) & set(B) if A[k] != B[k])
    md.append(f'- vs `{tgt}` @ {ref}: byte-identical={same}; backup has +{len(add)} -{len(rem)} ~{len(chg)} block parameters relative to it\n')
    for k in chg[:25]: md.append(f'  - ~ `{k}`: committed `{A[k][:60]}` / backup `{B[k][:60]}`\n')
    for k in sorted({k.split(" : ")[0] for k in add})[:10]: md.append(f'  - only in backup: block `{k}`\n')
    for k in sorted({k.split(" : ")[0] for k in rem})[:10]: md.append(f'  - only in committed: block `{k}`\n')
open(OUT, 'w', encoding='utf-8').write(''.join(md))
for r in summary: print(f'{r[0]:45} {r[1]} -> {r[2]} {r[3]}  +{r[4]} -{r[5]} ~{r[6]}')
