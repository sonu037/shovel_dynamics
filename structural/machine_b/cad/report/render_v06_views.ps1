# render_v06_views.ps1 - report pictures of the v06 GA assembly (models/v06_continuous_ropes/1_full_machine/WK20_full_machine_v06.SLDASM)
# into report/img (v06_*.png), and the solid-body count of every component (report/img/v06_component_bodies.csv).
# Read-only on the model: opens the assembly, changes only the view and (for the rope pictures) makes the upper works see-through
# in this session, saves PNGs, closes it again without saving.
# Written by Claude (AI) on 2026-12-02 for project MT-189 (v06 CAD report: continuous ropes and turning drums).
param([string]$Assembly = '', [string]$OutDir = '')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Assembly) { $Assembly = Join-Path $here '..\models\v06_continuous_ropes\1_full_machine\WK20_full_machine_v06.SLDASM' }
if (-not $OutDir) { $OutDir = Join-Path $here 'img' }
$Assembly = (Resolve-Path $Assembly).Path; New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Threading; using System.Collections.Generic; using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class V06Views {
  static SldWorks sw; static ModelDoc2 d; static string outDir;
  static void Save(string name) { d.GraphicsRedraw2(); Thread.Sleep(500); int e = d.SaveAs3(Path.Combine(outDir, name), 0, 1); Console.WriteLine("  " + name + (e == 0 ? "" : " (error " + e + ")")); }
  static void View(string named) { d.ShowNamedView2(named, -1); d.ViewZoomtofit2(); }
  static void Box(double x0, double y0, double z0, double x1, double y1, double z1) { d.ViewZoomTo2(x0 / 1000, y0 / 1000, z0 / 1000, x1 / 1000, y1 / 1000, z1 / 1000); }
  static List<Component2> Comps(params string[] prefixes) {
    var L = new List<Component2>();
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) { var c = (Component2)o; foreach (var p in prefixes) if (c.Name2.StartsWith(p)) { L.Add(c); break; } }
    return L;
  }
  static void ZoomTo(string[] prefixes, int stepsBack) {
    d.ClearSelection2(true); foreach (var c in Comps(prefixes)) c.Select4(true, null, false);
    d.ViewZoomToSelection(); for (int i = 0; i < stepsBack; i++) d.ViewZoomout(); d.ClearSelection2(true);
  }
  static void SeeThrough(string prefix, double transparency) {
    foreach (var c in Comps(prefix)) {
      var v = new double[] { 0.72, 0.72, 0.70, 1, 1, 0.3, 0.3, transparency, 0 };
      c.SetMaterialPropertyValues2(v, (int)swInConfigurationOpts_e.swThisConfiguration, null);
    }
  }
  public static void Run(string asm, string dir) {
    outDir = dir; sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application");
    int err = 0, warn = 0;
    d = (ModelDoc2)sw.OpenDoc6(asm, (int)swDocumentTypes_e.swDocASSEMBLY, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref err, ref warn);
    if (d == null) throw new Exception("could not open " + asm + " (error " + err + ")");
    sw.ActivateDoc3(d.GetTitle(), false, 0, ref err);
    try {
      foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes,
                                swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
        d.Extension.SetUserPreferenceToggle((int)t, 0, false);
      // body count of every component (instances), for the report's component table
      var sb = new StringBuilder("component,part,bodies\n");
      foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) {
        var c = (Component2)o; object bi; var bs = (object[])c.GetBodies3((int)swBodyType_e.swSolidBody, out bi);
        sb.AppendLine(c.Name2 + "," + Path.GetFileNameWithoutExtension(c.GetPathName()) + "," + (bs == null ? 0 : bs.Length));
      }
      File.WriteAllText(Path.Combine(outDir, "v06_component_bodies.csv"), sb.ToString());
      Console.WriteLine("  v06_component_bodies.csv");
      View("*Isometric"); Save("v06_ga_iso.png");
      View("*Front"); Save("v06_ga_side_right.png");
      View("*Top"); Save("v06_ga_top.png");
      // ropes and drums: the house, boom and deck (one part) made see-through for these pictures only
      SeeThrough("WK20_upper_works_house_boom", 0.82);
      View("*Front"); Save("v06_ropes_side.png");
      d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_hoist_drum" }, 2); Save("v06_hoist_drum_iso.png");
      d.ShowNamedView2("*Front", -1); ZoomTo(new[] { "WK20_hoist_drum" }, 2); Save("v06_hoist_drum_side.png");
      d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_trip_drum" }, 3); Save("v06_trip_drum_iso.png");
      d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_bail" }, 2); Save("v06_equalizer_iso.png");
    } finally {
      d.ShowNamedView2("*Isometric", -1); d.ViewZoomtofit2();
      sw.CloseDoc(d.GetTitle());   // closed without saving: only the view and this session's see-through look were changed
    }
  }
}
'@
[V06Views]::Run($Assembly, (Resolve-Path $OutDir).Path)
"pictures in $OutDir"
