# Read-only pictures of the v04 drives and electrical (step 3).
# Opens the full-machine assembly, hides components and bodies for each view only, saves PNGs, closes without saving.
# Written by Claude (AI) on 2026-11-27 for project MT-189.
param(
    [string]$Asm = (Join-Path $PSScriptRoot '..\models\v04_machinery_details\1_full_machine\WK20_full_machine_v04.SLDASM'),
    [string]$OutDir = (Join-Path $PSScriptRoot 'img')
)
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Collections.Generic; using System.Threading; using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class DriveViews {
  static ModelDoc2 d; static List<Component2> comps = new List<Component2>(); static List<Body2> hidden = new List<Body2>();
  static void Shot(string dir, string view, string name, double[] box) {
    d.ShowNamedView2(view, -1);
    if (box == null) d.ViewZoomtofit2(); else d.ViewZoomTo2(box[0] / 1000, box[1] / 1000, box[2] / 1000, box[3] / 1000, box[4] / 1000, box[5] / 1000);
    d.GraphicsRedraw2(); Thread.Sleep(700); d.SaveAs3(Path.Combine(dir, name), 0, 1);
  }
  static void Only(params string[] prefixes) {   // component visibility for this view
    foreach (var c in comps) { bool keep = false; foreach (var p in prefixes) if (c.Name2.StartsWith(p)) keep = true;
      c.Visible = keep ? (int)swComponentVisibilityState_e.swComponentVisible : (int)swComponentVisibilityState_e.swComponentHidden; }
  }
  static void Hide(string compPrefix, Func<string, double[], bool> rule) {   // bodies of one component's part, in memory only
    foreach (var c in comps) {
      if (!c.Name2.StartsWith(compPrefix)) continue;
      var pd = (PartDoc)c.GetModelDoc2(); if (pd == null) continue;
      foreach (var o in (object[])pd.GetBodies2((int)swBodyType_e.swSolidBody, false)) {
        var b = (Body2)o; var bx = (double[])b.GetBodyBox(); for (int i = 0; i < 6; i++) bx[i] *= 1000;
        if (rule(b.Name, bx)) { b.HideBody(true); hidden.Add(b); }
      }
    }
  }
  static void ShowAll() { foreach (var b in hidden) b.HideBody(false); hidden.Clear(); }
  static bool Pre(string n, params string[] p) { foreach (var x in p) if (n.StartsWith(x)) return true; return false; }
  public static string Run(string asm, string dir) {
    var sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); int e = 0, w = 0;
    d = sw.OpenDoc6(asm, (int)swDocumentTypes_e.swDocASSEMBLY, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w);
    if (d == null) return "could not open (" + e + ")";
    sw.ActivateDoc3(d.GetTitle(), false, 0, ref e);
    foreach (var t in new[] { swUserPreferenceToggle_e.swDisplayPlanes, swUserPreferenceToggle_e.swDisplayAxes, swUserPreferenceToggle_e.swDisplayTemporaryAxes, swUserPreferenceToggle_e.swDisplayOrigins, swUserPreferenceToggle_e.swDisplaySketches, swUserPreferenceToggle_e.swDisplayCurves })
      d.Extension.SetUserPreferenceToggle((int)t, 0, false);
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) comps.Add((Component2)o);
    string up = "WK20_upper_works_house_boom", lo = "WK20_lower_works";
    // 1-2: house interior from above and in iso: roof, cab, raised rear box, everything on or above the roof and in front of the house hidden
    Only(up);
    Hide(up, (n, b) => Pre(n, "House_roof", "House_raised", "Operator_cab", "Cab_", "House_filter", "Railing_", "Gantry", "Suspension_", "Susp_pin", "Stairs_landing", "Hoist_backfall")
                       || b[1] >= 7140 || b[0] >= 2600);
    Shot(dir, "*Top", "WK20_v04_drives_plan.png", null);
    Hide(up, (n, b) => n == "House" || Pre(n, "Walkway_", "Stairs_", "Boarding_", "Brand_"));
    Shot(dir, "*Isometric", "WK20_v04_drives_iso.png", null);
    ShowAll();
    // 3: side elevation through the house (near wall, cab side items and the drive cabinets removed); roof kept, so the rope opening shows
    Only(up, lo);
    Hide(up, (n, b) => n == "House" || Pre(n, "Cabinet_drive", "Operator_cab", "Cab_", "Stairs_", "Railing_stair", "Railing_landing", "Brand_", "Walkway_L", "Walkway_R", "Boarding_"));
    Shot(dir, "*Front", "WK20_v04_drives_side.png", new double[] { -9500, 1500, 0, 6000, 10500, 0 });
    ShowAll();
    // 4: lower works from above: propel motors on the gearcases, collector rings on the swing centre
    Only(lo);
    Shot(dir, "*Top", "WK20_v04_lower_drives_plan.png", null);
    Only(lo, "WK20_track_shoe", "WK20_crawler");
    Shot(dir, "*Isometric", "WK20_v04_lower_drives_iso.png", null);
    sw.CloseDoc(d.GetTitle());
    return "ok";
  }
}
'@
New-Item -ItemType Directory -Force $OutDir | Out-Null
[DriveViews]::Run((Resolve-Path $Asm).Path, (Resolve-Path $OutDir).Path)
