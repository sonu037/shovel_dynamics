"""Phase 2 forensic Git history (READ-ONLY on the original checkout).

argv: ROOT OUTDIR INVENTORY_CSV
For every relevant tracked file: all commits that touched it (git log --follow, all refs),
author/committer dates, message, per-commit classification of the diff, restorations
(a later commit returning the file to an earlier blob = de-facto revert) and per-file patches.
Counts are RECORDED GIT MODIFICATIONS ONLY: saves between commits are not recoverable.
"""
import csv, os, re, subprocess, sys, json
from collections import defaultdict

ROOT, OUT, INV = sys.argv[1:4]
os.makedirs(os.path.join(OUT, 'diffs'), exist_ok=True)

def git(*a, text=True):
    r = subprocess.run(['git', '-C', ROOT, *a], capture_output=True)
    return r.stdout.decode('utf-8', 'replace') if text else r.stdout

inv = list(csv.DictReader(open(INV, encoding='utf-8')))
SKIP = ('papers/', 'papers_library/', 'study_notebook/', 'meetings/', 'reference/', 'assets/', 'verification/e2e/results/')
rel = [r for r in inv if r['git_tracked'] == 'yes' and not r['path'].startswith(SKIP)
       and not r['path'].endswith(('.gitkeep', '.png', '.pdf', '.fig', '.docx', '.pptx', '.html', '.svg', '.jpg'))]

COMMENT = {'.m': ('%',), '.py': ('#',), '.ps1': ('#',)}

def classify(path, sha):
    ext = os.path.splitext(path)[1]
    num = git('show', '--numstat', '--format=', sha, '--', path).strip()
    if num.startswith('-\t-'):
        return 'binary', 0, 0
    patch = git('show', '-U0', '--format=', sha, '--', path)
    add = [l[1:] for l in patch.splitlines() if l.startswith('+') and not l.startswith('+++')]
    rem = [l[1:] for l in patch.splitlines() if l.startswith('-') and not l.startswith('---')]
    if ext in COMMENT:
        def code(ls):
            return [l.strip() for l in ls if l.strip() and not l.strip().startswith(COMMENT[ext])]
        ca, cr = code(add), code(rem)
        # docstring-only edits in python are not detected as comments; treat as code (conservative)
        if not ca and not cr:
            kind = 'comment/whitespace only'
        elif sorted(ca) == sorted(cr):
            kind = 'code lines moved/reordered (same set)'
        else:
            kind = 'CODE'
        return kind, len(add), len(rem)
    if ext in ('.md', '.txt', '.json', '.csv', '.tex', '.bib'):
        return 'text', len(add), len(rem)
    return 'other', len(add), len(rem)

rows, per_file = [], []
for r in rel:
    p = r['path']
    log = git('log', '--all', '--follow', '--format=@@%H|%P|%an|%aI|%cI|%s', '--name-status', '--', p)
    commits, cur = [], None
    for line in log.splitlines():
        if line.startswith('@@'):
            h, par, an, ad, cd, s = line[2:].split('|', 5)
            cur = {'sha': h, 'parents': par, 'author': an, 'adate': ad, 'cdate': cd, 'subject': s, 'status': '', 'path_then': p}
            commits.append(cur)
        elif line.strip() and cur is not None:
            parts = line.split('\t')
            cur['status'] = parts[0]
            cur['path_then'] = parts[-1]
    commits.reverse()  # chronological (graph order)
    blobs, seen = [], {}
    for i, c in enumerate(commits):
        blob = git('rev-parse', f"{c['sha']}:{c['path_then']}").strip() if not c['status'].startswith('D') else 'DELETED'
        if blob.startswith('fatal') or not blob:
            blob = 'UNKNOWN'
        if c['status'].startswith('D'):
            kind, na, nr = 'deleted', 0, 0
        elif blobs and blob == blobs[-1]:
            kind, na, nr = 'NO CONTENT CHANGE (rename/move)', 0, 0
        else:
            kind, na, nr = classify(c['path_then'], c['sha'])
        restored = ''
        if blob in seen and i > 0 and blobs and blob != blobs[-1]:
            restored = f'restores blob of {seen[blob][:7]}'
        seen.setdefault(blob, c['sha'])
        blobs.append(blob)
        on_main = git('merge-base', '--is-ancestor', c['sha'], 'main') == '' and subprocess.run(['git', '-C', ROOT, 'merge-base', '--is-ancestor', c['sha'], 'main']).returncode == 0
        rows.append({'path': p, 'n': i + 1, 'sha': c['sha'][:7], 'author_date': c['adate'], 'commit_date': c['cdate'],
                     'author': c['author'], 'git_status': c['status'], 'path_at_commit': c['path_then'], 'change_class': kind,
                     'lines_added': na, 'lines_removed': nr, 'restoration': restored,
                     'revert_msg': 'yes' if c['subject'].lower().startswith('revert') else '', 'on_main': 'yes' if on_main else 'NO',
                     'blob': blob[:10], 'own_path': 'yes' if c['path_then'] == p else 'ANCESTOR/OTHER PATH', 'subject': c['subject'][:160]})
    head_blob = git('rev-parse', f'HEAD:{p}').strip()
    used = [b for b in blobs]
    per_file.append({'path': p, 'milestone': r['milestone'], 'type': r['type'], 'n_commits': len(commits),
                     'n_code_commits': sum(1 for x in rows if x['path'] == p and x['change_class'] in ('CODE', 'binary')),
                     'n_commits_own_path': sum(1 for x in rows if x['path'] == p and x['own_path'] == 'yes'),
                     'n_content_changes_own_path': sum(1 for x in rows if x['path'] == p and x['own_path'] == 'yes' and x['change_class'] in ('CODE', 'binary', 'text', 'other', 'code lines moved/reordered (same set)')),
                     'n_moves': sum(1 for x in rows if x['path'] == p and x['change_class'].startswith('NO CONTENT')),
                     'n_comment_only': sum(1 for x in rows if x['path'] == p and x['change_class'].startswith('comment')),
                     'first_commit': commits[0]['sha'][:7] if commits else '', 'first_date': commits[0]['adate'] if commits else '',
                     'last_commit': commits[-1]['sha'][:7] if commits else '', 'last_date': commits[-1]['adate'] if commits else '',
                     'distinct_versions': len(set(blobs)), 'restorations': sum(1 for x in rows if x['path'] == p and x['restoration']),
                     'renamed_from': ';'.join(sorted({c['path_then'] for c in commits} - {p}))})
    with open(os.path.join(OUT, 'diffs', p.replace('/', '__') + '.patch'), 'w', encoding='utf-8') as f:
        f.write(git('log', '--all', '--follow', '-p', '--stat', '--format=%n==== %H%nAuthor: %an%nAuthorDate: %aI%nCommitDate: %cI%n%n    %s%n', '--', p))

with open(os.path.join(OUT, 'phase2_commit_table.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, list(rows[0].keys())); w.writeheader(); w.writerows(rows)
with open(os.path.join(OUT, 'phase2_per_file_summary.csv'), 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, list(per_file[0].keys())); w.writeheader(); w.writerows(per_file)

# commit-level overview (all commits in all refs)
allc = git('log', '--all', '--format=%H|%P|%an|%aI|%cI|%s').splitlines()
dates = [(l.split('|')[3], l.split('|')[4], l.split('|')[0][:7]) for l in allc]
skew = [d for d in dates if d[0][:10] != d[1][:10]]
json.dump({'files_audited': len(per_file), 'commit_rows': len(rows), 'all_commits_all_refs': len(allc),
           'author_vs_commit_date_differ_by_day': [f'{c} author {a} commit {b}' for a, b, c in skew]},
          open(os.path.join(OUT, 'phase2_summary.json'), 'w'), indent=1)
print(open(os.path.join(OUT, 'phase2_summary.json')).read())
