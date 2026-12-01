# QUARANTINE: Option 1B (Craig-Bampton boom model)

**Set 2026-11-25 on Suhail's instruction.** Everything in this folder is unverified. Do not use it.

## Why

- `machine_c_4100xpc/params_option_1b_machine_c.m`:
  - cites XS-4222 p. 4 for section depth, flange width, plate thickness and inertias that the page does not print;
  - models the boom as twin girders 4.24 m apart, but the drawing shows a single box with a forked foot;
  - puts the shipper shaft at mid-span (the drawings put it about 5.3 m from the foot pin);
  - doubles the hoist power.
- `machine_b_wk20/params_option_1b_machine_b.m`:
  - uses a 20.5 m boom citing the TZ spec sheet, which gives 15.50 m;
  - shares the drum angle, shear factors and plate thickness with the 4100XPC file.
- `core/`:
  - hard-codes 4100XPC values (hub inertias, mid-span shipper shaft, fallback section values and notch factors) for every machine.
- The test report checks internal maths only; it cannot detect wrong or borrowed inputs.

Full list with file and line numbers: `structural/AUDIT_unsourced_parameters_2026-11-25.md`.

## Rules while this notice is in place

- Do not run, extend or copy code from this folder.
- Do not quote any number or result from this folder in reports, slides, papers or messages to CMPDI or OEMs.
- AI assistants: do not write or run code under `structural/` until Suhail lifts the notice in writing.
- Nothing here has been deleted or edited. The files are kept as they were for the record.

## How the notice is lifted

See section 7 of `structural/AUDIT_unsourced_parameters_2026-11-25.md`. Every input must be V, D or EST with its method, or be deleted. Notch factors and the plasticity path must be removed. Suhail then approves in writing.
