# fit_front_end.ps1 - least-squares fit of the WK-20 front-end assumed (A) values to the six OEM working ranges (V, NCL spec sheet:
# reference/3. AMLOHRI WK-20 TZ ROPE SHOVEL - Technical Specifications (1).docx).
# Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: fit the front end before any stress analysis).
#
# The working ranges are computed by the build script's own C# (WK20.FrontEndRanges -> WorkingRanges), compiled here from
# ../build_wk20_envelope.ps1, so the fit and the CAD use the same geometry. No SolidWorks is needed.
# Targets: the six spec ranges (weight Sigma each) and, from a secondary source, the dig depth below the floor (weight SigmaDepth).
# Physical constraints (penalties, zero when met): the tooth tip must reach the floor within the handle's lower limit, and the
# straight hoist rope run must stay at least RopeMin long at the highest handle angle (the bail must not reach the sheave).
# Several parameter sets (variants) are fitted; for each the report gives the fitted values, the residuals, the checks, the
# Jacobian's singular values (which parameter combinations the ranges pin down, and which they cannot) and standard errors.
# Output: fit/front_end_fit.md and fit/front_end_fit.json (every number in them comes from this script).
#
# Run from structural/machine_b/cad:  powershell -ExecutionPolicy Bypass -File .\fit\fit_front_end.ps1 [-ParamFile wk20_envelope_params_v04.json]
param([string]$ParamFile = 'wk20_envelope_params_v04.json', [double]$Sigma = 10, [double]$SigmaDepth = 50, [double]$RopeMin = 300)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$cad = Split-Path -Parent $here

# parameters, read as the build script reads them
$json = Get-Content (Join-Path (Join-Path $cad 'params') $ParamFile) -Raw | ConvertFrom-Json
$Params = New-Object 'System.Collections.Generic.Dictionary[string,double]'
foreach ($grp in 'V', 'D', 'A', 'P', 'G') { if (-not $json.$grp) { continue }; foreach ($entry in $json.$grp.PSObject.Properties) { $Params[$entry.Name] = [double]$entry.Value.value } }

# the build script's C# source (between "$cs = @'" and the closing "'@"), plus the fitter below
$lines = Get-Content (Join-Path $cad 'build_wk20_envelope.ps1')
$s = ($lines | Select-String -Pattern "^\`$cs = @'" | Select-Object -First 1).LineNumber
$e = ($lines | Select-String -Pattern "^'@" | Where-Object { $_.LineNumber -gt $s } | Select-Object -First 1).LineNumber
$cs = ($lines[$s..($e - 2)] -join "`n")
$fit = @'
public static class FrontFit
{
    public static readonly string[] Names = { "Maximum digging radius", "Maximum height of cut", "Floor-level radius", "Maximum dumping radius",
        "Maximum dumping height (door open)", "Dumping radius at maximum height", "Dig depth below the floor (secondary source)" };
    public static readonly double[] Spec = { 21020, 13540, 13770, 17500, 9070, 17300, 1640 };   // mm: NCL spec sheet (V); depth from the TYHI list
    public static double Sigma = 10, SigmaDepth = 50, RopeMin = 300;   // mm
    public static bool Constrained = true;   // false: the six ranges only (no depth target, no penalties)
    public static bool[] Use = { true, true, true, true, true, true, true };   // targets used in the cost (a variant can leave one out)
    public const int NT = 7, NR = 9;         // targets; targets + the two penalties

    static Dictionary<string, double> With(Dictionary<string, double> p0, string[] keys, double[] x)
    { var p = new Dictionary<string, double>(p0); for (int i = 0; i < keys.Length; i++) p[keys[i]] = x[i]; return p; }
    public static double[] Full(Dictionary<string, double> p0, string[] keys, double[] x) { return WK20.FrontEndRanges(With(p0, keys, x)); }
    // weighted residuals: (model - target) / weight for the targets, then the floor-reach and rope-run penalties
    public static double[] Res(Dictionary<string, double> p0, string[] keys, double[] x)
    {
        var m = Full(p0, keys, x); var r = new double[NR];
        for (int i = 0; i < 6; i++) r[i] = Use[i] ? (m[i] - Spec[i]) / Sigma : 0;
        if (Constrained)
        {
            r[6] = (m[6] - Spec[6]) / SigmaDepth;
            r[7] = m[23] / Sigma;                                                  // tip stays this far above the floor at the lowest handle angle
            r[8] = double.IsNaN(m[15]) ? 0 : Math.Max(0, RopeMin - m[15]) / Sigma; // rope run shorter than RopeMin at the top handle angle
        }
        return r;
    }
    static double Cost(double[] r) { double c = 0; foreach (var v in r) c += v * v; return c; }
    public static double CostAt(Dictionary<string, double> p0, string[] keys, double[] x) { return Cost(Res(p0, keys, x)); }
    public static double[,] Jac(Dictionary<string, double> p0, string[] keys, double[] x, double[] h)
    {   // d(weighted residual)/d(parameter), central differences
        var J = new double[NR, keys.Length];
        for (int j = 0; j < keys.Length; j++)
        {
            var xp = (double[])x.Clone(); var xm = (double[])x.Clone(); xp[j] += h[j]; xm[j] -= h[j];
            var rp = Res(p0, keys, xp); var rm = Res(p0, keys, xm);
            for (int i = 0; i < NR; i++) J[i, j] = (rp[i] - rm[i]) / (2 * h[j]);
        }
        return J;
    }
    static double[] Solve(double[,] A, double[] b)
    {   // Gaussian elimination with partial pivoting (small systems)
        int n = b.Length; var M = (double[,])A.Clone(); var v = (double[])b.Clone();
        for (int c = 0; c < n; c++)
        {
            int piv = c; for (int r = c + 1; r < n; r++) if (Math.Abs(M[r, c]) > Math.Abs(M[piv, c])) piv = r;
            for (int k = 0; k < n; k++) { double t = M[c, k]; M[c, k] = M[piv, k]; M[piv, k] = t; } { double t = v[c]; v[c] = v[piv]; v[piv] = t; }
            for (int r = c + 1; r < n; r++) { double f = M[r, c] / M[c, c]; for (int k = c; k < n; k++) M[r, k] -= f * M[c, k]; v[r] -= f * v[c]; }
        }
        var x = new double[n]; for (int r = n - 1; r >= 0; r--) { double s = v[r]; for (int k = r + 1; k < n; k++) s -= M[r, k] * x[k]; x[r] = s / M[r, r]; }
        return x;
    }
    // Levenberg-Marquardt within bounds (steps clipped to the bounds); returns the fitted x
    public static double[] Fit(Dictionary<string, double> p0, string[] keys, double[] x0, double[] lo, double[] hi, double[] h, out int iters)
    {
        int n = keys.Length; var x = (double[])x0.Clone(); double lam = 1e-2; var r = Res(p0, keys, x); double c = Cost(r); iters = 0;
        for (int it = 0; it < 60; it++)
        {
            iters = it + 1; var J = Jac(p0, keys, x, h);
            var A = new double[n, n]; var g = new double[n];
            for (int a = 0; a < n; a++) { for (int i = 0; i < NR; i++) g[a] += J[i, a] * r[i]; for (int b = 0; b < n; b++) for (int i = 0; i < NR; i++) A[a, b] += J[i, a] * J[i, b]; }
            bool better = false;
            for (int k = 0; k < 20; k++)
            {
                var Al = (double[,])A.Clone(); for (int a = 0; a < n; a++) Al[a, a] += lam * Math.Max(A[a, a], 1e-12);
                var mg = new double[n]; for (int a = 0; a < n; a++) mg[a] = -g[a];
                var dx = Solve(Al, mg); var xn = new double[n];
                for (int a = 0; a < n; a++) xn[a] = Math.Min(hi[a], Math.Max(lo[a], x[a] + dx[a]));
                var rn = Res(p0, keys, xn); double cn = Cost(rn);
                if (cn < c) { double drop = c - cn; x = xn; r = rn; c = cn; lam = Math.Max(lam / 3, 1e-9); better = true; if (drop < 1e-9 * (1 + c)) it = 1000; break; }
                lam *= 4;
            }
            if (!better) break;
        }
        return x;
    }
    // eigenvalues and eigenvectors of a symmetric matrix (Jacobi rotations); columns of V are the eigenvectors
    public static double[] Eig(double[,] S, out double[,] V)
    {
        int n = S.GetLength(0); var A = (double[,])S.Clone(); V = new double[n, n]; for (int i = 0; i < n; i++) V[i, i] = 1;
        for (int sweep = 0; sweep < 100; sweep++)
        {
            double off = 0; for (int p = 0; p < n; p++) for (int q = p + 1; q < n; q++) off += A[p, q] * A[p, q];
            if (off < 1e-24) break;
            for (int p = 0; p < n; p++) for (int q = p + 1; q < n; q++)
                {
                    if (Math.Abs(A[p, q]) < 1e-300) continue;
                    double th = (A[q, q] - A[p, p]) / (2 * A[p, q]), t = Math.Sign(th) / (Math.Abs(th) + Math.Sqrt(th * th + 1)); if (th == 0) t = 1;
                    double cs = 1 / Math.Sqrt(t * t + 1), sn = t * cs;
                    for (int k = 0; k < n; k++) { double akp = A[k, p], akq = A[k, q]; A[k, p] = cs * akp - sn * akq; A[k, q] = sn * akp + cs * akq; }
                    for (int k = 0; k < n; k++) { double apk = A[p, k], aqk = A[q, k]; A[p, k] = cs * apk - sn * aqk; A[q, k] = sn * apk + cs * aqk; }
                    for (int k = 0; k < n; k++) { double vkp = V[k, p], vkq = V[k, q]; V[k, p] = cs * vkp - sn * vkq; V[k, q] = sn * vkp + cs * vkq; }
                }
        }
        var ev = new double[n]; for (int i = 0; i < n; i++) ev[i] = A[i, i]; return ev;
    }
}
'@
$api = (Get-ChildItem 'C:\Program Files\SOLIDWORKS Corp*' -Recurse -Filter 'SolidWorks.Interop.sldworks.dll' -ErrorAction SilentlyContinue | Where-Object { $_.FullName -match 'api\\redist' } | Select-Object -First 1).DirectoryName
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')   # loaded, as the build script does (its types use them)
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll'), 'System.Drawing' -TypeDefinition ($cs + "`n" + $fit)
[FrontFit]::Sigma = $Sigma; [FrontFit]::SigmaDepth = $SigmaDepth; [FrontFit]::RopeMin = $RopeMin
$NT = [FrontFit]::NT; $NR = [FrontFit]::NR

# fit parameters: lower bound, upper bound, finite-difference step, unit, meaning
$hInSaddle = $Params['V_handle_len'] - $Params['A_saddle_len'] / 2 - 100   # full crowd keeps the handle legs' rear end 100 mm behind the saddle
$par = @{
    'A_shipper_along' = @(3000, 11500, 1, 'mm', 'shipper shaft distance along the boom from the foot pin')
    'A_shipper_n'     = @(-700, 700, 1, 'mm', 'shipper shaft offset from the boom centre line (+ up)')
    'A_q3_max'        = @(0, 50, 0.01, 'deg', 'handle upper limit')
    'A_q3_min'        = @(-80, -30, 0.01, 'deg', 'handle lower limit')
    'A_d4_max'        = @(6500, $hInSaddle, 1, 'mm', 'full crowd (the 9700 mm handle, V, must stay in the saddle)')
    'A_tip_n'         = @(-2400, -200, 1, 'mm', 'tooth tip below the handle axis line (sets the dipper pitch the braces hold)')
    'A_d5_bail_eq_d'  = @(1200, 2800, 1, 'mm', 'bail length, side pins to equalizer pin')
}
$default = @{ 'A_q3_max' = 25; 'A_q3_min' = -45; 'A_d4_max' = 8800; 'A_shipper_n' = 0 }
# Each variant starts from its present values, from the best earlier variant whose parameters it contains (same switches), and from
# 6 random points within the bounds; the lowest cost is kept. fixed: values held for that variant only.
$all4 = @('A_shipper_along', 'A_q3_max', 'A_q3_min', 'A_d4_max')
$variants = @(
    @{ id = 'F0'; keys = @(); fixed = @{}; free = $false; what = 'no fit: the v04 values' }
    @{ id = 'U1'; keys = @('A_shipper_along', 'A_q3_max', 'A_d4_max'); fixed = @{ 'A_q3_min' = -89 }; free = $true; what = 'unconstrained: the six ranges only, handle allowed down to -89 deg (shows what the ranges alone ask for)' }
    @{ id = 'A1'; keys = $all4; fixed = @{}; free = $false; what = 'shipper shaft along the boom, handle upper and lower limits, full crowd' }
    @{ id = 'A2'; keys = $all4 + @('A_tip_n'); fixed = @{}; free = $false; what = 'A1 plus the dipper pitch' }
    @{ id = 'A3'; keys = $all4 + @('A_tip_n', 'A_shipper_n'); fixed = @{}; free = $false; what = 'A2 plus the shipper shaft offset from the boom centre line' }
    @{ id = 'A4'; keys = $all4 + @('A_tip_n', 'A_shipper_n', 'A_d5_bail_eq_d'); fixed = @{}; free = $false; what = 'A3 plus the bail length (as many parameters as targets)' }
    @{ id = 'P2'; keys = @('A_q3_max', 'A_q3_min', 'A_d4_max', 'A_tip_n'); fixed = @{ 'A_shipper_along' = 7300 }; free = $false; what = 'shipper shaft held at 7300 mm along the boom (rough photo check, fit/photo_check_shipper.py: 7.0-7.6 m); the rest as A2' }
    @{ id = 'L2'; keys = @('A_q3_max', 'A_q3_min', 'A_d4_max', 'A_tip_n'); fixed = @{ 'A_shipper_along' = 6153 }; free = $false; what = 'shipper shaft held at 0.397 of the boom length (6153 mm), the proportion of a 35 m3 shovel (Wu et al. 2024, Machines 12:520, Table 1: 7010 of 17678 mm); the rest as A2' }
    @{ id = 'N1'; keys = $all4; fixed = @{}; free = $false; skip = @(2); what = 'as A1 without the floor-level radius target (its definition is in doubt: see L2)' }
    @{ id = 'N2'; keys = $all4 + @('A_tip_n'); fixed = @{}; free = $false; skip = @(2); what = 'as A2 without the floor-level radius target' }
    @{ id = 'AD'; keys = $all4 + @('A_tip_n', 'A_shipper_n'); fixed = @{ 'A_dump_r_point' = 1 }; free = $false; what = 'as A3, with the dumping radius measured to the open door''s lower edge (definition check)' }
)
$labels = [FrontFit]::Names; $spec = [FrontFit]::Spec
$results = @(); $rng = New-Object System.Random 20261201
foreach ($v in $variants) {
    [FrontFit]::Constrained = -not $v.free
    [FrontFit]::Use = [bool[]]@(for ($i = 0; $i -lt 7; $i++) { -not ($v.skip -contains $i) })
    $keys = [string[]]$v.keys; $n = $keys.Count
    $P0 = New-Object 'System.Collections.Generic.Dictionary[string,double]' $Params; foreach ($fk in $v.fixed.Keys) { $P0[$fk] = [double]$v.fixed[$fk] }
    $x0 = [double[]]@(foreach ($k in $keys) { if ($P0.ContainsKey($k)) { $P0[$k] } elseif ($default.ContainsKey($k)) { $default[$k] } elseif ($k -eq 'A_tip_n') { $P0['A_dip_n_bot'] + $P0['A_tooth_ht'] / 2 } else { 0 } })
    $lo = [double[]]@(foreach ($k in $keys) { $par[$k][0] }); $hi = [double[]]@(foreach ($k in $keys) { $par[$k][1] }); $h = [double[]]@(foreach ($k in $keys) { $par[$k][2] })
    $it = 0; $x = [double[]]@(); $sw0 = [Diagnostics.Stopwatch]::StartNew()
    if ($n -gt 0) {
        $starts = New-Object System.Collections.ArrayList; $null = $starts.Add($x0)
        foreach ($pr in $results) {   # warm start: an earlier variant whose parameters are all in this one, with the same switches
            if ($pr.fixed_keys -ne (($v.fixed.Keys | Sort-Object) -join ',') -or $pr.free -ne $v.free -or $pr.skip -ne (@($v.skip) -join ',')) { continue }
            if (@($pr.keys | Where-Object { $keys -notcontains $_ }).Count -gt 0) { continue }
            $null = $starts.Add([double[]]@(for ($a = 0; $a -lt $n; $a++) { $j = [array]::IndexOf([string[]]$pr.keys, $keys[$a]); if ($j -ge 0) { $pr.fitted[$j] } else { $x0[$a] } }))
        }
        for ($t = 0; $t -lt 6; $t++) { $null = $starts.Add([double[]]@(for ($a = 0; $a -lt $n; $a++) { $lo[$a] + ($hi[$a] - $lo[$a]) * $rng.NextDouble() })) }
        $best = $null; $bestC = [double]::MaxValue
        foreach ($st in $starts) {
            $itk = 0; $xk = [FrontFit]::Fit($P0, $keys, [double[]]$st, $lo, $hi, $h, [ref]$itk); $ck = [FrontFit]::CostAt($P0, $keys, $xk)
            if ($ck -lt $bestC - 1e-9) { $bestC = $ck; $best = $xk; $it = $itk }
        }
        $x = $best
    }
    $m = [FrontFit]::Full($P0, $keys, $x); $rw = [FrontFit]::Res($P0, $keys, $x)
    $res = @(for ($i = 0; $i -lt $NT; $i++) { $m[$i] - $spec[$i] })
    $rms6 = [math]::Sqrt(((0..5 | ForEach-Object { $res[$_] * $res[$_] }) | Measure-Object -Sum).Sum / 6)
    $sv = @(); $dirs = @(); $se = @()
    if ($n -gt 0) {
        $J = [FrontFit]::Jac($P0, $keys, $x, $h); $nRows = if ($v.free) { 6 } else { $NT }   # targets only (the penalties are inequality constraints)
        # singular values of the target rows, columns scaled to a 100 mm or 1 deg change, times Sigma: mm of range per such change
        $sc = @(foreach ($k in $keys) { if ($par[$k][3] -eq 'deg') { 1.0 } else { 100.0 } })
        $JtJ = New-Object 'double[,]' $n, $n
        for ($a = 0; $a -lt $n; $a++) { for ($b = 0; $b -lt $n; $b++) { $t = 0.0; for ($i = 0; $i -lt $nRows; $i++) { $t += $J[$i, $a] * $sc[$a] * $J[$i, $b] * $sc[$b] }; $JtJ[$a, $b] = $t * $Sigma * $Sigma } }
        $Evec = $null; $ev = [FrontFit]::Eig($JtJ, [ref]$Evec)   # (PowerShell names ignore case: never $V, which would overwrite $v)
        $order = 0..($n - 1) | Sort-Object { - $ev[$_] }
        foreach ($o in $order) { $sv += [math]::Sqrt([math]::Max($ev[$o], 0)); $dirs += , @(for ($a = 0; $a -lt $n; $a++) { [math]::Round($Evec.GetValue($a, $o), 3) }) }
        # standard errors from the scatter of the weighted target residuals: s^2 = sum r^2 / (rows - n), cov = s^2 (J'J)^-1
        if ($nRows - $n -gt 0) {
            $s2 = 0.0; for ($i = 0; $i -lt $nRows; $i++) { $s2 += $rw[$i] * $rw[$i] }; $s2 /= ($nRows - $n)
            $Ju = New-Object 'double[,]' $n, $n
            for ($a = 0; $a -lt $n; $a++) { for ($b = 0; $b -lt $n; $b++) { $t = 0.0; for ($i = 0; $i -lt $nRows; $i++) { $t += $J[$i, $a] * $J[$i, $b] }; $Ju[$a, $b] = $t } }
            $Eu = $null; $evu = [FrontFit]::Eig($Ju, [ref]$Eu)
            for ($a = 0; $a -lt $n; $a++) { $var = 0.0; for ($k = 0; $k -lt $n; $k++) { if ($evu[$k] -gt 1e-12) { $var += $Eu.GetValue($a, $k) * $Eu.GetValue($a, $k) / $evu[$k] } }; $se += [math]::Sqrt($s2 * $var) }
        }
    }
    $atBound = @(for ($a = 0; $a -lt $n; $a++) { if ([math]::Abs($x[$a] - $lo[$a]) -lt 1e-6 -or [math]::Abs($x[$a] - $hi[$a]) -lt 1e-6) { $keys[$a] } })
    $results += [pscustomobject]@{
        id = $v.id; what = $v.what; free = $v.free; skip = (@($v.skip) -join ','); keys = $keys; fixed = $v.fixed; fixed_keys = (($v.fixed.Keys | Sort-Object) -join ','); start = $x0; fitted = $x; lower = $lo; upper = $hi; at_bound = $atBound; iterations = $it; seconds = [math]::Round($sw0.Elapsed.TotalSeconds, 1)
        model = @($m[0..6]); residual = $res; rms_six_ranges = $rms6
        poses = [ordered]@{ q_Rdig = $m[7]; q_Hcut = $m[8]; d_Hcut = $m[9]; q_Rfloor = $m[10]; q_Rdump = $m[11]; q_Hdump = $m[12]; d_Hdump = $m[13]; q_depth = $m[14] }
        checks = [ordered]@{ tip_above_floor_at_lower_limit_mm = $m[23]; rope_run_min_mm = $m[15]; rope_run_min_at_d4 = $m[16]; handle_rear_behind_saddle_mm = $m[17]; boom_half_depth_at_shipper_mm = $m[21] }
        shipper_fwd_up = @($m[18], $m[19]); handle_axis_above_shaft = $m[20]; dipper_pitch_deg = $m[22]
        singular_values_mm = $sv; singular_directions = $dirs; std_errors = $se
    }
    Write-Host ("{0}: RMS of the six ranges {1:0} mm; residuals {2}; fitted {3} ({4:0} s)" -f $v.id, $rms6, (($res | ForEach-Object { $_.ToString('+0;-0;0') }) -join ' '), (($x | ForEach-Object { $_.ToString('0.##') }) -join ', '), $sw0.Elapsed.TotalSeconds)
}

# ---------- report ----------
$sb = New-Object System.Text.StringBuilder
$null = $sb.AppendLine('# WK-20 front end fitted to the OEM working ranges')
$null = $sb.AppendLine()
$null = $sb.AppendLine("Generated $(Get-Date -Format 'yyyy-MM-dd HH:mm') by ``structural/machine_b/cad/fit/fit_front_end.ps1`` from ``params/$ParamFile``. Ranges computed by the build script's own geometry (``WK20.FrontEndRanges``).")
$null = $sb.AppendLine()
$null = $sb.AppendLine("Targets: the six ranges of the NCL spec sheet (V), weight $Sigma mm each, and the dig depth below the floor, 1640 mm from the TYHI list (secondary source), weight $SigmaDepth mm. Constraints (variants A): the tooth tip reaches the floor within the handle's lower limit, and the straight hoist rope run stays at least $RopeMin mm at the top handle angle.")
$null = $sb.AppendLine("Definitions (A, to confirm on the OEM drawing): digging radius and height to the tooth tip; floor-level radius = tooth tip on the floor at full crowd; dumping height to the lower edge of the door opened $($Params['A_door_open']) deg; dumping radius to the centre of the dipper's rear opening (variant AD: to the open door's lower edge).")
$null = $sb.AppendLine()
$null = $sb.AppendLine('| Variant | RMS of the six ranges, mm | ' + (($labels | ForEach-Object { $_ -replace ' \(.*\)', '' }) -join ' | ') + ' | At bound |')
$null = $sb.AppendLine('|-|-|' + (($labels | ForEach-Object { '-' }) -join '|') + '|-|')
foreach ($r in $results) { $null = $sb.AppendLine("| $($r.id) | $($r.rms_six_ranges.ToString('0')) | " + (($r.residual | ForEach-Object { $_.ToString('+0;-0;0') }) -join ' | ') + " | $(if ($r.at_bound.Count) { $r.at_bound -join ', ' } else { '-' }) |") }
$null = $sb.AppendLine(); $null = $sb.AppendLine('Residuals are model minus target, mm.'); $null = $sb.AppendLine()
foreach ($r in $results) {
    $null = $sb.AppendLine("## $($r.id): $($r.what)")
    $null = $sb.AppendLine()
    if ($r.keys.Count -gt 0) {
        $null = $sb.AppendLine('| Parameter | Start | Fitted | Bounds | Std. error (from the residual scatter) |'); $null = $sb.AppendLine('|-|-|-|-|-|')
        for ($a = 0; $a -lt $r.keys.Count; $a++) {
            $k = $r.keys[$a]; $u = $par[$k][3]; $fmt = if ($u -eq 'deg') { '0.00' } else { '0' }
            $seT = if ($r.std_errors.Count -gt $a) { '+/- ' + $r.std_errors[$a].ToString($fmt) + " $u" } else { '- (as many parameters as targets)' }
            $bnd = if ($r.at_bound -contains $k) { ' **at bound**' } else { '' }
            $null = $sb.AppendLine("| ``$k`` ($($par[$k][4])) | $($r.start[$a].ToString($fmt)) $u | $($r.fitted[$a].ToString($fmt)) $u$bnd | $($r.lower[$a].ToString($fmt))..$($r.upper[$a].ToString($fmt)) | $seT |")
        }
        $null = $sb.AppendLine()
    }
    if ($r.fixed.Count) { $null = $sb.AppendLine('Held for this variant: ' + (($r.fixed.Keys | ForEach-Object { "``$_`` = $($r.fixed[$_])" }) -join ', ') + '.'); $null = $sb.AppendLine() }
    $null = $sb.AppendLine('| Target | Model mm | Target mm | Residual mm |'); $null = $sb.AppendLine('|-|-|-|-|')
    for ($i = 0; $i -lt $NT; $i++) { $null = $sb.AppendLine("| $($labels[$i]) | $($r.model[$i].ToString('0')) | $($spec[$i]) | $($r.residual[$i].ToString('+0;-0;0')) |") }
    $null = $sb.AppendLine()
    $p = $r.poses; $c = $r.checks
    $null = $sb.AppendLine("Shipper shaft at fwd $($r.shipper_fwd_up[0].ToString('0')) / up $($r.shipper_fwd_up[1].ToString('0')) mm; dipper pitch $($r.dipper_pitch_deg.ToString('0.0')) deg nose-up. Poses: digging radius at q3 $($p.q_Rdig.ToString('0.0')) deg; height of cut and dumping height at q3 $($p.q_Hcut.ToString('0.0')) / $($p.q_Hdump.ToString('0.0')) deg, d4 $($p.d_Hcut.ToString('0')) / $($p.d_Hdump.ToString('0')) mm; floor radius at q3 $($p.q_Rfloor.ToString('0.0')) deg.")
    $null = $sb.AppendLine("Checks: tip $($c.tip_above_floor_at_lower_limit_mm.ToString('0')) mm above the floor at the handle's lower limit (0 = reaches it); least hoist rope run at the top handle angle $($c.rope_run_min_mm.ToString('0')) mm (at d4 $($c.rope_run_min_at_d4.ToString('0'))); handle legs' rear end $($c.handle_rear_behind_saddle_mm.ToString('0')) mm behind the saddle at full crowd; boom half-depth at the shipper shaft $($c.boom_half_depth_at_shipper_mm.ToString('0')) mm.")
    if ($r.singular_values_mm.Count -gt 0) {
        $null = $sb.AppendLine(); $null = $sb.AppendLine('Singular values (mm of range per 100 mm or 1 deg of parameter), largest first, with their directions in (' + ($r.keys -join ', ') + '); a small value is a combination the ranges hardly see:')
        for ($k = 0; $k -lt $r.singular_values_mm.Count; $k++) { $null = $sb.AppendLine("- $($r.singular_values_mm[$k].ToString('0.0')): [$($r.singular_directions[$k] -join ', ')]") }
    }
    $null = $sb.AppendLine()
}
$outMd = Join-Path $here 'front_end_fit.md'; $outJs = Join-Path $here 'front_end_fit.json'
[IO.File]::WriteAllText($outMd, $sb.ToString())
[IO.File]::WriteAllText($outJs, ($results | ConvertTo-Json -Depth 6))
Write-Host "report: $outMd"
