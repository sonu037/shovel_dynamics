# Audit of the motor signals test (which motor signals are enough to read the digging force?)

**Accepted by Suhail on 24 December 2026, 13:10 UTC (section 6).** Tree audited: `685b605`.
No MATLAB run was made, and the locked random shovels were not drawn again.

Experiment: `M5/experiments/01_which_motor_signals/` (registry id WHICH-MOTOR-SIGNALS). Calculations that go beyond a recomputation are marked *diagnostic*.
They were made after the run and were not planned. They show how far a saved number can be trusted, and may not be quoted.

## Verdict

1. **The saved numbers are right.** New code gives every counted number again from the saved table, and the errors of the four Simulink runs again from the raw signals.
2. **The two "no" answers for one motor cable stand.** They do not depend on any of the points below.
3. **"Currents and voltages are enough" is true only for the electric power.** The size of the current and the size of the voltage, ten times per second, are not enough
   (*diagnostic*, finding 1). Our list of data to ask for does not say this. The drive can give the power directly.
4. **"Torque value of the drive: not enough" holds for a drive that knows nothing about the heat of the motor.** We assumed this. If the drive knows the
   rotor temperature within about 20 °C, its torque value would be enough (*diagnostic*, finding 3). Which kind our shovel has is an open question for the team.
5. **"Corrected afterwards: not enough" is a close call with a known cause.** 33 of the 38 shovels that fail have a drive above its rated speed, where our calculation has
   to guess the field current. If the drive records this current too, the way would pass (*diagnostic*, finding 2).

| Part of the experiment | Numbers reproduced? | Status |
|---|---|---|
| One cable, with or without push or pull known | Yes | **Audited with limits** |
| Torque value of the drive | Yes | **Audited with limits**: only for a drive with fixed resistances and a motor heat of 80 to 120 % |
| Torque value, corrected afterwards | Yes | **Audited with limits**: "not enough" by the fixed rule, close to the limit, cause in finding 2 |
| Currents and voltages | Yes | **Audited with limits**: only as electric power, right down to 1 Hz |
| Torque value of a drive that corrects for heat | Yes | **Audited with limits** |
| What a missing piece of data costs | Yes | **Audited with limits**: the rotor temperature is a must only for the ways that use the torque value |

**A limit of this audit:** the same author (Claude) wrote the plan, the models, the test and this audit. It is not a second person's review.

---

## 1. Files and timeline

All times are UTC, 24 December 2026.

| Check | Result |
|---|---|
| Plan approved by Suhail (card, 08:48:07) | yes, before the lock |
| Lock `701ceb3`, pushed 09:42 after Suhail's typed yes (09:41:29) | before the first calculation (09:42:59) |
| The 24 locked files | unchanged, by checksum and by git |
| The four run files | checksums equal to `results/raw_files_md5.txt` |
| Random numbers | from the minute of the approval, as planned; 400 different shovels |
| Runs | everything once |
| Seen before the lock | twenty trial draws and the Python solution of the four runs, as the plan says |

## 2. Recomputation

| Script (output next to it) | What it does | Result |
|---|---|---|
| `recompute_from_saved_files.py` | imports nothing from the project; lock, files, all counts, middles and intervals, the four Simulink runs from the raw currents and voltages to the digging force, predictions | all equal |
| `other_errors_on_the_simulink_runs.py` | the same four runs with other signs of the errors and with weaker recordings | used in section 3 |
| `diagnostics.py` | 2,000 new random shovels, one thing changed at a time; uses the design code of the test | used in section 3 |

    python M5/audit/which_motor_signals_audit_2026-12-24/<script> FOLDER_WITH_THE_FOUR_RUN_FILES FOLDER_WITH_THE_SAVED_SHOVEL_RUNS        (diagnostics.py needs no folder)

The mistake found in the wear test (cost of a loss calculated with the healthy drive) is not repeated here: the load error is calculated with the full drive forces.

## 3. Findings

Severity: **critical** = a published statement would be wrong; **major** = changes how a result may be used; **minor** = record keeping or wording.

### What decides the answers

| No. | Severity | Finding |
|---|---|---|
| 1 | **Critical** | **"Currents and voltages" means the electric power.** The calculation uses the power, which depends on the angle between current and voltage. The results and the list of data to ask for (section 8) only say "current and voltage, ten or more readings per second". *Diagnostic*, 2,000 new shovels: with the sizes alone, and the motor data known exactly, 86 % of the shovels pass instead of 96 %. The angle has to be right within about 1 degree (93 % pass; at 2 degrees 79 %). So we need the power value of the drive, or both waves recorded fast and together. |
| 2 | Major | **Why "corrected afterwards" fails.** In the saved table 328 of 333 shovels pass if both drives stay below 1.05 of their rated speed, and only 34 of 67 if one goes above it. Above the rated speed the drive changes the field, and our calculation assumes that the field current follows at once. *Diagnostic*: with the two parts of the current also recorded by the drive, 98.5 % pass. As tested, 92.8 % pass (91.6 to 93.9). That is above 90 %, but too close for 400 shovels: about half of such tests would end with "not enough". |
| 3 | Major | **The torque value depends on what the drive knows about heat.** The test lets the resistance lie anywhere between 80 and 120 % of the value in the drive, about 50 °C to each side. *Diagnostic*: within 5 % the plain torque value passes in 99 % of the shovels, within 7.5 % in 96 %, within 10 % in 89 %. 7.5 % is about 20 °C. Siemens SINAMICS drives have a setting for this (`p0620`: no correction, correction from a heat model, or correction from the measured winding temperature; [list manual of the G130](https://www.manualslib.com/manual/1313634/Siemens-G130.html?page=239), same drive family). An inverter plate photographed on the site visit (listed in `claims.md`) carries a number of this family, 6SL3352. We do not know the setting. |

### How far the results carry

| No. | Severity | Finding |
|---|---|---|
| 4 | Major | **The sensors must work at very slow turning.** The test bridges only the time below 1 Hz. *Diagnostic*: if nothing is usable below 2 Hz, 89 % pass, below 3 Hz 76 %. The October sensor loses its reading below about 1.4 Hz at 300 A and 2.9 Hz at 600 A. This type of sensor is not good enough for the way "currents and voltages". |
| 5 | Major | **Smoothed values act like a wrong clock.** The display values of this drive family are smoothed, some with 0.1 s and some with 0.3 s ([manual](https://www.manualslib.com/manual/1313634/Siemens-G130.html?page=51)). *Diagnostic*: a right torque value smoothed with 0.3 s passes in 60 % of the shovels, with 0.1 s in all. We have to ask for the values that are not smoothed (`r0080` torque, `r0082` power). |
| 6 | Minor | **The two "yes" answers have a small reserve.** *Diagnostic*: with twice the error of the current sensor 93 % pass, with twice the error of current and voltage 92 %, with twice the error of the drive's torque value 95 %. All are still above 90 %. |
| 7 | Minor | **Signs of the errors in the four Simulink runs.** All known values were wrong in the same direction. *Diagnostic*, every other choice: the three best ways stay at or below 7.2 %. The torque value of the drive has 18 to 26 % in the cold digging run. In the hot run the printed 8.0 % can become 11.9 %. No answer changes. |
| 8 | Minor | **The faster fall of the field above 25 Hz,** seen in October and not in our model, does not touch the two "yes" answers (*diagnostic*: 96.4 and 98.5 % pass). |
| 9 | Minor | **"What must be known: the heat of the rotor"** is true only if the torque value of the drive is used. Currents and voltages do without it. |
| 10 | Minor | **The size of the error.** 10 % of the largest digging force is about 12.5 % of the average (RMS) force, which is about 0.8 of the largest. |
| 11 | Minor | **"49 of 49 checks" and "30 of 30 predictions"** show that the code does what was planned. They are not a proof from nature: the author had seen twenty trial draws, and both programs use the same physics. |
| 12 | Major | **Magnetic saturation is left out.** In our model a hot motor under high load gives a little more torque than the drive says. The maker Lenze writes that a warm motor gives less than its drive calculates ([note](https://www.lenze.com/en-de/go/akb/201500654/1)). With saturation the size and the direction of the heat error can differ, so 244 and 362 are numbers of our model, not of a WK-20. |

### Novelty (two searches on 24 December 2026, abstracts only)

| No. | Severity | Finding |
|---|---|---|
| 13 | Major | **Heat spoils the torque value: known and measured.** [Nguyen Phuc et al. 2019](https://consensus.app/papers/details/w:a777d6fc-96c2-4b27-acd3-b5144a822add/) (IET Electric Power Applications) measured up to 17 % at rated torque on a 5.5 kW motor. Our test only carries this over to a rope shovel. |
| 14 | Major | **Reading a shovel from its motor signals is known.** Payload from AC drive signals with field data ([Valenzuela Guzman et al. 2016](https://consensus.app/papers/details/w:d4370e2c-4c62-4442-b4a0-04a771293ae4/), already named). Not named yet: motor current and voltage for the digging work ([Patnayak et al. 2005](https://consensus.app/papers/details/w:e0e8bfe7-428d-4007-82bf-6872c28462d2/)); a load pin, because losses in the gears spoil the reading from the motors ([Slob 2007](https://consensus.app/papers/details/w:7cd009df-d022-426d-9584-d0c6c23f56b8/)); field records of motor torque, speed and power of an AC rope shovel ([Chavez Peralta et al. 2026](https://consensus.app/papers/details/w:5bd3121c-368b-4c22-ba10-7aa151777192/), in our library, not read). |

What still looks open, as a lead and not as a claim: which recordings are good enough for a digging force in both directions within a fixed error, with the heat of the motor included.

## 4. Lines corrected (added as dated notes after the decision, nothing deleted, locked files not edited)

| Where | Printed | Note | Finding |
|---|---|---|---|
| `results.md`, first table and section 2 | "Currents and voltages: enough" | "as electric power, with the angle right to about 1 degree and sensors that work down to 1 Hz" | 1, 4 |
| `results.md`, first table and section 2 | "Torque value of the drive: not enough" | "for a drive that does not know the heat of the motor" | 3 |
| `results.md` section 2 | "Correcting afterwards fails narrowly" | "33 of the 38 failing shovels have a drive above its rated speed; the field current should be recorded too" | 2 |
| `results.md`, "What must be known" and section 4 | "the heat of the rotor" | "only if the torque value of the drive is used" | 9 |
| `results.md` section 8 | list of data | add the electric power, the two parts of the current, values that are not smoothed, and the heat setting of the drive | 1, 2, 3, 5 |
| `results.md` section 9 | limits | add findings 7, 10, 12 and the papers of findings 13 and 14 | |
| `claims.md` row; `research_log.md` | "currents and voltages are enough"; "rotor temperature must be known" | the notes above | 1, 9 |

## 5. What may be quoted

All in simulation, for a rope and rack shovel, motors with invented inner values that fit the nameplate, smooth digging, and a motor heat of 80 to 120 % of the resistance used by the drive.
"Pass" means that the motor signals add at most 10 % of the largest digging force (RMS while digging), with a shovel model that is right.

- The current of one motor cable is not enough: 8 of 400 random shovels pass, and 19 if push or pull is known. In four Simulink runs the error is 20 to 40 %.
- The torque value of a drive that does not know the heat of the motor is not enough: 244 of 400 pass.
- With the electric power from currents and voltages 381 of 400 pass, and with a drive that corrects for heat 388. The errors in the Simulink runs are at most 5.5 and 3.8 %.
- With small errors of the shovel model added, 333 and 349 pass, and with exact drive forces 381. So good motor signals alone do not finish the job.
- If the torque value is right otherwise: two clocks 0.3 s apart are too far apart (196 pass), 0.1 s is good enough (400). A wrong gear ratio, drum radius or number of rope parts can be repaired
  with an empty dipper (20 before, 400 after). An unknown loss in the gears cannot (309 before, 343 after).

Not quotable: every *diagnostic*, "currents and voltages are enough" without the word power, "corrected afterwards is not enough" without its cause, "one reading per second is enough", and any statement about a real machine.

## 6. Decision

Suhail chose "Accept the audit", with its corrections, on a card in the project thread on 24 December 2026, 13:10:00 UTC. The experiment is **Audited with limits**.
The corrections of section 4 were added on the same day. Putting them on GitHub needs a separate yes.

## 7. Follow-up (nothing starts without Suhail)

1. **Three points to add when the team answers our email** (sent before this audit): the electric power of each motor, the setting that corrects for heat, and values that are not smoothed.
2. **Read two papers in full:** Chavez Peralta et al. 2026 (which signals such a drive really records) and Valenzuela Guzman et al. 2016.
3. **When drive data arrive:** compare the torque value with the electric power at the same moment. Both should give the same torque. The difference shows the heat error without a temperature sensor.
