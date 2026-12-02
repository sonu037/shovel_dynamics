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
$verFolder = @{ v01 = 'v01_simple_envelope'; v02 = 'v02_shape_details'; v03 = 'v03_full_detail_parts'; v04 = 'v04_machinery_details'; v05 = 'v05_front_end_fit'; v06 = 'v06_continuous_ropes' }[$Version]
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
        if (RopeSingle())
        {   // v04 single rope (user review 2026-11-30): the back fall to the drum is extruded from the wrap's far end face, so each rope line is one body
            // from the drum to the equalizer. The back fall is fixed (drum tangent to sheave tangent) and follows the wrap's end at every pose
            var bfl = BackfallLine(); double Lbf = Math.Sqrt(Math.Pow(bfl[0][0] - bfl[1][0], 2) + Math.Pow(bfl[0][1] - bfl[1][1], 2));
            double ddx = bfl[0][0] - T0[0], ddy = bfl[0][1] - T0[1]; double[] dWant = { ddx * Math.Cos(th0) + ddy * Math.Sin(th0), -ddx * Math.Sin(th0) + ddy * Math.Cos(th0) };
            Face2 endFace = null;
            foreach (var bd in FeatBodies(wf)) foreach (var o in (object[])bd.GetFaces())
                {
                    var fc = (Face2)o; if (!((Surface)fc.GetSurface()).IsPlane()) continue; var x = (double[])fc.GetBox();
                    if (Math.Abs((x[0] + x[3]) / 2 / MM - want[0]) < 2 && Math.Abs((x[1] + x[4]) / 2 / MM - want[1]) < 2) endFace = fc;
                }
            if (endFace == null) throw new Exception("rope wrap end face not found");
            Feature bfe = null; double bfErr = 1e9;
            foreach (bool rev in new[] { false, true })
            {
                doc.ClearSelection2(true); ((Entity)endFace).Select4(false, null);
                doc.SketchManager.InsertSketch(true); var xs = (MathTransform)((Sketch)doc.SketchManager.ActiveSketch).ModelToSketchTransform;
                var cc = ToSk(xs, new[] { want[0] * MM, want[1] * MM, 0.0 }); doc.SketchManager.CreateCircleByRadius(cc[0], cc[1], 0, r * MM);
                bfe = doc.FeatureManager.FeatureExtrusion2(true, false, rev, (int)swEndConditions_e.swEndCondBlind, 0, Lbf * MM, 0, false, false, false, false, 0, 0,
                    false, false, false, false, true, true, true, (int)swStartConditions_e.swStartSketchPlane, 0, false);
                if (bfe == null) continue;
                bfErr = 1e9; foreach (var bd in FeatBodies(bfe)) foreach (var c in CapCentres(bd)) bfErr = Math.Min(bfErr, Math.Sqrt(Math.Pow(c[0] - dWant[0], 2) + Math.Pow(c[1] - dWant[1], 2) + c[2] * c[2]));
                if (bfErr < 2) break;
                doc.ClearSelection2(true); bfe.Select2(false, 0); doc.Extension.DeleteSelection2((int)swDeleteSelectionOptions_e.swDelete_Absorbed); bfe = null;   // went back into the rope
            }
            if (bfe == null || bfErr >= 2) throw new Exception(string.Format("rope back fall ends {0:0.0} mm from the drum", bfErr));
            // SolidWorks names a body after the last feature that changed it (setting Body2.Name here does not stick), so the back fall, the
            // rope's last feature, carries the rope's name and the first run is renamed; the reports then list the whole rope as Hoist_rope_<n>
            rf.Name = "Hoist_rope_run"; bfe.Name = "Hoist_rope";
            Log(string.Format("hoist rope part: one body from the drum (back fall {0:0} mm) over the sheave to the equalizer", Lbf));
        }
        wrapDim = null;
        for (var dd = (DisplayDimension)wf.GetFirstDisplayDimension(); dd != null && wrapDim == null; dd = (DisplayDimension)wf.GetNextDisplayDimension(dd))
        { var dm = (Dimension)dd.GetDimension2(0); if (dm != null && Math.Abs(((double[])dm.GetSystemValue3((int)swInConfigurationOpts_e.swThisConfiguration, null))[0] - alpha0) < 1e-6) wrapDim = dm; }
        if (wrapDim == null) throw new Exception("rope wrap angle dimension not found");
        Log(string.Format("hoist rope part: straight run plus a wrap of {0:0.0} deg over the sheave groove (h = {1:0} mm)", alpha0 * 180 / Math.PI, h));
        return rf;
    }
    // v04 joints: trip rope part, from the bell crank eye E0 up to the guide sheave and over it to where the run to the winch starts.
    // Origin at the departure tangent point, +x along the rope towards the sheave: straight run back to the eye (x = -L) and a revolve
    // about the sheave axis by the wrap angle. The pose drives L and the wrap angle, as for the hoist ropes.
    static Feature TripWrapRopePart(double[] E0, out Dimension wrapDim)
    {
        double r = TripRopeR(); var C = TripSheaveC();
        var T0 = TripDepart(E0); double th0 = Math.Atan2(T0[1] - E0[1], T0[0] - E0[0]);
        double h = (C[0] - T0[0]) * -Math.Sin(th0) + (C[1] - T0[1]) * Math.Cos(th0);
        NewPart(); doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, r * MM);
        var rf = doc.FeatureManager.FeatureExtrusion2(true, false, true, (int)swEndConditions_e.swEndCondBlind, 0, 1000 * MM, 0, false, false, false, false, 0, 0,
            false, false, false, false, false, true, true, (int)swStartConditions_e.swStartSketchPlane, 0, false);
        if (rf == null) throw new Exception("trip rope extrusion failed");
        Name(rf, FeatBodies(rf), "Trip_rope");
        doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); var xf = (MathTransform)((Sketch)doc.SketchManager.ActiveSketch).ModelToSketchTransform;
        var o0 = ToSk(xf, new double[] { 0, 0, 0 }); doc.SketchManager.CreateCircleByRadius(o0[0], o0[1], 0, r * MM);
        var a0 = ToSk(xf, new double[] { 0, h * MM, -0.2 }); var a1 = ToSk(xf, new double[] { 0, h * MM, 0.2 });
        doc.SketchManager.CreateCenterLine(a0[0], a0[1], 0, a1[0], a1[1], 0);
        double alpha0 = TripWrapAngle(T0);
        var wf = doc.FeatureManager.FeatureRevolve2(true, true, false, false, false, false, (int)swEndConditions_e.swEndCondBlind, (int)swEndConditions_e.swEndCondBlind,
            alpha0, 0, false, false, 0, 0, 0, 0, 0, true, true, true);
        if (wf == null) throw new Exception("trip rope wrap (revolve) failed");
        wf.Name = "Trip_rope_wrap";
        double[] want = { Math.Abs(h) * Math.Sin(alpha0), h * (1 - Math.Cos(alpha0)) };
        Func<double> endErr = () =>
        {
            double best = 1e9;
            foreach (var bd in FeatBodies(wf)) foreach (var c in CapCentres(bd)) if (c[0] > -600) best = Math.Min(best, Math.Sqrt(Math.Pow(c[0] - want[0], 2) + Math.Pow(c[1] - want[1], 2) + c[2] * c[2]));   // the eye end is at x = -1000 when made
            return best;
        };
        if (endErr() > 1)
        {
            var def = (RevolveFeatureData2)wf.GetDefinition(); def.AccessSelections(doc, null); def.ReverseDirection = !def.ReverseDirection; wf.ModifyDefinition(def, doc, null);
            doc.EditRebuild3();
        }
        double e1 = endErr(); if (e1 > 1) throw new Exception(string.Format("trip rope wrap ends {0:0.0} mm from the expected point", e1));
        foreach (var bd in FeatBodies(wf)) { try { bd.Name = "Trip_rope"; } catch { } }
        wrapDim = null;
        for (var dd = (DisplayDimension)wf.GetFirstDisplayDimension(); dd != null && wrapDim == null; dd = (DisplayDimension)wf.GetNextDisplayDimension(dd))
        { var dm = (Dimension)dd.GetDimension2(0); if (dm != null && Math.Abs(((double[])dm.GetSystemValue3((int)swInConfigurationOpts_e.swThisConfiguration, null))[0] - alpha0) < 1e-6) wrapDim = dm; }
        if (wrapDim == null) throw new Exception("trip rope wrap angle dimension not found");
        Log(string.Format("trip rope part: straight run plus a wrap of {0:0.0} deg over the guide sheave (h = {1:0} mm)", alpha0 * 180 / Math.PI, h));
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
                    if (wrapped) { foreach (var c in CapCentres((Body2)bodies[0])) if (Math.Abs(c[1]) < 2 && Math.Abs(c[2]) < 2) L = Math.Max(L, -c[0]); }   // the bail end lies on the part's x axis
                    else { var bx = (double[])((Body2)bodies[0]).GetBodyBox(); L = (bx[3] - bx[0]) / MM; }
                }
                sw.CloseDoc(d.GetTitle());
            }
        }
        finally { try { File.Delete(tmp); } catch { } }
        return L;
    }
    // ================= v06 continuous ropes (switch G_rope_cont; user request 2026-12-02: "make hoist rope and trip rope continuous", fixes 1-3) =================
    // Each hoist rope line and the trip rope is ONE body, swept with a circular profile along its whole path and rebuilt at every pose:
    // equalizer pin (bell crank eye) -> straight run -> wrap over its sheave -> back fall (back run) -> round the drum through the live turns
    // (the rope paid in since the longest payout over the working range) and the dead turns -> under its clamp. The clamp is on the drum, so
    // the drum turns with the rope: the hoist and trip drums (barrel, flanges, shaft, clamps) are their own parts, turned about their axes
    // at every pose. Winding layout (A values): each hoist line has its own section of the barrel; inner lines are clamped near the centre
    // (A_hdrum_anchor_in) and wound outwards, outer lines near the flange (A_hdrum_anchor_out) and wound inwards, one groove pitch (rope +
    // 2 x A_groove_clear) per turn. The trip rope is clamped near one flange of its drum and wound across it.
    static bool RopeCont() { return RopeSingle() && Joints() && TripMech() && Has("G_rope_cont") && V("G_rope_cont") > 0; }
    static double HoistPitch() { return V("A_hoist_rope_dia") + 2 * V("A_groove_clear"); }
    static double TripPitch() { return V("A_trip_dia") + 6; }   // as the v04 dead wraps
    static double HTurnLen() { return Math.Sqrt(Math.Pow(Math.PI * V("A_hdrum_pitch_dia"), 2) + Math.Pow(HoistPitch(), 2)); }
    static double TTurnLen() { return Math.Sqrt(Math.Pow(2 * Math.PI * TripDrumR(), 2) + Math.Pow(TripPitch(), 2)); }
    static double[][] HoistWinding()
    {   // per hoist line (HoistLats order): {clamp z, direction from the clamp towards the drum departure (+1 / -1)}
        var lats = HoistLats(); var w = new double[lats.Length][]; double zo = V("A_hdrum_anchor_out"), zi = V("A_hdrum_anchor_in");
        for (int i = 0; i < lats.Length; i++) { double s = Math.Sign(lats[i]); w[i] = Math.Abs(lats[i]) >= V("A_hoist_lat_out") - 1 ? new[] { s * zo, -s } : new[] { s * zi, s }; }
        return w;
    }
    static double TripAnchorZ() { return Has("A_tw_anchor_z") ? V("A_tw_anchor_z") : -(V("A_tw_drum_len") / 2 - TripRopeR() - 8); }   // trip rope clamp position on its drum; wound towards +z
    static double RDist(double[] a, double[] b) { return Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2)); }
    class RopeState { public double Lout, run, live, N, th0, sgn, phi; public double[] E, T1, M, T2, D; }
    static double hLref = 0, tLref = 0, hLmin = 0, tLmin = 0;   // longest and shortest payouts (drum departure to the far end) over the working range (RopeLayout)
    static string ropeLayoutNote = ""; static double hFleetDeg = 0, tFleetDeg = 0;
    static RopeState HoistState(double[] Bu)
    {   // Bu: equalizer pin (upper-works frame)
        var s = new RopeState(); var Tg = Tangent(Bu); var bf = BackfallLine(); double R = RopeR(), wa = WrapAngle(Tg), a0 = Math.Atan2(Tg[1] - SHV[1], Tg[0] - SHV[0]) + wa / 2;
        s.E = P2(Bu[0], Bu[1]); s.T1 = Tg; s.M = P2(SHV[0] + R * Math.Cos(a0), SHV[1] + R * Math.Sin(a0)); s.T2 = bf[1]; s.D = bf[0];
        s.run = RDist(s.E, Tg); s.Lout = s.run + R * wa + RDist(bf[0], bf[1]);
        Wind(s, DrumC(), V("A_hdrum_pitch_dia") / 2, hLref, HTurnLen(), V("A_drum_wraps"), V("A_rope_live_spare"));
        return s;
    }
    static double TripSpare() { return Vd("A_tw_live_spare", V("A_rope_live_spare")); }
    static RopeState TripState(double[] eye)
    {   // eye: bell crank eye (upper-works frame)
        var s = new RopeState(); var C = TripSheaveC(); double R = TripSheaveR(); var Td = TripDepart(eye); double wa = TripWrapAngle(Td), a0 = Math.Atan2(Td[1] - C[1], Td[0] - C[0]) + wa / 2; var bk = TripBackRun();
        s.E = P2(eye[0], eye[1]); s.T1 = Td; s.M = P2(C[0] + R * Math.Cos(a0), C[1] + R * Math.Sin(a0)); s.T2 = bk[1]; s.D = bk[0];
        s.run = RDist(s.E, Td); s.Lout = s.run + R * wa + RDist(bk[0], bk[1]);
        Wind(s, TripDrumC(), TripDrumR(), tLref, TTurnLen(), V("A_tw_wraps"), TripSpare());
        return s;
    }
    static void Wind(RopeState s, double[] C, double Rd, double Lref, double turn, double nDead, double spare)
    {   // live turns: the rope paid in since the longest payout; the rope keeps going round the drum the way it arrives. The drum is built with
        // its clamps at the bottom (-90 deg); phi is the drum turn that brings them to where the rope ends at this pose
        s.live = Math.Max(0, (Lref - s.Lout) / turn) + spare; s.N = nDead + s.live;
        s.th0 = Math.Atan2(s.D[1] - C[1], s.D[0] - C[0]);
        double ux = s.D[0] - s.T2[0], uy = s.D[1] - s.T2[1];
        s.sgn = (s.D[0] - C[0]) * uy - (s.D[1] - C[1]) * ux >= 0 ? 1 : -1;
        s.phi = s.th0 + s.sgn * 2 * Math.PI * s.N + Math.PI / 2;
    }
    static double ThetaEnd(RopeState s) { return s.th0 + s.sgn * 2 * Math.PI * s.N; }
    // longest and shortest payouts over the working range (handle QLo..QHi, crowd DLo..DHi; trip rope also with the latch pulled and the door
    // open), and a check that every hoist line's turns stay on its own part of the barrel and the trip rope's on its drum
    static void RopeLayout(Func<double, double, double, double, double[]> eyeAt)
    {
        double q0 = QLo(), q1 = QHi(), d0 = DLo(), d1 = DHi(), dOpen = V("A_door_open"); var bf = BackfallLine(); double Lbf = RDist(bf[0], bf[1]);
        double hMin = 1e9, hMax = -1e9, tMin = 1e9, tMax = -1e9;
        for (int i = 0; i <= 24; i++) for (int j = 0; j <= 12; j++)
            {
                double q = q0 + (q1 - q0) * i / 24, d4 = d0 + (d1 - d0) * j / 12, L = RopeLen(q * Math.PI / 180, d4);
                if (L > 0) { hMin = Math.Min(hMin, L + Lbf); hMax = Math.Max(hMax, L + Lbf); }
                foreach (var dl in new[] { new[] { 0.0, 0.0 }, new[] { 0.0, 1.0 }, new[] { dOpen, 1.0 } })
                { double Lt = TripState(eyeAt(q, d4, dl[0], dl[1])).Lout; tMin = Math.Min(tMin, Lt); tMax = Math.Max(tMax, Lt); }
            }
        hLref = hMax; hLmin = hMin; tLref = tMax; tLmin = tMin;
        double sp = V("A_rope_live_spare"), hN0 = V("A_drum_wraps") + sp, hN1 = hN0 + (hMax - hMin) / HTurnLen(), tN0 = V("A_tw_wraps") + TripSpare(), tN1 = tN0 + (tMax - tMin) / TTurnLen();
        double p = HoistPitch(), r = V("A_hoist_rope_dia") / 2, hl = V("A_hdrum_len") / 2; var lats = HoistLats(); var w = HoistWinding();
        double gap = 1e9, fleetH = 0; var spans = new List<double[]>();   // per line: {z low, z high} of its turns over the range
        for (int i = 0; i < lats.Length; i++)
        {
            double za = w[i][0], zf = za + w[i][1] * p * hN1, zn = za + w[i][1] * p * hN0; spans.Add(new[] { Math.Min(za, zf) - r, Math.Max(za, zf) + r });
            fleetH = Math.Max(fleetH, Math.Max(Math.Abs(zf - lats[i]), Math.Abs(zn - lats[i])));
            if (Math.Max(Math.Abs(za), Math.Abs(zf)) + r > hl - 5) throw new Exception(string.Format("hoist rope line {0}: its turns reach z = {1:0} mm, past the barrel end ({2:0} mm)", i + 1, Math.Max(Math.Abs(za), Math.Abs(zf)) + r, hl));
        }
        for (int i = 0; i < spans.Count; i++) for (int j = i + 1; j < spans.Count; j++) gap = Math.Min(gap, Math.Max(spans[i][0], spans[j][0]) - Math.Min(spans[i][1], spans[j][1]));
        if (gap < 0) throw new Exception(string.Format("hoist drum winding: two rope lines' turns overlap by {0:0} mm (A_hdrum_anchor_in / _out)", -gap));
        // the clamps (plate +/- (r + 30), bolt heads 1.5 d across at +/- (r + 12)) clear each other at the centre and the flanges
        double bh = r + 12 + 0.75 * V("A_rope_clamp_bolt_d"), cIn = V("A_hdrum_anchor_in") - Math.Max(r + 30, bh), cOut = V("A_hdrum_anchor_out") + Math.Max(r + 30, bh);
        if (cIn < 5) throw new Exception(string.Format("hoist drum: the inner clamps reach {0:0} mm from the drum centre (they would meet); raise A_hdrum_anchor_in", cIn));
        if (cOut > hl - 5) throw new Exception(string.Format("hoist drum: the outer clamps reach z = {0:0} mm, into the flange ({1:0}); lower A_hdrum_anchor_out", cOut, hl));
        double tp = TripPitch(), tr = TripRopeR(), tl2 = V("A_tw_drum_len") / 2, tzf = TripAnchorZ() + tp * tN1, bk = RDist(TripBackRun()[0], TripBackRun()[1]);
        if (tzf + tr > tl2 - 5) throw new Exception(string.Format("trip winch drum: the turns reach z = {0:0} mm, past the barrel end ({1:0} mm); lengthen A_tw_drum_len", tzf + tr, tl2));
        if (Math.Abs(TripAnchorZ()) + tr + 20 > tl2 - 5) throw new Exception(string.Format("trip winch drum: its clamp reaches z = {0:0} mm, into the flange ({1:0})", Math.Abs(TripAnchorZ()) + tr + 20, tl2));
        double fleetT = Math.Max(Math.Abs(tzf), Math.Abs(TripAnchorZ() + tp * tN0));
        hFleetDeg = Math.Atan(fleetH / Lbf) * 180 / Math.PI; tFleetDeg = Math.Atan(fleetT / bk) * 180 / Math.PI;
        ropeLayoutNote = string.Format("hoist rope paid out (drum departure to the equalizer pin) {0:0}-{1:0} mm over the working range, so {2:0.00}-{3:0.00} turns on the drum per line ({4} dead + {5:0.00}-{6:0.00} live); "
            + "least gap between two lines' turns {7:0} mm; largest fleet angle of a back fall {8:0.00} deg. Trip rope paid out {9:0}-{10:0} mm, {11:0.00}-{12:0.00} turns on its drum ({13} dead); largest fleet angle of the back run {14:0.0} deg",
            hMin, hMax, hN0, hN1, V("A_drum_wraps"), sp, hN1 - V("A_drum_wraps"), gap, Math.Atan(fleetH / Lbf) * 180 / Math.PI, tMin, tMax, tN0, tN1, V("A_tw_wraps"), Math.Atan(fleetT / bk) * 180 / Math.PI);
        Log("v06 rope layout: " + ropeLayoutNote);
    }
    static void DeleteFeat(string name)
    {
        var f = (Feature)part.FeatureByName(name); var pth = (Feature)part.FeatureByName(name + "_path");
        if (f == null && pth == null) return;
        doc.ClearSelection2(true); if (f != null) f.Select2(false, 0); if (pth != null) pth.Select2(f != null, 0);
        doc.Extension.DeleteSelection2((int)swDeleteSelectionOptions_e.swDelete_Absorbed); doc.ClearSelection2(true);
    }
    // one rope body on the current part: 3D sketch (run, arc over the sheave, back fall, helix through 36 points per turn) swept with a circular
    // profile. Path in the upper-works frame (the rope parts are placed with the upper works). z0: the rope's plane at the sheave; za, dir: its clamp
    // position and winding direction on the drum (C, Rd: drum axis and pitch radius)
    static Feature SweepRope(string name, double dia, double z0, RopeState s, double[] C, double Rd, double za, double dir, double pitch)
    {
        DeleteFeat(name);
        double zd = za + dir * pitch * s.N;
        var sm = doc.SketchManager; sm.AddToDB = true; sm.Insert3DSketch(true);
        sm.CreateLine(s.E[0] * MM, s.E[1] * MM, z0 * MM, s.T1[0] * MM, s.T1[1] * MM, z0 * MM);
        sm.Create3PointArc(s.T1[0] * MM, s.T1[1] * MM, z0 * MM, s.T2[0] * MM, s.T2[1] * MM, z0 * MM, s.M[0] * MM, s.M[1] * MM, z0 * MM);
        sm.CreateLine(s.T2[0] * MM, s.T2[1] * MM, z0 * MM, s.D[0] * MM, s.D[1] * MM, zd * MM);
        int n = Math.Max(12, (int)Math.Ceiling(s.N * 36)); var pts = new double[3 * (n + 1)];
        for (int k = 0; k <= n; k++)
        {
            double t = s.N * k / n, a = s.th0 + s.sgn * 2 * Math.PI * t;
            pts[3 * k] = (k == 0 ? s.D[0] : C[0] + Rd * Math.Cos(a)) * MM; pts[3 * k + 1] = (k == 0 ? s.D[1] : C[1] + Rd * Math.Sin(a)) * MM; pts[3 * k + 2] = (zd - dir * pitch * t) * MM;
        }
        sm.CreateSpline2(pts, true);
        sm.Insert3DSketch(true); sm.AddToDB = false;
        var sk = (Feature)doc.FeatureByPositionReverse(0); sk.Name = name + "_path";
        doc.ClearSelection2(true); sk.Select2(false, 4);
        var f = (Feature)doc.FeatureManager.InsertProtrusionSwept4(false, true, 0, false, false, 0, 0, false, 0, 0, 0, 0, false, false, false, 0, true, true, dia * MM, 0);
        if (f == null) throw new Exception("rope sweep failed: " + name);
        Name(f, FeatBodies(f), name);
        doc.ClearSelection2(true); sk.Select2(false, 0); doc.BlankSketch(); doc.ClearSelection2(true);
        return f;
    }
    // rebuild the four hoist rope lines and the trip rope for a pose (the rope parts need not be the active document)
    static void RebuildRopes(ModelDoc2 pdH, RopeState hs, ModelDoc2 pdT, RopeState ts)
    {
        var d0 = doc; var p0 = part;
        try
        {
            doc = pdH; part = (PartDoc)pdH; var lats = HoistLats(); var w = HoistWinding();
            for (int i = 0; i < lats.Length; i++) SweepRope("Hoist_rope_" + (i + 1), V("A_hoist_rope_dia"), lats[i], hs, DrumC(), V("A_hdrum_pitch_dia") / 2, w[i][0], w[i][1], HoistPitch());
            Colorize(); doc.EditRebuild3();
            doc = pdT; part = (PartDoc)pdT;
            SweepRope("Trip_rope", V("A_trip_dia"), 0, ts, TripDrumC(), TripDrumR(), TripAnchorZ(), 1, TripPitch());
            Colorize(); doc.EditRebuild3();
        }
        finally { doc = d0; part = p0; }
    }
    // rope parts at the end of a build: materials (the bodies were rebuilt at every pose) and save
    static void FinishRopeParts(params ModelDoc2[] docs)
    {
        var d0 = doc; var p0 = part;
        try { foreach (var d in docs) { doc = d; part = (PartDoc)d; AssignMaterials(); Colorize(); int e = 0, w = 0; bool ok = d.Save3(1, ref e, ref w); Log("saved rope part " + Path.GetFileName(d.GetPathName()) + ": " + (ok ? "ok" : "error " + e)); } }
        finally { doc = d0; part = p0; }
    }
    static double PartVolume(ModelDoc2 d) { double v = 0; foreach (var o in (object[])((PartDoc)d).GetBodies2((int)swBodyType_e.swSolidBody, false)) v += ((double[])((Body2)o).GetMassProperties(1.0))[3]; return v; }
    static double SavedPartVolume(string partPath)
    {   // the part as it is ON DISK (a copy is opened; the original stays open in the assembly), m3
        string tmp = Path.Combine(Path.GetTempPath(), "wk20_ropecheck_" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".SLDPRT"); File.Copy(partPath, tmp); double v = -1; int e = 0, w = 0;
        try { var d = sw.OpenDoc6(tmp, (int)swDocumentTypes_e.swDocPART, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w); if (d != null) { v = PartVolume(d); sw.CloseDoc(d.GetTitle()); } }
        finally { try { File.Delete(tmp); } catch { } }
        return v;
    }
    static double RopeBodyLen(Body2 b, double dia) { return ((double[])b.GetMassProperties(1.0))[3] / (Math.PI / 4 * dia * dia * MM * MM) / MM; }   // mm, from the swept volume
    static void HoistDrumPart()
    {   // v06: the hoist drum turns with the ropes: grooved barrel (pitch circle less the rope radius), flanges, stub shafts, and one bolted clamp
        // per rope line at the bottom of the barrel at the line's clamp position (built at drum turn 0). Same sizes as the v04 drum in the upper works
        var C = DrumC(); double rp = V("A_hdrum_pitch_dia") / 2, hl = V("A_hdrum_len") / 2, ft = V("A_hdrum_flange_t"), fr = V("A_hdrum_flange_dia") / 2, sd = V("A_hdrum_shaft_dia");
        double zg = hl + ft + V("A_hdrum_shaft_out"), pw = V("A_hdrum_ped_w");
        Cyl("Drum_hoist", new[] { C[0], C[1], -hl }, new[] { C[0], C[1], hl }, 2 * rp - V("A_hoist_rope_dia"));
        Cyl("Drum_hoist_flange_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -hl }, 2 * fr);
        Cyl("Drum_hoist_flange_2", new[] { C[0], C[1], hl }, new[] { C[0], C[1], hl + ft }, 2 * fr);
        Cyl("Drum_hoist_shaft_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -zg }, sd);
        Cyl("Drum_hoist_shaft_2", new[] { C[0], C[1], hl + ft }, new[] { C[0], C[1], zg + pw }, sd);
        double r = V("A_hoist_rope_dia") / 2, cl2 = V("A_rope_clamp_len") / 2, ct = V("A_rope_clamp_t"), cbd = V("A_rope_clamp_bolt_d"), yb = C[1] - rp - r - ct; var w = HoistWinding();
        for (int i = 0; i < w.Length; i++)
        {
            string cn = "_" + (i + 1); double zc = w[i][0];
            Plan("Rope_clamp_drum" + cn, new List<List<Seg>> { PlanRect(C[0] - cl2, C[0] + cl2, zc - r - 30, zc + r + 30) }, yb, C[1] - (rp - r));
            BoltsPlanDown("Bolt_joint_rope_clamp" + cn, new List<double[]> { new[] { C[0] - cl2 + 45, zc - r - 12 }, new[] { C[0] + cl2 - 45, zc - r - 12 }, new[] { C[0] - cl2 + 45, zc + r + 12 }, new[] { C[0] + cl2 - 45, zc + r + 12 } }, cbd, yb);
        }
        OffsetPlane("Drum_x", "Right Plane", C[0]); OffsetPlane("Drum_y", "Top Plane", C[1]); AxisFromPlanes("Drum_axis", "Drum_x", "Drum_y");
        Show(string.Format("v06: hoist drum as its own turning part ({0} rope clamps)", w.Length));
    }
    static void TripDrumPart()
    {   // v06: the trip winch drum turns with the trip rope: barrel, flanges, shaft, the rope clamp at the bottom (built at drum turn 0)
        double r = TripRopeR(), Rd = TripDrumR(), fh = V("A_tw_flange_h"), ft = V("A_tw_flange_t"), pt = V("A_tw_plate_t"), sd = V("A_tw_shaft_dia"), gl = V("A_tw_gear_len");
        var Cd = TripDrumC(); double tl2 = V("A_tw_drum_len") / 2, zp0 = tl2 + ft + 5, zp1 = zp0 + pt, rf = Rd + r + fh;
        Cyl("Drum_trip_boom", new[] { Cd[0], Cd[1], -tl2 }, new[] { Cd[0], Cd[1], tl2 }, 2 * (Rd - r));
        Cyl("Drum_trip_boom_flange_1", new[] { Cd[0], Cd[1], -tl2 - ft }, new[] { Cd[0], Cd[1], -tl2 }, 2 * rf);
        Cyl("Drum_trip_boom_flange_2", new[] { Cd[0], Cd[1], tl2 }, new[] { Cd[0], Cd[1], tl2 + ft }, 2 * rf);
        Cyl("Trip_drum_shaft", new[] { Cd[0], Cd[1], -zp1 - 20 }, new[] { Cd[0], Cd[1], zp1 + gl / 2 }, sd);
        double zl = TripAnchorZ(), ct = 40, yb = Cd[1] - Rd - r - ct;
        Plan("Rope_clamp_trip", new List<List<Seg>> { PlanRect(Cd[0] - 60, Cd[0] + 60, zl - r - 20, zl + r + 20) }, yb, Cd[1] - (Rd - r));
        BoltsPlanDown("Bolt_joint_rope_clamp_trip", new List<double[]> { new[] { Cd[0] - 35, zl - r - 4 }, new[] { Cd[0] + 35, zl - r - 4 }, new[] { Cd[0] - 35, zl + r + 4 }, new[] { Cd[0] + 35, zl + r + 4 } }, 16, yb);
        OffsetPlane("Drum_x", "Right Plane", Cd[0]); OffsetPlane("Drum_y", "Top Plane", Cd[1]); AxisFromPlanes("Drum_axis", "Drum_x", "Drum_y");
        Show("v06: trip winch drum as its own turning part");
    }
    // v06 checks on the built ropes and drums (GA, machine frame at the design pose = upper-works frame)
    static void ContRopeChecks(Dictionary<string, Body2> bd, RopeState hs, RopeState ts, double[] eyeW)
    {
        var lats = HoistLats(); var w = HoistWinding(); var pin = Centroid(bd["Equalizer_pin"]); var C = DrumC(); double Rp = V("A_hdrum_pitch_dia") / 2, thE = ThetaEnd(hs);
        double wEq = 0, wEnd = 0, wTan = 0, wAng = 0, wAlign = 0; int nOne = 0; var lens = new List<string>();
        double[] bpc = null;
        if (BailFree()) { var b1 = Centroid(bd[SideName("Bail_pin_L")]); var b2 = Centroid(bd[SideName("Bail_pin_R")]); bpc = new[] { (b1[0] + b2[0]) / 2, (b1[1] + b2[1]) / 2 }; }
        for (int i = 0; i < lats.Length; i++)
        {
            Body2 b; if (!bd.TryGetValue("Hoist_rope_" + (i + 1), out b)) { wEq = 1e9; continue; }
            var caps = CapCentres(b); if (caps.Count != 2) { wEq = 1e9; continue; } nOne++;
            double d0 = RDist(caps[0], pin), d1 = RDist(caps[1], pin); var lo = d0 < d1 ? caps[0] : caps[1]; var hi = d0 < d1 ? caps[1] : caps[0];
            wEq = Math.Max(wEq, Math.Min(d0, d1));
            double[] end = { C[0] + Rp * Math.Cos(thE), C[1] + Rp * Math.Sin(thE), w[i][0] };
            wEnd = Math.Max(wEnd, Math.Sqrt(Math.Pow(hi[0] - end[0], 2) + Math.Pow(hi[1] - end[1], 2) + Math.Pow(hi[2] - end[2], 2)));
            double[] nrm = null;
            foreach (var o in (object[])b.GetFaces()) { var f = (Face2)o; if (!((Surface)f.GetSurface()).IsPlane()) continue; var x = (double[])f.GetBox(); if (Math.Abs((x[0] + x[3]) / 2 / MM - lo[0]) < 1 && Math.Abs((x[1] + x[4]) / 2 / MM - lo[1]) < 1) nrm = (double[])f.Normal; }
            if (nrm == null) wTan = 1e9;
            else
            {
                var shv = Centroid(bd[lo[2] > 0 ? SideName("Sheave_L") : SideName("Sheave_R")]); double ux = -nrm[0], uy = -nrm[1], ul = Math.Sqrt(ux * ux + uy * uy);
                wTan = Math.Max(wTan, Math.Abs(Math.Abs((shv[0] - lo[0]) * uy - (shv[1] - lo[1]) * ux) / ul - RopeR()));
                if (bpc != null) { double ax = pin[0] - bpc[0], ay = pin[1] - bpc[1], al2 = Math.Sqrt(ax * ax + ay * ay); wAlign = Math.Max(wAlign, Math.Acos(Math.Max(-1, Math.Min(1, (ax * ux + ay * uy) / (al2 * ul)))) * 180 / Math.PI); }
            }
            Body2 cb; if (bd.TryGetValue("Rope_clamp_drum_" + (i + 1), out cb)) { var cc = Centroid(cb); wAng = Math.Max(wAng, Math.Abs(Math.IEEERemainder(Math.Atan2(cc[1] - C[1], cc[0] - C[0]) - thE, 2 * Math.PI)) * 180 / Math.PI); } else wAng = 1e9;
            lens.Add(RopeBodyLen(b, V("A_hoist_rope_dia")).ToString("0"));
        }
        Check("Hoist ropes: one continuous body per line from the equalizer pin round the drum to its clamp (bodies with two end faces)", lats.Length, nOne, 0, "ropes");
        Check("Hoist ropes: one end at the equalizer pin (worst, measured)", 0, wEq, 2, "mm");
        Check("Hoist ropes: straight run tangent to the sheave (worst, measured from the equalizer end face)", 0, wTan, 2, "mm");
        if (bpc != null) Check("Hoist rope in line with the bail: bail pins, equalizer pin and rope (worst angle, measured)", 0, wAlign, 0.1, "deg");
        Check(string.Format("Hoist ropes: other end on the drum pitch circle at its clamp, after {0:0.00} turns (worst, measured)", hs.N), 0, wEnd, 2, "mm");
        Check("Hoist drum turned so each clamp sits where its rope ends (worst angle, measured)", 0, wAng, 0.5, "deg");
        Body2 tb; double tEye = 1e9, tEnd = 1e9, tAng = 1e9; int tOne = 0;
        if (bd.TryGetValue("Trip_rope", out tb))
        {
            var caps = CapCentres(tb);
            if (caps.Count == 2)
            {
                tOne = 1; var Ct = TripDrumC(); double thT = ThetaEnd(ts), Rt = TripDrumR(); double[] end = { Ct[0] + Rt * Math.Cos(thT), Ct[1] + Rt * Math.Sin(thT), TripAnchorZ() };
                Func<double[], double[], double> d3 = (a, c) => Math.Sqrt(Math.Pow(a[0] - c[0], 2) + Math.Pow(a[1] - c[1], 2) + Math.Pow(a[2] - c[2], 2));
                tEye = Math.Min(d3(caps[0], eyeW), d3(caps[1], eyeW)); tEnd = Math.Min(d3(caps[0], end), d3(caps[1], end));
                Body2 cb; if (bd.TryGetValue("Rope_clamp_trip", out cb)) { var cc = Centroid(cb); tAng = Math.Abs(Math.IEEERemainder(Math.Atan2(cc[1] - Ct[1], cc[0] - Ct[0]) - thT, 2 * Math.PI)) * 180 / Math.PI; }
            }
            lens.Add("trip " + RopeBodyLen(tb, V("A_trip_dia")).ToString("0"));
        }
        Check("Trip rope: one continuous body from the bell crank eye over the guide sheave to its winch drum clamp (body with two end faces)", 1, tOne, 0, "ropes");
        Check("Trip rope: one end at the bell crank eye (measured)", 0, tEye, 2, "mm");
        Check(string.Format("Trip rope: other end on the winch drum at its clamp, after {0:0.00} turns (measured)", ts.N), 0, tEnd, 2, "mm");
        Check("Trip winch drum turned so its clamp sits where the rope ends (angle, measured)", 0, tAng, 0.5, "deg");
        // fleet angles over the working range (from the winding layout): the hoist back falls lean at most ~1.5 deg (grooved drum and sheaves, usual
        // limit); the trip back run is short, so its guide sheave has a wide groove (A_trip_groove_half) and the limit is set at 2.5 deg (A)
        Check("Hoist back falls: largest fleet angle over the working range (from the winding layout)", 0, hFleetDeg, 1.5, "deg");
        Check("Trip back run: largest fleet angle over the working range (guide sheave with a wide groove)", 0, tFleetDeg, 2.5, "deg");
        Log("rope lengths (from the swept volumes), mm: " + string.Join(", ", lens.ToArray()));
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
        double worstLen = 0, worstLow = 0, worstTop = 0, worstTan = 0, worstJoin = 0, worstAlign = 0; int n = 0, nOne = 0; bool wrapped = RopeWrap(), single = RopeSingle();
        var pin = Centroid(bd["Equalizer_pin"]);
        double[] bpc = null;   // free bail: centre of the bail side pins (side view)
        if (BailFree()) { var b1 = Centroid(bd[SideName("Bail_pin_L")]); var b2 = Centroid(bd[SideName("Bail_pin_R")]); bpc = new[] { (b1[0] + b2[0]) / 2, (b1[1] + b2[1]) / 2 }; }
        var fallTops = new List<double[]>();   // upper ends of the back falls (at the sheave)
        foreach (var kv in bd) if (kv.Key.StartsWith("Hoist_backfall")) { var cf = CapCentres(kv.Value); if (cf.Count == 2) fallTops.Add(cf[0][1] > cf[1][1] ? cf[0] : cf[1]); }
        foreach (var kv in bd)
        {
            if (!kv.Key.StartsWith("Hoist_rope")) continue;
            var caps = CapCentres(kv.Value); if (caps.Count != 2) { worstLen = 1e9; worstJoin = 1e9; continue; }
            var lo = caps[0][1] < caps[1][1] ? caps[0] : caps[1]; var up = caps[0][1] < caps[1][1] ? caps[1] : caps[0];
            if (single)
            {   // one body from the drum to the equalizer: lo = the end at the equalizer pin, up = the end on the drum
                double d0 = Math.Pow(caps[0][0] - pin[0], 2) + Math.Pow(caps[0][1] - pin[1], 2), d1 = Math.Pow(caps[1][0] - pin[0], 2) + Math.Pow(caps[1][1] - pin[1], 2);
                lo = d0 < d1 ? caps[0] : caps[1]; up = d0 < d1 ? caps[1] : caps[0]; nOne++;
            }
            var shv = Centroid(bd[lo[2] > 0 ? SideName("Sheave_L") : SideName("Sheave_R")]);   // the sheave on the rope's side
            worstLow = Math.Max(worstLow, Math.Sqrt(Math.Pow(lo[0] - pin[0], 2) + Math.Pow(lo[1] - pin[1], 2)));
            if (single) { var dc = DrumC(); worstTop = Math.Max(worstTop, Math.Abs(Math.Sqrt(Math.Pow(up[0] - dc[0], 2) + Math.Pow(up[1] - dc[1], 2)) - V("A_hdrum_pitch_dia") / 2)); }
            else worstTop = Math.Max(worstTop, Math.Abs(Math.Sqrt(Math.Pow(up[0] - shv[0], 2) + Math.Pow(up[1] - shv[1], 2)) - RopeR()));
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
                else
                {
                    double ux = -nrm[0], uy = -nrm[1], ul = Math.Sqrt(ux * ux + uy * uy); worstTan = Math.Max(worstTan, Math.Abs(Math.Abs((shv[0] - lo[0]) * uy - (shv[1] - lo[1]) * ux) / ul - RopeR()));
                    if (bpc != null)
                    {   // free bail: the bail pins, the equalizer pin and the rope's straight run lie on one line
                        double ax = pin[0] - bpc[0], ay = pin[1] - bpc[1], al2 = Math.Sqrt(ax * ax + ay * ay);
                        worstAlign = Math.Max(worstAlign, Math.Acos(Math.Max(-1, Math.Min(1, (ax * ux + ay * uy) / (al2 * ul)))) * 180 / Math.PI);
                    }
                }
                if (!single) { double gap = 1e9; foreach (var ft in fallTops) gap = Math.Min(gap, Math.Sqrt(Math.Pow(ft[0] - up[0], 2) + Math.Pow(ft[1] - up[1], 2) + Math.Pow(ft[2] - up[2], 2))); worstJoin = Math.Max(worstJoin, gap); }
            }
            n++;
        }
        Check("Hoist ropes found in the assembly (measured)", HoistLats().Length, n, 0, "ropes");
        if (!wrapped) Check("Hoist ropes reach the sheave: length vs tangent length (worst, measured)", 0, worstLen, 2, "mm");
        Check("Hoist ropes: lower end at the equalizer pin (worst, measured)", 0, worstLow, 2, "mm");
        Check(single ? "Hoist ropes: one body each from the drum end on the drum pitch circle (worst, measured)" : wrapped ? "Hoist ropes: wrap over the sheave ends on the pitch circle (worst, measured)" : "Hoist ropes: upper end on the sheave pitch circle (worst, measured)", 0, worstTop, 2, "mm");
        Check(wrapped ? "Hoist ropes: straight run tangent to the sheave (worst, measured from the bail end face)" : "Hoist ropes: tangent to the sheave (worst, measured)", 0, worstTan, 2, "mm");
        if (wrapped && !single) Check("Hoist ropes: wrap meets its back fall to the drum (worst gap, measured)", 0, worstJoin, 2, "mm");
        if (single) { int nbf = 0; foreach (var k in bd.Keys) if (k.StartsWith("Hoist_backfall")) nbf++; Check("Hoist ropes: one continuous body per line from the drum to the equalizer, no separate back falls", HoistLats().Length, nOne - nbf, 0, "ropes"); }
        if (bpc != null) Check("Hoist rope in line with the bail: bail pins, equalizer pin and rope (worst angle, measured)", 0, worstAlign, 0.1, "deg");
        var tc = CapCentres(bd[bd.ContainsKey("Trip_rope") ? "Trip_rope" : "Trip_rope_wrap"]); double worstTrip = 1e9;   // a wrapped rope's merged body keeps the revolve's name
        if (tc.Count == 2)
        {
            Func<double[], double[], double> d3 = (a, b) => Math.Sqrt(Math.Pow(a[0] - b[0], 2) + Math.Pow(a[1] - b[1], 2) + Math.Pow(a[2] - b[2], 2));
            worstTrip = Math.Min(Math.Max(d3(tc[0], latchW), d3(tc[1], tripW)), Math.Max(d3(tc[1], latchW), d3(tc[0], tripW)));
        }
        Check(Joints() && TripMech() ? "Trip rope: ends at the bell crank eye and, past its wrap over the guide sheave, where the run to the winch starts (worst end, measured)"
            : "Trip rope: ends at the door latch and the boom anchor (worst end, measured)", 0, worstTrip, 2, "mm");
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
    // ---------- v04 joints (switch G_joints; user review 2026-11-28: every part held by the joint a real machine uses) ----------
    static bool Joints() { return DETAIL >= 3 && Has("G_joints") && V("G_joints") > 0; }
    static List<Seg> SideCircle(double cx, double cy, double r)
    {   // full circle in the side view (two arcs)
        return new List<Seg> { new Seg(SideM(P2(cx + r, cy)), SideM(P2(cx - r, cy)), SideM(P2(cx, cy + r))), new Seg(SideM(P2(cx - r, cy)), SideM(P2(cx + r, cy)), SideM(P2(cx, cy - r))) };
    }
    // bolt heads hanging under a horizontal face at height y0; centres as {fwd, lat}
    static void BoltsPlanDown(string name, List<double[]> xz, double d, double y0)
    {
        var loops = new List<List<Seg>>(); foreach (var p in xz) loops.Add(Hex((a, b) => PlanM(a, b), p[0], p[1], 1.5 * d));
        Plan(name, loops, y0 - 0.62 * d, y0);
    }
    // round bolt heads standing on a sloping face (boom), each a short cylinder along dir from its centre {fwd, up, lat}
    static void HeadsAlong(string name, List<double[]> pts, double[] dir, double d)
    {
        int i = 0; foreach (var p in pts) { i++; Cyl(name + "_" + i, p, new[] { p[0] + dir[0] * 0.62 * d, p[1] + dir[1] * 0.62 * d, p[2] }, 1.5 * d); }
    }
    // rope turns on a drum: one torus per lateral position, tube radius r on radius R, about the lateral axis through (cx, cy)
    static List<Body2> RevolveRings(string name, double cx, double cy, double R, double r, List<double> zs)
    {
        string pl = "Ring_plane_" + name; OffsetPlane(pl, "Right Plane", cx);
        var loops = new List<List<Seg>>(); double z0 = 1e9, z1 = -1e9;
        foreach (var z in zs)
        {
            z0 = Math.Min(z0, z); z1 = Math.Max(z1, z);
            loops.Add(new List<Seg> {
                new Seg(new[] { cx * MM, (cy + R + r) * MM, z * MM }, new[] { cx * MM, (cy + R - r) * MM, z * MM }, new[] { cx * MM, (cy + R) * MM, (z + r) * MM }),
                new Seg(new[] { cx * MM, (cy + R - r) * MM, z * MM }, new[] { cx * MM, (cy + R + r) * MM, z * MM }, new[] { cx * MM, (cy + R) * MM, (z - r) * MM }) });
        }
        Draw(pl, loops);
        var xf = (MathTransform)((Sketch)doc.SketchManager.ActiveSketch).ModelToSketchTransform;
        var a0 = ToSk(xf, new[] { cx * MM, cy * MM, (z0 - 200) * MM }); var a1 = ToSk(xf, new[] { cx * MM, cy * MM, (z1 + 200) * MM });
        doc.SketchManager.CreateCenterLine(a0[0], a0[1], 0, a1[0], a1[1], 0);
        var f = doc.FeatureManager.FeatureRevolve2(true, true, false, false, false, false, (int)swEndConditions_e.swEndCondBlind, (int)swEndConditions_e.swEndCondBlind,
            2 * Math.PI, 0, false, false, 0, 0, 0, 0, 0, false, true, true);
        if (f == null) throw new Exception("rope turns (revolve) failed: " + name);
        var bl = FeatBodies(f); Name(f, bl, name);
        if (bl.Count != zs.Count) throw new Exception(string.Format("{0}: {1} rope turns made, {2} asked", name, bl.Count, zs.Count));
        return bl;
    }
    // trip rope path (G_joints): winch drum and guide sheave hang under the boom; the rope runs over their tops (towards the boom)
    static double TripRopeR() { return V("A_trip_dia") / 2; }
    static double TripSheaveR() { return V("A_trip_sheave_pitch_dia") / 2; }
    static double TripDrumR() { return V("A_tw_drum_pitch_dia") / 2; }
    static double[] TripSheaveC() { double s = V("A_trip_boom_s"); return Boom(s, -BoomH(s) - V("A_trip_rope_gap") - TripRopeR() - TripSheaveR()); }
    static double[] TripDrumC() { double s = V("A_trip_winch_s"); return Boom(s, -BoomH(s) - V("A_trip_rope_gap") - TripRopeR() - TripDrumR()); }
    // common external tangent on the boom side of the drum and the sheave: {drum point, sheave point}
    static double[][] TripBackRun()
    {
        double[] C1 = TripDrumC(), C2 = TripSheaveC(); double r1 = TripDrumR(), r2 = TripSheaveR();
        double dx = C2[0] - C1[0], dy = C2[1] - C1[1], L = Math.Sqrt(dx * dx + dy * dy), ux = dx / L, uy = dy / L, sb = (r1 - r2) / L, cb = Math.Sqrt(1 - sb * sb);
        double px = -uy, py = ux; if (px * NB[0] + py * NB[1] < 0) { px = -px; py = -py; }   // the side towards the boom
        double mx = ux * sb + px * cb, my = uy * sb + py * cb;
        return new[] { P2(C1[0] + r1 * mx, C1[1] + r1 * my), P2(C2[0] + r2 * mx, C2[1] + r2 * my) };
    }
    // where the rope leaves the guide sheave for point P (bell crank eye): it runs clockwise over the sheave (centre on its right)
    static double[] TripDepart(double[] P)
    {
        var C = TripSheaveC(); double R = TripSheaveR(), dx = P[0] - C[0], dy = P[1] - C[1], d = Math.Sqrt(dx * dx + dy * dy), phi = Math.Atan2(dy, dx), alf = Math.Acos(R / d);
        foreach (var a in new[] { phi + alf, phi - alf })
        {
            double tx = C[0] + R * Math.Cos(a), ty = C[1] + R * Math.Sin(a), vx = P[0] - tx, vy = P[1] - ty, cx = C[0] - tx, cy = C[1] - ty;
            if (vx * cy - vy * cx < 0) return P2(tx, ty);
        }
        throw new Exception("trip rope: no departure tangent");
    }
    // wrap angle over the guide sheave, from the departure point back (anticlockwise) to where the run to the winch starts (rad)
    static double TripWrapAngle(double[] Td)
    {
        var C = TripSheaveC(); var Tb = TripBackRun()[1]; double ax = Td[0] - C[0], ay = Td[1] - C[1], bx = Tb[0] - C[0], by = Tb[1] - C[1];
        double a = Math.Atan2(ax * by - ay * bx, ax * bx + ay * by); if (a <= 0) a += 2 * Math.PI; return a;
    }
    // door trip bell crank (closed-door frame): link pin in the latch bar tail, pivot above it on lugs on the door, rope eye behind the pivot
    static double LeverS() { return D4 - V("A_door_t") - 150 - V("A_latch_tail") / 2; }
    static double[] LeverLink() { return Hnd(LeverS(), DipBot() - 45); }
    static double[] LeverPivot() { return Hnd(LeverS(), DipBot() - 45 + V("A_lever_l2")); }
    static double[] LeverEye() { return Hnd(LeverS() - V("A_lever_l1"), DipBot() - 45 + V("A_lever_l2")); }
    static double LeverTurn(double latch) { return -Math.Asin(V("A_latch_travel") * latch / V("A_lever_l2")); }   // rad, clockwise when the rope pulls
    static void StageTripLever()
    {   // bell crank: two side plates either side of the latch bar, rope eye pin with the rope socket, link pin through the bar tail
        double w2 = V("A_lever_w") / 2, t = V("A_lever_plate_t"), zi = V("A_latch_w") / 4 + 10; var P = LeverPivot(); var Lk = LeverLink(); var E = LeverEye();
        double sP = LeverS(), sE = sP - V("A_lever_l1"), nb = DipBot() - 45, nP = nb + V("A_lever_l2");
        var plate = SidePoly(Hnd(sP + w2, nb - w2), Hnd(sP + w2, nP + w2), Hnd(sE - w2, nP + w2), Hnd(sE - w2, nP - w2), Hnd(sP - w2, nP - w2), Hnd(sP - w2, nb - w2));
        Side("Trip_lever_plate_1", new List<List<Seg>> { plate }, zi, zi + t, false); Side("Trip_lever_plate_2", new List<List<Seg>> { plate }, -zi - t, -zi, false);
        Cyl("Trip_lever_eye_pin", new[] { E[0], E[1], -zi - t }, new[] { E[0], E[1], zi + t }, 40);
        Cyl("Trip_lever_link_pin", new[] { Lk[0], Lk[1], -zi - t }, new[] { Lk[0], Lk[1], zi + t }, 40);
        Cyl("Trip_rope_socket", new[] { E[0], E[1], -40 }, new[] { E[0], E[1], 40 }, 90);
        Show("v04: door trip bell crank (moving part): side plates, rope eye with socket, link pin into the latch bar tail");
    }
    static void TripLeverPart()
    {
        StageTripLever(); var P = LeverPivot(); var E = LeverEye();
        OffsetPlane("Lever_x", "Right Plane", P[0]); OffsetPlane("Lever_y", "Top Plane", P[1]); AxisFromPlanes("Lever_axis", "Lever_x", "Lever_y");
        OffsetPlane("Lever_eye_x", "Right Plane", E[0]); OffsetPlane("Lever_eye_y", "Top Plane", E[1]); AxisFromPlanes("Lever_eye_axis", "Lever_eye_x", "Lever_eye_y");
    }
    static void StageDoorLever()
    {   // on the door: lugs carrying the bell crank pivot pin (welded to the door's rear face above the latch housing), torsion return spring
        double t = V("A_lever_plate_t"), zi = V("A_latch_w") / 4 + 10 + t, sd = V("A_lever_pin_dia"); var P = LeverPivot();
        double sP = LeverS(), nP = DipBot() - 45 + V("A_lever_l2"), sDoor = D4 - V("A_door_t");
        var lug = SidePoly(Hnd(sP - 60, nP - 60), Hnd(sDoor, nP - 60), Hnd(sDoor, nP + 60), Hnd(sP - 60, nP + 60));
        Side("Door_lever_lug_1", new List<List<Seg>> { lug }, zi, zi + 30, false); Side("Door_lever_lug_2", new List<List<Seg>> { lug }, -zi - 30, -zi, false);
        Cyl("Door_lever_pin", new[] { P[0], P[1], -zi - 50 }, new[] { P[0], P[1], zi + 50 }, sd);
        Side("Latch_return_spring", new List<List<Seg>> { SideCircle(P[0], P[1], sd / 2 + 30), SideCircle(P[0], P[1], sd / 2) }, -(zi - t - 10), zi - t - 10, false);
        Show("v04: bell crank lugs and pivot pin on the door; torsion return spring (pushes the latch bar back into its catch)");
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

    // ================= front-end working ranges (user request 2026-12-01: fit the front end to the six OEM spec ranges) =================
    // Same formulas as the model. The handle angle q3 and the crowd d4 run between their limits; before v05 these were fixed at
    // -45..+25 deg and 4200..8800 mm (M1 estimates), and those stay the defaults.
    static double QLo() { return Vd("A_q3_min", -45); }
    static double QHi() { return Vd("A_q3_max", 25); }
    static double DLo() { return Vd("A_d4_min", 4200); }
    static double DHi() { return Vd("A_d4_max", 8800); }
    static double[] TipAt(double qdeg, double d4) { return AtPose(qdeg * Math.PI / 180, d4, TipLocal()); }
    // the point the dumping radius is measured to (the spec sheet does not say): A_dump_r_point = 0 (default) the centre of the dipper's
    // rear opening, where the load leaves it; 1 the lower edge of the open door
    static double[] OpeningAt(double qdeg, double d4)
    {
        if (Vd("A_dump_r_point", 0) == 1) return DoorEdgeAt(qdeg, d4);
        return AtPose(qdeg * Math.PI / 180, d4, PitchLoc(P2(0, (DipBot() + DoorTop()) / 2)));
    }
    static double[] DoorEdgeAt(double qdeg, double d4)
    {   // lower edge of the door opened A_door_open (its hinge under the header): the dumping height is measured to it
        double ao = -V("A_door_open") * Math.PI / 180, hx = -20, hy = DoorTop(), ex = -V("A_door_t") - hx, ey = DipBot() - hy;
        return AtPose(qdeg * Math.PI / 180, d4, PitchLoc(P2(hx + ex * Math.Cos(ao) - ey * Math.Sin(ao), hy + ex * Math.Sin(ao) + ey * Math.Cos(ao))));
    }
    static double RopeRun(double qdeg, double d4)
    {   // straight hoist rope run from the equalizer pin to its sheave tangent point (negative: the equalizer would be inside the sheave)
        double q = qdeg * Math.PI / 180; double[] E, T;
        if (BailFree()) { var P = AtPose(q, d4, PitchLoc(D5Bail(0, 0))); if (Math.Sqrt(Math.Pow(P[0] - SHV[0], 2) + Math.Pow(P[1] - SHV[1], 2)) <= RopeR() + 1) return -1; var bl = BailLine(P); T = bl[0]; E = bl[1]; }
        else { E = AtPose(q, d4, BailLocal()); double dE = Math.Sqrt(Math.Pow(E[0] - SHV[0], 2) + Math.Pow(E[1] - SHV[1], 2)); if (dE <= RopeR() + 1) return dE - RopeR() - 1; T = Tangent(E); }
        return Math.Sqrt(Math.Pow(T[0] - E[0], 2) + Math.Pow(T[1] - E[1], 2));
    }
    static double GoldenMax(Func<double, double> f, double a, double b, out double fBest)
    {   // largest value of a function with one peak on [a, b] (the peak may be at an end): golden-section search, then the ends compared
        double a0 = a, b0 = b, g = (Math.Sqrt(5) - 1) / 2, c = b - g * (b - a), d = a + g * (b - a), fc = f(c), fd = f(d);
        for (int i = 0; i < 45; i++)   // the bracket shrinks to 4e-10 of its width
        {
            if (fc > fd) { b = d; d = c; fd = fc; c = b - g * (b - a); fc = f(c); }
            else { a = c; c = d; fc = fd; d = a + g * (b - a); fd = f(d); }
        }
        double xb = (a + b) / 2; fBest = f(xb);
        double fa0 = f(a0), fb0 = f(b0);
        if (fa0 > fBest) { xb = a0; fBest = fa0; }
        if (fb0 > fBest) { xb = b0; fBest = fb0; }
        return xb;
    }
    public class Ranges
    {   // mm and deg; the six OEM ranges, the dig depth, the poses they occur at, and two physical checks
        public double Rdig, Hcut, Rfloor, Rdump, Hdump, RdumpAtH, Depth;
        public double qRdig, qHcut, dHcut, qRfloor, qRdump, qHdump, dHdump, qDepth;
        public double RopeRunMin, dRopeRunMin, HandleInSaddle, FloorShort;
    }
    static Ranges WorkingRanges()
    {
        var r = new Ranges(); double lo = QLo(), hi = QHi(), d0 = DLo(), d1 = DHi(), f;
        // maximum digging radius: farthest tooth tip (full crowd: the tip moves out as the handle extends)
        r.qRdig = GoldenMax(q => TipAt(q, d1)[0], lo, hi, out f); r.Rdig = f;
        // maximum height of cut: highest tooth tip, at either crowd end
        double fa, fb, qa = GoldenMax(q => TipAt(q, d1)[1], lo, hi, out fa), qb = GoldenMax(q => TipAt(q, d0)[1], lo, hi, out fb);
        if (fa >= fb) { r.Hcut = fa; r.qHcut = qa; r.dHcut = d1; } else { r.Hcut = fb; r.qHcut = qb; r.dHcut = d0; }
        // floor-level radius: the tooth tip on the floor (up = 0) at full crowd, within the handle's lower limit. If the tip cannot reach
        // the floor there, FloorShort is how far above the floor it stays (the fit penalises it) and the radius is taken at the limit
        r.FloorShort = Math.Max(0, TipAt(lo, d1)[1]);
        double a = lo, b = Math.Min(hi, 0); for (int k = 0; k < 80; k++) { double m = (a + b) / 2; if (TipAt(m, d1)[1] > 0) b = m; else a = m; }
        r.qRfloor = a; r.Rfloor = TipAt(a, d1)[0];
        // dig depth below the floor: lowest tooth tip
        r.qDepth = GoldenMax(q => -TipAt(q, d1)[1], lo, hi, out f); r.Depth = f;
        r.Hdump = r.Rdump = r.RdumpAtH = r.RopeRunMin = r.HandleInSaddle = double.NaN;
        if (Has("A_door_open") && Has("A_door_t"))
        {   // maximum dumping height (door open): highest lower edge of the open door over the range (crowd outside, handle angle inside)
            r.dHdump = GoldenMax(dd => { double fq; GoldenMax(q => DoorEdgeAt(q, dd)[1], lo, hi, out fq); return fq; }, d0, d1, out f);
            r.qHdump = GoldenMax(q => DoorEdgeAt(q, r.dHdump)[1], lo, hi, out f); r.Hdump = f;
            r.RdumpAtH = OpeningAt(r.qHdump, r.dHdump)[0];
            // maximum dumping radius: farthest centre of the rear opening (full crowd)
            r.qRdump = GoldenMax(q => OpeningAt(q, d1)[0], lo, hi, out f); r.Rdump = f;
        }
        if (!RangesOnly) try
        {   // checks: the rope run left at the highest handle angle (two-blocking), and the handle legs' rear end behind the saddle at full crowd
            r.RopeRunMin = double.MaxValue;
            for (int i = 0; i <= 46; i++) { double dd = d0 + (d1 - d0) * i / 46, run = RopeRun(hi, dd); if (run < r.RopeRunMin) { r.RopeRunMin = run; r.dRopeRunMin = dd; } }
        }
        catch (Exception) { r.RopeRunMin = double.NaN; }   // older parameter sets without the bail values
        if (Has("A_saddle_len")) r.HandleInSaddle = V("V_handle_len") - d1 - V("A_saddle_len") / 2;
        return r;
    }
    public static bool RangesOnly = false;   // the fit's inner loop skips the rope check (it is run once on the fitted values)
    // for the front-end fit (fit/fit_front_end.ps1): the working ranges for a parameter set, no SolidWorks needed
    // the dig pass rows {tip x, tip y, handle angle deg, crowd d4, hoist rope, time s} for a parameter set (pre-build check of v05)
    public static List<double[]> DigPlanRows(Dictionary<string, double> prm) { P = prm; Geometry(0); return DigPlan(); }
    public static double[] FrontEndRanges(Dictionary<string, double> prm)
    {
        P = prm; Geometry(0); var r = WorkingRanges();
        return new[] { r.Rdig, r.Hcut, r.Rfloor, r.Rdump, r.Hdump, r.RdumpAtH, r.Depth, r.qRdig, r.qHcut, r.dHcut, r.qRfloor, r.qRdump, r.qHdump, r.dHdump, r.qDepth,
            r.RopeRunMin, r.dRopeRunMin, r.HandleInSaddle, O3[0], O3[1], HOFF, DETAIL >= 2 ? BoomH(V("A_shipper_along")) : double.NaN, DipPitch() * 180 / Math.PI, r.FloorShort };
    }

    // tooth-tip position for a pose (same formulas as the model)
    static double[] Tip(double qdeg, double d4)
    {
        var tl = TipLocal(); double q = qdeg * Math.PI / 180, s = d4 + tl[0], n = tl[1] + HOFF;   // v04 G_dipper5: the pitched dipper's tip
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
        O3 = Boom(V("A_shipper_along"), Vd("A_shipper_n", 0));   // shipper shaft: along the boom, and off its centre line (+ = up from it; 0 before v05)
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
        if (BoomJoint())
        {   // v04 boom joint: a slot through the deck plate under each boom foot eye, between its two clevis lugs
            var ez = BjEyeZ(); double m = V("A_bj_slot_margin"), re = V("A_bj_eye_r"), g = V("A_bj_lug_gap");
            deck.Add(PlanRect(FOOT[0] - re - m, FOOT[0] + re + m, ez[0] - g, ez[1] + g)); deck.Add(PlanRect(FOOT[0] - re - m, FOOT[0] + re + m, -ez[1] - g, -ez[0] + g));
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
        var eyf = (Feature)doc.FeatureByPositionReverse(0); eyf.Name = "Eye_point";
        doc.ClearSelection2(true); eyf.Select2(false, 0); doc.BlankSketch(); doc.ClearSelection2(true);   // reference point only: hidden so it does not show in the assemblies
        Show("Eye_point (operator eye, V_eye_up)");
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
        if (BoomJoint()) StageBoomBox(sEnd);   // v04: hollow box girder with a forked foot (eyes merged into the boom), pins and clevis lugs
        else
        {
            Side("Boom_main", new List<List<Seg>> { SidePoly(Boom(0, h0), Boom(sn, h1), Boom(sEnd, h2), Boom(sEnd, -h2), Boom(sn, -h1), Boom(0, -h0)) },
                -V("A_boom_wid") / 2, V("A_boom_wid") / 2, false); Show("Boom (main body)");
        }
        var cheek = SidePoly(Boom(sEnd - 50, h2), Boom(V("V_boom_len") + V("A_cheek_overrun"), h2), Boom(V("V_boom_len") + V("A_cheek_overrun"), -h2), Boom(sEnd - 50, -h2));
        Side("Boom_cheek_L", new List<List<Seg>> { cheek }, V("A_cheek_lat_in"), V("A_boom_wid") / 2, true);
        Side("Boom", new List<List<Seg>> { cheek }, -V("A_boom_wid") / 2, -V("A_cheek_lat_in"), true);   // last merge carries the final name
        Show("Boom point cheek plates (merged into Boom)");
        if (!BoomJoint()) { Cyl("Boom_foot_pin", new double[] { FOOT[0], FOOT[1], -V("A_footpin_half") }, new double[] { FOOT[0], FOOT[1], V("A_footpin_half") }, V("A_footpin_dia")); Show("Boom_foot_pin"); }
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
        if (RopeSingle()) bl = new double[0];   // v04 single rope: the back falls are part of each rope body (rope part)
        for (int i = 0; i < bl.Length; i++)
            Cyl(bl.Length == 2 ? (bl[i] > 0 ? "Hoist_backfall_L" : "Hoist_backfall_R") : "Hoist_backfall_" + (i + 1),
                new double[] { Tt[0], Tt[1], bl[i] }, new double[] { D[0], D[1], bl[i] }, V("A_hoist_rope_dia"));
        Show(Drives() ? "Hoist rope back falls from the drum through the roof to the sheaves" : "Hoist rope back falls to the drum");
    }

    // ---------- v04 boom foot joint (switch G_boom_joint; user review 2026-11-30: the boom-to-revolving-frame joint is a key element in the
    // stress analysis). The boom is a hollow box girder; its foot forks into one eye plate per side (under each web), and each eye is pinned
    // in double shear between an inner and an outer clevis lug welded into the revolving frame. Load path: boom webs -> eye -> pin (two
    // shear planes) -> clevis lugs -> revolving frame. The deck plate is slotted where the eyes reach below its top.
    static bool BoomJoint() { return DETAIL >= 3 && Has("G_boom_joint") && V("G_boom_joint") > 0; }
    static double[] BjEyeZ() { double bw = V("A_boom_wid") / 2; return new[] { bw - V("A_bj_eye_t"), bw }; }   // foot eye lateral span on the +Z side
    static void StageBoomBox(double sEnd)
    {
        double bw = V("A_boom_wid") / 2, tf = V("A_bj_flange_t"), tw = V("A_bj_web_t"), s0 = V("A_bj_box_s0"), sn = V("A_boom_neck_len");
        var outer = SidePoly(Boom(s0, BoomH(s0)), Boom(sn, BoomH(sn)), Boom(sEnd, BoomH(sEnd)), Boom(sEnd, -BoomH(sEnd)), Boom(sn, -BoomH(sn)), Boom(s0, -BoomH(s0)));
        var inner = SidePoly(Boom(s0 + tf, BoomH(s0 + tf) - tf), Boom(sn, BoomH(sn) - tf), Boom(sEnd - tf, BoomH(sEnd - tf) - tf), Boom(sEnd - tf, -BoomH(sEnd - tf) + tf),
            Boom(sn, -BoomH(sn) + tf), Boom(s0 + tf, -BoomH(s0 + tf) + tf));
        // flanges and end plates as one ring section across the width, then the two webs (merged)
        Side("Boom_flanges", new List<List<Seg>> { outer, inner }, -bw, bw, false);
        Side("Boom_web_L", new List<List<Seg>> { outer }, bw - tw, bw, true);
        Side("Boom_main", new List<List<Seg>> { outer }, -bw, -bw + tw, true);
        // internal diaphragms (none near the shipper shaft, where the bearing housings stiffen the webs)
        double td = V("A_bj_diaphragm_t"), sh = V("A_shipper_along"); int nd = 0;
        for (double s = s0 + V("A_bj_diaphragm_pitch"); s < sEnd - 500; s += V("A_bj_diaphragm_pitch"))
        {
            if (Math.Abs(s - sh) < 800) continue;
            Side("Boom_diaphragm_" + (++nd), new List<List<Seg>> { SidePoly(Boom(s, BoomH(s) - tf), Boom(s + td, BoomH(s + td) - tf), Boom(s + td, -BoomH(s + td) + tf), Boom(s, -BoomH(s) + tf)) },
                -bw + tw, bw - tw, true);
        }
        Show(string.Format("v04 boom: hollow box girder ({0} mm flanges, {1} mm webs, end plates, {2} diaphragms)", tf, tw, nd));
        // forked foot: one eye plate per side, round the pin at the back and welded into the box end
        double re = V("A_bj_eye_r"), se = V("A_bj_eye_len"); var ez = BjEyeZ();
        var eye = new List<Seg> { new Seg(SideM(Boom(0, -re)), SideM(Boom(0, re)), SideM(Boom(-re, 0))), new Seg(SideM(Boom(0, re)), SideM(Boom(s0, BoomH(s0))), null),
            new Seg(SideM(Boom(s0, BoomH(s0))), SideM(Boom(se, BoomH(se))), null), new Seg(SideM(Boom(se, BoomH(se))), SideM(Boom(se, -BoomH(se))), null),
            new Seg(SideM(Boom(se, -BoomH(se))), SideM(Boom(s0, -BoomH(s0))), null), new Seg(SideM(Boom(s0, -BoomH(s0))), SideM(Boom(0, -re)), null) };
        Side("Boom_foot_eye_L", new List<List<Seg>> { eye }, ez[0], ez[1], true);
        Side("Boom_foot_eye_R", new List<List<Seg>> { eye }, -ez[1], -ez[0], true);
        // shipper shaft bearing housings inside the box, on each web (welded to it)
        double br = V("A_bj_brg_dia"), bl = V("A_bj_brg_len");
        Cyl("Bearing_shipper_L", new[] { O3[0], O3[1], bw - tw - bl }, new[] { O3[0], O3[1], bw - tw + 10 }, br);
        Cyl("Bearing_shipper_R", new[] { O3[0], O3[1], -bw + tw - 10 }, new[] { O3[0], O3[1], -bw + tw + bl }, br);
        // clevis lugs (inner and outer per eye) welded into the revolving frame, rounded over the pin; one pin per side through lug, eye, lug
        double lt = V("A_bj_lug_t"), lg = V("A_bj_lug_gap"), lx = V("A_bj_lug_half"), lb = V("A_deck_top") - V("A_bj_lug_embed");
        var lug = new List<List<Seg>> { new List<Seg> { new Seg(SideM(P2(FOOT[0] - lx, lb)), SideM(P2(FOOT[0] + lx, lb)), null), new Seg(SideM(P2(FOOT[0] + lx, lb)), SideM(P2(FOOT[0] + lx, FOOT[1])), null),
            new Seg(SideM(P2(FOOT[0] + lx, FOOT[1])), SideM(P2(FOOT[0] - lx, FOOT[1])), SideM(P2(FOOT[0], FOOT[1] + lx))), new Seg(SideM(P2(FOOT[0] - lx, FOOT[1])), SideM(P2(FOOT[0] - lx, lb)), null) } };
        double zi0 = ez[0] - lg - lt, zi1 = ez[0] - lg, zo0 = ez[1] + lg, zo1 = ez[1] + lg + lt;
        Side("Boom_foot_lug_L_in", lug, zi0, zi1, false); Side("Boom_foot_lug_L_out", lug, zo0, zo1, false);
        Side("Boom_foot_lug_R_in", lug, -zi1, -zi0, false); Side("Boom_foot_lug_R_out", lug, -zo1, -zo0, false);
        Cyl("Boom_foot_pin_L", new[] { FOOT[0], FOOT[1], zi0 }, new[] { FOOT[0], FOOT[1], zo1 }, V("A_footpin_dia"));
        Cyl("Boom_foot_pin_R", new[] { FOOT[0], FOOT[1], -zo1 }, new[] { FOOT[0], FOOT[1], -zi0 }, V("A_footpin_dia"));
        Show("v04 boom foot: forked eyes, each pinned in double shear between two clevis lugs welded into the revolving frame; shipper bearings inside the webs");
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

    // ---------- v04 shaped dipper (switch G_dipper5; user review 2026-11-30: box dipper, door over only part of the back, handle and dipper
    // one rigid piece). The dipper hangs below the handle: a header across the top of its back carries the handle-to-dipper lugs and the
    // door hinge, the door closes the whole rear opening, the floor bends up at a rounded heel and slopes up to the lip, the front is raked
    // and its top corner rounded. Geometry is written in the dipper part frame (the handle frame at the reference pose, dipper not yet
    // pitched); local (x, n) has x from the back plane (s = D4). The assembly turns the dipper about the handle pins by DipPitch(), which
    // keeps the tooth tip at the M1 tooth height; two pitch braces (their own part) hold that angle.
    static bool Dipper5() { return DETAIL >= 3 && Has("G_dipper5") && V("G_dipper5") > 0; }
    static double DipBot() { return Dipper5() ? V("A_d5_n_heel") : V("A_dip_n_bot"); }                       // floor underside at the back plane (door bottom)
    static double DoorTop() { return Dipper5() ? V("A_d5_hdr_top") - V("A_d5_hdr_h") : V("A_door_top"); }   // top of the rear opening (hinge line)
    static double[] D5(double[] l) { return Hnd(D4 + l[0], l[1]); }                                         // local (x, n) -> machine (fwd, up)
    static Seg D5L(double[] a, double[] b) { return new Seg(SideM(D5(a)), SideM(D5(b)), null); }
    static Seg D5A(double[] a, double[] b, double[] m) { return new Seg(SideM(D5(a)), SideM(D5(b)), SideM(D5(m))); }
    static List<Seg> D5Poly(params double[][] pts) { var L = new List<Seg>(); for (int i = 0; i < pts.Length; i++) L.Add(D5L(pts[i], pts[(i + 1) % pts.Length])); return L; }
    static double D5Ang() { return V("A_d5_floor_ang") * Math.PI / 180; }
    static double[] D5HeelC() { return P2(V("A_d5_heel_flat"), V("A_d5_n_heel") + V("A_d5_heel_r")); }      // heel bend centre
    static double[] D5Arc(double r, double ang) { var c = D5HeelC(); return P2(c[0] + r * Math.Sin(ang), c[1] - r * Math.Cos(ang)); }   // on a heel bend circle, ang from its bottom
    static double[] D5Lip()
    {   // lip edge: the front end of the floor underside
        double a = D5Ang(), L = V("A_d5_len"); var p = D5Arc(V("A_d5_heel_r"), a);
        return P2(L, p[1] + (L - p[0]) * Math.Tan(a));
    }
    static double[] LipL(double a, double b)   // lip frame: a along the floor (forward), b normal to it (into the dipper), origin at the lip edge
    {
        double al = D5Ang(); var o = D5Lip(); return P2(o[0] + a * Math.Cos(al) - b * Math.Sin(al), o[1] + a * Math.Sin(al) + b * Math.Cos(al));
    }
    static double[][] D5TopFront()
    {   // rounded top-front corner between the top plate (from the header front) and the raked front edge (down to the lip): {T1 on the top line, T2 on the front edge, centre}
        double[] Hf = P2(V("A_d5_hdr_len"), V("A_d5_hdr_top")), Q = P2(V("A_d5_len") - V("A_d5_rake"), V("A_d5_tf_n")), R = D5Lip(); double r = V("A_d5_tf_r");
        double ux = Hf[0] - Q[0], uy = Hf[1] - Q[1], ul = Math.Sqrt(ux * ux + uy * uy), vx = R[0] - Q[0], vy = R[1] - Q[1], vl = Math.Sqrt(vx * vx + vy * vy);
        ux /= ul; uy /= ul; vx /= vl; vy /= vl;
        double ang = Math.Acos(ux * vx + uy * vy), d = r / Math.Tan(ang / 2), bx = ux + vx, by = uy + vy, bl = Math.Sqrt(bx * bx + by * by), k = r / Math.Sin(ang / 2);
        return new[] { P2(Q[0] + ux * d, Q[1] + uy * d), P2(Q[0] + vx * d, Q[1] + vy * d), P2(Q[0] + bx / bl * k, Q[1] + by / bl * k) };
    }
    static double[] D5Toward(double[] c, double[] p, double r) { double dx = p[0] - c[0], dy = p[1] - c[1], l = Math.Sqrt(dx * dx + dy * dy); return P2(c[0] + dx / l * r, c[1] + dy / l * r); }
    static double[] D5Mid(double[] c, double[] a, double[] b, double r) { return D5Toward(c, P2((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), r); }   // midpoint of an arc under 180 deg
    static double[] D5TopDir() { var t = D5TopFront(); double dx = t[0][0] - V("A_d5_hdr_len"), dy = t[0][1] - V("A_d5_hdr_top"), l = Math.Sqrt(dx * dx + dy * dy); return P2(dx / l, dy / l); }
    static double[] D5TopIn() { var d = D5TopDir(); return P2(d[1], -d[0]); }   // unit normal from the top plate into the dipper
    static double DipPitch()
    {   // rad, nose-up turn of the dipper about the handle pins that puts the tooth tip at the M1 tooth height (A_dip_n_bot + A_tooth_ht/2)
        if (!Dipper5()) return 0;
        // v05: A_tip_n sets the tooth tip height in the handle frame directly (the braces' length sets the pitch); default the M1 height
        var t = LipL(V("A_tooth_len"), D5TipB()); double px = t[0] + V("A_hpin_s"), py = t[1], target = Has("A_tip_n") ? V("A_tip_n") : V("A_dip_n_bot") + V("A_tooth_ht") / 2;
        return Math.Asin(target / Math.Sqrt(px * px + py * py)) - Math.Atan2(py, px);
    }
    static double[] PitchLoc(double[] l)   // a local point once the dipper is pitched (turned about the handle pins)
    {
        double f = DipPitch(), c = Math.Cos(f), s = Math.Sin(f), x = l[0] + V("A_hpin_s"), y = l[1];
        return P2(-V("A_hpin_s") + x * c - y * s, x * s + y * c);
    }
    static double[] TipLocal()   // tooth tip in the handle frame: {s - d4, n} (HOFF not included)
    {
        if (!Dipper5()) return P2(V("A_dip_len") + V("A_tooth_len"), V("A_dip_n_bot") + V("A_tooth_ht") / 2);
        return PitchLoc(LipL(V("A_tooth_len"), D5TipB()));
    }
    // tooth tip height above the floor underside line (lip frame). v04 dig motion: flat-bottomed points (A_d5_tip_b), so the lip and the
    // adapters stay above the cut; before: a symmetric wedge with its tip at A_tooth_ht/2
    static double D5TipB() { return Has("A_d5_tip_b") ? V("A_d5_tip_b") : V("A_tooth_ht") / 2; }
    static double[] D5Bail(double u, double w)
    {   // bail frame: origin at the side pins (on the side walls); w along the arms, which stand along the handle normal once pitched
        double f = DipPitch(); return P2(V("A_d5_bail_x") + u * Math.Cos(f) + w * Math.Sin(f), V("A_d5_bail_n") - u * Math.Sin(f) + w * Math.Cos(f));
    }
    static double[] D5Brace1()   // pitch brace dipper-end pin (local, before pitching): on lugs above the top plate
    {
        double f = V("A_d5_brace_f"), hl = V("A_d5_hdr_len"), ht = V("A_d5_hdr_top"), h = V("A_d5_blug_h"); var T1 = D5TopFront()[0]; var nin = D5TopIn();
        return P2(hl + (T1[0] - hl) * f - nin[0] * h, ht + (T1[1] - ht) * f - nin[1] * h);
    }
    static double[] D5Brace0() { return P2(-V("A_brace_s_handle"), V("A_leg_dep") / 2 + V("A_d5_blug_h")); }   // pitch brace handle-end pin (local), on lugs on the leg top
    static double[] BailRef()   // equalizer pin (hoist rope anchor) at the reference pose, machine coordinates (pitched dipper)
    {
        if (!Dipper5()) return Hnd(D4 + V("A_bail_s_off"), V("A_bail_n"));
        if (BailFree()) return BailLine(D5(PitchLoc(D5Bail(0, 0))))[1];   // free bail at the reference pose: in line with the rope
        return D5(PitchLoc(D5Bail(0, V("A_d5_bail_eq_d"))));
    }
    static double D5OuterArea()
    {   // side-plate profile area (mm2), arcs walked in small steps; the cavity check takes this times the width, less the shell volume
        double dw2 = V("A_d5_n_heel"), al = D5Ang(), rH = V("A_d5_heel_r"); var tf = D5TopFront(); var pts = new List<double[]> { P2(0, dw2) };
        for (int i = 0; i <= 40; i++) pts.Add(D5Arc(rH, al * i / 40));
        pts.Add(D5Lip());
        double a2 = Math.Atan2(tf[1][1] - tf[2][1], tf[1][0] - tf[2][0]), a1 = Math.Atan2(tf[0][1] - tf[2][1], tf[0][0] - tf[2][0]), da = a1 - a2;
        while (da > Math.PI) da -= 2 * Math.PI; while (da < -Math.PI) da += 2 * Math.PI;
        for (int i = 0; i <= 60; i++) { double a = a2 + da * i / 60; pts.Add(P2(tf[2][0] + V("A_d5_tf_r") * Math.Cos(a), tf[2][1] + V("A_d5_tf_r") * Math.Sin(a))); }
        pts.Add(P2(V("A_d5_hdr_len"), V("A_d5_hdr_top"))); pts.Add(P2(0, V("A_d5_hdr_top")));
        double s = 0; for (int i = 0; i < pts.Count; i++) { var p = pts[i]; var q = pts[(i + 1) % pts.Count]; s += p[0] * q[1] - q[0] * p[1]; }
        return Math.Abs(s) / 2;
    }
    static void StageDipper5()
    {
        double W = V("A_dip_wid") / 2, dw = V("A_dip_wall"), al = D5Ang(), nH = V("A_d5_n_heel"), hf = V("A_d5_heel_flat"), rH = V("A_d5_heel_r");
        double hTop = V("A_d5_hdr_top"), nTB = DoorTop(), hl = V("A_d5_hdr_len"), rT = V("A_d5_tf_r");
        WD = W; NBOT = nH; NTOP = V("A_d5_tf_n");
        var P1 = P2(hf, nH); var Pa = D5Arc(rH, al); var Pm = D5Arc(rH, al / 2); var Lp = D5Lip();
        var P1i = P2(hf, nH + dw); var Pai = D5Arc(rH - dw, al); var Pmi = D5Arc(rH - dw, al / 2); var Lpi = LipL(0, dw);
        var tf = D5TopFront(); var T1 = tf[0]; var T2 = tf[1]; var Ct = tf[2]; var Tm = D5Mid(Ct, T1, T2, rT);
        var T1i = D5Toward(Ct, T1, rT - dw); var T2i = D5Toward(Ct, T2, rT - dw); var Tmi = D5Mid(Ct, T1, T2, rT - dw);
        var Hf = P2(hl, hTop); var dd = D5TopDir(); var nin = D5TopIn();
        var Hb = P2(hl - 150, hTop - 150 * dd[1] / dd[0]); var Hbi = P2(Hb[0] + nin[0] * dw, Hb[1] + nin[1] * dw);   // the top plate starts inside the header (welded)
        // floor (flat heel, heel bend, sloped floor to the lip), top plate (round the top-front corner), header; side plates over the whole profile merge them
        Side("Dipper_floor", new List<List<Seg>> { new List<Seg> { D5L(P2(0, nH), P1), D5A(P1, Pa, Pm), D5L(Pa, Lp), D5L(Lp, Lpi), D5L(Lpi, Pai), D5A(Pai, P1i, Pmi), D5L(P1i, P2(0, nH + dw)), D5L(P2(0, nH + dw), P2(0, nH)) } }, -W, W, false);
        Side("Dipper_top", new List<List<Seg>> { new List<Seg> { D5L(Hb, T1), D5A(T1, T2, Tm), D5L(T2, T2i), D5A(T2i, T1i, Tmi), D5L(T1i, Hbi), D5L(Hbi, Hb) } }, -W, W, false);
        Side("Dipper_header", new List<List<Seg>> { D5Poly(P2(0, nTB), P2(hl, nTB), P2(hl, hTop), P2(0, hTop)) }, -W, W, false);
        var prof = new List<List<Seg>> { new List<Seg> { D5L(P2(0, nH), P1), D5A(P1, Pa, Pm), D5L(Pa, Lp), D5L(Lp, T2), D5A(T2, T1, Tm), D5L(T1, Hf), D5L(Hf, P2(0, hTop)), D5L(P2(0, hTop), P2(0, nH)) } };
        Side("Dipper_side_L", prof, W - dw, W, true);
        Side("Dipper", prof, -W, -W + dw, true);
        Show(string.Format("v04 shaped dipper: rounded heel, sloped floor, raked front with a rounded top corner, header over a {0:0} mm high rear opening", nTB - nH));
        // v04 dig motion: flat-bottomed wear parts. The lip underside tapers up to the edge, the adapter nose tapers to meet the point, and the
        // point's underside runs nearly flat to its tip, so behind the tip nothing hangs more than ~10 deg below the tooth line (cutting clearance)
        double ll = V("A_lip_len"), le = Has("A_d5_lip_edge_lo") ? V("A_d5_lip_edge_lo") : -V("A_lip_t");
        Side("Dipper_lip", new List<List<Seg>> { D5Poly(LipL(-ll, 0), LipL(0, 0), LipL(0, le), LipL(-ll, le * 0.5)) }, -W, W, false);
        NT = (int)V("A_teeth_n"); double pitch = 2 * W / NT, aw = V("A_adapter_w") / 2, tw = V("A_tooth_wid") / 2;
        double ab = V("A_adapter_back"), af = V("A_adapter_fwd"), tl = V("A_tooth_len"), tb = D5TipB(), an = Has("A_d5_adapter_nose_lo") ? V("A_d5_adapter_nose_lo") : V("A_adapter_n_lo");
        double pb = Has("A_d5_tooth_pin_b") ? V("A_d5_tooth_pin_b") : V("A_tooth_ht") / 2;
        for (int i = 0; i < NT; i++)
        {
            double cz = -W + pitch / 2 + i * pitch; string id = "_" + (i + 1);
            Side("Adapter" + id, new List<List<Seg>> { D5Poly(LipL(-ab, V("A_adapter_n_lo")), LipL(af, an), LipL(af, V("A_adapter_n_hi")), LipL(-ab, V("A_adapter_n_hi"))) }, cz - aw, cz + aw, false);
            Side("Tooth" + id, new List<List<Seg>> { D5Poly(LipL(af, V("A_tooth_base_lo")), LipL(tl, tb), LipL(af, V("A_tooth_base_hi"))) }, cz - tw, cz + tw, false);
            var pc = D5(LipL(af + 50, pb));
            Cyl("Tooth_pin" + id, new double[] { pc[0], pc[1], cz - tw }, new double[] { pc[0], pc[1], cz + tw }, V("A_tooth_pin_dia"));
        }
        double lsb = V("A_lip_shroud_back"), lsf = V("A_lip_shroud_fwd"), lsl = V("A_lip_shroud_n_lo"), lsh = V("A_lip_shroud_n_hi"), lg = V("A_lip_shroud_gap");
        for (int i = 0; i < NT - 1; i++)
        {
            double za = -W + pitch / 2 + i * pitch + aw + lg, zb = -W + pitch / 2 + (i + 1) * pitch - aw - lg;
            Side("Lip_shroud_" + (i + 1), new List<List<Seg>> { D5Poly(LipL(-lsb, lsl), LipL(lsf, lsl + 60), LipL(lsf, lsh - 60), LipL(-lsb, lsh)) }, za, zb, false);
        }
        double shl = V("A_shroud_len"), shw = V("A_shroud_w");
        var shroud = new List<List<Seg>> { D5Poly(LipL(0, 0), LipL(shl, 100), LipL(0, 400)) };
        Side("Shroud_L", shroud, W - shw, W, false); Side("Shroud_R", shroud, -W, -W + shw, false);
        Show(NT + " teeth on the lip (adapters, points, retaining pins), lip shrouds and corner shrouds, along the floor slope");
        // door hinge pins and snubbers under the header's rear edge; the latch catch under the flat heel
        var hp = HingePt(); double hz0 = V("A_hinge_z0"), hz1 = V("A_hinge_z1"), sz0 = V("A_snubber_z0"), sz1 = V("A_snubber_z1");
        Cyl("Door_hinge_pin_L", new double[] { hp[0], hp[1], hz0 }, new double[] { hp[0], hp[1], hz1 }, V("A_hinge_dia"));
        Cyl("Door_hinge_pin_R", new double[] { hp[0], hp[1], -hz1 }, new double[] { hp[0], hp[1], -hz0 }, V("A_hinge_dia"));
        Cyl("Door_snubber_L", new double[] { hp[0], hp[1], sz0 }, new double[] { hp[0], hp[1], sz1 }, V("A_snubber_dia3"));
        Cyl("Door_snubber_R", new double[] { hp[0], hp[1], -sz1 }, new double[] { hp[0], hp[1], -sz0 }, V("A_snubber_dia3"));
        if (TripMech()) StageLatchKeeper();
        Show("Door hinge pins and snubbers at the header, latch catch under the heel");
        // handle-to-dipper lugs on the header top, either side of each handle leg end, and the pins through them
        double lg0 = V("A_leg_gap") / 2, lg1 = lg0 + V("A_leg_wid"), lt = V("A_dlug_t"), ln = V("A_dlug_n"), hps = V("A_hpin_s");
        var lug = new List<List<Seg>> { D5Poly(P2(-hps - ln, hTop), P2(V("A_d5_lug_front"), hTop), P2(-hps + ln, ln), P2(-hps - ln, ln)) };
        var hpn = Hnd(D4 - hps, 0);
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R";
            if (side > 0) { Side("Dipper_lug" + sfx + "_in", lug, lg0 - lt, lg0, false); Side("Dipper_lug" + sfx + "_out", lug, lg1, lg1 + lt, false); }
            else { Side("Dipper_lug" + sfx + "_in", lug, -lg0, -lg0 + lt, false); Side("Dipper_lug" + sfx + "_out", lug, -lg1 - lt, -lg1, false); }
            Cyl("Handle_pin" + sfx, new double[] { hpn[0], hpn[1], side * (lg0 - lt) }, new double[] { hpn[0], hpn[1], side * (lg1 + lt) }, V("A_hpin_dia"));
        }
        Show("Handle-to-dipper lugs on the header and their pins");
        // pitch brace lugs on the top plate (two plates either side of each brace eye, in line with the handle legs)
        double lc = lg0 + V("A_leg_wid") / 2, bt = V("A_d5_blug_t"), bh = V("A_d5_blug_half"), gap = V("A_brace_dia") / 2 + 10, hb = V("A_d5_blug_h");
        var B1 = D5Brace1(); var Bt = P2(B1[0] + nin[0] * hb, B1[1] + nin[1] * hb);
        var blug = new List<List<Seg>> { D5Poly(P2(Bt[0] - dd[0] * bh + nin[0] * 30, Bt[1] - dd[1] * bh + nin[1] * 30), P2(Bt[0] + dd[0] * bh + nin[0] * 30, Bt[1] + dd[1] * bh + nin[1] * 30),
            P2(B1[0] + dd[0] * 110 - nin[0] * 110, B1[1] + dd[1] * 110 - nin[1] * 110), P2(B1[0] - dd[0] * 110 - nin[0] * 110, B1[1] - dd[1] * 110 - nin[1] * 110)) };
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zc = side * lc;
            Side("Dipper_brace_lug" + sfx + "_1", blug, zc - gap - bt, zc - gap, false); Side("Dipper_brace_lug" + sfx + "_2", blug, zc + gap, zc + gap + bt, false);
        }
        Show("Pitch brace lugs on the dipper top plate");
        // bail: U-yoke on two side pins on the side walls, arms set along the handle normal once pitched; equalizer on the cross-bar
        double at = V("A_bail_arm_t"), g = V("A_bail_gap");
        if (!BailFree()) StageBail5(); else BAIL = BailRef();   // v04 free bail: its own part, turning on the side pins
        var bp = D5(D5Bail(0, 0));
        Cyl("Bail_pin_L", new double[] { bp[0], bp[1], W - dw - 20 }, new double[] { bp[0], bp[1], W + g + at + 30 }, V("A_bailpin_dia"));
        Cyl("Bail_pin_R", new double[] { bp[0], bp[1], -W - g - at - 30 }, new double[] { bp[0], bp[1], -W + dw + 20 }, V("A_bailpin_dia"));
        Show(string.Format("Bail side pins on the side walls; the dipper is pitched {0:0.0} deg nose-up in the assembly", DipPitch() * 180 / Math.PI));
    }
    static void StageBail5()
    {   // bail: U-yoke (arms and cross-bar, one body) on the side pins, equalizer on the bar with its pin (hoist rope anchor). Built in the dipper
        // part frame before pitching, with the arms along the handle normal once pitched; a free bail is turned about the pins by the assembly
        double W = V("A_dip_wid") / 2, aw2 = V("A_bail_arm_w") / 2, at = V("A_bail_arm_t"), g = V("A_bail_gap"), bd = V("A_d5_bail_bar_d"), bhh = V("A_bail_bar_h") / 2, eqd = V("A_d5_bail_eq_d");
        var arm = new List<List<Seg>> { D5Poly(D5Bail(-aw2, -200), D5Bail(aw2, -200), D5Bail(aw2, bd + bhh), D5Bail(-aw2, bd + bhh)) };
        Side("Bail_arm_L", arm, W + g, W + g + at, false); Side("Bail_arm_R", arm, -W - g - at, -W - g, false);
        Side("Bail", new List<List<Seg>> { D5Poly(D5Bail(-aw2, bd - bhh), D5Bail(aw2, bd - bhh), D5Bail(aw2, bd + bhh), D5Bail(-aw2, bd + bhh)) }, -W - g - at, W + g + at, true);
        double es = V("A_eq_s_half"), ew = V("A_equalizer_w") / 2;
        Side("Equalizer", new List<List<Seg>> { D5Poly(D5Bail(-es, bd + bhh - 10), D5Bail(es, bd + bhh - 10), D5Bail(es, eqd + 250), D5Bail(-es, eqd + 250)) }, -ew, ew, false);
        var eq = D5(D5Bail(0, eqd)); BAIL = BailRef();
        Cyl("Equalizer_pin", new double[] { eq[0], eq[1], -ew - 50 }, new double[] { eq[0], eq[1], ew + 50 }, V("A_eqpin_dia"));
        if (BailFree() && PinsBolts())
        {   // the equalizer pin's keeper plates travel with the bail
            double kt = V("A_keeper_t"), kbd = V("A_keeper_bolt_d"), off = 0.9 * kbd, ez = ew + 50, ex = V("A_keeper_eq_hx"), ey = V("A_keeper_eq_hy");
            var two = new[] { new[] { -(ex - off), 0.0 }, new[] { ex - off, 0.0 } };
            Keeper("equalizer_L", eq, ez, 1, ex, ey, kt, kbd, two); Keeper("equalizer_R", eq, -ez, -1, ex, ey, kt, kbd, two);
        }
        Show("Bail (U-yoke) and equalizer" + (BailFree() ? ", free to swing on the bail pins" : ""));
    }
    static void BailPart5()
    {
        StageBail5(); var bp = D5(D5Bail(0, 0));
        OffsetPlane("Bailpin_x", "Right Plane", bp[0]); OffsetPlane("Bailpin_y", "Top Plane", bp[1]); AxisFromPlanes("Bailpin_axis", "Bailpin_x", "Bailpin_y");
    }
    static void StageHandleBraceLugs()
    {   // v04 shaped dipper: pitch brace lugs on each handle leg top (two plates either side of the brace eye)
        double lc = V("A_leg_gap") / 2 + V("A_leg_wid") / 2, ld = V("A_leg_dep") / 2, bt = V("A_d5_blug_t"), bh = V("A_d5_blug_half"), gap = V("A_brace_dia") / 2 + 10;
        var b0 = D5Brace0();
        var lug = new List<List<Seg>> { D5Poly(P2(b0[0] - bh, ld - 30), P2(b0[0] + bh, ld - 30), P2(b0[0] + 110, b0[1] + 110), P2(b0[0] - 110, b0[1] + 110)) };
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zc = side * lc;
            Side("Handle_brace_lug" + sfx + "_1", lug, zc - gap - bt, zc - gap, false); Side("Handle_brace_lug" + sfx + "_2", lug, zc + gap, zc + gap + bt, false);
        }
        Show("v04: pitch brace lugs on the handle leg tops");
    }
    static void StageBraces5()
    {   // pitch braces (their own part, built at the dipper's pitch): bars with an adjuster sleeve (the brace length sets the pitch), end pins
        double lc = V("A_leg_gap") / 2 + V("A_leg_wid") / 2, bpl = V("A_bpin_len") / 2, al = V("A_d5_adj_len") / 2;
        var b0 = D5(D5Brace0()); var b1 = D5(PitchLoc(D5Brace1()));
        double dx = b1[0] - b0[0], dy = b1[1] - b0[1], L = Math.Sqrt(dx * dx + dy * dy), mx = (b0[0] + b1[0]) / 2, my = (b0[1] + b1[1]) / 2;
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double z = side * lc;
            Cyl("Pitch_brace" + sfx, new[] { b0[0], b0[1], z }, new[] { b1[0], b1[1], z }, V("A_brace_dia"));
            Cyl("Pitch_brace_adjuster" + sfx, new[] { mx - dx / L * al, my - dy / L * al, z }, new[] { mx + dx / L * al, my + dy / L * al, z }, V("A_d5_adj_dia"));
            Cyl("Brace_pin" + sfx + "_1", new[] { b0[0], b0[1], z - bpl }, new[] { b0[0], b0[1], z + bpl }, V("A_bpin_dia"));
            Cyl("Brace_pin" + sfx + "_2", new[] { b1[0], b1[1], z - bpl }, new[] { b1[0], b1[1], z + bpl }, V("A_bpin_dia"));
        }
        Show(string.Format("v04 pitch braces: {0:0} mm between pins, holding the dipper {1:0.0} deg nose-up", L, DipPitch() * 180 / Math.PI));
    }
    static void HandlePart5()
    {
        MOTION = true; StageHandle(); StageHandleBraceLugs();
        OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Crowd_ref", "Right Plane", O3[0] + D4);
        var hpn = Hnd(D4 - V("A_hpin_s"), 0); var b0 = D5(D5Brace0());
        OffsetPlane("Hpin_x", "Right Plane", hpn[0]); OffsetPlane("Hpin_y", "Top Plane", hpn[1]); AxisFromPlanes("Hpin_axis", "Hpin_x", "Hpin_y");
        OffsetPlane("Brace0_x", "Right Plane", b0[0]); OffsetPlane("Brace0_y", "Top Plane", b0[1]); AxisFromPlanes("Brace0_axis", "Brace0_x", "Brace0_y");
    }
    static void DipperPart5()
    {
        MOTION = true; var hp = HingePt();
        StageDipper5(); FrontPinsBolts();
        var hpn = Hnd(D4 - V("A_hpin_s"), 0); var b1 = D5(D5Brace1());
        OffsetPlane("Hpin_x", "Right Plane", hpn[0]); OffsetPlane("Hpin_y", "Top Plane", hpn[1]); AxisFromPlanes("Hpin_axis", "Hpin_x", "Hpin_y");
        OffsetPlane("Brace1_x", "Right Plane", b1[0]); OffsetPlane("Brace1_y", "Top Plane", b1[1]); AxisFromPlanes("Brace1_axis", "Brace1_x", "Brace1_y");
        OffsetPlane("Hinge_x", "Right Plane", hp[0]); OffsetPlane("Hinge_y", "Top Plane", hp[1]); AxisFromPlanes("Hinge_axis", "Hinge_x", "Hinge_y");
        if (BailFree()) { var bp = D5(D5Bail(0, 0)); OffsetPlane("Bailpin_x", "Right Plane", bp[0]); OffsetPlane("Bailpin_y", "Top Plane", bp[1]); AxisFromPlanes("Bailpin_axis", "Bailpin_x", "Bailpin_y"); }
        if (Joints() && TripMech()) OffsetPlane("Door_stop_ref", "Right Plane", O3[0] + D4 - 2000);   // door limit reference 2 m behind the back plane
    }
    static double[][] BraceEnds() { return new[] { D5(D5Brace0()), D5(PitchLoc(D5Brace1())) }; }   // brace end pins at the set pitch (handle frame, reference pose)
    static void StageBraceHalf5(bool rods)
    {   // adjustable pitch braces (G_brace_adjust): the rod (handle end) runs into the tube (dipper end) at the adjuster sleeve; lengthening or
        // shortening the brace turns the dipper about the handle pins. Rods: rod and handle-end pin; tubes: tube, adjuster sleeve and dipper-end pin
        double lc = V("A_leg_gap") / 2 + V("A_leg_wid") / 2, bpl = V("A_bpin_len") / 2, al = V("A_d5_adj_len") / 2; var e = BraceEnds(); var b0 = e[0]; var b1 = e[1];
        double dx = b1[0] - b0[0], dy = b1[1] - b0[1], L = Math.Sqrt(dx * dx + dy * dy), mx = (b0[0] + b1[0]) / 2, my = (b0[1] + b1[1]) / 2;
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double z = side * lc;
            if (rods)
            {
                Cyl("Pitch_brace_rod" + sfx, new[] { b0[0], b0[1], z }, new[] { mx, my, z }, 0.8 * V("A_brace_dia"));
                Cyl("Brace_pin" + sfx + "_1", new[] { b0[0], b0[1], z - bpl }, new[] { b0[0], b0[1], z + bpl }, V("A_bpin_dia"));
            }
            else
            {
                Cyl("Pitch_brace_tube" + sfx, new[] { mx, my, z }, new[] { b1[0], b1[1], z }, V("A_brace_dia"));
                Cyl("Pitch_brace_adjuster" + sfx, new[] { mx - dx / L * al, my - dy / L * al, z }, new[] { mx + dx / L * al, my + dy / L * al, z }, V("A_d5_adj_dia"));
                Cyl("Brace_pin" + sfx + "_2", new[] { b1[0], b1[1], z - bpl }, new[] { b1[0], b1[1], z + bpl }, V("A_bpin_dia"));
            }
        }
        Show(string.Format("v04 adjustable pitch braces ({0}): {1:0} mm between pins at {2:0.0} deg pitch", rods ? "rods, handle end" : "tubes and adjusters, dipper end", L, DipPitch() * 180 / Math.PI));
    }
    static void BraceRodsPart5() { StageBraceHalf5(true); var b0 = BraceEnds()[0]; OffsetPlane("Brace0_x", "Right Plane", b0[0]); OffsetPlane("Brace0_y", "Top Plane", b0[1]); AxisFromPlanes("Brace0_axis", "Brace0_x", "Brace0_y"); }
    static void BraceTubesPart5() { StageBraceHalf5(false); var b1 = BraceEnds()[1]; OffsetPlane("Brace1_x", "Right Plane", b1[0]); OffsetPlane("Brace1_y", "Top Plane", b1[1]); AxisFromPlanes("Brace1_axis", "Brace1_x", "Brace1_y"); }
    static void BracePart5()
    {
        StageBraces5(); var b0 = D5(D5Brace0()); var b1 = D5(PitchLoc(D5Brace1()));
        OffsetPlane("Brace0_x", "Right Plane", b0[0]); OffsetPlane("Brace0_y", "Top Plane", b0[1]); AxisFromPlanes("Brace0_axis", "Brace0_x", "Brace0_y");
        OffsetPlane("Brace1_x", "Right Plane", b1[0]); OffsetPlane("Brace1_y", "Top Plane", b1[1]); AxisFromPlanes("Brace1_axis", "Brace1_x", "Brace1_y");
    }

    // ---------- v04 dig and dump motion (switch G_dig; user 2026-11-30: "does the bucket have actual motion, coupled with the hoist ropes and
    // the handle, picking the material from the bank"; "the bottom plate opens and puts the material into the trucks"). The motion study is driven
    // by hoist rope length and crowd: each frame the handle angle is solved from the rope. A dig pass through a bank is planned at the spec hoist and
    // crowd speeds; the cut layer is removed as the teeth rise and a payload fills the dipper; the door is tripped open over a haul truck.
    static bool Dig() { return Dipper5() && Has("G_dig") && V("G_dig") > 0; }
    // user review 2026-11-30 (second): free bail, one rope per line, adjustable braces, coal pile
    static bool BailFree() { return Dipper5() && Has("G_bail_free") && V("G_bail_free") > 0; }
    static bool BraceAdj() { return Dipper5() && Has("G_brace_adjust") && V("G_brace_adjust") > 0; }
    static bool RopeSingle() { return RopeWrap() && Has("G_rope_single") && V("G_rope_single") > 0; }
    static bool CoalPile() { return Has("G_coal_pile") && V("G_coal_pile") > 0; }
    static double[][] BailLine(double[] P)
    {   // free bail: the rope runs from the front tangent point T on the sheave straight through the equalizer pin E to the bail pins P,
        // so the bail lies on the tangent from P to the sheave pitch circle: {T, E} (upper-works frame)
        var T = Tangent(P); double dx = T[0] - P[0], dy = T[1] - P[1], l = Math.Sqrt(dx * dx + dy * dy), e = V("A_d5_bail_eq_d");
        return new[] { T, P2(P[0] + dx / l * e, P[1] + dy / l * e) };
    }
    static double[] BailLocal()   // equalizer pin (rope anchor) in the handle frame: {s - d4, n} (HOFF not included)
    {
        if (!Dipper5()) return P2(V("A_bail_s_off"), V("A_bail_n"));
        return PitchLoc(D5Bail(0, V("A_d5_bail_eq_d")));
    }
    static double[] AtPose(double qrad, double d4, double[] l)   // handle-frame point {s - d4, n} -> upper-works frame (fwd, up)
    {
        double s = d4 + l[0], n = l[1] + HOFF, c = Math.Cos(qrad), sn = Math.Sin(qrad);
        return P2(O3[0] + s * c - n * sn, O3[1] + s * sn + n * c);
    }
    static double RopeLen(double qrad, double d4)
    {   // hoist rope paid out per line, less the fixed back fall: straight run from the equalizer pin to its front tangent point on the sheave,
        // plus the wrap over the sheave to the back fall's tangent point
        if (BailFree())
        {   // the bail hangs in line with the rope: the run from the tangent point to the bail pins, less the bail length to the equalizer
            var P = AtPose(qrad, d4, PitchLoc(D5Bail(0, 0))); double dP = Math.Sqrt(Math.Pow(P[0] - SHV[0], 2) + Math.Pow(P[1] - SHV[1], 2)), e = V("A_d5_bail_eq_d");
            if (dP <= RopeR() + 1) return dP - RopeR() - 1 - e;
            var TP = Tangent(P); return Math.Sqrt(Math.Pow(TP[0] - P[0], 2) + Math.Pow(TP[1] - P[1], 2)) - e + RopeR() * WrapAngle(TP);
        }
        var B = AtPose(qrad, d4, BailLocal()); double dB = Math.Sqrt(Math.Pow(B[0] - SHV[0], 2) + Math.Pow(B[1] - SHV[1], 2));
        if (dB <= RopeR() + 1) return dB - RopeR() - 1;   // equalizer at the sheave (two-blocked): no rope left; keeps the bisection monotonic
        var T = Tangent(B);
        return Math.Sqrt((T[0] - B[0]) * (T[0] - B[0]) + (T[1] - B[1]) * (T[1] - B[1])) + RopeR() * WrapAngle(T);
    }
    static double QFromRope(double L, double d4)
    {   // the handle angle the hoist rope holds at this crowd (the rope shortens as the handle rises): bisection, rad
        double lo = -55 * Math.PI / 180, hi = 35 * Math.PI / 180;
        for (int i = 0; i < 70; i++) { double m = (lo + hi) / 2; if (RopeLen(m, d4) > L) lo = m; else hi = m; }
        return (lo + hi) / 2;
    }
    static double[] TipIK(double x, double y)   // tooth tip at (x, y), upper-works frame -> {handle angle rad, crowd d4}
    {
        var tl = TipLocal(); double px = x - O3[0], py = y - O3[1], b = tl[1] + HOFF, sp = Math.Sqrt(px * px + py * py - b * b);
        return new[] { Math.Atan2(py, px) - Math.Atan2(b, sp), sp - tl[0] };
    }
    static double BankXFace(double y) { return V("A_bank_toe_x") + y / Math.Tan(V("A_bank_face_deg") * Math.PI / 180); }
    static double CutTop()
    {   // height where the tooth path leaves the bank: the top of a bench face; on a coal pile, where the path turned up at A_cut_exit_deg meets the slope
        if (!CoalPile()) return V("A_bank_h");
        double fa = V("A_bank_face_deg") * Math.PI / 180, ex = V("A_cut_exit_deg") * Math.PI / 180, y1 = V("A_cut_y1");
        return y1 + (V("A_cut_depth") / Math.Sin(fa) * CutEase(y1)) / (1 / Math.Tan(fa) - 1 / Math.Tan(ex));
    }
    static double CutEase(double y) { return 1 - Math.Pow(1 - Math.Min(y / V("A_cut_ramp"), 1), 2); }
    static double BankXPath(double y)
    {   // planned tooth path: from the toe, easing to the depth of cut (normal to the face) over A_cut_ramp, then parallel to the face; above the
        // bank top the teeth rise almost straight up. Coal pile: parallel to the slope up to A_cut_y1, then turning up at A_cut_exit_deg out of the pile
        double fa = V("A_bank_face_deg") * Math.PI / 180, top = CutTop();
        if (CoalPile())
        {
            double y1 = V("A_cut_y1"), ex = V("A_cut_exit_deg") * Math.PI / 180, x1 = BankXFace(y1) + V("A_cut_depth") / Math.Sin(fa) * CutEase(y1);
            if (y <= y1) return BankXFace(y) + V("A_cut_depth") / Math.Sin(fa) * CutEase(y);
            if (y <= top) return x1 + (y - y1) / Math.Tan(ex);
            return x1 + (top - y1) / Math.Tan(ex) + (y - top) * 0.15;
        }
        double yy = Math.Min(y, top), x = BankXFace(yy) + V("A_cut_depth") / Math.Sin(fa) * CutEase(yy);
        return y <= top ? x : x + (y - top) * 0.15;
    }
    static double CutSlotW() { return V("A_dip_wid") + 2 * (V("A_bail_gap") + V("A_bail_arm_t") + V("A_cut_slot_margin")); }
    static double[] CutBands() { int n = (int)V("A_bank_strips"); var b = new double[n + 1]; double top = CutTop(); for (int i = 0; i <= n; i++) b[i] = top * i / n; return b; }
    static double BankCutVolume()   // m3: cut layer between the face and the tooth path, times the slot width
    {
        double H = CutTop(), A = 0; int n = 400; for (int i = 0; i < n; i++) { double y = H * (i + 0.5) / n; A += Math.Max(0, BankXPath(y) - BankXFace(y)) * H / n; }
        return A * CutSlotW() * 1e-9;
    }
    static List<double[]> DigPlan()
    {   // dig pass rows {tip x, tip y, handle angle deg, crowd d4, hoist rope, time s}; each step takes as long as the slower drive needs at its spec speed
        int n = (int)V("A_dig_rows"); double top = CutTop() + V("A_cut_exit"), t = 0; var rows = new List<double[]>();
        for (int i = 0; i <= n; i++)
        {
            double y = top * i / n, x = BankXPath(y); var qd = TipIK(x, y); double L = RopeLen(qd[0], qd[1]);
            if (rows.Count > 0) { var pr = rows[rows.Count - 1]; t += Math.Max(Math.Abs(L - pr[4]) / V("V_hoist_speed"), Math.Abs(qd[1] - pr[3]) / V("V_crowd_speed")); }
            rows.Add(new[] { x, y, qd[0] * 180 / Math.PI, qd[1], L, t });
        }
        return rows;
    }
    static double[] DumpOpening()
    {   // dump pose (A_carry_q3, A_carry_d4), door open A_door_open, swing 0 upper-works frame: {opening centre fwd, its height, open door's lower edge height, its fwd}
        double q = V("A_carry_q3") * Math.PI / 180, d4 = V("A_carry_d4");
        var oc = AtPose(q, d4, PitchLoc(P2(0, (DipBot() + DoorTop()) / 2)));
        double ao = -V("A_door_open") * Math.PI / 180, hx = -20, hy = DoorTop(), ex = -V("A_door_t") - hx, ey = DipBot() - hy;
        var e = AtPose(q, d4, PitchLoc(P2(hx + ex * Math.Cos(ao) - ey * Math.Sin(ao), hy + ex * Math.Sin(ao) + ey * Math.Cos(ao))));
        return new[] { oc[0], oc[1], e[1], e[0] };
    }
    static void BankPart()
    {   // dig bank in the machine's start frame (swing 0): full-height sides beside the cut slot, the middle behind the tooth path, the cut layer in
        // height bands (removed in the motion study as the teeth pass them) and a floor slab from the ground plate's front edge
        double H = V("A_bank_h"), xb = BankXFace(H) + V("A_bank_back"), hw = V("A_bank_half_w"), sw2 = CutSlotW() / 2, top = CutTop();
        var face = SidePoly(P2(V("A_bank_toe_x"), 0), P2(BankXFace(H), H), P2(xb, H), P2(xb, 0));
        Side("Bank_side_L", new List<List<Seg>> { face }, sw2, hw, false); Side("Bank_side_R", new List<List<Seg>> { face }, -hw, -sw2, false);
        var mid = new List<double[]>(); int np = 40; for (int i = 0; i <= np; i++) { double y = top * i / np; mid.Add(P2(BankXPath(y), y)); }
        if (H - top > 1) mid.Add(P2(BankXFace(H), H));   // coal pile: the uncut slope above the cut
        mid.Add(P2(xb, H)); mid.Add(P2(xb, 0));
        Side("Bank_main", new List<List<Seg>> { SidePoly(mid.ToArray()) }, -sw2, sw2, false);
        var bands = CutBands();
        for (int j = 0; j + 1 < bands.Length; j++)
        {
            var pts = new List<double[]>(); int ns = 6;
            for (int i = 0; i <= ns; i++) { double y = bands[j] + (bands[j + 1] - bands[j]) * i / ns; pts.Add(P2(BankXPath(y), y)); }
            if (BankXPath(bands[j + 1]) - BankXFace(bands[j + 1]) > 1) pts.Add(P2(BankXFace(bands[j + 1]), bands[j + 1]));   // the last band ends where the path leaves the slope
            if (BankXPath(bands[j]) - BankXFace(bands[j]) > 1) pts.Add(P2(BankXFace(bands[j]), bands[j]));   // the first band starts at the toe (a point)
            Side("Bank_cut_" + (j + 1), new List<List<Seg>> { SidePoly(pts.ToArray()) }, -sw2, sw2, false);
        }
        Plan("Bank_floor", new List<List<Seg>> { PlanRect(V("A_ground_x1"), xb, -hw, hw) }, -100, 0);
        int nl = CoalPile() ? StageCoalLumps() : 0;
        Show(string.Format("v04 dig {0}: toe {1:0} mm, face {2} deg, {3:0} mm high; cut layer {4:0.0} m3 in {5} bands up to {6:0} mm{7}", CoalPile() ? "coal muck pile" : "bank",
            V("A_bank_toe_x"), V("A_bank_face_deg"), H, BankCutVolume(), bands.Length - 1, top, CoalPile() ? "; " + nl + " fragment lumps" : ""));
    }
    static int StageCoalLumps()
    {   // fragment lumps half buried in the slope (visual; no fragmentation data for the coal benches, sizes assumed). Lumps inside the cut slot and
        // below the cut top belong to the cut band they sit in and go with it; lumps straddling the slot edge or above the cut in the slot are left out
        var rnd = new Random((int)V("A_lump_seed")); int n = (int)V("A_lump_n"), made = 0; double lo = V("A_lump_lo"), hi = V("A_lump_hi"), fa = V("A_bank_face_deg") * Math.PI / 180;
        double H = V("A_bank_h"), hw = V("A_bank_half_w"), sw2 = CutSlotW() / 2, top = CutTop(); var bands = CutBands();
        for (int i = 0; i < 6 * n && made < n; i++)
        {
            double s = lo + (hi - lo) * Math.Pow(rnd.NextDouble(), 1.6), y = s / 2 + rnd.NextDouble() * (H - s), z = (rnd.NextDouble() * 2 - 1) * (hw - s), w = s * (0.7 + 0.6 * rnd.NextDouble());   // toe to crest, no lump above the crest top
            bool inSlot = Math.Abs(z) + w / 2 < sw2 - 30, outSlot = Math.Abs(z) - w / 2 > sw2 + 30;
            if (!(inSlot || outSlot) || (inSlot && y > top - s / 2)) continue;
            double cx = BankXFace(y), cy = y, a0 = rnd.NextDouble() * Math.PI; var pts = new List<double[]>();
            for (int k = 0; k < 6; k++) { double a = a0 + k * Math.PI / 3 + (rnd.NextDouble() - 0.5) * 0.5, rr = s / 2 * (0.7 + 0.3 * rnd.NextDouble()); pts.Add(P2(cx + rr * Math.Cos(a), cy + rr * Math.Sin(a))); }
            string nm = "Bank_lump_" + (made + 1);
            if (inSlot) { int j = 0; while (j + 2 < bands.Length && cy > bands[j + 1]) j++; nm = "Bank_lump_cut_" + (j + 1) + "_" + (made + 1); }
            Side(nm, new List<List<Seg>> { SidePoly(pts.ToArray()) }, z - w / 2, z + w / 2, false); made++;
        }
        return made;
    }
    static double LipB(double[] p) { double al = D5Ang(); var o = D5Lip(); return -(p[0] - o[0]) * Math.Sin(al) + (p[1] - o[1]) * Math.Cos(al); }   // height above the floor underside line
    static List<double[]> ClipPoly(List<double[]> P, Func<double[], double> f)
    {   // keep f >= 0 (Sutherland-Hodgman, one half-plane), dropping points closer than 1 mm
        var R = new List<double[]>();
        for (int i = 0; i < P.Count; i++)
        {
            var a = P[i]; var b = P[(i + 1) % P.Count]; double fa = f(a), fb = f(b);
            if (fa >= 0) R.Add(a);
            if ((fa >= 0) != (fb >= 0)) { double t = fa / (fa - fb); R.Add(P2(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)); }
        }
        var o = new List<double[]>();
        foreach (var p in R) if (o.Count == 0 || Math.Abs(p[0] - o[o.Count - 1][0]) + Math.Abs(p[1] - o[o.Count - 1][1]) > 1) o.Add(p);
        if (o.Count > 1 && Math.Abs(o[0][0] - o[o.Count - 1][0]) + Math.Abs(o[0][1] - o[o.Count - 1][1]) <= 1) o.RemoveAt(o.Count - 1);
        return o;
    }
    static double PolyArea(List<double[]> P) { double s = 0; for (int i = 0; i < P.Count; i++) { var a = P[i]; var b = P[(i + 1) % P.Count]; s += a[0] * b[1] - b[0] * a[1]; } return Math.Abs(s) / 2; }
    static List<double[]> D5CavityLoop(double m)
    {   // dipper cavity (struck), m mm inside the shell, local (x, n): door plane, floor and heel bend, strike line, top-front corner, top plate, header
        double dw = V("A_dip_wall") + m, al = D5Ang(), nH = V("A_d5_n_heel"), rH = V("A_d5_heel_r"), rT = V("A_d5_tf_r"), hl = V("A_d5_hdr_len"), c = DoorTop() - m;
        var tf = D5TopFront(); var dd = D5TopDir();
        var L = new List<double[]> { P2(m, c), P2(m, nH + dw) };
        for (int i = 0; i <= 12; i++) L.Add(D5Arc(rH - dw, al * i / 12));
        L.Add(LipL(-m, dw));
        double a2 = Math.Atan2(tf[1][1] - tf[2][1], tf[1][0] - tf[2][0]), a1 = Math.Atan2(tf[0][1] - tf[2][1], tf[0][0] - tf[2][0]), da = a1 - a2;
        while (da > Math.PI) da -= 2 * Math.PI; while (da < -Math.PI) da += 2 * Math.PI;
        for (int i = 0; i <= 12; i++) { double a = a2 + da * i / 12; L.Add(P2(tf[2][0] + (rT - dw) * Math.Cos(a), tf[2][1] + (rT - dw) * Math.Sin(a))); }
        var T1i = L[L.Count - 1]; double t = (hl + m - T1i[0]) / dd[0]; L.Add(P2(T1i[0] + dd[0] * t, T1i[1] + dd[1] * t));
        L.Add(P2(hl + m, c));
        return L;
    }
    static void PayloadPart()
    {   // payload inside the dipper (dipper part frame, before pitching) in layers parallel to the floor. The cavity is split at the header underside
        // into two convex pieces (under the header, and in front of it), so every layer is one or two convex plates
        double m = 15, W = V("A_dip_wid") / 2 - V("A_dip_wall") - m, c = DoorTop() - m, hx = V("A_d5_hdr_len") + m; int K = (int)V("A_payload_layers");
        var cav = D5CavityLoop(m);
        var pieces = new List<List<double[]>> { ClipPoly(cav, p => c - p[1]), ClipPoly(ClipPoly(cav, p => p[1] - c), p => p[0] - hx) };
        double bLo = double.MaxValue, bHi = double.MinValue; foreach (var p in cav) { bLo = Math.Min(bLo, LipB(p)); bHi = Math.Max(bHi, LipB(p)); }
        int nb = 0;
        for (int k = 0; k < K; k++)
        {
            double b0 = bLo + (bHi - bLo) * k / K, b1 = bLo + (bHi - bLo) * (k + 1) / K; int pi = 0;
            foreach (var pc in pieces)
            {
                pi++; var poly = ClipPoly(ClipPoly(pc, p => LipB(p) - b0), p => b1 - LipB(p));
                if (poly.Count < 3 || PolyArea(poly) < 2000) continue;
                Side("Payload_" + (k + 1) + "_" + pi, new List<List<Seg>> { D5Poly(poly.ToArray()) }, -W, W, false); nb++;
            }
        }
        Show(string.Format("v04 dig: payload in {0} layers ({1} plates) inside the dipper cavity (shown as it fills)", K, nb));
    }
    static void TruckPart()
    {   // generic large rigid haul truck (every size assumed), its origin on the ground under the body centre, x along the truck; plus the dump
        // stream and the load in its body (shown in the motion study at the dump)
        double L2 = V("A_truck_len") / 2, W2 = V("A_truck_wid") / 2, top = V("A_truck_top"), fl = V("A_truck_floor"), t = V("A_truck_wall"), td = V("A_truck_tyre_dia");
        Plan("Truck_body_floor", new List<List<Seg>> { PlanRect(-L2, L2, -W2, W2) }, fl, fl + t);
        Plan("Truck_body_side_L", new List<List<Seg>> { PlanRect(-L2, L2, W2 - t, W2) }, fl + t, top);
        Plan("Truck_body_side_R", new List<List<Seg>> { PlanRect(-L2, L2, -W2, -W2 + t) }, fl + t, top);
        Plan("Truck_body_front", new List<List<Seg>> { PlanRect(L2 - t, L2, -W2 + t, W2 - t) }, fl + t, top);
        Plan("Truck_canopy", new List<List<Seg>> { PlanRect(L2, L2 + 3000, -W2, W2) }, top - t, top);
        Plan("Truck_chassis", new List<List<Seg>> { PlanRect(-L2 + 600, L2 + 2800, -1300, 1300) }, 1300, 2400);
        Plan("Truck_body_bolster", new List<List<Seg>> { PlanRect(-L2 + 600, L2 - 600, -1300, 1300) }, 2400, fl);
        Plan("Truck_engine", new List<List<Seg>> { PlanRect(L2 + 200, L2 + 2800, -1500, 1500) }, 2400, 4600);
        Plan("Truck_cab", new List<List<Seg>> { PlanRect(L2 + 600, L2 + 2600, -W2 + 300, -W2 + 2100) }, 4600, top - t);
        double xf = L2 + 1800, xr = -L2 + 2800, r = td / 2;
        foreach (int s in new[] { 1, -1 })
        {
            string sfx = s > 0 ? "_L" : "_R";
            Cyl("Truck_tyre_front" + sfx, new[] { xf, r, s * 1500.0 }, new[] { xf, r, s * 2500.0 }, td);
            Cyl("Truck_tyre_rear" + sfx, new[] { xr, r, s * 1400.0 }, new[] { xr, r, s * 3400.0 }, td);
        }
        // the load: a heap in the body holding the cut layer's volume; the stream: from the open dipper down to the body floor
        double vol = BankCutVolume() * 1e9, b = 6000, tt = 2000, wi = 2 * (W2 - t) - 100, h = vol / (wi * (b + tt) / 2);
        Side("Truck_load", new List<List<Seg>> { SidePoly(P2(-b / 2, fl + t), P2(b / 2, fl + t), P2(tt / 2, fl + t + h), P2(-tt / 2, fl + t + h)) }, -wi / 2, wi / 2, false);
        var dop = DumpOpening();
        Plan("Dump_stream", new List<List<Seg>> { PlanRect(-1500, 1500, -900, 900) }, fl + t + h, Math.Max(fl + t + h + 500, dop[1] - 300));
        Show(string.Format("v04 dig: haul truck (generic, assumed sizes), body top {0:0} mm; load heap {1:0} mm high ({2:0.0} m3)", top, h, vol * 1e-9));
    }
    static void Tint(ModelDoc2 pd, Func<string, double[]> col)
    {   // body colours for the motion-only parts (bank, payload, truck), set after SavePart's name-based colours, then saved
        foreach (var o in (object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false))
        {
            var b = (Body2)o; var c = col(b.Name); if (c == null) continue; var mpv = new double[] { c[0], c[1], c[2], 1, 1, 0.3, 0.3, 0, 0 };
            try { b.MaterialPropertyValues2 = mpv; } catch { }
            foreach (var fo in (object[])b.GetFaces()) { try { ((Face2)fo).MaterialPropertyValues = mpv; } catch { } }
        }
        int e1 = 0, e2 = 0; pd.Save3(1, ref e1, ref e2);
    }

    // ---------- v03 dipper: open-backed tube, hinged door, lip with adapters/points/pins and shrouds, U-yoke bail, lugs and pins ----------
    static double[] HingePt() { return Hnd(D4 - 20, DoorTop()); }                                         // door hinge axis (handle frame, at D4)
    static double[] LatchPt() { return Hnd(D4 - V("A_door_t") - 75, DipBot() + 200); }                  // trip rope end on the door latch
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
        double s0 = D4, nb = DipBot(), nh = DoorTop(), dth = V("A_door_t"), W = V("A_dip_wid") / 2;   // v04 G_dipper5: the whole rear opening
        Side("Dipper_door", new List<List<Seg>> { SidePoly(Hnd(s0 - dth, nb), Hnd(s0, nb), Hnd(s0, nh), Hnd(s0 - dth, nh)) }, -W + 100, W - 100, false);
        double lb = TripMech() ? nb - 90 : nb;   // v04: the latch housing reaches down round the sliding latch bar
        Side("Door_latch", new List<List<Seg>> { SidePoly(Hnd(s0 - dth - 150, lb), Hnd(s0 - dth, lb), Hnd(s0 - dth, nb + 200), Hnd(s0 - dth - 150, nb + 200)) }, -V("A_latch_w") / 2, V("A_latch_w") / 2, false);
    }
    // ---------- v04: dipper trip (switch G_trip_mech). The trip rope pulls the latch bar back out of its catch under the dipper floor;
    // the door then swings open under its own weight about its hinge (snubbers damp it) and the bar drops back in when the door shuts.
    static bool TripMech() { return DETAIL >= 3 && Has("G_trip_mech") && V("G_trip_mech") > 0; }
    static void StageLatchBar()
    {   // the bar, in the closed door's frame: from inside the latch housing, under the door's bottom edge, into the catch slot (5 mm clear)
        double s0 = D4, nb = DipBot(), dth = V("A_door_t"), w = V("A_latch_w") / 4, sf = s0 + V("A_keeper_len") - 20;
        if (Joints())
        {   // v04 joints: a taller tail behind the housing carries the bell crank's link pin (room for the pin's 54 mm rise as the crank turns)
            double sh = s0 - dth - 150, st = sh - V("A_latch_tail");
            Side("Door_latch_bar", new List<List<Seg>> { SidePoly(Hnd(st, nb - 100), Hnd(sh, nb - 100), Hnd(sh, nb - 65), Hnd(sf, nb - 65), Hnd(sf, nb - 25), Hnd(sh, nb - 25), Hnd(sh, nb + 60), Hnd(st, nb + 60)) }, -w, w, false);
        }
        else Side("Door_latch_bar", new List<List<Seg>> { SidePoly(Hnd(s0 - dth - 140, nb - 65), Hnd(sf, nb - 65), Hnd(sf, nb - 25), Hnd(s0 - dth - 140, nb - 25)) }, -w, w, false);
        Show("v04: dipper latch bar (slides back when the trip rope pulls)");
    }
    static void StageLatchKeeper()
    {   // catch welded under the dipper floor at the back edge: a U open towards the door, slot 50 mm high
        double s0 = D4, nb = DipBot(), kl = V("A_keeper_len"), w = V("A_latch_w") / 2;
        Side("Latch_keeper", new List<List<Seg>> { SidePoly(Hnd(s0 + 0, nb), Hnd(s0 + kl + 50, nb), Hnd(s0 + kl + 50, nb - 90), Hnd(s0 + 0, nb - 90), Hnd(s0 + 0, nb - 70),
            Hnd(s0 + kl, nb - 70), Hnd(s0 + kl, nb - 20), Hnd(s0 + 0, nb - 20)) }, -w, w, false);
        Show("v04: latch catch under the dipper floor");
    }
    static void LatchBarPart() { StageLatchBar(); if (Joints()) OffsetPlane("Latch_ref", "Right Plane", 3000); }   // limit mate reference, far away so the mate's other-side solution is out of reach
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
        if (BoomJoint()) fh = BjEyeZ()[1] + V("A_bj_lug_gap") + V("A_bj_lug_t");   // v04 boom joint: clevis lugs and pins built with the boom; keepers on the outer lugs
        else
        {
            var lug = new List<List<Seg>> { SideRect(FOOT[0] - lx, FOOT[0] + lx, dt, FOOT[1] + lu) };
            Side("Boom_foot_lug_L", lug, bw, fh, false); Side("Boom_foot_lug_R", lug, -fh, -bw, false);
        }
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
        var eqP = Dipper5() ? D5(D5Bail(0, V("A_d5_bail_eq_d"))) : BAIL;   // v04 G_dipper5: the dipper part is built before pitching
        if (!BailFree()) { Keeper("equalizer_L", eqP, ez, 1, ex, ey, kt, kbd, two); Keeper("equalizer_R", eqP, -ez, -1, ex, ey, kt, kbd, two); }   // free bail: on the bail part
        double bz = V("A_dip_wid") / 2 + V("A_bail_gap") + V("A_bail_arm_t") + 30, bh = V("A_keeper_bail_half");
        var bp = Dipper5() ? D5(D5Bail(0, 0)) : Hnd(D4 + V("A_bail_s_off"), V("A_bailpin_n"));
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
        if (RopeCont()) lat = Math.Max(lat, V("A_hdrum_anchor_out"));   // v06: the back falls lean out towards their turns on the drum (never past the outer clamps)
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
        double zg = hl + ft + V("A_hdrum_shaft_out"), pw = V("A_hdrum_ped_w"), ph = V("A_hdrum_ped_half");   // gearcase inner face at z = -zg; pedestal z = zg..zg + pw
        if (!RopeCont())
        {
            Cyl("Drum_hoist", new[] { C[0], C[1], -hl }, new[] { C[0], C[1], hl }, 2 * rp - V("A_hoist_rope_dia"));
            Cyl("Drum_hoist_flange_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -hl }, 2 * fr);
            Cyl("Drum_hoist_flange_2", new[] { C[0], C[1], hl }, new[] { C[0], C[1], hl + ft }, 2 * fr);
            Cyl("Drum_hoist_shaft_1", new[] { C[0], C[1], -hl - ft }, new[] { C[0], C[1], -zg }, sd);
            Cyl("Drum_hoist_shaft_2", new[] { C[0], C[1], hl + ft }, new[] { C[0], C[1], zg + pw }, sd);
        }
        else { OffsetPlane("Hoist_drum_x", "Right Plane", C[0]); OffsetPlane("Hoist_drum_y", "Top Plane", C[1]); AxisFromPlanes("Hoist_drum_axis", "Hoist_drum_x", "Hoist_drum_y"); }   // v06: the drum is its own turning part (HoistDrumPart)
        double bdrop = Joints() ? V("A_hdrum_bearing_drop") : 0;
        Plan("Drum_hoist_pedestal", new List<List<Seg>> { PlanRect(C[0] - ph, C[0] + ph, zg, zg + pw) }, dt, C[1] - sd / 2 - bdrop);
        if (Joints())
        {   // v04 joints: the drum shaft runs in a bearing housing bolted to the pedestal (the shaft used to lie on the pedestal top)
            double bl2 = V("A_hdrum_bearing_len") / 2, btop = C[1] + sd / 2 + V("A_hdrum_bearing_top"), bbd = V("A_bearing_bolt_d");
            Side("Bearing_drum_hoist", new List<List<Seg>> { SideRect(C[0] - bl2, C[0] + bl2, C[1] - sd / 2 - bdrop, btop), SideCircle(C[0], C[1], sd / 2) }, zg, zg + pw, false);
            BoltsPlan("Bolt_joint_drum_bearing", new List<double[]> { new[] { C[0] - bl2 + 60, zg + 60 }, new[] { C[0] + bl2 - 60, zg + 60 }, new[] { C[0] - bl2 + 60, zg + pw - 60 }, new[] { C[0] + bl2 - 60, zg + pw - 60 } }, bbd, btop);
            // each hoist rope: dead wraps in the drum grooves next to where its back fall arrives, then a clamp bolted to the barrel bottom
            // (v06 G_rope_cont: the turns are part of each rope body and the clamps are on the turning drum part)
            if (RopeCont()) Show("v04 joints: hoist drum bearing housing (v06: rope turns and clamps on the drum part)");
            else {
            double r = V("A_hoist_rope_dia") / 2, rpitch = 2 * r + 2 * V("A_groove_clear"); var zs = new List<double>(); var last = new List<double>();
            foreach (var zb in HoistLats())
            {
                int dir = Math.Abs(zb) > 200 ? Math.Sign(zb) : -Math.Sign(zb); double z = zb, zl = zb;   // outer ropes wind outwards, inner ones inwards
                for (int k = 0; k < (int)V("A_drum_wraps"); k++)
                {
                    z = zb + dir * k * rpitch;
                    if (Math.Abs(z) < r + 5 || Math.Abs(z) > hl - r - 10) break;
                    zs.Add(z); zl = z;
                }
                last.Add(zl);
            }
            RevolveRings("Drum_rope_wrap", C[0], C[1], rp, r, zs);
            double cl2 = V("A_rope_clamp_len") / 2, ct = V("A_rope_clamp_t"), cbd = V("A_rope_clamp_bolt_d"), yb = C[1] - rp - r - ct;
            for (int i = 0; i < last.Count; i++)
            {
                string cn = "_" + (i + 1); double zc = last[i];
                Plan("Rope_clamp_drum" + cn, new List<List<Seg>> { PlanRect(C[0] - cl2, C[0] + cl2, zc - r - 30, zc + r + 30) }, yb, C[1] - (rp - r));
                BoltsPlanDown("Bolt_joint_rope_clamp" + cn, new List<double[]> { new[] { C[0] - cl2 + 45, zc - r - 12 }, new[] { C[0] + cl2 - 45, zc - r - 12 }, new[] { C[0] - cl2 + 45, zc + r + 12 }, new[] { C[0] + cl2 - 45, zc + r + 12 } }, cbd, yb);
            }
            Show(string.Format("v04 joints: hoist drum bearing housing; {0} dead wraps and {1} bolted clamps hold the hoist ropes on the drum", zs.Count, last.Count));
            }
        }
        double mr = V("A_hmotor_dia") / 2, ml = V("A_hmotor_len"), my = dt + V("A_hmotor_foot") + mr, gw = V("A_hgear_w"), hc = Joints() ? V("A_hcoupling_len") : 0;
        double[] mx = { C[0] - V("A_hmotor_back"), C[0] - V("A_hmotor_back") - V("A_hmotor_pitch") };
        Side("Gearcase_hoist", new List<List<Seg>> { SideRect(mx[1] - mr - V("A_hgear_margin"), C[0] + V("A_hgear_front"), dt, C[1] + V("A_hgear_above")) }, -zg - gw, -zg, false);
        Plan("Plinth_hoist_motors", new List<List<Seg>> { PlanRect(mx[1] - mr, mx[0] + mr, -zg, -zg + hc + ml) }, dt, my - mr);
        double bdi = V("A_brake_dia"), bt = V("A_brake_t"), bg = V("A_brake_gap"), z1 = -zg + hc + ml;
        for (int i = 0; i < 2; i++)
        {
            string k = "_" + (i + 1);
            if (Joints())
            {   // v04 joints: coupling and drive shaft from the motor into the gearcase; the motor stands on bolted feet on the plinth
                Cyl("Coupling_hoist" + k, new[] { mx[i], my, -zg }, new[] { mx[i], my, -zg + hc }, V("A_hcoupling_dia"));
                Cyl("Hoist_motor_shaft" + k, new[] { mx[i], my, -zg - 150 }, new[] { mx[i], my, -zg + hc + 150 }, V("A_hmotor_shaft_dia"));
                double fh = V("A_motor_foot_h"), za = -zg + hc + 50, zb2 = z1 - 50, yp = my - mr;
                Plan("Flange_motor_hoist" + k, new List<List<Seg>> { PlanRect(mx[i] - 0.95 * mr, mx[i] - 0.6 * mr, za, zb2), PlanRect(mx[i] + 0.6 * mr, mx[i] + 0.95 * mr, za, zb2) }, yp, yp + fh);
                var fb = new List<double[]>(); foreach (double sx in new[] { -1.0, 1.0 }) for (int j = 0; j < 3; j++) fb.Add(new[] { mx[i] + sx * 0.85 * mr, za + 100 + j * (zb2 - za - 200) / 2 });
                BoltsPlan("Bolt_flange_motor_hoist" + k, fb, V("A_motor_foot_bolt_d"), yp + fh);
            }
            Cyl("Motor_hoist" + k, new[] { mx[i], my, -zg + hc }, new[] { mx[i], my, z1 }, 2 * mr);
            Cyl("Brake_shaft_hoist" + k, new[] { mx[i], my, z1 }, new[] { mx[i], my, z1 + bg }, V("A_brake_shaft_dia"));
            Cyl("Brake_disc_hoist" + k, new[] { mx[i], my, z1 + bg }, new[] { mx[i], my, z1 + bg + bt }, bdi);
            if (Connections()) CaliperFront("Brake_caliper_hoist" + k, mx[i], my, bdi / 2, z1 + bg, z1 + bg + bt, dt);   // v04: on a post from the deck
            else Caliper("Brake_caliper_hoist" + k, mx[i], my + bdi / 2, z1 + bg, z1 + bg + bt);
        }
        // small winch beside the hoist drum (drum video). v04 joints: the dipper trip winch is the one under the boom (its rope reaches the
        // dipper), so this one is drawn as an auxiliary winch whose purpose and rope are not known; its drum and motor are bolted down
        double tx = V("A_trip_winch_x"), tz = V("A_trip_winch_z0"), tr = V("A_trip_drum_dia") / 2, tl = V("A_trip_drum_len"), ty = dt + V("A_trip_foot") + tr;
        string wn = Joints() ? "aux_winch" : "trip_winch";
        Plan("Plinth_" + wn, new List<List<Seg>> { PlanRect(tx - tr, tx + tr, tz, tz + tl + V("A_tmotor_len")) }, dt, ty - tr);
        Cyl("Drum_" + wn, new[] { tx, ty, tz }, new[] { tx, ty, tz + tl }, 2 * tr);
        Cyl("Motor_" + wn, new[] { tx, ty, tz + tl }, new[] { tx, ty, tz + tl + V("A_tmotor_len") }, 2 * tr);
        if (Joints())
        {
            double yp = ty - tr, za = tz + 20, zb2 = tz + tl + V("A_tmotor_len") - 20;
            Plan("Flange_aux_winch", new List<List<Seg>> { PlanRect(tx - 0.95 * tr, tx - 0.6 * tr, za, zb2), PlanRect(tx + 0.6 * tr, tx + 0.95 * tr, za, zb2) }, yp, yp + 80);
            var fb = new List<double[]>(); foreach (double sx in new[] { -1.0, 1.0 }) foreach (double zz in new[] { za + 80, (za + zb2) / 2, zb2 - 80 }) fb.Add(new[] { tx + sx * 0.85 * tr, zz });
            BoltsPlan("Bolt_flange_aux_winch", fb, 20, yp + 80);
            Cyl("Aux_winch_shaft", new[] { tx, ty, tz + tl - 100 }, new[] { tx, ty, tz + tl + 100 }, 80);   // motor shaft into the drum
        }
        Show("v04: hoist drum, gearcase, 2 hoist motors with disc brakes; " + (Joints() ? "auxiliary winch beside the drum" : "dipper trip winch"));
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
            Cyl((Joints() ? "Flange_adapter_propel" : "Coupling_propel") + sfx, new[] { xr, ya, zEnd }, new[] { xr, ya, zEnd - side * al }, V("A_pmotor_adapter_dia"));   // v04 joints: a bolted flange adapter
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
        BaseFlange("plinth_hoist_motors", mx1 - mr, mx0 + mr, -zg, -zg + (Joints() ? V("A_hcoupling_len") : 0) + ml, dt, 2 | 4 | 8);
        double tx = V("A_trip_winch_x"), tz = V("A_trip_winch_z0"), tr = V("A_trip_drum_dia") / 2;
        BaseFlange(Joints() ? "plinth_aux_winch" : "plinth_trip_winch", tx - tr, tx + tr, tz, tz + V("A_trip_drum_len") + V("A_tmotor_len"), dt, 15);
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
    static void UpperJoints()
    {   // v04 joints: bolts or bolted feet for the parts the 2026-11-27 audit found resting on another part with nothing holding them
        if (!Joints() || !Drives()) return;
        double dt = V("A_deck_top"), Ht = V("V_house_top");
        // hoist brake calipers: bolted down through the back of the U onto their posts
        var C = DrumC(); double hl = V("A_hdrum_len") / 2, ft = V("A_hdrum_flange_t"), zg = hl + ft + V("A_hdrum_shaft_out"), mr = V("A_hmotor_dia") / 2;
        double mx0 = C[0] - V("A_hmotor_back"), mx1 = mx0 - V("A_hmotor_pitch"), my = dt + V("A_hmotor_foot") + mr;
        double zb0 = -zg + V("A_hcoupling_len") + V("A_hmotor_len") + V("A_brake_gap"), zb1 = zb0 + V("A_brake_t"), R = V("A_brake_dia") / 2, a = V("A_caliper_side");
        int k = 0;
        foreach (double mxi in new[] { mx0, mx1 })
        {
            k++; double xm = mxi + R + 20 + a / 2;
            BoltsPlan("Bolt_joint_caliper_hoist_" + k, new List<double[]> { new[] { xm, zb0 - 10 - a / 2 }, new[] { xm, zb1 + 10 + a / 2 } }, 24, my + V("A_caliper_len") / 2);
        }
        // crowd gearcase: bolted flange strips along its foot on the boom top
        double c0 = V("A_gearcase_s0"), c1 = V("A_gearcase_s1"), cw2 = V("A_crowdcase_w") / 2, fw = V("A_flange_w"), fth = V("A_flange_t"), fbd = V("A_flange_bolt_d");
        Func<double, double, double, double, List<Seg>> band = (s0, s1, n0, hh) => SidePoly(Boom(s0, BoomH(s0) + n0), Boom(s1, BoomH(s1) + n0), Boom(s1, BoomH(s1) + n0 + hh), Boom(s0, BoomH(s0) + n0 + hh));
        Side("Flange_crowd_gearcase_L", new List<List<Seg>> { band(c0, c1, 0, fth) }, cw2, cw2 + fw, false);
        Side("Flange_crowd_gearcase_R", new List<List<Seg>> { band(c0, c1, 0, fth) }, -cw2 - fw, -cw2, false);
        foreach (int side in new[] { 1, -1 })
        {
            var hp = new List<double[]>(); foreach (double s in new[] { c0 + 150, (c0 + c1) / 2, c1 - 150 }) { var q = Boom(s, BoomH(s) + fth); hp.Add(new[] { q[0], q[1], side * (cw2 + fw / 2) }); }
            HeadsAlong("Bolt_flange_crowd_gearcase" + (side > 0 ? "_L" : "_R"), hp, NB, fbd);
        }
        // crowd motor: bolted feet on its cradle
        double sc = (c0 + c1) / 2, cr = V("A_cmotor_dia") / 2, top = V("A_crowdcase_h") + V("A_cmotor_base_h"), fh = 120, cml2 = V("A_cmotor_len") / 2;
        Side("Flange_motor_crowd", new List<List<Seg>> { band(sc - 0.95 * cr, sc - 0.6 * cr, top, fh), band(sc + 0.6 * cr, sc + 0.95 * cr, top, fh) }, -cml2 + 50, cml2 - 50, false);
        var mp = new List<double[]>(); foreach (double ds in new[] { -0.85 * cr, 0.85 * cr }) foreach (double zz in new[] { -cml2 + 150, cml2 - 150 }) { var q = Boom(sc + ds, BoomH(sc + ds) + top + fh); mp.Add(new[] { q[0], q[1], zz }); }
        HeadsAlong("Bolt_flange_motor_crowd", mp, NB, V("A_motor_foot_bolt_d"));
        // collector housing lid: bolted down
        double chr = V("A_collector_house_dia") / 2, ytop = dt + V("A_collector_house_h") + V("A_collector_house_t");
        var lp = new List<double[]>(); for (int i = 0; i < 8; i++) { double an = 2 * Math.PI * (i + 0.5) / 8; lp.Add(new[] { (chr - 60) * Math.Cos(an), (chr - 60) * Math.Sin(an) }); }
        BoltsPlan("Bolt_joint_collector_lid", lp, 20, ytop);
        // operator cab: bolted base flange on the house roof (inner side and rear; the outer side and front are flush with the house walls)
        BaseFlange("operator_cab", V("A_cab_fwd_min"), V("A_cab_fwd_max"), V("A_cab_lat_min"), V("A_cab_lat_max"), Ht, 1 | 4);
        Show("v04 joints: bolts on the brake calipers, crowd gearcase flanges, crowd motor feet and collector lid; base flange under the operator cab");
    }
    static void StageTripBoom()
    {   // v04 joints: motor-driven dipper trip winch and the rope's guide sheave, both on frames bolted under the boom (topology of
        // boom-mounted trip motors on other electric shovels; sizes A). The rope is anchored on the drum by dead wraps and a clamp, runs over
        // the top of the drum and of the sheave, and from the sheave down to the bell crank on the door (that part moves with the pose).
        if (!Joints() || !TripMech()) return;
        double r = TripRopeR(), Rd = TripDrumR(), Rs = TripSheaveR(), fh = V("A_tw_flange_h"), ft = V("A_tw_flange_t"), pt = V("A_tw_plate_t"), bt = V("A_tw_base_t"), sd = V("A_tw_shaft_dia"), gap = V("A_trip_rope_gap");
        Func<double, double, double, double, List<Seg>> bracket = (s0, s1, sc, nc) => SidePoly(Boom(s0, -BoomH(s0) - bt), Boom(s1, -BoomH(s1) - bt), Boom(sc + 120, nc - 120), Boom(sc - 120, nc - 120));
        Func<double, double, List<Seg>> basePl = (s0, s1) => SidePoly(Boom(s0, -BoomH(s0)), Boom(s1, -BoomH(s1)), Boom(s1, -BoomH(s1) - bt), Boom(s0, -BoomH(s0) - bt));
        double[] negNB = { -NB[0], -NB[1] };
        Action<string, double, double, double> baseBolts = (nm, s0, s1, zb) =>
        {
            var pts = new List<double[]>(); foreach (double s in new[] { s0 + 40, s1 - 40 }) foreach (double zz in new[] { -zb, zb }) { var q = Boom(s, -BoomH(s) - bt); pts.Add(new[] { q[0], q[1], zz }); }
            HeadsAlong(nm, pts, negNB, 24);
        };
        // winch: drum between two side plates hanging from a base plate; gearbox and motor on the outside of one plate (inside the boom width)
        double sw0 = V("A_trip_winch_s"), nd = -BoomH(sw0) - gap - r - Rd; var Cd = TripDrumC();
        double tl2 = V("A_tw_drum_len") / 2, zp0 = tl2 + ft + 5, zp1 = zp0 + pt, rf = Rd + r + fh, gl = V("A_tw_gear_len"), ml = V("A_tw_motor_len");
        bool cont = RopeCont();   // v06: drum, flanges, shaft, rope turns, clamp and the back run belong to the turning drum part and the trip rope body
        if (!cont)
        {
            Cyl("Drum_trip_boom", new[] { Cd[0], Cd[1], -tl2 }, new[] { Cd[0], Cd[1], tl2 }, 2 * (Rd - r));
            Cyl("Drum_trip_boom_flange_1", new[] { Cd[0], Cd[1], -tl2 - ft }, new[] { Cd[0], Cd[1], -tl2 }, 2 * rf);
            Cyl("Drum_trip_boom_flange_2", new[] { Cd[0], Cd[1], tl2 }, new[] { Cd[0], Cd[1], tl2 + ft }, 2 * rf);
            Cyl("Trip_drum_shaft", new[] { Cd[0], Cd[1], -zp1 - 20 }, new[] { Cd[0], Cd[1], zp1 + gl / 2 }, sd);
        }
        else { OffsetPlane("Trip_drum_x", "Right Plane", Cd[0]); OffsetPlane("Trip_drum_y", "Top Plane", Cd[1]); AxisFromPlanes("Trip_drum_axis", "Trip_drum_x", "Trip_drum_y"); }
        Cyl("Gearcase_trip_winch", new[] { Cd[0], Cd[1], zp1 }, new[] { Cd[0], Cd[1], zp1 + gl }, V("A_tw_gear_dia"));
        Cyl("Motor_trip_winch", new[] { Cd[0], Cd[1], zp1 + gl }, new[] { Cd[0], Cd[1], zp1 + gl + ml }, V("A_tw_motor_dia"));
        Cyl("Trip_motor_shaft", new[] { Cd[0], Cd[1], zp1 + gl - 60 }, new[] { Cd[0], Cd[1], zp1 + gl + 60 }, 60);
        double sa = sw0 - rf - 40, sb = sw0 + rf + 40;
        Side("Trip_winch_plate_1", new List<List<Seg>> { bracket(sa, sb, sw0, nd) }, zp0, zp1, false); Side("Trip_winch_plate_2", new List<List<Seg>> { bracket(sa, sb, sw0, nd) }, -zp1, -zp0, false);
        Side("Trip_winch_base", new List<List<Seg>> { basePl(sa, sb) }, -zp1 - 60, zp1 + 60, false);
        baseBolts("Bolt_joint_trip_winch", sa, sb, zp1 + 35);
        var zs = new List<double>();
        if (!cont)
        {
            double pr = 2 * r + 6; for (int i = 0; i < (int)V("A_tw_wraps"); i++) zs.Add(-i * pr);
            RevolveRings("Trip_rope_drum_wrap", Cd[0], Cd[1], Rd, r, zs);
            double zl = zs[zs.Count - 1], ct = 40, yb = Cd[1] - Rd - r - ct;
            Plan("Rope_clamp_trip", new List<List<Seg>> { PlanRect(Cd[0] - 60, Cd[0] + 60, zl - r - 20, zl + r + 20) }, yb, Cd[1] - (Rd - r));
            BoltsPlanDown("Bolt_joint_rope_clamp_trip", new List<double[]> { new[] { Cd[0] - 35, zl - r - 4 }, new[] { Cd[0] + 35, zl - r - 4 }, new[] { Cd[0] - 35, zl + r + 4 }, new[] { Cd[0] + 35, zl + r + 4 } }, 16, yb);
            // the rope from the drum over to the guide sheave
            var bk = TripBackRun(); Cyl("Trip_rope_back", new[] { bk[0][0], bk[0][1], 0 }, new[] { bk[1][0], bk[1][1], 0 }, 2 * r);
        }
        // guide sheave on its pin between two bracket plates hanging from a base plate
        double st0 = V("A_trip_boom_s"), ns = -BoomH(st0) - gap - r - Rs; var Cs = TripSheaveC();
        double gh = cont ? V("A_trip_groove_half") : r + 5;   // v06: a wide groove, as the back run leans towards its turns on the winch drum (fleet angle)
        double zq0 = gh + ft + 5, zq1 = zq0 + pt, rs = Rs + r + fh;
        Cyl("Trip_sheave", new[] { Cs[0], Cs[1], -gh }, new[] { Cs[0], Cs[1], gh }, 2 * (Rs - r));
        Cyl("Trip_sheave_flange_1", new[] { Cs[0], Cs[1], -gh - ft }, new[] { Cs[0], Cs[1], -gh }, 2 * rs);
        Cyl("Trip_sheave_flange_2", new[] { Cs[0], Cs[1], gh }, new[] { Cs[0], Cs[1], gh + ft }, 2 * rs);
        Cyl("Trip_sheave_pin", new[] { Cs[0], Cs[1], -zq1 - 20 }, new[] { Cs[0], Cs[1], zq1 + 20 }, sd);
        double sa2 = st0 - rs - 40, sb2 = st0 + rs + 40;
        Side("Trip_sheave_bracket_1", new List<List<Seg>> { bracket(sa2, sb2, st0, ns) }, zq0, zq1, false); Side("Trip_sheave_bracket_2", new List<List<Seg>> { bracket(sa2, sb2, st0, ns) }, -zq1, -zq0, false);
        Side("Trip_sheave_base", new List<List<Seg>> { basePl(sa2, sb2) }, -zq1 - 60, zq1 + 60, false);
        baseBolts("Bolt_joint_trip_sheave", sa2, sb2, zq1 + 35);
        Show(string.Format("v04 joints: dipper trip winch (motor, gearbox, drum with {0} dead wraps and a clamp) and guide sheave under the boom; rope run between them", zs.Count));
    }
    static void LowerJoints()
    {   // v04 joints: through-bolts clamp each crawler frame and its mounting pad to the carbody; a flange on each propel motor, bolted to its adapter
        if (!Joints()) return;
        double cl = V("D_track_cl_lat"), w = V("V_shoe_wid"), inset = V("A_cframe_inset"), cbW = V("D_carbody_wid") / 2 - (Connections() ? V("A_carbody_clear") : 0);
        double mx = V("A_crawler_mount_x"), my0 = V("A_crawler_mount_y0"), my1 = V("A_crawler_mount_y1"), bdc = V("A_bolt_crawler_d"); int nc = (int)V("A_bolt_crawler_n");
        double xr = CXR(), ya = CR() + V("A_pmotor_up"), gl = V("A_gearcase_len"), al = V("A_pmotor_adapter_len"), pmr = V("A_pmotor_dia") / 2, fw = V("A_flange_w"), fth = V("A_flange_t");
        foreach (int side in new[] { 1, -1 })
        {
            string sfx = side > 0 ? "_L" : "_R"; double zFrameOut = side * (cl + w / 2 - inset); int j = 0;
            foreach (double y in new[] { my0 + 200, my1 - 200 })
                for (int i = 0; i < nc; i++) { double x = -mx + 200 + i * (2 * mx - 400) / Math.Max(1, nc - 1); j++; Cyl("Bolt_joint_crawler_shank" + sfx + "_" + j, new[] { x, y, zFrameOut }, new[] { x, y, side * cbW }, bdc); }
            double zm = side * (cl - w / 2 - gl) - side * al;   // propel motor drive-end face
            Side("Flange_motor_propel" + sfx, new List<List<Seg>> { SideCircle(xr, ya, pmr + fw), SideCircle(xr, ya, pmr) }, Math.Min(zm, zm - side * fth), Math.Max(zm, zm - side * fth), false);
            var bp = new List<double[]>(); for (int i = 0; i < 8; i++) { double an = 2 * Math.PI * (i + 0.5) / 8; bp.Add(new[] { xr + (pmr + fw / 2) * Math.Cos(an), ya + (pmr + fw / 2) * Math.Sin(an) }); }
            BoltsSide("Bolt_flange_motor_propel" + sfx, bp, V("A_flange_bolt_d"), zm - side * fth, -side);
            Show("v04 joints: " + SideName("Crawler" + sfx) + " through-bolts (frame and pad to the carbody); propel motor flange and bolts");
        }
    }
    // GA checks for step 3, measured on the assembled bodies (the house is at swing 0 in the GA, so machine coordinates apply)
    static void DriveChecks(Dictionary<string, Body2> bd)
    {
        int nm = 0; foreach (var k in bd.Keys) if (System.Text.RegularExpressions.Regex.IsMatch(k, "^Motor_(hoist|swing|crowd|propel)")) nm++;
        Check("Drive motors (2 hoist, 2 swing, 1 crowd, 2 propel: M1 counts)", V("V_hoist_motor_n") + V("V_swing_motor_n") + V("V_crowd_motor_n") + V("V_propel_motor_n"), nm, 0, "motors");
        var dc = Centroid(bd["Drum_hoist"]); double rp = V("A_hdrum_pitch_dia") / 2, wDrum = 0, wShv = 0, wTan = 0; int n = 0;
        foreach (var kv in bd)
        {
            if (RopeCont()) break;   // v06: the ropes go round the drum to their clamps (ContRopeChecks)
            if (!kv.Key.StartsWith(RopeSingle() ? "Hoist_rope" : "Hoist_backfall")) continue; n++;
            var caps = CapCentres(kv.Value); if (caps.Count != 2) { wDrum = 1e9; continue; }
            var lo = caps[0][1] < caps[1][1] ? caps[0] : caps[1]; var up = caps[0][1] < caps[1][1] ? caps[1] : caps[0];
            if (RopeSingle())
            {   // one rope body: its drum end and the direction it leaves the drum (end-face normal)
                double e0 = Math.Abs(Math.Sqrt(Math.Pow(caps[0][0] - dc[0], 2) + Math.Pow(caps[0][1] - dc[1], 2)) - rp), e1 = Math.Abs(Math.Sqrt(Math.Pow(caps[1][0] - dc[0], 2) + Math.Pow(caps[1][1] - dc[1], 2)) - rp);
                lo = e0 < e1 ? caps[0] : caps[1]; wDrum = Math.Max(wDrum, Math.Min(e0, e1)); double[] nrm = null;
                foreach (var o in (object[])kv.Value.GetFaces()) { var f = (Face2)o; if (!((Surface)f.GetSurface()).IsPlane()) continue; var x = (double[])f.GetBox(); if (Math.Abs((x[0] + x[3]) / 2 / MM - lo[0]) < 1 && Math.Abs((x[1] + x[4]) / 2 / MM - lo[1]) < 1) nrm = (double[])f.Normal; }
                if (nrm == null) { wTan = 1e9; continue; }
                double rx1 = lo[0] - dc[0], ry1 = lo[1] - dc[1], rl1 = Math.Sqrt(rx1 * rx1 + ry1 * ry1), nl = Math.Sqrt(nrm[0] * nrm[0] + nrm[1] * nrm[1]);
                wTan = Math.Max(wTan, Math.Abs(Math.Asin(Math.Max(-1, Math.Min(1, (nrm[0] * rx1 + nrm[1] * ry1) / (nl * rl1))))) * 180 / Math.PI);
                continue;
            }
            var shv = Centroid(bd[up[2] > 0 ? SideName("Sheave_L") : SideName("Sheave_R")]);
            wDrum = Math.Max(wDrum, Math.Abs(Math.Sqrt(Math.Pow(lo[0] - dc[0], 2) + Math.Pow(lo[1] - dc[1], 2)) - rp));
            wShv = Math.Max(wShv, Math.Abs(Math.Sqrt(Math.Pow(up[0] - shv[0], 2) + Math.Pow(up[1] - shv[1], 2)) - RopeR()));
            double ux = up[0] - lo[0], uy = up[1] - lo[1], ul = Math.Sqrt(ux * ux + uy * uy), rx = lo[0] - dc[0], ry = lo[1] - dc[1], rl = Math.Sqrt(rx * rx + ry * ry);
            wTan = Math.Max(wTan, Math.Abs(Math.Asin(Math.Max(-1, Math.Min(1, (ux * rx + uy * ry) / (ul * rl))))) * 180 / Math.PI);
        }
        if (!RopeCont())
        {
            Check(RopeSingle() ? "Hoist ropes found, each running from the drum (one body per line)" : "Hoist back falls found (drum to sheave)", RopeWrap() ? HoistLats().Length : 2, n, 0, "ropes");
            Check(RopeSingle() ? "Rope leaves the drum on its pitch circle (worst rope)" : "Back fall lower end on the drum pitch circle (worst rope)", 0, wDrum, 1, "mm");
            if (!RopeSingle()) Check("Back fall upper end on the sheave pitch circle (worst rope)", 0, wShv, 1, "mm");
            Check(RopeSingle() ? "Rope leaves the drum on a tangent (worst angle error)" : "Back fall leaves the drum on a tangent (worst angle error)", 0, wTan, 0.1, "deg");
        }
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
            new KeyValuePair<string, double[]>("Drum_rope_wrap", new double[] { 0.72, 0.12, 0.10 }), new KeyValuePair<string, double[]>("Hoist_motor_shaft", new double[] { 0.50, 0.50, 0.50 }),
            new KeyValuePair<string, double[]>("Trip_drum_shaft", new double[] { 0.50, 0.50, 0.50 }), new KeyValuePair<string, double[]>("Trip_motor_shaft", new double[] { 0.50, 0.50, 0.50 }),
            new KeyValuePair<string, double[]>("Aux_winch_shaft", new double[] { 0.50, 0.50, 0.50 }), new KeyValuePair<string, double[]>("Rope_clamp", new double[] { 0.35, 0.35, 0.35 }),
            new KeyValuePair<string, double[]>("Bearing_", new double[] { 0.30, 0.30, 0.30 }), new KeyValuePair<string, double[]>("Trip_sheave", new double[] { 0.45, 0.45, 0.45 }),
            new KeyValuePair<string, double[]>("Trip_winch", new double[] { 0.25, 0.25, 0.25 }), new KeyValuePair<string, double[]>("Trip_lever", new double[] { 0.55, 0.55, 0.55 }),
            new KeyValuePair<string, double[]>("Trip_rope_socket", new double[] { 0.45, 0.45, 0.45 }), new KeyValuePair<string, double[]>("Door_lever", new double[] { 0.45, 0.45, 0.45 }),
            new KeyValuePair<string, double[]>("Latch_return_spring", new double[] { 0.80, 0.62, 0.12 }),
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
        { "Drum_rope_wrap", "Alloy Steel", "steel wire rope (dead wraps on the hoist drum)" }, { "Trip_rope_drum_wrap", "Alloy Steel", "steel wire rope (dead wraps on the trip winch drum)" },
        { "Trip_rope_socket", "Cast Alloy Steel", "cast steel rope socket" }, { "Rope_clamp", "Plain Carbon Steel", "rope clamp plate (steel)" },
        { "Bearing_", "Gray Cast Iron", "cast-iron bearing housing; rolling bearing not modelled" },
        { "Hoist_motor_shaft", "AISI 4340 Steel, normalized", "forged alloy-steel drive shaft" }, { "Trip_drum_shaft", "AISI 4340 Steel, normalized", "alloy-steel shaft" },
        { "Trip_motor_shaft", "AISI 4340 Steel, normalized", "alloy-steel shaft" }, { "Aux_winch_shaft", "AISI 4340 Steel, normalized", "alloy-steel shaft" },
        { "Trip_sheave_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Trip_sheave", "Cast Carbon Steel", "cast steel guide sheave" },
        { "Trip_winch", "Plain Carbon Steel", "fabricated winch frame (steel plate)" },
        { "Trip_lever_eye_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" }, { "Trip_lever_link_pin", "AISI 4340 Steel, normalized", "alloy-steel pin" },
        { "Trip_lever", "Cast Alloy Steel", "cast steel bell crank" }, { "Door_lever_pin", "AISI 4340 Steel, normalized", "alloy-steel pivot pin" },
        { "Door_lever_lug", "Cast Alloy Steel", "steel lug welded to the door" }, { "Latch_return_spring", "Alloy Steel", "spring steel torsion spring" },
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
    static void AddMateEnt(AssemblyDoc ad, string label, swMateType_e type, Entity a, Entity b, double dist)
    {   // as AddMate, for faces or edges picked from the components' bodies
        doc.ClearSelection2(true);
        var sd = (SelectData)((SelectionMgr)doc.SelectionManager).CreateSelectData(); sd.Mark = 1;
        bool s1 = a.Select4(false, sd), s2 = b.Select4(true, sd);
        int err = -1; object m = null;
        try { m = ad.AddMate5((int)type, (int)swMateAlign_e.swMateAlignCLOSEST, false, dist * MM, 0, 0, 1, 1, 0, 0, 0, false, false, 0, out err); } catch (Exception ex) { Log("  mate error: " + ex.Message); }
        bool ok = m != null && err == (int)swAddMateError_e.swAddMateError_NoError;
        if (ok)
        {
            Feature last = null, f = (Feature)doc.FirstFeature();
            while (f != null) { if (f.GetTypeName2() == "MateGroup") { var sub = (Feature)f.GetFirstSubFeature(); while (sub != null) { last = sub; sub = (Feature)sub.GetNextSubFeature(); } } f = (Feature)f.GetNextFeature(); }
            if (last != null) { string nm = "Mate_" + (mateFeats.Count + 1) + "_" + System.Text.RegularExpressions.Regex.Replace(label, "[^A-Za-z0-9]+", "_").Trim('_'); try { last.Name = nm; } catch { } mateFeats.Add(last); }
        }
        mateRows.Add(string.Format("| {0} | {1} [{2:0} mm] | {3} |", label, type.ToString().Replace("swMate", ""), dist, ok ? "ok" : "**failed (error " + err + ", selected " + s1 + "/" + s2 + ")**"));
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
        double O3y = O3[1], qLo = QLo(), qHi = QHi(), dLo = DLo(), dHi = DHi();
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
        StageLower(); LowerPinsBolts(); LowerDrives(); LowerConnections(); LowerJoints();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        OffsetPlane("Tumbler_x", "Right Plane", xr); OffsetPlane("Idler_x", "Right Plane", xf); OffsetPlane("Wheel_y", "Top Plane", r);
        AxisFromPlanes("Tumbler_axis", "Tumbler_x", "Wheel_y"); AxisFromPlanes("Idler_axis", "Idler_x", "Wheel_y");
        OffsetPlane("Track_plane_right", "Front Plane", cl); OffsetPlane("Track_plane_left", "Front Plane", -cl);
        foreach (var tp in new[] { "Track_plane_right", "Track_plane_left" })
        {   // closed belt pitch path on each crawler: the chain pattern of the saved assembly runs along it (method from the user's tank-track video)
            Draw(tp, new List<List<Seg>> { Stadium(xr, xf, r, rp) }); doc.SketchManager.InsertSketch(true);
            var bpf = (Feature)doc.FeatureByPositionReverse(0); bpf.Name = tp == "Track_plane_right" ? "Belt_path_right" : "Belt_path_left";
            // hidden here in the part: no feature uses it, so SolidWorks would show it in every assembly that holds this part (hiding it from
            // the assembly did not stay); the API can still select it as the chain pattern path
            doc.ClearSelection2(true); bpf.Select2(false, 0); doc.BlankSketch(); doc.ClearSelection2(true);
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
        StageUpperWorks(); StageBoom(); StageShipperShaft(); StageSuspensionRopes(); UpperPinsBolts(); UpperDrives(); UpperConnections(); UpperJoints(); StageTripBoom();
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
        if (Joints() && TripMech()) OffsetPlane("Door_stop_ref", "Right Plane", O3[0] + D4 - 2000);   // door limit reference 2 m behind the back wall (unambiguous)
    }
    static void DoorPart()
    {
        var hp = HingePt();
        StageDoor(0); Show("Dipper door and latch (moving part)");
        if (Joints() && TripMech()) StageDoorLever();
        OffsetPlane("Hinge_x", "Right Plane", hp[0]); OffsetPlane("Hinge_y", "Top Plane", hp[1]); AxisFromPlanes("Hinge_axis", "Hinge_x", "Hinge_y");
        if (Joints() && TripMech())
        {   // mate references: the door's lower rear edge (opening limit), the bell crank pivot, and a plane 100 mm under it (crank limit)
            var pd = Hnd(D4 - V("A_door_t"), DipBot()); var P = LeverPivot();
            OffsetPlane("Door_bot_x", "Right Plane", pd[0]); OffsetPlane("Door_bot_y", "Top Plane", pd[1]); AxisFromPlanes("Door_bot_axis", "Door_bot_x", "Door_bot_y");
            OffsetPlane("Lever_x", "Right Plane", P[0]); OffsetPlane("Lever_y", "Top Plane", P[1]); AxisFromPlanes("Lever_axis", "Lever_x", "Lever_y");
            OffsetPlane("Lever_ref", "Top Plane", P[1] - 1000);   // 1 m under the pivot: the crank (300 mm arm) cannot reach the mate's other-side solution
        }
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
        BAIL = BailRef();   // also set by StageDipper3 / StageDipper5 when the front is rebuilt (same formula)
        ModelDoc2 pdLower, pdShoe, pdTum, pdIdl, pdUpper, pdSaddle, pdFront, pdDoor, pdGround = null;
        string pLower = PartOrReuse(pdir, "WK20_lower_works" + sfx, Cat(BELT, "LowerPart", "StageLower", "LowerPinsBolts", "PinsBolts", "Hex", "BoltsPlan", "BoltsSide", "LowerDrives", "Drives", "PlanCircle", "Connections", "LowerConnections", "LowerJoints", "Joints", "SideCircle"), "", LowerPart, out pdLower);
        string pShoe = PartOrReuse(pdir, "WK20_track_shoe" + sfx, Cat(BELT, "ShoePart"), "", ShoePart, out pdShoe);
        string pTumbler = PartOrReuse(pdir, "WK20_crawler_drive_tumbler" + sfx, Cat(BELT, "TumblerPart"), "", TumblerPart, out pdTum);
        string pIdler = PartOrReuse(pdir, "WK20_crawler_front_idler" + sfx, Cat(BELT, "IdlerPart"), "", IdlerPart, out pdIdl);
        string pUpper = PartOrReuse(pdir, "WK20_upper_works_house_boom" + sfx, new[] { "UpperPart", "StageUpperWorks", "StageBrand", "RailingLoops", "StageBoom", "BoomH", "StageShipperShaft", "StageSuspensionRopes", "UpperPinsBolts", "PinsBolts", "Hex", "BoltsSide", "Keeper", "Corners",
            "UpperDrives", "Drives", "DrumC", "PlanCircle", "UpperTangent", "BackfallLine", "RoofOpening", "SwingUnit", "HouseShell", "Caliper",
            "RopeWrap", "SheavePulley", "HoistLats", "RopeR", "Pinions", "Connections", "UpperConnections", "BaseFlange", "RingFlange", "CaliperFront", "BoltsPlan",
            "Joints", "UpperJoints", "StageTripBoom", "TripRopeR", "TripSheaveR", "TripDrumR", "TripSheaveC", "TripDrumC", "TripBackRun", "RevolveRings", "BoltsPlanDown", "HeadsAlong", "SideCircle", "TripMech",
            "BoomJoint", "BjEyeZ", "StageBoomBox", "RopeSingle", "RopeCont" },
            "brand=" + Brand, UpperPart, out pdUpper);
        // v06 G_rope_cont: the hoist and trip drums turn with their ropes, so they are their own parts
        ModelDoc2 pdHDrum = null, pdTDrum = null; string pHDrum = null, pTDrum = null;
        if (RopeCont())
        {
            string[] RCM = { "RopeCont", "RopeSingle", "RopeWrap", "Drives", "Joints", "TripMech", "BoltsPlanDown", "Hex" };
            pHDrum = PartOrReuse(pdir, "WK20_hoist_drum" + sfx, Cat(RCM, "HoistDrumPart", "DrumC", "HoistWinding", "HoistLats"), "", HoistDrumPart, out pdHDrum);
            pTDrum = PartOrReuse(pdir, "WK20_trip_drum" + sfx, Cat(RCM, "TripDrumPart", "TripDrumC", "TripDrumR", "TripRopeR", "TripAnchorZ", "BoomH"), "", TripDrumPart, out pdTDrum);
        }
        string pSaddle = PartOrReuse(pdir, "WK20_saddle_blocks" + sfx, new[] { "SaddlePart", "StageSaddles", "Pinions" }, "", SaddlePart, out pdSaddle);
        // v04 G_dipper5: handle, dipper and pitch braces are three parts joined by pins (before: one rigid "dipper and handle" part)
        string[] D5M = { "Dipper5", "DipBot", "DoorTop", "D5", "D5L", "D5A", "D5Poly", "D5Ang", "D5HeelC", "D5Arc", "D5Lip", "LipL", "D5TopFront", "D5Toward", "D5Mid",
            "D5TopDir", "D5TopIn", "DipPitch", "PitchLoc", "D5Bail", "D5Brace1", "D5Brace0", "D5TipB", "BailFree", "BailLine", "BraceAdj", "BraceEnds" };
        string pFront; ModelDoc2 pdDip = null, pdBr = null, pdBrT = null, pdBail = null; string pDip = null, pBr = null, pBrT = null, pBail = null;
        if (Dipper5())
        {
            pFront = PartOrReuse(pdir, "WK20_handle" + sfx, Cat(D5M, "HandlePart5", "StageHandle", "StageHandleBraceLugs"), "", HandlePart5, out pdFront);
            pDip = PartOrReuse(pdir, "WK20_dipper" + sfx, Cat(D5M, "DipperPart5", "StageDipper5", "StageBail5", "HingePt", "StageLatchKeeper", "TripMech", "Joints", "FrontPinsBolts", "PinsBolts", "Hex", "BoltsSide",
                "Keeper", "Corners", "BailRef"), "", DipperPart5, out pdDip);
            // v04 G_brace_adjust: the braces as rods (handle end) and tubes with their adjusters (dipper end); before: one rigid braces part
            if (BraceAdj())
            {
                pBr = PartOrReuse(pdir, "WK20_pitch_brace_rods" + sfx, Cat(D5M, "BraceRodsPart5", "StageBraceHalf5"), "", BraceRodsPart5, out pdBr);
                pBrT = PartOrReuse(pdir, "WK20_pitch_brace_tubes" + sfx, Cat(D5M, "BraceTubesPart5", "StageBraceHalf5"), "", BraceTubesPart5, out pdBrT);
            }
            else pBr = PartOrReuse(pdir, "WK20_pitch_braces" + sfx, Cat(D5M, "BracePart5", "StageBraces5"), "", BracePart5, out pdBr);
            // v04 G_bail_free: the bail with its equalizer is its own part, turning on the bail pins
            if (BailFree()) pBail = PartOrReuse(pdir, "WK20_bail" + sfx, Cat(D5M, "BailPart5", "StageBail5", "BailRef", "PinsBolts", "Hex", "BoltsSide", "Keeper", "Corners"), "", BailPart5, out pdBail);
        }
        else pFront = PartOrReuse(pdir, "WK20_dipper_and_handle" + sfx, new[] { "FrontPart", "StageHandle", "StageDipper", "StageDipper3", "StageDoor", "StageTripRope", "HingePt", "LatchPt", "TripBoomPt", "BoomH", "FrontPinsBolts", "PinsBolts", "Hex", "BoltsSide", "Keeper", "Corners", "TripMech", "StageLatchKeeper", "Dipper5", "DipBot", "DoorTop" },
            "", FrontPart, out pdFront);
        string pDoor = PartOrReuse(pdir, "WK20_dipper_door" + sfx, new[] { "DoorPart", "StageDoor", "HingePt", "TripMech", "Joints", "StageDoorLever", "LeverS", "LeverPivot", "SideCircle", "Dipper5", "DipBot", "DoorTop" }, "", DoorPart, out pdDoor);
        ModelDoc2 pdLatch = null; string pLatch = TripMech() ? PartOrReuse(pdir, "WK20_dipper_latch_bar" + sfx, new[] { "LatchBarPart", "StageLatchBar", "TripMech", "Joints", "Dipper5", "DipBot" }, "", LatchBarPart, out pdLatch) : null;
        ModelDoc2 pdLever = null; string pLever = TripMech() && Joints() ? PartOrReuse(pdir, "WK20_dipper_trip_lever" + sfx, new[] { "TripLeverPart", "StageTripLever", "LeverS", "LeverLink", "LeverPivot", "LeverEye", "TripMech", "Joints", "Dipper5", "DipBot" }, "", TripLeverPart, out pdLever) : null;
        string pGround = ga ? null : PartOrReuse(pdir, "WK20_ground" + sfx, new[] { "GroundPart" }, "", GroundPart, out pdGround);
        bool dig = !ga && Dig();
        ModelDoc2 pdBank = null, pdPay = null, pdTruck = null; string pBank = null, pPay = null, pTruck = null;
        if (dig)
        {   // v04 dig and dump (motion study only): the bank, payload layers (dipper frame) and a haul truck with its load and the dump stream
            string[] DIGM = Cat(D5M, "D5TipB", "TipLocal", "AtPose", "BankXFace", "BankXPath", "CutSlotW", "CutBands", "BankCutVolume", "DumpOpening", "CutTop", "CutEase", "CoalPile", "StageCoalLumps");
            pBank = PartOrReuse(pdir, "WK20_dig_bank" + sfx, Cat(DIGM, "BankPart"), "", BankPart, out pdBank);
            bool coal = CoalPile(); var mat = coal ? new[] { 0.14, 0.14, 0.15 } : new[] { 0.72, 0.64, 0.50 };   // coal or overburden
            if (partsBuilt.Contains("WK20_dig_bank" + sfx)) Tint(pdBank, nm => nm == "Bank_floor" ? new[] { 0.45, 0.42, 0.36 } : nm.StartsWith("Bank_lump") ? (coal ? new[] { 0.24, 0.24, 0.26 } : new[] { 0.62, 0.56, 0.46 })
                : nm.StartsWith("Bank_cut") ? (coal ? new[] { 0.17, 0.17, 0.18 } : new[] { 0.80, 0.70, 0.52 }) : (coal ? new[] { 0.09, 0.09, 0.10 } : new[] { 0.56, 0.50, 0.42 }));
            pPay = PartOrReuse(pdir, "WK20_dipper_payload" + sfx, Cat(DIGM, "PayloadPart", "D5CavityLoop", "ClipPoly", "PolyArea", "LipB"), "", PayloadPart, out pdPay);
            if (partsBuilt.Contains("WK20_dipper_payload" + sfx)) Tint(pdPay, nm => mat);
            pTruck = PartOrReuse(pdir, "WK20_haul_truck" + sfx, Cat(DIGM, "TruckPart"), "", TruckPart, out pdTruck);
            if (partsBuilt.Contains("WK20_haul_truck" + sfx)) Tint(pdTruck, nm => nm.StartsWith("Truck_tyre") ? new[] { 0.08, 0.08, 0.08 } : nm == "Truck_load" || nm == "Dump_stream" ? mat
                : nm == "Truck_chassis" || nm == "Truck_engine" || nm == "Truck_body_bolster" ? new[] { 0.25, 0.25, 0.25 } : nm == "Truck_cab" ? new[] { 0.85, 0.85, 0.82 } : new[] { 0.95, 0.74, 0.06 });
        }
        Log(string.Format("Parts: {0} reused ({1}), {2} built ({3})", partsReused.Count, string.Join(", ", partsReused.ToArray()), partsBuilt.Count, string.Join(", ", partsBuilt.ToArray())));
        D4 = dRef; MOTION = true;
        var hp = HingePt(); var latchRef = LatchPt(); var tripRef = TripBoomPt();
        // v04 joints: the trip rope ends at the bell crank's eye and runs over the guide sheave (not to a fixed point on the boom)
        bool crank = pLever != null; if (crank) latchRef = LeverEye(); var pivRef = crank ? LeverPivot() : null;
        Func<string, double, Feature> ropePart = (nm, dia) =>
        {
            NewPart(); doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
            doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, dia / 2 * MM);
            var rf = Extrude(0, 1000, false); Name(rf, FeatBodies(rf), nm); return rf;
        };
        Func<Feature, Dimension> lenDim = (rf) => { var dim = (Dimension)rf.Parameter("D1"); if (dim == null) throw new Exception("rope length dimension not found: " + rf.Name); return dim; };
        // ropes are driven parts (length set by the pose), so each assembly keeps its own pair next to it; they take a second to make
        Feature ropeFeat = null, tripFeat = null; Dimension wrapDim = null, tripWrapDim = null, ropeDim = null, tripDim = null; ModelDoc2 pdRope, pdTrip; string pRope, pTrip;
        // v06: the bell crank eye for a pose (upper-works frame), as the cycle places it: handle turn and crowd, dipper pitch, door, crank
        Xf Rp0 = XI(); if (Dipper5()) { var hpw0 = Hnd(dRef - V("A_hpin_s"), 0); Rp0 = XRotZ(DipPitch(), hpw0[0], hpw0[1]); }
        var latch30 = new double[] { latchRef[0], latchRef[1], 0 };
        Func<double, double, double, double, double[]> eyeAt = (qd, d4e, door, lt) => Apply(Mul(Mul(XRotZ(qd * Math.PI / 180, O3[0], O3[1]), XTrans(d4e - dRef, 0, 0)),
            Mul(Rp0, crank ? Mul(XRotZ(-door * Math.PI / 180, hp[0], hp[1]), XRotZ(LeverTurn(lt), pivRef[0], pivRef[1])) : XRotZ(-door * Math.PI / 180, hp[0], hp[1]))), latch30);
        if (RopeCont())
        {   // v06: one body per rope, made at the reference pose here and rebuilt at every pose
            RopeLayout(eyeAt);
            double[] bu0 = BAIL;
            if (BailFree()) { var bq = D5(D5Bail(0, 0)); var Pb = Apply(Rp0, new[] { bq[0], bq[1], 0.0 }); bu0 = BailLine(P2(Pb[0], Pb[1]))[1]; }
            NewPart(); pdRope = doc; NewPart(); pdTrip = doc;
            RebuildRopes(pdRope, HoistState(bu0), pdTrip, TripState(eyeAt(0, dRef, 0, 0)));
            doc = pdRope; part = (PartDoc)pdRope; pRope = SavePart(dir, "WK20_hoist_ropes" + ropeSfx);
            doc = pdTrip; part = (PartDoc)pdTrip; pTrip = SavePart(dir, "WK20_trip_rope" + ropeSfx);
        }
        else
        {
            if (RopeWrap()) ropeFeat = WrapRopePart(out wrapDim); else ropeFeat = ropePart("Hoist_rope", V("A_hoist_rope_dia"));
            pdRope = doc; pRope = SavePart(dir, "WK20_hoist_ropes" + ropeSfx); ropeDim = lenDim(ropeFeat);
            if (crank) tripFeat = TripWrapRopePart(latchRef, out tripWrapDim); else tripFeat = ropePart("Trip_rope", V("A_trip_dia"));
            pdTrip = doc; pTrip = SavePart(dir, "WK20_trip_rope" + ropeSfx); tripDim = lenDim(tripFeat);
        }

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
        var cLever = pLever == null ? null : insert(pLever);
        var cDip = pDip == null ? null : insert(pDip); var cBr = pBr == null ? null : insert(pBr);
        var cBrT = pBrT == null ? null : insert(pBrT); var cBail = pBail == null ? null : insert(pBail);
        var cHost = cDip ?? cFront;   // the part the door hangs on
        Func<Component2, string, Entity> cylOf = (comp, bn) =>
        {   // the cylindrical face of a component's body (pins, rods), in the assembly
            object bi; var arr = (object[])comp.GetBodies3((int)swBodyType_e.swSolidBody, out bi);
            foreach (var o in arr) { var bb = (Body2)o; if (bb.Name != bn) continue; foreach (var fo in (object[])bb.GetFaces()) { var fc = (Face2)fo; if (((Surface)fc.GetSurface()).IsCylinder()) return (Entity)fc; } }
            throw new Exception("no cylindrical face on " + bn + " in " + comp.Name2);
        };
        // v04 G_bail_free: the turn of the bail about its pins (dipper part frame) that puts it in line with the rope, given the dipper part's
        // placement in the upper-works frame (Tloc * Rp); the bail is built with its arms along a = (sin p, cos p)
        var bp0 = cBail != null ? D5(D5Bail(0, 0)) : null;
        Func<Xf, Xf> bailTurn = (TlR) =>
        {
            var P = Apply(TlR, new[] { bp0[0], bp0[1], 0.0 }); var BL = BailLine(P2(P[0], P[1]));
            var a = Apply(new Xf { R = TlR.R, t = new double[3] }, new[] { Math.Sin(DipPitch()), Math.Cos(DipPitch()), 0.0 });
            return XRotZ(Math.Atan2(BL[0][1] - P[1], BL[0][0] - P[0]) - Math.Atan2(a[1], a[0]), bp0[0], bp0[1]);
        };
        // v04 G_dipper5: the dipper, door, latch bar and bell crank are built before pitching; Rp turns them about the handle pins to the
        // pitch the braces hold. They are placed there before any mate is added, so every mate is already satisfied when it is made.
        Xf Rp = XI();
        if (cDip != null) { var hpw = Hnd(dRef - V("A_hpin_s"), 0); Rp = XRotZ(DipPitch(), hpw[0], hpw[1]); foreach (var cc in new[] { cDip, cDoor, cLatch, cLever }) if (cc != null) cc.Transform2 = ToSw(Rp); }
        if (cBail != null) cBail.Transform2 = ToSw(Mul(Rp, bailTurn(Rp)));
        // the belt pitch paths (Belt_path_right/left) are hidden in the lower works part itself (LowerPart); hiding them from here did not stay
        var cWheels = new List<Component2>(); var wheelDefs = new List<double[]>();   // {x centre, side (+1 right = +Z), 0 tumbler / 1 idler}
        foreach (int side in new[] { 1, -1 }) { cWheels.Add(insert(pTumbler)); wheelDefs.Add(new double[] { xr, side, 0 }); }
        foreach (int side in new[] { 1, -1 }) { cWheels.Add(insert(pIdler)); wheelDefs.Add(new double[] { xf, side, 1 }); }
        var cShoes = new List<Component2>(); var shoeDefs = new List<int[]>();
        foreach (int side in new[] { 1, -1 }) for (int i = 0; i < ns; i++) { cShoes.Add(insert(pShoe)); shoeDefs.Add(new[] { side, i }); }
        Log("inserted " + (cShoes.Count) + " track shoes, " + cWheels.Count + " wheels");
        var ropeLats = HoistLats(); var cRopes = new List<Component2>();
        if (RopeCont()) cRopes.Add(insert(pRope)); else foreach (var rl0 in ropeLats) cRopes.Add(insert(pRope));   // v06: one part holds the four rope lines
        var cTrip = insert(pTrip);
        Component2 cHDrum = pHDrum != null ? insert(pHDrum) : null, cTDrum = pTDrum != null ? insert(pTDrum) : null;
        Component2 cBank = null, cPay = null, cTruck = null; Xf Ttruck = XI();
        if (dig)
        {   // the bank in the machine's start frame; the payload moves with the dipper; the truck stands under the open dipper at swing 90 deg
            // (swing +90 turns the machine's front to world -Z)
            cBank = insert(pBank); cPay = insert(pPay); cPay.Transform2 = ToSw(Rp); cTruck = insert(pTruck);
            Ttruck = XTrans(0, 0, -DumpOpening()[0]); cTruck.Transform2 = ToSw(Ttruck);
            foreach (var cc in new[] { cBank, cTruck }) { adoc.ClearSelection2(true); cc.Select4(false, null, false); ad.FixComponent(); }
            adoc.ClearSelection2(true);
        }
        adoc.ClearSelection2(true); (ga ? cLower : cGround).Select4(false, null, false); ad.FixComponent(); adoc.ClearSelection2(true);   // GA: lower works fixed
        double O3y = O3[1], qLo = QLo(), qHi = QHi(), dLo = DLo(), dHi = DHi();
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
        if (cDip != null)
        {   // v04 G_dipper5: the dipper turns on the handle pins; the two pitch braces (pinned at both ends) fix its angle
            AddMate(ad, "Dipper: handle-to-dipper pins", swMateType_e.swMateCOINCIDENT, CF(cFront, "Hpin_axis"), CF(cDip, "Hpin_axis"), 0, 0, 0);
            AddMate(ad, "Dipper: centre plane", swMateType_e.swMateCOINCIDENT, CF(cFront, "Front Plane"), CF(cDip, "Front Plane"), 0, 0, 0);
            AddMate(ad, "Pitch braces: handle-end pins", swMateType_e.swMateCOINCIDENT, CF(cFront, "Brace0_axis"), CF(cBr, "Brace0_axis"), 0, 0, 0);
            AddMate(ad, "Pitch braces: centre plane", swMateType_e.swMateCOINCIDENT, CF(cFront, "Front Plane"), CF(cBr, "Front Plane"), 0, 0, 0);
            if (cBrT == null) AddMate(ad, "Pitch braces: dipper-end pins (brace length sets the pitch)", swMateType_e.swMateCOINCIDENT, CF(cDip, "Brace1_axis"), CF(cBr, "Brace1_axis"), 0, 0, 0);
            else
            {   // v04 adjustable braces: the tubes pin to the dipper, the rods slide in them, and the length between the end pins sets the pitch
                var be = BraceEnds(); double Lb = Math.Sqrt(Math.Pow(be[1][0] - be[0][0], 2) + Math.Pow(be[1][1] - be[0][1], 2));
                AddMate(ad, "Pitch brace tubes: dipper-end pins", swMateType_e.swMateCOINCIDENT, CF(cDip, "Brace1_axis"), CF(cBrT, "Brace1_axis"), 0, 0, 0);
                try { AddMateEnt(ad, "Pitch braces: rod slides in its tube", swMateType_e.swMateCONCENTRIC, cylOf(cBr, SideName("Pitch_brace_rod_L")), cylOf(cBrT, SideName("Pitch_brace_tube_L")), 0); }
                catch (Exception ex) { Log("brace slide mate not made: " + ex.Message); mateRows.Add("| Pitch braces: rod slides in its tube | CONCENTRIC | **not made (" + ex.Message + ")** |"); }
                AddMate(ad, "Pitch braces: length between pins (sets the pitch; change it to re-pitch the dipper)", swMateType_e.swMateDISTANCE, CF(cBr, "Brace0_axis"), CF(cBrT, "Brace1_axis"), Lb, 0, 0);
            }
            if (cBail != null)
            {   // v04 free bail: it turns on the bail pins; the rope tension lines it up (the scripted cycle sets that angle)
                AddMate(ad, "Bail: turns on its side pins", swMateType_e.swMateCOINCIDENT, CF(cDip, "Bailpin_axis"), CF(cBail, "Bailpin_axis"), 0, 0, 0);
                AddMate(ad, "Bail: centre plane", swMateType_e.swMateCOINCIDENT, CF(cDip, "Front Plane"), CF(cBail, "Front Plane"), 0, 0, 0);
            }
        }
        AddMate(ad, "Door: hinge axis", swMateType_e.swMateCOINCIDENT, CF(cHost, "Hinge_axis"), CF(cDoor, "Hinge_axis"), 0, 0, 0);
        AddMate(ad, "Door: centre plane", swMateType_e.swMateCOINCIDENT, CF(cHost, "Front Plane"), CF(cDoor, "Front Plane"), 0, 0, 0);
        if (crank)
        {   // v04 joints: the door opens only outwards, up to A_door_open (its lower rear edge's distance from the dipper's back plane);
            // the latch bar slides only along its guide in the door, up to A_latch_travel; the bell crank turns on its pivot, up to 30 deg
            var pd0 = Hnd(D4 - V("A_door_t"), DipBot()); double ao = -V("A_door_open") * Math.PI / 180, ux = pd0[0] - hp[0], uy = pd0[1] - hp[1];
            double dOpenEdge = (O3[0] + D4) - (hp[0] + ux * Math.Cos(ao) - uy * Math.Sin(ao)), trv = V("A_latch_travel"), lift = V("A_lever_l1") * Math.Sin(-LeverTurn(1));
            // every limit reference is placed far enough away that the distance mate's solution on the other side cannot be reached
            // (the first build put the door edge 80 mm on the dipper side of its reference plane and swung the door into the dipper)
            // limits carry a small margin (10 mm, 5 mm) so the scripted poses never sit exactly on a limit
            AddMate(ad, "Door: opens outwards to its stop", swMateType_e.swMateDISTANCE, CF(cHost, "Door_stop_ref"), CF(cDoor, "Door_bot_axis"), 2000 - V("A_door_t"), 2000 - dOpenEdge - 10, 2000 - V("A_door_t") + 1);
            AddMate(ad, "Latch bar: centre plane", swMateType_e.swMateCOINCIDENT, CF(cDoor, "Front Plane"), CF(cLatch, "Front Plane"), 0, 0, 0);
            AddMate(ad, "Latch bar: slides in its guide", swMateType_e.swMateCOINCIDENT, CF(cDoor, "Top Plane"), CF(cLatch, "Top Plane"), 0, 0, 0);
            AddMate(ad, "Latch bar: travel limit", swMateType_e.swMateDISTANCE, CF(cDoor, "Right Plane"), CF(cLatch, "Latch_ref"), 3000, 3000 - trv - 5, 3000 + 1);
            AddMate(ad, "Trip bell crank: pivot", swMateType_e.swMateCOINCIDENT, CF(cDoor, "Lever_axis"), CF(cLever, "Lever_axis"), 0, 0, 0);
            AddMate(ad, "Trip bell crank: centre plane", swMateType_e.swMateCOINCIDENT, CF(cDoor, "Front Plane"), CF(cLever, "Front Plane"), 0, 0, 0);
            AddMate(ad, "Trip bell crank: turn limit", swMateType_e.swMateDISTANCE, CF(cDoor, "Lever_ref"), CF(cLever, "Lever_eye_axis"), 1000, 1000 - 1, 1000 + lift + 5);
        }
        if (dig)
        {   // v04 dig: the hoist ropes hold the dipper. A distance mate from the equalizer pin to the sheave shaft (centre to centre) stands for the
            // rope: in the saved assembly, dragging the handle crowds it and the handle pitches so the rope holds; changing the mate's distance hoists
            try
            {
                if (cBail != null)
                {   // free bail: the rope runs straight through the equalizer to the bail pins, so the dipper is held at the bail pins' distance from the sheave
                    var bpw = Apply(Rp, new[] { bp0[0], bp0[1], 0.0 });
                    AddMateEnt(ad, "Hoist: the rope holds the dipper (bail pin to sheave shaft)", swMateType_e.swMateDISTANCE, cylOf(cDip, SideName("Bail_pin_L")), cylOf(cUpper, "Sheave_shaft"),
                        Math.Sqrt(Math.Pow(bpw[0] - SHV[0], 2) + Math.Pow(bpw[1] - SHV[1], 2)));
                }
                else AddMateEnt(ad, "Hoist: the rope holds the dipper (equalizer pin to sheave shaft)", swMateType_e.swMateDISTANCE, cylOf(cDip, "Equalizer_pin"), cylOf(cUpper, "Sheave_shaft"),
                    Math.Sqrt(Math.Pow(BAIL[0] - SHV[0], 2) + Math.Pow(BAIL[1] - SHV[1], 2)));
            }
            catch (Exception ex) { Log("rope mate not made: " + ex.Message); mateRows.Add("| Hoist: the rope holds the dipper | DISTANCE | **not made (" + ex.Message + ")** |"); }
        }
        for (int k = 0; k < cWheels.Count; k++)
        {
            string wn = (wheelDefs[k][2] == 0 ? "Tumbler" : "Idler") + (wheelDefs[k][1] > 0 ? " right" : " left");
            AddMate(ad, wn + ": axle", swMateType_e.swMateCOINCIDENT, CF(cLower, wheelDefs[k][2] == 0 ? "Tumbler_axis" : "Idler_axis"), CF(cWheels[k], "Wheel_axis"), 0, 0, 0);
            AddMate(ad, wn + ": track plane", swMateType_e.swMateCOINCIDENT, CF(cLower, wheelDefs[k][1] > 0 ? "Track_plane_right" : "Track_plane_left"), CF(cWheels[k], "Front Plane"), 0, 0, 0);
        }
        if (cHDrum != null)
        {   // v06: the drums turn on their axes; the scripted cycle sets the turn from the rope wound on
            AddMate(ad, "Hoist drum: axle", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Hoist_drum_axis"), CF(cHDrum, "Drum_axis"), 0, 0, 0);
            AddMate(ad, "Hoist drum: centre plane", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Front Plane"), CF(cHDrum, "Front Plane"), 0, 0, 0);
            AddMate(ad, "Trip winch drum: axle", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Trip_drum_axis"), CF(cTDrum, "Drum_axis"), 0, 0, 0);
            AddMate(ad, "Trip winch drum: centre plane", swMateType_e.swMateCOINCIDENT, CF(cUpper, "Front Plane"), CF(cTDrum, "Front Plane"), 0, 0, 0);
        }

        // ---------- 3. one pose of the whole machine ----------
        double px = 0, pz = 0, yaw = 0, prevL = 0, prevR = 0; double[] lastBelt = null;
        var bailRef = new double[] { BAIL[0], BAIL[1], 0 }; var latch3 = new double[] { latchRef[0], latchRef[1], 0 };
        var tipL = TipLocal();   // v04 G_dipper5: the pitched dipper's tooth tip
        double[] tipRef = new double[] { O3[0] + dRef + tipL[0], O3[1] + tipL[1] + HOFF, 0 };
        Xf Tm = XI(), Tup = XI(), Tsa = XI(), Tfr = XI(), Tdp = XI(), Tdo = XI(), Tloc = XI(), Tdl = XI(), Tla = XI(), Tlv = XI(), Tcr = XI(), Tbl = XI(), ThD = XI(), TtD = XI(); double ropeLen = 0, tripLen = 0, latchNow = 0; int displayFixes = 0;
        RopeState lastHS = null, lastTS = null;   // v06: the ropes' winding at the last pose
        Action<double, double, double, double, double, double, double> pose7 = null, poseCore = null;   // swing, q3, d4, door, belts L/R, latch pulled (0..1)
        Action<double, double, double, double, double, double> pose = (psi, q3, d4, door, aL, aR) => pose7(psi, q3, d4, door, aL, aR, latchNow);
        // v06 display fix (user report 2026-12-02: the hoist ropes came off the drum and the equalizer while the machine moved): the screen is
        // held while a pose is applied, because the parts move first and the ropes are rebuilt (deleted and swept again) a few seconds later.
        // It is drawn once, with the parts and the rebuilt ropes together.
        pose7 = (psi, q3, d4, door, aL, aR, latch) =>
        {
            var pv = (ModelView)adoc.ActiveView; bool pvOn = pv != null && pv.EnableGraphicsUpdate;
            if (pv != null) pv.EnableGraphicsUpdate = false;
            try { poseCore(psi, q3, d4, door, aL, aR, latch); }
            finally { if (pv != null) { pv.EnableGraphicsUpdate = pvOn; if (pvOn) adoc.GraphicsRedraw2(); } }
        };
        poseCore = (psi, q3, d4, door, aL, aR, latch) =>
        {
            latchNow = latch;
            double dL = aL - prevL, dR = aR - prevR, ds = (dL + dR) / 2, dy = (dR - dL) / B;   // exact for a constant-curvature step
            if (Math.Abs(dy) < 1e-12) { px += ds * Math.Cos(yaw); pz -= ds * Math.Sin(yaw); }
            else { double Rc = ds / dy; px += Rc * (Math.Sin(yaw + dy) - Math.Sin(yaw)); pz += Rc * (Math.Cos(yaw + dy) - Math.Cos(yaw)); yaw += dy; }
            prevL = aL; prevR = aR;
            Tm = Mul(XTrans(px, 0, pz), XRotY(yaw));
            Xf Tsw = XRotY(psi * Math.PI / 180), Tp = XRotZ(q3 * Math.PI / 180, O3[0], O3[1]), Tc = XTrans(d4 - dRef, 0, 0);
            Tup = Mul(Tm, Tsw); Tsa = Mul(Tup, Tp); Tloc = Mul(Tp, Tc); Tfr = Mul(Tup, Tloc);
            Tdl = XRotZ(-door * Math.PI / 180, hp[0], hp[1]); Tdp = Mul(Tfr, Rp); Tdo = Mul(Tdp, Tdl);   // Rp: dipper pitch (identity before G_dipper5)
            cLower.Transform2 = ToSw(Tm); cUpper.Transform2 = ToSw(Tup); cSaddle.Transform2 = ToSw(Tsa); cFront.Transform2 = ToSw(Tfr); cDoor.Transform2 = ToSw(Tdo);
            if (cDip != null) { cDip.Transform2 = ToSw(Tdp); cBr.Transform2 = ToSw(Tfr); if (cBrT != null) cBrT.Transform2 = ToSw(Tfr); }   // braces are built at the pitch, in the handle's frame
            if (cPay != null) cPay.Transform2 = ToSw(Tdp);   // the payload rides in the dipper
            if (cBail != null) { Tbl = Mul(Tdp, bailTurn(Mul(Tloc, Rp))); cBail.Transform2 = ToSw(Tbl); }   // the free bail hangs in line with the rope
            if (cLatch != null) { Tla = Mul(Tdo, XTrans(-V("A_latch_travel") * latch, 0, 0)); cLatch.Transform2 = ToSw(Tla); }   // the bar slides back along the door
            if (cLever != null) { Tcr = XRotZ(LeverTurn(latch), pivRef[0], pivRef[1]); Tlv = Mul(Tdo, Tcr); cLever.Transform2 = ToSw(Tlv); }   // the crank turns as the rope pulls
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
            var Bu = Apply(Tloc, bailRef);
            if (cBail != null) { var Pb = Apply(Mul(Tloc, Rp), new[] { bp0[0], bp0[1], 0.0 }); var BLn = BailLine(P2(Pb[0], Pb[1])); Bu = new[] { BLn[1][0], BLn[1][1], 0.0 }; }   // free bail: the equalizer where the bail lines up with the rope
            if (RopeCont())
            {   // v06: each rope rebuilt as one body for this pose (equalizer / crank eye to its clamp); the drums turn with the rope wound on
                var LuC = Apply(Mul(Tloc, Mul(Rp, Mul(Tdl, Tcr))), latch3);
                lastHS = HoistState(P2(Bu[0], Bu[1])); lastTS = TripState(P2(LuC[0], LuC[1])); ropeLen = lastHS.run; tripLen = lastTS.run;
                RebuildRopes(pdRope, lastHS, pdTrip, lastTS);
                cRopes[0].Transform2 = ToSw(Tup); cTrip.Transform2 = ToSw(Tup);
                var dcH = DrumC(); var dcT = TripDrumC(); ThD = Mul(Tup, XRotZ(lastHS.phi, dcH[0], dcH[1])); TtD = Mul(Tup, XRotZ(lastTS.phi, dcT[0], dcT[1]));
                cHDrum.Transform2 = ToSw(ThD); cTDrum.Transform2 = ToSw(TtD);
            }
            else
            {
            var Tg = Tangent(Bu);
            ropeLen = Math.Sqrt((Tg[0] - Bu[0]) * (Tg[0] - Bu[0]) + (Tg[1] - Bu[1]) * (Tg[1] - Bu[1])); double th = Math.Atan2(Tg[1] - Bu[1], Tg[0] - Bu[0]);
            ropeDim.SetSystemValue3(ropeLen * MM, (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null);
            if (wrapDim != null) wrapDim.SetSystemValue3(WrapAngle(Tg), (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null);
            pdRope.EditRebuild3();
            var Ro = wrapDim != null ? Tg : Bu;   // part origin: the tangent point (rope wrapped over the sheave) or the bail (straight rope)
            for (int ri = 0; ri < cRopes.Count; ri++) cRopes[ri].Transform2 = ToSw(Mul(Tup, Mul(XTrans(Ro[0], Ro[1], ropeLats[ri]), XRotZ(th, 0, 0))));
            // trip rope: door latch (moves with the door) to the boom. v04 joints: bell crank eye (door and crank) up to the guide sheave,
            // leaving it on a tangent and wrapped over it to the run from the winch
            var Lu = Apply(cLever != null ? Mul(Tloc, Mul(Rp, Mul(Tdl, Tcr))) : Mul(Tloc, Mul(Rp, Tdl)), latch3);
            double[] Te = tripRef; if (cLever != null) { var Td = TripDepart(Lu); Te = Td; tripWrapDim.SetSystemValue3(TripWrapAngle(Td), (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null); }
            tripLen = Math.Sqrt((Te[0] - Lu[0]) * (Te[0] - Lu[0]) + (Te[1] - Lu[1]) * (Te[1] - Lu[1])); double th2 = Math.Atan2(Te[1] - Lu[1], Te[0] - Lu[0]);
            tripDim.SetSystemValue3(tripLen * MM, (int)swSetValueInConfiguration_e.swSetValue_InThisConfiguration, null); pdTrip.EditRebuild3();
            var To = cLever != null ? Te : Lu;   // part origin: the departure tangent point (wrapped rope) or the latch (straight rope)
            cTrip.Transform2 = ToSw(Mul(Tup, Mul(XTrans(To[0], To[1], 0), XRotZ(th2, 0, 0))));
            }
            adoc.EditRebuild3(); adoc.GraphicsRedraw2();
            // v04 joints: the 2026-11-30 motion run showed the handle and dipper drawn ~16 m from their commanded place at one key frame.
            // Read back every moving component after the rebuild; if SolidWorks moved one, log which, put it back and count it.
            var watch = new List<KeyValuePair<string, KeyValuePair<Component2, Xf>>> {
                new KeyValuePair<string, KeyValuePair<Component2, Xf>>("upper", new KeyValuePair<Component2, Xf>(cUpper, Tup)), new KeyValuePair<string, KeyValuePair<Component2, Xf>>("saddle", new KeyValuePair<Component2, Xf>(cSaddle, Tsa)),
                new KeyValuePair<string, KeyValuePair<Component2, Xf>>("front", new KeyValuePair<Component2, Xf>(cFront, Tfr)), new KeyValuePair<string, KeyValuePair<Component2, Xf>>("door", new KeyValuePair<Component2, Xf>(cDoor, Tdo)) };
            if (cLatch != null) watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("latch", new KeyValuePair<Component2, Xf>(cLatch, Tla)));
            if (cLever != null) watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("crank", new KeyValuePair<Component2, Xf>(cLever, Tlv)));
            if (cDip != null) { watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("dipper", new KeyValuePair<Component2, Xf>(cDip, Tdp))); watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("braces", new KeyValuePair<Component2, Xf>(cBr, Tfr))); }
            if (cPay != null) watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("payload", new KeyValuePair<Component2, Xf>(cPay, Tdp)));
            if (cBail != null) watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("bail", new KeyValuePair<Component2, Xf>(cBail, Tbl)));
            if (cHDrum != null) { watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("hoist drum", new KeyValuePair<Component2, Xf>(cHDrum, ThD))); watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("trip drum", new KeyValuePair<Component2, Xf>(cTDrum, TtD))); }
            if (cBrT != null) watch.Add(new KeyValuePair<string, KeyValuePair<Component2, Xf>>("brace tubes", new KeyValuePair<Component2, Xf>(cBrT, Tfr)));
            var shifted = new List<string>();
            foreach (var wv in watch)
            {
                var got = (double[])((MathTransform)wv.Value.Key.Transform2).ArrayData; var want = (double[])ToSw(wv.Value.Value).ArrayData; double dm = 0;
                for (int i = 0; i < 12; i++) dm = Math.Max(dm, Math.Abs(got[i] - want[i]) * (i >= 9 ? 1 / MM : 1000));   // mm (translation) or mm per m (rotation)
                if (dm > 0.5) shifted.Add(string.Format("{0} {1:0.0}", wv.Key, dm));
            }
            if (shifted.Count > 0)
            {
                displayFixes++; if (displayFixes <= 5) Log("  SolidWorks moved component(s) after the rebuild: " + string.Join(", ", shifted.ToArray()) + " (put back)");
                foreach (var wv in watch) wv.Value.Key.Transform2 = ToSw(wv.Value.Value);
                adoc.EditRebuild3(); adoc.GraphicsRedraw2();
            }
        };
        SetMatesSuppressed(true);   // otherwise the mate solver pulls the parts back on every rebuild
        if (ga) pose(0, V("P_q3"), V("P_d4"), 0, 0, 0); else pose(0, 0, dRef, 0, 0, 0);
        SetMatesSuppressed(false); adoc.EditRebuild3();
        if (RopeCont()) FinishRopeParts(pdRope, pdTrip); else SaveRopeParts(pdRope, pdTrip);   // v04 fix: before, the rope files kept their first 1000 mm length on disk
        string asmPath = Path.Combine(dir, asmName + ".SLDASM");
        int ea = adoc.SaveAs3(asmPath, 0, 1); Log("saved assembly " + asmName + ".SLDASM: " + (ea == 0 ? "ok" : "error " + ea));
        adoc.ShowNamedView2("*Isometric", 7); adoc.ViewZoomtofit2();
        var partDocs = new List<ModelDoc2> { pdLower, pdShoe, pdTum, pdIdl, pdUpper, pdSaddle, pdFront, pdDoor, pdRope, pdTrip }; if (pdGround != null) partDocs.Add(pdGround);
        if (pdHDrum != null) { partDocs.Add(pdHDrum); partDocs.Add(pdTDrum); }
        if (pdDip != null) { partDocs.Add(pdDip); partDocs.Add(pdBr); }
        foreach (var pdx in new[] { pdBrT, pdBail }) if (pdx != null) partDocs.Add(pdx);
        if (pdLatch != null) partDocs.Add(pdLatch); if (pdLever != null) partDocs.Add(pdLever);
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
            if (cLever != null) addBodies(pdLever, cLever, same);
            if (cDip != null) { addBodies(pdDip, cDip, same); addBodies(pdBr, cBr, same); }
            if (cBrT != null) addBodies(pdBrT, cBrT, same); if (cBail != null) addBodies(pdBail, cBail, same);
            for (int k = 0; k < cWheels.Count; k++) { string s2 = wheelDefs[k][1] > 0 ? "_R" : "_L"; addBodies(wheelDefs[k][2] == 0 ? pdTum : pdIdl, cWheels[k], nm => nm + s2); }
            for (int k = 0; k < cShoes.Count; k++) { string s2 = (shoeDefs[k][0] > 0 ? "_R_" : "_L_") + (shoeDefs[k][1] + 1).ToString("00"); addBodies(pdShoe, cShoes[k], nm => (nm == "Shoe_plate" ? "Shoe" : nm) + s2); }
            if (RopeCont()) addBodies(pdRope, cRopes[0], same);   // v06: the rope part holds Hoist_rope_1..4
            else for (int k = 0; k < cRopes.Count; k++) { string s2 = "_" + (k + 1); addBodies(pdRope, cRopes[k], nm => nm + s2); }
            addBodies(pdTrip, cTrip, same);
            if (cHDrum != null) { addBodies(pdHDrum, cHDrum, same); addBodies(pdTDrum, cTDrum, same); }
            int nComp = 6 + cShoes.Count + cWheels.Count + cRopes.Count + (cLatch != null ? 1 : 0) + (cLever != null ? 1 : 0) + (cDip != null ? 2 : 0) + (cBrT != null ? 1 : 0) + (cBail != null ? 1 : 0) + (cHDrum != null ? 2 : 0);
            Log(string.Format("Assembled machine: {0} body instances from {1} components", bd.Count, nComp));
            // design pose for the checks (parts are modelled at q3 = 0; the assembly is posed at P_q3, P_d4)
            double qg = V("P_q3") * Math.PI / 180; U = P2(Math.Cos(qg), Math.Sin(qg)); NV = P2(-Math.Sin(qg), Math.Cos(qg));
            var Bw = Apply(Tloc, bailRef); var Bg = P2(Bw[0], Bw[1]); var Tgt = Tangent(Bg);
            double[] eyeG = { V("A_cab_fwd_max") - V("A_eye_back"), V("V_eye_up"), (V("A_cab_lat_min") + V("A_cab_lat_max")) / 2 };
            var res = RunChecks(bd, V("P_d4"), eyeG, Bg, Tgt, (int)V("A_teeth_n"), V("A_dip_wid") / 2, V("A_dip_n_bot"), V("A_dip_n_top"), RS);
            var tb = crank ? TripBackRun()[1] : P2(tripRef[0], tripRef[1]);   // v04 joints: the wrapped trip rope ends where the run to the winch starts
            var eyeW = Apply(Tup, Apply(crank ? Mul(Tloc, Mul(Rp, Mul(Tdl, Tcr))) : Mul(Tloc, Mul(Rp, Tdl)), latch3));
            if (RopeCont()) ContRopeChecks(bd, lastHS, lastTS, eyeW); else RopeChecks(bd, eyeW, Apply(Tup, new[] { tb[0], tb[1], 0.0 }));
            if (cBrT != null)
            {   // v04 adjustable braces: re-pitch the dipper about the handle pins by +/- A_brace_adj_range; it must clear the handle, and the brace
                // length change must stay inside the adjuster sleeve
                double rng = V("A_brace_adj_range") * Math.PI / 180, dLmax = 0; var hpw2 = Hnd(dRef - V("A_hpin_s"), 0); var be = BraceEnds(); int clash = 0;
                double L0 = Math.Sqrt(Math.Pow(be[1][0] - be[0][0], 2) + Math.Pow(be[1][1] - be[0][1], 2));
                var hm = Moved(PartBodies(pdFront), Tfr); var xh = Boxes(hm); var dipB = PartBodies(pdDip);
                foreach (double sg in new[] { -1.0, 1.0 })
                {
                    var Ra = XRotZ(sg * rng, hpw2[0], hpw2[1]); var b1n = Apply(Ra, new[] { be[1][0], be[1][1], 0.0 });
                    dLmax = Math.Max(dLmax, Math.Abs(Math.Sqrt(Math.Pow(b1n[0] - be[0][0], 2) + Math.Pow(b1n[1] - be[0][1], 2)) - L0));
                    var dm = Moved(dipB, Mul(Tfr, Mul(Ra, Rp))); var xd = Boxes(dm);
                    for (int i = 0; i < dm.Count; i++)
                    {
                        string a = dm[i].Key; if (a.StartsWith("Handle_pin") || a.StartsWith("Dipper_lug") || a.StartsWith("Keeper_handle_pin") || a.StartsWith("Bolt_keeper_handle_pin")) continue;   // the joint itself
                        for (int j = 0; j < hm.Count; j++) if (OverlapB(dm[i].Value, xd[i], hm[j].Value, xh[j]) > 1e-7) { clash++; Log("  pitch adjustment clash: " + a + "/" + hm[j].Key); }
                    }
                }
                Check(string.Format("Pitch adjustment +/-{0} deg about the handle pins: dipper clear of the handle (pairs)", V("A_brace_adj_range")), 0, clash, 0, "pairs");
                Check(string.Format("Pitch adjustment +/-{0} deg: brace length change {1:0} mm inside the adjuster sleeve (1 = yes)", V("A_brace_adj_range"), dLmax), 1, dLmax <= V("A_d5_adj_len") / 2 - 50 ? 1 : 0, 0, "");
            }
            if (RopeCont())
            {   // v06: the rope files on disk hold the ropes of the design pose (the bodies are rebuilt at every pose)
                Check("Saved hoist rope file: rope bodies on disk = design pose (volume)", PartVolume(pdRope) * 1000, SavedPartVolume(pRope) * 1000, 0.01, "litre");
                Check("Saved trip rope file: rope body on disk = design pose (volume)", PartVolume(pdTrip) * 1000, SavedPartVolume(pTrip) * 1000, 0.01, "litre");
            }
            else
            {
                Check("Saved hoist rope file: length on disk = design-pose length", ropeLen, SavedRopeLength(pRope, wrapDim != null), 1, "mm");
                Check("Saved trip rope file: length on disk = design-pose length", tripLen, SavedRopeLength(pTrip, tripWrapDim != null), 1, "mm");
            }
            if (crank && !RopeCont())
            {   // v04 joints: the rope pieces join up (measured on the built bodies): hoist back falls into their dead wraps on the drum; trip rope
                // from its dead wraps on the winch drum, over to the guide sheave, round it and down to the crank eye
                Func<double[], double[], double> d3 = (p, q) => Math.Sqrt(Math.Pow(p[0] - q[0], 2) + Math.Pow(p[1] - q[1], 2) + Math.Pow(p[2] - q[2], 2));
                var dcH = DrumC(); var ringZ = new List<double>(); int nClamp = 0, nTw = 0, matched = 0, nFall = 0;
                foreach (var kv in bd) { if (kv.Key.StartsWith("Drum_rope_wrap")) ringZ.Add(Centroid(kv.Value)[2]); if (kv.Key.StartsWith("Rope_clamp_drum")) nClamp++; if (kv.Key.StartsWith("Trip_rope_drum_wrap")) nTw++; }
                foreach (var kv in bd)
                {
                    if (!kv.Key.StartsWith(RopeSingle() ? "Hoist_rope" : "Hoist_backfall")) continue; nFall++; var cc = CapCentres(kv.Value); if (cc.Count != 2) continue;   // single rope: its lower end is the drum end
                    var lo = cc[0][1] < cc[1][1] ? cc[0] : cc[1]; double rr = Math.Sqrt(Math.Pow(lo[0] - dcH[0], 2) + Math.Pow(lo[1] - dcH[1], 2));
                    bool hit = false; foreach (var z in ringZ) if (Math.Abs(z - lo[2]) < 1 && Math.Abs(rr - V("A_hdrum_pitch_dia") / 2) < 1) hit = true; if (hit) matched++;
                }
                Check("Each hoist back fall runs on into dead wraps on the drum (measured)", nFall, matched, 0, "ropes");
                Check("Hoist ropes clamped to the drum (one bolted clamp per rope)", HoistLats().Length, nClamp, 0, "clamps");
                Log(string.Format("hoist drum: {0} dead wraps in the grooves, {1} rope clamps", ringZ.Count, nClamp));
                var backCaps = CapCentres(bd["Trip_rope_back"]); var rope = CapCentres(bd[bd.ContainsKey("Trip_rope") ? "Trip_rope" : "Trip_rope_wrap"]); var cdW = TripDrumC(); double gapS = 1e9, onDrum = 1e9;
                foreach (var b1 in backCaps) { foreach (var r1 in rope) gapS = Math.Min(gapS, d3(b1, r1)); onDrum = Math.Min(onDrum, Math.Abs(Math.Sqrt(Math.Pow(b1[0] - cdW[0], 2) + Math.Pow(b1[1] - cdW[1], 2)) - TripDrumR())); }
                Check("Trip rope: wrap over the guide sheave meets the run from the winch (gap, measured)", 0, gapS, 2, "mm");
                Check("Trip rope: run leaves the winch drum on its pitch circle (measured)", 0, onDrum, 2, "mm");
                Check("Trip rope anchored on the winch drum: dead wraps (count)", V("A_tw_wraps"), nTw, 0, "turns");
            }
            if (PinsBolts())
            {   // v04: every pin, keeper plate and bolt head the parameters ask for is in the assembled machine
                int nb = 0, nk = 0, np = 0;
                foreach (var k in bd.Keys)
                {
                    if (k.StartsWith("Bolt_") && !k.StartsWith("Bolt_flange_") && !k.StartsWith("Bolt_joint_")) nb++; if (k.StartsWith("Keeper_")) nk++;   // flange and joint bolts (v04 connections, joints) counted apart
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
            int uniq = 0; foreach (var pd in new[] { pdLower, pdUpper, pdSaddle, pdFront, pdDoor, pdShoe, pdTum, pdIdl, pdRope, pdTrip, pdLatch, pdLever, pdDip, pdBr, pdBrT, pdBail, pdHDrum, pdTDrum }) if (pd != null) uniq += ((object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false)).Length;
            try
            {
                string stp = File.ReadAllText(stem + ".STEP"); int nStep = 0, ix2 = 0;
                while ((ix2 = stp.IndexOf("MANIFOLD_SOLID_BREP", ix2, StringComparison.Ordinal)) >= 0) { nStep++; ix2++; }
                ix2 = 0; while ((ix2 = stp.IndexOf("BREP_WITH_VOIDS", ix2, StringComparison.Ordinal)) >= 0) { nStep++; ix2++; }   // v04 boom joint: the box girder is a solid with closed cells
                Log(string.Format("STEP holds {0} solid bodies ({1} unique component bodies, {2} body instances)", nStep, uniq, bd.Count));
                Check("STEP export holds every component body (unique or per instance)", 1, (nStep == uniq || nStep == bd.Count) ? 1 : 0, 0, "");
            }
            catch (Exception ex) { Log("STEP body count skipped: " + ex.Message); }
            try { int e3 = adoc.SaveAs3(stem + "_picture.png", 0, 1); Log("saved iso image: " + (e3 == 0 ? "ok" : "error " + e3)); } catch (Exception ex) { Log("iso image skipped: " + ex.Message); }
            string drwNote = "";
            try { drwNote = MakeDrawing(stem, asmPath, res.maxF, res.maxU, res.floorR); } catch (Exception ex) { drwNote = "drawing failed: " + ex.Message; Log(drwNote); }
            string head = string.Format("Assembly of {0} components from the part library `models/" + Path.GetFileName(outDir.TrimEnd(Path.DirectorySeparatorChar)) + "/3_parts` (reused unchanged: {2}; built: {3}): lower works, upper works, saddle, " + (cDip != null ? "handle, dipper, pitch braces" : "front (handle and dipper)") + ", door, {4} track shoes, {5} wheels, {6} ropes. Each part is rebuilt only when its own parameters or code change.",
                nComp, sfx, partsReused.Count == 0 ? "none" : string.Join(", ", partsReused.ToArray()), partsBuilt.Count == 0 ? "none" : string.Join(", ", partsBuilt.ToArray()), cShoes.Count, cWheels.Count, RopeCont() ? HoistLats().Length + 1 : cRopes.Count + 1);
            if (RopeCont()) head += string.Format(" v06 (user request 2026-12-02): each hoist rope line and the trip rope is one body from its far end over its sheave and round its drum to the clamp; the hoist and trip drums are their own turning parts. At the design pose: hoist {0:0.00} turns on the drum per line ({1:0.00} live), trip {2:0.00} turns ({3:0.00} live). Over the working range: {4}.",
                lastHS.N, lastHS.live, lastTS.N, lastTS.live, ropeLayoutNote);
            WriteReport(stem + "_checks.md", "# WK-20 GA assembly - build report (" + ver + ")", ver, V("P_d4"), res, bd,
                new[] { asmPath, stem + ".STEP", stem + "_picture.png", stem + "_drawing.SLDDRW", stem + "_drawing.PDF", pdir }, drwNote, head);
            closePartWindows();
            return nFail;
        }

        // ---------- 4. cycle: dig, hoist, retract, swing, dump (door opens), return (door closes), then propel and pivot ----------
        Log("=== Duty cycle and propel (live) ===");
        var lowerB = PartBodies(pdLower); var upperB = PartBodies(pdUpper); var saddleB = PartBodies(pdSaddle); var frontB = PartBodies(pdFront); var doorB = PartBodies(pdDoor);
        if (pdDip != null) { frontB.AddRange(Moved(PartBodies(pdDip), Rp)); frontB.AddRange(PartBodies(pdBr)); }   // v04 G_dipper5: handle, pitched dipper and braces move as one group (in the handle's frame)
        if (pdBrT != null) frontB.AddRange(PartBodies(pdBrT));
        var bailB = pdBail != null ? PartBodies(pdBail) : new List<KeyValuePair<string, Body2>>();   // the free bail moves on its own (Tbl)
        var shoeB = PartBodies(pdShoe); var tumB = PartBodies(pdTum); var idlB = PartBodies(pdIdl);
        double dP = V("A_propel_dist"), aPiv = B * V("A_pivot_deg") * Math.PI / 180, dOpen = V("A_door_open");
        // key poses: swing, q3, d4, door, left belt advance, right belt advance, latch pulled (0..1). v04 trip: the rope first pulls the latch
        // bar out of its catch, then the door falls open; it shuts and the bar drops back in on the way back to the face
        bool trip = cLatch != null; var latchB = trip ? PartBodies(pdLatch) : new List<KeyValuePair<string, Body2>>();
        var leverB = cLever != null ? PartBodies(pdLever) : new List<KeyValuePair<string, Body2>>();
        var keys = new List<double[]>(); var keyNames = new List<string>(); var stepsL = new List<int>(); var keyPic = new List<bool>();
        Action<double[], string, int> addKey = (kv, nm, ns2) => { keys.Add(kv); keyPic.Add(nm != null); keyNames.Add(nm == null ? "" : (keyPic.FindAll(b2 => b2).Count) + " " + nm); stepsL.Add(ns2); };
        int kProp, kDigEnd = -1, kDump = -1; double dPs = dP; List<double[]> plan = null;
        double cq = Has("A_carry_q3") ? V("A_carry_q3") : 15, cd = Has("A_carry_d4") ? V("A_carry_d4") : 7000;
        if (!dig)
        {
            addKey(new double[] { 0, -45, 7250, 0, 0, 0, 0 }, "Start: teeth at the floor", 0); addKey(new double[] { 0, -20, 8800, 0, 0, 0, 0 }, "Crowd out", 12);
            addKey(new double[] { 0, 15, 8800, 0, 0, 0, 0 }, "Hoisted through the bank", 15); addKey(new double[] { 0, 15, 7000, 0, 0, 0, 0 }, "Crowd retracted", 8);
            addKey(new double[] { 90, 15, 7000, 0, 0, 0, 0 }, "Swung 90 deg", 20);
            if (trip) addKey(new double[] { 90, 15, 7000, 0, 0, 0, 1 }, "Trip: the rope pulls the latch bar out of its catch", 4);
            addKey(new double[] { 90, 15, 7000, dOpen, 0, 0, trip ? 1 : 0 }, trip ? "Dump: the door falls open" : "Dump: door opens", 8);
            addKey(new double[] { 0, -45, 7250, 0, 0, 0, trip ? 1 : 0 }, "Back at the face, door shut", 20);   // the bar stays back until the door is shut
        }
        else
        {   // v04 dig: the pass through the bank (one frame per plan row), carry, swing over the truck, trip, dump, back to the face, down to the toe
            plan = DigPlan(); var p0 = plan[0];
            addKey(new double[] { 0, p0[2], p0[3], 0, 0, 0, 0 }, "Start: teeth at the toe of the bank", 0);
            for (int i = 1; i < plan.Count; i++)
                addKey(new double[] { 0, plan[i][2], plan[i][3], 0, 0, 0, 0 }, i == plan.Count / 2 ? "Digging: hoist and crowd drive the teeth through the bank" : i == plan.Count - 1 ? "Out of the bank, dipper full" : null, 1);
            kDigEnd = keys.Count - 1;
            addKey(new double[] { 0, cq, cd, 0, 0, 0, 0 }, "Hoisted and retracted to carry", 10);
            addKey(new double[] { 90, cq, cd, 0, 0, 0, 0 }, "Swung 90 deg over the truck", 20);
            if (trip) addKey(new double[] { 90, cq, cd, 0, 0, 0, 1 }, "Trip: the rope pulls the latch bar out of its catch", 4);
            addKey(new double[] { 90, cq, cd, dOpen, 0, 0, trip ? 1 : 0 }, "Dump: the door falls open, the load drops into the truck", 8); kDump = keys.Count - 1;
            addKey(new double[] { 0, cq, cd, 0, 0, 0, trip ? 1 : 0 }, "Swung back to the face, door shut", 20);
            // back down along the cut (the pass in reverse): lowered on an arc at fixed crowd the dipper cut ~250 mm past the dug face (run of 2026-11-30)
            var pe = plan[plan.Count - 1]; addKey(new double[] { 0, pe[2], pe[3], 0, 0, 0, 0 }, null, 8);
            for (int i = plan.Count - 2; i >= 0; i--) addKey(new double[] { 0, plan[i][2], plan[i][3], 0, 0, 0, 0 }, i == 0 ? "Lowered along the cut to the toe, latch bar back in its catch" : null, 1);
            dPs = -dP;   // propel away from the face (forward would drive the dipper into the bank)
        }
        addKey(new double[] { 0, 0, dRef, 0, 0, 0, 0 }, trip ? "Reference pose, latch bar back in its catch" : "Reference pose", 10);
        kProp = keys.Count;   // the first propel key
        addKey(new double[] { 0, 0, dRef, 0, dPs, dPs, 0 }, dig ? "Propel back from the face" : "Propel forward", 12); addKey(new double[] { 0, 0, dRef, 0, dPs, dPs + aPiv, 0 }, "Pivot left about the left crawler", 10);
        addKey(new double[] { 0, 0, dRef, 0, dPs, dPs, 0 }, "Pivot back", 10); addKey(new double[] { 0, 0, dRef, 0, 0, 0, 0 }, dig ? "Propel forward to the start" : "Propel back to the start", 12);
        var steps = stepsL.ToArray();
        // v04 dig: every key holds a hoist rope length; frames interpolate rope and crowd and solve the handle angle from the rope
        var keyRope = new double[keys.Count]; for (int k = 0; k < keys.Count; k++) keyRope[k] = RopeLen(keys[k][1] * Math.PI / 180, keys[k][2]);
        double ropeFitErr = 0, planErr = 0; int bankFrames = 0, toothBank = 0, digCut = 0;
        var bankB = dig ? PartBodies(pdBank) : new List<KeyValuePair<string, Body2>>(); var truckB = dig ? PartBodies(pdTruck) : new List<KeyValuePair<string, Body2>>();
        truckB.RemoveAll(kv => kv.Key == "Truck_load" || kv.Key == "Dump_stream");   // drawn material, not truck structure
        var payB = dig ? PartBodies(pdPay) : new List<KeyValuePair<string, Body2>>();
        var dipNames = new HashSet<string>(); if (pdDip != null) foreach (var kv in PartBodies(pdDip)) dipNames.Add(kv.Key); foreach (var kv in bailB) dipNames.Add(kv.Key);
        var hiddenCut = new HashSet<string>(); var payShown = new HashSet<string>(); double dugVol = 0, payVol = 0, payVolEnd = 0, dumpClear = double.NaN; bool loadShown = false, streamShown = false;
        var volOf = new Dictionary<string, double>(); foreach (var kv in bankB) volOf[kv.Key] = ((double[])kv.Value.GetMassProperties(1.0))[3]; foreach (var kv in payB) volOf[kv.Key] = ((double[])kv.Value.GetMassProperties(1.0))[3];
        // show or hide one body of a component (assembly context); a part-level hide is the fallback
        Action<Component2, ModelDoc2, string, bool> showBody = (comp, pd, nm, on) =>
        {
            bool done = false;
            try { object bi; var arr = (object[])comp.GetBodies3((int)swBodyType_e.swSolidBody, out bi); if (arr != null) foreach (var o in arr) { var bb = (Body2)o; if (bb.Name == nm) { bb.HideBody(!on); done = true; } } } catch { }
            if (!done) foreach (var o in (object[])((PartDoc)pd).GetBodies2((int)swBodyType_e.swSolidBody, false)) { var bb = (Body2)o; if (bb.Name == nm) bb.HideBody(!on); }
        };
        if (dig)
        {   // start of the cycle: the bank whole, the dipper empty, the truck empty
            foreach (var kv in bankB) showBody(cBank, pdBank, kv.Key, true);
            foreach (var kv in payB) showBody(cPay, pdPay, kv.Key, false);
            showBody(cTruck, pdTruck, "Truck_load", false); showBody(cTruck, pdTruck, "Dump_stream", false);
        }
        // payload layers in fill order (bottom layer first), with their volumes
        var payLayers = new List<string>(); foreach (var kv in payB) payLayers.Add(kv.Key);
        payLayers.Sort((a2, b2) => { var pa = a2.Split('_'); var pb = b2.Split('_'); int c1 = int.Parse(pa[1]).CompareTo(int.Parse(pb[1])); return c1 != 0 ? c1 : int.Parse(pa[2]).CompareTo(int.Parse(pb[2])); });
        var frameRows = new List<string>(); var clashRows = new List<string>(); var keyImgs = new List<string>();
        // v06: live turns (hoist, trip), rope lengths (hoist line 1, trip) over the cycle; drum turns from the reference pose
        var windRows = new List<string>(); double[] windMin = { 1e9, 1e9 }, windMax = { -1e9, -1e9 }, lenMin = { 1e9, 1e9 }, lenMax = { -1e9, -1e9 };
        double[] phi0 = lastHS != null ? new[] { lastHS.phi, lastTS.phi } : new[] { 0.0, 0.0 };
        int frames = 0, clashFrames = 0, shoeChecks = 0; double minTipUp = 1e9, maxTipUp = -1e9, maxReach = 0, minRope = 1e9, maxRope = 0, minTrip = 1e9, maxTrip = 0, maxCheckErr = 0, maxShownErr = 0;
        double[] leftTrackAt9 = null, leftTrackAt10 = null; double[] slipShoe0 = null, slipShoe1 = null; int slipIdx = -1;
        // a right-crawler shoe that stays on the ground run for the whole straight propel: it must not slide
        for (int i = 0; i < ns && slipIdx < 0; i++) { double uu = ((BeltU0() + i * pch) % BeltLen() + BeltLen()) % BeltLen(), u1 = uu - dPs; if (Math.Min(uu, u1) > pch && Math.Max(uu, u1) < (xf - xr) - pch) slipIdx = i; }
        Func<int, double[]> shoeWorld = (i) => { var ps = PathPose(BeltU0() + i * pch - prevR); return Apply(Tm, new double[] { ps[0], ps[1] - V("A_belt_t") / 2, cl }); };
        SetMatesSuppressed(true);
        var clashCache = new Dictionary<string, List<string>>(); int cacheHits = 0, cacheMiss = 0, fullMismatch = 0;
        var boxOf = new Dictionary<object, List<double[]>>();   // boxes of the unmoved part bodies (part frames), fetched once
        foreach (var Lst in new[] { lowerB, upperB, saddleB, frontB, doorB, latchB, leverB }) boxOf[Lst] = Boxes(Lst);
        Func<List<KeyValuePair<string, Body2>>, List<double[]>> boxesOf = (L) => { List<double[]> b; return boxOf.TryGetValue(L, out b) ? b : Boxes(L); };
        // v04 step 3: the screen is redrawn only at the 12 key frames (their pictures). Every frame used to redraw the whole machine,
        // which became the slowest part of a frame once the house interior and per-face colours were added.
        var mvw = (ModelView)adoc.ActiveView; var cycleWatch = System.Diagnostics.Stopwatch.StartNew();
        for (int k = 0; k < keys.Count; k++)
        {
            int n = Math.Max(1, steps[k]);
            for (int st = 1; st <= n; st++)
            {
                if (mvw != null) mvw.EnableGraphicsUpdate = false;   // v06: held through the whole frame (pose, ropes, bank and payload); drawn below at the last step of a key
                double f = (double)st / n; var a0 = k == 0 ? keys[0] : keys[k - 1]; var kk = keys[k]; var c = new double[7];
                for (int j = 0; j < 7; j++) c[j] = a0[j] + (kk[j] - a0[j]) * f;
                if (dig)
                {   // v04 dig: the hoist rope and the crowd drive the frame; the handle angle is the one the rope holds at this crowd
                    int kp = k == 0 ? 0 : k - 1; double Lk = keyRope[kp] + (keyRope[k] - keyRope[kp]) * f, qs = QFromRope(Lk, c[2]);
                    c[1] = qs * 180 / Math.PI; ropeFitErr = Math.Max(ropeFitErr, Math.Abs(RopeLen(qs, c[2]) - Lk));
                }
                if (k == kProp && st == 1 && slipIdx >= 0) slipShoe0 = shoeWorld(slipIdx);
                pose7(c[0], c[1], c[2], c[3], c[4], c[5], c[6]);
                frames++;
                minRope = Math.Min(minRope, ropeLen); maxRope = Math.Max(maxRope, ropeLen); minTrip = Math.Min(minTrip, tripLen); maxTrip = Math.Max(maxTrip, tripLen);
                if (lastHS != null)
                {   // v06: winding and rope length (from the swept volume) at every frame; a row at every picture key
                    windMin[0] = Math.Min(windMin[0], lastHS.live); windMax[0] = Math.Max(windMax[0], lastHS.live); windMin[1] = Math.Min(windMin[1], lastTS.live); windMax[1] = Math.Max(windMax[1], lastTS.live);
                    double lh = -1, lt = -1;
                    foreach (var o in (object[])((PartDoc)pdRope).GetBodies2((int)swBodyType_e.swSolidBody, false)) if (((Body2)o).Name == "Hoist_rope_1") lh = RopeBodyLen((Body2)o, V("A_hoist_rope_dia"));
                    foreach (var o in (object[])((PartDoc)pdTrip).GetBodies2((int)swBodyType_e.swSolidBody, false)) if (((Body2)o).Name == "Trip_rope") lt = RopeBodyLen((Body2)o, V("A_trip_dia"));
                    lenMin[0] = Math.Min(lenMin[0], lh); lenMax[0] = Math.Max(lenMax[0], lh); lenMin[1] = Math.Min(lenMin[1], lt); lenMax[1] = Math.Max(lenMax[1], lt);
                    if (st == n && keyPic[k]) windRows.Add(string.Format("| {0} | {1:0.00} | {2:0} | {3:0} | {4:0.00} | {5:0} | {6:0} |", keyNames[k], lastHS.live, (lastHS.phi - phi0[0]) * 180 / Math.PI, lh, lastTS.live, (lastTS.phi - phi0[1]) * 180 / Math.PI, lt));
                }
                var tipM = Apply(Mul(XRotY(c[0] * Math.PI / 180), Tloc), tipRef); var tipW = Apply(Tfr, tipRef);
                if (dig)
                {   // the pass: teeth on the planned cut; cut-layer bands removed as the teeth pass their top; the payload fills with what was dug;
                    // at the dump the payload leaves the dipper through the open door and the load appears in the truck
                    bool vis = false;
                    if (k <= kDigEnd)
                    {
                        if (st == n) { var pr = plan[k]; planErr = Math.Max(planErr, Math.Sqrt(Math.Pow(tipW[0] - pr[0], 2) + Math.Pow(tipW[1] - pr[1], 2) + tipW[2] * tipW[2])); }
                        var bands = CutBands();
                        for (int j = 0; j + 1 < bands.Length; j++)
                        {
                            string nm = "Bank_cut_" + (j + 1); if (hiddenCut.Contains(nm) || tipW[1] < bands[j + 1] - 1) continue;
                            showBody(cBank, pdBank, nm, false); hiddenCut.Add(nm); dugVol += volOf[nm]; vis = true;
                            foreach (var kv in bankB) if (kv.Key.StartsWith("Bank_lump_cut_" + (j + 1) + "_")) { showBody(cBank, pdBank, kv.Key, false); hiddenCut.Add(kv.Key); }   // coal lumps in that band go with it
                        }
                        double acc = 0; foreach (var nm in payLayers) { acc += volOf[nm]; if (acc <= dugVol + 0.5 * volOf[nm] && !payShown.Contains(nm)) { showBody(cPay, pdPay, nm, true); payShown.Add(nm); vis = true; } }
                        payVol = 0; foreach (var nm in payShown) payVol += volOf[nm];
                    }
                    if (k == kDump && c[3] > 20 && !streamShown) { foreach (var nm in payShown) showBody(cPay, pdPay, nm, false); payShown.Clear(); showBody(cTruck, pdTruck, "Dump_stream", true); streamShown = true; vis = true; }
                    if (kDump >= 0 && k > kDump && !loadShown) { showBody(cTruck, pdTruck, "Dump_stream", false); showBody(cTruck, pdTruck, "Truck_load", true); loadShown = true; vis = true; }
                    if (vis) { adoc.EditRebuild3(); adoc.GraphicsRedraw2(); }
                }
                if (mvw != null && st == n) { mvw.EnableGraphicsUpdate = true; adoc.GraphicsRedraw2(); }   // v06: the frame is shown complete: parts, rebuilt ropes, bank and payload
                minTipUp = Math.Min(minTipUp, tipM[1]); maxTipUp = Math.Max(maxTipUp, tipM[1]); maxReach = Math.Max(maxReach, Math.Sqrt(tipM[0] * tipM[0] + tipM[2] * tipM[2]));
                // collisions between the moving groups (pins in their bores excluded; ground excluded).
                // v04 step 3: each pair of groups is checked in the second group's own frame and the result is cached by their relative pose.
                // Upper and lower differ only by the swing, the front only by pitch and crowd, and during propel only the belts move, so most
                // frames repeat an earlier check (one frame had taken 1.5 min). Every key frame still runs the full check in machine
                // coordinates, as before, and must give the same pairs (check "Cached collision check = full check").
                var hits = new List<string>(); bool keyFrame = st == n && keyPic[k];   // the full machine-frame check runs at the picture keys (dig rows are checked by the relative-pose cache)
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
                if (cLever != null) { hits.AddRange(rel("lv-fr", leverB, Tlv, frontB, Tfr, null)); hits.AddRange(rel("lv-up", leverB, Tlv, upperB, Tup, null)); hits.AddRange(rel("lv-lo", leverB, Tlv, lowerB, Tm, null)); }   // the bell crank behind the door
                if (k >= kProp) { var shL = shoesIn(XI()); pairs(shL, lowerB, hits); pairs(shL, wheelsIn(XI()), hits); shoeChecks++; }
                var bth = new List<string>();
                if (cBail != null)
                {   // v04 free bail: as it swings to follow the rope it must clear the dipper, the braces, the handle, the door and the house and boom
                    // (its arms turn on the bail pins: those pairs are the joint)
                    bth.AddRange(rel("bl-fr", bailB, Tbl, frontB, Tfr, "Bail_pin")); bth.AddRange(rel("bl-up", bailB, Tbl, upperB, Tup, null)); bth.AddRange(rel("bl-dr", bailB, Tbl, doorB, Tdo, null));
                }
                if (dig)
                {   // bank and truck: the uncut bank (sides, and the middle behind the tooth path) may be touched only by the tooth points, the cut layer
                    // still standing only by the dipper; the truck by nothing. The floor slab under the toe is left out, like the ground plate
                    var bankVis = new List<KeyValuePair<string, Body2>>(); foreach (var kv in bankB) if (!hiddenCut.Contains(kv.Key) && kv.Key != "Bank_floor") bankVis.Add(kv);
                    // only the front end can reach the bank or the truck (house, boom and crawlers stay metres away); checking the lower works
                    // against them made every propel frame a new, slow check
                    var grp = new List<Tuple<string, List<KeyValuePair<string, Body2>>, Xf>> { Tuple.Create("fr", frontB, Tfr), Tuple.Create("dr", doorB, Tdo) };
                    if (cBail != null) grp.Add(Tuple.Create("bl", bailB, Tbl));
                    if (trip) grp.Add(Tuple.Create("la", latchB, Tla)); if (cLever != null) grp.Add(Tuple.Create("lv", leverB, Tlv));
                    foreach (var g in grp)
                    {
                        foreach (var h in rel("bank" + hiddenCut.Count + "-" + g.Item1, g.Item2, g.Item3, bankVis, XI(), null))
                        {
                            var pp = h.Split('/'); bool uncut = !pp[1].StartsWith("Bank_cut_") && !pp[1].StartsWith("Bank_lump_cut_");
                            if (uncut && System.Text.RegularExpressions.Regex.IsMatch(pp[0], "^Tooth_[0-9]+$")) { toothBank++; continue; }
                            if (!uncut && (g.Item1 == "fr" || g.Item1 == "bl") && dipNames.Contains(pp[0])) { digCut++; continue; }
                            bth.Add(h);
                        }
                        bth.AddRange(rel("truck-" + g.Item1, g.Item2, g.Item3, truckB, Ttruck, null));
                    }
                    if (k <= kDigEnd) bankFrames++;
                }
                hits.AddRange(bth);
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
                    if (cLever != null) { var lv = Moved(leverB, Tlv); clash(lv, fr, null); clash(lv, up, null); clash(lv, lowW, null); }
                    if (k >= kProp) { var shW = shoesIn(Tm); pairs(shW, lowW, full); pairs(shW, wheelsIn(Tm), full); }
                    full.AddRange(bth);   // v04 dig: bank and truck pairs come from the relative-pose check only
                    var sA = new List<string>(hits); sA.Sort(StringComparer.Ordinal); var sB = new List<string>(full); sB.Sort(StringComparer.Ordinal);
                    if (string.Join(";", sA.ToArray()) != string.Join(";", sB.ToArray()))
                    { fullMismatch++; Log("  collision cache differs at key " + keyNames[k] + ": cached [" + string.Join(", ", sA.ToArray()) + "] full [" + string.Join(", ", sB.ToArray()) + "]"); }
                }
                if (hits.Count > 0) { clashFrames++; clashRows.Add(string.Format("| {0} | {1:0.#} | {2:0.#} | {3:0} | {4} |", frames, c[0], c[1], c[2], string.Join(", ", hits.ToArray()))); }
                if (st == n)
                {
                    if (k == kProp) { leftTrackAt9 = Apply(Tm, new double[] { 0, 0, -cl }); if (slipIdx >= 0) slipShoe1 = shoeWorld(slipIdx); }
                    if (k == kProp + 1) leftTrackAt10 = Apply(Tm, new double[] { 0, 0, -cl });
                    if (fr != null)
                    {   // tooth tip measured on the moved bodies (picture keys)
                        var dirW = Apply(new Xf { R = Mul(Tup, XRotZ(c[1] * Math.PI / 180, 0, 0)).R, t = new double[] { 0, 0, 0 } }, new double[] { 1, 0, 0 });
                        double best = double.MinValue; double[] bestP = null;
                        foreach (var m in fr) if (System.Text.RegularExpressions.Regex.IsMatch(m.Key, "^Tooth_[0-9]+$")) { var e = Ext(m.Value, dirW[0], dirW[1], dirW[2]); double pr = e[0] * dirW[0] + e[1] * dirW[1] + e[2] * dirW[2]; if (pr > best) { best = pr; bestP = e; } }
                        double err = Math.Max(Math.Abs(bestP[1] - tipW[1]), Math.Abs(best - (tipW[0] * dirW[0] + tipW[1] * dirW[1] + tipW[2] * dirW[2])));
                        maxCheckErr = Math.Max(maxCheckErr, err);
                    }
                    var shown = (MathPoint)mu.CreatePoint(new double[] { tipRef[0] * MM, tipRef[1] * MM, tipRef[2] * MM });
                    shown = (MathPoint)shown.MultiplyTransform((MathTransform)cFront.Transform2); var sp = (double[])shown.ArrayData;
                    double shownErr = Math.Sqrt(Math.Pow(sp[0] / MM - tipW[0], 2) + Math.Pow(sp[1] / MM - tipW[1], 2) + Math.Pow(sp[2] / MM - tipW[2], 2));
                    maxShownErr = Math.Max(maxShownErr, shownErr);
                    if (dig && k == kDump)
                    {   // the lowest point of the dipper, the open door, the latch bar and the crank over the truck
                        double low = double.MaxValue; foreach (var m in fr) low = Math.Min(low, Ext(m.Value, 0, -1, 0)[1]);
                        foreach (var m in Moved(doorB, Tdo)) low = Math.Min(low, Ext(m.Value, 0, -1, 0)[1]);
                        if (trip) foreach (var m in Moved(latchB, Tla)) low = Math.Min(low, Ext(m.Value, 0, -1, 0)[1]);
                        if (cLever != null) foreach (var m in Moved(leverB, Tlv)) low = Math.Min(low, Ext(m.Value, 0, -1, 0)[1]);
                        dumpClear = low - V("A_truck_top");
                    }
                    if (dig && k == kDigEnd) payVolEnd = payVol;
                    if (keyPic[k])
                    {
                        frameRows.Add(string.Format("| {0} | {1:0} | {2:0} | {3:0} | {4:0} | {5:0} / {6:0} / {7:0.0} | {8:0} / {9:0} | {10:0} | {11:0} | {12} |", keyNames[k], c[0], c[1], c[2], c[3], px, pz, yaw * 180 / Math.PI,
                            c[4], c[5], Math.Sqrt(tipM[0] * tipM[0] + tipM[2] * tipM[2]), ropeLen, hits.Count == 0 ? "none" : string.Join(", ", hits.ToArray())));
                        Log(string.Format("[key {0}] swing {1,4:0}  q3 {2,5:0.0}  d4 {3,5:0}  door {4,3:0} deg  machine x/z/yaw {5:0}/{6:0}/{7:0.0}  belts L/R {8:0}/{9:0}  clashes {10}", keyNames[k], c[0], c[1], c[2], c[3], px, pz, yaw * 180 / Math.PI, c[4], c[5], hits.Count));
                        string img = Path.Combine(dir, string.Format("{0}_key{1}.png", asmName, keyImgs.Count + 1));
                        try { adoc.SaveAs3(img, 0, 1); keyImgs.Add(img); } catch { }
                    }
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
        Log(string.Format("frames where SolidWorks moved a component after the rebuild (put back before any check): {0}", displayFixes));
        Check("Machine back at the start after propel (position)", 0, Math.Sqrt(px * px + pz * pz), 1.0, "mm");
        Check("Machine back at the start after propel (heading)", 0, Math.Abs(yaw * 180 / Math.PI), 0.01, "deg");
        if (leftTrackAt9 != null && leftTrackAt10 != null)
            Check("Pivot turn: left crawler centre stays put", 0, Math.Sqrt(Math.Pow(leftTrackAt10[0] - leftTrackAt9[0], 2) + Math.Pow(leftTrackAt10[2] - leftTrackAt9[2], 2)), 1.0, "mm");
        if (slipShoe0 != null && slipShoe1 != null)
            Check("Straight propel: ground-run shoe does not slide (shoe " + (slipIdx + 1) + " right)", 0, Math.Sqrt(Math.Pow(slipShoe1[0] - slipShoe0[0], 2) + Math.Pow(slipShoe1[2] - slipShoe0[2], 2)), 1.0, "mm");
        double maxLayer = 0; foreach (var kv in payB) maxLayer = Math.Max(maxLayer, volOf[kv.Key]);
        if (dig)
        {   // v04 dig and dump
            Check("Hoist rope drives the handle: angle solved from the rope length at every frame (rope length error, worst)", 0, ropeFitErr, 0.5, "mm");
            Check("Dig pass: tooth tip on the planned cut at every pass frame (worst, from the transforms)", 0, planErr, 1.0, "mm");
            Check("Material dug in one pass (cut-layer bands removed, measured)", BankCutVolume(), dugVol, 0.05 * BankCutVolume(), "m3");
            Check("Dipper payload at the end of the pass = material dug (within one layer, measured)", 0, Math.Abs(payVolEnd - dugVol), maxLayer, "m3");
            Check(string.Format("Dump: dipper and open door clear the truck body top (least gap {0:0} mm, at least {1:0}; 1 = yes)", dumpClear, V("A_truck_clear")), 1, dumpClear >= V("A_truck_clear") ? 1 : 0, 0, "");
            Check("Dump: the load leaves the dipper and is in the truck after the door opens (1 = yes)", 1, loadShown && payShown.Count == 0 ? 1 : 0, 0, "");
            Log(string.Format("dig: {0} pass frames; tooth points touched the uncut bank in {1} pairs (allowed), the dipper was in the cut layer in {2} pairs (allowed); dug {3:0.00} m3, payload {4:0.00} m3",
                bankFrames, toothBank, digCut, dugVol, payVolEnd));
        }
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
        if (RopeCont())
        {   // v06: rope conserved through the cycle (paid out + on the drum); every frame's ropes ended at their clamps (the drum turned with them)
            FinishRopeParts(pdRope, pdTrip);
            Check("Hoist rope line 1: length the same at every frame (paid out + wound on the drum; spread, from the swept volume)", 0, lenMax[0] - lenMin[0], 10, "mm");
            Check("Trip rope: length the same at every frame (spread, from the swept volume)", 0, lenMax[1] - lenMin[1], 10, "mm");
            Check("Saved hoist rope file: rope bodies on disk = reference pose (volume)", PartVolume(pdRope) * 1000, SavedPartVolume(pRope) * 1000, 0.01, "litre");
            Check("Saved trip rope file: rope body on disk = reference pose (volume)", PartVolume(pdTrip) * 1000, SavedPartVolume(pTrip) * 1000, 0.01, "litre");
        }
        else
        {
            SaveRopeParts(pdRope, pdTrip);
            Check("Saved hoist rope file: length on disk = reference-pose length", ropeLen, SavedRopeLength(pRope, wrapDim != null), 1, "mm");
            Check("Saved trip rope file: length on disk = reference-pose length", tripLen, SavedRopeLength(pTrip, tripWrapDim != null), 1, "mm");
        }
        int se1 = 0, se2 = 0; bool saved = adoc.Save3(1, ref se1, ref se2);
        Log("assembly saved at the reference pose: " + (saved ? "ok" : "error " + se1));

        // ---------- 5. key-frame contact sheet ----------
        string sheet = Path.Combine(dir, asmName + "_keyframes.png");
        try
        {
            int cw = 640, ch = 400, cols = 4, rows = (keyImgs.Count + cols - 1) / cols;
            var picNames = new List<string>(); for (int k = 0; k < keys.Count; k++) if (keyPic[k]) picNames.Add(keyNames[k]);   // v04 dig: the pass frames have no picture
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
                        g.DrawImage(im, x0 + (cw - ww) / 2, y0 + 30, ww, hh); g.DrawString(i < picNames.Count ? picNames[i] : "", font, System.Drawing.Brushes.Black, x0 + 8, y0 + 4);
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
        if (dig) sb.AppendLine("| Hoist and handle pitch q3 | the hoist drum winds rope in or pays it out; the dipper hangs on the ropes, so the handle angle about the shipper shaft follows from the rope length and the crowd | every frame is given a hoist rope length and a crowd; the script solves the handle angle the rope holds (bisection on the rope geometry: straight run to the sheave tangent plus the wrap). Saved assembly: a distance mate from the equalizer pin to the sheave shaft stands for the rope, so dragging the handle crowds it and the handle pitches to keep the rope length; " + qLo + " to +" + qHi + " deg limit |");
        else sb.AppendLine("| Handle pitch q3 | set by the hoist ropes about the shipper shaft | revolute about the shipper shaft, " + qLo + " to +" + qHi + " deg limit |");
        sb.AppendLine("| Crowd d4 | rack and pinion through the saddle blocks | prismatic, " + dLo + " to " + dHi + " mm limit |");
        if (Dipper5()) sb.AppendLine(string.Format("| Dipper pitch | dipper pinned to the handle ends; two adjustable pitch braces set its angle (changed in the workshop, not while digging) | dipper and braces are their own parts: pin mates at the handle pins and at both brace ends, so the braces fix the pitch at {0:0.0} deg nose-up |", DipPitch() * 180 / Math.PI));
        sb.AppendLine("| Dipper door | hinged at its top; tripped open by the trip rope, closes under gravity when the dipper is lowered | revolute about the hinge axis; opened to " + dOpen + " deg at dump by the script |");
        if (RopeCont()) sb.AppendLine(string.Format("| Ropes and drums | each rope runs continuously from its far end over its sheave to its drum, is wound on and off the drum, and is clamped to the drum at its end, so the drum turns as rope pays out | each rope is ONE body swept along its whole path at every frame: equalizer pin (bell crank eye) - run - wrap over the sheave - back fall (back run) - live turns - dead turns - clamp. The live turns follow the rope paid in (hoist {0:0.00}-{1:0.00}, trip {2:0.00}-{3:0.00} turns in this cycle) and the drums (own parts, turning on their axles) turn so their clamps stay at the rope ends. Straight runs {4:0}-{5:0} mm (hoist), {6:0}-{7:0} mm (trip) |",
            windMin[0], windMax[0], windMin[1], windMax[1], minRope, maxRope, minTrip, maxTrip));
        else sb.AppendLine("| Ropes | hoist ropes and trip rope pay out and in | rope parts re-lengthened every frame (hoist " + minRope.ToString("0") + "-" + maxRope.ToString("0") + " mm, trip " + minTrip.ToString("0") + "-" + maxTrip.ToString("0") + " mm) |");
        sb.AppendLine(); sb.AppendLine("Not from evidence: no field video shows propel or the door opening. Propel distance (" + dP + " mm), pivot angle (" + V("A_pivot_deg") + " deg) and door angle are assumptions to show the mechanism.");
        if (dig)
        {   // v04 dig and dump
            double cap = 20.0, rho = CoalPile() ? V("A_coal_density") / 1000.0 : V("V_payload") / 1000.0 / cap;   // t/m3: loose coal (assumed), or rated payload over rated capacity
            sb.AppendLine(); sb.AppendLine("## Dig pass through the " + (CoalPile() ? "coal muck pile" : "bank") + " (driven by hoist rope and crowd)"); sb.AppendLine();
            if (CoalPile()) sb.AppendLine(string.Format("Coal muck pile (assumed): blasted coal at its angle of repose {0} deg, toe {1:0} mm from the swing axis, crest {2:0} mm high, with {3} fragment lumps ({4:0}-{5:0} mm) half buried in the slope. The teeth ease in from the toe to a cut {6:0} mm deep (normal to the slope), run along the slope to {7:0} mm, then turn up at {8} deg and leave the pile at {9:0} mm; cut slot {10:0} mm wide (the dipper with its bail arms). On a pile this flat the crowd reach limits one pass: the face at the exit height is already near the dipper's furthest reach, so the shovel digs the lower pile and propels forward as the upper pile slides down. Each step takes as long as the slower drive needs at its spec speed (hoist rope {11:0.00} m/s, crowd {12:0.00} m/s, both V).",
                V("A_bank_face_deg"), V("A_bank_toe_x"), V("A_bank_h"), PartBodies(pdBank).FindAll(kv => kv.Key.StartsWith("Bank_lump")).Count, V("A_lump_lo"), V("A_lump_hi"), V("A_cut_depth"), V("A_cut_y1"), V("A_cut_exit_deg"), CutTop(), CutSlotW(), V("V_hoist_speed") / 1000, V("V_crowd_speed") / 1000));
            else sb.AppendLine(string.Format("Bank (assumed): toe {0:0} mm from the swing axis, face {1} deg, {2:0} mm high, cut slot {3:0} mm wide (the dipper with its bail arms). The teeth follow a cut {4:0} mm deep (normal to the face), easing in from the toe over {5:0} mm and rising {6:0} mm above the top. Each step of the pass takes as long as the slower drive needs at its spec speed (hoist rope {7:0.00} m/s, crowd {8:0.00} m/s, both V).",
                V("A_bank_toe_x"), V("A_bank_face_deg"), V("A_bank_h"), CutSlotW(), V("A_cut_depth"), V("A_cut_ramp"), V("A_cut_exit"), V("V_hoist_speed") / 1000, V("V_crowd_speed") / 1000));
            sb.AppendLine(); sb.AppendLine("| Row | Tooth tip fwd / up mm | Handle angle deg (from the rope) | Crowd mm | Hoist rope paid out mm | Time s |"); sb.AppendLine("|-|-|-|-|-|-|");
            for (int i = 0; i < plan.Count; i++) sb.AppendLine(string.Format("| {0} | {1:0} / {2:0} | {3:0.0} | {4:0} | {5:0} | {6:0.0} |", i, plan[i][0], plan[i][1], plan[i][2], plan[i][3], plan[i][4], plan[i][5]));
            double tPass = plan[plan.Count - 1][5]; double clr = double.MaxValue;
            for (int i = 1; i + 1 < plan.Count; i++)
            {   // cutting clearance: how much steeper the tooth path is than the tooth line (the lip and adapters hang ~10 deg below the line behind the tip)
                double pa = Math.Atan2(plan[i + 1][1] - plan[i - 1][1], plan[i + 1][0] - plan[i - 1][0]) * 180 / Math.PI, ta = plan[i][2] + (DipPitch() + D5Ang()) * 180 / Math.PI;
                if (plan[i][1] <= CutTop()) clr = Math.Min(clr, pa - ta);
            }
            sb.AppendLine(); sb.AppendLine(string.Format("Pass: {0:0.0} s at the spec drive speeds (hoist rope {1:0} mm paid in, crowd {2:0} to {3:0} mm). Material dug: {4:0.00} m3 (cut layer removed band by band as the teeth pass), {5:0.0} t at {6:0.00} t/m3 (rated {7:0} t in {8:0} m3). Payload drawn in the dipper at the end of the pass: {9:0.00} m3. Cutting clearance: the tooth path is at least {10:0.0} deg steeper than the tooth line inside the bank. In the pass the tooth points touched the bank beyond the cut {11} times (allowed: they lead the cut) and the dipper was inside the cut layer still standing {12} times (allowed: it is digging it); anything else touching the bank counts as a collision above.",
                tPass, plan[0][4] - plan[plan.Count - 1][4], plan[0][3], plan[plan.Count - 1][3], dugVol, dugVol * rho, rho, V("V_payload") / 1000, cap, payVolEnd, clr, toothBank, digCut));
            // open door's lower edge (the lowest point of the dipper when dumping): its highest point over the working range (WorkingRanges)
            var dop = DumpOpening(); var wr = WorkingRanges(); double maxDumpH = wr.Hdump, atQ = Math.Round(wr.qHdump, 1), atD = wr.dHdump;
            sb.AppendLine(); sb.AppendLine("## Dump into the truck"); sb.AppendLine();
            sb.AppendLine(string.Format("Dump pose: swing 90 deg, handle {0} deg, crowd {1:0} mm (hoist rope {2:0} mm). The trip rope pulls the latch bar out of its catch; the door, hinged under the header, swings open {3} deg under its own weight and the load's, and the load falls into the truck. The opening is {4:0} mm from the swing axis (spec maximum dumping radius {5:0} mm, V); the open door's lower edge is {6:0} mm up, and over the whole working range it reaches {7:0} mm at handle {8:0} deg, crowd {9:0} mm (spec maximum dumping height, door open, {10:0} mm, V). The truck (generic, assumed sizes: body top {11:0} mm) stands under the opening; the least gap from the dipper and open door to the body top is {12:0} mm. The dipper floor slopes about {13:0} deg down towards the open door at this pose, so the load slides out.",
                cq, cd, RopeLen(cq * Math.PI / 180, cd), dOpen, dop[0], V("V_dump_r_max"), dop[2], maxDumpH, atQ, atD, V("V_dump_h_max"), V("A_truck_top"), dumpClear, cq + (DipPitch() + D5Ang()) * 180 / Math.PI));
            sb.AppendLine(); sb.AppendLine("Kinematics only: the bank does not resist, the load does not flow (it is drawn in layers in the dipper, as a stream at the dump and as a heap in the truck), and nothing here is a force. Digging forces and the fill of a real dipper belong in M1 or a discrete-element model.");
        }
        if (RopeCont())
        {   // v06 continuous ropes
            sb.AppendLine(); sb.AppendLine("## Ropes and drums (v06: one continuous body per rope)"); sb.AppendLine();
            sb.AppendLine("Each hoist rope line (4) and the trip rope is one solid body from its far end (equalizer pin, bell crank eye) over its sheave, along its back fall (back run) and round its drum to the clamp. The live turns on a drum are the rope paid in since the longest payout over the working range; the dead turns stay on the drum; the clamp is bolted to the drum, so the drum turns as rope pays out (drum turn below, from the reference pose; positive = anticlockwise seen from +z). Winding layout and drum sizes are assumed (A).");
            sb.AppendLine(); sb.AppendLine("Layout over the working range: " + ropeLayoutNote + ".");
            sb.AppendLine(); sb.AppendLine("| Key frame | Hoist live turns | Hoist drum turn deg | Hoist rope line 1 length mm | Trip live turns | Trip drum turn deg | Trip rope length mm |"); sb.AppendLine("|-|-|-|-|-|-|-|");
            foreach (var wr0 in windRows) sb.AppendLine(wr0);
            sb.AppendLine(); sb.AppendLine(string.Format("Over the cycle the hoist rope line 1 length stayed within {0:0.0} mm and the trip rope within {1:0.0} mm (rope paid out plus rope on the drum is conserved; the small spread is the back fall leaning slightly more or less towards its turns).", lenMax[0] - lenMin[0], lenMax[1] - lenMin[1]));
        }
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

    public class GAResult { public List<string> names, expected, clashes; public double maxF, maxU, atF, atU, minU, floorR; public Ranges rng; }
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
        double[] mpF;
        if (BoomJoint())
        {   // v04 G_boom_joint: one foot pin per side; the boom foot axis runs through both centres
            var fa = (double[])G("Boom_foot_pin_L").GetMassProperties(1.0); var fb = (double[])G("Boom_foot_pin_R").GetMassProperties(1.0);
            mpF = new[] { (fa[0] + fb[0]) / 2, (fa[1] + fb[1]) / 2, (fa[2] + fb[2]) / 2 };
            Check("Boom foot pins share one axis (centre offset in the side view, measured)", 0, Math.Sqrt(Math.Pow(fa[0] - fb[0], 2) + Math.Pow(fa[1] - fb[1], 2)) / MM, 0.5, "mm");
        }
        else mpF = (double[])G("Boom_foot_pin").GetMassProperties(1.0);
        var mpS = (double[])G(shvN).GetMassProperties(1.0);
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
        // v04 G_dipper5: the side-plate profile is no longer a rectangle; its area comes from the same geometry functions that drew it
        double outer = 2 * W * (Dipper5() ? D5OuterArea() : V("A_dip_len") * (nt - nb)) * 1e-9, shell = ((double[])G("Dipper").GetMassProperties(1.0))[3];
        Check("Dipper cavity volume (struck)", 20.0, outer - shell, 2.0, "m3");
        if (Dipper5()) Log(string.Format("dipper: pitch {0:0.00} deg nose-up about the handle pins, tooth line {1:0.0} deg above the handle, tip {2:0} mm ahead of the handle end (v03: {3:0})",
            DipPitch() * 180 / Math.PI, (DipPitch() + D5Ang()) * 180 / Math.PI, TipLocal()[0], V("A_dip_len") + V("A_tooth_len")));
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
            "Crawler_roller_shaft_*|Crawler_roller_bracket_*", "Motor_crowd|Base_motor_crowd",
            // v04 joints: ropes seated in their drum grooves and gripped by clamps, shafts through couplings, bearings, plates and gearboxes,
            // motor feet cast with the frame, through-bolts in the crawler frames and pads, pins through the bell crank and its lugs
            "Drum_rope_wrap_*|Hoist_backfall_*", "Drum_rope_wrap_*|Drum_hoist", "Rope_clamp_drum_*|Drum_rope_wrap_*", "Rope_clamp_drum_*|Drum_hoist",
            "Bearing_drum_hoist|Drum_hoist_shaft_2", "Hoist_motor_shaft_*|Coupling_hoist_*", "Hoist_motor_shaft_*|Motor_hoist_*", "Hoist_motor_shaft_*|Gearcase_hoist",
            "Flange_motor_hoist_*|Motor_hoist_*", "Flange_motor_crowd_*|Motor_crowd", "Flange_aux_winch_*|Drum_aux_winch", "Flange_aux_winch_*|Motor_aux_winch",
            "Aux_winch_shaft|Drum_aux_winch", "Aux_winch_shaft|Motor_aux_winch",
            "Bolt_joint_crawler_shank_*|Crawler_*", "Bolt_joint_crawler_shank_*|Bolt_crawler_frame_*",
            "Trip_drum_shaft|Drum_trip_boom*", "Trip_drum_shaft|Trip_winch_plate_*", "Trip_drum_shaft|Gearcase_trip_winch", "Trip_motor_shaft|Gearcase_trip_winch", "Trip_motor_shaft|Motor_trip_winch",
            "Trip_rope_drum_wrap_*|Drum_trip_boom", "Trip_rope_drum_wrap_*|Trip_rope_back", "Rope_clamp_trip|Trip_rope_drum_wrap_*", "Rope_clamp_trip|Drum_trip_boom",
            "Trip_sheave_pin|Trip_sheave*", "Trip_rope_back|Trip_rope", "Trip_rope_back|Trip_sheave", "Trip_rope|Trip_sheave", "Trip_rope|Trip_rope_socket", "Trip_rope|Trip_lever_eye_pin",
            "Trip_rope_back|Trip_rope_wrap", "Trip_rope_wrap|Trip_sheave", "Trip_rope_wrap|Trip_rope_socket", "Trip_rope_wrap|Trip_lever_eye_pin", "Trip_rope_back|Drum_trip_boom",
            "Bolt_flange_motor_crowd_*|Flange_motor_crowd_*", "Bolt_flange_crowd_gearcase_*|Flange_crowd_gearcase_*",
            "Door_lever_pin|Door_lever_lug_*", "Door_lever_pin|Trip_lever_plate_*", "Door_lever_pin|Latch_return_spring", "Door_lever_lug_*|Dipper_door",
            "Trip_lever_link_pin|Door_latch_bar", "Trip_lever_link_pin|Trip_lever_plate_*", "Trip_lever_eye_pin|Trip_lever_plate_*", "Trip_lever_eye_pin|Trip_rope_socket",
            // v04 shaped dipper: corner shrouds welded over the raked side-wall front edge, brace lugs welded to the top plate and the leg tops,
            // brace pins through their lugs, the adjuster sleeve on its brace
            "Shroud_*|Dipper", "Dipper_brace_lug_*|Dipper", "Brace_pin_*|Dipper_brace_lug_*", "Handle_brace_lug_*|Handle_*", "Brace_pin_*|Handle_brace_lug_*",
            "Pitch_brace_adjuster_*|Pitch_brace_*",
            // v04 boom joint: foot pins through the boom eyes and both clevis lugs, lugs welded into the revolving frame, shipper bearings in the webs
            "Boom_foot_pin_*|Boom", "Boom_foot_pin_*|Boom_foot_lug_*", "Boom_foot_lug_*|Deck", "Bearing_shipper_*|Boom", "Shipper_shaft|Bearing_shipper_*",
            // v04 single rope: the rope body runs into its dead wraps on the drum and through the roof opening; adjustable braces: the rod inside the adjuster
            "Drum_rope_wrap_*|Hoist_rope_*", "Rope_clamp_drum_*|Hoist_rope_*", "Hoist_rope_*|House", "Hoist_rope_*|House_roof", "Pitch_brace_rod_*|Pitch_brace_tube_*",
            // v06 continuous ropes: each rope lies in its drum's grooves (touching the barrel) and under its clamp (the clamp grips its last turns)
            "Hoist_rope_*|Drum_hoist", "Trip_rope|Drum_trip_boom", "Trip_rope|Rope_clamp_trip", "Hoist_rope_*|Bolt_joint_rope_clamp_*", "Trip_rope|Bolt_joint_rope_clamp_trip_*" };
        if (Dipper5())
        {   // v04 shaped dipper: the braces end on their own lugs, so a brace or brace pin touching the handle leg or the dipper body is a clash
            // (the blanket v02 rules hid the adjuster sleeve sitting 21 mm into the leg top; found by the connection audit 2026-11-30)
            var keep = new List<string>();
            foreach (var pat in intended) if (pat != "Pitch_brace_*|Handle_*" && pat != "Pitch_brace_*|Dipper" && pat != "Brace_pin_*|Handle_*" && pat != "Brace_pin_*|Dipper") keep.Add(pat);
            intended = keep.ToArray();
        }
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

        // working ranges, report only (same formulas as the model; WorkingRanges, also used by fit/fit_front_end.ps1)
        var rg = WorkingRanges();
        return new GAResult { names = names, expected = expected, clashes = clashes, maxF = rg.Rdig, maxU = rg.Hcut, atF = rg.qRdig, atU = rg.qHcut, minU = -rg.Depth, floorR = rg.Rfloor, rng = rg };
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
        var rg = res.rng;
        sb.AppendLine(); sb.AppendLine("## Working ranges (report only)");
        sb.AppendLine(); sb.AppendLine(string.Format("Handle angle q3 {0}..{1} deg, crowd d4 {2:0}..{3:0} mm (A_q3_min/max, A_d4_min/max); shipper shaft {4:0} mm along the boom, {5:0} mm off its centre line. Dumping radius to the centre of the rear opening, dumping height to the lower edge of the door opened {6} deg.",
            QLo(), QHi(), DLo(), DHi(), V("A_shipper_along"), Vd("A_shipper_n", 0), Has("A_door_open") ? V("A_door_open") : double.NaN));
        sb.AppendLine(); sb.AppendLine("| Quantity | Model | OEM spec sheet (V) | Difference |"); sb.AppendLine("|-|-|-|-|");
        Action<string, double, string, double> rrow = (nm, m, at, spec) => sb.AppendLine(string.Format("| {0} | {1:0} mm{2} | {3:0} mm | {4} |", nm, m, at, spec, double.IsNaN(m) ? "-" : (m - spec).ToString("+0;-0") + " mm"));
        rrow("Maximum digging radius", rg.Rdig, string.Format(" at q3 = {0:0.0} deg, full crowd", rg.qRdig), 21020);
        rrow("Maximum height of cut", rg.Hcut, string.Format(" at q3 = {0:0.0} deg, d4 = {1:0}", rg.qHcut, rg.dHcut), 13540);
        rrow("Floor-level radius", rg.Rfloor, rg.FloorShort > 0 ? string.Format(" (the tip stays {0:0} mm above the floor at the handle's lower limit)", rg.FloorShort) : string.Format(" (tip on the floor at full crowd, q3 = {0:0.0} deg)", rg.qRfloor), 13770);
        rrow("Maximum dumping radius", rg.Rdump, string.Format(" at q3 = {0:0.0} deg, full crowd", rg.qRdump), 17500);
        rrow("Maximum dumping height (door open)", rg.Hdump, string.Format(" at q3 = {0:0.0} deg, d4 = {1:0}", rg.qHdump, rg.dHdump), 9070);
        rrow("Dumping radius at maximum height", rg.RdumpAtH, "", 17300);
        if (DETAIL >= 2) sb.AppendLine(string.Format("| Dig depth below floor | {0:0} mm | 1640 mm (TYHI list, secondary source) | {1:+0;-0} mm |", rg.Depth, rg.Depth - 1640));
        sb.AppendLine(); sb.AppendLine(string.Format("Checks: least straight hoist rope run at the highest handle angle {0:0} mm (at d4 = {1:0}; below 0 the equalizer would reach the sheave); handle legs' rear end {2:0} mm behind the saddle at full crowd.", rg.RopeRunMin, rg.dRopeRunMin, rg.HandleInSaddle));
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
        row("Boom foot pin", CountPre(names, "Boom_foot_pin"), V("A_footpin_dia") + " mm", BoomJoint() ? "one per side, each in double shear between two clevis lugs welded into the revolving frame" : "modelled as one through pin");
        row("Shipper shaft", CountPre(names, "Shipper_shaft"), V("A_shipper_dia") + " mm", "handle pitch axis, carries the crowd pinions");
        row("Centre pintle", CountPre(names, "Pintle"), V("A_pintle_dia") + " mm", "swing centre");
        row("Hoist rope lines (bail to sheave)", CountPre(names, "Hoist_rope_"), V("A_hoist_rope_dia") + " mm", "4 red lines in photo IMG20261008125059 (2 per sheave)");
        row("Hoist back falls (sheave to drum)", CountPre(names, "Hoist_backfall_"), V("A_hoist_rope_dia") + " mm", RopeWrap()
            ? "one per front line, in the same sheave groove: each rope runs dipper - over its groove - drum (photo IMG20261008125059: 2 ropes over each spoked sheave)"
            : "2 ropes leave the drum (drum video)");
        if (RopeWrap()) row("Boom point sheaves", CountPre(names, "Sheave_") - CountPre(names, "Sheave_shaft"), "outer " + V("V_sheave_dia") + " mm (V), rope pitch " + (2 * RopeR()).ToString("0") + " mm",
            "spoked pulleys (" + V("A_sheave_spokes") + " lightening holes), one groove per rope with " + V("A_groove_clear") + " mm clearance; the rope wrap over the top is part of each hoist rope");
        row("Suspension strands", CountPre(names, "Suspension_strand_"), V("A_susp_rope_dia") + " mm", "about 4 visible in photo 1");
        if (Joints() && TripMech()) row("Dipper trip rope", CountPre(names, "Trip_rope") - CountPre(names, "Trip_rope_drum_wrap") - CountPre(names, "Trip_rope_socket"), V("A_trip_dia") + " mm",
            "anchored on the trip winch drum under the boom (dead wraps and clamp), over the guide sheave, down to the bell crank on the door that pulls the latch bar");
        else row("Dipper trip rope", CountPre(names, "Trip_rope"), V("A_trip_dia") + " mm", "door latch to boom");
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
            if (Joints() && TripMech())
            {
                row("Dipper trip winch motor", CountPre(names, "Motor_trip"), "not known (A)", "with its gearbox on a frame bolted under the boom (boom-mounted trip motors: topology of other electric shovels)");
                row("Auxiliary winch", CountPre(names, "Motor_aux_winch"), "not known", "small winch beside the hoist drum (drum video); purpose and rope not known, so its rope is not drawn");
            }
            else row("Dipper trip winch motor", CountPre(names, "Motor_trip"), "not known (A)", "small winch beside the hoist drum (seen in the drum video)");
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
