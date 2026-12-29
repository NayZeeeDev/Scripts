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
    static MloArchetype interior;

    // The building's collision and placement. Every piece of furniture is resolved to world space by
    // CodeWalker and compared with where the script's own layout puts it.
    static void Building(string xml, string dst)
    {
        Directory.CreateDirectory(dst);
        var yb = Path.Combine(dst, interior.Name + ".ybn");
        File.WriteAllBytes(yb, XmlYbn.GetYbn(Doc(Path.Combine(xml, interior.Name + ".ybn.xml"))).Save());
        var ybn = new YbnFile(); ybn.Load(File.ReadAllBytes(yb));
        var bvh = (ybn.Bounds as BoundComposite)?.Children?.data_items?[0] as BoundBVH;
        Check(bvh != null, "collision did not load");
        int want = Doc(Path.Combine(xml, interior.Name + ".ybn.xml")).SelectNodes("//Triangle").Count;
        Check(bvh.Polygons.Length == want, $"collision has {bvh.Polygons.Length} triangles, source has {want}");
        Check(bvh.BVH?.Nodes?.data_items?.Length > 0, "collision has no search tree");
        var ids = bvh.Polygons.Select((_, i) => (int)bvh.GetMaterial(i).RoomId).ToHashSet();
        Check(ids.SetEquals(Enumerable.Range(1, interior.rooms.Length - 1)), "collision rooms are " + string.Join(",", ids));
        // Floor level must be solid from above in every room, or people fall through
        double Up(BoundPolygonTriangle t) => SharpDX.Vector3.Cross(t.Vertex2 - t.Vertex1, t.Vertex3 - t.Vertex1).Z / 2;
        var level = bvh.Polygons.Select((p, i) => (t: p as BoundPolygonTriangle, room: (int)bvh.GetMaterial(i).RoomId)).Where(p => p.t != null && new[] { p.t.Vertex1, p.t.Vertex2, p.t.Vertex3 }.All(v => Math.Abs(v.Z) < .004f)).ToArray();
        foreach (var r in ids) { double up = level.Where(p => p.room == r).Sum(p => Math.Max(0, Up(p.t))); Check(up > (r == 1 ? 120 : 15), $"room {r} has only {up:0} m2 of floor facing up"); }

        var ym = Path.Combine(dst, "nz_salon_mlo.ymap");
        File.WriteAllBytes(ym, XmlMeta.GetRSCData(Doc(Path.Combine(xml, "nz_salon_mlo.ymap.xml"))));
        var ymap = new YmapFile(); ymap.Load(File.ReadAllBytes(ym));
        var inst = ymap.AllEntities.Single(e => e.IsMlo);
        Check(inst._CEntityDef.archetypeName.Hash == interior.Hash, "the map places a different interior");
        Check(ymap.AllEntities.Length == 1, "the map should hold only the interior");
        // The shopfront signs: one ordinary entity, standing exactly where the interior does
        var fm = Path.Combine(dst, "nz_salon_front.ymap");
        File.WriteAllBytes(fm, XmlMeta.GetRSCData(Doc(Path.Combine(xml, "nz_salon_front.ymap.xml"))));
        var front = new YmapFile(); front.Load(File.ReadAllBytes(fm));
        var fx = File.ReadAllText(Path.Combine(xml, "expect_front.txt")).Split(' '); double fh = double.Parse(fx[4]) * Math.PI / 180;
        Check(front.AllEntities.Length == 1 && front.AllEntities[0]._CEntityDef.archetypeName.Hash == JenkHash.GenHash(fx[0]), "the shopfront map places something else");
        var fe = front.AllEntities[0]; var ff = SharpDX.Vector3.Transform(SharpDX.Vector3.UnitY, fe.Orientation);
        Check((fe.Position - new SharpDX.Vector3(float.Parse(fx[1]), float.Parse(fx[2]), float.Parse(fx[3]))).Length() < .01, $"signs are at {fe.Position}");
        Check(Math.Abs(ff.X + Math.Sin(fh)) + Math.Abs(ff.Y - Math.Cos(fh)) < .01, $"signs face {ff}");
        var mf = Path.Combine(dst, "_manifest.ymf");
        File.WriteAllBytes(mf, XmlPso.GetPso(Doc(Path.Combine(xml, "_manifest.ymf.xml"))).Save());
        var ymf = new YmfFile(); ymf.Load(File.ReadAllBytes(mf), null);
        Check(MetaXml.GetXml(ymf, out _).Contains("CInteriorBoundsFiles"), "the interior manifest did not load");
        var expect = File.ReadAllLines(Path.Combine(xml, "expect.txt")).Select(l => l.Split(' ')).ToArray();
        Check(interior.entities.Length == expect.Length, "furniture count differs");
        for (int i = 0; i < Math.Min(expect.Length, interior.entities.Length); i++)
        {
            var e = new YmapEntityDef(inst, interior.entities[i], i); var x = expect[i];
            var p = new SharpDX.Vector3(float.Parse(x[1]), float.Parse(x[2]), float.Parse(x[3])); double h = double.Parse(x[4]) * Math.PI / 180;
            Check(e._CEntityDef.archetypeName.Hash == JenkHash.GenHash(x[0]), $"piece {i} is not {x[0]}");
            Check((e.Position - p).Length() < .01, $"{x[0]} is at {e.Position}, the script expects {p}");
            var f = SharpDX.Vector3.Transform(SharpDX.Vector3.UnitY, e.Orientation);
            Check(Math.Abs(f.X + Math.Sin(h)) + Math.Abs(f.Y - Math.Cos(h)) < .01, $"{x[0]} faces {f}, heading should be {x[4]}");
        }
        var attached = interior.rooms.SelectMany(r => r.AttachedObjects ?? new uint[0]).Concat(interior.portals.SelectMany(p => p.AttachedObjects ?? new uint[0])).OrderBy(v => v).ToArray();
        Check(attached.SequenceEqual(Enumerable.Range(0, interior.entities.Length).Select(v => (uint)v)), "some furniture is in no room, or in two");
        foreach (var r in interior.rooms) Console.WriteLine($"  room {r.RoomName}: {r.AttachedObjects?.Length ?? 0} pieces, {r._Data.portalCount} portals");
        Check(interior.portals.Length == inst.MloInstance.Instance.numExitPortals + interior.rooms.Length - 2 && interior.portals.All(p => p.Corners?.Length == 4), "portals did not load");
        Console.WriteLine($"interior at {inst.Position}: {interior.entities.Length} pieces, {interior.portals.Length} portals, {want} collision triangles");
    }
    static XmlDocument Doc(string p) { var d = new XmlDocument(); d.Load(p); return d; }
    static void Check(bool ok, string what) { if (!ok) bad.Add(what); }

    // cwbuild unpack <game files> <xml folder>: the attached studio, as text for art/studio.py
    static int Unpack(string src, string dst)
    {
        Directory.CreateDirectory(dst);
        foreach (var f in Directory.GetFiles(src))
        {
            var b = File.ReadAllBytes(f); string x = null;
            switch (Path.GetExtension(f).ToLowerInvariant())
            {
                case ".ydr": { var y = new YdrFile(); y.Load(b); x = YdrXml.GetXml(y, Path.Combine(dst, Path.GetFileNameWithoutExtension(f))); break; }
                case ".ybn": { var y = new YbnFile(); y.Load(b); x = YbnXml.GetXml(y); break; }
                case ".ymap": { var y = new YmapFile(); y.Load(b); x = MetaXml.GetXml(y, out _); break; }
                case ".ytyp": { var y = new YtypFile(); y.Load(b); x = MetaXml.GetXml(y, out _); break; }
            }
            if (x != null) File.WriteAllText(Path.Combine(dst, Path.GetFileName(f) + ".xml"), x);
        }
        return 0;
    }

    static int Main(string[] a)
    {
        foreach (var n in new[] { "normal_spec", "normal", "emissive", "emissivenight", "default", "spec", "glass" }) JenkIndex.Ensure(n);
        if (a[0] == "unpack") return Unpack(a[1], a[2]);
        string xml = a[0], tex = a[1], dst = a[2];
        Directory.CreateDirectory(dst);
        var dicts = new Dictionary<uint, HashSet<string>>();   // texture dictionary -> its textures
        var needs = new Dictionary<uint, HashSet<string>>();   // model -> textures it uses
        foreach (var f in Directory.GetFiles(xml, "*.ytd.xml"))
        {
            var o = Path.Combine(dst, Path.GetFileName(f)[..^4]);
            File.WriteAllBytes(o, XmlYtd.GetYtd(Doc(f), tex).Save());
            var y = new YtdFile(); y.Load(File.ReadAllBytes(o));
            var textures = dicts[JenkHash.GenHash(Path.GetFileName(f)[..^8])] = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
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
                {
                    Check(p.Data is TextureBase, $"{name}: a texture slot is empty");
                    if (p.Data is TextureBase t) { if (!needs.TryGetValue(JenkHash.GenHash(name), out var u)) needs[JenkHash.GenHash(name)] = u = new(); u.Add(t.Name); }
                }
            int Tris(DrawableModel[] m) => m?.Sum(x => x.Geometries.Sum(g => (int)g.IndicesCount / 3)) ?? 0;
            foreach (var (tag, m) in new[] { ("High", d.DrawableModels.High), ("Medium", d.DrawableModels.Med), ("Low", d.DrawableModels.Low) })
            {
                int want = src.SelectNodes($"/Drawable/DrawableModels{tag}//IndexBuffer/Data").Cast<XmlNode>().Sum(n => n.InnerText.Split((char[])null, StringSplitOptions.RemoveEmptyEntries).Length / 3);
                Check((want > 0 || tag != "High") && Tris(m) == want, $"{name}: {tag} has {Tris(m)} triangles, source has {want}");
            }
            int cols = src.SelectNodes("/Drawable/Bounds/Children/Item").Count;
            Check(name.EndsWith("_door") ? d.Bound is BoundBox : ((d.Bound as BoundComposite)?.Children?.data_items?.Length ?? 0) == cols, $"{name}: collision boxes do not match");
        }
        Console.WriteLine($"{bounds.Count} models, {total / 1024} KB, largest {largest / 1024} KB");
        foreach (var f in Directory.GetFiles(xml, "*.ytyp.xml"))
        {
            var o = Path.Combine(dst, Path.GetFileName(f)[..^4]);
            File.WriteAllBytes(o, XmlMeta.GetRSCData(Doc(f)));
            var y = new YtypFile(); y.Load(File.ReadAllBytes(o));
            foreach (var t in y.AllArchetypes)
            {
                if (t is MloArchetype m) { interior = m; continue; }
                if (needs.TryGetValue(t.Hash, out var want)) foreach (var x in want) Check(dicts.TryGetValue(t._BaseArchetypeDef.textureDictionary, out var have) && have.Contains(x), $"{t.Name}: {x} is not in its texture dictionary");
                if (!bounds.Remove(t.Hash, out var d)) { bad.Add($"{t.Name}: archetype without a model"); continue; }
                Check((t.BBMin - d.BoundingBoxMin).Length() < .002 && (t.BBMax - d.BoundingBoxMax).Length() < .002, $"{t.Name}: archetype bounds differ from the model");
            }
            foreach (var h in bounds.Keys) bad.Add($"{JenkIndex.GetString(h)}: model without an archetype");
            Console.WriteLine($"{Path.GetFileName(o)}: {y.AllArchetypes.Length} archetypes");
        }
        if (interior != null) Building(xml, Path.Combine(dst, "mlo"));
        Console.WriteLine(bad.Count == 0 ? "ALL FILES VERIFIED" : string.Join("\n", bad.Take(30)));
        return bad.Count == 0 ? 0 : 1;
    }
}
