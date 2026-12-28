# Audit of the sensor and filter test (which sensors and which filter read the digging force?)

**Accepted by Suhail on 28 December 2026, 12:58 UTC (section 6).** Written on the same day. Tree audited: `1df93f1`.
Reading and recalculation only. No new shovel was drawn, no MATLAB run was made, no limit was changed.

Experiment: `M4/experiments/sensor_and_filter_choice/` (registry id SENSOR-AND-FILTER). Calculations that go beyond a recomputation are marked *diagnostic*.
They use the same 1,000 shovels (or the first 300), were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

"Shovels that pass" is always the weaker of the two motor signals, unless two numbers are given: electric power / torque value of a drive that corrects for heat.
"White" scatter is new at every reading. "At once" means without waiting; the average that waits gives the force about half a second late.

## Verdict

1. **The saved numbers are right.** New code gives all 80 counts, the verdicts, the comparison with MATLAB and every number typed in `results.md` again, with two small slips in the wording (findings 10 and 11).
2. **"Motors alone, with the average that waits half a second" is firm.** 969 of 1,000 with quiet signals, 970 with rough ones, 919 needed. The earlier trial draw gives the same share. The count is still 960 with a limit of 9 % instead of 10 %. It survives most changed assumptions (*diagnostic*); the two exceptions are in point 6 and finding 5.
3. **"Motors alone are enough at once" is firm for quiet signals.** All four filters reach 944 or more. The observer stays, because it is the simplest.
4. **The "yes" for rough signals at once (motors and a gyro, 929) must not be used as a recommendation.** It holds only for white scatter. The scatter in the only real record we have is not white. With scatter of the same size that swings like the record, the count drops to 815 (*diagnostic*). That is "not enough".
5. **"The low-pass replaces the observer" says too much for the same reason.** It is right for the white scatter of the test. With scatter like the record the observer is the better of the two (742 against 653, *diagnostic*).
6. **Raw values on one clock are a must, not a wish.** The results page asks for them in half a sentence. The speeds and the forces of the drives must reach us with the same delay and the same smoothing. A smoothing of 0.25 s in the drive, on the forces only, brings the average that waits from 970 down to 793 (*diagnostic*).
7. **It is still a computer shovel.** MATLAB confirms the calculation, not the machine.

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| Motors only, half a second late, quiet and rough | Yes | **Audited with limits**: enough, firm |
| Motors only, at once, quiet | Yes | **Audited with limits**: enough, firm; the observer stays |
| Motors only, at once, rough | Yes | **Audited with limits**: not shown to be enough with any filter |
| Motors and a gyro on the handle, at once, rough | Yes | "Enough" by the fixed rule, **only for white scatter; no recommendation** (findings 1 and 2) |
| Low-pass instead of the observer | Yes | Clearly better **only for the white, rough scatter of the test** (finding 3) |
| Gyro and laser instead of the motor speeds | Yes | **Audited with limits**: not enough at once, enough half a second late |
| Rope stretch corrected, other noise levels | Yes | Looked at only |
| 59 MATLAB runs | Yes | **Audited with limits**: both programs agree within 0.052 % of the largest force; a check of the calculation of the digging run (finding 8) |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

All times are UTC, 28 December 2026.

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 07:07:04, "Yes, but 59 MATLAB runs") | yes, before the lock |
| Lock `5e3e638`, commit 07:15:27 | **public on GitHub at 07:17**, read back at 07:18:06, first calculation 07:18:11. This removes the weakness of the earlier tests, whose locks were not public |
| The 39 locked files | unchanged, by checksum and in the commit; no result in the lock commit |
| Random numbers | from the minute of the approval; 1,000 different shovels, none failed |
| Runs that were started twice | the Python run (the cloud computer went off, no output existed) and MATLAB (crash after 52 shovels; the saved ones were kept). Both are in the logs, nothing was changed between the starts |
| Seen before the lock | trial shovels of the start numbers 7, 51, 52, 61 and 71, as the plan says. No MATLAB run |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_files.py` | imports nothing from the project; lock, files, counts, ranges, rule, differences between filters, MATLAB, typed numbers | 35 of 35 checks pass, two slips in the wording |
| `margins.py` | how firm the close calls are: earlier trial, other limits, the same shovels in pairs, other settings, what the rule does | findings 2, 3, 5, 12, 14 |
| `diagnostics.py` | the same shovels with the locked code, one assumption changed at a time | gives the saved errors again (difference below 1e-6 %); findings 5 to 7 and 15 |
| `scatter_like_the_record.py` | is the scatter of the WK-35 record white? The test again with scatter that swings like it | findings 1 and 3 |
| `smooth_the_speeds_too.py` | does it help to smooth the speeds like the forces? | finding 6 |

`diagnostics.py`, `scatter_like_the_record.py` and `smooth_the_speeds_too.py` need the 1,000 shovels; `diagnostics.py` draws them again from the start number (12 minutes, 324 MB, not in the repository).
`scatter_like_the_record.py` also needs the curves read from the figure of Hu et al. 2025. They are not in the repository because of the copyright; only their statistics are printed.

## 3. Findings

Severity: **critical** = a published statement would be wrong or mislead; **major** = changes how a result may be used; **minor** = record keeping or wording.

### Rough signals, force at once

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **The "enough" for motors and a gyro (929) hangs on white scatter, and the real record is not white.** The size of the rough scatter comes from one record (Hu et al. 2025, 134 readings, 0.1 s apart). The test makes it new at every reading, 30 times a second. That is the kindest kind for a filter, because it averages out. In the record, neighbouring readings are far more alike than that: after a smooth curve is taken away, their correlation is -0.11 to -0.26, white scatter gives -0.49, and 999 of 1,000 white records stay below -0.33. None of 1,000 made-up white records is as far from white as the measured curves. All four curves (two speeds, two forces) fit a swing of 1.5 to 2 Hz that forgets itself in about 0.2 s. *Diagnostic*, same size of the scatter, swing of 1.5, 2 and 2.5 Hz: motors and gyro with the best filter at once 768, **815** and 853; motors alone 712, 763 and 817. All are "not enough" (880 or fewer). A new setting for this scatter does not raise the best count. The average that waits stays at 952, **963** and 968. |
| | | *What this does not show:* the record cannot tell sensor scatter from a real vibration of the machine, and it was read from a printed figure. It shows that white scatter is an assumption that nobody has checked, and that the answer depends on it. |
| 2 | Major | **Even with white scatter the 929 is only just enough.** Test 92.9 %, trial 90.0 %, together 91.9 % (90.4 to 93.3). A new draw of 1,000 shovels would reach 919 only about every second time (54 %). The gyro does help: 30 shovels gain and 2 lose (electric power), 28 and 6 (torque value). But "makes the reading safe" on the results page is wrong. |
| 3 | **Critical** | **"The low-pass replaces the observer" is not a general result.** With the white, rough scatter of the test it is beyond doubt (109 shovels gain and 4 lose, 117 and 3). *Diagnostic*: with scatter like the record (2 Hz) the order turns round, observer 742, low-pass 653. With quiet signals and larger hits (300 shovels) the observer has 279, the low-pass 255. So the best filter at once depends on the kind of scatter and on the hits. The observer of Milestone 3 is not refuted. |
| 4 | Major | **Nothing shows that the motors alone are enough at once with rough signals, and nothing shows a clear border between the filters.** Low-pass 878 is two shovels below "undecided"; Kalman filter for a steady load 901 is "undecided". Both draws together: 87.0 % (85.2 to 88.7) and 89.5 % (87.8 to 91.0). |

### What is firm, and on which conditions

| No. | Severity | Finding |
|---|---|---|
| 5 | Major | **The average that waits is firm.** Test and trial together 97.1 % (96.1 to 97.9) with quiet and with rough signals. With a limit of 8, 9 and 9.5 % instead of 10 %: 931, 960 and 966 (rough). *Diagnostic*, rough signals, motors only: larger hits 292 of 300; force signals 0.1 s late 963; scatter like the record 963. **The exception:** scatter that changes slowly without a swing, 939, 885 and 846 for a memory of 0.1, 0.2 and 0.3 s. A longer wait helps there (0.9 s instead of 0.5 s: 942 instead of 885). The record does not rule this kind out for the speeds and the hoist force. For a motor speed it is unlikely, because the encoder counts the turns and cannot be wrong in one direction for long. A gyro adds nothing when we wait: 3 shovels gain and 3 lose (electric power), 3 and 2 (torque value). |
| 6 | Major | **Speeds and forces must have the same delay and the same smoothing.** The results page asks for values "not smoothed, all on one clock", but nobody had tested what happens without them. *Diagnostic*, rough signals, motors only. If the drive smooths its forces by 0.1, 0.25 and 0.5 s and we do not know it, the low-pass has 639, 129 and 15 shovels, the average that waits 966, **793** and 93. The remedy works: smooth the speeds in the same way and give the force later by the same time; then the average that waits has 292, 290 and 277 of 300. This is a real case: a common drive family offers the torque and the power as raw values and as values smoothed by 0.1 s ([Siemens G130 list manual](https://www.manualslib.com/manual/1313634/Siemens-G130.html?page=51), parameters r0031 and r0032). We must record the raw ones, or note the smoothing. |
| 7 | Major | **Average, not every moment.** The error is an average (RMS) while the shovel digs. *Diagnostic*, rough signals, motors only, shovels that pass: largest error at one moment, low-pass 24 % in the middle and up to 33 % in nine of ten; average that waits 13 % and 20 %. |
| 8 | Major | **Same parts in shovel and model, and what MATLAB adds.** No bending, no play, no swing of the house. In MATLAB only the digging run is a calculation of its own; calibration, motors, noise and filters are the same numbers as in Python. 59 agreeing runs speak for the agreement of the two programs in at least 95 % of such shovels. They say nothing about the scatter or the real machine. |
| 9 | Major | **The record behind "rough" is 14 s with an empty dipper, not digging.** So we do not know the scatter while digging. The advice on the results page, to let the shovel stand still and move slowly once, is not enough: the scatter has to be recorded **while the shovel digs**, with at least 30 readings per second, raw values. |

### Records and wording

| No. | Severity | Finding |
|---|---|---|
| 10 | Minor | `results.md` section 6: the shares are cut off, not rounded. Right: half of the rough scatter 90 94 93 91 97; quiet hoist motor 93 92 92 88 97; twice the rough scatter 52 58 65 45 95. On the results page "94 of 100" is 95. |
| 11 | Minor | `results.md` section 5, saved digging run: "at most" 6.0, 6.3, 8.2, 8.7 % is the middle of 20 noise draws. The largest single draw, quiet and rough: average that waits 6.5 and 7.1 %, low-pass 7.1 and 8.9 %, observer 7.1 and 9.4 %. All are within 10 %. |
| 12 | Minor | **"At least one of four filters"** makes a wrong yes a little easier: 5.6 % instead of 2.4 %, if every filter were exactly at 90 %. This touches only the 929. |
| 13 | Minor | **"All 40 rows of predictions hold"** is no strong proof. The ranges were made from trial shovels of the same kind, three standard deviations wide. |
| 14 | Minor | **No filter was treated badly by its fixed setting.** The best setting, chosen afterwards, gives at most 2 shovels more. |
| 15 | Minor | **It is the waiting that helps, not the kind of filter** (*diagnostic*). The low-pass, read 0.2 to 0.4 s late, reaches 963 to 965, the Kalman filter 959 to 965. The average with a wait of 0.23 s reaches 954. So any of the filters will do if the force may come late. |

### Novelty (two searches on 28 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 16 | Minor | **Nothing here is new as a method.** Waiting for later readings to estimate a force is known: [Maes et al. 2017](https://consensus.app/papers/details/w:30140b33-cba7-4522-8c9e-16ab428eb5d6/?utm_source=claude_desktop), [Lagerblad et al. 2020](https://consensus.app/papers/details/w:6bd601ca-2ccc-44ae-a511-f0dc9976c519/?utm_source=claude_desktop). Digging force from observers or Kalman filters on excavators: [Palomba 2019](https://consensus.app/papers/details/w:ab6d5415-7f27-46f5-b299-e3e934ac7bda/?utm_source=claude_desktop), [Shen et al. 2024](https://consensus.app/papers/details/w:a6ba599d-46a5-49a0-bff8-3815cbc76637/?utm_source=claude_desktop), Werner et al. 2025. The searches found no paper that compares sensor sets and filters for the digging force of a rope shovel on many random machines. That is a lead, not a claim. |

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, answer | "the low-pass replaces the observer. Only rough signals with the force at once need more: a gyro on the handle" | "Take the motors alone and the average that waits half a second. At once: only with quiet signals, and there the observer stays. For rough signals at once there is no recommendation" | 1 to 4 |
| `results.md`, first table, row 929; section 2 | "enough"; "makes that last case enough" | "only for scatter that is new at every reading; just enough; not a recommendation" | 1, 2 |
| `results.md` section 3 | "Rough signals and both together: the low-pass" | "for the white scatter of the test" | 3 |
| `results.md` sections 5 and 6 | "at most"; shares | the right words and numbers | 10, 11 |
| `results.md` section 9 | limits | speeds and forces with the same delay and smoothing; raw values; single moments; record while digging | 6, 7, 9 |
| `claims.md`, `M4_README.md`, `research_log.md`, registry | not audited | status, and the notes above | |
| Results page | "makes the reading safe"; "a simple low-pass filter replaces the observer"; "use the low-pass where the force is needed at once"; "mount a gyro only if ..."; "stand still and then move it slowly once"; "94 of 100" | the same notes, and the status | 1 to 3, 9, 10 |

## 5. What may be quoted

All in simulation, for 1,000 random rope and rack shovels of about the size of a WK-20, calibrated with a known weight, with hits while digging. "Pass" means that the average (RMS) error of the digging force while digging is at most 10 % of the largest digging force.
"Enough" was fixed before the run: at least 919 of 1,000, with both motor signals.

- **The signals of the two motors alone are enough if the force may come half a second late:** 969 of 1,000 shovels pass with quiet signals, 970 with rough ones. A gyro on the handle adds nothing with rough signals (970).
- **With quiet signals the motors alone are enough at once too:** 944 to 964 pass, depending on the filter. The four filters differ by at most 20 shovels, so the simplest one, the observer, is good enough.
- Gyro and laser instead of the motor speeds are not enough at once (852 with quiet signals, 821 with rough ones, each with the best filter).
- With rough signals at once, **if the scatter is new at every reading,** the motors alone reach 773 (observer), 878 (low-pass) and 901 (Kalman filter for a steady load), and 929 with a gyro on the handle and the same Kalman filter. The condition belongs to the sentence.
- The first 59 shovels, dug again in MATLAB Simscape, give the same errors within 0.052 % of the largest digging force for the chosen sensors and filters.

**Not quotable:**

- every *diagnostic*, and the trial draw
- "the low-pass is better than the observer" and "motors and a gyro are enough at once with rough signals" without the condition above
- "the digging force is within 10 %" without the words average and largest force
- "40 of 40 predictions hold" as a proof
- any statement about a real WK-20, and any claim of a new method

**In one sentence:** in simulation, the speeds and forces of the two motors are enough to read the digging force within 10 % of the largest force on average, if the reading may come half a second late; if it must come at once, the signals have to be quiet.

**Choice for the next milestones:** motors alone, average that waits half a second. Observer, if the force is needed at once and the signals are quiet.

## 6. Decision

Suhail chose "Yes, accept and close" on a card in the project thread on 28 December 2026, 12:58:59 UTC ("Accept the audit with its corrections and close Milestone 4?"). The experiment is **Audited with limits**, and **Milestone 4 is closed**.
The corrections of section 4 were added on the same day.

## 7. Follow-up (nothing starts without Suhail)

1. **First thing to record on the machine:** speeds and forces (torque or power) of the hoist and the crowd motor while the shovel digs, raw values, at least 30 readings per second, one clock, and the smoothing time of the drive written down.
2. **Rough signals at once** only need a new test if a later milestone needs the force without waiting. That test should use the scatter of a real digging record.
3. **For a paper:** the same limits as in the calibration test: a shovel that bends and has play, and one test with a digging force that is measured.

Searches: [first](https://consensus.app/quick/?q=fixed-lag+smoothing+input+force+estimation+delay+improves+accuracy+compared+with+filtering%2C+structural+or+machine+load+estimation&utm_source=claude_desktop), [second](https://consensus.app/quick/?q=digging+force+estimation+excavator+shovel+momentum+observer+Kalman+filter+low-pass+comparison+motor+signals&utm_source=claude_desktop).
