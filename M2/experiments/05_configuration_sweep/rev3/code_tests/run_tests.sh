#!/bin/sh
# Octave tests of the rev3 acceptance (a) block (code_tests/README.md). Run from the repository root:
#   PY=/path/to/python sh M2/experiments/05_configuration_sweep/rev3/code_tests/run_tests.sh
# PY needs numpy, scipy and h5py. Writes only a temporary folder and the two *_output.txt files here.
set -e
PY=${PY:-python3}
HERE=M2/experiments/05_configuration_sweep/rev3/code_tests
A=d28d698195ca8ded70fd682f899220381fb65b20
D=M2/experiments/05_configuration_sweep/rev2
W=$(mktemp -d)
git show $A:$D/MS02P05_20261118_145954_readback.mat       > $W/rb.mat
git show $A:$D/MS02P05_20261118_145954_control_Aq3_10.mat > $W/ctrl.mat
git show 15d918ee7311afdbec320b3028e3e96788fa8b9c:M2/scripts/run_MS02P05_configuration.m > $W/committed.m
"$PY" -I $HERE/export_v7.py \
  M2/experiments/02_known_load/M2_100kN_0p1111Hz_sp1p50.mat $W/base.mat \
  $W/rb.mat $W/readback_2025b.mat \
  $W/ctrl.mat $W/control_2025b.mat \
  M2/experiments/02_known_load/rev2/MS02P02_rev2_A.mat $W/p02A_2025b.mat \
  reproduction/R0_2026b_M1M2/out/MS02P02-rev2/MS02P02_rev2_A.mat $W/p02A_2026b.mat
"$PY" -I $HERE/extract_a_block.py M2/scripts/run_MS02P05_rev3.m $W/committed.m $W
cp $HERE/test_a.m $HERE/test_a_committed.m $W/
(cd $W && octave-cli --no-gui test_a.m) > $HERE/test_a_output.txt 2>&1
(cd $W && octave-cli --no-gui test_a_committed.m) > $HERE/test_a_committed_output.txt 2>&1
grep -E 'ALL SCENARIOS|committed \(a\) fails' $HERE/test_a_output.txt $HERE/test_a_committed_output.txt
rm -rf "$W"
