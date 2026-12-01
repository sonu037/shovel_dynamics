# QUARANTINE: Machine C, P&H 4100XPC (closed-form and beam FE paths)

**Set 2026-11-25 on Suhail's instruction.** Everything in this folder is unverified. Do not use it.

## Why

- `00_design/params_machine_c_4100xpc.m` labels five notch factors (2.00 to 3.00) "Certified" and cites pages that contain no notch factor.
- It also cites XS-4222 p. 4 and XS-3923-1 pp. 1-2 for boom and handle sections, rope angles, stall forces and dipper dimensions that those pages do not print.
- It uses 9'-5" (the foot-end height) as the mid-span depth, puts the shipper shaft at mid-span, and doubles the hoist power.
- `path2_fea/kt_notch_scaling_c.m` uses those notch factors.
- The two OEM PDFs in `00_design/` are source documents and are not affected.

Full list with file and line numbers: `structural/AUDIT_unsourced_parameters_2026-11-25.md`.

## Rules while this notice is in place

- Do not run, extend or copy code from this folder.
- Do not quote any number or result from this folder in reports, slides, papers or messages to CMPDI or OEMs.
- AI assistants: do not write or run code under `structural/` until Suhail lifts the notice in writing.
- Nothing here has been deleted or edited. The files are kept as they were for the record.

## How the notice is lifted

See section 7 of `structural/AUDIT_unsourced_parameters_2026-11-25.md`. Every input must be V, D or EST with its method, or be deleted. Notch factors and the plasticity path must be removed. Suhail then approves in writing.
