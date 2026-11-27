# render_ga_views.ps1 - saves report pictures of the WK-20 GA assembly (structural/machine_b/cad/models/v03_full_detail_parts/1_full_machine/WK20_full_machine_v03.SLDASM) into report/img.
# Read-only on the model: opens the assembly, changes only the view, saves PNGs, closes it again without saving.
# Written by Claude (AI) on 2026-11-26 for project MT-189 (CAD report for the supervisor).
param([string]$Assembly = '', [string]$OutDir = '')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Assembly) { $Assembly = Join-Path $here '..\models\v03_full_detail_parts\1_full_machine\WK20_full_machine_v03.SLDASM' }
if (-not $OutDir) { $OutDir = Join-Path $here 'img' }
$Assembly = (Resolve-Path $Assembly).Path; New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Threading; using System.Runtime.InteropServices; using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class GAViews {
  static SldWorks sw; static ModelDoc2 d; static string outDir;
  static void Save(string name) { d.GraphicsRedraw2(); Thread.Sleep(400); int e = d.SaveAs3(Path.Combine(outDir, name), 0, 1); Console.WriteLine("  " + name + (e == 0 ? "" : " (error " + e + ")")); }
  static void View(string named) { d.ShowNamedView2(named, -1); d.ViewZoomtofit2(); }
  // zoom to a model-space box given in mm
  static void Box(double x0, double y0, double z0, double x1, double y1, double z1) { d.ViewZoomTo2(x0 / 1000, y0 / 1000, z0 / 1000, x1 / 1000, y1 / 1000, z1 / 1000); }
  // zoom to the components whose names start with the given prefixes, then step back a little; selection cleared before saving
  static void ZoomTo(string[] prefixes, int stepsBack) {
    d.ClearSelection2(true);
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) { var c = (Component2)o; foreach (var p in prefixes) if (c.Name2.StartsWith(p)) { c.Select4(true, null, false); break; } }
    d.ViewZoomToSelection(); for (int i = 0; i < stepsBack; i++) d.ViewZoomout(); d.ClearSelection2(true);
  }
  public static void Run(string asm, string dir) {
    outDir = dir; sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application");
    int err = 0, warn = 0;
    d = (ModelDoc2)sw.OpenDoc6(asm, (int)swDocumentTypes_e.swDocASSEMBLY, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref err, ref warn);
    if (d == null) throw new Exception("could not open " + asm + " (error " + err + ")");
    sw.ActivateDoc3(d.GetTitle(), false, 0, ref err);
    // hide the reference planes, axes, origins and sketches so the pictures show only the machine
    foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes,
                              swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
      d.Extension.SetUserPreferenceToggle((int)t, 0, false);
    View("*Isometric"); Save("ga_iso.png");
    View("*Front"); Save("ga_side_right.png");        // +Z side = machine's right: cab and name plate face the viewer
    View("*Back"); Save("ga_side_left.png");
    View("*Top"); Save("ga_top.png");
    View("*Trimetric"); Save("ga_trimetric.png");
    d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_dipper_door" }, 3); Save("zoom_dipper.png");
    d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_crawler_drive_tumbler", "WK20_crawler_front_idler" }, 1); Save("zoom_crawler.png");
    d.ShowNamedView2("*Front", -1); Box(-400, 4600, 4000, 2900, 6400, 4400); Save("zoom_nameplate.png");
    d.ShowNamedView2("*Isometric", -1); Box(-9500, 2500, -4700, 3000, 13600, 4700); Save("zoom_upper.png");
    d.ShowNamedView2("*Isometric", -1); d.ViewZoomtofit2();
    sw.CloseDoc(d.GetTitle());   // closed without saving: only the view was changed
  }
}
'@
[GAViews]::Run($Assembly, (Resolve-Path $OutDir).Path)
"pictures in $OutDir"
