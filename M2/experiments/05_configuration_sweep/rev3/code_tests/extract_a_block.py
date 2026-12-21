#!/usr/bin/env python3
"""Cut the acceptance (a) block and its helper functions out of the rev3 script and out of the
committed P05 script, so Octave can run exactly that text (code_tests/README.md).

    python3 -I extract_a_block.py REV3_SCRIPT COMMITTED_SCRIPT OUTDIR
writes a_block.m (rev3), a_block_committed.m (15d918e, up to its STOP message) and a_funcs.m.
"""
import re
import sys
from pathlib import Path

rev3, committed, out = Path(sys.argv[1]).read_text(), Path(sys.argv[2]).read_text(), Path(sys.argv[3])
START = "        % ---- (a) read-back and control"
END = "        fprintf('   (a) -> %s\\n', local_pf(ACC.a.pass));\n"
STOP = "                     '   Spot checks are not run.\\n']);\n        end\n"


def cut(t, with_stop):
    s = t.index(START)
    e = t.index(END) + len(END)
    if with_stop:
        e = t.index(STOP, e) + len(STOP)
    return t[s:e]


funcs = []
for name in ("local_compare", "local_tf", "local_pf"):
    m = re.search(r"^function (?:[^\n=]*=\s*)?%s\(.*?(?=^function |\Z)" % name, rev3, flags=re.S | re.M)
    funcs.append(m.group(0).rstrip() + "\n")
(out / "a_block.m").write_text(cut(rev3, False))
(out / "a_block_committed.m").write_text(cut(committed, True))
(out / "a_funcs.m").write_text("1;\n" + "\n".join(funcs))
print("wrote a_block.m, a_block_committed.m, a_funcs.m in", out)
