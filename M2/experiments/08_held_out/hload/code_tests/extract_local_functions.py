# Code check of run_MS02_HLOAD.m (SPEC.md section 13). Copies each local function of the run script,
# unchanged, into its own file in ./fns of the CURRENT folder, so Octave can call it.
# Usage: python3 <repo>/M2/experiments/08_held_out/hload/code_tests/extract_local_functions.py <repo>
import os, re, sys
s = open(os.path.join(sys.argv[1], 'M2', 'scripts', 'run_MS02_HLOAD.m')).read()
os.makedirs('fns', exist_ok=True)
for part in re.split(r'(?m)^(?=function )', s)[1:]:
    name = re.match(r'function\s+(?:\[[^\]]*\]\s*=\s*|\w+\s*=\s*)?(\w+)', part).group(1)
    if name != 'run_MS02_HLOAD':
        open(os.path.join('fns', name + '.m'), 'w').write(part)
        print(name)
