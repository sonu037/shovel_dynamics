"""Phase 8 run E08: generate patched COPIES of M4/scripts/run_MS04P06_HeldOutValidation.py (202ce39)
for the 0.994 -> 0.753 cause separation. NOT YET EXECUTED. Never edits the repository.

usage: python -I make_p06_variants.py <sandbox_root> <out_folder>
Factors applied only inside the Machine B ('PB') parameter block:
  B = Machine B dynamic set: 'py' (Izz 310000, c -1.35, fv3 4200) vs 'file' (305000, -1.32, 4100,
      = shovel_params_wk20.m and the MATLAB P06 script)
  E = Machine B Coulomb eps: 1e-4 (py) vs 3e-4 (file / 2053bd1 archive)
Every variant redirects its outputs to <out_folder>/<variant>/ instead of the repository tree.
Each substitution must match exactly once, otherwise nothing is written.
"""
import itertools, pathlib, re, sys
root, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
src = (root / 'M4' / 'scripts' / 'run_MS04P06_HeldOutValidation.py').read_text(encoding='utf-8')
i0 = src.index("'name': 'Machine B (TZ WK-20)'")
i1 = src.index('}', i0)
head, block, tail = src[:i0], src[i0:i1], src[i1:]

def sub_once(text, old, new):
    n = text.count(old)
    if n != 1:
        raise SystemExit(f'pattern {old!r} found {n} times in the PB block; refusing to write')
    return text.replace(old, new)

B = {'py': {}, 'file': {"'Izz': 310000.0": "'Izz': 305000.0", "'c': -1.3500": "'c': -1.3200", "'fv3': 4200.0": "'fv3': 4100.0"}}
E = {'1e-4': {}, '3e-4': {"'eps3': 1e-4": "'eps3': 3e-4", "'eps4': 1e-4": "'eps4': 3e-4"}}
out.mkdir(parents=True, exist_ok=False)
for (bk, bsub), (ek, esub) in itertools.product(B.items(), E.items()):
    blk = block
    for o, n in {**bsub, **esub}.items():
        blk = sub_once(blk, o, n)
    name = f'B-{bk}_eps-{ek}'
    vdir = out / name
    vdir.mkdir()
    code = head + blk + tail
    # redirect outputs: the script writes to REPO_ROOT / 'M4' / 'experiments' / '06_heldout'
    n_out = code.count("out_dir = REPO_ROOT / 'M4' / 'experiments' / '06_heldout'")
    if n_out != 1:
        raise SystemExit('output-dir pattern not unique; refusing to write')
    code = code.replace("out_dir = REPO_ROOT / 'M4' / 'experiments' / '06_heldout'", f"out_dir = pathlib.Path(r'{vdir}')")
    if 'import pathlib' not in code:
        code = 'import pathlib\n' + code
    # the script resolves REPO_ROOT from __file__; pin it to the sandbox so inputs resolve there
    code = re.sub(r"^(ROOT|REPO_ROOT)\s*=\s*Path\(__file__\)\.resolve\(\)\.parent\.parent\.parent",
                  lambda m: f"{m.group(1)} = Path(r'{root}')", code, flags=re.M)
    (vdir / 'run_MS04P06_variant.py').write_text(code, encoding='utf-8')
    (vdir / 'variant.txt').write_text(f'B={bk}\neps={ek}\nsubstitutions={ {**bsub, **esub} }\n', encoding='utf-8')
    print('wrote', vdir)
