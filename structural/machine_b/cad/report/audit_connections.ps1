# Connection audit of the WK-20 full-machine assembly (read-only: opens the saved assembly, measures, closes without saving).
# For every pair of bodies whose boxes are within 1 mm, SolidWorks' own interference check with "coincident = interference" says
# whether they touch or overlap. From that it reports:
#   1. bodies (or groups of bodies) inside a part that touch nothing else in that part: floating;
#   2. equipment that only rests on a surface, with no bolt, pin or keeper touching it (bolted feet not modelled);
#   3. which components touch which (the physical load paths between the moving parts), next to their mates.
# Written by Claude (AI) on 2026-11-27 for project MT-189, after the user asked whether any parts only sit on each other.
param(
    [string]$Asm = (Join-Path $PSScriptRoot '..\models\v04_machinery_details\1_full_machine\WK20_full_machine_v04.SLDASM'),
    [string]$Out = (Join-Path $PSScriptRoot '..\models\v04_machinery_details\1_full_machine\WK20_full_machine_v04_connections.md')
)
$api = 'C:\Program Files\SOLIDWORKS Corp\SOLIDWORKS\api\redist'
Add-Type -Path (Join-Path $api 'SolidWorks.Interop.sldworks.dll'); Add-Type -Path (Join-Path $api 'SolidWorks.Interop.swconst.dll')
Add-Type -ReferencedAssemblies (Join-Path $api 'SolidWorks.Interop.sldworks.dll'), (Join-Path $api 'SolidWorks.Interop.swconst.dll') -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Linq; using System.Collections.Generic; using System.Runtime.InteropServices;
using SolidWorks.Interop.sldworks; using SolidWorks.Interop.swconst;
public static class ConnAudit {
  class B { public string Comp, Name; public Body2 Body; public double[] Box; public double Vol; }
  static int[] parent;
  static int Find(int i) { while (parent[i] != i) { parent[i] = parent[parent[i]]; i = parent[i]; } return i; }
  static void Join(int a, int b) { a = Find(a); b = Find(b); if (a != b) parent[a] = b; }
  static string Stem(string comp) { int k = comp.LastIndexOf('-'); return k > 0 ? comp.Substring(0, k) : comp; }
  static bool Pre(string n, params string[] p) { foreach (var x in p) if (n.StartsWith(x)) return true; return false; }
  public static string Run(string asm, string outMd) {
    var sw = (SldWorks)Marshal.GetActiveObject("SldWorks.Application"); int e = 0, w = 0;
    var d = sw.OpenDoc6(asm, (int)swDocumentTypes_e.swDocASSEMBLY, (int)(swOpenDocOptions_e.swOpenDocOptions_Silent | swOpenDocOptions_e.swOpenDocOptions_ReadOnly), "", ref e, ref w);
    if (d == null) return "could not open (" + e + ")";
    var mod = (Modeler)sw.GetModeler(); var L = new List<B>(); var mates = new List<string>();
    foreach (var o in (object[])((AssemblyDoc)d).GetComponents(true)) {
      var c = (Component2)o; if (c.IsSuppressed()) continue; var pd = c.GetModelDoc2() as PartDoc; if (pd == null) continue;
      var mt = (MathTransform)c.Transform2;
      foreach (var ob in (object[])pd.GetBodies2((int)swBodyType_e.swSolidBody, true)) {
        var b = (Body2)((Body2)ob).Copy(); b.ApplyTransform(mt);
        var bx = (double[])b.GetBodyBox(); for (int i = 0; i < 6; i++) bx[i] *= 1000;
        L.Add(new B { Comp = c.Name2, Name = ((Body2)ob).Name, Body = b, Box = bx, Vol = ((double[])b.GetMassProperties(1.0))[3] });
      }
    }
    var mg = (Feature)((AssemblyDoc)d).FeatureByName("Mates");
    if (mg != null) for (var s = (Feature)mg.GetFirstSubFeature(); s != null; s = (Feature)s.GetNextSubFeature()) mates.Add(s.Name);
    int n = L.Count; parent = new int[n]; for (int i = 0; i < n; i++) parent[i] = i;
    var touch = new List<int>[n]; for (int i = 0; i < n; i++) touch[i] = new List<int>();
    int tested = 0;
    for (int i = 0; i < n; i++) for (int j = i + 1; j < n; j++) {
      var a = L[i].Box; var b = L[j].Box; double t = 1.0;
      if (a[0] > b[3] + t || b[0] > a[3] + t || a[1] > b[4] + t || b[1] > a[4] + t || a[2] > b[5] + t || b[2] > a[5] + t) continue;
      tested++; object f1, f2, ib; bool hit = false;
      try { hit = mod.CheckInterference(L[i].Body, L[j].Body, true, out f1, out f2, out ib) && ((f1 as object[]) != null && ((object[])f1).Length > 0 || (ib as object[]) != null && ((object[])ib).Length > 0); } catch { }
      if (!hit) continue;
      touch[i].Add(j); touch[j].Add(i);
      if (L[i].Comp == L[j].Comp) Join(i, j);
    }
    var sb = new StringBuilder();
    string stem = Path.GetFileNameWithoutExtension(asm), ver = stem.Substring(stem.LastIndexOf("_v") + 1);   // "v04", "v05", ...
    sb.AppendLine("# WK-20 " + ver + " full machine: connection audit"); sb.AppendLine();
    sb.AppendLine("Generated " + DateTime.Now.ToString("yyyy-MM-dd HH:mm") + " by `report/audit_connections.ps1` from `" + Path.GetFileName(asm) + "` (read-only).");
    sb.AppendLine(string.Format("{0} body instances, {1} close pairs tested with SolidWorks' interference check (touching faces count as contact).", n, tested));
    // 1. floating groups inside each component instance
    sb.AppendLine(); sb.AppendLine("## 1. Bodies that touch nothing else in their own part (floating)"); sb.AppendLine();
    var floating = new List<string>();
    foreach (var comp in L.Select(x => x.Comp).Distinct()) {
      var idx = Enumerable.Range(0, n).Where(i => L[i].Comp == comp).ToList(); if (idx.Count < 2) continue;
      var groups = idx.GroupBy(i => Find(i)).OrderByDescending(g => g.Sum(i => L[i].Vol)).ToList();
      foreach (var g in groups.Skip(1)) {
        var names = g.Select(i => L[i].Name).ToList(); var other = g.SelectMany(i => touch[i]).Where(j => L[j].Comp != comp).Select(j => Stem(L[j].Comp) + "/" + L[j].Name).Distinct().Take(4).ToList();
        floating.Add(string.Format("| {0} | {1} | {2} |", Stem(comp), string.Join(", ", names.Take(8).ToArray()) + (names.Count > 8 ? " (+" + (names.Count - 8) + ")" : ""), other.Count == 0 ? "nothing" : string.Join(", ", other.ToArray())));
      }
    }
    if (floating.Count == 0) sb.AppendLine("None: in every part, every body is joined to the main structure through touching or overlapping bodies.");
    else { sb.AppendLine("| Part | Floating bodies (not touching the part's main structure) | Touches in other parts |"); sb.AppendLine("|-|-|-|"); foreach (var r in floating.Distinct()) sb.AppendLine(r); }
    // 2. equipment that only rests on a surface
    sb.AppendLine(); sb.AppendLine("## 2. Equipment that only rests on a surface (no bolt, pin or keeper touching it)"); sb.AppendLine();
    sb.AppendLine("In the real machine these are bolted (motor feet, gearcase and cabinet flanges) or welded. Contact inside one part is rigid in the CAD, but for stress analysis a face contact is not a joint.");
    sb.AppendLine(); sb.AppendLine("| Part | Body | Rests on | Fasteners touching |"); sb.AppendLine("|-|-|-|-|");
    var equip = new[] { "Motor_", "Gearcase_", "Cabinet_", "Transformer_", "Switchgear", "Plinth_", "Drum_hoist_pedestal", "Drum_trip", "Collector_housing", "Brake_caliper", "Coupling_", "House_filter", "Operator_cab", "Gantry_apex_box", "Crowd_gearcase", "Propel_gearcase", "Boom_foot_lug", "Crawler_mount" };
    var seen = new HashSet<string>();
    for (int i = 0; i < n; i++) {
      if (!Pre(L[i].Name, equip)) continue; string key = Stem(L[i].Comp) + "/" + L[i].Name; if (!seen.Add(key)) continue;
      var on = touch[i].Where(j => L[j].Comp == L[i].Comp).Select(j => L[j].Name).Distinct().ToList();
      var fast = on.Where(x => Pre(x, "Bolt_", "Keeper_", "Flange_") || x.Contains("_pin") || x.Contains("shaft")).ToList();
      var rest = on.Where(x => !fast.Contains(x)).ToList();
      sb.AppendLine(string.Format("| {0} | {1} | {2} | {3} |", Stem(L[i].Comp), L[i].Name, rest.Count == 0 ? "**nothing**" : string.Join(", ", rest.Take(5).ToArray()), fast.Count == 0 ? "**none**" : string.Join(", ", fast.Take(5).ToArray())));
    }
    // 3. contacts between components
    sb.AppendLine(); sb.AppendLine("## 3. Contacts between components (physical load paths) and the mates"); sb.AppendLine();
    var pairs = new Dictionary<string, List<string>>();
    for (int i = 0; i < n; i++) foreach (var j in touch[i]) if (j > i && L[j].Comp != L[i].Comp) {
      string a = Stem(L[i].Comp), b = Stem(L[j].Comp); if (a.StartsWith("WK20_track_shoe") && b.StartsWith("WK20_track_shoe")) continue;
      string k = string.CompareOrdinal(a, b) < 0 ? a + " | " + b : b + " | " + a; List<string> lst; if (!pairs.TryGetValue(k, out lst)) pairs[k] = lst = new List<string>();
      lst.Add(L[i].Name + " / " + L[j].Name);
    }
    sb.AppendLine("| Components | Touching body pairs | Examples |"); sb.AppendLine("|-|-|-|");
    foreach (var kv in pairs.OrderBy(k => k.Key)) sb.AppendLine(string.Format("| {0} | {1} | {2} |", kv.Key, kv.Value.Count, string.Join("; ", kv.Value.Distinct().Take(4).ToArray())));
    sb.AppendLine(); sb.AppendLine("Mates in the assembly: " + string.Join(", ", mates.ToArray()) + ".");
    File.WriteAllText(outMd, sb.ToString());
    sw.CloseDoc(d.GetTitle());
    return string.Format("{0} bodies, {1} pairs tested, {2} floating groups; report {3}", n, tested, floating.Count, outMd);
  }
}
'@
[ConnAudit]::Run((Resolve-Path $Asm).Path, [IO.Path]::GetFullPath($Out))
