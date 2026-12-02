# Phase 8 guard - run before and after EVERY reproducibility run. NOT YET EXECUTED.
# Exits 1 if the original repository's HEAD, index or (tracked/untracked) status differs from
# the baseline recorded by setup_sandbox.ps1. Ignored files are not compared because MATLAB Drive
# rewrites .MATLABDriveTag files on its own.
$Original = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics'
$Repro    = 'C:\Users\IIT KGP\shovel-dynamics-repro'
$ok = $true
$head = git -C $Original rev-parse HEAD
if ($head -ne (Get-Content (Join-Path $Repro 'original_head_baseline.txt'))) { Write-Output "HEAD changed: $head"; $ok = $false }
$st  = (git -C $Original status --porcelain=v2 --untracked-files=all) -join "`n"
$st0 = (Get-Content (Join-Path $Repro 'original_status_baseline.txt')) -join "`n"
if ($st -ne $st0) { Write-Output 'STATUS CHANGED in original repository'; $ok = $false }
$ix  = (git -C $Original ls-files -s) -join "`n"
$ix0 = (Get-Content (Join-Path $Repro 'original_index_baseline.txt')) -join "`n"
if ($ix -ne $ix0) { Write-Output 'INDEX CHANGED in original repository'; $ok = $false }
if ($ok) { Write-Output 'ORIGINAL UNCHANGED'; exit 0 } else { exit 1 }
