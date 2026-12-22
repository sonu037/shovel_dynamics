# Presentation copies of the M2 torque-driven models

These two models are for figures in papers and slides. **Runs and results use the originals.**

| Copy | Bail load | Made from | Blocks |
|---|---|---|---|
| `M2_TorqueDriven_Presentation_FxFy.slx` | horizontal and vertical | `M2/model/M2_TorqueDriven_Validation_Fx.slx` (MD5 `914cb8650740ae769e4fadf6e2493b35`, on branch `claude/project-thread-azacd6`) | 67 |
| `M2_TorqueDriven_Presentation_Fy.slx` | vertical only | `M2/model/M2_TorqueDriven_Validation.slx` (MD5 `902455804eb0efb7f6f341e74b52bc7b`) | 63 |

Each original is one flat canvas. Its copy holds the same blocks with the same settings, grouped
in 8 blocks: reference, PID and Coulomb friction for the saddle and for the crowd, the bail load,
and the shovel front end.

## Check against the originals

`check_console.txt`, MATLAB Online R2026b Update 2, 22 December 2026, 12:20 UTC. Both copies pass:

- every setting of every block is equal, except `IconShape` of the sum blocks (drawn as rectangles);
- every connection is equal, traced through the new block frames;
- 612 solver and model settings are equal;
- the 15 logged signals are bit-identical over 65 s, for motions E0 and E1. The Fy copy uses the run
  values of `run_MS02P08B_simscape.m`; the FxFy copy uses load XY of `run_MS02_HLOAD.m`.

The first version of the copy failed this check: the saddle angle and rate feedback were swapped.
The build script was corrected (`q3_dot` is output 1 of the shovel block), and both copies were built again.

## Figures

`M2/figures/presentation/M2_<load case>_<view>`: SVG and PDF (vector), PNG (600 dpi). The overview is
183 mm wide, a full two-column page.

## Make them again

```matlab
P = make_M2_presentation_model(outDir, 'FxFy');    % or 'Fy'
ok = check_M2_presentation_model(P);
export_M2_presentation_figures(P, figDir);
```

Then `python3 M2/scripts/convert_M2_presentation_figures.py <figDir> <chrome program>`. A new build has a
new MD5, because the file stores its save time.

| File | MD5 |
|---|---|
| `M2_TorqueDriven_Presentation_FxFy.slx` | `496af5d4579b2a7b568ed01ac780738c` |
| `M2_TorqueDriven_Presentation_Fy.slx` | `8c429e4057ddca1572a9822191b9482d` |
| `check_console.txt` | `fc536cf7bf2ab5d59714f68519f0923f` |
