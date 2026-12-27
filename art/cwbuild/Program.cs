using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Xml;
using CodeWalker.GameFiles;

// cwbuild <xml folder> <texture folder> <stream folder>
// Converts every .ydr.xml, .ytd.xml and .ytyp.xml with CodeWalker's own library, then loads each
// result back and checks it. Exits non-zero, listing the problems, if anything does not match.
static class Program
{
    static readonly List<string> bad = new();
    static XmlDocument Doc(string p) { var d = new XmlDocument(); d.Load(p); return d; }
    static void Check(bool ok, string what) { if (!ok) bad.Add(what); }

    static int Main(string[] a)
    {
        string xml = a[0], tex = a[1], dst = a[2];
        Directory.CreateDirectory(dst);
        var textures = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var f in Directory.GetFiles(xml, "*.ytd.xml"))
        {
            var o = Path.Combine(dst, Path.GetFileName(f)[..^4]);
            File.WriteAllBytes(o, XmlYtd.GetYtd(Doc(f), tex).Save());
            var y = new YtdFile(); y.Load(File.ReadAllBytes(o));
            foreach (var t in y.TextureDict.Textures.data_items)
            {
                textures.Add(t.Name);
                Check(t.Width > 0 && t.Data?.FullData?.Length > 0, $"{t.Name}: no pixels");
            }
            Console.WriteLine($"{Path.GetFileName(o)}: {textures.Count} textures, {new FileInfo(o).Length / 1024} KB");
        }
        var bounds = new Dictionary<uint, Drawable>(); long total = 0, largest = 0;
        foreach (var f in Directory.GetFiles(xml, "*.ydr.xml").OrderBy(x => x))
        {
            var name = Path.GetFileName(f)[..^8]; var src = Doc(f);
            var o = Path.Combine(dst, name + ".ydr");
            File.WriteAllBytes(o, XmlYdr.GetYdr(src, tex).Save());
            var y = new YdrFile(); y.Load(File.ReadAllBytes(o)); var d = y.Drawable;
            total += new FileInfo(o).Length; largest = Math.Max(largest, new FileInfo(o).Length);
            JenkIndex.Ensure(name); bounds[JenkHash.GenHash(name)] = d;
            Check(string.Equals(d.Name, name, StringComparison.OrdinalIgnoreCase), $"{name}: drawable is called {d.Name}");
            foreach (var s in d.ShaderGroup.Shaders.data_items)
                foreach (var p in s.ParametersList.Parameters.Where(p => p.DataType == 0))
                    Check(p.Data is TextureBase t && textures.Contains(t.Name), $"{name}: a texture is missing from the dictionary ({(p.Data as TextureBase)?.Name})");
            int Tris(DrawableModel[] m) => m?.Sum(x => x.Geometries.Sum(g => (int)g.IndicesCount / 3)) ?? 0;
            foreach (var (tag, m) in new[] { ("High", d.DrawableModels.High), ("Medium", d.DrawableModels.Med), ("Low", d.DrawableModels.Low) })
            {
                int want = src.SelectNodes($"/Drawable/DrawableModels{tag}//IndexBuffer/Data").Cast<XmlNode>().Sum(n => n.InnerText.Split((char[])null, StringSplitOptions.RemoveEmptyEntries).Length / 3);
                Check(want > 0 && Tris(m) == want, $"{name}: {tag} has {Tris(m)} triangles, source has {want}");
            }
            int cols = src.SelectNodes("/Drawable/Bounds/Children/Item").Count;
            Check(((d.Bound as BoundComposite)?.Children?.data_items?.Length ?? 0) == cols, $"{name}: collision boxes do not match");
        }
        Console.WriteLine($"{bounds.Count} models, {total / 1024} KB, largest {largest / 1024} KB");
        foreach (var f in Directory.GetFiles(xml, "*.ytyp.xml"))
        {
            var o = Path.Combine(dst, Path.GetFileName(f)[..^4]);
            File.WriteAllBytes(o, XmlMeta.GetRSCData(Doc(f)));
            var y = new YtypFile(); y.Load(File.ReadAllBytes(o));
            foreach (var t in y.AllArchetypes)
            {
                if (!bounds.Remove(t.Hash, out var d)) { bad.Add($"{t.Name}: archetype without a model"); continue; }
                Check((t.BBMin - d.BoundingBoxMin).Length() < .002 && (t.BBMax - d.BoundingBoxMax).Length() < .002, $"{t.Name}: archetype bounds differ from the model");
            }
            foreach (var h in bounds.Keys) bad.Add($"{JenkIndex.GetString(h)}: model without an archetype");
            Console.WriteLine($"{Path.GetFileName(o)}: {y.AllArchetypes.Length} archetypes");
        }
        Console.WriteLine(bad.Count == 0 ? "ALL FILES VERIFIED" : string.Join("\n", bad.Take(30)));
        return bad.Count == 0 ? 0 : 1;
    }
}
