# Second route for finding 2 of AUDIT.md, with the PROJECT's own model code (known_weight_model.py) and the saved Simscape
# signals: only the place of the sheave point is changed. The last column applies the locked rule of the plan (function answer()
# of compare_with_predictions.py); its shares of random shovels are read from diagnostics_output.txt, part 7. DIAGNOSTIC: made after the run, not planned, not quotable.
# Usage, from the repository root:  python -I M2/audit/known_weight_test_audit_2026-12-23/confirm_with_project_code.py
import math
import os
import re
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
TEST = os.path.join(HERE, '..', '..', 'experiments', '10_known_weight_test')
sys.path.insert(0, TEST)
import compare_with_predictions as c   # noqa: E402
k, g, plan = c.k, c.g, c.audited   # plan: reader of the saved signals

raw = plan.read_runs(os.path.join(TEST, 'results'))
O = {r[-1]: plan.as_model(r, raw[r]) for r in raw if r.startswith('geometry_only')}
shares = {(float(a), int(b)): (int(m), int(n)) for a, b, n, m in re.findall(r'^ +([\d.]+) radius, +(\d+) deg: weight right +(\d+), of these force wrong +(\d+)', open(os.path.join(HERE, 'diagnostics_output.txt')).read(), re.M)}
P = g.L1; x0, y0 = g.sheave(P)
print('sheave point (share of the radius from the centre, angle above horizontal); known weight on the check motion [kg]; empty dipper [kg]; force error with the empty dipper and in run 7 [kN]; answer by the rule')
for share, angle in ((0, 0), (.5, 60), (1, 90), (1, 75), (1, 60), (1, 45), (1, 30), (1, 0)):
    x, y = x0 + share*P['Rs']*math.cos(math.radians(angle)), y0 + share*P['Rs']*math.sin(math.radians(angle))
    f = k.fit(O['1'], O['2'], {**k.FIELD, 'LBS': math.hypot(x, y), 'boom': math.atan2(y, x)})
    kg, empty, F = k.weigh(O['4'], f), k.weigh(O['3'], f), k.length(k.force_error(O['7'], f)); m, n = shares[(share, angle)]
    rule = c.answer(abs(kg - k.KNOWN) <= c.WEIGHT_RIGHT and abs(empty) <= c.WEIGHT_RIGHT, F > c.FORCE_WRONG, c.interval(m, n))
    print(f"  {share:3.1f} {angle:3d}   {kg:7.0f} {empty:5.0f}   {k.length(k.force_error(O['3'], f)):5.1f} {F:5.1f}   {m} of {n}: {rule}")
