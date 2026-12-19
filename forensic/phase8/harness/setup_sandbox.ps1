# Phase 8 - create the reproducibility sandbox. NOT YET EXECUTED (awaiting approval).
# Clones the PRESERVED bundle (not the live repository) into a folder outside MATLAB Drive,
# removes every remote so nothing can be pushed, and records the baseline state of the
# ORIGINAL repository for the before/after guard.
$ErrorActionPreference = 'Stop'
$Original = 'C:\Users\IIT KGP\MATLAB Drive\shovel-dynamics'
$Evidence = 'C:\Users\IIT KGP\shovel-dynamics-forensic\20261119_forensic'
$Repro    = 'C:\Users\IIT KGP\shovel-dynamics-repro'
$Sandbox  = Join-Path $Repro 'sandbox'
$Results  = Join-Path $Repro 'results\reproducibility'

if ($Sandbox -like '*MATLAB Drive*') { throw 'Sandbox must be outside MATLAB Drive' }
if (Test-Path $Sandbox) { throw "Sandbox already exists: $Sandbox (never reuse; delete it yourself if intended)" }

# 1. verify the bundle against its recorded hash
$expected = (Get-Content (Join-Path $Evidence 'repo_all_refs.bundle.sha256')).Split(' ')[0]
$actual   = (Get-FileHash (Join-Path $Evidence 'repo_all_refs.bundle') -Algorithm SHA256).Hash.ToLower()
if ($expected -ne $actual) { throw "Bundle hash mismatch: $actual vs $expected" }

# 2. clone from the bundle, strip remotes
New-Item -ItemType Directory -Force $Results | Out-Null
git clone --no-hardlinks (Join-Path $Evidence 'repo_all_refs.bundle') $Sandbox
if (-not $?) { throw 'clone failed' }
git -C $Sandbox remote remove origin
git -C $Sandbox config core.autocrlf false
git -C $Sandbox checkout --force 202ce39f38dd3dfe9de2d83dcc48594a8272ea65
if ((git -C $Sandbox rev-parse HEAD) -ne '202ce39f38dd3dfe9de2d83dcc48594a8272ea65') { throw 'sandbox HEAD wrong' }

# 3. baseline of the ORIGINAL repository for the guard
git -C $Original status --porcelain=v2 --untracked-files=all | Out-File -Encoding utf8 (Join-Path $Repro 'original_status_baseline.txt')
git -C $Original rev-parse HEAD | Out-File -Encoding utf8 (Join-Path $Repro 'original_head_baseline.txt')
git -C $Original ls-files -s | Out-File -Encoding utf8 (Join-Path $Repro 'original_index_baseline.txt')
Write-Output "Sandbox ready at $Sandbox (HEAD 202ce39). Results root: $Results"
