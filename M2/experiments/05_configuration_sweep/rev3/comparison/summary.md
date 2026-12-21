# MS02P05 rev3 against the 18 Nov run: comparison

New run stamp `20261221_140241`, lock commit `c5475c578a5c2d205c7353e717889922a8fc21ec`; archive `20261118_145954` at `d28d698`.

| K0 complete | K1 verdicts | K2 summary numbers | K3 signals | K4 structure | Reproduced |
|---|---|---|---|---|---|
| PASS | PASS | PASS | PASS | PASS | **yes** |

- K2: 236 summary fields; identical: 205; closest to its bound: `R.acc_d.table.cond2(7)` 2.819434e-11 (bound 2.110e-06)
- K3: 252 signals; identical: 204; closest to its bound: MS02P05_20261221_140241_spot_q3m20_d4_7p3.mat `R.sig.e_f4` 1.164153e-10 (bound 2.223e-09)
- Bit-identical Simscape files: 0 of 12

## Reported, not gates

Class X, the printed read-back table (rev3 compares with a different reference):

- R.acc_a.table(22): '7.673389e-24' -> '7.673420e-24'
- R.acc_a.table(31): '1.852886e-30' -> '1.630673e-30'
- R.acc_a.table(40): '7.673389e-24' -> '7.673420e-24'
- R.acc_a.table(49): '1.852886e-30' -> '1.630673e-30'

Baseline run against the R0 batch's MS02P02-rev2 case A (same model, settings and platform):

- 21 fields (the R.sig channels and R.t); identical: 21; within the R0 bounds: 21
- baseline vs R0 P02rev2 A: field R.opt.FxFrequency only in the new file
- baseline vs R0 P02rev2 A: field R.opt.FxPhase only in the new file
- baseline vs R0 P02rev2 A: string R.case differs: 'MS02P02_rev2_A' -> 'MS02P05_20261221_140241_baseline'
- baseline vs R0 P02rev2 A: string R.opt.CaseName differs: 'MS02P02_rev2_A' -> 'MS02P05_20261221_140241_baseline'

Log summary block, archived -> new:

- (a) read-back + control: PASS
- (b) spot checks: PASS
- (c) det zero locus: PASS
- (d) 12-case code check: PASS
- prediction P1: HOLDS
- prediction P2: HOLDS
- prediction P3: HOLDS
- prediction P4: HOLDS
- prediction P5: HOLDS
- prediction P6: HOLDS
- OVERALL: PASS
