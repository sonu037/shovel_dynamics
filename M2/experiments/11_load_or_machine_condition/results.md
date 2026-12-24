# Load or machine condition: results

**Question.** Can a rope shovel notice its own wear, instead of reading the wear as digging force?

**Answers by the rules fixed before the run**

1. **While digging, from the two drive forces alone:** no. A worn shovel and a healthy shovel with another load give the same signals
   (0.9 and 0.6 kN apart), although their true loads differ by 34.5 kN.
2. **With an empty dipper, before the wear spoils the load reading: the answer does not count.** Too many healthy shovels gave
   a false alarm: 32 of 400, with an upper end of 11.1 %. The plan allows at most 10 %. All five changes were found in time among
   the random shovels, but by our own rule this may not be called a "yes".
   *[Audit note 2026-12-24, finding 1: four of five. The hoist loss is at the limit of 10 %, because its cost was calculated with the force of the healthy drive.]*
3. **Does correcting the load help?** Yes for a hoist loss from +3 points, a crowd loss from +8 points and stuck rock from 2.5 t.
   No for the two frictions, at every tested size.
   *[Audit note 2026-12-24, finding 2: answer 3 is withdrawn. The formula counts a real daily change of the shovel as an error of the correction.]*

**Status since 24 December 2026, 12:50 UTC: Audited with limits. Quote only what section 5 of the audit allows (`M2/audit/load_or_machine_condition_audit_2026-12-24/AUDIT.md`).** The corrections are
dated notes in italics; nothing was deleted, and no locked file was changed.

Status before the audit: Recorded. Plan: `test_plan.md`, approved and locked on
24 Dec 2026 (commit `c00d1bb`). The random shovels ran once. The 14 Simscape cases ran twice: the files of the first run were lost
by a mistake of Claude before anybody read an answer from them, and Suhail approved one repeat (`run_record.md`). Judged by the
locked script `compare_with_predictions.py`; its full output is `comparison_output.txt`.

This is a simulation. The sizes of wear, the drive losses and the healthy day-to-day change are assumptions, not measurements.

## 1. Did the machine and the code work?

All 100 checks pass, so the results may be read.

| Check | Limit | Worst case |
| --- | --- | --- |
| Rope: drum travel; direction of the pull | 0.1 mm; 0.001° | 1.4e-10 mm; 4.7e-7° |
| Energy balance | 1e-4 of the swing of stored energy | 4.8e-7 |
| Rope always pulls; bail distance inside its travel | above 0 kN; 5.89 to 10.79 m | 322 kN; 8.50 to 10.00 m |
| Load applied by Simscape against the load table | 1 N | 5e-9 N |
| Simscape against Python: handle angle; handle position; rope force | 0.001°; 0.1 mm; 50 N | 3.5e-6°; 3.5e-5 mm; 1.7 N |
| Load error of a model that knows every true value | 0.05 kN | 0.0005 kN |
| Random shovels that could not be used | 5 % | 0 of 3,600 |

The two healthy check motions (runs 1 and 2) repeat two runs of the known-weight test. All their saved signals are equal to the last digit.

## 2. While digging: the twin

![Hoist force and true load of the two shovels](results/figure_1_same_signals_different_loads.png)

| | Run 9 against run 14 (RMS) | Limit | Predicted |
| --- | --- | --- | --- |
| Hoist force | 0.93 kN apart | at most 2 kN | 0.9 kN |
| Crowd force | 0.63 kN apart | at most 2 kN | 0.6 kN |
| True load, whole run | 34.5 kN apart | more than 20 kN | 34.5 kN |
| True load, while digging | 48.3 kN apart | none | 48.3 kN |

- Run 9 has a hoist drive that loses 13 %. Run 14 is healthy (7 %) and carries another load.
- So no calculation that uses only these two signals can say which of the two shovels is worn, unless it assumes something about
  the load.
- The twin needs a load of about 18 kN (at most 27 kN) while the dipper hangs free. In reality that load is zero. This is why a motion with nothing at
  the dipper can give the wear away.

## 3. Empty dipper in Simscape: one shovel, five changes

The wear is read from the second check motion and compared with the first one, without noise. "Load error" is the RMS error while digging.

| Change | Named rightly | Size read (true) | Load error, not corrected | Corrected |
| --- | --- | --- | --- | --- |
| None | yes, healthy | 0 | 0.0 kN | 0.0 kN |
| Hoist loss | yes | 6.0 (6) points | **48.3 kN** | 0.0 kN |
| Crowd loss | yes | 8.0 (8) points | 21.6 kN | 0.0 kN |
| Saddle friction | yes | 40 (40) kN m | 3.5 kN | 0.0 kN |
| Slide friction | yes | 10 (10) kN | 10.0 kN | 0.0 kN |
| Stuck rock | yes | 2.0 (2) t | 17.1 kN | 0.0 kN |

The model used here knows the true geometry. The same runs read with a wrong place of the rope wheel:

| Rope wheel as a point | Named rightly | Load error of the healthy shovel | With a worn hoist drive | Corrected |
| --- | --- | --- | --- | --- |
| At its outer edge | 5 of 5 | 20.7 kN | 38.1 kN | 19.5 kN |
| As drawn in figure 43 of the thesis | 5 of 5 | 17.2 kN | 44.1 kN | 16.3 kN |
| At its centre | 4 of 5, saddle friction missed | 64.2 kN | 83.9 kN | 63.5 kN |

- A wrong geometry spoils the load much more than it spoils the naming of a change.
- The correction removes the wear, not the error of the geometry.
- All nine rows of predictions of Part A hold.

## 4. Random shovels: 400 per case

Random numbers from the minute of the approval (202612240502). Nine cases, 3,600 different shovels, all usable.

![Smallest change that is found if healthy friction varies by 10 or by 20 %, and what it costs](results/figure_2_smallest_change_found.png)

Main case. "Found" is the smallest size that is named rightly in at least 90 % of the shovels (lower end of the 95 % interval).
"Cost" is the load error that this size causes, in percent of the largest digging force. The limit is 10 %.

| Change | Found from | Named rightly | Cost | In the trial before the approval |
| --- | --- | --- | --- | --- |
| Hoist loss | +5 points | 94 % (91 to 96) | **9.5 %** | the same, 9.5 % |
| Crowd loss | +8 points | 96 % (93 to 97) | 5.3 % | the same, 5.3 % |
| Saddle friction | +40 kN m | 94 % (92 to 96) | 0.9 % | the same, 0.9 % |
| Slide friction | +5 kN | 98 % (96 to 99) | 1.3 % | the same, 1.2 % |
| Stuck rock | 2 t | 97 % (95 to 98) | 4.2 % | the same, 4.2 % |

*[Audit note 2026-12-24, findings 1 and 6: the cost of the hoist and the crowd loss, here and in the table of the eight other cases, is too low by about 6 to 8 % of its value. The cost is
a middle value: half of the shovels pay more.]*

### The false alarms

![Share of healthy shovels with a false alarm in nine cases](results/figure_3_false_alarms.png)

- Main case: 32 of 400 healthy shovels, 8.0 % (5.7 to 11.1). The rule needs an upper end of at most 10 %, which means at most
  28 of 400. So the main case fails its own condition.
- The alarm limits were set before the lock on 1,000 healthy shovels, for 5 % false alarms. Nothing was changed afterwards.

### The eight other cases

| Case | False alarms, upper end | Hoist loss | Crowd loss | Saddle | Slide | Rock |
| --- | --- | --- | --- | --- | --- | --- |
| Main case | 32, **11.1 %** | 5 points, 9.5 % | 8 points, 5.3 % | 40 kN m, 0.9 % | 5 kN, 1.3 % | 2 t, 4.2 % |
| Rope wheel as a point at its centre | 29, **10.2 %** | 5 points, 9.5 % | 10 points, 6.7 % | 60 kN m, 1.3 % | 5 kN, 1.3 % | 2.5 t, 5.4 % |
| Point as drawn in figure 43 of the thesis | 19, 7.3 % | 5 points, 9.4 % | 8 points, 5.3 % | 40 kN m, 0.9 % | 5 kN, 1.3 % | 2 t, 4.2 % |
| Point at the outer edge | 16, 6.4 % | 5 points, 9.0 % | 8 points, 5.2 % | 40 kN m, 0.8 % | 5 kN, 1.2 % | 2 t, 4.1 % |
| Healthy friction varies by 20 % | 27, 9.6 % | **not found up to 10 points** | 12 points, 8.0 % | 60 kN m, 1.3 % | 7.5 kN, 1.8 % | 2 t, 4.1 % |
| Healthy friction varies by 5 % | 24, 8.8 % | 3 points, 5.7 % | 8 points, 5.3 % | 40 kN m, 0.9 % | 5 kN, 1.2 % | 2 t, 4.2 % |
| Force readings drift by 2 % | 22, 8.2 % | **6 points, 11.3 %: too late** | 8 points, 5.4 % | 40 kN m, 0.9 % | 5 kN, 1.2 % | 2.5 t, 5.3 % |
| Larger slow error, 12 kN | 28, 9.9 % | 5 points, 9.5 % | 12 points, 8.0 % | 80 kN m, 1.7 % | 7.5 kN, 1.8 % | 2.5 t, 5.1 % |
| The same motion every day | 16, 6.4 % | 5 points, 9.5 % | 8 points, 5.4 % | 40 kN m, 0.9 % | 5 kN, 1.3 % | 2 t, 4.4 % |

### Does the correction help?

About 9 to 10 kN of error stays after every correction, 2.4 to 2.8 % of the largest digging force. So the correction only helps
when the wear costs more than about 20 kN. For small changes it makes the load worse: a hoist loss of +1 point costs 7.5 kN before
and 9.7 kN after.

*[Audit note 2026-12-24, finding 2: this whole part is withdrawn. How much a correction helps depends on what it is compared with; see the table in the audit.]*

## 5. A look back at the false alarms (not a result)

Done after the answer was known, with `look_back_at_false_alarms.py`. It draws no new shovels and changes no answer.

- The alarm limit of the main case is 7.65. The new healthy shovels would have needed 8.43 for 5 % false alarms. So 1,000 shovels
  were too few to set the limit safely, or this draw was unlucky. *[Audit note 2026-12-24, finding 3: both.]*
- All nine cases together gave 213 false alarms among 3,600, or 5.9 % (5.2 to 6.7), a little more than the planned 5 %.
- The rule was strict: with a true rate of 6 % it fails in 17 of 100 tests, with 7 % in 45 of 100.
- With a limit of 8.5 the same shovels give 20 false alarms, and all five changes would still be found in time. This is a lead for a new
  plan with new shovels, not an answer.

## 6. What this means

- **Digging alone never shows wear.** A hoist drive that loses 6 points more is read as 48 kN of digging force that is not there, and
  nothing in the two drive forces tells us so. This holds for every model that uses only these two signals, also for a learning one,
  unless it assumes something about the load. *[Audit note 2026-12-24, finding 5: this holds while the dipper is in the material. A dipper that hangs free carries no load, and that
  part of a cycle can give the wear away.]*
- **An empty, free motion can show wear.** In these simulations changes that cost 1 to 10 % of the largest digging force were named
  rightly. But the alarm limit has to be set with more healthy shovels before this can be called a result.
- **The hoist drive is the weak point.** It is found only when it already costs 9.5 %, and not at all if the healthy friction varies by 20 %.
  *[Audit note 2026-12-24, findings 1 and 7: at the limit of 10 %, not below it. With 20 % it is not found reliably up to +10 points.]*
- **The number that decides is missing:** how much the friction of one healthy shovel changes from day to day. Only a real shovel can give it.

## 7. Checked with separate code

`check_numbers_with_separate_code.py` (new code, other equations of motion, same author):

- **Simscape runs:** all 24 namings and all sizes read are equal. The load errors while digging are up to 0.7 kN lower (for example 47.9 instead of 48.3 kN),
  because this code calls "digging" every moment with more than 40 kN of load and the locked script decides by the speed of the handle.
- **Random shovels, counted again from the saved rows:** all nine cases equal.
- **Random shovels, calculated again:** all 400 of the main case and 40 of every case. False alarms equal, largest difference 2.2e-7 units and 4.0e-7 kN.

## 8. Limits

- Simulation only. The same author wrote the Simscape model, the Python model and the checks.
- Drive losses are placeholders. The 10 % day-to-day change of healthy friction has no source, and the answer hangs on it: with 20 %
  the hoist loss is not found at all. *[Audit note 2026-12-24, finding 7: not found reliably up to +10 points.]*
- One change at a time, empty dipper, house standing still, five minutes of check motion.
- The outcome was expected: a trial with other random numbers was seen before the approval (section 6 of the plan).
- The shares belong to our ranges, not to the shovels that work in mines.
- *[Audit note 2026-12-24, findings 4, 9 and 10: the house must stand at the same angle on every day, or a small tilt looks like a change of the machine. The basic "no" of question 1 is
  known theory (Keller 1999, Automatica). Friction of a real mining shovel has been read from free motion before (Austin et al. 2007, Journal of Field Robotics); that paper must
  be read in full before any claim.]*

## 9. Files

- `test_plan.md`, `locked_files_md5.txt`: the plan and the locked files. `run_record.md`: what ran when.
- `comparison_output.txt`: judged by the locked script. `separate_check_output.txt`: the separate check. `look_back_output.txt`.
- `results/`: log of the run, shares and output of the random shovels, figures.
- **Raw data, 68 MB, not on GitHub because of its size limits:** the 14 run files (`condition_runs_24_dec.zip`) and the nine tables of random
  shovels are kept in the project folder, "14 Telling machine wear apart from load". `results/raw_files_md5.txt` has their checksums. Put them into `results/`
  to run the scripts again.
- Written after the lock: `check_numbers_with_separate_code.py`, `draw_results.py`, `look_back_at_false_alarms.py`.
