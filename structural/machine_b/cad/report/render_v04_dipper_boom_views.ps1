# render_v04_dipper_boom_views.ps1 - close-up pictures of the v04 shaped dipper (G_dipper5), free bail, adjustable pitch braces,
# one-piece hoist ropes and boom foot joint (G_boom_joint) from the GA assembly
# (models/v04_machinery_details/1_full_machine/WK20_full_machine_v04.SLDASM), and of the coal pile dig bank part, into report/img.
# Updated by Claude (AI) on 2026-12-01: part prefixes for the bail and brace rods/tubes; bail, hoist rope and coal pile views.
# Read-only on the model: opens the assembly, changes only the view, saves PNGs, closes it again without saving.
# Written by Claude (AI) on 2026-11-30 for project MT-189 (user review of the dipper and the boom-to-revolving-frame joint).
param([string]$Assembly = '', [string]$OutDir = '')
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $Assembly) { $Assembly = Join-Path $here '..\models\v04_machinery_details\1_full_machine\WK20_full_machine_v04.SLDASM' }
if (-not $OutDir) { $OutDir = Join-Path $here 'img' }
$Assembly = (Resolve-Path $Assembly).Path; New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Threading; using System.Runtime.InteropServices; using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class V04Views {
  static SldWorks sw; static ModelDoc2 d; static string outDir;
  static void Save(string name) { d.GraphicsRedraw2(); Thread.Sleep(400); int e = d.SaveAs3(Path.Combine(outDir, name), 0, 1); Console.WriteLine("  " + name + (e == 0 ? "" : " (error " + e + ")")); }
  static void Box(double x0, double y0, double z0, double x1, double y1, double z1) { d.ViewZoomTo2(x0 / 1000, y0 / 1000, z0 / 1000, x1 / 1000, y1 / 1000, z1 / 1000); }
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
    foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes,
                              swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
      d.Extension.SetUserPreferenceToggle((int)t, 0, false);
    // dipper, door, bail, braces and the handle end: side view (machine right) and two isometrics.
    // "WK20_pitch_brace" matches the one-piece braces and the adjustable rods and tubes (G_brace_adjust); "WK20_bail" the free bail (G_bail_free)
    var dip = new[] { "WK20_dipper_v", "WK20_pitch_brace", "WK20_bail", "WK20_dipper_door" };
    d.ShowNamedView2("*Front", -1); ZoomTo(dip, 1); Save("v04_dipper_side.png");
    d.ShowNamedView2("*Isometric", -1); ZoomTo(dip, 1); Save("v04_dipper_iso.png");
    d.ShowNamedView2("*Trimetric", -1); ZoomTo(dip, 1); Save("v04_dipper_trimetric.png");
    // the free bail on its side pins, with the equalizer the hoist ropes pull on
    d.ShowNamedView2("*Isometric", -1); ZoomTo(new[] { "WK20_bail" }, 2); Save("v04_bail_iso.png");
    // each hoist rope in one piece: dead wraps on the drum, back fall, over the point sheave, down to the bail equalizer
    d.ShowNamedView2("*Front", -1); ZoomTo(new[] { "WK20_hoist_ropes" }, 0); Save("v04_hoist_rope_side.png");
    // boom foot: forked eyes, clevis lugs, pins and keepers on the revolving frame (side view, top view, isometric with the front end hidden)
    d.ShowNamedView2("*Front", -1); Box(2200, 2900, -1200, 5200, 5600, 1200); Save("v04_boom_foot_side.png");
    d.ShowNamedView2("*Isometric", -1); d.ViewZoomtofit2();
    sw.CloseDoc(d.GetTitle());   // closed without saving: only the view was changed
    // the fork itself: the upper works part with the outer clevis lugs, their keepers and the walkway railings hidden
    string up = Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(asm)), "3_parts", "WK20_upper_works_house_boom_v04.SLDPRT");
    d = (ModelDoc2)sw.OpenDoc6(up, (int)swDocumentTypes_e.swDocPART, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref err, ref warn);
    if (d == null) throw new Exception("could not open " + up + " (error " + err + ")");
    sw.ActivateDoc3(d.GetTitle(), false, 0, ref err);
    foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes,
                              swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
      d.Extension.SetUserPreferenceToggle((int)t, 0, false);
    foreach (var o in (object[])((PartDoc)d).GetBodies2((int)swBodyType_e.swSolidBody, false))
    { var b = (Body2)o; string n = b.Name; if (n.EndsWith("_out") && n.StartsWith("Boom_foot_lug") || n.StartsWith("Keeper_boom_foot") || n.StartsWith("Bolt_keeper_boom_foot") || n.StartsWith("Railing") || n.StartsWith("Walkway")) b.HideBody(true); }
    d.ShowNamedView2("*Front", -1); Box(2400, 3100, -1200, 4900, 5100, 1200); Save("v04_boom_foot_fork_side.png");
    d.ShowNamedView2("*Front", -1); var mv = (ModelView)d.ActiveView; mv.RotateAboutCenter(0.45, -0.7); Box(2500, 3200, -1200, 4700, 5000, 1200); Save("v04_boom_foot_fork_iso.png");
    sw.CloseDoc(d.GetTitle());   // closed without saving: only the view and body visibility were changed
    // the dig bank part (motion study only): coal muck pile with the cut layer and the loose lumps (G_coal_pile)
    string bk = Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(asm)), "3_parts", "WK20_dig_bank_v04.SLDPRT");
    if (File.Exists(bk)) {
      bool wasOpen = sw.GetOpenDocumentByName(bk) != null;
      d = (ModelDoc2)sw.OpenDoc6(bk, (int)swDocumentTypes_e.swDocPART, (int)swOpenDocOptions_e.swOpenDocOptions_Silent, "", ref err, ref warn);
      if (d == null) throw new Exception("could not open " + bk + " (error " + err + ")");
      sw.ActivateDoc3(d.GetTitle(), false, 0, ref err);
      foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes,
                                swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
        d.Extension.SetUserPreferenceToggle((int)t, 0, false);
      d.ShowNamedView2("*Front", -1); d.ViewZoomtofit2(); Save("v04_coal_pile_side.png");
      // the slope faces the machine (-x): look at it from the machine side, a little from above and to one side
      d.ShowNamedView2("*Left", -1); var mvb = (ModelView)d.ActiveView; mvb.RotateAboutCenter(0.35, -0.6); d.ViewZoomtofit2(); Save("v04_coal_pile_face.png");
      if (!wasOpen) sw.CloseDoc(d.GetTitle());   // left open if the motion study already had it open; nothing was changed but the view
    }
  }
}
'@
[V04Views]::Run($Assembly, (Resolve-Path $OutDir).Path)
"pictures in $OutDir"
