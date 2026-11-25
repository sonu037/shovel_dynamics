# build_wk20_envelope.ps1 - builds the TZ WK-20 general-arrangement envelope model (LOD 200) in SolidWorks.
#
# Source of every number: cad/wk20_envelope_params.json (tags V/D/A/P, see its _about).
# Outputs (cad/out/): WK20_GA_LOD200_<ver>.SLDPRT, .STEP, _drawing.SLDDRW, _drawing.PDF, _iso.png, _report.md
# Run:   powershell -ExecutionPolicy Bypass -File cad\build_wk20_envelope.ps1 [-Q3 -20] [-D4 8000] [-PauseMs 300] [-Version v01]
# Motion: powershell -ExecutionPolicy Bypass -File cad\build_wk20_envelope.ps1 -Mode motion [-PauseMs 40]
#         -> cad/out/motion_<ver>/: WK20_lower/upper/saddle/front/hoist_rope_<ver>.SLDPRT, WK20_motion_<ver>.SLDASM (swing, pitch and crowd
#            joints with limits), a live dig-swing-dump cycle with per-frame collision checks, key-frame sheet and report.
# SolidWorks is started (or reused) visibly, so each component can be watched as it is built, and is left open.
# Written by Claude (AI) on 2026-11-25 for project MT-189; the model is NOT FOR PUBLICATION while A values remain.
param(
  [ValidateSet('static', 'motion')][string]$Mode = 'static',
  [string]$ParamFile = 'wk20_envelope_params.json',
  [string]$OutDir = '',
  [double]$Q3 = [double]::NaN,
  [double]$D4 = [double]::NaN,
  [int]$PauseMs = 300,
  [string]$Version = 'v01'
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$outDir = if ($OutDir) { $OutDir } else { Join-Path $here 'out' }
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

# --- parameters -----------------------------------------------------------------------------
$json = Get-Content (Join-Path $here $ParamFile) -Raw | ConvertFrom-Json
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

Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll'), 'System.Drawing' -TypeDefinition @'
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
    static double V(string k) { double v; if (!P.TryGetValue(k, out v)) throw new Exception("missing parameter " + k); return v; }

    // ---------- small 2D helpers (mm) ----------
    static double[] P2(double x, double y) { return new double[] { x, y }; }
    static double[] Add(double[] a, double[] b) { return new double[] { a[0] + b[0], a[1] + b[1] }; }
    static double[] Mul(double[] a, double k) { return new double[] { a[0] * k, a[1] * k }; }
    static double[] Boom(double s, double n) { return Add(Add(FOOT, Mul(UB, s)), Mul(NB, n)); }   // boom frame
    static double[] Hnd(double s, double n) { return Add(Add(O3, Mul(U, s)), Mul(NV, n)); }      // handle frame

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
    static void Name(Feature f, List<Body2> bl, string name)
    {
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
        double q = qdeg * Math.PI / 180, s = d4 + V("A_dip_len") + V("A_tooth_len"), n = V("A_dip_n_bot") + V("A_tooth_ht") / 2;
        return new double[] { O3[0] + s * Math.Cos(q) - n * Math.Sin(q), O3[1] + s * Math.Sin(q) + n * Math.Cos(q) };
    }

    // ================= geometry stages (shared by the static model and the motion assembly) =================
    // All coordinates in mm: fwd = X, up = Y, lat = Z. Handle frame: U, NV (set by Geometry()); crowd D4.
    // DETAIL 1 = v01 envelope (unchanged), DETAIL 2 = v02 shape upgrades (cad/v02_realism_findings.md).
    static double D4, RS, WD, NBOT, NTOP; static int NT;
    static double[] EYE, BAIL, TANG;
    static int DETAIL = 1;
    static bool Has(string k) { return P.ContainsKey(k); }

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
                // shoe belt: outer stadium minus inner stadium
                var outer = Stadium(xr, xf, r, r); var inner = Stadium(xr, xf, r, r - t);
                Side("Crawler" + sfx, new List<List<Seg>> { outer, inner }, z0, z1, false);
                Cyl("Tumbler" + sfx, new double[] { xr, r, z0 + inset }, new double[] { xr, r, z1 - inset }, 2 * rw);           // drive tumbler (rear)
                Cyl("Idler" + sfx, new double[] { xf, r, z0 + inset }, new double[] { xf, r, z1 - inset }, 2 * rw);             // front idler
                double xa = xr + rw + gap + rr, xb = xf - rw - gap - rr;
                for (int i = 0; i < nr; i++) { double x = xa + (xb - xa) * i / Math.Max(1, nr - 1); Cyl("Roller" + sfx + "_" + (i + 1), new double[] { x, t + gap + rr, z0 + inset }, new double[] { x, t + gap + rr, z1 - inset }, 2 * rr); }
                Side("Crawler_frame" + sfx, new List<List<Seg>> { SideRect(xr + rw + gap, xf - rw - gap, t + 2 * gap + 2 * rr, 2 * r - t - gap) }, z0 + inset, z1 - inset, false);
                double zin = side > 0 ? z0 : z1;   // inner face of this crawler
                Cyl("Propel_gearcase" + sfx, new double[] { xr, r, zin }, new double[] { xr, r, zin - side * V("A_gearcase_len") }, V("A_gearcase_dia"));
                Show("Crawler" + sfx + " (belt, tumbler, idler, " + nr + " rollers, frame, propel gearcase)");
            }
            double cbL = V("A_carbody_len") / 2, ch = V("A_cb_chamfer"), y0 = V("V_ground_clear"), y1 = V("A_carbody_top");
            Side("Carbody", new List<List<Seg>> { SidePoly(P2(-cbL, y0), P2(cbL, y0), P2(cbL, y1 - ch), P2(cbL - ch, y1), P2(-cbL + ch, y1), P2(-cbL, y1 - ch)) },
                -V("D_carbody_wid") / 2, V("D_carbody_wid") / 2, false); Show("Carbody (truck frame, chamfered)");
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
        Plan("Deck", new List<List<Seg>> { PlanRect(V("A_cw_front"), V("A_deck_front"), -W2, W2) }, V("A_swing_top"), V("A_deck_top")); Show("Deck");
        var cw = new List<Seg> {
            new Seg(PlanM(V("A_cw_front"), -W2), PlanM(V("A_cw_front"), W2), null),
            new Seg(PlanM(V("A_cw_front"), W2), PlanM(xc, W2), null),
            new Seg(PlanM(xc, W2), PlanM(xc, -W2), PlanM(-Rr, 0)),
            new Seg(PlanM(xc, -W2), PlanM(V("A_cw_front"), -W2), null) };
        double cwBot = DETAIL >= 2 ? V("A_cw_bot") : V("A_swing_top");
        Plan("Counterweight", new List<List<Seg>> { cw }, cwBot, V("A_cw_top")); Show("Counterweight (rear arc R = V_rear_rad)");
        Plan("House", new List<List<Seg>> { PlanRect(V("A_cw_front"), V("A_house_front"), -W2, W2) }, V("A_deck_top"), V("V_house_top")); Show("House");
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
        Side("Gantry_frame_L", new List<List<Seg>> { aFrame }, gl - hw, gl + hw, false); Show("Gantry_frame_L");
        Side("Gantry_frame_R", new List<List<Seg>> { aFrame }, -gl - hw, -gl + hw, false); Show("Gantry_frame_R");
        Side("Gantry", new List<List<Seg>> { SidePoly(P2(Ap[0] - hw, Ap[1] - hw), P2(Ap[0] + hw, Ap[1] - hw), P2(Ap[0] + hw, Ap[1] + hw), P2(Ap[0] - hw, Ap[1] + hw)) },
            -V("A_gantry_cross_half"), V("A_gantry_cross_half"), true);
        Show("Gantry (A-frames + apex cross-member, merged)");
        if (DETAIL < 2) return;

        // ---- v02: walkways, boarding stair, roof railings, filter housings, cab windows and roof ----
        double wo = V("A_walkway_out"), wt = V("A_walkway_t"), dt = V("A_deck_top"), x0 = V("A_cw_front"), x1 = V("A_house_front");
        Side("Walkway_L", new List<List<Seg>> { SideRect(x0, V("A_deck_front"), dt - wt, dt) }, W2, wo, false);
        Side("Walkway_R", new List<List<Seg>> { SideRect(x0, V("A_deck_front"), dt - wt, dt) }, -wo, -W2, false);
        int ns = (int)V("A_stair_steps"); double sx0 = V("A_stair_x0"), sx1 = V("A_stair_x1"), rise = (Ht - dt) / ns, run = (sx1 - sx0) / ns;
        var stair = new List<double[]> { P2(sx0, dt) };
        for (int i = 0; i < ns; i++) { stair.Add(P2(sx0 + i * run, dt + (i + 1) * rise)); stair.Add(P2(sx0 + (i + 1) * run, dt + (i + 1) * rise)); }
        stair.Add(P2(sx1, Ht - 2 * rise)); stair.Add(P2(sx0 + 2 * run, dt));
        Side("Stairs_L", new List<List<Seg>> { SidePoly(stair.ToArray()) }, W2 + 50, W2 + 50 + V("A_stair_w"), false);
        Show("Deck walkways and boarding stair (front left)");
        double rh = V("A_rail_h"), rb = V("A_rail_bar"), rp = V("A_rail_pitch");
        Func<double, double, double[]> sideM = (a, y) => SideM(P2(a, y));
        Side("Railing_R", RailingLoops(sideM, x0 + 100, x1 - 100, Ht, rh, rb, rp), -W2, -W2 + rb, false);
        Side("Railing_L", RailingLoops(sideM, x0 + 100, V("A_cab_fwd_min") - 100, Ht, rh, rb, rp), W2 - rb, W2, false);
        Func<double, double, double[]> latM = (a, y) => LatM(y, a);
        LatSolid("Railing_rear", RailingLoops(latM, -W2 + rb, W2 - rb, Ht, rh, rb, rp), x0, x0 + rb);
        LatSolid("Railing_front", RailingLoops(latM, -W2 + rb, V("A_cab_lat_min") - 100, Ht, rh, rb, rp), x1 - rb, x1);
        double fs = V("A_filter_size") / 2, ff = V("A_filter_fwd"), fl = V("A_filter_lat");
        Plan("House_filter_L", new List<List<Seg>> { PlanRect(ff - fs, ff + fs, fl - fs, fl + fs) }, Ht, Ht + V("A_filter_h"));
        Plan("House_filter_R", new List<List<Seg>> { PlanRect(ff - fs, ff + fs, -fl - fs, -fl + fs) }, Ht, Ht + V("A_filter_h"));
        Show("Roof railings and filter housings");
        double ct = V("A_cab_win_t"), wb = V("A_cab_win_bot"), wtop = V("A_cab_win_top"), cf0 = V("A_cab_fwd_min"), cf1 = V("A_cab_fwd_max"), cl0 = V("A_cab_lat_min"), cl1 = V("A_cab_lat_max");
        LatSolid("Cab_window_front", new List<List<Seg>> { LatRect(wb, wtop, cl0 + 150, cl1 - 150) }, cf1, cf1 + ct);
        Side("Cab_window_side", new List<List<Seg>> { SideRect(cf0 + 300, cf1 - 150, wb, wtop) }, cl1, cl1 + ct, false);
        double ov = V("A_cab_roof_over"), at = V("A_cab_top");
        Plan("Cab_roof", new List<List<Seg>> { PlanRect(cf0 - ov, cf1 + ov, cl0 - ov, cl1 + ov) }, at, at + V("A_cab_roof_t"));
        Show("Operator cab windows and roof");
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
        Cyl("Sheave_L", new double[] { SHV[0], SHV[1], g }, new double[] { SHV[0], SHV[1], sw2 }, V("V_sheave_dia"));
        Cyl("Sheave_R", new double[] { SHV[0], SHV[1], -sw2 }, new double[] { SHV[0], SHV[1], -g }, V("V_sheave_dia"));
        Show("Twin boom point sheaves (D = V_sheave_dia)");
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
        double[] D = P2(V("A_drum_fwd"), V("A_drum_up"));
        double dx = D[0] - SHV[0], dy = D[1] - SHV[1], dd = Math.Sqrt(dx * dx + dy * dy), ph = Math.Atan2(dy, dx), al = Math.Acos(RS / dd);
        double[] Ta = P2(SHV[0] + RS * Math.Cos(ph + al), SHV[1] + RS * Math.Sin(ph + al)), Tb = P2(SHV[0] + RS * Math.Cos(ph - al), SHV[1] + RS * Math.Sin(ph - al));
        double[] Tt = Ta[1] > Tb[1] ? Ta : Tb;    // upper tangent: the rope comes over the top of the sheave
        foreach (int side in new[] { 1, -1 })
            Cyl(side > 0 ? "Hoist_backfall_L" : "Hoist_backfall_R", new double[] { Tt[0], Tt[1], side * V("A_backfall_lat") }, new double[] { D[0], D[1], side * V("A_backfall_lat") }, V("A_hoist_rope_dia"));
        Show("Hoist rope back falls to the drum");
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
            if (side > 0) { Side(nm + "_plates", plates, in0, out1, false); Side(nm + "_inner", wall, in0, in1, true); Side(nm, wall, out0, out1, true); }
            else { Side(nm + "_plates", plates, -out1, -in0, false); Side(nm + "_inner", wall, -in1, -in0, true); Side(nm, wall, -out1, -out0, true); }
            Show(nm);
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
        Side("Handle_L", leg, lg0, lg1, false); Show("Handle_L (P_q3, P_d4)");
        Side("Handle_R", leg, -lg1, -lg0, false); Show("Handle_R");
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
    }

    static void StageDipper()
    {
        Log("--- Stage 5: dipper, teeth, bail, ropes");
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

    // front tangent point on the sheave pitch circle for a rope coming down to point B (both in the upper-works frame)
    static double[] Tangent(double[] B)
    {
        double dxB = B[0] - SHV[0], dyB = B[1] - SHV[1], dB = Math.Sqrt(dxB * dxB + dyB * dyB), phi = Math.Atan2(dyB, dxB), alf = Math.Acos(RS / dB);
        double[] T1 = P2(SHV[0] + RS * Math.Cos(phi + alf), SHV[1] + RS * Math.Sin(phi + alf)), T2 = P2(SHV[0] + RS * Math.Cos(phi - alf), SHV[1] + RS * Math.Sin(phi - alf));
        return T1[0] > T2[0] ? T1 : T2;
    }
    static double[] HoistLats()
    {
        if (DETAIL < 2) return new double[] { V("A_hoist_rope_lat"), -V("A_hoist_rope_lat") };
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
        foreach (var o in (object[])part.GetBodies2((int)swBodyType_e.swSolidBody, false))
        {
            var b = (Body2)o; string n = b.Name;
            foreach (var kv in map) if (n.StartsWith(kv.Key) || (kv.Key != "" && n.Contains(kv.Key)))
                { var c = kv.Value; try { b.MaterialPropertyValues2 = new double[] { c[0], c[1], c[2], 1, 1, 0.3, 0.3, 0, 0 }; } catch { } break; }
        }
        doc.GraphicsRedraw2();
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
        double dRef = D4;
        string sfx = "_" + ver;   // versioned folder and file names: a later version never changes the parts an earlier assembly uses
        string dir = Path.Combine(outDir, "motion" + sfx); Directory.CreateDirectory(dir);
        Log(string.Format("Motion model: reference pose q3 = 0 deg, d4 = {0} mm; output {1}", dRef, dir));
        Attach(exePath);
        string asmName = "WK20_motion_" + ver;
        foreach (var n in new[] { asmName + ".SLDASM", "WK20_lower" + sfx + ".SLDPRT", "WK20_upper" + sfx + ".SLDPRT", "WK20_saddle" + sfx + ".SLDPRT", "WK20_front" + sfx + ".SLDPRT", "WK20_hoist_rope" + sfx + ".SLDPRT" }) { try { sw.CloseDoc(n); } catch { } }
        CheckSwConvention();

        // ---------- 1. the rigid groups as separate parts (machine coordinates, reference pose) ----------
        Log("=== Building the 4 moving groups and the rope as separate parts ===");
        NewPart(); var pdLower = doc; StageLower();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        Colorize(); string pLower = SavePart(dir, "WK20_lower" + sfx);

        NewPart(); var pdUpper = doc; StageUpperWorks(); StageBoom(); StageShipperShaft(); StageSuspensionRopes();
        AxisFromPlanes("Swing_axis", "Front Plane", "Right Plane");
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
        Colorize(); string pUpper = SavePart(dir, "WK20_upper" + sfx);

        NewPart(); var pdSaddle = doc; StageSaddles();
        OffsetPlane("Shipper_x", "Right Plane", O3[0]); OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Shipper_axis", "Shipper_x", "Shipper_y");
        AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Pitch_plane", "Right Plane", O3[0] + 1000); PointFromAxisPlane("Pitch_pt", "Handle_axis", "Pitch_plane");
        Colorize(); string pSaddle = SavePart(dir, "WK20_saddle" + sfx);

        NewPart(); var pdFront = doc; StageHandle(); StageDipper();
        OffsetPlane("Shipper_y", "Top Plane", O3[1]); AxisFromPlanes("Handle_axis", "Front Plane", "Shipper_y");
        OffsetPlane("Crowd_ref", "Right Plane", O3[0] + dRef);
        Colorize(); string pFront = SavePart(dir, "WK20_front" + sfx);

        NewPart(); var pdRope = doc;
        doc.ClearSelection2(true); doc.Extension.SelectByID2("Right Plane", "PLANE", 0, 0, 0, false, 0, null, 0);
        doc.SketchManager.InsertSketch(true); doc.SketchManager.CreateCircleByRadius(0, 0, 0, V("A_hoist_rope_dia") / 2 * MM);
        var ropeFeat = Extrude(0, 1000, false); Name(ropeFeat, FeatBodies(ropeFeat), DETAIL >= 2 ? "Hoist_rope" : "Rope"); Colorize();
        string pRope = SavePart(dir, "WK20_hoist_rope" + sfx);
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
        Check("Mates restored without moving the parts (tooth tip at reference pose)", 0, Math.Sqrt(Math.Pow(bp[0] / MM - tipRef[0], 2) + Math.Pow(bp[1] / MM - tipRef[1], 2) + Math.Pow(bp[2] / MM - tipRef[2], 2)), 1.0, "mm"); int se1 = 0, se2 = 0; bool saved = adoc.Save3(1, ref se1, ref se2);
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
        sb.AppendLine("Built " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " with SolidWorks " + sw.RevisionNumber() + " by `cad/build_wk20_envelope.ps1 -Mode motion` from `cad/wk20_envelope_params.json`.");
        sb.AppendLine("Same geometry as the static envelope model (LOD 200, **NOT FOR PUBLICATION**: contains assumed A_ dimensions), split into the parts that move.");
        sb.AppendLine();
        sb.AppendLine("## Moving groups and joints");
        sb.AppendLine();
        sb.AppendLine("| Part | Contents | Moves by |"); sb.AppendLine("|-|-|-|");
        sb.AppendLine("| WK20_lower" + sfx + " | crawlers, carbody, swing circle | fixed to ground |");
        sb.AppendLine("| WK20_upper" + sfx + " | deck, house, counterweight, cab, gantry, boom, sheave, shipper shaft, suspension ropes | swing (revolute, vertical axis, unlimited) |");
        sb.AppendLine("| WK20_saddle" + sfx + " | saddle blocks | handle pitch q3 (revolute about the shipper shaft, " + qLo + " to +" + qHi + " deg) |");
        sb.AppendLine("| WK20_front" + sfx + " | handle legs, dipper, teeth, bail | crowd d4 (prismatic through the saddle, " + dLo + " to " + dHi + " mm) |");
        sb.AppendLine("| WK20_hoist_rope" + sfx + " (x" + ropeLats.Length + ") | hoist rope line | follows bail and sheave in the scripted cycle (length " + string.Format("{0:0}", minRope) + " to " + string.Format("{0:0}", maxRope) + " mm) |");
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
        File.WriteAllText(Path.Combine(dir, asmName + "_report.md"), sb.ToString());
        Log(string.Format("Motion report written. {0} frames, {1} with collisions, transform check {2:0.00} mm.", frames, clashFrames, maxCheckErr));
        return nFail;
    }


    public static int Build(Dictionary<string, double> prm, string outDir, string ver, int pause, string exePath)
    {
        P = prm; pauseMs = pause;
        string stem = Path.Combine(outDir, "WK20_GA_LOD200_" + ver);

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
        Log("Geometry detail level " + DETAIL + (DETAIL >= 2 ? " (v02 shape upgrades)" : " (v01 envelope)"));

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
                if (od.GetType() == (int)swDocumentTypes_e.swDocPART && od.GetPathName() == "" && ((PartDoc)od).FeatureByName("Crawler_L") != null)
                { Log("Closing unsaved part from an earlier run: " + od.GetTitle()); sw.CloseDoc(od.GetTitle()); }
            }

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

        // ================= 6. CHECKS =================
        Log("--- Stage 6: checks (measured on the built bodies)");
        var bd = AllBodies();
        Func<string, Body2> G = (n) => { Body2 b; if (!bd.TryGetValue(n, out b)) throw new Exception("body not found: " + n); return b; };
        Check("Crawler overall length", V("V_crawler_len"), Ext(G("Crawler_L"), 1, 0, 0)[0] - Ext(G("Crawler_L"), -1, 0, 0)[0], 0.5, "mm");
        Check("Crawler overall width", V("V_crawler_wid"), Ext(G("Crawler_L"), 0, 0, 1)[2] - Ext(G("Crawler_R"), 0, 0, -1)[2], 0.5, "mm");
        Check("Tracks touch ground (lowest point)", 0, Ext(G("Crawler_L"), 0, -1, 0)[1], 0.5, "mm");
        Check("Carbody ground clearance", V("V_ground_clear"), Ext(G("Carbody"), 0, -1, 0)[1], 0.5, "mm");
        Check("House width", V("V_house_wid"), Ext(G("House"), 0, 0, 1)[2] - Ext(G("House"), 0, 0, -1)[2], 0.5, "mm");
        Check("House top", V("V_house_top"), Ext(G("House"), 0, 1, 0)[1], 0.5, "mm");
        double rear = 0;
        var upperNames = new List<string> { "Deck", "Counterweight", "House", "Operator_cab", "Gantry" };
        foreach (var k in bd.Keys) if (k.StartsWith("Walkway_") || k.StartsWith("Stairs_") || k.StartsWith("Railing_") || k.StartsWith("House_filter") || k.StartsWith("Cab_")) upperNames.Add(k);
        foreach (var n in upperNames)
            for (double th2 = 90; th2 <= 270; th2 += 0.5)
            {
                double cx = Math.Cos(th2 * Math.PI / 180), cz = Math.Sin(th2 * Math.PI / 180); var e = Ext(G(n), cx, 0, cz);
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
        var mpB = (double[])G("Bail_pin").GetMassProperties(1.0);
        Check("Bail pin centre fwd", B[0], mpB[0] / MM, 0.5, "mm");
        Check("Bail pin centre up", B[1], mpB[1] / MM, 0.5, "mm");
        double outer = 2 * W * V("A_dip_len") * (nt - nb) * 1e-9, shell = ((double[])G("Dipper").GetMassProperties(1.0))[3];
        Check("Dipper cavity volume (struck)", 20.0, outer - shell, 2.0, "m3");
        double ux = T[0] - B[0], uy = T[1] - B[1], ul = Math.Sqrt(ux * ux + uy * uy);
        Check("Hoist rope tangent to sheave (distance)", R, Math.Abs((SHV[0] - B[0]) * uy - (SHV[1] - B[1]) * ux) / ul, 0.5, "mm");

        // interference: every pair whose boxes touch; intended overlaps (pins through holes, ropes seated) listed separately
        Log("Interference check ...");
        var intended = new[] { "Boom_foot_pin|Boom", "Shipper_shaft|Boom", "Shipper_shaft|Saddle_L", "Shipper_shaft|Saddle_R", "Bail_pin|Bail_link_L", "Bail_pin|Bail_link_R",
            "Hoist_rope_L|Bail_pin", "Hoist_rope_R|Bail_pin", "Hoist_rope_L|Sheave", "Hoist_rope_R|Sheave", "Suspension_rope_L|Gantry", "Suspension_rope_R|Gantry",
            "Hoist_rope_*|Bail_pin", "Hoist_rope_*|Equalizer", "Hoist_rope_*|Sheave_*", "Hoist_backfall_*|Sheave_*", "Hoist_backfall_*|House", "Suspension_strand_*|Gantry",
            "Pitch_brace_*|Handle_*", "Pitch_brace_*|Dipper", "Equalizer|Bail_pin" };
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

        // ================= 7. SAVE, EXPORT, DRAWING =================
        Log("--- Stage 7: save, export, drawing");
        Colorize();
        var cpm = doc.Extension.get_CustomPropertyManager("");
        Action<string, string> prop = (k, v2) => cpm.Add3(k, (int)swCustomInfoType_e.swCustomInfoText, v2, (int)swCustomPropertyAddOption_e.swCustomPropertyReplaceValue);
        prop("Title", "TZ WK-20 electric rope shovel - GA envelope model, LOD 200, " + ver);
        prop("Description", "Project MT-189 (CMPDI), IIT Kharagpur. NOT FOR PUBLICATION: contains assumed (A_) dimensions.");
        prop("Source", "cad/wk20_envelope_params.json via cad/build_wk20_envelope.ps1");
        prop("Pose", string.Format("P_q3 = {0} deg, P_d4 = {1} mm", V("P_q3"), d4));
        doc.ShowNamedView2("*Isometric", 7); doc.ViewZoomtofit2();
        doc.ClearSelection2(true);   // with bodies selected, SolidWorks exports only the selection to STEP
        int e1 = doc.SaveAs3(stem + ".SLDPRT", 0, 1); Log("saved part: " + (e1 == 0 ? "ok" : "error " + e1));
        doc.ClearSelection2(true);
        int e2 = doc.SaveAs3(stem + ".STEP", 0, 1); Log("exported STEP: " + (e2 == 0 ? "ok" : "error " + e2));
        try
        {
            string stp = File.ReadAllText(stem + ".STEP"); int nStep = 0, ix = 0;
            while ((ix = stp.IndexOf("MANIFOLD_SOLID_BREP", ix, StringComparison.Ordinal)) >= 0) { nStep++; ix++; }
            Check("Solid bodies in STEP export", AllBodies().Count, nStep, 0, "bodies");
        }
        catch (Exception ex) { Log("STEP body count skipped: " + ex.Message); }
        try { int e3 = doc.SaveAs3(stem + "_iso.png", 0, 1); Log("saved iso image: " + (e3 == 0 ? "ok" : "error " + e3)); } catch (Exception ex) { Log("iso image skipped: " + ex.Message); }
        doc.SaveAs3(stem + ".SLDPRT", 0, 1); // keep the open document pointing at the part file
        string drwNote = "";
        try { drwNote = MakeDrawing(stem, maxF, maxU, floorR); } catch (Exception ex) { drwNote = "drawing failed: " + ex.Message; Log(drwNote); }
        int actErr = 0; sw.ActivateDoc3(Path.GetFileName(stem + ".SLDPRT"), false, 0, ref actErr);

        // ================= REPORT =================
        var sb = new StringBuilder();
        sb.AppendLine("# WK-20 GA envelope model - build report (" + ver + ")");
        sb.AppendLine();
        sb.AppendLine("Built " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " with SolidWorks " + sw.RevisionNumber() + " by `cad/build_wk20_envelope.ps1` from `cad/wk20_envelope_params.json`.");
        sb.AppendLine("Pose: P_q3 = " + V("P_q3") + " deg, P_d4 = " + d4 + " mm. **NOT FOR PUBLICATION**: the model contains assumed (A_) dimensions.");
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
        sb.AppendLine(); sb.AppendLine("## Bodies"); sb.AppendLine(); sb.AppendLine("| Body | Volume (m3) |"); sb.AppendLine("|-|-|");
        foreach (var n in names) sb.AppendLine(string.Format("| {0} | {1:0.000} |", n, ((double[])bd[n].GetMassProperties(1.0))[3]));
        sb.AppendLine(); sb.AppendLine("## Files"); sb.AppendLine();
        foreach (var ext in new[] { ".SLDPRT", ".STEP", "_iso.png", "_drawing.SLDDRW", "_drawing.PDF" }) { var fp = stem + ext; sb.AppendLine("- " + Path.GetFileName(fp) + (File.Exists(fp) ? string.Format(" ({0:N0} KB)", new FileInfo(fp).Length / 1024.0) : " (not written)")); }
        if (drwNote != "") { sb.AppendLine(); sb.AppendLine("Drawing: " + drwNote); }
        File.WriteAllText(stem + "_report.md", sb.ToString());
        Log(string.Format("Report: {0}_report.md  ({1} checks passed, {2} failed, {3} unintended overlaps)", stem, nPass, nFail, clashes.Count));
        Log(string.Format("Envelope (report only): reach {0:0} vs 21020, tip height {1:0} vs 13540, floor radius {2:0} vs 13770", maxF, maxU, floorR));
        return nFail;
    }

    static string MakeDrawing(string stem, double maxF, double maxU, double floorR)
    {
        string partPath = stem + ".SLDPRT";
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
        string txt = "TZ WK-20 ELECTRIC ROPE SHOVEL - GA ENVELOPE MODEL, LOD 200\n" +
            "Project MT-189 (CMPDI), IIT Kharagpur - " + DateTime.Now.ToString("yyyy-MM-dd") + " - scale 1:75 (A1)\n" +
            "NOT FOR PUBLICATION: contains assumed (A_) dimensions\n" +
            "OEM (V) dimensions: crawlers 10170 x 8713, house 8530 wide x 7300 high, rear end radius 9340,\n" +
            "boom 15500 at 45 deg, sheave D 2170, sheave top 16000, sheave front 15460, handle 9700\n" +
            string.Format("Pose q3 = {0} deg, d4 = {1} mm. Envelope (model / OEM): reach {2:0}/21020, tip height {3:0}/13540, floor radius {4:0}/13770\n", V("P_q3"), V("P_d4"), maxF, maxU, floorR) +
            "Source: cad/wk20_envelope_params.json, cad/build_wk20_envelope.ps1";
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
        return "views placed by script at 1:75; overall OEM dimensions listed in the sheet note (no driving dimensions).";
    }
}
'@

Write-Host ''
Write-Host '=== WK-20 envelope model build ===' -ForegroundColor Cyan
Write-Host ("SolidWorks: {0}" -f $exe)
Write-Host ("Output:     {0}" -f $outDir)
if ($Mode -eq 'motion') { $fails = [WK20]::BuildMotion($Params, $outDir, $Version, $PauseMs, $exe) }
else { $fails = [WK20]::Build($Params, $outDir, $Version, $PauseMs, $exe) }
if ($fails -eq 0) { Write-Host 'All checks passed. SolidWorks stays open with the model.' -ForegroundColor Green }
else { Write-Host "$fails check(s) failed - see the report." -ForegroundColor Yellow }
