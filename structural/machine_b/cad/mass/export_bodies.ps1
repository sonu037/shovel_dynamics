# export_bodies.ps1 - every solid body of the WK-20 full-machine assembly with its volume, surface area and centroid, in machine
# coordinates at the assembly's pose (mm: X forward, Y up, Z lateral; swing axis at X = Z = 0, ground Y = 0). Read-only: opens the
# saved assembly, measures, closes it again if it was not open, saves nothing. Input to mass/mass_budget.py.
# Written by Claude (AI) on 2026-12-01 for project MT-189 (user request: a mass budget before stress analysis).
param(
    [string]$Asm = (Join-Path $PSScriptRoot '..\models\v04_machinery_details\1_full_machine\WK20_full_machine_v04.SLDASM'),
    [string]$Out = (Join-Path $PSScriptRoot 'wk20_v04_bodies.csv')
)
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Globalization; using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class BodyExport {
  public static string Run(string asm, string outCsv) {
    var sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); int e = 0, w = 0;
    var open = sw.GetOpenDocumentByName(asm) as ModelDoc2; bool wasOpen = open != null;
    var d = open ?? sw.OpenDoc6(asm, (int)swDocumentTypes_e.swDocASSEMBLY, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w);
    if (d == null) return "could not open (" + e + ")";
    var ci = CultureInfo.InvariantCulture; var sb = new StringBuilder(); int n = 0;
    // volume moments of inertia about the body's own centre, machine axes, density 1 (m^5): times a density gives kg m^2
    sb.AppendLine("component,part,body,volume_m3,area_m2,cx_mm,cy_mm,cz_mm,jxx_m5,jyy_m5,jzz_m5,jxy_m5,jzx_m5,jyz_m5");
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) {
      var c = (Component2)o; if (c.IsSuppressed()) continue; var pd = c.GetModelDoc2() as PartDoc; if (pd == null) continue;
      var mt = (MathTransform)c.Transform2; string part = Path.GetFileName(((ModelDoc2)pd).GetPathName());
      var bodies = (object[])pd.GetBodies2((int)swBodyType_e.swSolidBody, true); if (bodies == null) continue;
      foreach (var ob in bodies) {
        var src = (Body2)ob; var b = (Body2)src.Copy(); b.ApplyTransform(mt);
        var mp = (double[])b.GetMassProperties(1.0);   // centre of mass x, y, z (m), volume (m3), area (m2), ...
        sb.AppendLine(string.Join(",", new[] { c.Name2, part, src.Name.Replace(",", ";"),
          mp[3].ToString("G9", ci), mp[4].ToString("G9", ci), (mp[0] * 1000).ToString("F1", ci), (mp[1] * 1000).ToString("F1", ci), (mp[2] * 1000).ToString("F1", ci),
          mp[6].ToString("G9", ci), mp[7].ToString("G9", ci), mp[8].ToString("G9", ci), mp[9].ToString("G9", ci), mp[10].ToString("G9", ci), mp[11].ToString("G9", ci) }));
        n++;
      }
    }
    // the payload (not in this assembly): the payload part is drawn in the dipper part's frame, so the dipper component's transform
    // places it in the dipper at this pose. One row, component "payload", volume-weighted centroid of its layers
    string asmStem = Path.GetFileNameWithoutExtension(asm), sfx = asmStem.Substring(asmStem.LastIndexOf("_v"));   // "_v04", "_v05", ...
    string payload = Path.Combine(Path.GetDirectoryName(Path.GetDirectoryName(asm)), "3_parts", "WK20_dipper_payload" + sfx + ".SLDPRT");
    Component2 cd = null;
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) { var c = (Component2)o; if (Path.GetFileName(c.GetPathName()).StartsWith("WK20_dipper_v")) cd = c; }
    if (cd != null && File.Exists(payload)) {
      var pOpen = sw.GetOpenDocumentByName(payload) as ModelDoc2; bool pWas = pOpen != null;
      var pdoc = pOpen ?? sw.OpenDoc6(payload, (int)swDocumentTypes_e.swDocPART, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w);
      if (pdoc != null) {
        double V = 0, A = 0, X = 0, Y = 0, Z = 0; var mt = (MathTransform)cd.Transform2;
        // all layers, hidden ones too: the motion study saves the payload part with its layers hidden (dipper empty at the reference pose)
        var pbodies = (object[])((PartDoc)pdoc).GetBodies2((int)swBodyType_e.swSolidBody, false) ?? new object[0];
        foreach (var ob in pbodies) {
          var b = (Body2)((Body2)ob).Copy(); b.ApplyTransform(mt); var mp = (double[])b.GetMassProperties(1.0);
          V += mp[3]; A += mp[4]; X += mp[0] * mp[3]; Y += mp[1] * mp[3]; Z += mp[2] * mp[3];
        }
        sb.AppendLine(string.Join(",", new[] { "payload", Path.GetFileName(payload), "Payload_all_layers", V.ToString("G9", ci), A.ToString("G9", ci),
          (X / V * 1000).ToString("F1", ci), (Y / V * 1000).ToString("F1", ci), (Z / V * 1000).ToString("F1", ci), "", "", "", "", "", "" }));
        if (!pWas) sw.CloseDoc(pdoc.GetTitle());
      }
    }
    File.WriteAllText(outCsv, sb.ToString());
    if (!wasOpen) sw.CloseDoc(d.GetTitle());
    return n + " bodies (and the payload) written to " + outCsv;
  }
}
'@
[BodyExport]::Run((Resolve-Path $Asm).Path, [IO.Path]::GetFullPath($Out))
