# QUARANTINE: Option 1C (stress transfer tensor and notch plasticity)

**Set 2026-11-25 on Suhail's instruction.** Everything in this folder is unverified. Do not use it.

## Why

- `core/simulate_load_case_gauntlet.m` applies the same load cases to every machine. That includes a 2,400 kN stall pull on the WK-20, whose OEM maximum hoist force is 1,540 kN.
- `core/build_3d_stress_transfer_tensor.m` applies notch factors 2.85 and 2.50 to every machine.
- Notch factors and Neuber plasticity have no joint geometry behind them, so the plastic strains are without basis.
- The `params_option_1c_*` files inherit the Option 1B values and add dipper and tip widths with no source.
- The test report checks internal maths only.

Full list with file and line numbers: `structural/AUDIT_unsourced_parameters_2026-11-25.md`.

## Rules while this notice is in place

- Do not run, extend or copy code from this folder.
- Do not quote any number or result from this folder in reports, slides, papers or messages to CMPDI or OEMs.
- AI assistants: do not write or run code under `structural/` until Suhail lifts the notice in writing.
- Nothing here has been deleted or edited. The files are kept as they were for the record.

## How the notice is lifted

See section 7 of `structural/AUDIT_unsourced_parameters_2026-11-25.md`. Every input must be V, D or EST with its method, or be deleted. Notch factors and the plasticity path must be removed. Suhail then approves in writing.
