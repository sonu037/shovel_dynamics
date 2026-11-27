# build_wk20_envelope.ps1 - builds the TZ WK-20 (Machine B) CAD model in SolidWorks.
# Location: structural/machine_b/cad/ (see README.md there). Layout:
#   params/  wk20_envelope_params.json (v01), _v02.json, _v03.json  - every number, tagged V/D/A/P (see each file's _about)
#   notes/   CAD prompt, v02 findings, v03 notes;  report/  PDF reports and their generators
#   models/<version folder>/  everything the script generates for that version, in three numbered folders:
#     v01_simple_envelope, v02_shape_details, v03_full_detail_parts  (see $verFolder below)
#       1_full_machine/  WK20_full_machine_<ver> (.SLDASM for v03, one .SLDPRT for v01/v02) + .STEP, _drawing.SLDDRW/.PDF,
#                        _picture.png, _checks.md (and for v03 the rope parts of this pose)
#       2_motion_study/  WK20_motion_study_<ver>.SLDASM, _keyframes.png, _checks.md and its rope parts
#       3_parts/         the component parts, named for what they are (WK20_lower_works_<ver>, WK20_dipper_door_<ver>, ...)
# Run (from this folder):
#   powershell -ExecutionPolicy Bypass -File .\build_wk20_envelope.ps1 -ParamFile wk20_envelope_params_v03.json -Version v03
#   ... -Mode motion            motion assembly and the live cycle
#   v01/v02: -ParamFile wk20_envelope_params.json -Version v01 (or _v02.json / v02); options -Q3, -D4, -PauseMs, -Brand, -Force, -OutDir
# v03 = component parts + assemblies (production CAD structure): each part in 3_parts carries a fingerprint (<file>.buildinfo)
#   of the parameters it read and the code that builds it; unchanged parts are opened from disk instead of re-sketched;
#   -Force rebuilds all. The full-machine assembly is checked at the design pose; the motion study adds the ground and runs
#   the dig cycle, propel, belts and door.
#   Every build first closes the documents earlier builds left open, and closes its part windows when done.
# SolidWorks is started (or reused) visibly, so each component can be watched as it is built, and is left open.
# Written by Claude (AI) on 2026-11-25 for project MT-189; the model is NOT FOR PUBLICATION while A values remain.
param(
  [ValidateSet('static', 'motion')][string]$Mode = 'static',
  [string]$ParamFile = 'wk20_envelope_params.json',
  [string]$OutDir = '',
  [double]$Q3 = [double]::NaN,
  [double]$D4 = [double]::NaN,
  [int]$PauseMs = 300,
  [string]$Version = 'v01',
  [string]$Brand = 'SONU',     # v03: text of the name plate on the house (branding); '' for none
  [switch]$Force               # v03: rebuild every part even if its fingerprint is unchanged
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$verFolder = @{ v01 = 'v01_simple_envelope'; v02 = 'v02_shape_details'; v03 = 'v03_full_detail_parts'; v04 = 'v04_machinery_details' }[$Version]
if (-not $verFolder) { $verFolder = $Version }
$outDir = if ($OutDir) { $OutDir } else { Join-Path (Join-Path $here 'models') $verFolder }   # models/<version folder>/
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# --- parameters (params/ folder; a path relative to this folder also works) ------------------------
$pf = Join-Path (Join-Path $here 'params') $ParamFile
if (-not (Test-Path $pf)) { $pf = Join-Path $here $ParamFile }
$json = Get-Content $pf -Raw | ConvertFrom-Json
$Params = New-Object 'System.Collections.Generic.Dictionary[string,double]'
foreach ($grp in 'V', 'D', 'A', 'P', 'G') { if (-not $json.$grp) { continue }; foreach ($entry in $json.$grp.PSObject.Properties) { $Params[$entry.Name] = [double]$entry.Value.value } }
if (-not [double]::IsNaN($Q3)) { $Params['P_q3'] = $Q3 }
if (-not [double]::IsNaN($D4)) { $Params['P_d4'] = $D4 }

# --- find the newest registered SolidWorks and its API assemblies ---------------------------
$clsid = (Get-ItemProperty 'Registry::HKEY_CLASSES_ROOT\SldWorks.Application\CLSID').'(default)'
$exe = ((Get-ItemProperty "Registry::HKEY_CLASSES_ROOT\CLSID\$clsid\LocalServer32").'(default)' -replace '"', '') -replace '\s+/.*$', ''
$exe = (Get-Item $exe).FullName
$api = Join-Path (Split-Path $exe) 'api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll')
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')

$cs = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.Threading;
using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks;
using SolidWorks.Interop.swconst;

public class Seg { public double[] A, B, M; public Seg(double[] a, double[] b, double[] m) { A = a; B = b; M = m; } }

public static class WK20
{
    const double MM = 0.001;
    static SldWorks sw; static ModelDoc2 doc; static PartDoc part; static MathUtility mu; static Modeler mdl;
    static Dictionary<string, double> P;
    static int pauseMs;
    static List<string> checks = new List<string>();
    static List<string> notes = new List<string>();
    static int nPass = 0, nFail = 0, step = 0;
    static double[] O3, FOOT, SHV, UB, NB, U, NV;

    static void Log(string s) { Console.WriteLine(DateTime.Now.ToString("HH:mm:ss") + "  " + s); }
    static double V(string k) { double v; if (!P.TryGetValue(k, out v)) throw new Exception("missing parameter " + k); if (usedKeys != null) usedKeys.Add(k); return v; }
    static double Vd(string k, double def) { double v; if (usedKeys != null) usedKeys.Add(k); return P.TryGetValue(k, out v) ? v : def; }

    // ---------- v03 part reuse: fingerprint = parameters read while building + source of the functions that build the part ----------
    public static string Source = "";
    public static bool Force = false;
    static HashSet<string> usedKeys = null;                 // records every parameter read while a part is built
    static HashSet<string> GEOKEYS = new HashSet<string>(); // parameters read by Geometry() (every part depends on them)
    static readonly string[] COMMON = { "Draw", "ToSk", "Extrude", "FeatBodies", "Name", "SideName", "Side", "Plan", "Cyl", "LatSolid", "SideRect", "LatRect",
        "Stadium", "Poly", "SidePoly", "PlanRect", "SideM", "PlanM", "LatM", "P2", "Add", "Mul", "Boom", "Hnd", "Geometry", "Colorize", "AssignMaterials",
        "MatRow", "SavePart", "NewPart", "OffsetPlane", "AxisFromPlanes", "PointFromAxisPlane", "@MATS" };
    static readonly string[] BELT = { "CR", "CXR", "CXF", "CRP", "BeltLen", "ShoePitch", "BeltU0", "PathPose", "Place", "ShoeLoops", "WheelR", "CircleLoop",
        "TumblerLoops", "IdlerLoops", "ShoePin" };
    static string[] Cat(string[] a, params string[] b) { var l = new List<string>(a); l.AddRange(b); return l.ToArray(); }
    static string MethodText(string name)
    {   // every declaration of a static method with this name, from its signature line to its closing brace
        var sb = new StringBuilder();
        var rx = new System.Text.RegularExpressions.Regex(@"^[ \t]*(public[ \t]+)?static[ \t]+[^=;(\r\n]*?\b" + System.Text.RegularExpressions.Regex.Escape(name) + @"[ \t]*\(", System.Text.RegularExpressions.RegexOptions.Multiline);
        foreach (System.Text.RegularExpressions.Match m in rx.Matches(Source))
        {
            int open = Source.IndexOf('{', m.Index); if (open < 0) continue;
            int depth = 0, k = open;
            for (; k < Source.Length; k++) { if (Source[k] == '{') depth++; else if (Source[k] == '}') { depth--; if (depth == 0) break; } }
            sb.Append(Source.Substring(m.Index, Math.Min(Source.Length, k + 1) - m.Index)).Append('\n');
        }
        return sb.ToString();
    }
    static string MatsText()
    {   // the materials table declaration (anchored at the start of its line, so this function's own text is not matched)
        var m = System.Text.RegularExpressions.Regex.Match(Source, @"^[ \t]*static[ \t]+readonly[ \t]+string\[,\][ \t]+MATS[ \t]*=", System.Text.RegularExpressions.RegexOptions.Multiline);
        if (!m.Success) return ""; int b = Source.IndexOf("} };", m.Index); return b < 0 ? "" : Source.Substring(m.Index, b - m.Index);
    }
    static string Fingerprint(string[] methods, IEnumerable<string> keys, string extra)
    {
        var sb = new StringBuilder();
        foreach (var m in Cat(COMMON, methods)) sb.Append(m == "@MATS" ? MatsText() : MethodText(m)).Append('\n');
        var kl = new List<string>(keys); kl.Sort(StringComparer.Ordinal);
        foreach (var k in kl) { double v; sb.Append(k).Append('=').Append(P.TryGetValue(k, out v) ? v.ToString("R", System.Globalization.CultureInfo.InvariantCulture) : "-").Append(';'); }
        sb.Append(extra).Append("|detail=").Append(DETAIL);
        using (var sha = System.Security.Cryptography.SHA256.Create())
            return BitConverter.ToString(sha.ComputeHash(Encoding.UTF8.GetBytes(sb.ToString()))).Replace("-", "").Substring(0, 20);
    }
    // open the saved part if its fingerprint still matches; otherwise build it, save it and write its fingerprint
    static string PartOrReuse(string dir, string name, string[] methods, string extra, Action build, out ModelDoc2 pd)
    {
        string path = Path.Combine(dir, name + ".SLDPRT"), info = path + ".buildinfo";
        pd = null;
        if (!Force && !File.Exists(path))
        {   // a new version starts from the earlier versions' library: an identical part (same fingerprint) is copied, not rebuilt
            string src = CarryOver(dir, name, methods, extra);
            if (src != null) Log("carried over " + Path.GetFileName(src) + " as " + name + ".SLDPRT (unchanged since that version)");
        }
        if (!Force && File.Exists(path) && File.Exists(info))
        {
            var lines = File.ReadAllLines(info);
            if (lines.Length >= 2)
            {
                var keys = new HashSet<string>(lines[1].Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries)); foreach (var k in GEOKEYS) keys.Add(k);
                if (Fingerprint(methods, keys, extra) == lines[0])
                {
                    int err = 0, warn = 0;
                    pd = sw.OpenDoc6(path, (int)swDocumentTypes_e.swDocPART, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref err, ref warn);
                    if (pd != null) { doc = pd; part = (PartDoc)pd; partsReused.Add(name); Log("reused " + name + ".SLDPRT (unchanged: same parameters and code)"); return path; }
                    Log("  " + name + ": could not be opened (error " + err + "), rebuilding");
                }
                else Log("  " + name + ": parameters or code changed, rebuilding");
            }
        }
        usedKeys = new HashSet<string>(GEOKEYS);
        NewPart(); build();
        var used = usedKeys; usedKeys = null;
        string h = Fingerprint(methods, used, extra);
        string p = SavePart(dir, name);
        var kl = new List<string>(used); kl.Sort(StringComparer.Ordinal);
        File.WriteAllLines(p + ".buildinfo", new[] { h, string.Join(",", kl.ToArray()) });
        partsBuilt.Add(name); pd = doc; return p;
    }
    static List<string> partsReused = new List<string>(), partsBuilt = new List<string>();
    public static string VERSFX = "";   // "_v04" etc.: the version suffix of the part names being built
    // look in the other version folders (models/<version>/3_parts) for the same part with a matching fingerprint; copy the newest match
    static string CarryOver(string dir, string name, string[] methods, string extra)
    {
        if (VERSFX == "" || !name.EndsWith(VERSFX)) return null;
        string baseName = name.Substring(0, name.Length - VERSFX.Length);
        var verDir = Directory.GetParent(dir); if (verDir == null || verDir.Parent == null) return null;
        var others = Directory.GetDirectories(verDir.Parent.FullName); Array.Sort(others); Array.Reverse(others);
        foreach (var vd in others)
        {
            string pd2 = Path.Combine(vd, "3_parts");
            if (!Directory.Exists(pd2) || string.Equals(Path.GetFullPath(pd2).TrimEnd('\\'), Path.GetFullPath(dir).TrimEnd('\\'), StringComparison.OrdinalIgnoreCase)) continue;
            foreach (var f in Directory.GetFiles(pd2, baseName + "_v*.SLDPRT"))
            {
                string inf = f + ".buildinfo"; if (!File.Exists(inf)) continue;
                var lines = File.ReadAllLines(inf); if (lines.Length < 2) continue;
                var keys = new HashSet<string>(lines[1].Split(new[] { ',' }, StringSplitOptions.RemoveEmptyEntries)); foreach (var k in GEOKEYS) keys.Add(k);
                if (Fingerprint(methods, keys, extra) != lines[0]) continue;
                string dst = Path.Combine(dir, name + ".SLDPRT"); File.Copy(f, dst); File.Copy(inf, dst + ".buildinfo");
                return f;
            }
        }
        return null;
    }
    // save the rope parts after their length is set by the pose: the assembly save does not save its modified parts
    static void SaveRopeParts(params ModelDoc2[] docs)
    {
        foreach (var d in docs) { int e = 0, w = 0; bool ok = d.Save3(1, ref e, ref w); Log("saved rope part " + Path.GetFileName(d.GetPathName()) + ": " + (ok ? "ok" : "error " + e)); }
    }
    // v04: hoist rope part that wraps over its sheave groove. Origin at the front tangent point, +x along the rope towards the sheave:
    // a straight run back to the bail (x = -L) and a revolve about the sheave axis (y = h, parallel to z) by the wrap angle, ending
    // where the back fall starts. The pose drives L (extrusion D1) and the wrap angle (revolve angle).
    static Feature WrapRopePart(out Dimension wrapDim)
    {
        double r = V("A_hoist_rope_dia") / 2;
        var T0 = Tangent(BAIL); double th0 = Math.Atan2(T0[1] - BAIL[1], T0[0] - BAIL[0]);
        double h = (SHV[0] - T0[0]) * -Math.Sin(th0) + (SHV[1] - T0[1]) * Math.Cos(th0);   // sheave centre in the rope's local y: +/- RS
        NewPart(); doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, r * MM);
        var rf = doc.FeatureManager.FeatureExtrusion2(true, false, true, (int)swEndConditions_e.swEndCondBlind, 0, 1000 * MM, 0, false, false, false, false, 0, 0,
            false, false, false, false, false, true, true, (int)swStartConditions_e.swStartSketchPlane, 0, false);   // reversed: x from -L to 0
        if (rf == null) throw new Exception("rope extrusion failed");
        Name(rf, FeatBodies(rf), "Hoist_rope");
        doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); var xf = (MathTransform)((Sketch)doc.SketchManager.ActiveSketch).ModelToSketchTransform;
        var o0 = ToSk(xf, new double[] { 0, 0, 0 }); doc.SketchManager.CreateCircleByRadius(o0[0], o0[1], 0, r * MM);
        var a0 = ToSk(xf, new double[] { 0, h * MM, -0.2 }); var a1 = ToSk(xf, new double[] { 0, h * MM, 0.2 });
        doc.SketchManager.CreateCenterLine(a0[0], a0[1], 0, a1[0], a1[1], 0);
        double alpha0 = WrapAngle(T0);
        var wf = doc.FeatureManager.FeatureRevolve2(true, true, false, false, false, false, (int)swEndConditions_e.swEndCondBlind, (int)swEndConditions_e.swEndCondBlind,
            alpha0, 0, false, false, 0, 0, 0, 0, 0, true, true, true);
        if (wf == null) throw new Exception("rope wrap (revolve) failed");
        wf.Name = "Hoist_rope_wrap";
        // the far end must lie where the rope arrives after turning by alpha about the sheave axis, towards the sheave side (sign of h)
        double[] want = { Math.Abs(h) * Math.Sin(alpha0), h * (1 - Math.Cos(alpha0)) };
        Func<double> endErr = () =>
        {
            double best = 1e9;
            foreach (var bd in FeatBodies(wf)) foreach (var c in CapCentres(bd)) if (c[0] > -500) best = Math.Min(best, Math.Sqrt(Math.Pow(c[0] - want[0], 2) + Math.Pow(c[1] - want[1], 2) + c[2] * c[2]));
            return best;
        };
        if (endErr() > 1)
        {   // revolved the other way round: reverse it
            var def = (RevolveFeatureData2)wf.GetDefinition(); def.AccessSelections(doc, null); def.ReverseDirection = !def.ReverseDirection; wf.ModifyDefinition(def, doc, null);
            doc.EditRebuild3();
        }
        double e1 = endErr(); if (e1 > 1) throw new Exception(string.Format("rope wrap ends {0:0.0} mm from the expected point", e1));
        foreach (var bd in FeatBodies(wf)) { try { bd.Name = "Hoist_rope"; } catch { } }
        wrapDim = null;
        for (var dd = (DisplayDimension)wf.GetFirstDisplayDimension(); dd != null && wrapDim == null; dd = (DisplayDimension)wf.GetNextDisplayDimension(dd))
        { var dm = (Dimension)dd.GetDimension2(0); if (dm != null && Math.Abs(((double[])dm.GetSystemValue3((int)swInConfigurationOpts_e.swThisConfiguration, null))[0] - alpha0) < 1e-6) wrapDim = dm; }
        if (wrapDim == null) throw new Exception("rope wrap angle dimension not found");
        Log(string.Format("hoist rope part: straight run plus a wrap of {0:0.0} deg over the sheave groove (h = {1:0} mm)", alpha0 * 180 / Math.PI, h));
        return rf;
    }
    // the rope part as it is ON DISK: a copy is opened (the original stays open in the assembly) and its body length measured
    // (a wrapped hoist rope: the straight run, from the bail cap at x = -L to the part origin)
    static double SavedRopeLength(string partPath, bool wrapped = false)
    {
        string tmp = Path.Combine(Path.GetTempPath(), "wk20_ropecheck_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".SLDPRT");
        File.Copy(partPath, tmp); double L = -1; int e = 0, w = 0;
        try
        {
            var d = sw.OpenDoc6(tmp, (int)swDocumentTypes_e.swDocPART, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w);
            if (d != null)
            {
                var bodies = (object[])((PartDoc)d).GetBodies2((int)swBodyType_e.swSolidBody, false);
                if (bodies != null && bodies.Length > 0)
                {
                    if (wrapped) { foreach (var c in CapCentres((Body2)bodies[0])) L = Math.Max(L, -c[0]); }
                    else { var bx = (double[])((Body2)bodies[0]).GetBodyBox(); L = (bx[3] - bx[0]) / MM; }
                }
                sw.CloseDoc(d.GetTitle());
            }
        }
        finally { try { File.Delete(tmp); } catch { } }
        return L;
    }
    // rope checks measured on the built rope bodies (end-cap centres) against the measured sheave and equalizer-pin bodies
    static double[] Centroid(Body2 b) { var m = (double[])b.GetMassProperties(1.0); return new[] { m[0] / MM, m[1] / MM, m[2] / MM }; }
    static List<double[]> CapCentres(Body2 b)
    {   // centres of the planar end faces (the box of a flat disc is centred on the disc)
        var l = new List<double[]>();
        foreach (var o in (object[])b.GetFaces())
        {
            var f = (Face2)o; if (!((Surface)f.GetSurface()).IsPlane()) continue;
            var x = (double[])f.GetBox(); l.Add(new[] { (x[0] + x[3]) / 2 / MM, (x[1] + x[4]) / 2 / MM, (x[2] + x[5]) / 2 / MM });
        }
        return l;
    }
    static void RopeChecks(Dictionary<string, Body2> bd, double[] latchW, double[] tripW)
    {
        double worstLen = 0, worstLow = 0, worstTop = 0, worstTan = 0, worstJoin = 0; int n = 0; bool wrapped = RopeWrap();
        var pin = Centroid(bd["Equalizer_pin"]);
        var fallTops = new List<double[]>();   // upper ends of the back falls (at the sheave)
        foreach (var kv in bd) if (kv.Key.StartsWith("Hoist_backfall")) { var cf = CapCentres(kv.Value); if (cf.Count == 2) fallTops.Add(cf[0][1] > cf[1][1] ? cf[0] : cf[1]); }
        foreach (var kv in bd)
        {
            if (!kv.Key.StartsWith("Hoist_rope")) continue;
            var caps = CapCentres(kv.Value); if (caps.Count != 2) { worstLen = 1e9; worstJoin = 1e9; continue; }
            var lo = caps[0][1] < caps[1][1] ? caps[0] : caps[1]; var up = caps[0][1] < caps[1][1] ? caps[1] : caps[0];
            var shv = Centroid(bd[up[2] > 0 ? SideName("Sheave_L") : SideName("Sheave_R")]);   // the sheave on the rope's side
            worstLow = Math.Max(worstLow, Math.Sqrt(Math.Pow(lo[0] - pin[0], 2) + Math.Pow(lo[1] - pin[1], 2)));
            worstTop = Math.Max(worstTop, Math.Abs(Math.Sqrt(Math.Pow(up[0] - shv[0], 2) + Math.Pow(up[1] - shv[1], 2)) - RopeR()));
            if (!wrapped)
            {
                double dP = Math.Sqrt(Math.Pow(pin[0] - shv[0], 2) + Math.Pow(pin[1] - shv[1], 2)), need = Math.Sqrt(Math.Max(0, dP * dP - RS * RS));
                double ux = up[0] - lo[0], uy = up[1] - lo[1], L = Math.Sqrt(ux * ux + uy * uy);
                worstLen = Math.Max(worstLen, Math.Abs(L - need));
                worstTan = Math.Max(worstTan, Math.Abs(Math.Abs((shv[0] - lo[0]) * uy - (shv[1] - lo[1]) * ux) / L - RS));
            }
            else
            {   // straight run: the line through the bail end along its end-face normal must be tangent to the pitch circle;
                // the wrap's far end must meet a back fall's upper end (one continuous rope from the bail to the drum)
                double[] nrm = null;
                foreach (var o in (object[])kv.Value.GetFaces())
                {
                    var f = (Face2)o; if (!((Surface)f.GetSurface()).IsPlane()) continue; var x = (double[])f.GetBox();
                    if (Math.Abs((x[1] + x[4]) / 2 / MM - lo[1]) < 1) nrm = (double[])f.Normal;
                }
                if (nrm == null) { worstTan = 1e9; }
                else { double ux = -nrm[0], uy = -nrm[1], ul = Math.Sqrt(ux * ux + uy * uy); worstTan = Math.Max(worstTan, Math.Abs(Math.Abs((shv[0] - lo[0]) * uy - (shv[1] - lo[1]) * ux) / ul - RopeR())); }
                double gap = 1e9; foreach (var ft in fallTops) gap = Math.Min(gap, Math.Sqrt(Math.Pow(ft[0] - up[0], 2) + Math.Pow(ft[1] - up[1], 2) + Math.Pow(ft[2] - up[2], 2)));
                worstJoin = Math.Max(worstJoin, gap);
            }
            n++;
        }
        Check("Hoist ropes found in the assembly (measured)", HoistLats().Length, n, 0, "ropes");
        if (!wrapped) Check("Hoist ropes reach the sheave: length vs tangent length (worst, measured)", 0, worstLen, 2, "mm");
        Check("Hoist ropes: lower end at the equalizer pin (worst, measured)", 0, worstLow, 2, "mm");
        Check(wrapped ? "Hoist ropes: wrap over the sheave ends on the pitch circle (worst, measured)" : "Hoist ropes: upper end on the sheave pitch circle (worst, measured)", 0, worstTop, 2, "mm");
        Check(wrapped ? "Hoist ropes: straight run tangent to the sheave (worst, measured from the bail end face)" : "Hoist ropes: tangent to the sheave (worst, measured)", 0, worstTan, 2, "mm");
        if (wrapped) Check("Hoist ropes: wrap meets its back fall to the drum (worst gap, measured)", 0, worstJoin, 2, "mm");
        var tc = CapCentres(bd["Trip_rope"]); double worstTrip = 1e9;
        if (tc.Count == 2)
        {
            Func<double[], double[], double> d3 = (a, b) => Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2) + Math.Pow(a[2] - b[2], 2));
            worstTrip = Math.Min(Math.Max(d3(tc[0], latchW), d3(tc[1], tripW)), Math.Max(d3(tc[1], latchW), d3(tc[0], tripW)));
        }
        Check("Trip rope: ends at the door latch and the boom anchor (worst end, measured)", 0, worstTrip, 2, "mm");
    }
    // document hygiene: close what earlier builds left open (saved files under cad\out or a Claude scratchpad, and unsaved parts the
    // scripts made, recognised by their features). Unsaved assemblies/drawings and anything else are left alone.
    static readonly string[] SCRIPT_FEATURES = { "Shoe_L_01", "Shoe_R_01", "Crawler_L", "Crawler_frame_R", "Deck", "Boom_main", "Handle_R", "Shoe", "Shoe_plate", "Hoist_rope",
        "Trip_rope", "Ground_dark", "Tumbler", "Idler", "Dipper_door", "Saddle_R", "Boss-Extrude150" };
    static void CloseBuildDocs()
    {   // SolidWorks can hand back a stale handle for a document that was closed a moment ago: skip it, and retry the list once
        for (int attempt = 0; attempt < 3; attempt++)
        {
            try { CloseBuildDocsOnce(); return; }
            catch (COMException ex) { Log("document list not ready (" + ex.Message.Split('(')[0].Trim() + "), retrying"); Thread.Sleep(2000); }
        }
        Log("could not tidy open documents; continuing");
    }
    static void CloseBuildDocsOnce()
    {
        var open = (object[])sw.GetDocuments(); if (open == null) return;
        var list = new List<KeyValuePair<int, ModelDoc2>>();
        foreach (var o in open) { try { var d = (ModelDoc2)o; list.Add(new KeyValuePair<int, ModelDoc2>(d.GetType(), d)); } catch (COMException) { } }
        list.Sort((a, b) => b.Key.CompareTo(a.Key));   // drawings, then assemblies, then parts
        int n = 0;
        foreach (var kv in list)
        {
            try
            {
                var d = kv.Value; string t = d.GetTitle(), p = d.GetPathName().ToLowerInvariant(); bool mine = false;
                if (p != "") mine = (p.Contains("shovel-dynamics") && (p.Contains(@"\cad\out\") || p.Contains(@"\cad\models\"))) || p.Contains(@"\appdata\local\temp\claude\");
                else if (kv.Key == (int)swDocumentTypes_e.swDocPART) foreach (var f in SCRIPT_FEATURES) if (((PartDoc)d).FeatureByName(f) != null) { mine = true; break; }
                if (mine) { sw.CloseDoc(t); n++; }
            }
            catch (COMException) { }   // stale handle: that document is already gone
        }
        if (n > 0) Log("Closed " + n + " documents left open by earlier builds (SolidWorks keeps fewer windows and less memory).");
    }

    // ---------- small 2D helpers (mm) ----------
    static double[] P2(double x, double y) { return new double[] { x, y }; }
    static double[] Add(double[] a, double[] b) { return new double[] { a[0] + b[0], a[1] + b[1] }; }
    static double[] Mul(double[] a, double k) { return new double[] { a[0] * k, a[1] * k }; }
    static double[] Boom(double s, double n) { return Add(Add(FOOT, Mul(UB, s)), Mul(NB, n)); }   // boom frame
    static double[] Hnd(double s, double n) { return Add(Add(O3, Mul(U, s)), Mul(NV, n + HOFF)); }      // handle frame (axis HOFF above the shipper shaft)
    static double HOFF = 0;   // v04: handle axis height above the shipper shaft axis, so the rack rides on the shipper pinions (Rasuli's a3)

    // ---------- sketch helpers ----------
    static double[] SideM(double[] p) { return new double[] { p[0] * MM, p[1] * MM, 0 }; }          // (fwd, up)
    static double[] PlanM(double fwd, double lat) { return new double[] { fwd * MM, 0, lat * MM }; }
    static List<Seg> Poly(List<double[]> m)
    {
        var L = new List<Seg>();
        for (int i = 0; i < m.Count; i++) L.Add(new Seg(m[i], m[(i + 1) % m.Count], null));
        return L;
    }
    static List<Seg> SidePoly(params double[][] pts)
    {
        var m = new List<double[]>(); foreach (var p in pts) m.Add(SideM(p)); return Poly(m);
    }
    static List<Seg> PlanRect(double f0, double f1, double l0, double l1)
    {
        return Poly(new List<double[]> { PlanM(f0, l0), PlanM(f1, l0), PlanM(f1, l1), PlanM(f0, l1) });
    }
    static void Draw(string plane, List<List<Seg>> loops)
    {
        doc.ClearSelection2(true);
        if (!doc.Extension.SelectByID2(plane, "PLANE", 0, 0, 0, false, 0, null, 0)) throw new Exception("cannot select " + plane);
        doc.SketchManager.InsertSketch(true);
        var sk = (Sketch)doc.SketchManager.ActiveSketch;
        var xf = (MathTransform)sk.ModelToSketchTransform;
        foreach (var loop in loops)
            foreach (var s in loop)
            {
                var a = ToSk(xf, s.A); var b = ToSk(xf, s.B);
                if (s.M == null) doc.SketchManager.CreateLine(a[0], a[1], 0, b[0], b[1], 0);
                else { var c = ToSk(xf, s.M); doc.SketchManager.Create3PointArc(a[0], a[1], 0, b[0], b[1], 0, c[0], c[1], 0); }
            }
    }
    static double[] ToSk(MathTransform xf, double[] m)
    {
        var p = (MathPoint)mu.CreatePoint(m); p = (MathPoint)p.MultiplyTransform(xf); return (double[])p.ArrayData;
    }

    // Extrude the open sketch so the solid spans [a, b] mm along the plane normal (+Z for Front, +Y for Top).
    static Feature Extrude(double a, double b, bool merge)
    {
        int t0; double off; bool flip;
        if (Math.Abs(a) < 1e-9) { t0 = (int)swStartConditions_e.swStartSketchPlane; off = 0; flip = false; }
        else if (a > 0) { t0 = (int)swStartConditions_e.swStartOffset; off = a * MM; flip = false; }
        else { t0 = (int)swStartConditions_e.swStartOffset; off = -a * MM; flip = true; }
        var f = doc.FeatureManager.FeatureExtrusion2(true, false, false, (int)swEndConditions_e.swEndCondBlind, 0, (b - a) * MM, 0,
            false, false, false, false, 0, 0, false, false, false, false, merge, true, true, t0, off, flip);
        if (f == null) throw new Exception("extrusion failed");
        return f;
    }
    static List<Body2> FeatBodies(Feature f)
    {
        var L = new List<Body2>(); var faces = (object[])f.GetFaces();
        if (faces == null) return L;
        foreach (var o in faces)
        {
            var b = (Body2)((Face2)o).GetBody(); bool seen = false;
            foreach (var e in L) if (e.Name == b.Name) seen = true;
            if (!seen) L.Add(b);
        }
        return L;
    }
    static double[] Ext(Body2 b, double dx, double dy, double dz)
    {
        double x, y, z; b.GetExtremePoint(dx, dy, dz, out x, out y, out z); return new double[] { x / MM, y / MM, z / MM };
    }
    // v03 (detail 3): +Z is the machine's RIGHT side, so the code's "_L" (written for +Z since v01) is renamed "_R" and vice versa.
    static string SideName(string n)
    {
        if (DETAIL < 3) return n;
        n = System.Text.RegularExpressions.Regex.Replace(n, "_L(?=_|$)", "_#R");
        n = System.Text.RegularExpressions.Regex.Replace(n, "_R(?=_|$)", "_L");
        return n.Replace("_#R", "_R");
    }
    static void Name(Feature f, List<Body2> bl, string name)
    {
        name = SideName(name);
        f.Name = name;
        for (int i = 0; i < bl.Count; i++) { try { bl[i].Name = bl.Count == 1 ? name : name + "_" + (i + 1); } catch { } }
    }
    static void Show(string what)
    {
        doc.ViewZoomtofit2(); doc.GraphicsRedraw2();
        Log(string.Format("[{0:00}] built {1}", ++step, what));
        if (pauseMs > 0) Thread.Sleep(pauseMs);
    }
    // side-profile solid (sketch on Front Plane) spanning lat [a, b]
    static List<Body2> Side(string name, List<List<Seg>> loops, double a, double b, bool merge)
    {
        Draw("Front Plane", loops);
        var f = Extrude(a, b, merge);
        var bl = FeatBodies(f);
        if (!merge) foreach (var bd in bl)
            {
                double z1 = Ext(bd, 0, 0, 1)[2], z0 = Ext(bd, 0, 0, -1)[2];
                if (Math.Abs(z1 - b) > 0.5 || Math.Abs(z0 - a) > 0.5) throw new Exception(string.Format("{0}: lat span {1:0.0}..{2:0.0}, expected {3}..{4}", name, z0, z1, a, b));
            }
        Name(f, bl, name);
        return bl;
    }
    // plan-profile solid (sketch on Top Plane) spanning up [a, b]
    static List<Body2> Plan(string name, List<List<Seg>> loops, double a, double b)
    {
        Draw("Top Plane", loops);
        var f = Extrude(a, b, false);
        var bl = FeatBodies(f);
        foreach (var bd in bl)
        {
            double y1 = Ext(bd, 0, 1, 0)[1], y0 = Ext(bd, 0, -1, 0)[1];
            if (Math.Abs(y1 - b) > 0.5 || Math.Abs(y0 - a) > 0.5) throw new Exception(string.Format("{0}: up span {1:0.0}..{2:0.0}, expected {3}..{4}", name, y0, y1, a, b));
        }
        Name(f, bl, name);
        return bl;
    }
    // round bar from p0 to p1 (mm, fwd/up/lat)
    static Body2 Cyl(string name, double[] p0, double[] p1, double dia)
    {
        double dx = p1[0] - p0[0], dy = p1[1] - p0[1], dz = p1[2] - p0[2], L = Math.Sqrt(dx * dx + dy * dy + dz * dz);
        var body = (Body2)mdl.CreateBodyFromCyl(new double[] { p0[0] * MM, p0[1] * MM, p0[2] * MM, dx / L, dy / L, dz / L, dia / 2 * MM, L * MM });
        var f = (Feature)part.CreateFeatureFromBody3(body, false, (int)swCreateFeatureBodyOpts_e.swCreateFeatureBodySimplify);
        if (f == null) throw new Exception("cylinder failed: " + name);
        var bl = FeatBodies(f); Name(f, bl, name);
        return bl[0];
    }

    // ---------- checks ----------
    static void Check(string item, double target, double measured, double tol, string unit)
    {
        bool ok = Math.Abs(measured - target) <= tol; if (ok) nPass++; else nFail++;
        checks.Add(string.Format("| {0} | {1:0.###} | {2:0.###} | +/-{3} {4} | {5} |", item, target, measured, tol, unit, ok ? "PASS" : "**FAIL**"));
        Log(string.Format("CHECK {0,-46} target {1,10:0.###}  measured {2,10:0.###}  {3}", item, target, measured, ok ? "PASS" : "FAIL"));
    }

    static Dictionary<string, Body2> AllBodies()
    {
        var d = new Dictionary<string, Body2>();
        foreach (var o in (object[])part.GetBodies2((int)swBodyType_e.swSolidBody, false)) { var b = (Body2)o; d[b.Name] = b; }
        return d;
    }

    // default template from SolidWorks options, or the standard ProgramData template for this major version
    static string Template(swUserPreferenceStringValue_e pref, string file)
    {
        string t = sw.GetUserPreferenceStringValue((int)pref);
        if (!string.IsNullOrEmpty(t) && File.Exists(t)) return t;
        int major; int.TryParse(sw.RevisionNumber().Split('.')[0], out major);
        string f = Path.Combine(System.Environment.GetFolderPath(System.Environment.SpecialFolder.CommonApplicationData), "SolidWorks", "SOLIDWORKS " + (1992 + major), "templates", file);
        if (!File.Exists(f)) throw new Exception("no template found: " + f);
        sw.SetUserPreferenceStringValue((int)pref, f);
        return f;
    }

    // tooth-tip position for a pose (same formulas as the model)
    static double[] Tip(double qdeg, double d4)
    {
        double q = qdeg * Math.PI / 180, s = d4 + V("A_dip_len") + V("A_tooth_len"), n = V("A_dip_n_bot") + V("A_tooth_ht") / 2 + HOFF;
        return new double[] { O3[0] + s * Math.Cos(q) - n * Math.Sin(q), O3[1] + s * Math.Sin(q) + n * Math.Cos(q) };
    }

    // ================= geometry stages (shared by the static model and the motion assembly) =================
    // All coordinates in mm: fwd = X, up = Y, lat = Z. Handle frame: U, NV (set by Geometry()); crowd D4.
    // DETAIL 1 = v01 envelope (unchanged), DETAIL 2 = v02 shape upgrades (notes/v02_realism_findings.md).
    static double D4, RS, WD, NBOT, NTOP; static int NT;
    static double[] EYE, BAIL, TANG;
    static int DETAIL = 1;
    static bool Has(string k) { if (usedKeys != null) usedKeys.Add(k); return P.ContainsKey(k); }

    static void Geometry(double q3deg)
    {
        double ang = V("V_boom_ang") * Math.PI / 180; RS = V("V_sheave_dia") / 2;
        UB = P2(Math.Cos(ang), Math.Sin(ang)); NB = P2(-Math.Sin(ang), Math.Cos(ang));
        SHV = P2(V("V_sheave_clear_fwd") - RS, V("V_sheave_clear_up") - RS);
        FOOT = P2(SHV[0] - V("V_boom_len") * UB[0], SHV[1] - V("V_boom_len") * UB[1]);
        O3 = Boom(V("A_shipper_along"), 0);
        double q = q3deg * Math.PI / 180;
        U = P2(Math.Cos(q), Math.Sin(q)); NV = P2(-Math.Sin(q), Math.Cos(q));
        D4 = V("P_d4");
        DETAIL = Has("G_detail") ? (int)V("G_detail") : 1;
        // v04 (Rasuli 2013 Fig. 8): the rack's pitch line (half a tooth above the leg bottom) touches the shipper pinion's pitch circle
        HOFF = DETAIL >= 3 && Has("G_shipper_pinions") && V("G_shipper_pinions") > 0 ? V("A_crowd_pinion_pitch_r") + V("A_leg_dep") / 2 - V("A_rack_tooth") / 2 : 0;
    }

    // --- detail-2 helpers ---
    static double[] LatM(double up, double lat) { return new double[] { 0, up * MM, lat * MM }; }   // Right Plane (x = 0)
    static List<Body2> LatSolid(string name, List<List<Seg>> loops, double x0, double x1)
    {
        Draw("Right Plane", loops);
        var f = Extrude(x0, x1, false); var bl = FeatBodies(f); Name(f, bl, name); return bl;
    }
    static List<Seg> SideRect(double x0, double x1, double y0, double y1) { return SidePoly(P2(x0, y0), P2(x1, y0), P2(x1, y1), P2(x0, y1)); }
    static List<Seg> LatRect(double y0, double y1, double z0, double z1)
    {
        return Poly(new List<double[]> { LatM(y0, z0), LatM(y0, z1), LatM(y1, z1), LatM(y1, z0) });
    }
    static List<Seg> Stadium(double xc0, double xc1, double yc, double r)
    {   // stadium with semicircle centres (xc0, yc) and (xc1, yc), xc0 < xc1
        return new List<Seg> {
            new Seg(SideM(P2(xc0, yc - r)), SideM(P2(xc1, yc - r)), null),
            new Seg(SideM(P2(xc1, yc - r)), SideM(P2(xc1, yc + r)), SideM(P2(xc1 + r, yc))),
            new Seg(SideM(P2(xc1, yc + r)), SideM(P2(xc0, yc + r)), null),
            new Seg(SideM(P2(xc0, yc + r)), SideM(P2(xc0, yc - r)), SideM(P2(xc0 - r, yc))) };
    }
    // railing seen in a side profile: outer rectangle with post/rail openings (posts every 'pitch', top, mid and bottom rail)
    static List<List<Seg>> RailingLoops(Func<double, double, double[]> M, double a0, double a1, double y0, double h, double bar, double pitch)
    {
        var loops = new List<List<Seg>> { Poly(new List<double[]> { M(a0, y0), M(a1, y0), M(a1, y0 + h), M(a0, y0 + h) }) };
        int n = Math.Max(1, (int)Math.Round((a1 - a0) / pitch)); double p = (a1 - a0) / n, ym = y0 + h / 2;
        for (int i = 0; i < n; i++)
        {
            double b0 = a0 + i * p + bar / 2 + (i == 0 ? bar / 2 : 0), b1 = a0 + (i + 1) * p - bar / 2 - (i == n - 1 ? bar / 2 : 0);
            loops.Add(Poly(new List<double[]> { M(b0, y0 + bar), M(b1, y0 + bar), M(b1, ym - bar / 2), M(b0, ym - bar / 2) }));
            loops.Add(Poly(new List<double[]> { M(b0, ym + bar / 2), M(b1, ym + bar / 2), M(b1, y0 + h - bar), M(b0, y0 + h - bar) }));
        }
        return loops;
    }
    static double BoomH(double s)   // boom half-depth along the boom (taper)
    {
        double h0 = V("A_boom_neck") / 2, h1 = V("A_boom_dep_foot") / 2, h2 = V("A_boom_dep_point") / 2, sn = V("A_boom_neck_len"), sEnd = V("V_boom_len") - RS - V("A_boom_end_gap");
        return s <= sn ? h0 + (h1 - h0) * s / sn : h1 + (h2 - h1) * (s - sn) / (sEnd - sn);
    }

    // ---------- v03 (detail 3) helpers: belt path, track shoes, wheels ----------
    static bool MOTION = false;   // true while building the separate parts of the motion assembly
    // crawler belt: pitch line is a stadium (rear wheel centre xr, front xf, height r, pitch radius rp); u runs forward along the bottom run
    static double CR() { return V("A_track_ht") / 2; }
    static double CXR() { return -V("V_crawler_len") / 2 + CR(); }
    static double CXF() { return V("V_crawler_len") / 2 - CR(); }
    static double CRP() { return CR() - V("A_belt_t") / 2; }
    static double BeltLen() { return 2 * (CXF() - CXR()) + 2 * Math.PI * CRP(); }
    static double ShoePitch() { return BeltLen() / V("A_shoe_n"); }
    static double BeltU0() { return (CXF() - CXR()) + Math.PI * CRP() / 2; }   // shoe 1 centred on the front end
    static double[] PathPose(double u)   // returns x, y, tangent angle (rad)
    {
        double Ls = CXF() - CXR(), rp = CRP(), r = CR(), P = BeltLen();
        u = ((u % P) + P) % P;
        if (u < Ls) return new double[] { CXR() + u, r - rp, 0 };
        u -= Ls;
        if (u < Math.PI * rp) { double ph = -Math.PI / 2 + u / rp; return new double[] { CXF() + rp * Math.Cos(ph), r + rp * Math.Sin(ph), ph + Math.PI / 2 }; }
        u -= Math.PI * rp;
        if (u < Ls) return new double[] { CXF() - u, r + rp, Math.PI };
        u -= Ls;
        double ph2 = Math.PI / 2 + u / rp; return new double[] { CXR() + rp * Math.Cos(ph2), r + rp * Math.Sin(ph2), ph2 + Math.PI / 2 };
    }
    static double[] Place(double[] pose, double a, double b)   // local (along belt, inward) -> machine (fwd, up)
    {
        double c = Math.Cos(pose[2]), s = Math.Sin(pose[2]); return P2(pose[0] + a * c - b * s, pose[1] + a * s + b * c);
    }
    // track shoe side profile: trapezoid (shorter inner face) with a grouser bar on the ground face; local v = +t/2 is the inner face
    static List<List<Seg>> ShoeLoops(double[] pose)
    {
        double t = V("A_belt_t"), p = ShoePitch(), Lo = p - V("A_shoe_gap"), Li = Lo - 2 * V("A_shoe_inner_cut"), g = V("A_grouser_h"), gw = V("A_grouser_w");
        var pts = new List<double[]> { Place(pose, -Li / 2, t / 2), Place(pose, Li / 2, t / 2), Place(pose, Lo / 2, -(t / 2 - g)), Place(pose, gw / 2, -(t / 2 - g)),
            Place(pose, gw / 2, -t / 2), Place(pose, -gw / 2, -t / 2), Place(pose, -gw / 2, -(t / 2 - g)), Place(pose, -Lo / 2, -(t / 2 - g)) };
        var m = new List<double[]>(); foreach (var q in pts) m.Add(SideM(q)); return new List<List<Seg>> { Poly(m) };
    }
    static double WheelR() { return CR() - V("A_belt_t") - V("A_wheel_gap"); }
    static List<Seg> CircleLoop(double cx, double cy, double rad)
    {
        return new List<Seg> { new Seg(SideM(P2(cx + rad, cy)), SideM(P2(cx - rad, cy)), SideM(P2(cx, cy + rad))), new Seg(SideM(P2(cx - rad, cy)), SideM(P2(cx + rad, cy)), SideM(P2(cx, cy - rad))) };
    }
    static List<List<Seg>> TumblerLoops(double cx, double cy, double rot)   // drive tumbler with lugs (all points inside the wheel radius)
    {
        int n = (int)V("A_tumbler_lugs"); double ro = WheelR(), ri = ro - V("A_lug_depth"); var m = new List<double[]>();
        for (int k = 0; k < n; k++)
        {
            double a = rot + 2 * Math.PI * k / n, h = Math.PI / n;
            foreach (var pr in new[] { new[] { -0.80, ri }, new[] { -0.45, ro }, new[] { 0.45, ro }, new[] { 0.80, ri } })
                m.Add(SideM(P2(cx + pr[1] * Math.Cos(a + pr[0] * h), cy + pr[1] * Math.Sin(a + pr[0] * h))));
        }
        return new List<List<Seg>> { Poly(m) };
    }
    static List<List<Seg>> IdlerLoops(double cx, double cy, double rot)     // idler disc with lightening holes
    {
        var L = new List<List<Seg>> { CircleLoop(cx, cy, WheelR()) }; int n = (int)V("A_idler_holes"); double pr = V("A_idler_hole_pcd") / 2;
        for (int k = 0; k < n; k++) { double a = rot + 2 * Math.PI * k / n; L.Add(CircleLoop(cx + pr * Math.Cos(a), cy + pr * Math.Sin(a), V("A_idler_hole_dia") / 2)); }
        return L;
    }
    static void ShoePin(string name, double[] pose, double z0, double z1)
    {
        var c = Place(pose, ShoePitch() / 2, 0); double ins = V("A_track_pin_inset");
        Cyl(name, new double[] { c[0], c[1], z0 + ins }, new double[] { c[0], c[1], z1 - ins }, V("A_track_pin_dia"));
    }

    static void StageLower()
    {
        Log("--- Stage 1: lower works");
        double Lc = V("V_crawler_len"), r = V("A_track_ht") / 2, cl = V("D_track_cl_lat"), w = V("V_shoe_wid");
        if (DETAIL >= 2)
        {
            double t = V("A_belt_t"), gap = V("A_wheel_gap"), xr = -Lc / 2 + r, xf = Lc / 2 - r, rw = r - t - gap, rr = V("A_roller_dia") / 2;
            int nr = (int)V("A_roller_n"); double inset = V("A_cframe_inset");
            foreach (int side in new[] { 1, -1 })
            {
                string sfx = side > 0 ? "_L" : "_R"; double z0 = side * cl - w / 2, z1 = side * cl + w / 2;
                if (DETAIL >= 3)
                {   // v03: individual shoes with their track pins, lugged tumbler, holed idler (in the motion model these are separate moving parts)
                    if (!MOTION)
                    {
                        int ns = (int)V("A_shoe_n"); double pch = ShoePitch(), u0 = BeltU0() - Vd("P_belt", 0);
                        for (int i = 0; i < ns; i++)
                        {
                            var pose = PathPose(u0 + i * pch); string id = sfx + "_" + (i + 1).ToString("00");
                            Side("Shoe" + id, ShoeLoops(pose), z0, z1, false); ShoePin("Track_pin" + id, pose, z0, z1);
                            if ((i + 1) % 10 == 0) Show(string.Format("{0}: track shoes and pins {1}/{2}", SideName("Crawler" + sfx), i + 1, ns));
                        }
                        Side("Tumbler" + sfx, TumblerLoops(xr, r, 0), z0 + inset, z1 - inset, false);
                        Side("Idler" + sfx, IdlerLoops(xf, r, 0), z0 + inset, z1 - inset, false);
                    }
                }
                else
                {
                // shoe belt: outer stadium minus inner stadium
                var outer = Stadium(xr, xf, r, r); var inner = Stadium(xr, xf, r, r - t);
                Side("Crawler" + sfx, new List<List<Seg>> { outer, inner }, z0, z1, false);
                Cyl("Tumbler" + sfx, new double[] { xr, r, z0 + inset }, new double[] { xr, r, z1 - inset }, 2 * rw);           // drive tumbler (rear)
                Cyl("Idler" + sfx, new double[] { xf, r, z0 + inset }, new double[] { xf, r, z1 - inset }, 2 * rw);             // front idler
                }
                double xa = xr + rw + gap + rr, xb = xf - rw - gap - rr, rbt = Connections() ? V("A_roller_bracket_t") : 0;   // v04: room for the roller brackets
                for (int i = 0; i < nr; i++) { double x = xa + (xb - xa) * i / Math.Max(1, nr - 1); Cyl("Roller" + sfx + "_" + (i + 1), new double[] { x, t + gap + rr, z0 + inset + rbt }, new double[] { x, t + gap + rr, z1 - inset - rbt }, 2 * rr); }
                Side("Crawler_frame" + sfx, new List<List<Seg>> { SideRect(xr + rw + gap, xf - rw - gap, t + 2 * gap + 2 * rr, 2 * r - t - gap) }, z0 + inset, z1 - inset, false);
                double zin = side > 0 ? z0 : z1;   // inner face of this crawler
                double zg0 = Connections() ? side * (cl - w / 2 + inset - V("A_frame_end_plate_t")) : zin;   // v04: bolted to the tumbler bearing plate
                Cyl("Propel_gearcase" + sfx, new double[] { xr, r, zg0 }, new double[] { xr, r, zin - side * V("A_gearcase_len") }, V("A_gearcase_dia"));
                Show(SideName("Crawler" + sfx) + (DETAIL >= 3 ? (MOTION ? " (" + nr + " rollers, frame, propel gearcase; shoes and wheels are separate parts)" : " (tumbler, idler, " + nr + " rollers, frame, propel gearcase)") : " (belt, tumbler, idler, " + nr + " rollers, frame, propel gearcase)"));
            }
            double cbL = V("A_carbody_len") / 2, ch = V("A_cb_chamfer"), y0 = V("V_ground_clear"), y1 = V("A_carbody_top");
            double cbw = V("D_carbody_wid") / 2 - (Connections() ? V("A_carbody_clear") : 0);   // v04: running clearance to the track shoes
            Side("Carbody", new List<List<Seg>> { SidePoly(P2(-cbL, y0), P2(cbL, y0), P2(cbL, y1 - ch), P2(cbL - ch, y1), P2(-cbL + ch, y1), P2(-cbL, y1 - ch)) },
                -cbw, cbw, false); Show("Carbody (truck frame, chamfered)");
            // swing rack: toothed ring; roller circle ring; centre pintle
            int nt = (int)V("A_rack_teeth"); double ro = V("A_swing_dia") / 2, ri = ro - V("A_rack_width"), td = V("A_rack_depth");
            var gear = new List<double[]>();
            for (int i = 0; i < nt; i++)
            {
                double a0 = 2 * Math.PI * i / nt, da = 2 * Math.PI / nt;
                gear.Add(PlanM(ro * Math.Cos(a0), ro * Math.Sin(a0))); gear.Add(PlanM((ro + td) * Math.Cos(a0 + da * 0.2), (ro + td) * Math.Sin(a0 + da * 0.2)));
                gear.Add(PlanM((ro + td) * Math.Cos(a0 + da * 0.5), (ro + td) * Math.Sin(a0 + da * 0.5))); gear.Add(PlanM(ro * Math.Cos(a0 + da * 0.7), ro * Math.Sin(a0 + da * 0.7)));
            }
            var ringIn = new List<Seg> { new Seg(PlanM(ri, 0), PlanM(-ri, 0), PlanM(0, ri)), new Seg(PlanM(-ri, 0), PlanM(ri, 0), PlanM(0, -ri)) };
            Plan("Swing_rack", new List<List<Seg>> { Poly(gear), ringIn }, y1, V("A_rack_top"));
            double rc = V("A_roller_circle_dia") / 2, rw2 = V("A_roller_ring_w") / 2;
            var rcOut = new List<Seg> { new Seg(PlanM(rc + rw2, 0), PlanM(-rc - rw2, 0), PlanM(0, rc + rw2)), new Seg(PlanM(-rc - rw2, 0), PlanM(rc + rw2, 0), PlanM(0, -rc - rw2)) };
            var rcIn = new List<Seg> { new Seg(PlanM(rc - rw2, 0), PlanM(-rc + rw2, 0), PlanM(0, rc - rw2)), new Seg(PlanM(-rc + rw2, 0), PlanM(rc - rw2, 0), PlanM(0, -rc + rw2)) };
            Plan("Roller_circle", new List<List<Seg>> { rcOut, rcIn }, y1, V("A_swing_top"));
            Cyl("Pintle", new double[] { 0, y1, 0 }, new double[] { 0, V("A_swing_top"), 0 }, V("A_pintle_dia"));
            Show("Swing rack, roller circle, centre pintle");
            if (DETAIL >= 3)
            {   // trailing cable leaving the carbody rear and lying on the ground (300 m, 6.6 kV on the OEM sheet; only the first metres shown)
                double cd = V("A_cable_dia"), xb = -cbL - 1200;
                Cyl("Trailing_cable_1", new double[] { -cbL + 50, V("A_cable_exit_up"), 0 }, new double[] { xb, cd / 2, 0 }, cd);
                Cyl("Trailing_cable_2", new double[] { xb + cd / 2, cd / 2, 0 }, new double[] { xb - V("A_cable_run"), cd / 2, 0 }, cd);
                Show("Trailing cable (6.6 kV) at the carbody rear");
            }
            return;
        }
        Func<List<Seg>> stadium = () => new List<Seg> {
            new Seg(SideM(P2(-Lc/2 + r, 0)), SideM(P2(Lc/2 - r, 0)), null),
            new Seg(SideM(P2(Lc/2 - r, 0)), SideM(P2(Lc/2 - r, 2*r)), SideM(P2(Lc/2, r))),
            new Seg(SideM(P2(Lc/2 - r, 2*r)), SideM(P2(-Lc/2 + r, 2*r)), null),
            new Seg(SideM(P2(-Lc/2 + r, 2*r)), SideM(P2(-Lc/2 + r, 0)), SideM(P2(-Lc/2, r))) };
        Side("Crawler_L", new List<List<Seg>> { stadium() }, cl - w / 2, cl + w / 2, false); Show("Crawler_L");
        Side("Crawler_R", new List<List<Seg>> { stadium() }, -cl - w / 2, -cl + w / 2, false); Show("Crawler_R");
        Side("Carbody", new List<List<Seg>> { SidePoly(P2(-V("A_carbody_len") / 2, V("V_ground_clear")), P2(V("A_carbody_len") / 2, V("V_ground_clear")),
            P2(V("A_carbody_len") / 2, V("A_carbody_top")), P2(-V("A_carbody_len") / 2, V("A_carbody_top"))) }, -V("D_carbody_wid") / 2, V("D_carbody_wid") / 2, false); Show("Carbody");
        doc.ClearSelection2(true); doc.Extension.SelectByID2("Top Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, V("A_swing_dia") / 2 * MM);
        var f = Extrude(V("A_carbody_top"), V("A_swing_top"), false); Name(f, FeatBodies(f), "Swing_circle"); Show("Swing_circle");
    }

    static void StageUpperWorks()
    {
        Log("--- Stage 2: revolving upper works");
        double W2 = V("V_house_wid") / 2, Rr = V("V_rear_rad"), xc = -Math.Sqrt(Rr * Rr - W2 * W2);
        var deck = new List<List<Seg>> { PlanRect(V("A_cw_front"), V("A_deck_front"), -W2, W2) };
        if (Drives())
        {   // v04 step 3: holes for the collector rings (swing centre) and the two swing pinion shafts
            deck.Add(PlanCircle(0, 0, V("A_collector_hole_dia") / 2));
            foreach (int side in new[] { 1, -1 }) { var su = SwingUnit(side); deck.Add(PlanCircle(su[0], su[1], V("A_swing_hole_dia") / 2)); }
        }
        Plan("Deck", deck, V("A_swing_top"), V("A_deck_top")); Show("Deck");
        var cw = new List<Seg> {
            new Seg(PlanM(V("A_cw_front"), -W2), PlanM(V("A_cw_front"), W2), null),
            new Seg(PlanM(V("A_cw_front"), W2), PlanM(xc, W2), null),
            new Seg(PlanM(xc, W2), PlanM(xc, -W2), PlanM(-Rr, 0)),
            new Seg(PlanM(xc, -W2), PlanM(V("A_cw_front"), -W2), null) };
        double cwBot = DETAIL >= 2 ? V("A_cw_bot") : V("A_swing_top");
        Plan("Counterweight", new List<List<Seg>> { cw }, cwBot, V("A_cw_top")); Show("Counterweight (rear arc R = V_rear_rad)");
        if (Drives()) HouseShell(W2);
        else { Plan("House", new List<List<Seg>> { PlanRect(V("A_cw_front"), V("A_house_front"), -W2, W2) }, V("A_deck_top"), V("V_house_top")); Show("House"); }
        Plan("Operator_cab", new List<List<Seg>> { PlanRect(V("A_cab_fwd_min"), V("A_cab_fwd_max"), V("A_cab_lat_min"), V("A_cab_lat_max")) }, V("V_house_top"), V("A_cab_top")); Show("Operator_cab");
        EYE = new double[] { V("A_cab_fwd_max") - V("A_eye_back"), V("V_eye_up"), (V("A_cab_lat_min") + V("A_cab_lat_max")) / 2 };
        doc.ClearSelection2(true); doc.SketchManager.Insert3DSketch(true); doc.SketchManager.CreatePoint(EYE[0] * MM, EYE[1] * MM, EYE[2] * MM); doc.SketchManager.Insert3DSketch(true);
        ((Feature)doc.FeatureByPositionReverse(0)).Name = "Eye_point"; Show("Eye_point (operator eye, V_eye_up)");
        // gantry: two A-frames plus an apex cross-member that overlaps both so the three merge
        double Ht = V("V_house_top"), hw = V("A_gantry_leg") / 2;
        double[] F = P2(V("A_gantry_ffoot"), Ht), Rf = P2(V("A_gantry_rfoot"), Ht), Ap = P2(V("A_gantry_apex_fwd"), V("A_gantry_apex_up"));
        Func<double[], double[], double[], double, double[][]> offsetLine = (a, b, away, k) =>
        {
            double dx = b[0] - a[0], dy = b[1] - a[1], L = Math.Sqrt(dx * dx + dy * dy); double nx = -dy / L, ny = dx / L;
            double sgn = Math.Sign(nx * (a[0] - away[0]) + ny * (a[1] - away[1])) * k;
            return new double[][] { P2(a[0] + sgn * nx * hw, a[1] + sgn * ny * hw), P2(dx / L, dy / L) };
        };
        Func<double[][], double[][], double[]> meet = (l1, l2) =>
        {
            double det = l1[1][0] * (-l2[1][1]) - l1[1][1] * (-l2[1][0]);
            double tp = ((l2[0][0] - l1[0][0]) * (-l2[1][1]) - (l2[0][1] - l1[0][1]) * (-l2[1][0])) / det;
            return P2(l1[0][0] + tp * l1[1][0], l1[0][1] + tp * l1[1][1]);
        };
        double[][] ground = { P2(0, Ht), P2(1, 0) };
        var fo = offsetLine(F, Ap, Rf, 1); var fi = offsetLine(F, Ap, Rf, -1);
        var ro = offsetLine(Rf, Ap, F, 1); var ri = offsetLine(Rf, Ap, F, -1);
        var aFrame = SidePoly(meet(fo, ground), meet(fo, ro), meet(ro, ground), meet(ri, ground), meet(fi, ri), meet(fi, ground));
        double gl = V("A_gantry_lat");
        Side("Gantry_frame_L", new List<List<Seg>> { aFrame }, gl - hw, gl + hw, false); Show(SideName("Gantry_frame_L"));
        Side("Gantry_frame_R", new List<List<Seg>> { aFrame }, -gl - hw, -gl + hw, false); Show(SideName("Gantry_frame_R"));
        Side("Gantry", new List<List<Seg>> { SidePoly(P2(Ap[0] - hw, Ap[1] - hw), P2(Ap[0] + hw, Ap[1] - hw), P2(Ap[0] + hw, Ap[1] + hw), P2(Ap[0] - hw, Ap[1] + hw)) },
            -V("A_gantry_cross_half"), V("A_gantry_cross_half"), true);
        Show("Gantry (A-frames + apex cross-member, merged)");
        if (DETAIL < 2) return;

        // ---- v02: walkways, boarding stair, roof railings, filter housings, cab windows and roof ----
        double wo = V("A_walkway_out"), wt = V("A_walkway_t"), dt = V("A_deck_top"), x0 = V("A_cw_front"), x1 = V("A_house_front");
        Side("Walkway_L", new List<List<Seg>> { SideRect(x0, V("A_deck_front"), dt - wt, dt) }, W2, wo, false);
        Side("Walkway_R", new List<List<Seg>> { SideRect(x0, V("A_deck_front"), dt - wt, dt) }, -wo, -W2, false);
        int ns = (int)V("A_stair_steps"); double sx0 = V("A_stair_x0"), sx1 = V("A_stair_x1"), rise = (Ht - dt) / ns, run = (sx1 - sx0) / ns;
        double rh = V("A_rail_h"), rb = V("A_rail_bar"), rp = V("A_rail_pitch");
        Func<double, double, double[]> sideM = (a, y) => SideM(P2(a, y));
        Func<double, double, double[]> latM = (a, y) => LatM(y, a);
        // v04: open stair (two stringers and grating treads) to a landing beside the cab, handrail, gate in the roof railing, cab door
        bool openStair = Has("G_stair_landing") && V("G_stair_landing") > 0;
        double zin = W2 + 50, zout = zin + V("A_stair_w"), landEnd = openStair ? sx1 + V("A_landing_len") : sx1;
        if (!openStair)
        {
            var stair = new List<double[]> { P2(sx0, dt) };
            for (int i = 0; i < ns; i++) { stair.Add(P2(sx0 + i * run, dt + (i + 1) * rise)); stair.Add(P2(sx0 + (i + 1) * run, dt + (i + 1) * rise)); }
            stair.Add(P2(sx1, Ht - 2 * rise)); stair.Add(P2(sx0 + 2 * run, dt));
            Side("Stairs_L", new List<List<Seg>> { SidePoly(stair.ToArray()) }, zin, zout, false);
        }
        else
        {
            double st = V("A_stringer_t"), sd = V("A_stringer_d"), tt = V("A_tread_t"), slope = rise / run;
            Func<double, double> yn = a => dt + rise + (a - sx0) * slope;   // nosing line (front top edge of every tread)
            var stringer = SidePoly(P2(sx0, dt), P2(sx0 + (sd - rise) / slope, dt), P2(sx1, yn(sx1) - sd), P2(sx1, Ht), P2(sx1 - run, Ht), P2(sx0, dt + rise));
            Side("Stairs_stringer_inner", new List<List<Seg>> { stringer }, zin, zin + st, false);
            Side("Stairs_stringer_outer", new List<List<Seg>> { stringer }, zout - st, zout, false);
            var treads = new List<List<Seg>>();
            for (int i = 0; i < ns; i++) treads.Add(SideRect(sx0 + i * run, sx0 + (i + 1) * run, dt + (i + 1) * rise - tt, dt + (i + 1) * rise));
            Side("Stairs_tread", treads, zin + st, zout - st, false);
            Plan("Stairs_landing", new List<List<Seg>> { PlanRect(sx1, landEnd, W2, zout) }, Ht - wt, Ht);
            // handrail along the stair (posts vertical, rails parallel to the nosing line), then round the landing
            var sl = new List<List<Seg>> { Poly(new List<double[]> { sideM(sx0, yn(sx0)), sideM(sx1 - run, Ht), sideM(sx1 - run, Ht + rh), sideM(sx0, yn(sx0) + rh) }) };
            int nb = Math.Max(1, (int)Math.Round((sx1 - run - sx0) / rp)); double pb = (sx1 - run - sx0) / nb;
            for (int i = 0; i < nb; i++)
            {
                double b0 = sx0 + i * pb + rb / 2 + (i == 0 ? rb / 2 : 0), b1 = sx0 + (i + 1) * pb - rb / 2 - (i == nb - 1 ? rb / 2 : 0);
                sl.Add(Poly(new List<double[]> { sideM(b0, yn(b0) + rb), sideM(b1, yn(b1) + rb), sideM(b1, yn(b1) + rh / 2 - rb / 2), sideM(b0, yn(b0) + rh / 2 - rb / 2) }));
                sl.Add(Poly(new List<double[]> { sideM(b0, yn(b0) + rh / 2 + rb / 2), sideM(b1, yn(b1) + rh / 2 + rb / 2), sideM(b1, yn(b1) + rh - rb), sideM(b0, yn(b0) + rh - rb) }));
            }
            Side("Railing_stair", sl, zout, zout + rb, false);
            Side("Railing_landing_outer", RailingLoops(sideM, sx1 - run, landEnd, Ht, rh, rb, rp), zout, zout + rb, false);
            LatSolid("Railing_landing_front", RailingLoops(latM, zin, zout, Ht, rh, rb, rp), landEnd - rb, landEnd);
            Show("v04: open stair, landing beside the cab, handrails");
        }
        Show(DETAIL >= 3 ? "Deck walkways and stair to the roof (right side)" : "Deck walkways and boarding stair (front left)");
        Side("Railing_R", RailingLoops(sideM, x0 + 100, x1 - 100, Ht, rh, rb, rp), -W2, -W2 + rb, false);
        // v04: the roof railing on the stair side stops at the stair top, leaving the gate onto the landing
        Side("Railing_L", RailingLoops(sideM, x0 + 100, openStair ? sx1 : V("A_cab_fwd_min") - 100, Ht, rh, rb, rp), W2 - rb, W2, false);
        if (DETAIL < 3) LatSolid("Railing_rear", RailingLoops(latM, -W2 + rb, W2 - rb, Ht, rh, rb, rp), x0, x0 + rb);   // v03: the raised rear section closes the rear
        LatSolid("Railing_front", RailingLoops(latM, -W2 + rb, V("A_cab_lat_min") - 100, Ht, rh, rb, rp), x1 - rb, x1);
        double fs = V("A_filter_size") / 2, ff = V("A_filter_fwd"), fl = V("A_filter_lat");
        Plan("House_filter_L", new List<List<Seg>> { PlanRect(ff - fs, ff + fs, fl - fs, fl + fs) }, Ht, Ht + V("A_filter_h"));
        Plan("House_filter_R", new List<List<Seg>> { PlanRect(ff - fs, ff + fs, -fl - fs, -fl + fs) }, Ht, Ht + V("A_filter_h"));
        Show("Roof railings and filter housings");
        double ct = V("A_cab_win_t"), wb = V("A_cab_win_bot"), wtop = V("A_cab_win_top"), cf0 = V("A_cab_fwd_min"), cf1 = V("A_cab_fwd_max"), cl0 = V("A_cab_lat_min"), cl1 = V("A_cab_lat_max");
        LatSolid("Cab_window_front", new List<List<Seg>> { LatRect(wb, wtop, cl0 + 150, cl1 - 150) }, cf1, cf1 + ct);
        double winX0 = openStair ? cf0 + 100 + V("A_cab_door_w") + 200 : cf0 + 300;   // v04: the door takes the rear of the side wall
        Side("Cab_window_side", new List<List<Seg>> { SideRect(winX0, cf1 - 150, wb, wtop) }, cl1, cl1 + ct, false);
        if (openStair) Side("Cab_door", new List<List<Seg>> { SideRect(cf0 + 100, cf0 + 100 + V("A_cab_door_w"), Ht, Ht + V("A_cab_door_h")) }, cl1, cl1 + ct, false);
        double ov = V("A_cab_roof_over"), at = V("A_cab_top");
        Plan("Cab_roof", new List<List<Seg>> { PlanRect(cf0 - ov, cf1 + ov, cl0 - ov, cl1 + ov) }, at, at + V("A_cab_roof_t"));
        Show("Operator cab windows and roof");
        if (DETAIL < 3) return;

        // ---- v03 (photo 1): house carried over the counterweight, raised rear section, blue box at the gantry apex; stowed boarding ladder ----
        Plan("House_rear", new List<List<Seg>> { cw }, V("A_cw_top"), Ht);
        double bi = W2 - V("A_rear_box_inset"), bx0 = V("A_rear_box_x0"), bxc = -Math.Sqrt(Rr * Rr - bi * bi);
        var raised = new List<Seg> {
            new Seg(PlanM(bx0, -bi), PlanM(bx0, bi), null), new Seg(PlanM(bx0, bi), PlanM(bxc, bi), null),
            new Seg(PlanM(bxc, bi), PlanM(bxc, -bi), PlanM(-Rr, 0)), new Seg(PlanM(bxc, -bi), PlanM(bx0, -bi), null) };
        Plan("House_raised", new List<List<Seg>> { raised }, Ht, V("A_rear_box_top"));
        Show("House over the counterweight and raised rear section");
        double bs2 = V("A_apex_box_s") / 2, bh2 = V("A_apex_box_h") / 2;
        Side("Gantry_apex_box", new List<List<Seg>> { SideRect(Ap[0] - bs2, Ap[0] + bs2, Ap[1] - bh2, Ap[1] + bh2) }, -V("A_apex_box_w") / 2, V("A_apex_box_w") / 2, false);
        Show("Gantry apex box");
        double lbar = V("A_ladder_bar"), lpit = V("A_ladder_pitch");
        if (!(Has("G_access_route") && V("G_access_route") > 0))
        {   // v03: stowed ladder under the front of the right walkway
            double lx = V("A_ladder_x"), lb = V("A_ladder_bot"), lz0 = W2 + 250, lz1 = lz0 + V("A_ladder_w"), ltop = dt - wt;
            var ladder = new List<List<Seg>> { LatRect(lb, ltop, lz0, lz1) };
            for (double y = lb + lbar; y + lpit - lbar <= ltop - lbar + 1e-6; y += lpit) ladder.Add(LatRect(y, y + lpit - lbar, lz0 + lbar, lz1 - lbar));
            LatSolid("Boarding_ladder", ladder, lx, lx + lbar);
            Show("Boarding ladder (stowed) under the right-hand walkway");
        }
        else
        {   // v04 access route, one way from the ground to the cab on the cab side: boarding ladder on the outer edge of the right walkway,
            // just behind the stair foot (the climber faces the house and steps over the top rung onto the walkway), then the stair
            // climbing forward, the landing and the cab door. Walkway edge railings on both sides, open at the ladder top; along the
            // stair the stair handrail takes over.
            double lx1 = sx0 - V("A_ladder_to_stair"), lx0 = lx1 - V("A_ladder_w"), lb = V("A_ladder_bot_route"), gh = V("A_ladder_grab");
            var ladder = new List<List<Seg>> { SideRect(lx0, lx1, lb, dt) };
            for (double y = lb + lbar; y + lpit - lbar <= dt - lbar + 1e-6; y += lpit) ladder.Add(SideRect(lx0 + lbar, lx1 - lbar, y, y + lpit - lbar));
            Side("Boarding_ladder", ladder, wo, wo + lbar, false);
            Side("Boarding_ladder_grab", new List<List<Seg>> { SideRect(lx0, lx0 + lbar, dt, dt + gh), SideRect(lx1 - lbar, lx1, dt, dt + gh) }, wo, wo + lbar, false);
            Show("v04: boarding ladder on the right walkway edge behind the stair foot, grab handles above the walkway");
            Side("Railing_walkway_L_rear", RailingLoops(sideM, x0 + 100, lx0 - 100, dt, rh, rb, rp), wo - rb, wo, false);
            Side("Railing_walkway_L_front", RailingLoops(sideM, sx1 + 100, V("A_deck_front") - 100, dt, rh, rb, rp), wo - rb, wo, false);
            Side("Railing_walkway_R", RailingLoops(sideM, x0 + 100, V("A_deck_front") - 100, dt, rh, rb, rp), -wo, -wo + rb, false);
            Show("v04: walkway edge railings (open at the ladder top)");
        }
        StageBrand(W2);
    }
    // name plate with raised letters on the right-hand house wall (branding requested by the user; text from -Brand)
    public static string Brand = "SONU";
    static void StageBrand(double W2)
    {
        if (DETAIL < 3 || string.IsNullOrEmpty(Brand)) return;
        double x0 = V("A_brand_x0"), x1 = V("A_brand_x1"), y0 = V("A_brand_y0"), y1 = V("A_brand_y1"), hgt = V("A_brand_h");
        Side("Brand_plate", new List<List<Seg>> { SideRect(x0, x1, y0, y1) }, W2, W2 + 20, false);
        doc.ClearSelection2(true);
        if (!doc.Extension.SelectByID2("Front Plane", "PLANE", 0, 0, 0, false, 0, null, 0)) throw new Exception("cannot select Front Plane");
        doc.SketchManager.InsertSketch(true);
        var xf = (MathTransform)((Sketch)doc.SketchManager.ActiveSketch).ModelToSketchTransform;
        // one sketch text with normal character spacing (100): the font's own letter widths, letters kept apart (tested on a scratch
        // part: SONU at 600 mm gives 4 separate letters, 2.2 m long). Bold text does not extrude.
        int nl = Brand.Replace(" ", "").Length;
        var at = ToSk(xf, SideM(P2(x0 + 120, (y0 + y1) / 2 - hgt / 2)));
        var st = (SketchText)doc.InsertSketchText(at[0], at[1], 0, Brand, 0, 0, 0, 100, 100);
        if (st == null) throw new Exception("sketch text failed");
        var tf = (TextFormat)st.GetTextFormat(); tf.CharHeight = hgt * MM; st.SetTextFormat(false, tf);
        var f = Extrude(W2 + 20, W2 + 40, false); var bl = FeatBodies(f);
        double xmin = 1e9, xmax = -1e9;
        foreach (var bd in bl)
        {
            double z1 = Ext(bd, 0, 0, 1)[2], z0 = Ext(bd, 0, 0, -1)[2]; xmax = Math.Max(xmax, Ext(bd, 1, 0, 0)[0]); xmin = Math.Min(xmin, Ext(bd, -1, 0, 0)[0]);
            if (z0 < W2 + 19 || z1 > W2 + 41) throw new Exception(string.Format("name plate letters out of place: z {0:0}..{1:0}", z0, z1));
        }
        if (xmax > x1) throw new Exception(string.Format("name plate letters run past the plate: x max {0:0} > {1:0}", xmax, x1));
        Name(f, bl, "Brand_text");
        Show(string.Format("Name plate '{0}' on the right-hand house wall ({1} letters, {2} letter bodies, {3:0} mm long)", Brand, nl, bl.Count, xmax - xmin));
    }

    static void StageBoom()
    {
        Log("--- Stage 3: boom and sheave");
        double sEnd = V("V_boom_len") - RS - V("A_boom_end_gap");
        double h0 = V("A_boom_neck") / 2, h1 = V("A_boom_dep_foot") / 2, h2 = V("A_boom_dep_point") / 2, sn = V("A_boom_neck_len");
        Side("Boom_main", new List<List<Seg>> { SidePoly(Boom(0, h0), Boom(sn, h1), Boom(sEnd, h2), Boom(sEnd, -h2), Boom(sn, -h1), Boom(0, -h0)) },
            -V("A_boom_wid") / 2, V("A_boom_wid") / 2, false); Show("Boom (main body)");
        var cheek = SidePoly(Boom(sEnd - 50, h2), Boom(V("V_boom_len") + V("A_cheek_overrun"), h2), Boom(V("V_boom_len") + V("A_cheek_overrun"), -h2), Boom(sEnd - 50, -h2));
        Side("Boom_cheek_L", new List<List<Seg>> { cheek }, V("A_cheek_lat_in"), V("A_boom_wid") / 2, true);
        Side("Boom", new List<List<Seg>> { cheek }, -V("A_boom_wid") / 2, -V("A_cheek_lat_in"), true);   // last merge carries the final name
        Show("Boom point cheek plates (merged into Boom)");
        Cyl("Boom_foot_pin", new double[] { FOOT[0], FOOT[1], -V("A_footpin_half") }, new double[] { FOOT[0], FOOT[1], V("A_footpin_half") }, V("A_footpin_dia")); Show("Boom_foot_pin");
        if (DETAIL < 2)
        {
            Cyl("Sheave", new double[] { SHV[0], SHV[1], -V("A_sheave_wid") / 2 }, new double[] { SHV[0], SHV[1], V("A_sheave_wid") / 2 }, V("V_sheave_dia")); Show("Sheave (D = V_sheave_dia)");
            return;
        }
        double g = V("A_sheave_gap") / 2, sw2 = V("A_sheave_wid") / 2;
        if (RopeWrap())
        {   // v04: spoked pulleys with one groove per rope line, so the ropes run over them instead of into a solid disc
            var gp = new List<double>(); var gn = new List<double>(); foreach (var l in HoistLats()) { if (l > 0) gp.Add(l); else gn.Add(l); }
            SheavePulley("Sheave_L", g, sw2, gp); SheavePulley("Sheave_R", -sw2, -g, gn);
            Show("Twin boom point sheaves as spoked pulleys, one groove per rope (pitch D = V_sheave_dia)");
        }
        else
        {
            Cyl("Sheave_L", new double[] { SHV[0], SHV[1], g }, new double[] { SHV[0], SHV[1], sw2 }, V("V_sheave_dia"));
            Cyl("Sheave_R", new double[] { SHV[0], SHV[1], -sw2 }, new double[] { SHV[0], SHV[1], -g }, V("V_sheave_dia"));
            Show("Twin boom point sheaves (D = V_sheave_dia)");
        }
        // walkway on the boom top (split around the crowd gear case), crowd gear case above the shipper shaft
        double ww = V("A_boom_walk_w") / 2, wt = V("A_boom_walk_t"), c0 = V("A_gearcase_s0"), c1 = V("A_gearcase_s1");
        Func<double, double, List<Seg>> walk = (a, b) => SidePoly(Boom(a, BoomH(a)), Boom(b, BoomH(b)), Boom(b, BoomH(b) + wt), Boom(a, BoomH(a) + wt));
        Side("Boom_walkway_1", new List<List<Seg>> { walk(sn, c0 - 100) }, -ww, ww, false);
        Side("Boom_walkway_2", new List<List<Seg>> { walk(c1 + 100, sEnd - 200) }, -ww, ww, false);
        double chh = V("A_crowdcase_h");
        Side("Crowd_gearcase", new List<List<Seg>> { SidePoly(Boom(c0, BoomH(c0)), Boom(c1, BoomH(c1)), Boom(c1, BoomH(c1) + chh), Boom(c0, BoomH(c0) + chh)) },
            -V("A_crowdcase_w") / 2, V("A_crowdcase_w") / 2, false);
        Show("Boom walkway and crowd gear case");
        // hoist rope back falls: from the rear of the sheaves down to the hoist drum inside the house
        double[] D, Tt;
        if (Drives()) { var tg = BackfallLine(); D = tg[0]; Tt = tg[1]; }   // v04 step 3: tangent to the modelled drum's pitch circle, through the roof opening
        else
        {
            D = P2(V("A_drum_fwd"), V("A_drum_up"));
            double dx = D[0] - SHV[0], dy = D[1] - SHV[1], dd = Math.Sqrt(dx * dx + dy * dy), ph = Math.Atan2(dy, dx), al = Math.Acos(RS / dd);
            double[] Ta = P2(SHV[0] + RS * Math.Cos(ph + al), SHV[1] + RS * Math.Sin(ph + al)), Tb = P2(SHV[0] + RS * Math.Cos(ph - al), SHV[1] + RS * Math.Sin(ph - al));
            Tt = Ta[1] > Tb[1] ? Ta : Tb;    // upper tangent: the rope comes over the top of the sheave
        }
        // v04 rope wrap: one back fall per front line, in the same groove (4 lines); before: 2 back falls at +/- A_backfall_lat
        double[] bl = RopeWrap() ? HoistLats() : new[] { V("A_backfall_lat"), -V("A_backfall_lat") };
        for (int i = 0; i < bl.Length; i++)
            Cyl(bl.Length == 2 ? (bl[i] > 0 ? "Hoist_backfall_L" : "Hoist_backfall_R") : "Hoist_backfall_" + (i + 1),
                new double[] { Tt[0], Tt[1], bl[i] }, new double[] { D[0], D[1], bl[i] }, V("A_hoist_rope_dia"));
        Show(Drives() ? "Hoist rope back falls from the drum through the roof to the sheaves" : "Hoist rope back falls to the drum");
    }

    static void StageSaddles()
    {
        Log("--- Stage 4: saddle blocks, handle, shipper shaft");
        double lg0 = V("A_leg_gap") / 2, lg1 = lg0 + V("A_leg_wid"), ld = V("A_leg_dep") / 2, c = V("A_saddle_clear"), t = V("A_saddle_wall"), sl = V("A_saddle_len") / 2;
        foreach (int side in new[] { 1, -1 })
        {
            string nm = side > 0 ? "Saddle_L" : "Saddle_R";
            double in0 = lg0 - c - t, in1 = lg0 - c, out0 = lg1 + c, out1 = lg1 + c + t;
            var plates = new List<List<Seg>> {
                SidePoly(Hnd(-sl, ld + c), Hnd(sl, ld + c), Hnd(sl, ld + c + t), Hnd(-sl, ld + c + t)),
                SidePoly(Hnd(-sl, -ld - c - t), Hnd(sl, -ld - c - t), Hnd(sl, -ld - c), Hnd(-sl, -ld - c)) };
            var wall = new List<List<Seg>> { SidePoly(Hnd(-sl, -ld - c - t), Hnd(sl, -ld - c - t), Hnd(sl, ld + c + t), Hnd(-sl, ld + c + t)) };
            if (Pinions())
            {   // v04 (Rasuli 2013 Fig. 8): a sleeve round the leg whose side plates wrap down round the shipper pinion and carry the shaft;
                // the cap rests on the leg top (the wear-liner contact); no bottom plate, the pinion is there
                double Rl = V("A_crowd_pinion_pitch_r") + V("A_saddle_lobe"), top = ld + t;
                Func<List<List<Seg>>> sidePlate = () =>
                {
                    double[] A = Hnd(-sl, top), B = Hnd(sl, top), C = Hnd(sl, -ld), Dd = Hnd(Rl, -HOFF), E = Hnd(-Rl, -HOFF), F = Hnd(-sl, -ld), M = Hnd(0, -HOFF - Rl);
                    return new List<List<Seg>> { new List<Seg> { new Seg(SideM(A), SideM(B), null), new Seg(SideM(B), SideM(C), null), new Seg(SideM(C), SideM(Dd), null),
                        new Seg(SideM(Dd), SideM(E), SideM(M)), new Seg(SideM(E), SideM(F), null), new Seg(SideM(F), SideM(A), null) } };
                };
                var cap = new List<List<Seg>> { SidePoly(Hnd(-sl, ld), Hnd(sl, ld), Hnd(sl, top), Hnd(-sl, top)) };
                if (side > 0) { Side(nm + "_cap", cap, in0, out1, false); Side(nm + "_inner", sidePlate(), in0, in1, true); Side(nm, sidePlate(), out0, out1, true); }
                else { Side(nm + "_cap", cap, -out1, -in0, false); Side(nm + "_inner", sidePlate(), -in1, -in0, true); Side(nm, sidePlate(), -out1, -out0, true); }
            }
            else if (side > 0) { Side(nm + "_plates", plates, in0, out1, false); Side(nm + "_inner", wall, in0, in1, true); Side(nm, wall, out0, out1, true); }
            else { Side(nm + "_plates", plates, -out1, -in0, false); Side(nm + "_inner", wall, -in1, -in0, true); Side(nm, wall, -out1, -out0, true); }
            Show(SideName(nm));
        }
    }

    static void StageHandle()
    {
        double lg0 = V("A_leg_gap") / 2, lg1 = lg0 + V("A_leg_wid"), ld = V("A_leg_dep") / 2;
        double s0 = D4 - V("V_handle_len"), s1 = D4;
        List<List<Seg>> leg;
        if (DETAIL >= 2)
        {   // rack teeth cut into the underside of each leg (the crowd pinions on the shipper shaft engage here)
            double p = V("A_rack_pitch"), dep = V("A_rack_tooth");
            var pts = new List<double[]> { Hnd(s0, -ld) };
            for (double s = s0 + 300; s + p <= s1 - 300; s += p)
            { pts.Add(Hnd(s, -ld)); pts.Add(Hnd(s + 0.25 * p, -ld)); pts.Add(Hnd(s + 0.35 * p, -ld + dep)); pts.Add(Hnd(s + 0.65 * p, -ld + dep)); pts.Add(Hnd(s + 0.75 * p, -ld)); }
            pts.Add(Hnd(s1, -ld)); pts.Add(Hnd(s1, ld)); pts.Add(Hnd(s0, ld));
            leg = new List<List<Seg>> { SidePoly(pts.ToArray()) };
        }
        else leg = new List<List<Seg>> { SidePoly(Hnd(s0, -ld), Hnd(s1, -ld), Hnd(s1, ld), Hnd(s0, ld)) };
        Side("Handle_L", leg, lg0, lg1, false); Show(SideName("Handle_L") + " (P_q3, P_d4)");
        Side("Handle_R", leg, -lg1, -lg0, false); Show(SideName("Handle_R"));
        if (DETAIL >= 2)
        {
            double tl = V("A_tie_len"), tg = V("A_tie_gap");
            Side("Handle_tie", new List<List<Seg>> { SidePoly(Hnd(s1 - tg - tl, -ld), Hnd(s1 - tg, -ld), Hnd(s1 - tg, ld), Hnd(s1 - tg - tl, ld)) }, -lg0, lg0, false);
            Show("Handle cross-tie (torsion box) and rack teeth");
        }
    }

    static void StageShipperShaft()
    {
        Cyl("Shipper_shaft", new double[] { O3[0], O3[1], -V("A_shipper_half") }, new double[] { O3[0], O3[1], V("A_shipper_half") }, V("A_shipper_dia")); Show("Shipper_shaft");
        if (Pinions())
        {   // v04: shipper (crowd) pinions under the legs, drawn as their root cylinders. The rack teeth on the leg underside (tips at the
            // leg bottom) clear them by A_pinion_clear; teeth are not drawn on either, so the slide is not blocked in the motion study
            double lg0 = V("A_leg_gap") / 2, lg1 = lg0 + V("A_leg_wid"), rr = V("A_crowd_pinion_pitch_r") - V("A_rack_tooth") / 2 - V("A_pinion_clear");
            Cyl("Shipper_pinion_L", new[] { O3[0], O3[1], lg0 }, new[] { O3[0], O3[1], lg1 }, 2 * rr);
            Cyl("Shipper_pinion_R", new[] { O3[0], O3[1], -lg1 }, new[] { O3[0], O3[1], -lg0 }, 2 * rr);
            Show(string.Format("v04: shipper pinions on the shaft under the handle legs (pitch radius {0:0} mm; handle axis {1:0} mm above the shaft)", V("A_crowd_pinion_pitch_r"), HOFF));
        }
    }
    static bool Pinions() { return HOFF > 0; }

    static void StageDipper()
    {
        Log("--- Stage 5: dipper, teeth, bail, ropes");
        if (DETAIL >= 3) { StageDipper3(); return; }
        double s0 = D4, s1 = D4 + V("A_dip_len"), nb = V("A_dip_n_bot"), nt = V("A_dip_n_top"), dw = V("A_dip_wall"), W = V("A_dip_wid") / 2;
        WD = W; NBOT = nb; NTOP = nt;
        Side("Dipper_C", new List<List<Seg>> { SidePoly(Hnd(s0, nb), Hnd(s1, nb), Hnd(s1, nb + dw), Hnd(s0 + dw, nb + dw), Hnd(s0 + dw, nt - dw), Hnd(s1, nt - dw), Hnd(s1, nt), Hnd(s0, nt)) }, -W, W, false);
        var dside = new List<List<Seg>> { SidePoly(Hnd(s0, nb), Hnd(s1, nb), Hnd(s1, nt), Hnd(s0, nt)) };
        Side("Dipper_side_L", dside, W - dw, W, true);
        Side("Dipper", dside, -W, -W + dw, true);
        Show("Dipper (shell, open front)");
        NT = (int)V("A_teeth_n"); double pitch = 2 * W / NT, tw = V("A_tooth_wid") / 2, th = V("A_tooth_ht");
        var tooth = new List<List<Seg>> { SidePoly(Hnd(s1, nb), Hnd(s1 + V("A_tooth_len"), nb + th / 2), Hnd(s1, nb + th)) };
        for (int i = 0; i < NT; i++) { double cz = -W + pitch / 2 + i * pitch; Side("Tooth_" + (i + 1), tooth, cz - tw, cz + tw, false); }
        Show(NT + " teeth");
        double bs = D4 + V("A_bail_s_off"), bn = V("A_bail_n"), lw = V("A_bail_link_w") / 2, lt = V("A_bail_link_t");
        var link = new List<List<Seg>> { SidePoly(Hnd(bs - lw, V("A_bail_link_n_bot")), Hnd(bs + lw, V("A_bail_link_n_bot")), Hnd(bs + lw, bn + V("A_bail_pin_dia") / 2), Hnd(bs - lw, bn + V("A_bail_pin_dia") / 2)) };
        Side("Bail_link_L", link, W, W + lt, false); Side("Bail_link_R", link, -W - lt, -W, false);
        BAIL = Hnd(bs, bn);
        Cyl("Bail_pin", new double[] { BAIL[0], BAIL[1], -W - lt }, new double[] { BAIL[0], BAIL[1], W + lt }, V("A_bail_pin_dia")); Show("Bail (pin + links)");
        if (DETAIL < 2) return;

        // ---- v02: lip casting, corner shrouds, back door with latch and snubbers, pitch braces, bail equalizer ----
        double ll = V("A_lip_len"), lt2 = V("A_lip_t");
        Side("Dipper_lip", new List<List<Seg>> { SidePoly(Hnd(s1 - ll, nb), Hnd(s1, nb), Hnd(s1, nb - lt2), Hnd(s1 - ll, nb - lt2 * 0.3)) }, -W, W, false);
        double shl = V("A_shroud_len"), shw = V("A_shroud_w");
        var shroud = new List<List<Seg>> { SidePoly(Hnd(s1, nb), Hnd(s1 + shl, nb + 100), Hnd(s1, nb + 400)) };
        Side("Shroud_L", shroud, W - shw, W, false); Side("Shroud_R", shroud, -W, -W + shw, false);
        Show("Lip casting and corner shrouds");
        double dtp = V("A_door_top"), dth = V("A_door_t");
        Side("Dipper_door", new List<List<Seg>> { SidePoly(Hnd(s0 - dth, nb), Hnd(s0, nb), Hnd(s0, dtp), Hnd(s0 - dth, dtp)) }, -W + 100, W - 100, false);
        Side("Door_latch", new List<List<Seg>> { SidePoly(Hnd(s0 - dth - 150, nb), Hnd(s0 - dth, nb), Hnd(s0 - dth, nb + 200), Hnd(s0 - dth - 150, nb + 200)) }, -V("A_latch_w") / 2, V("A_latch_w") / 2, false);
        double sr = V("A_snubber_dia") / 2; double[] sc = Hnd(s0 - dth - sr, dtp - sr - 40);
        Cyl("Snubber_L", new double[] { sc[0], sc[1], 900 }, new double[] { sc[0], sc[1], 1300 }, 2 * sr);
        Cyl("Snubber_R", new double[] { sc[0], sc[1], -1300 }, new double[] { sc[0], sc[1], -900 }, 2 * sr);
        Show("Back door, latch and snubbers");
        double lg0 = V("A_leg_gap") / 2, lc = lg0 + V("A_leg_wid") / 2, ld = V("A_leg_dep") / 2;
        double[] b0 = Hnd(D4 - V("A_brace_s_handle"), ld), b1 = Hnd(D4 + V("A_brace_s_dipper"), nt);
        Cyl("Pitch_brace_L", new double[] { b0[0], b0[1], lc }, new double[] { b1[0], b1[1], lc }, V("A_brace_dia"));
        Cyl("Pitch_brace_R", new double[] { b0[0], b0[1], -lc }, new double[] { b1[0], b1[1], -lc }, V("A_brace_dia"));
        double ew = V("A_equalizer_w") / 2;
        Side("Equalizer", new List<List<Seg>> { SidePoly(Hnd(bs - 300, bn - 150), Hnd(bs + 300, bn - 150), Hnd(bs + 300, bn + 350), Hnd(bs - 300, bn + 350)) }, -ew, ew, false);
        Show("Pitch braces and bail equalizer");
    }

    // ---------- v03 dipper: open-backed tube, hinged door, lip with adapters/points/pins and shrouds, U-yoke bail, lugs and pins ----------
    static double[] HingePt() { return Hnd(D4 - 20, V("A_door_top")); }                                   // door hinge axis (handle frame, at D4)
    static double[] LatchPt() { return Hnd(D4 - V("A_door_t") - 75, V("A_dip_n_bot") + 200); }          // trip rope end on the door latch
    static double[] TripBoomPt() { double s = V("A_trip_boom_s"); return Boom(s, -BoomH(s)); }          // trip rope end on the boom underside
    static void StageDipper3()
    {
        double s0 = D4, s1 = D4 + V("A_dip_len"), nb = V("A_dip_n_bot"), nt = V("A_dip_n_top"), dw = V("A_dip_wall"), W = V("A_dip_wid") / 2, nh = V("A_door_top");
        WD = W; NBOT = nb; NTOP = nt;
        // body: top plate with the back header above the door, floor plate, two side plates (merged into one body "Dipper")
        Side("Dipper_top", new List<List<Seg>> { SidePoly(Hnd(s0, nh), Hnd(s0 + dw, nh), Hnd(s0 + dw, nt - dw), Hnd(s1, nt - dw), Hnd(s1, nt), Hnd(s0, nt)) }, -W, W, false);
        Side("Dipper_floor", new List<List<Seg>> { SidePoly(Hnd(s0, nb), Hnd(s1, nb), Hnd(s1, nb + dw), Hnd(s0, nb + dw)) }, -W, W, false);
        var dside = new List<List<Seg>> { SidePoly(Hnd(s0, nb), Hnd(s1, nb), Hnd(s1, nt), Hnd(s0, nt)) };
        Side("Dipper_side_L", dside, W - dw, W, true);
        Side("Dipper", dside, -W, -W + dw, true);
        Show("Dipper body (tube open at the front and at the back below the header)");
        double ll = V("A_lip_len"), lt2 = V("A_lip_t");
        Side("Dipper_lip", new List<List<Seg>> { SidePoly(Hnd(s1 - ll, nb), Hnd(s1, nb), Hnd(s1, nb - lt2), Hnd(s1 - ll, nb - lt2 * 0.3)) }, -W, W, false);
        NT = (int)V("A_teeth_n"); double pitch = 2 * W / NT, aw = V("A_adapter_w") / 2, tw = V("A_tooth_wid") / 2;
        double ab = V("A_adapter_back"), af = V("A_adapter_fwd"), tl = V("A_tooth_len"), th = V("A_tooth_ht");
        for (int i = 0; i < NT; i++)
        {
            double cz = -W + pitch / 2 + i * pitch; string id = "_" + (i + 1);
            Side("Adapter" + id, new List<List<Seg>> { SidePoly(Hnd(s1 - ab, nb + V("A_adapter_n_lo")), Hnd(s1 + af, nb + V("A_adapter_n_lo")), Hnd(s1 + af, nb + V("A_adapter_n_hi")), Hnd(s1 - ab, nb + V("A_adapter_n_hi"))) }, cz - aw, cz + aw, false);
            Side("Tooth" + id, new List<List<Seg>> { SidePoly(Hnd(s1 + af, nb + V("A_tooth_base_lo")), Hnd(s1 + tl, nb + th / 2), Hnd(s1 + af, nb + V("A_tooth_base_hi"))) }, cz - tw, cz + tw, false);
            var pc = Hnd(s1 + af + 50, nb + th / 2);
            Cyl("Tooth_pin" + id, new double[] { pc[0], pc[1], cz - tw }, new double[] { pc[0], pc[1], cz + tw }, V("A_tooth_pin_dia"));
        }
        Show(NT + " teeth: adapters, points and retaining pins");
        double lsb = V("A_lip_shroud_back"), lsf = V("A_lip_shroud_fwd"), lsl = V("A_lip_shroud_n_lo"), lsh = V("A_lip_shroud_n_hi"), lg = V("A_lip_shroud_gap");
        for (int i = 0; i < NT - 1; i++)
        {
            double za = -W + pitch / 2 + i * pitch + aw + lg, zb = -W + pitch / 2 + (i + 1) * pitch - aw - lg;
            Side("Lip_shroud_" + (i + 1), new List<List<Seg>> { SidePoly(Hnd(s1 - lsb, nb + lsl), Hnd(s1 + lsf, nb + lsl + 60), Hnd(s1 + lsf, nb + lsh - 60), Hnd(s1 - lsb, nb + lsh)) }, za, zb, false);
        }
        double shl = V("A_shroud_len"), shw = V("A_shroud_w");
        var shroud = new List<List<Seg>> { SidePoly(Hnd(s1, nb), Hnd(s1 + shl, nb + 100), Hnd(s1, nb + 400)) };
        Side("Shroud_L", shroud, W - shw, W, false); Side("Shroud_R", shroud, -W, -W + shw, false);
        Show((NT - 1) + " lip shrouds and 2 corner shrouds");
        // door hinge pins and snubbers (on the dipper); the door itself is a separate moving part in the motion model
        var hp = HingePt(); double hz0 = V("A_hinge_z0"), hz1 = V("A_hinge_z1"), sz0 = V("A_snubber_z0"), sz1 = V("A_snubber_z1");
        Cyl("Door_hinge_pin_L", new double[] { hp[0], hp[1], hz0 }, new double[] { hp[0], hp[1], hz1 }, V("A_hinge_dia"));
        Cyl("Door_hinge_pin_R", new double[] { hp[0], hp[1], -hz1 }, new double[] { hp[0], hp[1], -hz0 }, V("A_hinge_dia"));
        Cyl("Door_snubber_L", new double[] { hp[0], hp[1], sz0 }, new double[] { hp[0], hp[1], sz1 }, V("A_snubber_dia3"));
        Cyl("Door_snubber_R", new double[] { hp[0], hp[1], -sz1 }, new double[] { hp[0], hp[1], -sz0 }, V("A_snubber_dia3"));
        if (!MOTION) StageDoor(0);
        if (TripMech()) StageLatchKeeper();
        Show("Door hinge pins and snubbers" + (MOTION ? "" : ", door and latch (closed)"));
        // handle-to-dipper lugs and pins
        double lg0 = V("A_leg_gap") / 2, lg1 = lg0 + V("A_leg_wid"), lt = V("A_dlug_t"), ln = V("A_dlug_n"), lsz = V("A_dlug_len");
        var lug = new List<List<Seg>> { SidePoly(Hnd(s0 - lsz, -ln), Hnd(s0, -ln), Hnd(s0, ln), Hnd(s0 - lsz, ln)) };
        var hpn = Hnd(s0 - V("A_hpin_s"), 0);
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R";
            if (side > 0) { Side("Dipper_lug" + sfx + "_in", lug, lg0 - lt, lg0, false); Side("Dipper_lug" + sfx + "_out", lug, lg1, lg1 + lt, false); }
            else { Side("Dipper_lug" + sfx + "_in", lug, -lg0, -lg0 + lt, false); Side("Dipper_lug" + sfx + "_out", lug, -lg1 - lt, -lg1, false); }
            Cyl("Handle_pin" + sfx, new double[] { hpn[0], hpn[1], side * (lg0 - lt) }, new double[] { hpn[0], hpn[1], side * (lg1 + lt) }, V("A_hpin_dia"));
        }
        Show("Handle-to-dipper lugs and pins");
        // pitch braces with their end pins: handle top to the dipper's top-back corner (behind the bucket, never over it)
        double lc = lg0 + V("A_leg_wid") / 2, ld = V("A_leg_dep") / 2, bpl = V("A_bpin_len") / 2;
        double[] b0 = Hnd(D4 - V("A_brace_s_handle"), ld), b1 = Hnd(D4 + V("A_brace_s_dipper"), nt - Vd("A_brace_end_drop", 0));
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R";
            Cyl("Pitch_brace" + sfx, new double[] { b0[0], b0[1], side * lc }, new double[] { b1[0], b1[1], side * lc }, V("A_brace_dia"));
            Cyl("Brace_pin" + sfx + "_1", new double[] { b0[0], b0[1], side * lc - bpl }, new double[] { b0[0], b0[1], side * lc + bpl }, V("A_bpin_dia"));
            Cyl("Brace_pin" + sfx + "_2", new double[] { b1[0], b1[1], side * lc - bpl }, new double[] { b1[0], b1[1], side * lc + bpl }, V("A_bpin_dia"));
        }
        Show("Pitch braces and their end pins");
        // bail: U-yoke (two arms + cross bar, one body) on two side pins; equalizer with its pin on top (hoist rope anchor)
        double bs = D4 + V("A_bail_s_off"), aw2 = V("A_bail_arm_w") / 2, at = V("A_bail_arm_t"), g = V("A_bail_gap"), nbp = V("A_bailpin_n"), nbar = V("A_bail_bar_n"), bh = V("A_bail_bar_h") / 2;
        var arm = new List<List<Seg>> { SidePoly(Hnd(bs - aw2, nbp - 200), Hnd(bs + aw2, nbp - 200), Hnd(bs + aw2, nbar + bh), Hnd(bs - aw2, nbar + bh)) };
        Side("Bail_arm_L", arm, W + g, W + g + at, false); Side("Bail_arm_R", arm, -W - g - at, -W - g, false);
        Side("Bail", new List<List<Seg>> { SidePoly(Hnd(bs - aw2, nbar - bh), Hnd(bs + aw2, nbar - bh), Hnd(bs + aw2, nbar + bh), Hnd(bs - aw2, nbar + bh)) }, -W - g - at, W + g + at, true);
        var bp = Hnd(bs, nbp);
        Cyl("Bail_pin_L", new double[] { bp[0], bp[1], W - dw - 20 }, new double[] { bp[0], bp[1], W + g + at + 30 }, V("A_bailpin_dia"));
        Cyl("Bail_pin_R", new double[] { bp[0], bp[1], -W - g - at - 30 }, new double[] { bp[0], bp[1], -W + dw + 20 }, V("A_bailpin_dia"));
        double es = V("A_eq_s_half"), ew = V("A_equalizer_w") / 2;
        Side("Equalizer", new List<List<Seg>> { SidePoly(Hnd(bs - es, V("A_eq_n_lo")), Hnd(bs + es, V("A_eq_n_lo")), Hnd(bs + es, V("A_eq_n_hi")), Hnd(bs - es, V("A_eq_n_hi"))) }, -ew, ew, false);
        BAIL = Hnd(bs, V("A_bail_n"));
        Cyl("Equalizer_pin", new double[] { BAIL[0], BAIL[1], -ew - 50 }, new double[] { BAIL[0], BAIL[1], ew + 50 }, V("A_eqpin_dia"));
        Show("Bail (U-yoke on two side pins) and equalizer");
        if (!MOTION) StageTripRope(LatchPt(), TripBoomPt());
    }
    // door (closed at angle 0) and its latch; rotated about the hinge axis by doorDeg (static model: 0)
    static void StageDoor(double doorDeg)
    {
        double s0 = D4, nb = V("A_dip_n_bot"), nh = V("A_door_top"), dth = V("A_door_t"), W = V("A_dip_wid") / 2;
        Side("Dipper_door", new List<List<Seg>> { SidePoly(Hnd(s0 - dth, nb), Hnd(s0, nb), Hnd(s0, nh), Hnd(s0 - dth, nh)) }, -W + 100, W - 100, false);
        double lb = TripMech() ? nb - 90 : nb;   // v04: the latch housing reaches down round the sliding latch bar
        Side("Door_latch", new List<List<Seg>> { SidePoly(Hnd(s0 - dth - 150, lb), Hnd(s0 - dth, lb), Hnd(s0 - dth, nb + 200), Hnd(s0 - dth - 150, nb + 200)) }, -V("A_latch_w") / 2, V("A_latch_w") / 2, false);
    }
    // ---------- v04: dipper trip (switch G_trip_mech). The trip rope pulls the latch bar back out of its catch under the dipper floor;
    // the door then swings open under its own weight about its hinge (snubbers damp it) and the bar drops back in when the door shuts.
    static bool TripMech() { return DETAIL >= 3 && Has("G_trip_mech") && V("G_trip_mech") > 0; }
    static void StageLatchBar()
    {   // the bar, in the closed door's frame: from inside the latch housing, under the door's bottom edge, into the catch slot (5 mm clear)
        double s0 = D4, nb = V("A_dip_n_bot"), dth = V("A_door_t"), w = V("A_latch_w") / 4;
        Side("Door_latch_bar", new List<List<Seg>> { SidePoly(Hnd(s0 - dth - 140, nb - 65), Hnd(s0 + V("A_keeper_len") - 20, nb - 65), Hnd(s0 + V("A_keeper_len") - 20, nb - 25), Hnd(s0 - dth - 140, nb - 25)) }, -w, w, false);
        Show("v04: dipper latch bar (slides back when the trip rope pulls)");
    }
    static void StageLatchKeeper()
    {   // catch welded under the dipper floor at the back edge: a U open towards the door, slot 50 mm high
        double s0 = D4, nb = V("A_dip_n_bot"), kl = V("A_keeper_len"), w = V("A_latch_w") / 2;
        Side("Latch_keeper", new List<List<Seg>> { SidePoly(Hnd(s0 + 0, nb), Hnd(s0 + kl + 50, nb), Hnd(s0 + kl + 50, nb - 90), Hnd(s0 + 0, nb - 90), Hnd(s0 + 0, nb - 70),
            Hnd(s0 + kl, nb - 70), Hnd(s0 + kl, nb - 20), Hnd(s0 + 0, nb - 20)) }, -w, w, false);
        Show("v04: latch catch under the dipper floor");
    }
    static void LatchBarPart() { StageLatchBar(); }
    static void StageTripRope(double[] a, double[] b)
    {
        Cyl("Trip_rope", new double[] { a[0], a[1], 0 }, new double[] { b[0], b[1], 0 }, V("A_trip_dia"));
        Show("Dipper trip rope (door latch to boom)");
    }

    // front tangent point on the sheave pitch circle for a rope coming down to point B (both in the upper-works frame)
    static double[] Tangent(double[] B)
    {
        double R = RopeR(), dxB = B[0] - SHV[0], dyB = B[1] - SHV[1], dB = Math.Sqrt(dxB * dxB + dyB * dyB), phi = Math.Atan2(dyB, dxB), alf = Math.Acos(R / dB);
        double[] T1 = P2(SHV[0] + R * Math.Cos(phi + alf), SHV[1] + R * Math.Sin(phi + alf)), T2 = P2(SHV[0] + R * Math.Cos(phi - alf), SHV[1] + R * Math.Sin(phi - alf));
        return T1[0] > T2[0] ? T1 : T2;
    }
    // v04 (user review 2026-11-27): the ropes run in grooves over spoked sheaves and every front line continues to the drum, so there
    // are 4 lines in front and 4 behind. Photo IMG20261008125059 shows two ropes over each spoked sheave.
    static bool RopeWrap() { return Drives() && Has("G_rope_wrap") && V("G_rope_wrap") > 0; }
    // rope pitch radius on the boom-point sheaves. The OEM clearances (sheave top 16.00 m, front 15.46 m) are to the outside of the
    // sheave, so V_sheave_dia (2.17 m) is the flange diameter and the ropes run A_sheave_flange_h inside it. Without flanges: RS.
    static double RopeR() { return RopeWrap() ? RS - V("A_sheave_flange_h") : RS; }
    static double WrapAngle(double[] Tg)   // over the top of the sheave, from the front tangent point to the back fall's tangent point (rad)
    {
        var Tt = BackfallLine()[1]; double a = Math.Atan2(Tt[1] - SHV[1], Tt[0] - SHV[0]) - Math.Atan2(Tg[1] - SHV[1], Tg[0] - SHV[0]);
        while (a <= 0) a += 2 * Math.PI; return a;
    }
    static void SheavePulley(string name, double z0, double z1, List<double> grooves)
    {   // spoked pulley: rim with one groove per rope (rope centre on the pitch circle, A_groove_clear all round), flanges between the
        // grooves, a web with lightening holes (the spokes), and a hub bored for the sheave shaft. Built up by merged extrusions.
        double rr = V("A_hoist_rope_dia") / 2, c = V("A_groove_clear"), Rp = RopeR(), Rg = Rp - rr - c, hw = rr + c, Rf = Rp + V("A_sheave_flange_h");
        double Ri = Rg - V("A_sheave_rim_t"), Rh = V("A_sheave_hub_dia") / 2, cx = SHV[0], cy = SHV[1];
        Func<double, double, List<List<Seg>>> ring = (ro, ri) => new List<List<Seg>> { CircleLoop(cx, cy, ro), CircleLoop(cx, cy, ri) };
        Side(name + "_rim", ring(Rg, Ri), z0, z1, false);
        var gs = new List<double>(grooves); gs.Sort(); double za = z0;
        foreach (var gz in gs) { if (gz - hw > za + 1) Side(name + "_flange", ring(Rf, Rg), za, gz - hw, true); za = gz + hw; }
        if (z1 > za + 1) Side(name + "_flange", ring(Rf, Rg), za, z1, true);
        int n = (int)V("A_sheave_spokes"); double rp = (Ri + Rh) / 2, hr = V("A_sheave_hole_dia") / 2, wt = V("A_sheave_web_t"), zc = (z0 + z1) / 2;
        var web = ring(Ri, Rh);
        for (int k = 0; k < n; k++) { double a = 2 * Math.PI * (k + 0.5) / n; web.Add(CircleLoop(cx + rp * Math.Cos(a), cy + rp * Math.Sin(a), hr)); }
        Side(name + "_web", web, zc - wt / 2, zc + wt / 2, true);
        var hub = new List<List<Seg>> { CircleLoop(cx, cy, Rh) }; if (PinsBolts()) hub.Add(CircleLoop(cx, cy, V("A_sheave_shaft_dia") / 2));
        Side(name, hub, z0, z1, true);   // the last merge carries the final name
    }
    static double[] HoistLats()
    {
        if (DETAIL < 2) return new double[] { V("A_hoist_rope_lat"), -V("A_hoist_rope_lat") };
        if (DETAIL >= 3 && Vd("A_hoist_lines", 2) < 4) return new double[] { V("A_hoist_line_lat"), -V("A_hoist_line_lat") };
        return new double[] { V("A_hoist_lat_out"), V("A_hoist_lat_in"), -V("A_hoist_lat_in"), -V("A_hoist_lat_out") };
    }

    static void StageHoistRopes()
    {
        TANG = Tangent(BAIL);
        var lats = HoistLats();
        for (int i = 0; i < lats.Length; i++)
        {
            string nm = DETAIL < 2 ? (lats[i] > 0 ? "Hoist_rope_L" : "Hoist_rope_R") : "Hoist_rope_" + (i + 1);
            Cyl(nm, new double[] { BAIL[0], BAIL[1], lats[i] }, new double[] { TANG[0], TANG[1], lats[i] }, V("A_hoist_rope_dia"));
        }
        Show("Hoist ropes (tangent to sheave)");
    }

    static void StageSuspensionRopes()
    {
        double[] Ap2 = P2(V("A_gantry_apex_fwd"), V("A_gantry_apex_up")), E = Boom(V("V_boom_len") - V("A_susp_end_back"), V("A_susp_end_n"));
        var lats = DETAIL < 2 ? new double[] { V("A_susp_rope_lat"), -V("A_susp_rope_lat") } : new double[] { V("A_susp_lat_out"), V("A_susp_lat_in"), -V("A_susp_lat_in"), -V("A_susp_lat_out") };
        for (int i = 0; i < lats.Length; i++)
        {
            string nm = DETAIL < 2 ? (lats[i] > 0 ? "Suspension_rope_L" : "Suspension_rope_R") : "Suspension_strand_" + (i + 1);
            Cyl(nm, new double[] { Ap2[0], Ap2[1], lats[i] }, new double[] { E[0], E[1], lats[i] }, V("A_susp_rope_dia"));
        }
        Show(DETAIL < 2 ? "Suspension ropes" : "Four suspension strands");
    }

    // ================= v04: pins and bolts at the joints (switch G_pins_bolts; every size and count is an A value) =================
    // Bolts are shown as hexagon heads (across flats 1.5 d, height 0.62 d, about ISO 4014) sitting on the face they clamp;
    // shanks, nuts and holes are not modelled. Pins end flush with the keeper plate that holds them.
    static bool PinsBolts() { return Has("G_pins_bolts") && V("G_pins_bolts") > 0; }
    static List<Seg> Hex(Func<double, double, double[]> M, double ca, double cb, double s)
    {
        double R = s / Math.Sqrt(3); var pts = new List<double[]>();
        for (int i = 0; i < 6; i++) { double a = Math.PI / 3 * i + Math.PI / 6; pts.Add(M(ca + R * Math.Cos(a), cb + R * Math.Sin(a))); }
        return Poly(pts);
    }
    // heads standing on a horizontal face at height y0; centres as {fwd, lat}
    static void BoltsPlan(string name, List<double[]> xz, double d, double y0)
    {
        var loops = new List<List<Seg>>(); foreach (var p in xz) loops.Add(Hex((a, b) => PlanM(a, b), p[0], p[1], 1.5 * d));
        Plan(name, loops, y0, y0 + 0.62 * d);
    }
    // heads standing on a lateral face at z0, pointing +z (dir 1) or -z (dir -1); centres as {fwd, up}
    static void BoltsSide(string name, List<double[]> xy, double d, double z0, int dir)
    {
        var loops = new List<List<Seg>>(); foreach (var p in xy) loops.Add(Hex((a, b) => SideM(P2(a, b)), p[0], p[1], 1.5 * d));
        double k = 0.62 * d; Side(name, loops, dir > 0 ? z0 : z0 - k, dir > 0 ? z0 + k : z0, false);
    }
    // keeper plate over a pin end (plate face at the pin end z0, thickness t outward), bolted at the given offsets from the pin centre c
    static void Keeper(string name, double[] c, double z0, int dir, double hx, double hy, double t, double bd, double[][] offs)
    {
        Side("Keeper_" + name, new List<List<Seg>> { SideRect(c[0] - hx, c[0] + hx, c[1] - hy, c[1] + hy) }, dir > 0 ? z0 : z0 - t, dir > 0 ? z0 + t : z0, false);
        var xy = new List<double[]>(); foreach (var o in offs) xy.Add(new[] { c[0] + o[0], c[1] + o[1] });
        BoltsSide("Bolt_keeper_" + name, xy, bd, dir > 0 ? z0 + t : z0 - t, dir);
    }
    static double[][] Corners(double hx, double hy) { return new[] { new[] { -hx, -hy }, new[] { hx, -hy }, new[] { hx, hy }, new[] { -hx, hy } }; }
    // lower works: ring gear and roller path bolts, crawler frame mounting pads and bolts, propel gearcase covers, tumbler and idler axles
    static void LowerPinsBolts()
    {
        if (DETAIL < 3 || !PinsBolts()) return;
        double ro = V("A_swing_dia") / 2, ri = ro - V("A_rack_width"), rg = (ro + ri) / 2;
        int n1 = (int)V("A_bolt_ring_gear_n"); var p1 = new List<double[]>();
        for (int i = 0; i < n1; i++) { double a = 2 * Math.PI * (i + 0.5) / n1; p1.Add(new[] { rg * Math.Cos(a), rg * Math.Sin(a) }); }
        BoltsPlan("Bolt_ring_gear", p1, V("A_bolt_ring_gear_d"), V("A_rack_top"));
        int n2 = (int)V("A_bolt_roller_path_n"); double rr2 = V("A_bolt_roller_path_r"); var p2 = new List<double[]>();
        for (int i = 0; i < n2; i++) { double a = 2 * Math.PI * i / n2; p2.Add(new[] { rr2 * Math.Cos(a), rr2 * Math.Sin(a) }); }
        BoltsPlan("Bolt_roller_path", p2, V("A_bolt_roller_path_d"), V("A_carbody_top"));
        Show("v04: ring gear bolts (swing rack to carbody) and roller path bolts");
        double cl = V("D_track_cl_lat"), w = V("V_shoe_wid"), inset = V("A_cframe_inset"), cbW = V("D_carbody_wid") / 2 - (Connections() ? V("A_carbody_clear") : 0);
        double mx = V("A_crawler_mount_x"), my0 = V("A_crawler_mount_y0"), my1 = V("A_crawler_mount_y1"), bdc = V("A_bolt_crawler_d");
        int nc = (int)V("A_bolt_crawler_n"); double xr = CXR(), xf = CXF(), r = CR();
        double gl = V("A_gearcase_len"), grr = V("A_bolt_gearcase_r"), ad = V("A_axle_dia"), ah = w / 2 - inset + V("A_axle_out");
        int ng = (int)V("A_bolt_gearcase_n");
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zFrameIn = side * (cl - w / 2 + inset), zFrameOut = side * (cl + w / 2 - inset);
            // pad between the carbody side face and the crawler frame's inner face, at mid height between the belt runs
            Side("Crawler_mount" + sfx, new List<List<Seg>> { SideRect(-mx, mx, my0, my1) }, Math.Min(side * cbW, zFrameIn), Math.Max(side * cbW, zFrameIn), false);
            var pc = new List<double[]>();
            foreach (double y in new[] { my0 + 200, my1 - 200 })
                for (int i = 0; i < nc; i++) pc.Add(new[] { -mx + 200 + i * (2 * mx - 400) / Math.Max(1, nc - 1), y });
            BoltsSide("Bolt_crawler_frame" + sfx, pc, bdc, zFrameOut, side);
            double zin = side > 0 ? cl - w / 2 : -cl + w / 2, zEnd = zin - side * gl;   // propel gearcase inner end (cover)
            var pg = new List<double[]>(); for (int i = 0; i < ng; i++) { double a = 2 * Math.PI * (i + 0.5) / ng; pg.Add(new[] { xr + grr * Math.Cos(a), r + grr * Math.Sin(a) }); }
            BoltsSide("Bolt_gearcase_cover" + sfx, pg, V("A_bolt_gearcase_d"), zEnd, -side);
            double za0 = side * cl - ah, za1 = side * cl + ah;
            if (Connections())
            {   // v04: through both bearing plates; the tumbler axle runs on into its propel gearcase (which ends at the inner plate)
                double pt = V("A_frame_end_plate_t"); za0 = side * (cl - w / 2 + inset - pt); za1 = side * (cl + w / 2 - inset + pt);
            }
            Cyl("Wheel_axle_tumbler" + sfx, new[] { xr, r, za0 }, new[] { xr, r, za1 }, ad);
            Cyl("Wheel_axle_idler" + sfx, new[] { xf, r, za0 }, new[] { xf, r, za1 }, ad);
            Show("v04: " + SideName("Crawler" + sfx) + " mounting pad and bolts, gearcase cover bolts, wheel axles");
        }
    }
    // upper works: sheave shaft with keeper plates, boom foot lugs with keeper plates, gantry foot pins, suspension rope pins
    static void UpperPinsBolts()
    {
        if (DETAIL < 3 || !PinsBolts()) return;
        double kt = V("A_keeper_t"), kbd = V("A_keeper_bolt_d"), off = 0.9 * kbd, bw = V("A_boom_wid") / 2;
        Cyl("Sheave_shaft", new[] { SHV[0], SHV[1], -bw }, new[] { SHV[0], SHV[1], bw }, V("A_sheave_shaft_dia"));
        double ks = V("A_keeper_sheave_half");
        Keeper("sheave_L", SHV, bw, 1, ks, ks, kt, kbd, Corners(ks - off, ks - off)); Keeper("sheave_R", SHV, -bw, -1, ks, ks, kt, kbd, Corners(ks - off, ks - off));
        double fh = V("A_footpin_half"), dt = V("A_deck_top"), lx = V("A_boom_foot_lug_half"), lu = V("A_boom_foot_lug_above");
        var lug = new List<List<Seg>> { SideRect(FOOT[0] - lx, FOOT[0] + lx, dt, FOOT[1] + lu) };
        Side("Boom_foot_lug_L", lug, bw, fh, false); Side("Boom_foot_lug_R", lug, -fh, -bw, false);
        double fx = V("A_keeper_foot_hx"), fy = Math.Min(V("A_keeper_foot_hy"), FOOT[1] - dt - 5);
        Keeper("boom_foot_L", FOOT, fh, 1, fx, fy, kt, kbd, Corners(fx - off, fy - off)); Keeper("boom_foot_R", FOOT, -fh, -1, fx, fy, kt, kbd, Corners(fx - off, fy - off));
        double Ht = V("V_house_top"), glat = V("A_gantry_lat"), hw = V("A_gantry_leg") / 2, gu = V("A_gantry_pin_up"), go = V("A_gantry_pin_out"), gd = V("A_gantry_pin_dia");
        double[] Ap = P2(V("A_gantry_apex_fwd"), V("A_gantry_apex_up")); int gi = 0;
        foreach (var foot in new[] { V("A_gantry_ffoot"), V("A_gantry_rfoot") })
        {
            double cx = foot + (Ap[0] - foot) * gu / (Ap[1] - Ht), cy = Ht + gu;   // on the leg centre line, gu above the roof
            foreach (int side in new[] { 1, -1 }) { gi++; Cyl("Gantry_foot_pin_" + gi, new[] { cx, cy, side * (glat - hw - go) }, new[] { cx, cy, side * (glat + hw + go) }, gd); }
        }
        double sl = V("A_susp_lat_out") + V("A_susp_rope_dia") / 2 + V("A_susp_pin_out"), sdia = V("A_susp_pin_dia");
        double[] E = Boom(V("V_boom_len") - V("A_susp_end_back"), V("A_susp_end_n"));
        Cyl("Susp_pin_gantry", new[] { Ap[0], Ap[1], -sl }, new[] { Ap[0], Ap[1], sl }, sdia);
        // at the boom point the strands end beside the sheaves (inside their radius), so one short pin per side, outboard of the sheaves
        double si = V("A_susp_lat_in") - V("A_susp_rope_dia") / 2 - V("A_susp_pin_out");
        Cyl("Susp_pin_boom_L", new[] { E[0], E[1], si }, new[] { E[0], E[1], sl }, sdia);
        Cyl("Susp_pin_boom_R", new[] { E[0], E[1], -sl }, new[] { E[0], E[1], -si }, sdia);
        Show("v04: sheave shaft and keepers, boom foot lugs and keepers, gantry foot pins, suspension rope pins");
    }
    // front: keeper plates and bolts on the equalizer pin, the bail side pins and the handle-to-dipper pins
    static void FrontPinsBolts()
    {
        if (DETAIL < 3 || !PinsBolts()) return;
        double kt = V("A_keeper_t"), kbd = V("A_keeper_bolt_d"), off = 0.9 * kbd;
        double ez = V("A_equalizer_w") / 2 + 50, ex = V("A_keeper_eq_hx"), ey = V("A_keeper_eq_hy");
        var two = new[] { new[] { -(ex - off), 0.0 }, new[] { ex - off, 0.0 } };
        Keeper("equalizer_L", BAIL, ez, 1, ex, ey, kt, kbd, two); Keeper("equalizer_R", BAIL, -ez, -1, ex, ey, kt, kbd, two);
        double bz = V("A_dip_wid") / 2 + V("A_bail_gap") + V("A_bail_arm_t") + 30, bh = V("A_keeper_bail_half");
        var bp = Hnd(D4 + V("A_bail_s_off"), V("A_bailpin_n"));
        Keeper("bail_pin_L", bp, bz, 1, bh, bh, kt, kbd, Corners(bh - off, bh - off)); Keeper("bail_pin_R", bp, -bz, -1, bh, bh, kt, kbd, Corners(bh - off, bh - off));
        double hz = V("A_leg_gap") / 2 + V("A_leg_wid") + V("A_dlug_t"), hh = Math.Min(V("A_keeper_hpin_half"), V("A_hpin_s") - 10);   // stays behind the dipper back
        var hpn = Hnd(D4 - V("A_hpin_s"), 0);
        Keeper("handle_pin_L", hpn, hz, 1, hh, hh, kt, kbd, Corners(hh - off, hh - off)); Keeper("handle_pin_R", hpn, -hz, -1, hh, hh, kt, kbd, Corners(hh - off, hh - off));
        Show("v04: keeper plates and bolts on the equalizer, bail and handle pins");
    }
    static int ExpectedBolts() { return (int)(V("A_bolt_ring_gear_n") + V("A_bolt_roller_path_n") + 4 * V("A_bolt_crawler_n") + 2 * V("A_bolt_gearcase_n")) + 2 * 4 + 2 * 4 + 2 * 2 + 2 * 4 + 2 * 4; }

    // ---------- v04 step 3: drives and electrical (switch G_drives = 1) ----------
    // Motor counts are V values (M1 parameters: OEM sheet and nameplates); the auxiliary transformer is read from its nameplate
    // (IMG20261009111026-111030). Every size and position is an A value: the layout follows the drum video (VID20261009112113:
    // drum in the house, two ropes up through a roof opening, small winch beside it) and the general rope-shovel arrangement.
    static bool Drives() { return DETAIL >= 3 && Has("G_drives") && V("G_drives") > 0; }
    static double[] DrumC() { return P2(V("A_hdrum_x"), V("A_hdrum_y")); }   // hoist drum axis (fwd, up); the drum runs across the house (lat)
    static List<Seg> PlanCircle(double cx, double cz, double r)
    {
        return new List<Seg> { new Seg(PlanM(cx + r, cz), PlanM(cx - r, cz), PlanM(cx, cz + r)), new Seg(PlanM(cx - r, cz), PlanM(cx + r, cz), PlanM(cx, cz - r)) };
    }
    static double[][] UpperTangent(double[] c1, double r1, double[] c2, double r2)
    {   // common tangent with both circles below it (rope over the top of the drum and of the sheave): {point on circle 1, point on circle 2}
        double dx = c2[0] - c1[0], dy = c2[1] - c1[1], L = Math.Sqrt(dx * dx + dy * dy), ph = Math.Atan2(dy, dx), a = Math.Acos((r1 - r2) / L);
        double th = Math.Sin(ph + a) > Math.Sin(ph - a) ? ph + a : ph - a;
        return new[] { P2(c1[0] + r1 * Math.Cos(th), c1[1] + r1 * Math.Sin(th)), P2(c2[0] + r2 * Math.Cos(th), c2[1] + r2 * Math.Sin(th)) };
    }
    static double[][] BackfallLine() { return UpperTangent(DrumC(), V("A_hdrum_pitch_dia") / 2, SHV, RopeR()); }
    static double[] RoofOpening()
    {   // where the back falls cross the roof slab, plus a margin: {x0, x1, half width}
        var tg = BackfallLine(); double Ht = V("V_house_top"), rt = V("A_house_roof_t"), m = V("A_roof_open_margin");
        Func<double, double> xAt = y => tg[0][0] + (y - tg[0][1]) * (tg[1][0] - tg[0][0]) / (tg[1][1] - tg[0][1]);
        double xa = xAt(Ht - rt), xb = xAt(Ht);
        double lat = V("A_backfall_lat"); if (RopeWrap()) { lat = 0; foreach (var l in HoistLats()) lat = Math.Max(lat, Math.Abs(l)); }
        return new[] { Math.Min(xa, xb) - m, Math.Max(xa, xb) + m, lat + V("A_hoist_rope_dia") / 2 + m };
    }
    static double[] SwingUnit(int side)
    {   // swing gearcase axis {fwd, lat}: the pinion is drawn as its root cylinder at the meshing distance, root circle just clear of the rack tooth tips
        double rc = V("A_swing_dia") / 2 + V("A_rack_depth") + V("A_swing_mesh_clear") + V("A_swing_pinion_dia") / 2, x = V("A_swing_unit_x");
        return new[] { x, side * Math.Sqrt(rc * rc - x * x) };
    }
    static void HouseShell(double W2)
    {   // hollow machinery house (walls and roof) so the machinery can stand inside; opening in the roof where the hoist ropes leave
        double x0 = V("A_cw_front"), x1 = V("A_house_front"), dt = V("A_deck_top"), Ht = V("V_house_top"), t = V("A_house_wall_t"), rt = V("A_house_roof_t");
        Plan("House", new List<List<Seg>> { PlanRect(x0, x1, -W2, W2), PlanRect(x0 + t, x1 - t, -W2 + t, W2 - t) }, dt, Ht);
        var op = RoofOpening();
        Plan("House_roof", new List<List<Seg>> { PlanRect(x0 + t, x1 - t, -W2 + t, W2 - t), PlanRect(op[0], op[1], -op[2], op[2]) }, Ht - rt, Ht);
        Show(string.Format("v04: machinery house as walls and roof; hoist rope opening in the roof at x {0:0}..{1:0}", op[0], op[1]));
    }
    static void Caliper(string name, double x, double yTop, double z0, double z1)
    {   // U-shaped brake caliper over the disc rim: 10 mm clear of each disc face, 20 mm above the rim
        double a = V("A_caliper_side"), h = V("A_caliper_h"), L = V("A_caliper_len") / 2;
        LatSolid(name, new List<List<Seg>> { Poly(new List<double[]> { LatM(yTop - h, z0 - 10 - a), LatM(yTop - h, z0 - 10), LatM(yTop + 20, z0 - 10), LatM(yTop + 20, z1 + 10),
            LatM(yTop - h, z1 + 10), LatM(yTop - h, z1 + 10 + a), LatM(yTop + 20 + a, z1 + 10 + a), LatM(yTop + 20 + a, z0 - 10 - a) }) }, x - L, x + L);
    }
    static void UpperDrives()
    {
        if (!Drives()) return;
        double dt = V("A_deck_top"), W2 = V("V_house_wid") / 2, t = V("A_house_wall_t");
        // hoist: grooved drum (barrel = pitch circle less the rope radius), flanges, stub shafts, pedestal; gearcase on the machine's left end;
        // two motors behind the drum on a plinth, each with a disc brake on its free end
        var C = DrumC(); double rp = V("A_hdrum_pitch_dia") / 2, hl = V("A_hdrum_len") / 2, ft = V("A_hdrum_flange_t"), fr = V("A_hdrum_flange_dia") / 2, sd = V("A_hdrum_shaft_dia");
        Cyl("Drum_hoist", new[] { C[0], C[1], -hl }, new[] { C[0], C[1], hl }, 2 * rp - V("A_hoist_rope_dia"));
        Cyl("Drum_hoist_flange_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -hl }, 2 * fr);
        Cyl("Drum_hoist_flange_2", new[] { C[0], C[1], hl }, new[] { C[0], C[1], hl + ft }, 2 * fr);
        double zg = hl + ft + V("A_hdrum_shaft_out"), pw = V("A_hdrum_ped_w"), ph = V("A_hdrum_ped_half");   // gearcase inner face at z = -zg; pedestal z = zg..zg + pw
        Cyl("Drum_hoist_shaft_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -zg }, sd);
        Cyl("Drum_hoist_shaft_2", new[] { C[0], C[1], hl + ft }, new[] { C[0], C[1], zg + pw }, sd);
        Plan("Drum_hoist_pedestal", new List<List<Seg>> { PlanRect(C[0] - ph, C[0] + ph, zg, zg + pw) }, dt, C[1] - sd / 2);
        double mr = V("A_hmotor_dia") / 2, ml = V("A_hmotor_len"), my = dt + V("A_hmotor_foot") + mr, gw = V("A_hgear_w");
        double[] mx = { C[0] - V("A_hmotor_back"), C[0] - V("A_hmotor_back") - V("A_hmotor_pitch") };
        Side("Gearcase_hoist", new List<List<Seg>> { SideRect(mx[1] - mr - V("A_hgear_margin"), C[0] + V("A_hgear_front"), dt, C[1] + V("A_hgear_above")) }, -zg - gw, -zg, false);
        Plan("Plinth_hoist_motors", new List<List<Seg>> { PlanRect(mx[1] - mr, mx[0] + mr, -zg, -zg + ml) }, dt, my - mr);
        double bdi = V("A_brake_dia"), bt = V("A_brake_t"), bg = V("A_brake_gap"), z1 = -zg + ml;
        for (int i = 0; i < 2; i++)
        {
            string k = "_" + (i + 1);
            Cyl("Motor_hoist" + k, new[] { mx[i], my, -zg }, new[] { mx[i], my, z1 }, 2 * mr);
            Cyl("Brake_shaft_hoist" + k, new[] { mx[i], my, z1 }, new[] { mx[i], my, z1 + bg }, V("A_brake_shaft_dia"));
            Cyl("Brake_disc_hoist" + k, new[] { mx[i], my, z1 + bg }, new[] { mx[i], my, z1 + bg + bt }, bdi);
            if (Connections()) CaliperFront("Brake_caliper_hoist" + k, mx[i], my, bdi / 2, z1 + bg, z1 + bg + bt, dt);   // v04: on a post from the deck
            else Caliper("Brake_caliper_hoist" + k, mx[i], my + bdi / 2, z1 + bg, z1 + bg + bt);
        }
        // dipper trip winch: small drum and motor on a plinth beside the hoist drum
        double tx = V("A_trip_winch_x"), tz = V("A_trip_winch_z0"), tr = V("A_trip_drum_dia") / 2, tl = V("A_trip_drum_len"), ty = dt + V("A_trip_foot") + tr;
        Plan("Plinth_trip_winch", new List<List<Seg>> { PlanRect(tx - tr, tx + tr, tz, tz + tl + V("A_tmotor_len")) }, dt, ty - tr);
        Cyl("Drum_trip_winch", new[] { tx, ty, tz }, new[] { tx, ty, tz + tl }, 2 * tr);
        Cyl("Motor_trip_winch", new[] { tx, ty, tz + tl }, new[] { tx, ty, tz + tl + V("A_tmotor_len") }, 2 * tr);
        Show("v04: hoist drum, gearcase, 2 hoist motors with disc brakes; dipper trip winch");
        // swing: two vertical motors on planetary gearcases; output shafts through the deck to pinions meshing with the swing rack
        double pr = V("A_swing_pinion_dia") / 2, py0 = V("A_carbody_top") + V("A_swing_pinion_gap"), py1 = V("A_rack_top"), gh = V("A_swing_gear_h");
        foreach (int side in new[] { 1, -1 })
        {
            var su = SwingUnit(side); string s = side > 0 ? "_L" : "_R";
            Cyl("Swing_pinion" + s, new[] { su[0], py0, su[1] }, new[] { su[0], py1, su[1] }, 2 * pr);
            Cyl("Swing_pinion_shaft" + s, new[] { su[0], py1, su[1] }, new[] { su[0], dt, su[1] }, V("A_swing_shaft_dia"));
            Cyl("Gearcase_swing" + s, new[] { su[0], dt, su[1] }, new[] { su[0], dt + gh, su[1] }, V("A_swing_gear_dia"));
            Cyl("Motor_swing" + s, new[] { su[0], dt + gh, su[1] }, new[] { su[0], dt + gh + V("A_smotor_len"), su[1] }, V("A_smotor_dia"));
        }
        Show("v04: 2 swing drives (vertical motor, gearcase, pinion through the deck to the swing rack)");
        // collector ring housing (turns with the house) over the rings on the swing axis
        double chr = V("A_collector_house_dia") / 2, cht = V("A_collector_house_t"), chh = V("A_collector_house_h");
        Plan("Collector_housing", new List<List<Seg>> { PlanCircle(0, 0, chr), PlanCircle(0, 0, chr - cht) }, dt, dt + chh);
        Cyl("Collector_housing_lid", new[] { 0.0, dt + chh, 0 }, new[] { 0.0, dt + chh + cht, 0 }, 2 * chr);
        // electrical room: drive cabinet line-up on the machine's right wall (grey louvred cabinets in IMG20261008113841; S120 modules per M1);
        // auxiliary transformer (nameplate ZLSC-300/6.6, 6600/690/415 V), main drive transformer (assumed: needed, not photographed) and 6.6 kV switchgear on the left wall
        int nc = (int)V("A_drive_cab_n"); double cw = V("A_drive_cab_w"), cd = V("A_drive_cab_d"), cx0 = V("A_drive_cab_x0"), zi = W2 - t - 10;
        var cl = new List<List<Seg>>(); for (int i = 0; i < nc; i++) cl.Add(PlanRect(cx0 + i * (cw + 10), cx0 + i * (cw + 10) + cw, zi - cd, zi));
        Plan("Cabinet_drive", cl, dt, dt + V("A_drive_cab_h"));
        Action<string, string> box = (nm, key) => Plan(nm, new List<List<Seg>> { PlanRect(V(key + "_x0"), V(key + "_x0") + V(key + "_len"), -zi, -zi + V(key + "_dep")) }, dt, dt + V(key + "_h"));
        box("Transformer_auxiliary", "A_auxtr"); box("Transformer_main_drive", "A_maintr"); box("Switchgear_hv", "A_hvsw");
        Show("v04: collector ring housing; electrical room (" + nc + " drive cabinets, auxiliary and main transformers, 6.6 kV switchgear)");
        // crowd motor on top of the crowd gearcase on the boom (rack-and-pinion crowd: the crowd machinery rides on the boom)
        // 5 mm clear of the sloping gearcase top: a cylinder touching it along a line leaves a numerical sliver in the interference check
        double sc = (V("A_gearcase_s0") + V("A_gearcase_s1")) / 2, cr = V("A_cmotor_dia") / 2; var cm = Boom(sc, BoomH(sc) + V("A_crowdcase_h") + cr + 5);
        if (Connections())
        {   // v04: the motor sits 10 mm deep in a cradle on the gearcase top (the cradle carries its feet)
            double bh = V("A_cmotor_base_h"), b0 = sc - cr, b1 = sc + cr, cgh = V("A_crowdcase_h");
            Side("Base_motor_crowd", new List<List<Seg>> { SidePoly(Boom(b0, BoomH(b0) + cgh), Boom(b1, BoomH(b1) + cgh), Boom(b1, BoomH(b1) + cgh + bh), Boom(b0, BoomH(b0) + cgh + bh)) },
                -V("A_cmotor_len") / 2, V("A_cmotor_len") / 2, false);
            cm = Boom(sc, BoomH(sc) + cgh + bh + cr - 10);
        }
        Cyl("Motor_crowd", new[] { cm[0], cm[1], -V("A_cmotor_len") / 2 }, new[] { cm[0], cm[1], V("A_cmotor_len") / 2 }, 2 * cr);
        Show("v04: crowd motor on the crowd gearcase");
    }
    static void LowerDrives()
    {
        if (!Drives()) return;
        // collector rings on the swing axis (stationary with the lower works; the brush housing turns with the house): 6.6 kV from the trailing cable
        double y0 = V("A_swing_top"), top = V("A_collector_top"), rr = V("A_collector_ring_dia") / 2, rt = V("A_collector_ring_t"), pch = V("A_collector_ring_pitch"), cr = V("A_collector_core_dia") / 2;
        Cyl("Collector_core", new[] { 0.0, y0, 0 }, new[] { 0.0, top, 0 }, 2 * cr);
        int n = (int)V("A_collector_ring_n");
        for (int i = 0; i < n; i++) { double yc = top - 100 - i * pch; Plan("Collector_ring_" + (i + 1), new List<List<Seg>> { PlanCircle(0, 0, rr), PlanCircle(0, 0, cr) }, yc - rt / 2, yc + rt / 2); }
        Show("v04: collector rings on the swing centre (" + n + " rings)");
        // propel: one motor per crawler, inboard of its gearcase, on an adapter that clears the cover bolts
        double cl = V("D_track_cl_lat"), w = V("V_shoe_wid"), xr = CXR(), ya = CR() + V("A_pmotor_up"), gl = V("A_gearcase_len"), al = V("A_pmotor_adapter_len"), pl = V("A_pmotor_len");
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zEnd = side * (cl - w / 2 - gl);
            Cyl("Coupling_propel" + sfx, new[] { xr, ya, zEnd }, new[] { xr, ya, zEnd - side * al }, V("A_pmotor_adapter_dia"));
            Cyl("Motor_propel" + sfx, new[] { xr, ya, zEnd - side * al }, new[] { xr, ya, zEnd - side * (al + pl) }, V("A_pmotor_dia"));
        }
        Show("v04: 2 propel motors on the propel gearcases");
    }
    // ---------- v04 connections (switch G_connections; the 2026-11-27 connection audit found floating and loose parts) ----------
    static bool Connections() { return DETAIL >= 3 && Has("G_connections") && V("G_connections") > 0; }
    static void LowerConnections()
    {   // bearing plates carry the tumbler and idler axles from the crawler frame (inside and outside the wheel); brackets and shafts carry
        // the bottom rollers from the frame underside
        if (!Connections()) return;
        double cl = V("D_track_cl_lat"), w = V("V_shoe_wid"), inset = V("A_cframe_inset"), pt = V("A_frame_end_plate_t"), rb = V("A_frame_boss_r");
        double r = CR(), t = V("A_belt_t"), gap = V("A_wheel_gap"), rw = WheelR(), rr = V("A_roller_dia") / 2, xr = CXR(), xf = CXF(), fy0 = t + 2 * gap + 2 * rr;
        int nr = (int)V("A_roller_n"); double xa = xr + rw + gap + rr, xb = xf - rw - gap - rr, bt = V("A_roller_bracket_t"), rs = V("A_roller_shaft_dia") / 2, yc = t + gap + rr;
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zi = side * (cl - w / 2 + inset), zo = side * (cl + w / 2 - inset);
            foreach (var wh in new[] { new { x = xr, dir = 1, n = "tumbler" }, new { x = xf, dir = -1, n = "idler" } })
            {
                double xe = wh.x + wh.dir * (rw + gap + 200);   // the strip runs 200 mm along the frame
                double[] A = P2(wh.x, r + rb), Bp = P2(xe, r + rb), Cp = P2(xe, r - rb), Dp = P2(wh.x, r - rb), M = P2(wh.x - wh.dir * rb, r);
                var plate = new List<List<Seg>> { new List<Seg> { new Seg(SideM(A), SideM(Bp), null), new Seg(SideM(Bp), SideM(Cp), null), new Seg(SideM(Cp), SideM(Dp), null), new Seg(SideM(Dp), SideM(A), SideM(M)) } };
                Side("Crawler_frame_end_" + wh.n + "_in" + sfx, plate, Math.Min(zi, zi - side * pt), Math.Max(zi, zi - side * pt), false);
                Side("Crawler_frame_end_" + wh.n + "_out" + sfx, plate, Math.Min(zo, zo + side * pt), Math.Max(zo, zo + side * pt), false);
            }
            var bi = new List<List<Seg>>(); var bo = new List<List<Seg>>();
            for (int i = 0; i < nr; i++)
            {
                double x = xa + (xb - xa) * i / Math.Max(1, nr - 1);
                bi.Add(SideRect(x - rs - 60, x + rs + 60, yc - rs - 60, fy0)); bo.Add(SideRect(x - rs - 60, x + rs + 60, yc - rs - 60, fy0));
                Cyl("Crawler_roller_shaft" + sfx + "_" + (i + 1), new[] { x, yc, zi }, new[] { x, yc, zo }, 2 * rs);
            }
            Side("Crawler_roller_bracket_in" + sfx, bi, Math.Min(zi, zi + side * bt), Math.Max(zi, zi + side * bt), false);
            Side("Crawler_roller_bracket_out" + sfx, bo, Math.Min(zo, zo - side * bt), Math.Max(zo, zo - side * bt), false);
            Show("v04: " + SideName("Crawler" + sfx) + " wheel bearing plates, roller brackets and shafts");
        }
    }
    static void BaseFlange(string name, double x0, double x1, double z0, double z1, double y, int sides)
    {   // flange plate along the chosen sides of a rectangular foot (1 = -z, 2 = +z, 4 = -x, 8 = +x) standing on a face at height y, with a bolt
        // head about every 600 mm. The x strips stop 1 mm short of the z strips, so the pieces stay separate bodies.
        double fw = V("A_flange_w"), ft = V("A_flange_t"), bd = V("A_flange_bolt_d");
        bool zm = (sides & 1) != 0, zp = (sides & 2) != 0, xm = (sides & 4) != 0, xp = (sides & 8) != 0;
        double ex0 = xm ? x0 - fw : x0, ex1 = xp ? x1 + fw : x1;
        var loops = new List<List<Seg>>(); var pts = new List<double[]>();
        Action<double, double, double, double, bool> strip = (a0, a1, b0, b1, alongX) =>
        {
            loops.Add(PlanRect(a0, a1, b0, b1)); double L = alongX ? a1 - a0 : b1 - b0; int nb = Math.Max(2, (int)Math.Round(L / 600));
            for (int i = 0; i < nb; i++) { double f = (i + 0.5) / nb; pts.Add(alongX ? new[] { a0 + f * (a1 - a0), (b0 + b1) / 2 } : new[] { (a0 + a1) / 2, b0 + f * (b1 - b0) }); }
        };
        if (zm) strip(ex0, ex1, z0 - fw, z0, true);
        if (zp) strip(ex0, ex1, z1, z1 + fw, true);
        if (xm) strip(x0 - fw, x0, z0 + 1, z1 - 1, false);
        if (xp) strip(x1, x1 + fw, z0 + 1, z1 - 1, false);
        Plan("Flange_" + name, loops, y, y + ft);
        BoltsPlan("Bolt_flange_" + name, pts, bd, y + ft);
    }
    static void RingFlange(string name, double cx, double cz, double rIn, double y, int n)
    {   // ring flange round a vertical cylinder of radius rIn standing on a face at height y, with n bolt heads
        double fw = V("A_flange_w"), ft = V("A_flange_t"), bd = V("A_flange_bolt_d");
        Plan("Flange_" + name, new List<List<Seg>> { PlanCircle(cx, cz, rIn + fw), PlanCircle(cx, cz, rIn) }, y, y + ft);
        var pts = new List<double[]>(); for (int i = 0; i < n; i++) { double a = 2 * Math.PI * (i + 0.5) / n; pts.Add(new[] { cx + (rIn + fw / 2) * Math.Cos(a), cz + (rIn + fw / 2) * Math.Sin(a) }); }
        BoltsPlan("Bolt_flange_" + name, pts, bd, y + ft);
    }
    static void CaliperFront(string name, double cx, double cy, double R, double z0, double z1, double yBase)
    {   // brake caliper straddling the disc rim at its front (+x): in plan a U round the rim (10 mm clear of each disc face, 20 mm beyond the
        // rim), on a post standing on the deck
        double a = V("A_caliper_side"), h = V("A_caliper_h"), L = V("A_caliper_len") / 2, xr0 = cx + R + 20, xr1 = xr0 + a;
        Plan(name, new List<List<Seg>> { Poly(new List<double[]> { PlanM(cx + R - h, z0 - 10 - a), PlanM(cx + R - h, z0 - 10), PlanM(xr0, z0 - 10), PlanM(xr0, z1 + 10),
            PlanM(cx + R - h, z1 + 10), PlanM(cx + R - h, z1 + 10 + a), PlanM(xr1, z1 + 10 + a), PlanM(xr1, z0 - 10 - a) }) }, cy - L, cy + L);
        Plan(name.Replace("caliper", "post"), new List<List<Seg>> { PlanRect(xr0, xr1, z0 - 10 - a, z1 + 10 + a) }, yBase, cy - L);
    }
    static void UpperConnections()
    {   // bolted base flanges for the equipment that only stood on the deck or roof
        if (!Connections() || !Drives()) return;
        double dt = V("A_deck_top"), W2 = V("V_house_wid") / 2, t = V("A_house_wall_t"), zi = W2 - t - 10, Ht = V("V_house_top");
        int nc = (int)V("A_drive_cab_n"); double cw = V("A_drive_cab_w"), cd = V("A_drive_cab_d"), cx0 = V("A_drive_cab_x0");
        BaseFlange("drive_cabinets", cx0, cx0 + nc * (cw + 10) - 10, zi - cd, zi, dt, 1 | 8);   // room side and the end away from the rear wall
        Action<string, string, int> wallBox = (nm, key, sides) => BaseFlange(nm, V(key + "_x0"), V(key + "_x0") + V(key + "_len"), -zi, -zi + V(key + "_dep"), dt, sides);
        wallBox("transformer_auxiliary", "A_auxtr", 2 | 8); wallBox("transformer_main_drive", "A_maintr", 2 | 4 | 8); wallBox("switchgear_hv", "A_hvsw", 2 | 4 | 8);
        var C = DrumC(); double hl = V("A_hdrum_len") / 2, ft = V("A_hdrum_flange_t"), zg = hl + ft + V("A_hdrum_shaft_out"), gw = V("A_hgear_w"), mr = V("A_hmotor_dia") / 2;
        double mx0 = C[0] - V("A_hmotor_back"), mx1 = mx0 - V("A_hmotor_pitch"), ml = V("A_hmotor_len");
        BaseFlange("gearcase_hoist", mx1 - mr - V("A_hgear_margin"), C[0] + V("A_hgear_front"), -zg - gw, -zg, dt, 1 | 4 | 8);
        BaseFlange("plinth_hoist_motors", mx1 - mr, mx0 + mr, -zg, -zg + ml, dt, 2 | 4 | 8);
        double tx = V("A_trip_winch_x"), tz = V("A_trip_winch_z0"), tr = V("A_trip_drum_dia") / 2;
        BaseFlange("plinth_trip_winch", tx - tr, tx + tr, tz, tz + V("A_trip_drum_len") + V("A_tmotor_len"), dt, 15);
        double ph = V("A_hdrum_ped_half"), pw = V("A_hdrum_ped_w");
        BaseFlange("drum_hoist_pedestal", C[0] - ph, C[0] + ph, zg, zg + pw, dt, 15);
        foreach (int side in new[] { 1, -1 })
        {
            var su = SwingUnit(side); string s = side > 0 ? "_L" : "_R";
            RingFlange("gearcase_swing" + s, su[0], su[1], V("A_swing_gear_dia") / 2, dt, 8);
            RingFlange("motor_swing" + s, su[0], su[1], V("A_smotor_dia") / 2, dt + V("A_swing_gear_h"), 8);
        }
        RingFlange("collector_housing", 0, 0, V("A_collector_house_dia") / 2, dt, 8);
        double fs = V("A_filter_size") / 2, ff = V("A_filter_fwd"), fl = V("A_filter_lat");
        BaseFlange("house_filter_L", ff - fs, ff + fs, fl - fs, fl + fs, Ht, 15); BaseFlange("house_filter_R", ff - fs, ff + fs, -fl - fs, -fl + fs, Ht, 15);
        Show("v04: bolted base flanges under the cabinets, transformers, switchgear, gearcases, plinths, drum pedestal, collector housing, swing motors and roof filters");
    }
    // GA checks for step 3, measured on the assembled bodies (the house is at swing 0 in the GA, so machine coordinates apply)
    static void DriveChecks(Dictionary<string, Body2> bd)
    {
        int nm = 0; foreach (var k in bd.Keys) if (System.Text.RegularExpressions.Regex.IsMatch(k, "^Motor_(hoist|swing|crowd|propel)")) nm++;
        Check("Drive motors (2 hoist, 2 swing, 1 crowd, 2 propel: M1 counts)", V("V_hoist_motor_n") + V("V_swing_motor_n") + V("V_crowd_motor_n") + V("V_propel_motor_n"), nm, 0, "motors");
        var dc = Centroid(bd["Drum_hoist"]); double rp = V("A_hdrum_pitch_dia") / 2, wDrum = 0, wShv = 0, wTan = 0; int n = 0;
        foreach (var kv in bd)
        {
            if (!kv.Key.StartsWith("Hoist_backfall")) continue; n++;
            var caps = CapCentres(kv.Value); if (caps.Count != 2) { wDrum = 1e9; continue; }
            var lo = caps[0][1] < caps[1][1] ? caps[0] : caps[1]; var up = caps[0][1] < caps[1][1] ? caps[1] : caps[0];
            var shv = Centroid(bd[up[2] > 0 ? SideName("Sheave_L") : SideName("Sheave_R")]);
            wDrum = Math.Max(wDrum, Math.Abs(Math.Sqrt(Math.Pow(lo[0] - dc[0], 2) + Math.Pow(lo[1] - dc[1], 2)) - rp));
            wShv = Math.Max(wShv, Math.Abs(Math.Sqrt(Math.Pow(up[0] - shv[0], 2) + Math.Pow(up[1] - shv[1], 2)) - RopeR()));
            double ux = up[0] - lo[0], uy = up[1] - lo[1], ul = Math.Sqrt(ux * ux + uy * uy), rx = lo[0] - dc[0], ry = lo[1] - dc[1], rl = Math.Sqrt(rx * rx + ry * ry);
            wTan = Math.Max(wTan, Math.Abs(Math.Asin(Math.Max(-1, Math.Min(1, (ux * rx + uy * ry) / (ul * rl))))) * 180 / Math.PI);
        }
        Check("Hoist back falls found (drum to sheave)", RopeWrap() ? HoistLats().Length : 2, n, 0, "ropes");
        Check("Back fall lower end on the drum pitch circle (worst rope)", 0, wDrum, 1, "mm");
        Check("Back fall upper end on the sheave pitch circle (worst rope)", 0, wShv, 1, "mm");
        Check("Back fall leaves the drum on a tangent (worst angle error)", 0, wTan, 0.1, "deg");
        // swing pinions: root circle clearance to the rack tooth tips, measured (pinion axis radius - pinion radius - largest rack radius facing it)
        double worst = 0; int np = 0;
        foreach (var kv in bd)
        {
            if (!System.Text.RegularExpressions.Regex.IsMatch(kv.Key, "^Swing_pinion_[LR]$")) continue; np++;
            var c = Centroid(kv.Value); double rc = Math.Sqrt(c[0] * c[0] + c[2] * c[2]), ang = Math.Atan2(c[2], c[0]);
            var ex = Ext(kv.Value, 1, 0, 0); double rpn = ex[0] - c[0], tip = 0;
            for (double da = -2; da <= 2.0001; da += 0.05) { double a = ang + da * Math.PI / 180; var e = Ext(bd["Swing_rack"], Math.Cos(a), 0, Math.Sin(a)); tip = Math.Max(tip, e[0] * Math.Cos(a) + e[2] * Math.Sin(a)); }
            worst = Math.Max(worst, Math.Abs(rc - rpn - tip - V("A_swing_mesh_clear")));
        }
        Check("Swing pinions found", 2, np, 0, "pinions");
        Check("Swing pinion root circle clear of the rack tooth tips by A_swing_mesh_clear (worst error)", 0, worst, 0.5, "mm");
    }

    // v02: colours from the WK-20 field photo (yellow house, black boom and handle, red sheaves and hoist ropes)
    static void Colorize()
    {
        if (DETAIL < 2) return;
        var map = new List<KeyValuePair<string, double[]>> {
            new KeyValuePair<string, double[]>("Cab_window", new double[] { 0.10, 0.16, 0.28 }),
            new KeyValuePair<string, double[]>("Hoist_", new double[] { 0.72, 0.12, 0.10 }),
            new KeyValuePair<string, double[]>("Sheave", new double[] { 0.72, 0.12, 0.10 }),
            new KeyValuePair<string, double[]>("Suspension", new double[] { 0.30, 0.30, 0.30 }),
            new KeyValuePair<string, double[]>("Tooth_", new double[] { 0.62, 0.62, 0.60 }),
            new KeyValuePair<string, double[]>("Shroud", new double[] { 0.62, 0.62, 0.60 }),
            new KeyValuePair<string, double[]>("Dipper", new double[] { 0.34, 0.34, 0.34 }), new KeyValuePair<string, double[]>("Door", new double[] { 0.34, 0.34, 0.34 }),
            new KeyValuePair<string, double[]>("Snubber", new double[] { 0.34, 0.34, 0.34 }), new KeyValuePair<string, double[]>("Bail", new double[] { 0.34, 0.34, 0.34 }),
            new KeyValuePair<string, double[]>("Equalizer", new double[] { 0.34, 0.34, 0.34 }), new KeyValuePair<string, double[]>("Pitch_brace", new double[] { 0.34, 0.34, 0.34 }),
            new KeyValuePair<string, double[]>("Boom", new double[] { 0.12, 0.12, 0.12 }), new KeyValuePair<string, double[]>("Crowd_gearcase", new double[] { 0.12, 0.12, 0.12 }),
            new KeyValuePair<string, double[]>("Handle", new double[] { 0.12, 0.12, 0.12 }), new KeyValuePair<string, double[]>("Saddle", new double[] { 0.12, 0.12, 0.12 }),
            new KeyValuePair<string, double[]>("Shipper", new double[] { 0.12, 0.12, 0.12 }), new KeyValuePair<string, double[]>("Gantry", new double[] { 0.12, 0.12, 0.12 }),
            new KeyValuePair<string, double[]>("Walkway", new double[] { 0.22, 0.22, 0.22 }),
            new KeyValuePair<string, double[]>("Crawler", new double[] { 0.22, 0.22, 0.22 }), new KeyValuePair<string, double[]>("Tumbler", new double[] { 0.22, 0.22, 0.22 }),
            new KeyValuePair<string, double[]>("Idler", new double[] { 0.22, 0.22, 0.22 }), new KeyValuePair<string, double[]>("Roller", new double[] { 0.22, 0.22, 0.22 }),
            new KeyValuePair<string, double[]>("Propel", new double[] { 0.22, 0.22, 0.22 }), new KeyValuePair<string, double[]>("Carbody", new double[] { 0.40, 0.40, 0.40 }),
            new KeyValuePair<string, double[]>("Swing_rack", new double[] { 0.40, 0.40, 0.40 }), new KeyValuePair<string, double[]>("Pintle", new double[] { 0.40, 0.40, 0.40 }),
            new KeyValuePair<string, double[]>("", new double[] { 0.95, 0.74, 0.06 }) };   // everything else: house yellow
        if (DETAIL >= 3) map.InsertRange(0, new[] {
            new KeyValuePair<string, double[]>("Flange_", new double[] { 0.35, 0.35, 0.35 }), new KeyValuePair<string, double[]>("Base_motor", new double[] { 0.30, 0.30, 0.30 }),
            new KeyValuePair<string, double[]>("Door_latch_bar", new double[] { 0.55, 0.55, 0.55 }), new KeyValuePair<string, double[]>("Latch_keeper", new double[] { 0.34, 0.34, 0.34 }),
            new KeyValuePair<string, double[]>("Motor_", new double[] { 0.36, 0.42, 0.50 }), new KeyValuePair<string, double[]>("Brake_", new double[] { 0.70, 0.70, 0.72 }),
            new KeyValuePair<string, double[]>("Drum_", new double[] { 0.45, 0.45, 0.45 }), new KeyValuePair<string, double[]>("Gearcase_", new double[] { 0.25, 0.25, 0.25 }),
            new KeyValuePair<string, double[]>("Cabinet_", new double[] { 0.82, 0.82, 0.80 }), new KeyValuePair<string, double[]>("Transformer_", new double[] { 0.76, 0.77, 0.74 }),
            new KeyValuePair<string, double[]>("Switchgear", new double[] { 0.80, 0.80, 0.78 }), new KeyValuePair<string, double[]>("Collector_ring", new double[] { 0.72, 0.45, 0.20 }),
            new KeyValuePair<string, double[]>("Collector_", new double[] { 0.55, 0.55, 0.55 }), new KeyValuePair<string, double[]>("Plinth_", new double[] { 0.30, 0.30, 0.30 }),
            new KeyValuePair<string, double[]>("Coupling_", new double[] { 0.30, 0.30, 0.30 }),
            new KeyValuePair<string, double[]>("Bolt_", new double[] { 0.28, 0.28, 0.28 }), new KeyValuePair<string, double[]>("Keeper_", new double[] { 0.45, 0.45, 0.45 }),
            new KeyValuePair<string, double[]>("Sheave_shaft", new double[] { 0.50, 0.50, 0.50 }), new KeyValuePair<string, double[]>("Wheel_axle", new double[] { 0.50, 0.50, 0.50 }),
            new KeyValuePair<string, double[]>("Gantry_apex_box", new double[] { 0.10, 0.35, 0.75 }),   // blue box in photo 1
            new KeyValuePair<string, double[]>("Brand_text", new double[] { 0.97, 0.97, 0.97 }), new KeyValuePair<string, double[]>("Brand_plate", new double[] { 0.08, 0.20, 0.50 }),
            new KeyValuePair<string, double[]>("Ground_dark", new double[] { 0.55, 0.50, 0.42 }), new KeyValuePair<string, double[]>("Ground_light", new double[] { 0.80, 0.74, 0.62 }),
            new KeyValuePair<string, double[]>("Trailing_cable", new double[] { 0.08, 0.08, 0.08 }), new KeyValuePair<string, double[]>("Trip_rope", new double[] { 0.30, 0.30, 0.30 }),
            new KeyValuePair<string, double[]>("_pin", new double[] { 0.50, 0.50, 0.50 }),
            new KeyValuePair<string, double[]>("Shoe_", new double[] { 0.20, 0.19, 0.18 }),
            new KeyValuePair<string, double[]>("Adapter", new double[] { 0.45, 0.45, 0.44 }), new KeyValuePair<string, double[]>("Lip_shroud", new double[] { 0.62, 0.62, 0.60 }) });
        foreach (var o in (object[])part.GetBodies2((int)swBodyType_e.swSolidBody, false))
        {
            var b = (Body2)o; string n = b.Name;
            foreach (var kv in map) if (n.StartsWith(kv.Key) || (kv.Key != "" && n.Contains(kv.Key)))
                {
                    var c = kv.Value; var mpv = new double[] { c[0], c[1], c[2], 1, 1, 0.3, 0.3, 0, 0 };
                    try { b.MaterialPropertyValues2 = mpv; } catch { }
                    // v04: bodies whose material has a textured appearance (Cast Carbon Steel, Gray Cast Iron) lost the body colour on
                    // saving (red sheaves and the yellow counterweight showed grey since v03), so the colour is also set on every face
                    if (DETAIL >= 3) foreach (var fo in (object[])b.GetFaces()) { try { ((Face2)fo).MaterialPropertyValues = mpv; } catch { } }
                    break;
                }
        }
        doc.GraphicsRedraw2();
    }

    // v03: a material for every body. SolidWorks library names are stand-ins for the real material classes (general engineering
    // practice for rope-shovel parts, not WK-20 OEM data). Per-body materials only stick once the part has been saved to disk.
    static readonly string[,] MATS = {
        { "Shipper_pinion", "AISI 4340 Steel, normalized", "forged alloy-steel crowd pinion" }, { "Crawler_roller_shaft", "AISI 4340 Steel, normalized", "alloy-steel roller shaft" },
        { "Door_latch_bar", "AISI 4340 Steel, normalized", "alloy-steel latch bar" }, { "Latch_keeper", "Cast Alloy Steel", "cast steel latch catch" },
        { "Flange_", "Plain Carbon Steel", "bolted base flange (steel plate)" }, { "Base_motor", "Plain Carbon Steel", "fabricated motor cradle" },
        { "Motor_", "Gray Cast Iron", "induction motor frame (cast iron or fabricated steel); stator, rotor and windings not modelled" },
        { "Brake_", "Alloy Steel", "brake disc, shaft and caliper (steel)" }, { "Drum_", "Cast Carbon Steel", "rope drum, flanges, shafts and pedestal (cast or fabricated steel)" },
        { "Gearcase_", "Cast Carbon Steel", "cast steel gearcase; gears not modelled" }, { "Swing_pinion", "AISI 4340 Steel, normalized", "forged alloy-steel pinion and shaft" },
        { "Collector_ring", "Copper", "copper slip ring" }, { "Collector_", "Plain Carbon Steel", "collector core and brush housing (steel)" },
        { "Cabinet_", "Plain Carbon Steel", "sheet-steel drive cabinet; power electronics not modelled" },
        { "Transformer_", "Plain Carbon Steel", "sheet-steel enclosure; cast-resin coils and core not modelled" }, { "Switchgear", "Plain Carbon Steel", "sheet-steel switchgear cabinet" },
        { "Plinth_", "Plain Carbon Steel", "fabricated steel machinery base" }, { "Coupling_", "Cast Carbon Steel", "motor-to-gearcase adapter" },
        { "Bolt_", "Alloy Steel", "high-strength bolt, property class 10.9 (quenched and tempered alloy steel); head only" },
        { "Keeper_", "Plain Carbon Steel", "pin keeper plate (mild steel)" }, { "Sheave_shaft", "AISI 4340 Steel, normalized", "forged alloy-steel shaft" },
        { "Gantry_foot_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Susp_pin", "AISI 4340 Steel, normalized", "alloy-steel pin (rope sockets)" },
        { "Wheel_axle", "AISI 4340 Steel, normalized", "alloy-steel axle" },
        { "Shoe_", "Cast Alloy Steel", "cast manganese or low-alloy steel track shoe" },
        { "Track_pin", "AISI 4340 Steel, normalized", "hardened alloy-steel pin" },
        { "Tooth_pin", "AISI 4340 Steel, normalized", "alloy-steel retaining pin" },
        { "Bail_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Equalizer_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" },
        { "Handle_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Brace_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" },
        { "Door_hinge_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Boom_foot_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" },
        { "Pintle", "AISI 4340 Steel, normalized", "forged alloy-steel centre pin" }, { "Shipper_shaft", "AISI 4340 Steel, normalized", "forged alloy-steel shaft" },
        { "Tooth_", "Cast Alloy Steel", "cast alloy wear steel (tooth point)" }, { "Adapter", "Cast Alloy Steel", "cast alloy steel" },
        { "Lip_shroud", "Cast Alloy Steel", "cast alloy wear steel" }, { "Shroud", "Cast Alloy Steel", "cast alloy wear steel" },
        { "Dipper_lip", "Cast Alloy Steel", "cast alloy steel lip" }, { "Bail", "Cast Alloy Steel", "cast steel" }, { "Equalizer", "Cast Alloy Steel", "cast steel" },
        { "Door_latch", "Cast Alloy Steel", "cast steel latch" }, { "Door_snubber", "Alloy Steel", "friction snubber (steel housing)" },
        { "Tumbler", "Cast Alloy Steel", "cast alloy steel, hardened lugs" }, { "Idler", "Cast Alloy Steel", "cast alloy steel" },
        { "Roller_circle", "Alloy Steel", "alloy-steel rail and rollers" }, { "Roller_", "Cast Alloy Steel", "forged/cast alloy-steel roller" },
        { "Swing_rack", "Alloy Steel", "forged alloy-steel ring gear" }, { "Sheave", "Cast Carbon Steel", "cast steel, hardened groove" },
        { "Hoist_", "Alloy Steel", "steel wire rope (no wire-rope material in the library)" }, { "Suspension_", "Alloy Steel", "steel wire rope (bridge strand)" },
        { "Trip_rope", "Alloy Steel", "steel wire rope" },
        { "Propel_gearcase", "Cast Carbon Steel", "cast steel housing" }, { "Crowd_gearcase", "Cast Carbon Steel", "cast steel housing" },
        { "Counterweight", "Gray Cast Iron", "ballast (cast iron / steel punchings in a steel box)" }, { "Cab_window", "Glass", "laminated safety glass" },
        { "Trailing_cable", "Rubber", "rubber sheath; copper conductors not modelled" },
        { "Cab_roof", "Plain Carbon Steel", "sheet steel" }, { "House_filter", "Plain Carbon Steel", "sheet steel" }, { "Gantry_apex_box", "Plain Carbon Steel", "sheet steel" },
        { "Brand_", "Plain Carbon Steel", "painted sheet-steel name plate" },
        { "Walkway", "Galvanized Steel", "galvanised grating" }, { "Boom_walkway", "Galvanized Steel", "galvanised grating" }, { "Stairs", "Galvanized Steel", "galvanised steel" },
        { "Railing", "Galvanized Steel", "galvanised tube" }, { "Boarding_ladder", "Galvanized Steel", "galvanised steel" },
        { "Ground", "", "" },
        { "", "ASTM A36 Steel", "welded structural steel plate (high-strength low-alloy grade in practice)" } };
    static int MatRow(string body) { for (int i = 0; i < MATS.GetLength(0); i++) if (body.StartsWith(MATS[i, 0])) return i; return MATS.GetLength(0) - 1; }
    static int matSet = 0, matFail = 0;
    // static build: the part is saved right after it is created, so each body gets its material the moment it is named (fast)
    // Found by probing SolidWorks 2026: a body material is stored only if (1) the part is saved, (2) the database is given by its
    // registered full path, and (3) the body is selected when SetMaterialProperty is called; otherwise the call returns "no error"
    // and nothing is stored. Graphics and feature-tree updates are switched off meanwhile (about 0.5 s per body instead of 2-3 s).
    static void AssignMaterials()
    {
        if (DETAIL < 3) return;
        string cfg = ((Configuration)doc.GetActiveConfiguration()).Name, db = "solidworks materials.sldmat";
        foreach (var d0 in (object[])sw.GetMaterialDatabases()) if (((string)d0).ToLowerInvariant().EndsWith("\\solidworks materials.sldmat")) db = (string)d0;
        part.SetMaterialPropertyName2(cfg, db, "ASTM A36 Steel");   // part default; every body is then set explicitly
        matSet = 0; matFail = 0;
        var mv = (ModelView)doc.ActiveView; if (mv != null) mv.EnableGraphicsUpdate = false;
        doc.FeatureManager.EnableFeatureTree = false;
        var watch = System.Diagnostics.Stopwatch.StartNew();
        try
        {
            var all = (object[])part.GetBodies2((int)swBodyType_e.swSolidBody, false); int k = 0;
            Log(string.Format("Assigning materials to {0} bodies (SolidWorks looks busy meanwhile; progress every 20 bodies) ...", all.Length));
            foreach (var o in all)
            {
                var b = (Body2)o; int row = MatRow(b.Name); k++;
                if (MATS[row, 1] != "")
                {
                    doc.ClearSelection2(true); b.Select2(false, null);
                    int e = b.SetMaterialProperty(cfg, db, MATS[row, 1]);
                    if (e == (int)swBodyMaterialApplicationError_e.swBodyMaterialApplicationError_NoError) matSet++; else { matFail++; Log("  material not set on " + b.Name + " (error " + e + ")"); }
                }
                if (k % 20 == 0) Log(string.Format("  materials {0}/{1} ({2:0.0} s per body)", k, all.Length, watch.Elapsed.TotalSeconds / k));
            }
        }
        finally { doc.ClearSelection2(true); doc.FeatureManager.EnableFeatureTree = true; if (mv != null) mv.EnableGraphicsUpdate = true; }
        doc.EditRebuild3();
        Log(string.Format("Materials assigned: {0} bodies ({1} failed) in {2:0} s", matSet, matFail, watch.Elapsed.TotalSeconds));
    }
    static int MaterialsReadBack(out int total)
    {
        string cfg = ((Configuration)doc.GetActiveConfiguration()).Name; int n = 0; total = 0;
        foreach (var o in (object[])part.GetBodies2((int)swBodyType_e.swSolidBody, false)) { var b = (Body2)o; total++; string dbo; if (!string.IsNullOrEmpty(b.GetMaterialPropertyName(cfg, out dbo))) n++; }
        return n;
    }

    // ================= MOTION MODEL: 4 rigid groups + hoist rope, assembly with mates, scripted duty cycle =================
    // Rigid transform p' = R p + t (column vectors, mm). Converted to SolidWorks arrays by ToSw (convention checked at run time).
    public class Xf { public double[,] R; public double[] t; }
    static Xf XI() { return new Xf { R = new double[,] { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }, t = new double[] { 0, 0, 0 } }; }
    static Xf XRotY(double a) { double c = Math.Cos(a), s = Math.Sin(a); return new Xf { R = new double[,] { { c, 0, s }, { 0, 1, 0 }, { -s, 0, c } }, t = new double[] { 0, 0, 0 } }; }
    static Xf XRotZ(double a, double px, double py)
    {
        double c = Math.Cos(a), s = Math.Sin(a);
        return new Xf { R = new double[,] { { c, -s, 0 }, { s, c, 0 }, { 0, 0, 1 } }, t = new double[] { px - (c * px - s * py), py - (s * px + c * py), 0 } };
    }
    static Xf XTrans(double x, double y, double z) { var a = XI(); a.t = new double[] { x, y, z }; return a; }
    static Xf Mul(Xf A, Xf B)   // A after B
    {
        var C = new Xf { R = new double[3, 3], t = new double[3] };
        for (int i = 0; i < 3; i++) { for (int j = 0; j < 3; j++) { double s = 0; for (int k = 0; k < 3; k++) s += A.R[i, k] * B.R[k, j]; C.R[i, j] = s; } C.t[i] = A.t[i] + A.R[i, 0] * B.t[0] + A.R[i, 1] * B.t[1] + A.R[i, 2] * B.t[2]; }
        return C;
    }
    static Xf XInv(Xf A)   // rigid transform inverse: R^T, -R^T t
    {
        var B = new Xf { R = new double[3, 3], t = new double[3] };
        for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) B.R[i, j] = A.R[j, i];
        for (int i = 0; i < 3; i++) B.t[i] = -(B.R[i, 0] * A.t[0] + B.R[i, 1] * A.t[1] + B.R[i, 2] * A.t[2]);
        return B;
    }
    static string XKey(Xf A)   // cache key of a relative pose (rotation to 1e-7, translation to 0.001 mm)
    {
        var sb = new StringBuilder(); var ci = System.Globalization.CultureInfo.InvariantCulture;
        for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) sb.Append((Math.Round(A.R[i, j], 7) + 0.0).ToString("0.0000000", ci)).Append(',');
        for (int i = 0; i < 3; i++) sb.Append((Math.Round(A.t[i], 3) + 0.0).ToString("0.000", ci)).Append(',');
        return sb.ToString();
    }
    static double[] Apply(Xf A, double[] p) { var r = new double[3]; for (int i = 0; i < 3; i++) r[i] = A.R[i, 0] * p[0] + A.R[i, 1] * p[1] + A.R[i, 2] * p[2] + A.t[i]; return r; }
    static bool swTranspose = false;
    static MathTransform ToSw(Xf A)
    {
        var a = new double[16];
        for (int i = 0; i < 3; i++) for (int j = 0; j < 3; j++) a[i * 3 + j] = swTranspose ? A.R[j, i] : A.R[i, j];
        a[9] = A.t[0] * MM; a[10] = A.t[1] * MM; a[11] = A.t[2] * MM; a[12] = 1;
        return (MathTransform)mu.CreateTransform(a);
    }
    static void CheckSwConvention()
    {
        var test = XRotY(Math.PI / 2); var expect = Apply(test, new double[] { 1000, 0, 0 });
        foreach (bool tr in new[] { false, true })
        {
            swTranspose = tr;
            var p = (MathPoint)mu.CreatePoint(new double[] { 1, 0, 0 }); p = (MathPoint)p.MultiplyTransform(ToSw(test)); var g = (double[])p.ArrayData;
            if (Math.Abs(g[0] * 1000 - expect[0]) < 1e-6 && Math.Abs(g[2] * 1000 - expect[2]) < 1e-6) { Log("SolidWorks transform convention: " + (tr ? "transposed" : "row-major")); return; }
        }
        throw new Exception("could not match the SolidWorks transform convention");
    }

    static void Attach(string exePath)
    {
        try { sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); Log("Attached to running SolidWorks."); }
        catch
        {
            Log("Starting SolidWorks (visible) ...");
            System.Diagnostics.Process.Start(exePath);
            for (int i = 0; i < 240 && sw == null; i++) { Thread.Sleep(1000); try { sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); } catch { } }
            if (sw == null) throw new Exception("SolidWorks did not start within 4 minutes");
        }
        sw.Visible = true; sw.UserControl = true; sw.FrameState = (int)swWindowState_e.swWindowMaximized;
        Log("SolidWorks revision " + sw.RevisionNumber());
        sw.SetUserPreferenceToggle((int)swUserPreferenceToggle_e.swInputDimValOnCreate, false);
        mu = (MathUtility)sw.GetMathUtility(); mdl = (Modeler)sw.GetModeler();
    }
    static void NewPart()
    {
        doc = (ModelDoc2)sw.NewDocument(Template(swUserPreferenceStringValue_e.swDefaultTemplatePart, "Part.prtdot"), 0, 0, 0);
        if (doc == null) throw new Exception("could not create a new part");
        part = (PartDoc)doc;
        doc.Extension.SetUserPreferenceInteger((int)swUserPreferenceIntegerValue_e.swUnitSystem, 0, (int)swUnitSystem_e.swUnitSystem_MMGS);
        doc.SketchManager.AddToDB = true; doc.ShowNamedView2("*Isometric", 7);
    }
    static string SavePart(string dir, string name)
    {
        doc.SketchManager.AddToDB = false; doc.ClearSelection2(true); doc.ViewZoomtofit2();
        string p = Path.Combine(dir, name + ".SLDPRT"); int e = doc.SaveAs3(p, 0, 1);
        if (e != 0) throw new Exception("save failed " + p + " error " + e);
        if (DETAIL >= 3) { AssignMaterials(); Colorize(); int s1 = 0, s2 = 0; doc.Save3(1, ref s1, ref s2); }
        Log("saved part " + name + ".SLDPRT"); return p;
    }
    static Feature Feat(string name) { var f = (Feature)part.FeatureByName(name); if (f == null) throw new Exception("feature not found: " + name); return f; }
    static double[] PlaneOrigin(Feature f) { var rp = (RefPlane)f.GetSpecificFeature2(); var a = (double[])((MathTransform)rp.Transform).ArrayData; return new double[] { a[9] / MM, a[10] / MM, a[11] / MM }; }
    // reference plane parallel to a default plane at signed offset dist (mm), checked and flipped if SolidWorks put it on the other side
    static void OffsetPlane(string name, string basePlane, double dist)
    {
        int axis = basePlane == "Right Plane" ? 0 : basePlane == "Top Plane" ? 1 : 2;
        foreach (bool flip in new[] { false, true })
        {
            doc.ClearSelection2(true); Feat(basePlane).Select2(false, 0);
            int con = (int)swRefPlaneReferenceConstraints_e.swRefPlaneReferenceConstraint_Distance;
            if (flip) con |= (int)swRefPlaneReferenceConstraints_e.swRefPlaneReferenceConstraint_OptionFlip;
            var rp = doc.FeatureManager.InsertRefPlane(con, Math.Abs(dist) * MM, 0, 0, 0, 0);
            if (rp == null) throw new Exception("reference plane failed: " + name);
            var f = (Feature)doc.FeatureByPositionReverse(0);
            if (Math.Abs(PlaneOrigin(f)[axis] - dist) < 0.5) { f.Name = name; return; }
            doc.ClearSelection2(true); f.Select2(false, 0); doc.Extension.DeleteSelection2(0);
        }
        throw new Exception("could not place plane " + name + " at " + dist);
    }
    static void AxisFromPlanes(string name, string p1, string p2)
    {
        doc.ClearSelection2(true); Feat(p1).Select2(false, 0); Feat(p2).Select2(true, 0);
        if (!doc.InsertAxis2(true)) throw new Exception("axis failed: " + name);
        ((Feature)doc.FeatureByPositionReverse(0)).Name = name;
    }
    static void PointFromAxisPlane(string name, string axis, string plane)
    {
        doc.ClearSelection2(true); Feat(axis).Select2(false, 0); Feat(plane).Select2(true, 0);
        var r = doc.FeatureManager.InsertReferencePoint((int)swRefPointType_e.swRefPointIntersection, 0, 0, 1);
        if (r == null) throw new Exception("reference point failed: " + name);
        ((Feature)doc.FeatureByPositionReverse(0)).Name = name;
    }
    static Feature CF(Component2 c, string name) { var f = (Feature)c.FeatureByName(name); if (f == null) throw new Exception("feature " + name + " not found in " + c.Name2); return f; }
    static List<string> mateRows = new List<string>();
    static List<Feature> mateFeats = new List<Feature>();
    static void SetMatesSuppressed(bool suppress)
    {
        doc.ClearSelection2(true);
        foreach (var f in mateFeats) f.Select2(true, 0);
        bool ok = suppress ? doc.EditSuppress2() : doc.EditUnsuppress2();
        doc.ClearSelection2(true);
        Log((suppress ? "Mates suspended for the scripted cycle: " : "Mates restored: ") + (ok ? "ok" : "FAILED") + " (" + mateFeats.Count + ")");
    }
    static void AddMate(AssemblyDoc ad, string label, swMateType_e type, Feature a, Feature b, double dist, double lo, double hi)
    {
        doc.ClearSelection2(true);
        bool s1 = a.Select2(false, 1), s2 = b.Select2(true, 1);
        int err = -1; object m = null;
        try { m = ad.AddMate5((int)type, (int)swMateAlign_e.swMateAlignCLOSEST, false, dist * MM, hi * MM, lo * MM, 1, 1, 0, 0, 0, false, false, 0, out err); } catch (Exception ex) { Log("  mate error: " + ex.Message); }
        bool ok = m != null && err == (int)swAddMateError_e.swAddMateError_NoError;
        if (ok)
        {   // name the new mate after its job and keep it, so the duty cycle can suspend and restore it
            Feature last = null, f = (Feature)doc.FirstFeature();
            while (f != null) { if (f.GetTypeName2() == "MateGroup") { var sub = (Feature)f.GetFirstSubFeature(); while (sub != null) { last = sub; sub = (Feature)sub.GetNextSubFeature(); } } f = (Feature)f.GetNextFeature(); }
            if (last != null) { string nm = "Mate_" + (mateFeats.Count + 1) + "_" + System.Text.RegularExpressions.Regex.Replace(label, "[^A-Za-z0-9]+", "_").Trim('_'); try { last.Name = nm; } catch { } mateFeats.Add(last); }
        }
        string range = type == swMateType_e.swMateDISTANCE ? string.Format(" [{0:0}..{1:0} mm]", lo, hi) : "";
        mateRows.Add(string.Format("| {0} | {1}{2} | {3} |", label, type.ToString().Replace("swMate", ""), range, ok ? "ok" : "**failed (error " + err + ", selected " + s1 + "/" + s2 + ")**"));
        Log(string.Format("mate {0,-34} {1}", label, ok ? "ok" : "FAILED error " + err));
    }
    static List<KeyValuePair<string, Body2>> PartBodies(ModelDoc2 pd)
    {
        var L = new List<KeyValuePair<string, Body2>>();
        foreach (var o in (object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false)) { var b = (Body2)o; L.Add(new KeyValuePair<string, Body2>(b.Name, b)); }
        return L;
    }
    static List<KeyValuePair<string, Body2>> Moved(List<KeyValuePair<string, Body2>> src, Xf x)
    {
        var L = new List<KeyValuePair<string, Body2>>(); var mt = ToSw(x);
        foreach (var kv in src) { var c = (Body2)kv.Value.Copy(); c.ApplyTransform(mt); L.Add(new KeyValuePair<string, Body2>(kv.Key, c)); }
        return L;
    }
    // v04 step 3: boxes fetched once per body (one SolidWorks call each) instead of twice per pair; the box test and the
    // intersection are the same as in Overlap
    static List<double[]> Boxes(List<KeyValuePair<string, Body2>> L) { var r = new List<double[]>(); foreach (var kv in L) r.Add((double[])kv.Value.GetBodyBox()); return r; }
    static double OverlapB(Body2 a, double[] x, Body2 b, double[] y)
    {
        double e = 0.001;
        if (x[0] > y[3] + e || y[0] > x[3] + e || x[1] > y[4] + e || y[1] > x[4] + e || x[2] > y[5] + e || y[2] > x[5] + e) return 0;
        try
        {
            var ca = (Body2)a.Copy(); var cb = (Body2)b.Copy(); int err; double v = 0;
            var res = ca.Operations2((int)swBodyOperationType_e.SWBODYINTERSECT, cb, out err);
            if (res != null) foreach (var o in (object[])res) v += ((double[])((Body2)o).GetMassProperties(1.0))[3];
            return v;
        }
        catch { return 0; }
    }
    static double Overlap(Body2 a, Body2 b)
    {
        var x = (double[])a.GetBodyBox(); var y = (double[])b.GetBodyBox(); double e = 0.001;
        if (x[0] > y[3] + e || y[0] > x[3] + e || x[1] > y[4] + e || y[1] > x[4] + e || x[2] > y[5] + e || y[2] > x[5] + e) return 0;
        try
        {
            var ca = (Body2)a.Copy(); var cb = (Body2)b.Copy(); int err; double v = 0;
            var res = ca.Operations2((int)swBodyOperationType_e.SWBODYINTERSECT, cb, out err);
            if (res != null) foreach (var o in (object[])res) v += ((double[])((Body2)o).GetMassProperties(1.0))[3];
            return v;
        }
        catch { return 0; }
    }

    public static int BuildMotion(Dictionary<string, double> prm, string outDir, string ver, int pause, string exePath)
    {
        P = prm; pauseMs = pause;
        Geometry(0);                       // parts are built at the reference pose: swing 0, q3 = 0, d4 = P_d4
        if (DETAIL >= 3) return BuildAssembly3(outDir, ver, exePath, false);
        double dRef = D4;
        string sfx = "_" + ver;   // versioned file names: a later version never changes the parts an earlier assembly uses
        string dir = Path.Combine(outDir, "2_motion_study"); Directory.CreateDirectory(dir);
        string pdir = Path.Combine(outDir, "3_parts"); Directory.CreateDirectory(pdir);
        Log(string.Format("Motion model: reference pose q3 = 0 deg, d4 = {0} mm; output {1}", dRef, dir));
        Attach(exePath);
        string asmName = "WK20_motion_study_" + ver;
        foreach (var n in new[] { asmName + ".SLDASM", "WK20_lower_works" + sfx + ".SLDPRT", "WK20_upper_works_house_boom" + sfx + ".SLDPRT", "WK20_saddle_blocks" + sfx + ".SLDPRT", "WK20_dipper_and_handle" + sfx + ".SLDPRT", "WK20_hoist_ropes_motion" + sfx + ".SLDPRT" }) { try { sw.CloseDoc(n); } catch { } }
        CheckSwConvention();

        // ---------- 1. the rigid groups as separate parts (machine coordinates, reference pose) ----------
        Log("=== Building the 4 moving groups and the rope as separate parts ===");
        NewPart(); var pdLower = doc; StageLower();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        Colorize(); string pLower = SavePart(pdir, "WK20_lower_works" + sfx);

        NewPart(); var pdUpper = doc; StageUpperWorks(); StageBoom(); StageShipperShaft(); StageSuspensionRopes();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
        Colorize(); string pUpper = SavePart(pdir, "WK20_upper_works_house_boom" + sfx);

        NewPart(); var pdSaddle = doc; StageSaddles();
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
        AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Pitch_plane", "Right Plane", O3[0] + 1000); PointFromAxisPlane("Pitch_pt", "Handle_axis", "Pitch_plane");
        Colorize(); string pSaddle = SavePart(pdir, "WK20_saddle_blocks" + sfx);

        NewPart(); var pdFront = doc; StageHandle(); StageDipper();
        OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Crowd_ref", "Right Plane", O3[0] + dRef);
        Colorize(); string pFront = SavePart(pdir, "WK20_dipper_and_handle" + sfx);

        NewPart(); var pdRope = doc;
        doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, V("A_hoist_rope_dia") / 2 * MM);
        var ropeFeat = Extrude(0, 1000, false); Name(ropeFeat, FeatBodies(ropeFeat), DETAIL >= 2 ? "Hoist_rope" : "Rope"); Colorize();
        string pRope = SavePart(dir, "WK20_hoist_ropes_motion" + sfx);
        var ropeDim = (Dimension)ropeFeat.Parameter("D1");
        if (ropeDim == null) throw new Exception("rope length dimension not found");

        // ---------- 2. assembly ----------
        Log("=== Assembly and mates ===");
        var adoc = (ModelDoc2)sw.NewDocument(Template(swUserPreferenceStringValue_e.swDefaultTemplateAssembly, "Assembly.asmdot"), 0, 0, 0);
        if (adoc == null) throw new Exception("could not create the assembly");
        var ad = (AssemblyDoc)adoc; doc = adoc;
        Func<string, Component2> insert = (pth) =>
        {
            var c = (Component2)ad.AddComponent5(pth, (int)swAddComponentConfigOptions_e.swAddComponentConfigOptions_CurrentSelectedConfig, "", false, "", 0, 0, 0);
            if (c == null) throw new Exception("could not insert " + pth);
            c.Transform2 = ToSw(XI()); return c;
        };
        var cLower = insert(pLower); var cUpper = insert(pUpper); var cSaddle = insert(pSaddle); var cFront = insert(pFront);
        var ropeLats = HoistLats(); var cRopes = new List<Component2>(); foreach (var rl0 in ropeLats) cRopes.Add(insert(pRope));
        adoc.ClearSelection2(true); cLower.Select4(false, null, false); ad.FixComponent(); adoc.ClearSelection2(true);
        double O3y = O3[1], qLo = -45, qHi = 25, dLo = 4200, dHi = 8800;
        AddMate(ad, "Swing: vertical axis", swMateType_e.swMateCOINCIDENT, CF(cLower, "Swing_axis"), CF(cUpper, "Swing_axis"), 0, 0, 0);
        AddMate(ad, "Swing: deck on carbody", swMateType_e.swMateCOINCIDENT, CF(cLower, "Top Plane"), CF(cUpper, "Top Plane"), 0, 0, 0);
        AddMate(ad, "Pitch: shipper shaft axis", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Shipper_axis"), CF(cSaddle, "Shipper_axis"), 0, 0, 0);
        AddMate(ad, "Pitch: machine centre plane", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Front Plane"), CF(cSaddle, "Front Plane"), 0, 0, 0);
        AddMate(ad, "Crowd: handle axis", swMateType_e.swMateCOINCIDENT, CF(cSaddle, "Handle_axis"), CF(cFront, "Handle_axis"), 0, 0, 0);
        AddMate(ad, "Crowd: machine centre plane", swMateType_e.swMateCOINCIDENT, CF(cSaddle, "Front Plane"), CF(cFront, "Front Plane"), 0, 0, 0);
        AddMate(ad, "Crowd limit d4", swMateType_e.swMateDISTANCE, CF(cSaddle, "Shipper_x"), CF(cFront, "Crowd_ref"), dRef, dLo, dHi);
        AddMate(ad, "Pitch limit q3 (point 1 m along handle)", swMateType_e.swMateDISTANCE, CF(cSaddle, "Pitch_pt"), CF(cUpper, "Top Plane"), O3y,
            O3y + 1000 * Math.Sin(qLo * Math.PI / 180), O3y + 1000 * Math.Sin(qHi * Math.PI / 180));
        adoc.EditRebuild3();
        string asmPath = Path.Combine(dir, asmName + ".SLDASM");
        int ea = adoc.SaveAs3(asmPath, 0, 1); Log("saved assembly " + asmName + ".SLDASM: " + (ea == 0 ? "ok" : "error " + ea));
        adoc.ShowNamedView2("*Isometric", 7); adoc.ViewZoomtofit2(); adoc.ViewZoomout();

        // ---------- 3. duty cycle: dig, hoist, retract, swing 90 deg, dump, return ----------
        Log("=== Duty cycle (live) ===");
        var lowerB = PartBodies(pdLower); var upperB = PartBodies(pdUpper); var saddleB = PartBodies(pdSaddle); var frontB = PartBodies(pdFront);
        var keys = new List<double[]> {
            new double[] { 0, -45, 7250 }, new double[] { 0, -20, 8800 }, new double[] { 0, 15, 8800 }, new double[] { 0, 15, 7000 },
            new double[] { 90, 15, 7000 }, new double[] { 90, 15, 7000 }, new double[] { 0, -45, 7250 }, new double[] { 0, 0, dRef } };
        var keyNames = new[] { "1 Start: teeth at the floor", "2 Crowd out", "3 Hoisted through the bank", "4 Crowd retracted", "5 Swung 90 deg", "6 Dump", "7 Back at the face", "8 Reference pose" };
        var steps = new[] { 0, 12, 15, 8, 20, 6, 20, 10 };
        double nTipN = V("A_dip_n_bot") + V("A_tooth_ht") / 2, tipS = V("A_dip_len") + V("A_tooth_len");
        double[] bailRef = new double[] { BAIL[0], BAIL[1], 0 }, tipRef = new double[] { O3[0] + dRef + tipS, O3[1] + nTipN, 0 };
        var frameRows = new List<string>(); var clashRows = new List<string>(); var keyImgs = new List<string>();
        int frames = 0, clashFrames = 0; double minTipUp = 1e9, maxTipUp = -1e9, maxReach = 0, minRope = 1e9, maxRope = 0, maxCheckErr = 0, maxShownErr = 0;
        SetMatesSuppressed(true);   // otherwise the mate solver pulls the saddle and handle back on every rebuild
        for (int k = 0; k < keys.Count; k++)
        {
            int n = Math.Max(1, steps[k]);
            for (int st = 1; st <= n; st++)
            {
                double f = (double)st / n; var a0 = k == 0 ? keys[0] : keys[k - 1];
                double psi = a0[0] + (keys[k][0] - a0[0]) * f, q3 = a0[1] + (keys[k][1] - a0[1]) * f, d4 = a0[2] + (keys[k][2] - a0[2]) * f;
                Xf Tsw = XRotY(psi * Math.PI / 180), Tp = XRotZ(q3 * Math.PI / 180, O3[0], O3[1]), Tc = XTrans(d4 - dRef, 0, 0);
                Xf Tup = Tsw, Tsa = Mul(Tsw, Tp), Tfr = Mul(Tsa, Tc), Tloc = Mul(Tp, Tc);
                cUpper.Transform2 = ToSw(Tup); cSaddle.Transform2 = ToSw(Tsa); cFront.Transform2 = ToSw(Tfr);
                // hoist ropes: from the bail pin to the front tangent point of the sheave, length updated every frame
                var Bu = Apply(Tloc, bailRef); var Tg = Tangent(Bu);
                double rl = Math.Sqrt((Tg[0] - Bu[0]) * (Tg[0] - Bu[0]) + (Tg[1] - Bu[1]) * (Tg[1] - Bu[1])), th = Math.Atan2(Tg[1] - Bu[1], Tg[0] - Bu[0]);
                ropeDim.SetSystemValue3(rl * MM, (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null);
                pdRope.EditRebuild3();
                for (int ri = 0; ri < cRopes.Count; ri++) cRopes[ri].Transform2 = ToSw(Mul(Tsw, Mul(XTrans(Bu[0], Bu[1], ropeLats[ri]), XRotZ(th, 0, 0))));
                adoc.EditRebuild3(); adoc.GraphicsRedraw2();
                frames++;
                minRope = Math.Min(minRope, rl); maxRope = Math.Max(maxRope, rl);
                var tip = Apply(Mul(Tsw, Tloc), tipRef);
                minTipUp = Math.Min(minTipUp, tip[1]); maxTipUp = Math.Max(maxTipUp, tip[1]); maxReach = Math.Max(maxReach, Math.Sqrt(tip[0] * tip[0] + tip[2] * tip[2]));
                // collisions of the moving groups with the machine (pins in their bores excluded)
                var up = Moved(upperB, Tup); var sa = Moved(saddleB, Tsa); var fr = Moved(frontB, Tfr);
                var hits = new List<string>();
                foreach (var m in fr) { foreach (var o in up) { double v = Overlap(m.Value, o.Value); if (v > 1e-7) hits.Add(m.Key + "/" + o.Key); } foreach (var o in lowerB) { double v = Overlap(m.Value, o.Value); if (v > 1e-7) hits.Add(m.Key + "/" + o.Key); } }
                foreach (var m in sa) { foreach (var o in up) { if (o.Key == "Shipper_shaft") continue; double v = Overlap(m.Value, o.Value); if (v > 1e-7) hits.Add(m.Key + "/" + o.Key); } }
                if (DETAIL >= 2) foreach (var m in up) foreach (var o in lowerB) { double v = Overlap(m.Value, o.Value); if (v > 1e-7) hits.Add(m.Key + "/" + o.Key); }
                if (hits.Count > 0) { clashFrames++; clashRows.Add(string.Format("| {0} | {1:0.#} | {2:0.#} | {3:0} | {4} |", frames, psi, q3, d4, string.Join(", ", hits.ToArray()))); }
                if (st == n)
                {
                    // check the transforms against the real geometry: furthest tooth point along the handle direction
                    var dirW = Apply(new Xf { R = Mul(Tsw, Tp).R, t = new double[] { 0, 0, 0 } }, new double[] { 1, 0, 0 });
                    double best = double.MinValue; double[] bestP = null;
                    foreach (var m in fr) if (m.Key.StartsWith("Tooth_")) { var e = Ext(m.Value, dirW[0], dirW[1], dirW[2]); double pr = e[0] * dirW[0] + e[1] * dirW[1] + e[2] * dirW[2]; if (pr > best) { best = pr; bestP = e; } }
                    double err = Math.Max(Math.Abs(bestP[1] - tip[1]), Math.Abs(best - (tip[0] * dirW[0] + tip[1] * dirW[1] + tip[2] * dirW[2])));
                    maxCheckErr = Math.Max(maxCheckErr, err);
                    // what SolidWorks actually displays: the handle component's transform applied to the reference tooth tip
                    var shown = (MathPoint)mu.CreatePoint(new double[] { tipRef[0] * MM, tipRef[1] * MM, tipRef[2] * MM });
                    shown = (MathPoint)shown.MultiplyTransform((MathTransform)cFront.Transform2); var sp = (double[])shown.ArrayData;
                    double shownErr = Math.Sqrt(Math.Pow(sp[0] / MM - tip[0], 2) + Math.Pow(sp[1] / MM - tip[1], 2) + Math.Pow(sp[2] / MM - tip[2], 2));
                    maxShownErr = Math.Max(maxShownErr, shownErr);
                    frameRows.Add(string.Format("| {0} | {1:0} | {2:0} | {3:0} | {4:0} / {5:0} / {6:0} | {7:0} | {8:0} | {9} |", keyNames[k], psi, q3, d4, tip[0], tip[1], tip[2],
                        Math.Sqrt(tip[0] * tip[0] + tip[2] * tip[2]), rl, hits.Count == 0 ? "none" : string.Join(", ", hits.ToArray())));
                    Log(string.Format("[key {0}] swing {1,4:0} deg  q3 {2,4:0} deg  d4 {3,5:0} mm  tooth tip fwd/up/lat {4:0}/{5:0}/{6:0}  rope {7:0} mm  clashes {8}", keyNames[k], psi, q3, d4, tip[0], tip[1], tip[2], rl, hits.Count));
                    string img = Path.Combine(dir, string.Format("{0}_key{1}.png", asmName, k + 1));
                    try { adoc.SaveAs3(img, 0, 1); keyImgs.Add(img); } catch { }
                }
                if (pauseMs > 0) Thread.Sleep(pauseMs);
            }
        }
        Check("Transforms match the built geometry (tooth tip, worst key frame)", 0, maxCheckErr, 1.0, "mm");
        Check("Displayed pose matches the commanded pose (tooth tip, worst key frame)", 0, maxShownErr, 1.0, "mm");
        Check("Frames with collisions in the duty cycle", 0, clashFrames, 0, "frames");
        SetMatesSuppressed(false); adoc.EditRebuild3();
        var back = (MathPoint)mu.CreatePoint(new double[] { tipRef[0] * MM, tipRef[1] * MM, tipRef[2] * MM });
        back = (MathPoint)back.MultiplyTransform((MathTransform)cFront.Transform2); var bp = (double[])back.ArrayData;
        Check("Mates restored without moving the parts (tooth tip at reference pose)", 0, Math.Sqrt(Math.Pow(bp[0] / MM - tipRef[0], 2) + Math.Pow(bp[1] / MM - tipRef[1], 2) + Math.Pow(bp[2] / MM - tipRef[2], 2)), 1.0, "mm"); SaveRopeParts(pdRope); int se1 = 0, se2 = 0; bool saved = adoc.Save3(1, ref se1, ref se2);
        Log("assembly saved at the reference pose: " + (saved ? "ok" : "error " + se1));

        // ---------- 4. key-frame contact sheet ----------
        string sheet = Path.Combine(dir, asmName + "_keyframes.png");
        try
        {
            int cw = 640, ch = 400, cols = 4, rows = (keyImgs.Count + cols - 1) / cols;
            using (var bmp = new System.Drawing.Bitmap(cw * cols, ch * rows))
            using (var g = System.Drawing.Graphics.FromImage(bmp))
            using (var font = new System.Drawing.Font("Segoe UI", 16, System.Drawing.FontStyle.Bold))
            {
                g.Clear(System.Drawing.Color.White);
                for (int i = 0; i < keyImgs.Count; i++)
                {
                    using (var im = System.Drawing.Image.FromFile(keyImgs[i]))
                    {
                        double s = Math.Min((double)cw / im.Width, (double)(ch - 30) / im.Height); int w = (int)(im.Width * s), h = (int)(im.Height * s);
                        int x0 = (i % cols) * cw, y0 = (i / cols) * ch;
                        g.DrawImage(im, x0 + (cw - w) / 2, y0 + 30, w, h);
                        g.DrawString(keyNames[i], font, System.Drawing.Brushes.Black, x0 + 8, y0 + 4);
                    }
                }
                bmp.Save(sheet, System.Drawing.Imaging.ImageFormat.Png);
            }
            foreach (var im in keyImgs) try { File.Delete(im); } catch { }
            Log("key-frame sheet: " + Path.GetFileName(sheet));
        }
        catch (Exception ex) { Log("key-frame sheet skipped: " + ex.Message); }

        // ---------- 5. report ----------
        var sb = new StringBuilder();
        sb.AppendLine("# WK-20 motion model - report (" + ver + ")");
        sb.AppendLine();
        sb.AppendLine("Built " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " with SolidWorks " + sw.RevisionNumber() + " by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/" + ParamFile + "`.");
        sb.AppendLine("Same geometry as the static envelope model (LOD 200, **NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move.");
        sb.AppendLine();
        sb.AppendLine("## Moving groups and joints");
        sb.AppendLine();
        sb.AppendLine("| Part | Contents | Moves by |"); sb.AppendLine("|-|-|-|");
        sb.AppendLine("| WK20_lower_works" + sfx + " | crawlers, carbody, swing circle | fixed to ground |");
        sb.AppendLine("| WK20_upper_works_house_boom" + sfx + " | deck, house, counterweight, cab, gantry, boom, sheave, shipper shaft, suspension ropes | swing (revolute, vertical axis, unlimited) |");
        sb.AppendLine("| WK20_saddle_blocks" + sfx + " | saddle blocks | handle pitch q3 (revolute about the shipper shaft, " + qLo + " to +" + qHi + " deg) |");
        sb.AppendLine("| WK20_dipper_and_handle" + sfx + " | handle legs, dipper, teeth, bail | crowd d4 (prismatic through the saddle, " + dLo + " to " + dHi + " mm) |");
        sb.AppendLine("| WK20_hoist_ropes_motion" + sfx + " (x" + ropeLats.Length + ") | hoist rope line | follows bail and sheave in the scripted cycle (length " + string.Format("{0:0}", minRope) + " to " + string.Format("{0:0}", maxRope) + " mm) |");
        sb.AppendLine();
        sb.AppendLine("Not modelled: propel (tracks), dipper door, rope stretch, rack-and-pinion teeth, hoist drum. Masses and forces are not part of this kinematic model.");
        sb.AppendLine();
        sb.AppendLine("## Mates"); sb.AppendLine(); sb.AppendLine("| Mate | Type | Result |"); sb.AppendLine("|-|-|-|"); foreach (var r in mateRows) sb.AppendLine(r);
        sb.AppendLine();
        sb.AppendLine("## Duty cycle (" + frames + " frames)"); sb.AppendLine();
        sb.AppendLine("| Key frame | Swing deg | q3 deg | d4 mm | Tooth tip fwd / up / lat mm | Tip radius mm | Hoist rope mm | Collisions |"); sb.AppendLine("|-|-|-|-|-|-|-|-|");
        foreach (var r in frameRows) sb.AppendLine(r);
        sb.AppendLine();
        sb.AppendLine(string.Format("Tooth tip over the cycle: height {0:0} to {1:0} mm, largest radius from the swing axis {2:0} mm.", minTipUp, maxTipUp, maxReach));
        sb.AppendLine();
        sb.AppendLine("Collisions (moving groups against the machine, pins in bores excluded): " + (clashRows.Count == 0 ? "none in any frame." : clashRows.Count + " frames."));
        if (clashRows.Count > 0) { sb.AppendLine(); sb.AppendLine("| Frame | Swing | q3 | d4 | Bodies |"); sb.AppendLine("|-|-|-|-|-|"); foreach (var r in clashRows) sb.AppendLine(r); }
        sb.AppendLine();
        sb.AppendLine("## Checks"); sb.AppendLine(); sb.AppendLine("| Item | Target | Measured | Tolerance | Result |"); sb.AppendLine("|-|-|-|-|-|");
        foreach (var r in checks) sb.AppendLine(r);
        sb.AppendLine();
        sb.AppendLine("## How to move it yourself"); sb.AppendLine();
        sb.AppendLine("Open `" + asmName + ".SLDASM`. Drag the house to swing; drag the dipper to pitch the handle and to crowd it in and out (the limit mates stop it at the ranges above). The hoist ropes only follow in the scripted cycle: rerun with `-Mode motion`.");
        File.WriteAllText(Path.Combine(dir, asmName + "_checks.md"), sb.ToString());
        Log(string.Format("Motion report written. {0} frames, {1} with collisions, transform check {2:0.00} mm.", frames, clashFrames, maxCheckErr));
        return nFail;
    }


    // ---------- v03 motion part builders (one per part file, so each fingerprint covers exactly the code that makes that part) ----------
    static void LowerPart()
    {
        MOTION = true; double cl = V("D_track_cl_lat"), xr = CXR(), xf = CXF(), r = CR(), rp = CRP();
        StageLower(); LowerPinsBolts(); LowerDrives(); LowerConnections();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        OffsetPlane("Tumbler_x", "Right Plane", xr); OffsetPlane("Idler_x", "Right Plane", xf); OffsetPlane("Wheel_y", "Top Plane", r);
        AxisFromPlanes("Tumbler_axis", "Tumbler_x", "Wheel_y"); AxisFromPlanes("Idler_axis", "Idler_x", "Wheel_y");
        OffsetPlane("Track_plane_right", "Front Plane", cl); OffsetPlane("Track_plane_left", "Front Plane", -cl);
        foreach (var tp in new[] { "Track_plane_right", "Track_plane_left" })
        {   // closed belt pitch path on each crawler: the chain pattern of the saved assembly runs along it (method from the user's tank-track video)
            Draw(tp, new List<List<Seg>> { Stadium(xr, xf, r, rp) }); doc.SketchManager.InsertSketch(true);
            ((Feature)doc.FeatureByPositionReverse(0)).Name = tp == "Track_plane_right" ? "Belt_path_right" : "Belt_path_left";
        }
    }
    static void ShoePart()
    {
        double w = V("V_shoe_wid");
        Side("Shoe_plate", ShoeLoops(new double[] { 0, 0, 0 }), -w / 2, w / 2, false); ShoePin("Track_pin", new double[] { 0, 0, 0 }, -w / 2, w / 2);   // "Shoe_" prefix: shoe colour and cast alloy steel
        AxisFromPlanes("Pitch_axis", "Right Plane", "Top Plane");
        Show("Track shoe with its pin (one part, used " + (2 * (int)V("A_shoe_n")) + " times)");
    }
    static void TumblerPart()
    {
        double w = V("V_shoe_wid"), inset = V("A_cframe_inset");
        Side("Tumbler", TumblerLoops(0, 0, 0), -(w / 2 - inset), w / 2 - inset, false); AxisFromPlanes("Wheel_axis", "Right Plane", "Top Plane"); Show("Drive tumbler");
    }
    static void IdlerPart()
    {
        double w = V("V_shoe_wid"), inset = V("A_cframe_inset");
        Side("Idler", IdlerLoops(0, 0, 0), -(w / 2 - inset), w / 2 - inset, false); AxisFromPlanes("Wheel_axis", "Right Plane", "Top Plane"); Show("Front idler");
    }
    static void UpperPart()
    {
        StageUpperWorks(); StageBoom(); StageShipperShaft(); StageSuspensionRopes(); UpperPinsBolts(); UpperDrives(); UpperConnections();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
    }
    static void SaddlePart()
    {
        StageSaddles();
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
        AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Pitch_plane", "Right Plane", O3[0] + 1000); PointFromAxisPlane("Pitch_pt", "Handle_axis", "Pitch_plane");
    }
    static void FrontPart()
    {
        MOTION = true; var hp = HingePt();
        StageHandle(); StageDipper(); FrontPinsBolts();
        OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Crowd_ref", "Right Plane", O3[0] + D4);
        OffsetPlane("Hinge_x", "Right Plane", hp[0]); OffsetPlane("Hinge_y", "Top Plane", hp[1]); AxisFromPlanes("Hinge_axis", "Hinge_x", "Hinge_y");
    }
    static void DoorPart()
    {
        var hp = HingePt();
        StageDoor(0); Show("Dipper door and latch (moving part)");
        OffsetPlane("Hinge_x", "Right Plane", hp[0]); OffsetPlane("Hinge_y", "Top Plane", hp[1]); AxisFromPlanes("Hinge_axis", "Hinge_x", "Hinge_y");
    }
    static void GroundPart()
    {
        double gx0 = V("A_ground_x0"), gx1 = V("A_ground_x1"), gz = V("A_ground_z"), gt = V("A_ground_tile");
        var dark = new List<List<Seg>>(); var light = new List<List<Seg>>(); int ix = 0;
        for (double x = gx0; x < gx1 - 1; x += gt, ix++) { int iz = 0; for (double z = -gz; z < gz - 1; z += gt, iz++) { var lp = PlanRect(x + 10, Math.Min(x + gt, gx1) - 10, z + 10, Math.Min(z + gt, gz) - 10); if ((ix + iz) % 2 == 0) dark.Add(lp); else light.Add(lp); } }
        Plan("Ground_dark", dark, -100, 0); Plan("Ground_light", light, -100, 0); Show("Ground (checker tiles show the travel)");
    }

    // ================= v03 MOTION: propel (travel + pivot turn), belt shoes circulating, wheels turning, dipper door, trip rope =================
    // v03 machine = component parts (library in 3_parts, each rebuilt only when its fingerprint changes) + assemblies:
    //   ga = true : GA assembly at the design pose (P_q3, P_d4): checks, STEP, drawing and report  -> 1_full_machine/WK20_full_machine_<ver>.*
    //   ga = false: motion assembly with the ground: dig-swing-dump cycle, propel, belts, door      -> 2_motion_study/
    static int BuildAssembly3(string outDir, string ver, string exePath, bool ga)
    {
        MOTION = true;
        double dRef = D4; string sfx = "_" + ver; VERSFX = sfx;
        string pdir = Path.Combine(outDir, "3_parts"); Directory.CreateDirectory(pdir);
        string dir = Path.Combine(outDir, ga ? "1_full_machine" : "2_motion_study"); Directory.CreateDirectory(dir);
        Log(ga ? string.Format("GA assembly {0} from component parts (library {1})", ver, pdir)
               : string.Format("Motion model {0}: reference pose q3 = 0 deg, d4 = {1} mm; output {2}", ver, dRef, dir));
        Attach(exePath);
        CloseBuildDocs();
        string asmName = ga ? "WK20_full_machine_" + ver : "WK20_motion_study_" + ver, ropeSfx = (ga ? "_full_machine" : "_motion") + sfx;
        CheckSwConvention();
        double cl = V("D_track_cl_lat"), xr = CXR(), xf = CXF(), r = CR(), rp = CRP(), pch = ShoePitch(), w = V("V_shoe_wid"), inset = V("A_cframe_inset"), B = 2 * cl;
        int ns = (int)V("A_shoe_n");

        // ---------- 1. parts (machine coordinates, reference pose; shoes and wheels in their own local frames) ----------
        // Each part is reused from disk when its fingerprint (parameters read + building code) is unchanged; see PartOrReuse.
        Log("=== Moving parts (unchanged parts are reused) ===");
        GEOKEYS = new HashSet<string>(); usedKeys = GEOKEYS; Geometry(0); usedKeys = null; D4 = dRef;
        BAIL = Hnd(D4 + V("A_bail_s_off"), V("A_bail_n"));   // also set by StageDipper3 when the front is rebuilt (same formula)
        ModelDoc2 pdLower, pdShoe, pdTum, pdIdl, pdUpper, pdSaddle, pdFront, pdDoor, pdGround = null;
        string pLower = PartOrReuse(pdir, "WK20_lower_works" + sfx, Cat(BELT, "LowerPart", "StageLower", "LowerPinsBolts", "PinsBolts", "Hex", "BoltsPlan", "BoltsSide", "LowerDrives", "Drives", "PlanCircle", "Connections", "LowerConnections"), "", LowerPart, out pdLower);
        string pShoe = PartOrReuse(pdir, "WK20_track_shoe" + sfx, Cat(BELT, "ShoePart"), "", ShoePart, out pdShoe);
        string pTumbler = PartOrReuse(pdir, "WK20_crawler_drive_tumbler" + sfx, Cat(BELT, "TumblerPart"), "", TumblerPart, out pdTum);
        string pIdler = PartOrReuse(pdir, "WK20_crawler_front_idler" + sfx, Cat(BELT, "IdlerPart"), "", IdlerPart, out pdIdl);
        string pUpper = PartOrReuse(pdir, "WK20_upper_works_house_boom" + sfx, new[] { "UpperPart", "StageUpperWorks", "StageBrand", "RailingLoops", "StageBoom", "BoomH", "StageShipperShaft", "StageSuspensionRopes", "UpperPinsBolts", "PinsBolts", "Hex", "BoltsSide", "Keeper", "Corners",
            "UpperDrives", "Drives", "DrumC", "PlanCircle", "UpperTangent", "BackfallLine", "RoofOpening", "SwingUnit", "HouseShell", "Caliper",
            "RopeWrap", "SheavePulley", "HoistLats", "RopeR", "Pinions", "Connections", "UpperConnections", "BaseFlange", "RingFlange", "CaliperFront", "BoltsPlan" },
            "brand=" + Brand, UpperPart, out pdUpper);
        string pSaddle = PartOrReuse(pdir, "WK20_saddle_blocks" + sfx, new[] { "SaddlePart", "StageSaddles", "Pinions" }, "", SaddlePart, out pdSaddle);
        string pFront = PartOrReuse(pdir, "WK20_dipper_and_handle" + sfx, new[] { "FrontPart", "StageHandle", "StageDipper", "StageDipper3", "StageDoor", "StageTripRope", "HingePt", "LatchPt", "TripBoomPt", "BoomH", "FrontPinsBolts", "PinsBolts", "Hex", "BoltsSide", "Keeper", "Corners", "TripMech", "StageLatchKeeper" },
            "", FrontPart, out pdFront);
        string pDoor = PartOrReuse(pdir, "WK20_dipper_door" + sfx, new[] { "DoorPart", "StageDoor", "HingePt", "TripMech" }, "", DoorPart, out pdDoor);
        ModelDoc2 pdLatch = null; string pLatch = TripMech() ? PartOrReuse(pdir, "WK20_dipper_latch_bar" + sfx, new[] { "LatchBarPart", "StageLatchBar", "TripMech" }, "", LatchBarPart, out pdLatch) : null;
        string pGround = ga ? null : PartOrReuse(pdir, "WK20_ground" + sfx, new[] { "GroundPart" }, "", GroundPart, out pdGround);
        Log(string.Format("Parts: {0} reused ({1}), {2} built ({3})", partsReused.Count, string.Join(", ", partsReused.ToArray()), partsBuilt.Count, string.Join(", ", partsBuilt.ToArray())));
        D4 = dRef; MOTION = true;
        var hp = HingePt(); var latchRef = LatchPt(); var tripRef = TripBoomPt();
        Func<string, double, Feature> ropePart = (nm, dia) =>
        {
            NewPart(); doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
            doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, dia / 2 * MM);
            var rf = Extrude(0, 1000, false); Name(rf, FeatBodies(rf), nm); return rf;
        };
        Func<Feature, Dimension> lenDim = (rf) => { var dim = (Dimension)rf.Parameter("D1"); if (dim == null) throw new Exception("rope length dimension not found: " + rf.Name); return dim; };
        // ropes are driven parts (length set by the pose), so each assembly keeps its own pair next to it; they take a second to make
        Feature ropeFeat; Dimension wrapDim = null;
        if (RopeWrap()) ropeFeat = WrapRopePart(out wrapDim); else ropeFeat = ropePart("Hoist_rope", V("A_hoist_rope_dia"));
        var pdRope = doc; string pRope = SavePart(dir, "WK20_hoist_ropes" + ropeSfx); var ropeDim = lenDim(ropeFeat);
        var tripFeat = ropePart("Trip_rope", V("A_trip_dia")); var pdTrip = doc; string pTrip = SavePart(dir, "WK20_trip_rope" + ropeSfx); var tripDim = lenDim(tripFeat);

        // ---------- 2. assembly and mates ----------
        Log("=== Assembly and mates ===");
        var adoc = (ModelDoc2)sw.NewDocument(Template(swUserPreferenceStringValue_e.swDefaultTemplateAssembly, "Assembly.asmdot"), 0, 0, 0);
        if (adoc == null) throw new Exception("could not create the assembly");
        var ad = (AssemblyDoc)adoc; doc = adoc;
        Func<string, Component2> insert = (pth) =>
        {
            var c = (Component2)ad.AddComponent5(pth, (int)swAddComponentConfigOptions_e.swAddComponentConfigOptions_CurrentSelectedConfig, "", false, "", 0, 0, 0);
            if (c == null) throw new Exception("could not insert " + pth);
            c.Transform2 = ToSw(XI()); return c;
        };
        var cGround = ga ? null : insert(pGround); var cLower = insert(pLower); var cUpper = insert(pUpper); var cSaddle = insert(pSaddle); var cFront = insert(pFront); var cDoor = insert(pDoor);
        var cLatch = pLatch == null ? null : insert(pLatch);
        foreach (var skn in new[] { "Belt_path_right", "Belt_path_left" })
        {   // the belt pitch paths are reference sketches for the chain pattern: keep them hidden in the assembly views
            try { adoc.ClearSelection2(true); CF(cLower, skn).Select2(false, 0); adoc.BlankSketch(); } catch (Exception ex) { Log("could not hide " + skn + ": " + ex.Message); }
        }
        adoc.ClearSelection2(true);
        var cWheels = new List<Component2>(); var wheelDefs = new List<double[]>();   // {x centre, side (+1 right = +Z), 0 tumbler / 1 idler}
        foreach (int side in new[] { 1, -1 }) { cWheels.Add(insert(pTumbler)); wheelDefs.Add(new double[] { xr, side, 0 }); }
        foreach (int side in new[] { 1, -1 }) { cWheels.Add(insert(pIdler)); wheelDefs.Add(new double[] { xf, side, 1 }); }
        var cShoes = new List<Component2>(); var shoeDefs = new List<int[]>();
        foreach (int side in new[] { 1, -1 }) for (int i = 0; i < ns; i++) { cShoes.Add(insert(pShoe)); shoeDefs.Add(new[] { side, i }); }
        Log("inserted " + (cShoes.Count) + " track shoes, " + cWheels.Count + " wheels");
        var ropeLats = HoistLats(); var cRopes = new List<Component2>(); foreach (var rl0 in ropeLats) cRopes.Add(insert(pRope));
        var cTrip = insert(pTrip);
        adoc.ClearSelection2(true); (ga ? cLower : cGround).Select4(false, null, false); ad.FixComponent(); adoc.ClearSelection2(true);   // GA: lower works fixed
        double O3y = O3[1], qLo = -45, qHi = 25, dLo = 4200, dHi = 8800;
        if (!ga) AddMate(ad, "Propel: crawlers on the ground (planar)", swMateType_e.swMateCOINCIDENT, CF(cGround, "Top Plane"), CF(cLower, "Top Plane"), 0, 0, 0);
        AddMate(ad, "Swing: vertical axis", swMateType_e.swMateCOINCIDENT, CF(cLower, "Swing_axis"), CF(cUpper, "Swing_axis"), 0, 0, 0);
        AddMate(ad, "Swing: deck on carbody", swMateType_e.swMateCOINCIDENT, CF(cLower, "Top Plane"), CF(cUpper, "Top Plane"), 0, 0, 0);
        AddMate(ad, "Pitch: shipper shaft axis", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Shipper_axis"), CF(cSaddle, "Shipper_axis"), 0, 0, 0);
        AddMate(ad, "Pitch: machine centre plane", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Front Plane"), CF(cSaddle, "Front Plane"), 0, 0, 0);
        AddMate(ad, "Crowd: handle axis", swMateType_e.swMateCOINCIDENT, CF(cSaddle, "Handle_axis"), CF(cFront, "Handle_axis"), 0, 0, 0);
        AddMate(ad, "Crowd: machine centre plane", swMateType_e.swMateCOINCIDENT, CF(cSaddle, "Front Plane"), CF(cFront, "Front Plane"), 0, 0, 0);
        AddMate(ad, "Crowd limit d4", swMateType_e.swMateDISTANCE, CF(cSaddle, "Shipper_x"), CF(cFront, "Crowd_ref"), dRef, dLo, dHi);
        AddMate(ad, "Pitch limit q3 (point 1 m along handle)", swMateType_e.swMateDISTANCE, CF(cSaddle, "Pitch_pt"), CF(cUpper, "Top Plane"), O3y,
            O3y + 1000 * Math.Sin(qLo * Math.PI / 180), O3y + 1000 * Math.Sin(qHi * Math.PI / 180));
        AddMate(ad, "Door: hinge axis", swMateType_e.swMateCOINCIDENT, CF(cFront, "Hinge_axis"), CF(cDoor, "Hinge_axis"), 0, 0, 0);
        AddMate(ad, "Door: centre plane", swMateType_e.swMateCOINCIDENT, CF(cFront, "Front Plane"), CF(cDoor, "Front Plane"), 0, 0, 0);
        for (int k = 0; k < cWheels.Count; k++)
        {
            string wn = (wheelDefs[k][2] == 0 ? "Tumbler" : "Idler") + (wheelDefs[k][1] > 0 ? " right" : " left");
            AddMate(ad, wn + ": axle", swMateType_e.swMateCOINCIDENT, CF(cLower, wheelDefs[k][2] == 0 ? "Tumbler_axis" : "Idler_axis"), CF(cWheels[k], "Wheel_axis"), 0, 0, 0);
            AddMate(ad, wn + ": track plane", swMateType_e.swMateCOINCIDENT, CF(cLower, wheelDefs[k][1] > 0 ? "Track_plane_right" : "Track_plane_left"), CF(cWheels[k], "Front Plane"), 0, 0, 0);
        }

        // ---------- 3. one pose of the whole machine ----------
        double px = 0, pz = 0, yaw = 0, prevL = 0, prevR = 0; double[] lastBelt = null;
        var bailRef = new double[] { BAIL[0], BAIL[1], 0 }; var latch3 = new double[] { latchRef[0], latchRef[1], 0 };
        double nTipN = V("A_dip_n_bot") + V("A_tooth_ht") / 2, tipS = V("A_dip_len") + V("A_tooth_len");
        double[] tipRef = new double[] { O3[0] + dRef + tipS, O3[1] + nTipN + HOFF, 0 };
        Xf Tm = XI(), Tup = XI(), Tsa = XI(), Tfr = XI(), Tdo = XI(), Tloc = XI(), Tdl = XI(), Tla = XI(); double ropeLen = 0, tripLen = 0, latchNow = 0;
        Action<double, double, double, double, double, double, double> pose7 = null;   // swing, q3, d4, door, belts L/R, latch pulled (0..1)
        Action<double, double, double, double, double, double> pose = (psi, q3, d4, door, aL, aR) => pose7(psi, q3, d4, door, aL, aR, latchNow);
        pose7 = (psi, q3, d4, door, aL, aR, latch) =>
        {
            latchNow = latch;
            double dL = aL - prevL, dR = aR - prevR, ds = (dL + dR) / 2, dy = (dR - dL) / B;   // exact for a constant-curvature step
            if (Math.Abs(dy) < 1e-12) { px += ds * Math.Cos(yaw); pz -= ds * Math.Sin(yaw); }
            else { double Rc = ds / dy; px += Rc * (Math.Sin(yaw + dy) - Math.Sin(yaw)); pz += Rc * (Math.Cos(yaw + dy) - Math.Cos(yaw)); yaw += dy; }
            prevL = aL; prevR = aR;
            Tm = Mul(XTrans(px, 0, pz), XRotY(yaw));
            Xf Tsw = XRotY(psi * Math.PI / 180), Tp = XRotZ(q3 * Math.PI / 180, O3[0], O3[1]), Tc = XTrans(d4 - dRef, 0, 0);
            Tup = Mul(Tm, Tsw); Tsa = Mul(Tup, Tp); Tloc = Mul(Tp, Tc); Tfr = Mul(Tup, Tloc);
            Tdl = XRotZ(-door * Math.PI / 180, hp[0], hp[1]); Tdo = Mul(Tfr, Tdl);
            cLower.Transform2 = ToSw(Tm); cUpper.Transform2 = ToSw(Tup); cSaddle.Transform2 = ToSw(Tsa); cFront.Transform2 = ToSw(Tfr); cDoor.Transform2 = ToSw(Tdo);
            if (cLatch != null) { Tla = Mul(Tdo, XTrans(-V("A_latch_travel") * latch, 0, 0)); cLatch.Transform2 = ToSw(Tla); }   // the bar slides back along the door
            for (int k = 0; k < cWheels.Count; k++) { double a = wheelDefs[k][1] > 0 ? aR : aL; cWheels[k].Transform2 = ToSw(Mul(Tm, Mul(XTrans(wheelDefs[k][0], r, wheelDefs[k][1] * cl), XRotZ(-a / rp, 0, 0)))); }
            var belt = new[] { aL, aR, px, pz, yaw };
            bool moved = lastBelt == null; if (!moved) for (int k = 0; k < 5; k++) if (Math.Abs(belt[k] - lastBelt[k]) > 1e-9) moved = true;
            if (moved)
            {
                for (int k = 0; k < cShoes.Count; k++)
                {
                    int side = shoeDefs[k][0]; double a = side > 0 ? aR : aL; var ps = PathPose(BeltU0() + shoeDefs[k][1] * pch - a);
                    cShoes[k].Transform2 = ToSw(Mul(Tm, Mul(XTrans(ps[0], ps[1], side * cl), XRotZ(ps[2], 0, 0))));
                }
                lastBelt = belt;
            }
            // hoist ropes: bail equalizer pin to the front tangent point of the sheave
            var Bu = Apply(Tloc, bailRef); var Tg = Tangent(Bu);
            ropeLen = Math.Sqrt((Tg[0] - Bu[0]) * (Tg[0] - Bu[0]) + (Tg[1] - Bu[1]) * (Tg[1] - Bu[1])); double th = Math.Atan2(Tg[1] - Bu[1], Tg[0] - Bu[0]);
            ropeDim.SetSystemValue3(ropeLen * MM, (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null);
            if (wrapDim != null) wrapDim.SetSystemValue3(WrapAngle(Tg), (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null);
            pdRope.EditRebuild3();
            var Ro = wrapDim != null ? Tg : Bu;   // part origin: the tangent point (rope wrapped over the sheave) or the bail (straight rope)
            for (int ri = 0; ri < cRopes.Count; ri++) cRopes[ri].Transform2 = ToSw(Mul(Tup, Mul(XTrans(Ro[0], Ro[1], ropeLats[ri]), XRotZ(th, 0, 0))));
            // trip rope: door latch (moves with the door) to the boom
            var Lu = Apply(Mul(Tloc, Tdl), latch3);
            tripLen = Math.Sqrt((tripRef[0] - Lu[0]) * (tripRef[0] - Lu[0]) + (tripRef[1] - Lu[1]) * (tripRef[1] - Lu[1])); double th2 = Math.Atan2(tripRef[1] - Lu[1], tripRef[0] - Lu[0]);
            tripDim.SetSystemValue3(tripLen * MM, (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null); pdTrip.EditRebuild3();
            cTrip.Transform2 = ToSw(Mul(Tup, Mul(XTrans(Lu[0], Lu[1], 0), XRotZ(th2, 0, 0))));
            adoc.EditRebuild3(); adoc.GraphicsRedraw2();
        };
        SetMatesSuppressed(true);   // otherwise the mate solver pulls the parts back on every rebuild
        if (ga) pose(0, V("P_q3"), V("P_d4"), 0, 0, 0); else pose(0, 0, dRef, 0, 0, 0);
        SetMatesSuppressed(false); adoc.EditRebuild3();
        SaveRopeParts(pdRope, pdTrip);   // v04 fix: before, the rope files kept their first 1000 mm length on disk
        string asmPath = Path.Combine(dir, asmName + ".SLDASM");
        int ea = adoc.SaveAs3(asmPath, 0, 1); Log("saved assembly " + asmName + ".SLDASM: " + (ea == 0 ? "ok" : "error " + ea));
        adoc.ShowNamedView2("*Isometric", 7); adoc.ViewZoomtofit2();
        var partDocs = new List<ModelDoc2> { pdLower, pdShoe, pdTum, pdIdl, pdUpper, pdSaddle, pdFront, pdDoor, pdRope, pdTrip }; if (pdGround != null) partDocs.Add(pdGround);
        Action closePartWindows = () =>
        {   // the assembly keeps its components loaded; only the separate part windows are closed
            foreach (var pd in partDocs) { try { sw.CloseDoc(pd.GetTitle()); } catch { } }
            int ae = 0; sw.ActivateDoc3(Path.GetFileName(asmPath), false, 0, ref ae);
        };

        if (ga)
        {   // ---------- GA: checks on the assembled machine, exports, drawing, report ----------
            string stem = Path.Combine(dir, asmName);
            var bd = new Dictionary<string, Body2>(); int matTot = 0, matHave = 0;
            Action<ModelDoc2, Component2, Func<string, string>> addBodies = (pd, comp, rename) =>
            {   // copies of the component's bodies placed where the assembly shows them, named as in the v03 single-part model
                string cfg = ((Configuration)pd.GetActiveConfiguration()).Name; var mt = (MathTransform)comp.Transform2;
                foreach (var o in (object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false))
                {
                    var b = (Body2)o; string dbo; matTot++; if (!string.IsNullOrEmpty(b.GetMaterialPropertyName(cfg, out dbo))) matHave++;
                    var c = (Body2)b.Copy(); c.ApplyTransform(mt); bd[rename(b.Name)] = c;
                }
            };
            Func<string, string> same = nm => nm;
            addBodies(pdLower, cLower, same); addBodies(pdUpper, cUpper, same); addBodies(pdSaddle, cSaddle, same); addBodies(pdFront, cFront, same); addBodies(pdDoor, cDoor, same);
            if (cLatch != null) addBodies(pdLatch, cLatch, same);
            for (int k = 0; k < cWheels.Count; k++) { string s2 = wheelDefs[k][1] > 0 ? "_R" : "_L"; addBodies(wheelDefs[k][2] == 0 ? pdTum : pdIdl, cWheels[k], nm => nm + s2); }
            for (int k = 0; k < cShoes.Count; k++) { string s2 = (shoeDefs[k][0] > 0 ? "_R_" : "_L_") + (shoeDefs[k][1] + 1).ToString("00"); addBodies(pdShoe, cShoes[k], nm => (nm == "Shoe_plate" ? "Shoe" : nm) + s2); }
            for (int k = 0; k < cRopes.Count; k++) { string s2 = "_" + (k + 1); addBodies(pdRope, cRopes[k], nm => nm + s2); }
            addBodies(pdTrip, cTrip, same);
            int nComp = 6 + cShoes.Count + cWheels.Count + cRopes.Count + (cLatch != null ? 1 : 0);
            Log(string.Format("Assembled machine: {0} body instances from {1} components", bd.Count, nComp));
            // design pose for the checks (parts are modelled at q3 = 0; the assembly is posed at P_q3, P_d4)
            double qg = V("P_q3") * Math.PI / 180; U = P2(Math.Cos(qg), Math.Sin(qg)); NV = P2(-Math.Sin(qg), Math.Cos(qg));
            var Bw = Apply(Tloc, bailRef); var Bg = P2(Bw[0], Bw[1]); var Tgt = Tangent(Bg);
            double[] eyeG = { V("A_cab_fwd_max") - V("A_eye_back"), V("V_eye_up"), (V("A_cab_lat_min") + V("A_cab_lat_max")) / 2 };
            var res = RunChecks(bd, V("P_d4"), eyeG, Bg, Tgt, (int)V("A_teeth_n"), V("A_dip_wid") / 2, V("A_dip_n_bot"), V("A_dip_n_top"), RS);
            RopeChecks(bd, Apply(Tup, Apply(Mul(Tloc, Tdl), latch3)), Apply(Tup, new[] { tripRef[0], tripRef[1], 0.0 }));
            Check("Saved hoist rope file: length on disk = design-pose length", ropeLen, SavedRopeLength(pRope, wrapDim != null), 1, "mm");
            Check("Saved trip rope file: length on disk = design-pose length", tripLen, SavedRopeLength(pTrip), 1, "mm");
            if (PinsBolts())
            {   // v04: every pin, keeper plate and bolt head the parameters ask for is in the assembled machine
                int nb = 0, nk = 0, np = 0;
                foreach (var k in bd.Keys)
                {
                    if (k.StartsWith("Bolt_") && !k.StartsWith("Bolt_flange_")) nb++; if (k.StartsWith("Keeper_")) nk++;   // flange bolts (v04 connections) counted apart
                    if (k.StartsWith("Sheave_shaft") || k.StartsWith("Gantry_foot_pin") || k.StartsWith("Susp_pin") || k.StartsWith("Wheel_axle")) np++;
                }
                Check("Bolt heads in place (ring gear, roller path, crawler frames, gearcase covers, keepers)", ExpectedBolts(), nb, 0, "bolts");
                Check("Keeper plates on pin ends (sheave shaft, boom foot, equalizer, bail and handle pins)", 10, nk, 0, "plates");
                Check("Pins added in v04 (sheave shaft, 4 gantry feet, 3 suspension, 4 wheel axles)", 12, np, 0, "pins");
            }
            if (Drives()) DriveChecks(bd);   // v04 step 3
            if (Pinions())
            {   // v04 front end: the handle rides on the shipper pinions (rack pitch line on the pinion pitch circle) and under the saddle caps
                int npin = 0; double worstGap = 0; foreach (var k in bd.Keys) if (k.StartsWith("Shipper_pinion_")) npin++;
                foreach (var hn in new[] { "Handle_L", "Handle_R" })
                {   // gap from the pinion root circle to the leg bottom (rack tooth tips), measured along the handle normal at the design pose
                    var leg = bd[hn]; var pn = Centroid(bd[hn == "Handle_L" ? "Shipper_pinion_L" : "Shipper_pinion_R"]);
                    var lb = Ext(leg, -NV[0], -NV[1], 0); double gap = (lb[0] - pn[0]) * NV[0] + (lb[1] - pn[1]) * NV[1] - (V("A_crowd_pinion_pitch_r") - V("A_rack_tooth") / 2 - V("A_pinion_clear"));
                    worstGap = Math.Max(worstGap, Math.Abs(gap - V("A_pinion_clear")));
                }
                Check("Shipper pinions under the handle legs", 2, npin, 0, "pinions");
                Check("Rack teeth clear the pinion root circle by A_pinion_clear (worst error, measured)", 0, worstGap, 0.5, "mm");
                int nf = 0, nfb = 0; foreach (var k in bd.Keys) { if (k.StartsWith("Flange_")) nf++; if (k.StartsWith("Bolt_flange_")) nfb++; }
                if (Connections()) Log(string.Format("bolted base flanges: {0} flange pieces, {1} bolt heads", nf, nfb));
            }
            Check("Bodies with a material assigned (read back, every component instance)", matTot, matHave, 0, "bodies");
            var cpm = adoc.Extension.get_CustomPropertyManager("");
            Action<string, string> prop = (k2, v2) => cpm.Add3(k2, (int)swCustomInfoType_e.swCustomInfoText, v2, (int)swCustomPropertyAddOption_e.swCustomPropertyReplaceValue);
            prop("Title", "TZ WK-20 electric rope shovel - GA assembly from component parts, " + ver);
            prop("Description", "Project MT-189 (CMPDI), IIT Kharagpur. NOT FOR PUBLICATION: contains assumed (A_) dimensions.");
            prop("Source", "structural/machine_b/cad/params/" + ParamFile + " via build_wk20_envelope.ps1; component parts in models/" + Path.GetFileName(outDir.TrimEnd(Path.DirectorySeparatorChar)) + "/3_parts");
            prop("Pose", string.Format("P_q3 = {0} deg, P_d4 = {1} mm", V("P_q3"), V("P_d4")));
            if (!string.IsNullOrEmpty(Brand)) { prop("Author", Brand); prop("Branding", Brand + " (name plate on the right-hand house wall)"); }
            adoc.ShowNamedView2("*Isometric", 7); adoc.ViewZoomtofit2(); adoc.ClearSelection2(true);
            int sv1 = 0, sv2 = 0; adoc.Save3(1, ref sv1, ref sv2);
            int eS = adoc.SaveAs3(stem + ".STEP", 0, 1); Log("exported STEP: " + (eS == 0 ? "ok" : "error " + eS));
            int uniq = 0; foreach (var pd in new[] { pdLower, pdUpper, pdSaddle, pdFront, pdDoor, pdShoe, pdTum, pdIdl, pdRope, pdTrip, pdLatch }) if (pd != null) uniq += ((object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false)).Length;
            try
            {
                string stp = File.ReadAllText(stem + ".STEP"); int nStep = 0, ix2 = 0;
                while ((ix2 = stp.IndexOf("MANIFOLD_SOLID_BREP", ix2, StringComparison.Ordinal)) >= 0) { nStep++; ix2++; }
                Log(string.Format("STEP holds {0} solid bodies ({1} unique component bodies, {2} body instances)", nStep, uniq, bd.Count));
                Check("STEP export holds every component body (unique or per instance)", 1, (nStep == uniq || nStep == bd.Count) ? 1 : 0, 0, "");
            }
            catch (Exception ex) { Log("STEP body count skipped: " + ex.Message); }
            try { int e3 = adoc.SaveAs3(stem + "_picture.png", 0, 1); Log("saved iso image: " + (e3 == 0 ? "ok" : "error " + e3)); } catch (Exception ex) { Log("iso image skipped: " + ex.Message); }
            string drwNote = "";
            try { drwNote = MakeDrawing(stem, asmPath, res.maxF, res.maxU, res.floorR); } catch (Exception ex) { drwNote = "drawing failed: " + ex.Message; Log(drwNote); }
            string head = string.Format("Assembly of {0} components from the part library `models/" + Path.GetFileName(outDir.TrimEnd(Path.DirectorySeparatorChar)) + "/3_parts` (reused unchanged: {2}; built: {3}): lower works, upper works, saddle, front (handle and dipper), door, {4} track shoes, {5} wheels, {6} ropes. Each part is rebuilt only when its own parameters or code change.",
                nComp, sfx, partsReused.Count == 0 ? "none" : string.Join(", ", partsReused.ToArray()), partsBuilt.Count == 0 ? "none" : string.Join(", ", partsBuilt.ToArray()), cShoes.Count, cWheels.Count, cRopes.Count + 1);
            WriteReport(stem + "_checks.md", "# WK-20 GA assembly - build report (" + ver + ")", ver, V("P_d4"), res, bd,
                new[] { asmPath, stem + ".STEP", stem + "_picture.png", stem + "_drawing.SLDDRW", stem + "_drawing.PDF", pdir }, drwNote, head);
            closePartWindows();
            return nFail;
        }

        // ---------- 4. cycle: dig, hoist, retract, swing, dump (door opens), return (door closes), then propel and pivot ----------
        Log("=== Duty cycle and propel (live) ===");
        var lowerB = PartBodies(pdLower); var upperB = PartBodies(pdUpper); var saddleB = PartBodies(pdSaddle); var frontB = PartBodies(pdFront); var doorB = PartBodies(pdDoor);
        var shoeB = PartBodies(pdShoe); var tumB = PartBodies(pdTum); var idlB = PartBodies(pdIdl);
        double dP = V("A_propel_dist"), aPiv = B * V("A_pivot_deg") * Math.PI / 180, dOpen = V("A_door_open");
        // key poses: swing, q3, d4, door, left belt advance, right belt advance, latch pulled (0..1). v04 trip: the rope first pulls the latch
        // bar out of its catch, then the door falls open; it shuts and the bar drops back in on the way back to the face
        bool trip = cLatch != null; var latchB = trip ? PartBodies(pdLatch) : new List<KeyValuePair<string, Body2>>();
        var keys = new List<double[]> { new double[] { 0, -45, 7250, 0, 0, 0, 0 }, new double[] { 0, -20, 8800, 0, 0, 0, 0 }, new double[] { 0, 15, 8800, 0, 0, 0, 0 },
            new double[] { 0, 15, 7000, 0, 0, 0, 0 }, new double[] { 90, 15, 7000, 0, 0, 0, 0 } };
        var keyNames = new List<string> { "1 Start: teeth at the floor", "2 Crowd out", "3 Hoisted through the bank", "4 Crowd retracted", "5 Swung 90 deg" };
        var stepsL = new List<int> { 0, 12, 15, 8, 20 };
        Action<double[], string, int> addKey = (kv, nm, ns2) => { keys.Add(kv); keyNames.Add((keyNames.Count + 1) + " " + nm); stepsL.Add(ns2); };
        if (trip) addKey(new double[] { 90, 15, 7000, 0, 0, 0, 1 }, "Trip: the rope pulls the latch bar out of its catch", 4);
        addKey(new double[] { 90, 15, 7000, dOpen, 0, 0, trip ? 1 : 0 }, trip ? "Dump: the door falls open" : "Dump: door opens", 8);
        addKey(new double[] { 0, -45, 7250, 0, 0, 0, trip ? 1 : 0 }, "Back at the face, door shut", 20);   // the bar stays back until the door is shut
        addKey(new double[] { 0, 0, dRef, 0, 0, 0, 0 }, trip ? "Reference pose, latch bar back in its catch" : "Reference pose", 10);
        int kProp = keys.Count;   // the first propel key
        addKey(new double[] { 0, 0, dRef, 0, dP, dP, 0 }, "Propel forward", 12); addKey(new double[] { 0, 0, dRef, 0, dP, dP + aPiv, 0 }, "Pivot left about the left crawler", 10);
        addKey(new double[] { 0, 0, dRef, 0, dP, dP, 0 }, "Pivot back", 10); addKey(new double[] { 0, 0, dRef, 0, 0, 0, 0 }, "Propel back to the start", 12);
        var steps = stepsL.ToArray();
        var frameRows = new List<string>(); var clashRows = new List<string>(); var keyImgs = new List<string>();
        int frames = 0, clashFrames = 0, shoeChecks = 0; double minTipUp = 1e9, maxTipUp = -1e9, maxReach = 0, minRope = 1e9, maxRope = 0, minTrip = 1e9, maxTrip = 0, maxCheckErr = 0, maxShownErr = 0;
        double[] leftTrackAt9 = null, leftTrackAt10 = null; double[] slipShoe0 = null, slipShoe1 = null; int slipIdx = -1;
        // a right-crawler shoe that stays on the ground run for the whole straight propel: it must not slide
        for (int i = 0; i < ns && slipIdx < 0; i++) { double uu = ((BeltU0() + i * pch) % BeltLen() + BeltLen()) % BeltLen(); if (uu > dP + pch && uu < (xf - xr) - pch) slipIdx = i; }
        Func<int, double[]> shoeWorld = (i) => { var ps = PathPose(BeltU0() + i * pch - prevR); return Apply(Tm, new double[] { ps[0], ps[1] - V("A_belt_t") / 2, cl }); };
        SetMatesSuppressed(true);
        var clashCache = new Dictionary<string, List<string>>(); int cacheHits = 0, cacheMiss = 0, fullMismatch = 0;
        var boxOf = new Dictionary<object, List<double[]>>();   // boxes of the unmoved part bodies (part frames), fetched once
        foreach (var Lst in new[] { lowerB, upperB, saddleB, frontB, doorB, latchB }) boxOf[Lst] = Boxes(Lst);
        Func<List<KeyValuePair<string, Body2>>, List<double[]>> boxesOf = (L) => { List<double[]> b; return boxOf.TryGetValue(L, out b) ? b : Boxes(L); };
        // v04 step 3: the screen is redrawn only at the 12 key frames (their pictures). Every frame used to redraw the whole machine,
        // which became the slowest part of a frame once the house interior and per-face colours were added.
        var mvw = (ModelView)adoc.ActiveView; var cycleWatch = System.Diagnostics.Stopwatch.StartNew();
        for (int k = 0; k < keys.Count; k++)
        {
            int n = Math.Max(1, steps[k]);
            for (int st = 1; st <= n; st++)
            {
                if (mvw != null) mvw.EnableGraphicsUpdate = st == n;
                double f = (double)st / n; var a0 = k == 0 ? keys[0] : keys[k - 1]; var kk = keys[k]; var c = new double[7];
                for (int j = 0; j < 7; j++) c[j] = a0[j] + (kk[j] - a0[j]) * f;
                if (k == kProp && st == 1 && slipIdx >= 0) slipShoe0 = shoeWorld(slipIdx);
                pose7(c[0], c[1], c[2], c[3], c[4], c[5], c[6]);
                frames++;
                minRope = Math.Min(minRope, ropeLen); maxRope = Math.Max(maxRope, ropeLen); minTrip = Math.Min(minTrip, tripLen); maxTrip = Math.Max(maxTrip, tripLen);
                var tipM = Apply(Mul(XRotY(c[0] * Math.PI / 180), Tloc), tipRef); var tipW = Apply(Tfr, tipRef);
                minTipUp = Math.Min(minTipUp, tipM[1]); maxTipUp = Math.Max(maxTipUp, tipM[1]); maxReach = Math.Max(maxReach, Math.Sqrt(tipM[0] * tipM[0] + tipM[2] * tipM[2]));
                // collisions between the moving groups (pins in their bores excluded; ground excluded).
                // v04 step 3: each pair of groups is checked in the second group's own frame and the result is cached by their relative pose.
                // Upper and lower differ only by the swing, the front only by pitch and crowd, and during propel only the belts move, so most
                // frames repeat an earlier check (one frame had taken 1.5 min). Every key frame still runs the full check in machine
                // coordinates, as before, and must give the same pairs (check "Cached collision check = full check").
                var hits = new List<string>(); bool keyFrame = st == n;
                Func<string, List<KeyValuePair<string, Body2>>, Xf, List<KeyValuePair<string, Body2>>, Xf, string, List<string>> rel = (tag, A0, Ta, B0, Tb, skip) =>
                {
                    var Rab = Mul(XInv(Tb), Ta); string key = tag + "|" + XKey(Rab); List<string> res;
                    if (clashCache.TryGetValue(key, out res)) { cacheHits++; return res; }
                    res = new List<string>(); var Am = Moved(A0, Rab); var xa = Boxes(Am); var xb = boxesOf(B0);
                    for (int i = 0; i < Am.Count; i++) for (int j = 0; j < B0.Count; j++)
                    { var o = B0[j]; if (skip != null && (o.Key.StartsWith(skip) || o.Key.StartsWith("Door_snubber"))) continue; if (OverlapB(Am[i].Value, xa[i], o.Value, xb[j]) > 1e-7) res.Add(Am[i].Key + "/" + o.Key); }
                    clashCache[key] = res; cacheMiss++; return res;
                };
                hits.AddRange(rel("fr-up", frontB, Tfr, upperB, Tup, null)); hits.AddRange(rel("fr-lo", frontB, Tfr, lowerB, Tm, null));
                hits.AddRange(rel("sa-up", saddleB, Tsa, upperB, Tup, "Shipper_shaft")); hits.AddRange(rel("up-lo", upperB, Tup, lowerB, Tm, null));
                hits.AddRange(rel("dr-up", doorB, Tdo, upperB, Tup, null)); hits.AddRange(rel("dr-lo", doorB, Tdo, lowerB, Tm, null)); hits.AddRange(rel("dr-fr", doorB, Tdo, frontB, Tfr, "Door_hinge_pin"));
                // belt shoes and turning wheels, placed by T0 (identity = in the lower works' own frame; Tm = machine coordinates)
                Func<Xf, List<KeyValuePair<string, Body2>>> wheelsIn = (T0) =>
                {
                    var wh = new List<KeyValuePair<string, Body2>>(); for (int q = 0; q < cWheels.Count; q++) { double a = wheelDefs[q][1] > 0 ? c[5] : c[4]; var Tw = Mul(T0, Mul(XTrans(wheelDefs[q][0], r, wheelDefs[q][1] * cl), XRotZ(-a / rp, 0, 0))); foreach (var kv in Moved(wheelDefs[q][2] == 0 ? tumB : idlB, Tw)) wh.Add(new KeyValuePair<string, Body2>(kv.Key + (wheelDefs[q][1] > 0 ? "_R" : "_L"), kv.Value)); }
                    return wh;
                };
                Func<Xf, List<KeyValuePair<string, Body2>>> shoesIn = (T0) =>
                {
                    var shW = new List<KeyValuePair<string, Body2>>();
                    for (int q = 0; q < cShoes.Count; q++) { int side = shoeDefs[q][0]; double a = side > 0 ? c[5] : c[4]; var ps = PathPose(BeltU0() + shoeDefs[q][1] * pch - a); var Ts = Mul(T0, Mul(XTrans(ps[0], ps[1], side * cl), XRotZ(ps[2], 0, 0))); foreach (var kv in Moved(shoeB, Ts)) shW.Add(new KeyValuePair<string, Body2>(kv.Key + (side > 0 ? "_R_" : "_L_") + (shoeDefs[q][1] + 1).ToString("00"), kv.Value)); }
                    return shW;
                };
                Action<List<KeyValuePair<string, Body2>>, List<KeyValuePair<string, Body2>>, List<string>> pairs = (A1, B1, outL) =>
                {
                    var xa = Boxes(A1); var xb = boxesOf(B1);
                    for (int i = 0; i < A1.Count; i++) for (int j = 0; j < B1.Count; j++) if (OverlapB(A1[i].Value, xa[i], B1[j].Value, xb[j]) > 1e-7) outL.Add(A1[i].Key + "/" + B1[j].Key);
                };
                if (trip) hits.AddRange(rel("la-fr", latchB, Tla, frontB, Tfr, null));   // latch bar against the dipper (its catch)
                if (k >= kProp) { var shL = shoesIn(XI()); pairs(shL, lowerB, hits); pairs(shL, wheelsIn(XI()), hits); shoeChecks++; }
                List<KeyValuePair<string, Body2>> fr = null;
                if (keyFrame)
                {   // the full check in machine coordinates (the method before v04 step 3), to prove the cache
                    var lowW = Moved(lowerB, Tm); var up = Moved(upperB, Tup); var sa = Moved(saddleB, Tsa); fr = Moved(frontB, Tfr); var dr = Moved(doorB, Tdo);
                    var full = new List<string>();
                    Action<List<KeyValuePair<string, Body2>>, List<KeyValuePair<string, Body2>>, string> clash = (A1, B1, skip) =>
                    {
                        var xa = Boxes(A1); var xb = Boxes(B1);
                        for (int i = 0; i < A1.Count; i++) for (int j = 0; j < B1.Count; j++)
                        { var o = B1[j]; if (skip != null && (o.Key.StartsWith(skip) || o.Key.StartsWith("Door_snubber"))) continue; if (OverlapB(A1[i].Value, xa[i], o.Value, xb[j]) > 1e-7) full.Add(A1[i].Key + "/" + o.Key); }
                    };
                    clash(fr, up, null); clash(fr, lowW, null); clash(sa, up, "Shipper_shaft"); clash(up, lowW, null);
                    clash(dr, up, null); clash(dr, lowW, null); clash(dr, fr, "Door_hinge_pin");
                    if (trip) clash(Moved(latchB, Tla), fr, null);
                    if (k >= kProp) { var shW = shoesIn(Tm); pairs(shW, lowW, full); pairs(shW, wheelsIn(Tm), full); }
                    var sA = new List<string>(hits); sA.Sort(StringComparer.Ordinal); var sB = new List<string>(full); sB.Sort(StringComparer.Ordinal);
                    if (string.Join(";", sA.ToArray()) != string.Join(";", sB.ToArray()))
                    { fullMismatch++; Log("  collision cache differs at key " + keyNames[k] + ": cached [" + string.Join(", ", sA.ToArray()) + "] full [" + string.Join(", ", sB.ToArray()) + "]"); }
                }
                if (hits.Count > 0) { clashFrames++; clashRows.Add(string.Format("| {0} | {1:0.#} | {2:0.#} | {3:0} | {4} |", frames, c[0], c[1], c[2], string.Join(", ", hits.ToArray()))); }
                if (st == n)
                {
                    if (k == kProp) { leftTrackAt9 = Apply(Tm, new double[] { 0, 0, -cl }); if (slipIdx >= 0) slipShoe1 = shoeWorld(slipIdx); }
                    if (k == kProp + 1) leftTrackAt10 = Apply(Tm, new double[] { 0, 0, -cl });
                    var dirW = Apply(new Xf { R = Mul(Tup, XRotZ(c[1] * Math.PI / 180, 0, 0)).R, t = new double[] { 0, 0, 0 } }, new double[] { 1, 0, 0 });
                    double best = double.MinValue; double[] bestP = null;
                    foreach (var m in fr) if (System.Text.RegularExpressions.Regex.IsMatch(m.Key, "^Tooth_[0-9]+$")) { var e = Ext(m.Value, dirW[0], dirW[1], dirW[2]); double pr = e[0] * dirW[0] + e[1] * dirW[1] + e[2] * dirW[2]; if (pr > best) { best = pr; bestP = e; } }
                    double err = Math.Max(Math.Abs(bestP[1] - tipW[1]), Math.Abs(best - (tipW[0] * dirW[0] + tipW[1] * dirW[1] + tipW[2] * dirW[2])));
                    maxCheckErr = Math.Max(maxCheckErr, err);
                    var shown = (MathPoint)mu.CreatePoint(new double[] { tipRef[0] * MM, tipRef[1] * MM, tipRef[2] * MM });
                    shown = (MathPoint)shown.MultiplyTransform((MathTransform)cFront.Transform2); var sp = (double[])shown.ArrayData;
                    double shownErr = Math.Sqrt(Math.Pow(sp[0] / MM - tipW[0], 2) + Math.Pow(sp[1] / MM - tipW[1], 2) + Math.Pow(sp[2] / MM - tipW[2], 2));
                    maxShownErr = Math.Max(maxShownErr, shownErr);
                    frameRows.Add(string.Format("| {0} | {1:0} | {2:0} | {3:0} | {4:0} | {5:0} / {6:0} / {7:0.0} | {8:0} / {9:0} | {10:0} | {11:0} | {12} |", keyNames[k], c[0], c[1], c[2], c[3], px, pz, yaw * 180 / Math.PI,
                        c[4], c[5], Math.Sqrt(tipM[0] * tipM[0] + tipM[2] * tipM[2]), ropeLen, hits.Count == 0 ? "none" : string.Join(", ", hits.ToArray())));
                    Log(string.Format("[key {0}] swing {1,4:0}  q3 {2,4:0}  d4 {3,5:0}  door {4,3:0} deg  machine x/z/yaw {5:0}/{6:0}/{7:0.0}  belts L/R {8:0}/{9:0}  clashes {10}", keyNames[k], c[0], c[1], c[2], c[3], px, pz, yaw * 180 / Math.PI, c[4], c[5], hits.Count));
                    string img = Path.Combine(dir, string.Format("{0}_key{1}.png", asmName, k + 1));
                    try { adoc.SaveAs3(img, 0, 1); keyImgs.Add(img); } catch { }
                }
                if (pauseMs > 0) Thread.Sleep(pauseMs);
            }
        }
        Check("Transforms match the built geometry (tooth tip, worst key frame)", 0, maxCheckErr, 1.0, "mm");
        Check("Displayed pose matches the commanded pose (tooth tip, worst key frame)", 0, maxShownErr, 1.0, "mm");
        Check("Frames with collisions (cycle and propel)", 0, clashFrames, 0, "frames");
        if (mvw != null) mvw.EnableGraphicsUpdate = true;
        Check("Cached collision check = full check (every key frame)", 0, fullMismatch, 0, "key frames");
        Log(string.Format("collision checks: {0} computed, {1} reused from an identical relative pose; cycle took {2:0} s for {3} frames", cacheMiss, cacheHits, cycleWatch.Elapsed.TotalSeconds, frames));
        Check("Machine back at the start after propel (position)", 0, Math.Sqrt(px * px + pz * pz), 1.0, "mm");
        Check("Machine back at the start after propel (heading)", 0, Math.Abs(yaw * 180 / Math.PI), 0.01, "deg");
        if (leftTrackAt9 != null && leftTrackAt10 != null)
            Check("Pivot turn: left crawler centre stays put", 0, Math.Sqrt(Math.Pow(leftTrackAt10[0] - leftTrackAt9[0], 2) + Math.Pow(leftTrackAt10[2] - leftTrackAt9[2], 2)), 1.0, "mm");
        if (slipShoe0 != null && slipShoe1 != null)
            Check("Straight propel: ground-run shoe does not slide (shoe " + (slipIdx + 1) + " right)", 0, Math.Sqrt(Math.Pow(slipShoe1[0] - slipShoe0[0], 2) + Math.Pow(slipShoe1[2] - slipShoe0[2], 2)), 1.0, "mm");
        SetMatesSuppressed(false); adoc.EditRebuild3();
        var back = (MathPoint)mu.CreatePoint(new double[] { tipRef[0] * MM, tipRef[1] * MM, tipRef[2] * MM });
        back = (MathPoint)back.MultiplyTransform((MathTransform)cFront.Transform2); var bp = (double[])back.ArrayData;
        Check("Mates restored without moving the parts (tooth tip at reference pose)", 0, Math.Sqrt(Math.Pow(bp[0] / MM - tipRef[0], 2) + Math.Pow(bp[1] / MM - tipRef[1], 2) + Math.Pow(bp[2] / MM - tipRef[2], 2)), 1.0, "mm");
        // belts as SolidWorks chain patterns (Distance method, dynamic), so they can be dragged round by hand in the saved assembly
        var chainRows = new List<string>();
        foreach (int side in new[] { 1, -1 })
        {
            string res;
            try { res = MakeChainPattern(ad, cLower, cShoes, shoeDefs, side, ns, pch, cl); }
            catch (Exception ex) { res = "not created (" + ex.Message + "); the " + ns + " scripted shoes stay"; }
            chainRows.Add("| " + (side > 0 ? "Right" : "Left") + " crawler | " + res + " |"); Log("Chain pattern " + (side > 0 ? "right" : "left") + ": " + res);
        }
        adoc.EditRebuild3();
        SaveRopeParts(pdRope, pdTrip);
        Check("Saved hoist rope file: length on disk = reference-pose length", ropeLen, SavedRopeLength(pRope, wrapDim != null), 1, "mm");
        Check("Saved trip rope file: length on disk = reference-pose length", tripLen, SavedRopeLength(pTrip), 1, "mm");
        int se1 = 0, se2 = 0; bool saved = adoc.Save3(1, ref se1, ref se2);
        Log("assembly saved at the reference pose: " + (saved ? "ok" : "error " + se1));

        // ---------- 5. key-frame contact sheet ----------
        string sheet = Path.Combine(dir, asmName + "_keyframes.png");
        try
        {
            int cw = 640, ch = 400, cols = 4, rows = (keyImgs.Count + cols - 1) / cols;
            using (var bmp = new System.Drawing.Bitmap(cw * cols, ch * rows))
            using (var g = System.Drawing.Graphics.FromImage(bmp))
            using (var font = new System.Drawing.Font("Segoe UI", 15, System.Drawing.FontStyle.Bold))
            {
                g.Clear(System.Drawing.Color.White);
                for (int i = 0; i < keyImgs.Count; i++)
                    using (var im = System.Drawing.Image.FromFile(keyImgs[i]))
                    {
                        double s = Math.Min((double)cw / im.Width, (double)(ch - 30) / im.Height); int ww = (int)(im.Width * s), hh = (int)(im.Height * s);
                        int x0 = (i % cols) * cw, y0 = (i / cols) * ch;
                        g.DrawImage(im, x0 + (cw - ww) / 2, y0 + 30, ww, hh); g.DrawString(keyNames[i], font, System.Drawing.Brushes.Black, x0 + 8, y0 + 4);
                    }
                bmp.Save(sheet, System.Drawing.Imaging.ImageFormat.Png);
            }
            foreach (var im in keyImgs) try { File.Delete(im); } catch { }
            Log("key-frame sheet: " + Path.GetFileName(sheet));
        }
        catch (Exception ex) { Log("key-frame sheet skipped: " + ex.Message); }

        // ---------- 6. report ----------
        var sb = new StringBuilder();
        sb.AppendLine("# WK-20 motion model - report (" + ver + ")"); sb.AppendLine();
        sb.AppendLine("Built " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " with SolidWorks " + sw.RevisionNumber() + " by `structural/machine_b/cad/build_wk20_envelope.ps1 -Mode motion` from `params/" + ParamFile + "`.");
        sb.AppendLine("Same geometry as the v03 static model (**NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move. Kinematics only: no masses or forces.");
        if (!string.IsNullOrEmpty(Brand)) sb.AppendLine("Model by: " + Brand + " (name plate on the right-hand house wall).");
        sb.AppendLine(); sb.AppendLine("## Degrees of freedom"); sb.AppendLine();
        sb.AppendLine("| Motion | Real machine | In this model |"); sb.AppendLine("|-|-|-|");
        sb.AppendLine("| Propel | two crawlers, each driven by its own motor through the rear tumbler: travel and steer (non-holonomic: no sideways slide) | lower works on the ground with a planar mate (3 DOF); the script drives the left and right belt advances and moves the machine by exact differential-drive kinematics |");
        sb.AppendLine("| Belts | each belt circulates round tumbler and idler; ground-run shoes stand still on the ground | " + (2 * ns) + " shoe parts (with pins) placed on the belt path every frame; tumblers and idlers turn by belt advance / pitch radius |");
        sb.AppendLine("| Swing | revolute about the vertical centre line, unlimited | revolute mate pair |");
        sb.AppendLine("| Handle pitch q3 | set by the hoist ropes about the shipper shaft | revolute about the shipper shaft, " + qLo + " to +" + qHi + " deg limit |");
        sb.AppendLine("| Crowd d4 | rack and pinion through the saddle blocks | prismatic, " + dLo + " to " + dHi + " mm limit |");
        sb.AppendLine("| Dipper door | hinged at its top; tripped open by the trip rope, closes under gravity when the dipper is lowered | revolute about the hinge axis; opened to " + dOpen + " deg at dump by the script |");
        sb.AppendLine("| Ropes | hoist ropes and trip rope pay out and in | rope parts re-lengthened every frame (hoist " + minRope.ToString("0") + "-" + maxRope.ToString("0") + " mm, trip " + minTrip.ToString("0") + "-" + maxTrip.ToString("0") + " mm) |");
        sb.AppendLine(); sb.AppendLine("Not from evidence: no field video shows propel or the door opening. Propel distance (" + dP + " mm), pivot angle (" + V("A_pivot_deg") + " deg) and door angle are assumptions to show the mechanism.");
        sb.AppendLine(); sb.AppendLine("## Mates"); sb.AppendLine(); sb.AppendLine("| Mate | Type | Result |"); sb.AppendLine("|-|-|-|"); foreach (var rw2 in mateRows) sb.AppendLine(rw2);
        sb.AppendLine(); sb.AppendLine("## Belts as chain patterns (after the scripted cycle)"); sb.AppendLine();
        sb.AppendLine("Method from the tank-track tutorial the user supplied (SolidWorks Chain Component Pattern): a closed path sketch round tumbler and idler on each crawler, one seed shoe, Distance pitch = shoe pitch, dynamic. A pattern is kept only if every instance lands on the scripted belt positions; otherwise the scripted shoes stay.");
        sb.AppendLine(); sb.AppendLine("| Crawler | Result |"); sb.AppendLine("|-|-|"); foreach (var rw2 in chainRows) sb.AppendLine(rw2);
        sb.AppendLine(); sb.AppendLine("## Cycle (" + frames + " frames)"); sb.AppendLine();
        sb.AppendLine("| Key frame | Swing deg | q3 deg | d4 mm | Door deg | Machine x / z mm / heading deg | Belt advance L / R mm | Tip radius mm | Hoist rope mm | Collisions |"); sb.AppendLine("|-|-|-|-|-|-|-|-|-|-|");
        foreach (var rw2 in frameRows) sb.AppendLine(rw2);
        sb.AppendLine(); sb.AppendLine(string.Format("Tooth tip over the cycle (machine frame): height {0:0} to {1:0} mm, largest radius from the swing axis {2:0} mm. Shoe-against-wheel/frame checks ran on {3} propel frames.", minTipUp, maxTipUp, maxReach, shoeChecks));
        sb.AppendLine(); sb.AppendLine("Collisions (moving groups against each other; pins in their bores, door hinge and the ground excluded): " + (clashRows.Count == 0 ? "none in any frame." : clashRows.Count + " frames."));
        if (clashRows.Count > 0) { sb.AppendLine(); sb.AppendLine("| Frame | Swing | q3 | d4 | Bodies |"); sb.AppendLine("|-|-|-|-|-|"); foreach (var rw2 in clashRows) sb.AppendLine(rw2); }
        sb.AppendLine(); sb.AppendLine("## Checks"); sb.AppendLine(); sb.AppendLine("| Item | Target | Measured | Tolerance | Result |"); sb.AppendLine("|-|-|-|-|-|");
        foreach (var rw2 in checks) sb.AppendLine(rw2);
        sb.AppendLine(); sb.AppendLine("## How to move it yourself"); sb.AppendLine();
        sb.AppendLine("Open `" + asmName + ".SLDASM`. Drag the house to swing, the dipper to pitch and crowd, the door to open it about its hinge, the wheels to turn them, and the crawlers to slide the machine over the ground (the planar mate allows any direction; the real machine cannot slide sideways). Belt shoes and ropes only follow in the scripted cycle: rerun with `-Mode motion -ParamFile " + ParamFile + " -Version " + ver + "`.");
        File.WriteAllText(Path.Combine(dir, asmName + "_checks.md"), sb.ToString());
        Log(string.Format("Motion report written. {0} frames, {1} with collisions, transform check {2:0.00} mm.", frames, clashFrames, maxCheckErr));
        closePartWindows();
        return nFail;
    }

    // Chain Component Pattern of one seed shoe along the crawler's belt path sketch. Kept only if every instance matches the scripted
    // belt positions (origin and orientation within 2 mm); then the other scripted shoes of that crawler are deleted.
    static string MakeChainPattern(AssemblyDoc ad, Component2 cLower, List<Component2> cShoes, List<int[]> shoeDefs, int side, int ns, double pch, double cl)
    {
        var adoc = (ModelDoc2)ad; var fm = adoc.FeatureManager;
        int seedIdx = shoeDefs.FindIndex(d => d[0] == side && d[1] == 0); var seed = cShoes[seedIdx];
        var pathFeat = CF(cLower, side > 0 ? "Belt_path_right" : "Belt_path_left");
        var before = new HashSet<string>(); foreach (var o in (object[])ad.GetComponents(true)) before.Add(((Component2)o).Name2);
        var segs = new List<object>();
        foreach (var s in (object[])((Sketch)pathFeat.GetSpecificFeature2()).GetSketchSegments()) { var a = cLower.GetCorresponding(s); segs.Add(a ?? s); }
        Feature pf = null; string how = "";
        foreach (var cand in new object[] { segs.ToArray(), pathFeat })
        {
            var fd = (ChainPatternFeatureData)fm.CreateDefinition((int)swFeatureNameID_e.swFmLocalChainPattern);
            fd.PitchMethod = (int)swChainPatternPitchMethod_e.swChainPatternDistance;
            fd.Path = cand; fd.FillPath = false; fd.InstanceCount = ns; fd.Spacing = pch * MM;
            fd.Group1PatternComponent = seed; fd.Group1PathLink1 = CF(seed, "Pitch_axis"); fd.Group1PathPlane = CF(seed, "Front Plane");
            fd.AlignMethod = (int)swChainPatternAlignment_e.swChainPatternTangentToCurve; fd.Options = (int)swChainPatternOptions_e.swChainPatternDynamic;
            adoc.ClearSelection2(true);
            pf = (Feature)fm.CreateFeature(fd);
            if (pf != null) { how = cand is Feature ? "sketch feature as path" : "sketch segments as path"; break; }
        }
        if (pf == null) return "not created (SolidWorks rejected the definition); the " + ns + " scripted shoes stay";
        pf.Name = side > 0 ? "Belt_chain_right" : "Belt_chain_left";
        adoc.EditRebuild3();
        // the new instances and the scripted shoe positions they must match (any order, either direction round the loop)
        var inst = new List<Component2>(); foreach (var o in (object[])ad.GetComponents(true)) { var c = (Component2)o; if (!before.Contains(c.Name2)) inst.Add(c); }
        var want = new List<double[]>(); for (int i = 0; i < ns; i++) { var ps = PathPose(BeltU0() + i * pch); want.Add(new[] { ps[0], ps[1], side * cl, ps[2] }); }
        double worst = 0;
        Func<Component2, double[], double[]> at = (c, q) => { var mp = (MathPoint)mu.CreatePoint(new double[] { q[0] * MM, q[1] * MM, q[2] * MM }); mp = (MathPoint)mp.MultiplyTransform((MathTransform)c.Transform2); var a = (double[])mp.ArrayData; return new[] { a[0] / MM, a[1] / MM, a[2] / MM }; };
        foreach (var c in inst)
        {
            var o0 = at(c, new double[] { 0, 0, 0 }); var ox = at(c, new double[] { 100, 0, 0 }); var oy = at(c, new double[] { 0, 100, 0 });
            double best = 1e9;
            foreach (var wv in want)
            {
                double cs = Math.Cos(wv[3]), sn = Math.Sin(wv[3]);
                double e = Math.Max(Math.Sqrt(Math.Pow(o0[0] - wv[0], 2) + Math.Pow(o0[1] - wv[1], 2) + Math.Pow(o0[2] - wv[2], 2)),
                    Math.Max(Math.Sqrt(Math.Pow(ox[0] - (wv[0] + 100 * cs), 2) + Math.Pow(ox[1] - (wv[1] + 100 * sn), 2)), Math.Sqrt(Math.Pow(oy[0] - (wv[0] - 100 * sn), 2) + Math.Pow(oy[1] - (wv[1] + 100 * cs), 2))));
                best = Math.Min(best, e);
            }
            worst = Math.Max(worst, best);
        }
        if (inst.Count != ns - 1 || worst > 2.0)
        {
            adoc.ClearSelection2(true); pf.Select2(false, 0); adoc.EditDelete(); adoc.EditRebuild3();
            return string.Format("created ({0}) but rejected: {1} instances, worst position error {2:0.0} mm; removed again, the {3} scripted shoes stay", how, inst.Count, worst, ns);
        }
        adoc.ClearSelection2(true); int nDel = 0;
        for (int k = 0; k < cShoes.Count; k++) if (shoeDefs[k][0] == side && shoeDefs[k][1] != 0) { cShoes[k].Select4(true, null, false); nDel++; }
        adoc.EditDelete(); adoc.ClearSelection2(true);
        return string.Format("chain pattern '{0}' ({1}): seed + {2} instances, all within {3:0.00} mm of the scripted belt positions; {4} scripted shoes replaced. Drag any shoe to run the belt round.", pf.Name, how, inst.Count, worst, nDel);
    }

    public static int Build(Dictionary<string, double> prm, string outDir, string ver, int pause, string exePath)
    {
        P = prm; pauseMs = pause;
        string stem = Path.Combine(outDir, "1_full_machine", "WK20_full_machine_" + ver); Directory.CreateDirectory(Path.GetDirectoryName(stem));

        // ---- derived geometry, asserted against the D values in the parameter file ----
        double ang = V("V_boom_ang") * Math.PI / 180, R = V("V_sheave_dia") / 2;
        UB = P2(Math.Cos(ang), Math.Sin(ang)); NB = P2(-Math.Sin(ang), Math.Cos(ang));
        SHV = P2(V("V_sheave_clear_fwd") - R, V("V_sheave_clear_up") - R);
        FOOT = P2(SHV[0] - V("V_boom_len") * UB[0], SHV[1] - V("V_boom_len") * UB[1]);
        O3 = Boom(V("A_shipper_along"), 0);
        double q = V("P_q3") * Math.PI / 180, d4 = V("P_d4");
        U = P2(Math.Cos(q), Math.Sin(q)); NV = P2(-Math.Sin(q), Math.Cos(q));
        var derived = new Dictionary<string, double> {
            { "D_track_cl_lat", V("V_crawler_wid") / 2 - V("V_shoe_wid") / 2 }, { "D_carbody_wid", V("V_crawler_wid") - 2 * V("V_shoe_wid") },
            { "D_boom_foot_fwd", FOOT[0] }, { "D_boom_foot_up", FOOT[1] }, { "D_sheave_fwd", SHV[0] }, { "D_sheave_up", SHV[1] },
            { "D_shipper_fwd", O3[0] }, { "D_shipper_up", O3[1] } };
        foreach (var kv in derived)
            if (Math.Abs(kv.Value - V(kv.Key)) > 1.0) throw new Exception(string.Format("{0}: computed {1:0.0} but parameter file says {2:0.0}", kv.Key, kv.Value, V(kv.Key)));
        Log("Derived values match the parameter file (8 D values, within 1 mm).");
        Log(string.Format("Pose: P_q3 = {0} deg, P_d4 = {1} mm", V("P_q3"), d4));
        D4 = d4; RS = R; DETAIL = Has("G_detail") ? (int)V("G_detail") : 1;
        Log("Geometry detail level " + DETAIL + (DETAIL >= 3 ? " (v03 parts: shoes, pins, dipper structure, materials)" : DETAIL >= 2 ? " (v02 shape upgrades)" : " (v01 envelope)"));
        // v03: the GA is an assembly of the component parts (built once, reused while unchanged), not one multibody part
        if (DETAIL >= 3) return BuildAssembly3(outDir, ver, exePath, true);

        // ---- SolidWorks: reuse a running session or start one the user can watch ----
        try { sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); Log("Attached to running SolidWorks."); }
        catch
        {
            Log("Starting SolidWorks (visible) ...");
            System.Diagnostics.Process.Start(exePath);
            for (int i = 0; i < 240 && sw == null; i++) { Thread.Sleep(1000); try { sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); } catch { } }
            if (sw == null) throw new Exception("SolidWorks did not start within 4 minutes");
        }
        sw.Visible = true; sw.UserControl = true;
        sw.FrameState = (int)swWindowState_e.swWindowMaximized;
        Log("SolidWorks revision " + sw.RevisionNumber());
        sw.SetUserPreferenceToggle((int)swUserPreferenceToggle_e.swInputDimValOnCreate, false);
        mu = (MathUtility)sw.GetMathUtility(); mdl = (Modeler)sw.GetModeler();
        foreach (var ext in new[] { ".SLDPRT", "_drawing.SLDDRW" }) { var title = Path.GetFileName(stem + ext); try { sw.CloseDoc(title); } catch { } }
        // close unsaved parts left by an earlier, interrupted run of this script (recognised by its Crawler_L feature)
        var open = (object[])sw.GetDocuments();
        if (open != null) foreach (var o in open)
            {
                var od = (ModelDoc2)o;
                if (od.GetType() == (int)swDocumentTypes_e.swDocPART && od.GetPathName() == "" && (((PartDoc)od).FeatureByName("Crawler_L") != null || ((PartDoc)od).FeatureByName("Shoe_L_01") != null))
                { Log("Closing unsaved part from an earlier run: " + od.GetTitle()); sw.CloseDoc(od.GetTitle()); }
            }
        CloseBuildDocs();

        doc = (ModelDoc2)sw.NewDocument(Template(swUserPreferenceStringValue_e.swDefaultTemplatePart, "Part.prtdot"), 0, 0, 0);
        if (doc == null) throw new Exception("could not create a new part (licence or template problem)");
        part = (PartDoc)doc;
        doc.Extension.SetUserPreferenceInteger((int)swUserPreferenceIntegerValue_e.swUnitSystem, 0, (int)swUnitSystem_e.swUnitSystem_MMGS);
        doc.SketchManager.AddToDB = true;
        doc.ShowNamedView2("*Isometric", 7);

        StageLower(); StageUpperWorks(); StageBoom(); StageSaddles(); StageHandle(); StageShipperShaft();
        StageDipper(); StageHoistRopes(); StageSuspensionRopes();
        doc.SketchManager.AddToDB = false;
        double[] eye = EYE, B = BAIL, T = TANG; int nT = NT; double W = WD, nb = NBOT, nt = NTOP;

        // ================= 6. CHECKS (shared with the v03 GA assembly) =================
        var bd = AllBodies();
        var res = RunChecks(bd, d4, eye, B, T, nT, W, nb, nt, R);
        var names = res.names; var expected = res.expected; var clashes = res.clashes;
        double maxF = res.maxF, maxU = res.maxU, atF = res.atF, atU = res.atU, minU = res.minU, floorR = res.floorR;

        // ================= 7. SAVE, EXPORT, DRAWING =================
        Log("--- Stage 7: save, export, drawing");
        Colorize();
        var cpm = doc.Extension.get_CustomPropertyManager("");
        Action<string, string> prop = (k, v2) => cpm.Add3(k, (int)swCustomInfoType_e.swCustomInfoText, v2, (int)swCustomPropertyAddOption_e.swCustomPropertyReplaceValue);
        prop("Title", "TZ WK-20 electric rope shovel - GA envelope model, LOD 200, " + ver);
        prop("Description", "Project MT-189 (CMPDI), IIT Kharagpur. NOT FOR PUBLICATION: contains assumed (A_) dimensions.");
        prop("Source", "structural/machine_b/cad/params/" + ParamFile + " via build_wk20_envelope.ps1");
        prop("Pose", string.Format("P_q3 = {0} deg, P_d4 = {1} mm", V("P_q3"), d4));
        if (DETAIL >= 3 && !string.IsNullOrEmpty(Brand)) { prop("Author", Brand); prop("Branding", Brand + " (name plate on the right-hand house wall)"); }
        doc.ShowNamedView2("*Isometric", 7); doc.ViewZoomtofit2();
        doc.ClearSelection2(true);   // with bodies selected, SolidWorks exports only the selection to STEP
        int e1 = doc.SaveAs3(stem + ".SLDPRT", 0, 1); Log("saved part: " + (e1 == 0 ? "ok" : "error " + e1));
        int matTot = 0, matHave = 0;
        if (DETAIL >= 3)
        {   // per-body materials only stick once the part exists on disk
            AssignMaterials(); Colorize(); matHave = MaterialsReadBack(out matTot);
            Check("Bodies with a material assigned (read back)", matTot, matHave, 0, "bodies");
            int se1 = 0, se2 = 0; doc.Save3(1, ref se1, ref se2);
        }
        doc.ClearSelection2(true);
        int e2 = doc.SaveAs3(stem + ".STEP", 0, 1); Log("exported STEP: " + (e2 == 0 ? "ok" : "error " + e2));
        try
        {
            string stp = File.ReadAllText(stem + ".STEP"); int nStep = 0, ix = 0;
            while ((ix = stp.IndexOf("MANIFOLD_SOLID_BREP", ix, StringComparison.Ordinal)) >= 0) { nStep++; ix++; }
            Check("Solid bodies in STEP export", AllBodies().Count, nStep, 0, "bodies");
        }
        catch (Exception ex) { Log("STEP body count skipped: " + ex.Message); }
        try { int e3 = doc.SaveAs3(stem + "_picture.png", 0, 1); Log("saved iso image: " + (e3 == 0 ? "ok" : "error " + e3)); } catch (Exception ex) { Log("iso image skipped: " + ex.Message); }
        doc.SaveAs3(stem + ".SLDPRT", 0, 1); // keep the open document pointing at the part file
        string drwNote = "";
        try { drwNote = MakeDrawing(stem, maxF, maxU, floorR); } catch (Exception ex) { drwNote = "drawing failed: " + ex.Message; Log(drwNote); }
        int actErr = 0; sw.ActivateDoc3(Path.GetFileName(stem + ".SLDPRT"), false, 0, ref actErr);

        // ================= REPORT (shared with the v03 GA assembly) =================
        WriteReport(stem + "_checks.md", "# WK-20 GA envelope model - build report (" + ver + ")", ver, d4, res, bd,
            new[] { stem + ".SLDPRT", stem + ".STEP", stem + "_picture.png", stem + "_drawing.SLDDRW", stem + "_drawing.PDF" }, drwNote, "");
        return nFail;
    }

    public class GAResult { public List<string> names, expected, clashes; public double maxF, maxU, atF, atU, minU, floorR; }
    // checks measured on the built solids: one multibody part (v01/v02) or the assembled component bodies (v03 GA)
    static GAResult RunChecks(Dictionary<string, Body2> bd, double d4, double[] eye, double[] B, double[] T, int nT, double W, double nb, double nt, double R)
    {
        // ================= 6. CHECKS =================
        Log("--- Stage 6: checks (measured on the built bodies)");
        Func<string, Body2> G = (n) => { Body2 b; if (!bd.TryGetValue(SideName(n), out b)) throw new Exception("body not found: " + SideName(n)); return b; };
        if (DETAIL >= 3)
        {   // crawlers are individual shoes: measure over all shoes
            Func<string, double, double, double, double> ext = (pre, dx, dy, dz) => { double bst = double.MinValue; foreach (var kb in bd) if (kb.Key.StartsWith(pre)) { var ee = Ext(kb.Value, dx, dy, dz); bst = Math.Max(bst, ee[0] * dx + ee[1] * dy + ee[2] * dz); } return bst; };
            Check("Crawler overall length (shoes)", V("V_crawler_len"), ext("Shoe_", 1, 0, 0) + ext("Shoe_", -1, 0, 0), 0.5, "mm");
            Check("Crawler overall width (shoes)", V("V_crawler_wid"), ext("Shoe_", 0, 0, 1) + ext("Shoe_", 0, 0, -1), 0.5, "mm");
            Check("Tracks touch ground (lowest shoe point)", 0, -ext("Shoe_", 0, -1, 0), 0.5, "mm");
            int cSL = 0, cSR = 0, cPL = 0, cPR = 0, cT = 0;
            foreach (var k in bd.Keys) { if (k.StartsWith("Shoe_L_")) cSL++; if (k.StartsWith("Shoe_R_")) cSR++; if (k.StartsWith("Track_pin_L_")) cPL++; if (k.StartsWith("Track_pin_R_")) cPR++; if (System.Text.RegularExpressions.Regex.IsMatch(k, "^Tooth_[0-9]+$")) cT++; }
            Check("Track shoes, left crawler", V("A_shoe_n"), cSL, 0, ""); Check("Track shoes, right crawler", V("A_shoe_n"), cSR, 0, "");
            Check("Track pins, left crawler", V("A_shoe_n"), cPL, 0, ""); Check("Track pins, right crawler", V("A_shoe_n"), cPR, 0, "");
            Check("Teeth on the lip (video frame count)", V("A_teeth_n"), cT, 0, "");
            Check("Cab on the machine's right side (+Z, as in the front video; 1 = yes)", 1, Ext(G("Operator_cab"), 0, 0, -1)[2] > 0 ? 1 : 0, 0, "");
            if (Has("G_access_route") && V("G_access_route") > 0 && bd.ContainsKey("Boarding_ladder"))
            {   // v04 access route: the ladder (behind the swing axis, on the cab side) swings with the house, so it must stay outside the crawler plan at every swing angle
                var lad = bd["Boarding_ladder"];
                double rl = Math.Sqrt(Math.Pow(Ext(lad, 1, 0, 0)[0], 2) + Math.Pow(Ext(lad, 0, 0, -1)[2], 2));
                double rc = Math.Sqrt(Math.Pow(Math.Max(ext("Shoe_", 1, 0, 0), ext("Shoe_", -1, 0, 0)), 2) + Math.Pow(Math.Max(ext("Shoe_", 0, 0, 1), ext("Shoe_", 0, 0, -1)), 2));
                Check(string.Format("Boarding ladder outside the crawler plan at every swing angle (1 = yes; ladder {0:0} mm, crawler corner {1:0} mm from the swing axis)", rl, rc), 1, rl > rc ? 1 : 0, 0, "");
                Check("Boarding ladder top rung level with the walkway (measured)", V("A_deck_top"), Ext(lad, 0, 1, 0)[1], 0.5, "mm");
            }
        }
        else
        {
        Check("Crawler overall length", V("V_crawler_len"), Ext(G("Crawler_L"), 1, 0, 0)[0] - Ext(G("Crawler_L"), -1, 0, 0)[0], 0.5, "mm");
        Check("Crawler overall width", V("V_crawler_wid"), Ext(G("Crawler_L"), 0, 0, 1)[2] - Ext(G("Crawler_R"), 0, 0, -1)[2], 0.5, "mm");
        Check("Tracks touch ground (lowest point)", 0, Ext(G("Crawler_L"), 0, -1, 0)[1], 0.5, "mm");
        }
        Check("Carbody ground clearance", V("V_ground_clear"), Ext(G("Carbody"), 0, -1, 0)[1], 0.5, "mm");
        Check("House width", V("V_house_wid"), Ext(G("House"), 0, 0, 1)[2] - Ext(G("House"), 0, 0, -1)[2], 0.5, "mm");
        Check("House top", V("V_house_top"), Ext(G("House"), 0, 1, 0)[1], 0.5, "mm");
        double rear = 0;
        var upperNames = new List<string> { "Deck", "Counterweight", "House", "Operator_cab", "Gantry" };
        foreach (var k in bd.Keys) if (k.StartsWith("Walkway_") || k.StartsWith("Stairs_") || k.StartsWith("Railing_") || k.StartsWith("House_") || k.StartsWith("Cab_") || k.StartsWith("Boarding_") || k.StartsWith("Gantry_apex")) upperNames.Add(k);
        foreach (var n in upperNames)
            for (double th2 = 90; th2 <= 270; th2 += 0.5)
            {
                double cx = Math.Cos(th2 * Math.PI / 180), cz = Math.Sin(th2 * Math.PI / 180); var e = Ext(bd[n], cx, 0, cz);   // names here are actual body names
                rear = Math.Max(rear, e[0] * cx + e[2] * cz);
            }
        Check("Rear end radius (upper works, plan)", V("V_rear_rad"), rear, 1.0, "mm");
        bool eyeIn = eye[0] >= V("A_cab_fwd_min") && eye[0] <= V("A_cab_fwd_max") && eye[1] >= V("V_house_top") && eye[1] <= V("A_cab_top") && eye[2] >= V("A_cab_lat_min") && eye[2] <= V("A_cab_lat_max");
        Check("Eye point (8450 up) inside operator cab (1 = yes)", 1, eyeIn ? 1 : 0, 0, "");
        string shvN = bd.ContainsKey("Sheave") ? "Sheave" : "Sheave_L";
        Check("Top of sheave", V("V_sheave_clear_up"), Ext(G(shvN), 0, 1, 0)[1], 0.5, "mm");
        Check("Front of sheave from swing axis", V("V_sheave_clear_fwd"), Ext(G(shvN), 1, 0, 0)[0], 0.5, "mm");
        var mpF = (double[])G("Boom_foot_pin").GetMassProperties(1.0); var mpS = (double[])G(shvN).GetMassProperties(1.0);
        double bx = (mpS[0] - mpF[0]) / MM, by = (mpS[1] - mpF[1]) / MM;
        Check("Foot pin to sheave centre", V("V_boom_len"), Math.Sqrt(bx * bx + by * by), 0.5, "mm");
        Check("Boom angle", V("V_boom_ang"), Math.Atan2(by, bx) * 180 / Math.PI, 0.01, "deg");
        double legLen = (Ext(G("Handle_L"), U[0], U[1], 0)[0] - Ext(G("Handle_L"), -U[0], -U[1], 0)[0]) * U[0] + (Ext(G("Handle_L"), U[0], U[1], 0)[1] - Ext(G("Handle_L"), -U[0], -U[1], 0)[1]) * U[1];
        Check("Handle leg length", V("V_handle_len"), legLen, 0.5, "mm");
        // handle angle from the two top corners of the leg (unaffected by the rack teeth cut into its underside)
        var cTop1 = Ext(G("Handle_L"), U[0] + NV[0], U[1] + NV[1], 0); var cTop0 = Ext(G("Handle_L"), -U[0] + NV[0], -U[1] + NV[1], 0);
        Check("Handle angle (top edge of the leg)", V("P_q3"), Math.Atan2(cTop1[1] - cTop0[1], cTop1[0] - cTop0[0]) * 180 / Math.PI, 0.01, "deg");
        Check("Handle leg clearance to boom side", V("A_leg_gap") / 2 - V("A_boom_wid") / 2, Ext(G("Handle_L"), 0, 0, -1)[2] - Ext(G("Boom"), 0, 0, 1)[2], 0.5, "mm");
        double[] tipX = null; double best = double.MinValue;
        for (int i = 1; i <= nT; i++) { var e = Ext(G("Tooth_" + i), U[0], U[1], 0); double pr = e[0] * U[0] + e[1] * U[1]; if (pr > best) { best = pr; tipX = e; } }
        var tipE = Tip(V("P_q3"), d4);
        Check("Tooth tip fwd", tipE[0], tipX[0], 0.5, "mm");
        Check("Tooth tip up", tipE[1], tipX[1], 0.5, "mm");
        var mpB = (double[])G(DETAIL >= 3 ? "Equalizer_pin" : "Bail_pin").GetMassProperties(1.0);
        Check("Bail pin centre fwd", B[0], mpB[0] / MM, 0.5, "mm");
        Check("Bail pin centre up", B[1], mpB[1] / MM, 0.5, "mm");
        double outer = 2 * W * V("A_dip_len") * (nt - nb) * 1e-9, shell = ((double[])G("Dipper").GetMassProperties(1.0))[3];
        Check("Dipper cavity volume (struck)", 20.0, outer - shell, 2.0, "m3");
        double ux = T[0] - B[0], uy = T[1] - B[1], ul = Math.Sqrt(ux * ux + uy * uy);
        // v01/v02 only: this one uses the pose formula, not the built ropes (v03+ assemblies run the measured RopeChecks instead)
        if (DETAIL < 3) Check("Hoist rope tangent to sheave (computed from the pose, not measured)", R, Math.Abs((SHV[0] - B[0]) * uy - (SHV[1] - B[1]) * ux) / ul, 0.5, "mm");

        // interference: every pair whose boxes touch; intended overlaps (pins through holes, ropes seated) listed separately
        Log("Interference check ...");
        var intended = new[] { "Boom_foot_pin|Boom", "Shipper_shaft|Boom", "Shipper_shaft|Saddle_L", "Shipper_shaft|Saddle_R", "Bail_pin|Bail_link_L", "Bail_pin|Bail_link_R",
            "Hoist_rope_L|Bail_pin", "Hoist_rope_R|Bail_pin", "Hoist_rope_L|Sheave", "Hoist_rope_R|Sheave", "Suspension_rope_L|Gantry", "Suspension_rope_R|Gantry",
            "Hoist_rope_*|Bail_pin", "Hoist_rope_*|Equalizer", "Hoist_rope_*|Sheave_*", "Hoist_backfall_*|Sheave_*", "Hoist_backfall_*|House", "Suspension_strand_*|Gantry",
            "Pitch_brace_*|Handle_*", "Pitch_brace_*|Dipper", "Equalizer|Bail_pin",
            // v03: pins in their bores, wear parts on the lip, hinge and snubbers on the door, ropes and cable at their anchors
            "Track_pin_*|Shoe_*", "Tooth_pin_*|Tooth_*", "Adapter_*|Dipper", "Adapter_*|Dipper_lip", "Lip_shroud_*|Dipper", "Lip_shroud_*|Dipper_lip",
            "Door_hinge_pin_*|Dipper", "Door_hinge_pin_*|Dipper_door", "Door_snubber_*|Dipper", "Handle_pin_*|Handle_*", "Handle_pin_*|Dipper_lug_*",
            "Brace_pin_*|Pitch_brace_*", "Brace_pin_*|Handle_*", "Brace_pin_*|Dipper", "Bail_pin_*|Dipper", "Bail_pin_*|Bail", "Equalizer|Bail",
            "Equalizer_pin|Equalizer", "Hoist_rope_*|Equalizer_pin", "Trip_rope|Door_latch", "Trip_rope|Boom", "Trailing_cable_*|Carbody",
            "Trailing_cable_*|Trailing_cable_*", "Suspension_strand_*|Gantry_apex_box", "Gantry_apex_box|Gantry",
            // v04: pins through the parts they join
            "Sheave_shaft|Sheave_*", "Sheave_shaft|Boom", "Boom_foot_pin|Boom_foot_lug_*", "Gantry_foot_pin_*|Gantry", "Gantry_foot_pin_*|Gantry_frame_*",
            "Susp_pin_*|Gantry", "Susp_pin_*|Gantry_apex_box", "Susp_pin_*|Suspension_strand_*", "Susp_pin_*|Boom", "Wheel_axle_*|Tumbler_*", "Wheel_axle_*|Idler_*",
            // v04 front end, connections and trip: pinions on their shaft, the latch bar in its housing, shafts and axles through their brackets,
            // the crowd motor seated in its cradle
            "Shipper_pinion_*|Shipper_shaft", "Door_latch_bar|Door_latch", "Wheel_axle_*|Crawler_frame_end_*", "Crawler_roller_shaft_*|Roller_*",
            "Crawler_roller_shaft_*|Crawler_roller_bracket_*", "Motor_crowd|Base_motor_crowd" };
        Func<string, string, bool> pm = (pat, nm) => pat.EndsWith("*") ? nm.StartsWith(pat.Substring(0, pat.Length - 1)) : nm == pat;
        Func<string, string, bool> isIntended = (x, y) => { foreach (var pat in intended) { var pp = pat.Split('|'); if ((pm(pp[0], x) && pm(pp[1], y)) || (pm(pp[0], y) && pm(pp[1], x))) return true; } return false; };
        var names = new List<string>(bd.Keys); var boxes = new Dictionary<string, double[]>();
        foreach (var n in names) boxes[n] = (double[])bd[n].GetBodyBox();
        var clashes = new List<string>(); var expected = new List<string>();
        for (int i = 0; i < names.Count; i++)
            for (int j = i + 1; j < names.Count; j++)
            {
                var a = boxes[names[i]]; var b = boxes[names[j]]; double eps = 0.001;
                if (a[0] > b[3] + eps || b[0] > a[3] + eps || a[1] > b[4] + eps || b[1] > a[4] + eps || a[2] > b[5] + eps || b[2] > a[5] + eps) continue;
                double v = 0;
                try
                {
                    var ca = (Body2)bd[names[i]].Copy(); var cb = (Body2)bd[names[j]].Copy(); int err;
                    var res = ca.Operations2((int)swBodyOperationType_e.SWBODYINTERSECT, cb, out err);
                    if (res != null) foreach (var o in (object[])res) v += ((double[])((Body2)o).GetMassProperties(1.0))[3];
                }
                catch { }
                if (v < 1e-7) continue;
                string pair = names[i] + "|" + names[j], rev = names[j] + "|" + names[i];
                string row = string.Format("| {0} | {1} | {2:0.0} litre |", names[i], names[j], v * 1000);
                if (isIntended(names[i], names[j])) expected.Add(row); else clashes.Add(row);
            }
        Check("Unintended body overlaps", 0, clashes.Count, 0, "pairs");
        foreach (var cRow in clashes) Log("  CLASH " + cRow);

        // envelope, report only (same formulas as the model; nothing is tuned)
        double maxF = double.MinValue, maxU = double.MinValue, atF = 0, atU = 0, minU = double.MaxValue;
        for (double qq = -45; qq <= 25.0001; qq += 0.5) for (double dd = 4200; dd <= 8800.0001; dd += 50)
            { var e = Tip(qq, dd); if (e[0] > maxF) { maxF = e[0]; atF = qq; } if (e[1] > maxU) { maxU = e[1]; atU = qq; } minU = Math.Min(minU, e[1]); }
        double lo = -89, hi = 0; for (int k = 0; k < 80; k++) { double mid = (lo + hi) / 2; if (Tip(mid, 8800)[1] > 0) hi = mid; else lo = mid; }
        double floorR = Tip(lo, 8800)[0];
        return new GAResult { names = names, expected = expected, clashes = clashes, maxF = maxF, maxU = maxU, atF = atF, atU = atU, minU = minU, floorR = floorR };
    }

    static void WriteReport(string reportPath, string heading, string ver, double d4, GAResult res, Dictionary<string, Body2> bd, string[] files, string drwNote, string extraHead)
    {
        var names = res.names; var expected = res.expected; var clashes = res.clashes;
        double maxF = res.maxF, maxU = res.maxU, atF = res.atF, atU = res.atU, minU = res.minU, floorR = res.floorR;
        var sb = new StringBuilder();
        sb.AppendLine(heading);
        sb.AppendLine();
        sb.AppendLine("Built " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " with SolidWorks " + sw.RevisionNumber() + " by `structural/machine_b/cad/build_wk20_envelope.ps1` from `params/" + ParamFile + "`.");
        sb.AppendLine("Pose: P_q3 = " + V("P_q3") + " deg, P_d4 = " + d4 + " mm. **NOT FOR PUBLICATION**: the model contains assumed (A_) dimensions.");
        if (extraHead != "") { sb.AppendLine(); sb.AppendLine(extraHead); }
        sb.AppendLine();
        sb.AppendLine("## Checks (measured on the built solids)");
        sb.AppendLine(); sb.AppendLine("| Item | Target | Measured | Tolerance | Result |"); sb.AppendLine("|-|-|-|-|-|");
        foreach (var row in checks) sb.AppendLine(row);
        sb.AppendLine(); sb.AppendLine(string.Format("{0} passed, {1} failed.", nPass, nFail));
        sb.AppendLine(); sb.AppendLine("## Overlaps");
        sb.AppendLine(); sb.AppendLine("Intended (pins through their bores, ropes seated in the sheave or anchored); bores are not modelled:");
        sb.AppendLine(); sb.AppendLine("| Body | Body | Overlap |"); sb.AppendLine("|-|-|-|"); foreach (var row in expected) sb.AppendLine(row);
        sb.AppendLine(); sb.AppendLine("Unintended: " + (clashes.Count == 0 ? "none." : ""));
        if (clashes.Count > 0) { sb.AppendLine(); sb.AppendLine("| Body | Body | Overlap |"); sb.AppendLine("|-|-|-|"); foreach (var row in clashes) sb.AppendLine(row); }
        sb.AppendLine(); sb.AppendLine("## Working-range envelope (report only, nothing tuned)");
        sb.AppendLine(); sb.AppendLine("Tooth tip swept over P_q3 -45..+25 deg and P_d4 4200..8800 mm with the current A values.");
        sb.AppendLine(); sb.AppendLine("| Quantity | Model | OEM spec sheet | Difference |"); sb.AppendLine("|-|-|-|-|");
        sb.AppendLine(string.Format("| Maximum reach (fwd) | {0:0} mm at q3 = {1} deg | 21020 mm | {2:+0;-0} mm |", maxF, atF, maxF - 21020));
        sb.AppendLine(string.Format("| Maximum tip height | {0:0} mm at q3 = {1} deg | 13540 mm (max height of cut) | {2:+0;-0} mm |", maxU, atU, maxU - 13540));
        sb.AppendLine(string.Format("| Floor-level radius (d4 = 8800) | {0:0} mm | 13770 mm | {1:+0;-0} mm |", floorR, floorR - 13770));
        if (DETAIL >= 2) sb.AppendLine(string.Format("| Dig depth below floor | {0:0} mm | 1640 mm (TYHI list, secondary source) | {1:+0;-0} mm |", -minU, -minU - 1640));
        sb.AppendLine(); sb.AppendLine("The differences point at the front-end A values (A_shipper_along, crowd stroke, dipper and tooth offsets); they need the OEM GA drawing (B2).");
        if (DETAIL >= 3) ReportV3(sb, names, bd);
        sb.AppendLine(); sb.AppendLine("## Bodies"); sb.AppendLine(); sb.AppendLine("| Body | Volume (m3) |"); sb.AppendLine("|-|-|");
        foreach (var n in names) sb.AppendLine(string.Format("| {0} | {1:0.000} |", n, ((double[])bd[n].GetMassProperties(1.0))[3]));
        sb.AppendLine(); sb.AppendLine("## Files"); sb.AppendLine();
        foreach (var fp in files) sb.AppendLine("- " + Path.GetFileName(fp) + (File.Exists(fp) ? string.Format(" ({0:N0} KB)", new FileInfo(fp).Length / 1024.0) : (Directory.Exists(fp) ? " (folder)" : " (not written)")));
        if (drwNote != "") { sb.AppendLine(); sb.AppendLine("Drawing: " + drwNote); }
        File.WriteAllText(reportPath, sb.ToString());
        Log(string.Format("Report: {0}  ({1} checks passed, {2} failed, {3} unintended overlaps)", reportPath, nPass, nFail, clashes.Count));
        Log(string.Format("Envelope (report only): reach {0:0} vs 21020, tip height {1:0} vs 13540, floor radius {2:0} vs 13770", maxF, maxU, floorR));
    }

    public static string ParamFile = "wk20_envelope_params.json";
    static int CountPre(List<string> names, string pre) { int n = 0; foreach (var k in names) if (k.StartsWith(pre)) n++; return n; }
    static void ReportV3(StringBuilder sb, List<string> names, Dictionary<string, Body2> bd)
    {
        if (!string.IsNullOrEmpty(Brand)) { sb.AppendLine(); sb.AppendLine("Branding: name plate **" + Brand + "** with raised letters on the right-hand house wall; Author property = " + Brand + "."); }
        sb.AppendLine(); sb.AppendLine("## v03: what changed and where it came from"); sb.AppendLine();
        sb.AppendLine("Evidence and scope: `notes/v03_scope_notes.md`. Field video VID20261008125835.mp4 (front view): 7 teeth with 6 lip shrouds between them, U-yoke bail pinned to both side walls, hoist ropes ending in a central equalizer, cab on the machine's right. Site photo IMG20261008125059: 4 hoist rope lines bail-to-sheave, handle running into the dipper's top-back, nothing crossing the dipper top (pitch braces end at the top-back corner). Photo 1 (left side): raised rear house section, blue box at the gantry apex. No video shows propel or the door opening: those motions are kinematic assumptions.");
        sb.AppendLine(); sb.AppendLine("Side names: +Z is the machine's right side (operator facing the dipper). v01/v02 called it `_L`; v03 names follow the machine's own left and right.");
        sb.AppendLine(); sb.AppendLine("## Materials (one per body, read back from SolidWorks)"); sb.AppendLine();
        sb.AppendLine("SolidWorks library names stand in for the real material classes (general engineering practice for rope-shovel parts, not WK-20 OEM data; confirm against the TZ parts book). **Mass is not reported**: house, boom, counterweight and similar parts are solid envelopes, so a SolidWorks mass would be far from the OEM 779/792 t.");
        sb.AppendLine(); sb.AppendLine("| Bodies (name starts with) | Count | SolidWorks material | Real material class |"); sb.AppendLine("|-|-|-|-|");
        var cnt = new int[MATS.GetLength(0)]; foreach (var n in names) cnt[MatRow(n)]++;
        for (int i = 0; i < MATS.GetLength(0); i++) if (cnt[i] > 0 && MATS[i, 1] != "") sb.AppendLine(string.Format("| {0} | {1} | {2} | {3} |", MATS[i, 0] == "" ? "all other (structure)" : "`" + MATS[i, 0] + "`", cnt[i], MATS[i, 1], MATS[i, 2]));
        sb.AppendLine(); sb.AppendLine("## Pins, ropes and cables (counted in the model)"); sb.AppendLine();
        sb.AppendLine("| Item | In model | Diameter (A) | Note |"); sb.AppendLine("|-|-|-|-|");
        Action<string, int, string, string> row = (a, n, d, note) => sb.AppendLine(string.Format("| {0} | {1} | {2} | {3} |", a, n, d, note));
        row("Track pins", CountPre(names, "Track_pin_"), V("A_track_pin_dia") + " mm", V("A_shoe_n") + " per crawler, one per shoe joint");
        row("Track shoes", CountPre(names, "Shoe_"), "-", "pitch " + ShoePitch().ToString("0.0") + " mm on a " + BeltLen().ToString("0") + " mm belt");
        row("Tooth retaining pins", CountPre(names, "Tooth_pin_"), V("A_tooth_pin_dia") + " mm", "one per tooth");
        row("Bail side pins", CountPre(names, "Bail_pin_"), V("A_bailpin_dia") + " mm", "bail U-yoke to dipper side walls");
        row("Equalizer pin", CountPre(names, "Equalizer_pin"), V("A_eqpin_dia") + " mm", "hoist rope anchor");
        row("Handle-to-dipper pins", CountPre(names, "Handle_pin_"), V("A_hpin_dia") + " mm", "through the dipper lugs and handle legs");
        row("Pitch-brace pins", CountPre(names, "Brace_pin_"), V("A_bpin_dia") + " mm", "two per brace");
        row("Door hinge pins", CountPre(names, "Door_hinge_pin_"), V("A_hinge_dia") + " mm", "door hangs from these");
        row("Boom foot pin", CountPre(names, "Boom_foot_pin"), V("A_footpin_dia") + " mm", "modelled as one through pin");
        row("Shipper shaft", CountPre(names, "Shipper_shaft"), V("A_shipper_dia") + " mm", "handle pitch axis, carries the crowd pinions");
        row("Centre pintle", CountPre(names, "Pintle"), V("A_pintle_dia") + " mm", "swing centre");
        row("Hoist rope lines (bail to sheave)", CountPre(names, "Hoist_rope_"), V("A_hoist_rope_dia") + " mm", "4 red lines in photo IMG20261008125059 (2 per sheave)");
        row("Hoist back falls (sheave to drum)", CountPre(names, "Hoist_backfall_"), V("A_hoist_rope_dia") + " mm", RopeWrap()
            ? "one per front line, in the same sheave groove: each rope runs dipper - over its groove - drum (photo IMG20261008125059: 2 ropes over each spoked sheave)"
            : "2 ropes leave the drum (drum video)");
        if (RopeWrap()) row("Boom point sheaves", CountPre(names, "Sheave_") - CountPre(names, "Sheave_shaft"), "outer " + V("V_sheave_dia") + " mm (V), rope pitch " + (2 * RopeR()).ToString("0") + " mm",
            "spoked pulleys (" + V("A_sheave_spokes") + " lightening holes), one groove per rope with " + V("A_groove_clear") + " mm clearance; the rope wrap over the top is part of each hoist rope");
        row("Suspension strands", CountPre(names, "Suspension_strand_"), V("A_susp_rope_dia") + " mm", "about 4 visible in photo 1");
        row("Dipper trip rope", CountPre(names, "Trip_rope"), V("A_trip_dia") + " mm", "door latch to boom");
        row("Trailing cable", 1, V("A_cable_dia") + " mm", "OEM sheet: 300 m, 6.6 kV, 6-core 3x70 mm2 power + 2x35 earth + 1x35 pilot (" + CountPre(names, "Trailing_cable_") + " bodies for the first metres)");
        if (CountPre(names, "Sheave_shaft") > 0)
        {   // v04 pins
            row("Sheave shaft (boom point pin)", CountPre(names, "Sheave_shaft"), V("A_sheave_shaft_dia") + " mm", "through both sheaves and the boom cheek plates; keeper plates both ends");
            row("Gantry foot pins", CountPre(names, "Gantry_foot_pin_"), V("A_gantry_pin_dia") + " mm", "compression and tension members to the house roof");
            row("Suspension rope pins", CountPre(names, "Susp_pin_"), V("A_susp_pin_dia") + " mm", "rope sockets at the gantry top and at the boom point");
            row("Tumbler and idler axles", CountPre(names, "Wheel_axle_"), V("A_axle_dia") + " mm", "the wheels turn on these");
        }
        if (CountPre(names, "Motor_") > 0)
        {   // v04 step 3
            sb.AppendLine(); sb.AppendLine("## Drives and electrical (v04 step 3)"); sb.AppendLine();
            sb.AppendLine("Counts and ratings are V values from `M1/scripts/shovel_params_wk20.m` (OEM sheet and the October 2026 nameplate photos); the auxiliary transformer was read from its nameplate. Every size and position is an assumed (A) value: the layout follows the drum video VID20261009112113 (drum inside the house, two ropes rising through a roof opening, a small winch beside the drum) and the usual rope-shovel arrangement. The house is now walls and a roof, so the machinery stands inside it.");
            sb.AppendLine(); sb.AppendLine("| Item | In model | Rating (source) | Where (A) |"); sb.AppendLine("|-|-|-|-|");
            row("Hoist motors", CountPre(names, "Motor_hoist"), "2 x 600 kW, 690 V, CRRC Yongji YJ56B1 (V, nameplate)", "behind the drum on a plinth, coupled to the gearcase on the machine's left; disc brake on each free end");
            row("Hoist drum", CountPre(names, "Drum_hoist") > 0 ? 1 : 0, "pitch diameter " + V("A_hdrum_pitch_dia") + " mm (M1 R_drum = 0.985 m, Table II prior)", "across the house, axis " + V("A_hdrum_x") + " fwd, " + V("A_hdrum_y") + " up; ropes leave over the top");
            row("Swing motors", CountPre(names, "Motor_swing"), "2 x 260 kW, 690 V, CRRC Yongji YJ80A1 (V, nameplate)", "vertical, on planetary gearcases; pinions under the deck at the meshing distance from the swing rack");
            row("Crowd motor", CountPre(names, "Motor_crowd"), "1 x 350 kW, 690 V (V, OEM sheet via M1)", "on the crowd gearcase on the boom");
            row("Propel motors", CountPre(names, "Motor_propel"), "2 x 450 kW (V, OEM sheet via M1)", "inboard of each propel gearcase");
            row("Dipper trip winch motor", CountPre(names, "Motor_trip"), "not known (A)", "small winch beside the hoist drum (seen in the drum video)");
            row("Collector rings", CountPre(names, "Collector_ring_"), "6.6 kV supply (V)", "on the swing axis, rising through the deck into a housing in the house");
            row("Drive cabinets", CountPre(names, "Cabinet_drive"), "Siemens SINAMICS S120 line and motor modules (M1; cabinets seen in IMG20261008113841)", "line-up on the machine's right wall");
            row("Auxiliary transformer", CountPre(names, "Transformer_auxiliary"), "300 kVA, 6600 / 690 / 415 V, Hainan Jinpan ZLSC-300/6.6 (V, nameplate)", "left wall, rear");
            row("Main drive transformer", CountPre(names, "Transformer_main_drive"), "rating not known: assumed, not photographed (A)", "left wall");
            row("6.6 kV switchgear", CountPre(names, "Switchgear"), "not photographed (A)", "left wall, front of the transformers");
            sb.AppendLine(); sb.AppendLine("Not modelled yet: gears inside the gearcases, cables and bus bars, the braking resistors, lubrication and air systems, the operator's console. Motion is still scripted (step 4 drives it from the motors).");
        }
        if (CountPre(names, "Bolt_") > 0)
        {
            sb.AppendLine(); sb.AppendLine("## Bolts (v04; heads modelled, sizes and counts are A values)"); sb.AppendLine();
            sb.AppendLine("No source we hold gives WK-20 bolt sizes or counts, so these are engineering assumptions (A) placed at the real bolted joints, to be replaced from the TZ parts book. Heads only: hexagon across flats 1.5 d, height 0.62 d; shanks, nuts and holes are not modelled.");
            sb.AppendLine(); sb.AppendLine("| Joint | Bolts | Size (A) | Note |"); sb.AppendLine("|-|-|-|-|");
            row("Ring gear (swing rack) to carbody", CountPre(names, "Bolt_ring_gear"), "M" + V("A_bolt_ring_gear_d"), "one ring on the rack flange");
            row("Lower roller path to carbody", CountPre(names, "Bolt_roller_path"), "M" + V("A_bolt_roller_path_d"), "inside the roller circle");
            row("Crawler frames to carbody", CountPre(names, "Bolt_crawler_frame"), "M" + V("A_bolt_crawler_d"), "through the frame into a mounting pad on each carbody side (2 rows per side)");
            row("Propel gearcase covers", CountPre(names, "Bolt_gearcase_cover"), "M" + V("A_bolt_gearcase_d"), "inner end of each gearcase");
            row("Pin keeper plates", CountPre(names, "Bolt_keeper_"), "M" + V("A_keeper_bolt_d"), CountPre(names, "Keeper_") + " plates: sheave shaft, boom foot pin, equalizer pin, bail pins, handle pins");
            row("Total bolt heads", CountPre(names, "Bolt_"), "", "");
            sb.AppendLine(); sb.AppendLine("Not yet bolted in the model: boom point cheek plates, crowd gearcase, cab, walkways, railings and stairs, dipper lip and wear liners.");
        }
        else
        {
            sb.AppendLine(); sb.AppendLine("## Bolted joints (not modelled; counts unknown)"); sb.AppendLine();
            sb.AppendLine("No source we hold (OEM spec sheet, TYHI list, photos, videos) gives bolt counts, so none are invented. Bolted joints a later LOD should take from the TZ parts book: swing rack and roller-circle rail to the carbody and to the revolving frame; crawler frames to the carbody; propel gearcase mounting; boom foot and point cheek plates; gantry feet; crowd gearcase; sheave shaft caps; cab, walkways, railings and stairs; dipper lip to body (if bolted rather than welded); wear liners.");
        }
    }

    static string MakeDrawing(string stem, double maxF, double maxU, double floorR) { return MakeDrawing(stem, stem + ".SLDPRT", maxF, maxU, floorR); }
    static string MakeDrawing(string stem, string partPath, double maxF, double maxU, double floorR)
    {
        string tpl = Template(swUserPreferenceStringValue_e.swDefaultTemplateDrawing, "Drawing.drwdot");
        var d = (ModelDoc2)sw.NewDocument(tpl, (int)swDwgPaperSizes_e.swDwgPaperA1size, 0.841, 0.594);
        if (d == null) throw new Exception("no drawing document");
        var drw = (DrawingDoc)d;
        try { drw.SetupSheet5("Sheet1", (int)swDwgPaperSizes_e.swDwgPaperA1size, (int)swDwgTemplates_e.swDwgTemplateNone, 1, 75, true, "", 0.841, 0.594, "Default", true); }
        catch (Exception ex) { Log("sheet setup: " + ex.Message); }
        var vFront = drw.CreateDrawViewFromModelView3(partPath, "*Front", 0.20, 0.36, 0);
        var vTop = drw.CreateDrawViewFromModelView3(partPath, "*Top", 0.20, 0.12, 0);
        var vRight = drw.CreateDrawViewFromModelView3(partPath, "*Right", 0.47, 0.36, 0);
        var vIso = drw.CreateDrawViewFromModelView3(partPath, "*Isometric", 0.70, 0.30, 0);
        if (vIso != null) { try { vIso.ScaleDecimal = 1.0 / 120; } catch (Exception ex) { Log("iso scale: " + ex.Message); } }
        Log("drawing views: front " + (vFront != null) + ", top " + (vTop != null) + ", right " + (vRight != null) + ", iso " + (vIso != null));
        string txt = (DETAIL >= 3 ? "TZ WK-20 ELECTRIC ROPE SHOVEL - GA ASSEMBLY FROM COMPONENT PARTS (v03)\n" : "TZ WK-20 ELECTRIC ROPE SHOVEL - GA ENVELOPE MODEL, LOD 200\n") +
            "Project MT-189 (CMPDI), IIT Kharagpur - " + DateTime.Now.ToString("yyyy-MM-dd") + " - scale 1:75 (A1)\n" +
            "NOT FOR PUBLICATION: contains assumed (A_) dimensions\n" +
            "OEM (V) dimensions: crawlers 10170 x 8713, house 8530 wide x 7300 high, rear end radius 9340,\n" +
            "boom 15500 at 45 deg, sheave D 2170, sheave top 16000, sheave front 15460, handle 9700\n" +
            string.Format("Pose q3 = {0} deg, d4 = {1} mm. Envelope (model / OEM): reach {2:0}/21020, tip height {3:0}/13540, floor radius {4:0}/13770\n", V("P_q3"), V("P_d4"), maxF, maxU, floorR) +
            "Source: structural/machine_b/cad/params/" + ParamFile + ", build_wk20_envelope.ps1" + (DETAIL >= 3 && !string.IsNullOrEmpty(Brand) ? "\nModel by: " + Brand : "");
        var note = (Note)d.InsertNote(txt);
        if (note != null)
        {
            var ann = (Annotation)note.GetAnnotation();
            try { var tf = (TextFormat)ann.GetTextFormat(0); tf.CharHeight = 0.005; ann.SetTextFormat(0, false, tf); } catch (Exception ex) { Log("note font: " + ex.Message); }
            ann.SetPosition2(0.03, 0.575, 0);
        }
        d.ViewZoomtofit2();
        int a = d.SaveAs3(stem + "_drawing.SLDDRW", 0, 1);
        int b = d.SaveAs3(stem + "_drawing.PDF", 0, 1);
        Log("drawing saved: " + (a == 0 ? "ok" : "error " + a) + ", PDF: " + (b == 0 ? "ok" : "error " + b));
        if (DETAIL >= 3) { try { sw.CloseDoc(d.GetTitle()); } catch { } }   // v03: don't leave the drawing open
        return "views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).";
    }
}
'@
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll'), 'System.Drawing' -TypeDefinition $cs

Write-Host ''
Write-Host '=== WK-20 envelope model build ===' -ForegroundColor Cyan
Write-Host ("SolidWorks: {0}" -f $exe)
Write-Host ("Output:     {0}" -f $outDir)
[WK20]::ParamFile = $ParamFile
[WK20]::Brand = $Brand
[WK20]::Source = $cs
[WK20]::Force = [bool]$Force
if ($Mode -eq 'motion') { $fails = [WK20]::BuildMotion($Params, $outDir, $Version, $PauseMs, $exe) }
else { $fails = [WK20]::Build($Params, $outDir, $Version, $PauseMs, $exe) }
if ($fails -eq 0) { Write-Host 'All checks passed. SolidWorks stays open with the model.' -ForegroundColor Green }
else { Write-Host "$fails check(s) failed - see the report." -ForegroundColor Yellow }
