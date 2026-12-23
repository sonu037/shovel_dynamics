# Audit of the known-weight test: files, lock and every number that comes from the table of random shovels.
# Imports nothing from the project. The force and weight numbers of the 16 Simscape runs were recomputed with separate
# code before (check_numbers_with_separate_code.py, Part 1); here only their files are checked.
# Usage, from the repository root:  python -I M2/audit/known_weight_test_audit_2026-12-23/recompute_from_table_and_files.py
import csv
import hashlib
import os
import re
import numpy as np
from scipy.stats import beta, rankdata
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
TEST = os.path.join(ROOT, 'M2', 'experiments', '10_known_weight_test'); RESULTS = os.path.join(TEST, 'results')
KNOWN, WEIGHT = 8420.0, 8420*9.80665/1e3
md5 = lambda f: hashlib.md5(open(f, 'rb').read()).hexdigest()

print('A. Files')
log = open(os.path.join(RESULTS, 'run_log.txt')).read()
runs = re.findall(r'^([0-9a-f]{32})  (run_\S+\.mat)$', log, re.M)
print(f'  signal files listed in the log: {len(runs)}, MD5 equal: {sum(md5(os.path.join(RESULTS, f)) == m for m, f in runs)}')
lock = re.findall(r'([0-9a-f]{32})  (\S+)', open(os.path.join(TEST, 'locked_files_md5.txt')).read())
print(f'  locked files: {len(lock)}, unchanged: {sum(md5(os.path.join(ROOT, f)) == m for m, f in lock)}')
print(f'  words FAIL in the run log: {log.count("FAIL")};  first line: {log.splitlines()[0]}')

R = list(csv.DictReader(open(os.path.join(RESULTS, 'random_shovels.csv'))))
low, high = lambda k, n: beta.ppf(.025, k, n - k + 1) if k else 0.0, lambda k, n: beta.ppf(.975, k + 1, n - k) if k < n else 1.0
def rank(x, y): a, b = rankdata(x), rankdata(y); return np.corrcoef(a, b)[0, 1]
def interval(x, y, r=np.random.default_rng(7)):
    z = [rank(x[i], y[i]) for i in (r.integers(0, len(x), len(x)) for _ in range(4000))]; return np.percentile(z, (2.5, 97.5))
def above(x, y):
    """Chance that a shovel with a wrong force gets a higher value than one with a right force."""
    a, b = x[y], x[~y]; return ((a[:, None] > b[None]) + .5*(a[:, None] == b[None])).mean() if len(a) and len(b) else np.nan

print(f'\nB. Random shovels: {len(R)} rows, usable {sum(r["usable"] == "1" for r in R)}')
for d, layer in (('0', 'geometry only'), ('1', 'with drives')):
    for t, form in (('rasuli', 'sheave point at the centre ("Rasuli\'s own form")'), ('point', 'sheave point at the outer edge'), ('balanced', 'balanced equations')):
        c = lambda n: np.array([float(r[f'{t}_{n}']) for r in R if r['drives'] == d])
        off, empty, F, F3, two = abs(c('kg_4') - KNOWN), abs(c('kg_3')), c('force_7'), c('force_3'), abs(c('mean_vertical_kg_4') - c('kg_4'))
        right, wrong, flag = (off <= .02*KNOWN) & (empty <= .02*KNOWN), F > .1*WEIGHT, F3 > .1*WEIGHT
        n, k = right.sum(), (right & wrong).sum(); net = abs(c('kg_4') - c('kg_3') - KNOWN) <= .02*KNOWN
        print(f'\n {layer}, {form}')
        print(f'   weight right {n} of 400 ({100*low(n, 400):.0f} to {100*high(n, 400):.0f} %); of these force wrong {k}' + (f' = {100*k/n:.1f} % ({100*low(k, n):.1f} to {100*high(k, n):.1f} %), above 20 % {(F[right] > .2*WEIGHT).sum()}, middle error {np.median(F[right]):.1f} kN' if n else ''))
        print(f'   force wrong among the shovels whose weight is NOT right: {100*wrong[~right].mean():.1f} %; among all: {100*wrong.mean():.1f} %')
        print(f'   weight minus empty reading right: {net.sum()}, of these force wrong {(net & wrong).sum()}')
        i, j = interval(F3, F), interval(off, F)
        print(f'   rank correlation with the force error: empty-dipper force {rank(F3, F):+.2f} ({i[0]:+.2f} to {i[1]:+.2f}), weight error {rank(off, F):+.2f} ({j[0]:+.2f} to {j[1]:+.2f}), gap between two ways of weighing {rank(two, F):+.2f}')
        print(f'   wrong forces found: empty-dipper check {(flag & wrong).sum()} of {wrong.sum()} (false alarms {(flag & ~wrong).sum()} of {(~wrong).sum()}), weight check {(~right & wrong).sum()} (false alarms {(~right & ~wrong).sum()})')
        print(f'   chance of ranking a wrong shovel above a right one: weight {above(np.maximum(off, empty), wrong):.2f}, empty-dipper force {above(F3, wrong):.2f}')
        rule = c('unexplained')*KNOWN
        print(f'   square rule on the calibration data {np.median(rule):.0f} kg (middle), weight error on the check motion {np.median(off):.0f} kg; rank correlation of the two {rank(rule, off):+.2f}')
print('\nC. Other limits, geometry only: weight right; share of these with a force error above 5, 10, 20, 30, 50 % of the known weight')
for t in ('rasuli', 'point'):
    c = lambda n: np.array([float(r[f'{t}_{n}']) for r in R if r['drives'] == '0'])
    for w in (.01, .02, .03, .05, 9):
        k = (abs(c('kg_4') - KNOWN) <= w*KNOWN) & (abs(c('kg_3')) <= w*KNOWN)
        print(f'  {"centre" if t == "rasuli" else "outer edge":10s} ' + (f'{w:4.0%}' if w < 9 else ' all') + f'  {k.sum():3d}   ' + ' '.join(f'{100*(c("force_7")[k] > f*WEIGHT).mean():5.1f}' for f in (.05, .1, .2, .3, .5)))
