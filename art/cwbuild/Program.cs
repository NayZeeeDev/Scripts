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
        var corners = File.ReadAllLines(Path.Combine(xml, "expect_portals.txt")).Select(l => l.Split(' ').Select(float.Parse).ToArray()).ToArray();
        for (int i = 0; i < corners.Length; i++) for (int k = 0; k < 4; k++)
            Check((P3(interior.portals[i].Corners[k]) - new SharpDX.Vector3(corners[i][k * 3], corners[i][k * 3 + 1], corners[i][k * 3 + 2])).Length() < .002, $"portal {i} corner {k} is at {interior.portals[i].Corners[k]}");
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

    // --- Crash audit ----------------------------------------------------------------------------
    // Reads finished files the way the game will and looks for what is known to take clients down:
    // indices past the end of a mesh, broken numbers, shader settings the shader does not have, missing
    // textures, flat portals, tangled collision, and files or dictionaries too big to stream.
    static readonly Dictionary<string, string> SHADERS = new()   // from Rockstar's own models, and the original studio
    {
        ["normal_spec"] = "DiffuseSampler BumpSampler SpecSampler HardAlphaBlend useTessellation wetnessMultiplier bumpiness specMapIntMask specularIntensityMult specularFalloffMult specularFresnel|0|T",
        ["normal_spec_alpha"] = "DiffuseSampler BumpSampler SpecSampler HardAlphaBlend useTessellation wetnessMultiplier bumpiness specMapIntMask specularIntensityMult specularFalloffMult specularFresnel|1|T",
        ["spec"] = "DiffuseSampler SpecSampler HardAlphaBlend useTessellation wetnessMultiplier specMapIntMask specularIntensityMult specularFalloffMult specularFresnel globalAnimUV1 globalAnimUV0|0|",
        ["emissive"] = "DiffuseSampler matMaterialColorScale HardAlphaBlend useTessellation emissiveMultiplier globalAnimUV1 globalAnimUV0|0|",
        ["emissivenight"] = "DiffuseSampler matMaterialColorScale HardAlphaBlend useTessellation emissiveMultiplier|0|",
    };
    static (long sys, long gfx) Pages(byte[] b)     // memory a file asks for, from its header
    {
        if (b.Length < 16 || BitConverter.ToUInt32(b, 0) != 0x37435352) return (0, 0);
        long Size(uint f) => (long)(0x200 << (int)(f & 15)) * (((f >> 27) & 1) + (((f >> 26) & 1) << 1) + (((f >> 25) & 1) << 2) + (((f >> 24) & 1) << 3) + (((f >> 17) & 0x7F) << 4) + (((f >> 11) & 0x3F) << 5) + (((f >> 7) & 0xF) << 6) + (((f >> 5) & 3) << 7) + (((f >> 4) & 1) << 8));
        return (Size(BitConverter.ToUInt32(b, 8)), Size(BitConverter.ToUInt32(b, 12)));
    }
    static bool Fine(float v) => !float.IsNaN(v) && !float.IsInfinity(v) && Math.Abs(v) < 1e6;
    static int Audit(string dir, string skip)
    {
        const long MB = 1 << 20; var files = Directory.GetFiles(dir, "*", SearchOption.AllDirectories).Where(f => skip == null || !f.Contains(skip)).OrderBy(f => f).ToArray();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase); var dicts = new Dictionary<uint, HashSet<string>>(); var needs = new Dictionary<uint, HashSet<string>>(); var models = new Dictionary<uint, Drawable>(); var bounds = new HashSet<uint>();
        long video = 0, tris = 0; int geos = 0; foreach (var n in SHADERS.Keys) JenkIndex.Ensure(n);
        foreach (var n in files.Select(f => Path.GetFileNameWithoutExtension(f))) JenkIndex.Ensure(n.ToLowerInvariant());
        foreach (var f in files)
        {
            var name = Path.GetFileNameWithoutExtension(f); var ext = Path.GetExtension(f).ToLowerInvariant(); var b = File.ReadAllBytes(f);
            Check(seen.Add(Path.GetFileName(f)), $"{Path.GetFileName(f)}: two files with one name");
            var (sys, gfx) = Pages(b); Check(sys <= 16 * MB && gfx <= 16 * MB, $"{Path.GetFileName(f)}: asks for {sys / MB} + {gfx / MB} MB");
            if (ext == ".ytd")
            {
                var y = new YtdFile(); y.Load(b); video += gfx; var set = dicts[JenkHash.GenHash(name.ToLowerInvariant())] = new(StringComparer.OrdinalIgnoreCase);
                foreach (var t in y.TextureDict.Textures.data_items)
                {
                    set.Add(t.Name); bool pow(int v) => v > 0 && (v & (v - 1)) == 0;
                    Check(pow(t.Width) && pow(t.Height) && t.Width <= 2048 && t.Height <= 2048, $"{name}/{t.Name}: {t.Width} x {t.Height}");
                    int most = 1; for (int v = Math.Min(t.Width, t.Height); v > 1; v >>= 1) most++;
                    Check(t.Levels >= 1 && t.Levels <= most - (t.Format == TextureFormat.D3DFMT_A8R8G8B8 ? 0 : 2), $"{name}/{t.Name}: {t.Levels} mip levels for {t.Width} pixels");
                }
            }
            else if (ext == ".ydr")
            {
                var y = new YdrFile(); y.Load(b); var d = y.Drawable; var h = JenkHash.GenHash(name.ToLowerInvariant()); models[h] = d; needs[h] = new(StringComparer.OrdinalIgnoreCase); var sh = d.ShaderGroup.Shaders.data_items;
                foreach (var s in sh)
                {
                    var sn = JenkIndex.GetString(s.Name.Hash); if (!Check2(SHADERS.TryGetValue(sn, out var spec), $"{name}: shader {sn} has not been checked")) continue;
                    var p = spec.Split('|'); var got = string.Join(" ", s.ParametersList.Hashes.Select(x => x.ToString()));
                    Check(string.Equals(got, p[0], StringComparison.OrdinalIgnoreCase), $"{name}: {sn} settings are {got}"); Check(s.RenderBucket == int.Parse(p[1]), $"{name}: {sn} is in bucket {s.RenderBucket}");
                    foreach (var q in s.ParametersList.Parameters.Where(q => q.DataType == 0)) { Check(q.Data is TextureBase, $"{name}: empty texture slot"); if (q.Data is TextureBase t) needs[h].Add(t.Name); }
                }
                foreach (var (tag, set) in new[] { ("high", d.DrawableModels.High), ("medium", d.DrawableModels.Med), ("low", d.DrawableModels.Low) })
                    foreach (var g in (set ?? Array.Empty<DrawableModel>()).SelectMany(m => m.Geometries))
                    {
                        geos++; tris += tag == "high" ? g.IndicesCount / 3 : 0; var ix = g.IndexBuffer.Indices; var vd = g.VertexData; int n = g.VerticesCount;
                        Check(n > 0 && n <= 65535 && vd != null && vd.VertexCount == n, $"{name} {tag}: {n} vertices"); Check(ix.Length % 3 == 0 && ix.Length > 0 && ix.Length == g.IndicesCount && ix.Max() < n, $"{name} {tag}: an index points past the last vertex");
                        Check(g.ShaderID < sh.Length, $"{name} {tag}: no such shader"); var tan = SHADERS.TryGetValue(JenkIndex.GetString(sh[g.ShaderID].Name.Hash), out var q) && q.EndsWith("T"); var types = vd.Info.Flags;
                        Check(((types >> 14) & 1) == (tan ? 1u : 0u), $"{name} {tag}: vertex layout does not suit its shader"); bool ok = true, inside = true; int st = vd.VertexStride;
                        for (int i = 0; i < n; i++) { var o = i * st; float x = BitConverter.ToSingle(vd.VertexBytes, o), yy = BitConverter.ToSingle(vd.VertexBytes, o + 4), z = BitConverter.ToSingle(vd.VertexBytes, o + 8); for (int k = 0; k < st / 4; k++) if (k != 6 && !Fine(BitConverter.ToSingle(vd.VertexBytes, o + k * 4))) ok = false; if (x < d.BoundingBoxMin.X - .03f || yy < d.BoundingBoxMin.Y - .03f || z < d.BoundingBoxMin.Z - .03f || x > d.BoundingBoxMax.X + .03f || yy > d.BoundingBoxMax.Y + .03f || z > d.BoundingBoxMax.Z + .03f) inside = false; }
                        Check(ok, $"{name} {tag}: broken numbers in the mesh"); Check(inside, $"{name} {tag}: mesh is bigger than its box");
                    }
                if (d.Bound != null) { bounds.Add(h); foreach (var c in d.Bound is BoundComposite bc ? bc.Children.data_items : new[] { d.Bound }) Check(c != null && Fine(c.SphereRadius) && c.SphereRadius > 0 && c.BoxMax.X > c.BoxMin.X && c.BoxMax.Y > c.BoxMin.Y && c.BoxMax.Z > c.BoxMin.Z, $"{name}: flat or broken collision box"); }
            }
            else if (ext == ".ybn")
            {
                var y = new YbnFile(); y.Load(b); bounds.Add(JenkHash.GenHash(name.ToLowerInvariant()));
                foreach (var c in (y.Bounds is BoundComposite bc ? bc.Children.data_items : new[] { y.Bounds }).OfType<BoundGeometry>())
                {
                    Check(c.Polygons.Length <= 32767 && c.Vertices.Length <= 32767, $"{name}: {c.Polygons.Length} polygons, {c.Vertices.Length} vertices"); Check(c.Vertices.All(v => Fine(v.X) && Fine(v.Y) && Fine(v.Z)), $"{name}: broken collision points");
                    int flat = 0; for (int i = 0; i < c.Polygons.Length; i++) { if (c.Polygons[i] is not BoundPolygonTriangle t) continue; Check(new[] { t.vertIndex1, t.vertIndex2, t.vertIndex3 }.All(v => v >= 0 && v < c.Vertices.Length), $"{name}: polygon {i} uses a point that is not there"); if (SharpDX.Vector3.Cross(t.Vertex2 - t.Vertex1, t.Vertex3 - t.Vertex1).Length() < 1e-6) flat++; }
                    Check(flat == 0, $"{name}: {flat} collision triangles have no area"); Check(c.PolygonMaterialIndices == null || c.PolygonMaterialIndices.All(m => m < c.Materials.Length), $"{name}: collision uses a material that is not there");
                }
            }
        }
        foreach (var f in files.Where(f => f.EndsWith(".ytyp")))
        {
            var y = new YtypFile(); y.Load(File.ReadAllBytes(f)); var names = new HashSet<uint>();
            foreach (var t in y.AllArchetypes)
            {
                Check(names.Add(t.Hash), $"{t.Name}: defined twice"); var phys = t._BaseArchetypeDef.physicsDictionary.Hash; Check(phys == 0 || bounds.Contains(phys), $"{t.Name}: its collision is missing");
                if (t is not MloArchetype m) { Check(models.ContainsKey(t.Hash), $"{t.Name}: no model"); if (needs.TryGetValue(t.Hash, out var want)) foreach (var x in want) Check(dicts.TryGetValue(t._BaseArchetypeDef.textureDictionary, out var have) && have.Contains(x), $"{t.Name}: texture {x} is not in its dictionary"); continue; }
                Check(m.entities.Length < 1024 && m.rooms.Length < 32, "the interior is too complex");
                foreach (var (e, i) in m.entities.Select((e, i) => (e, i))) Check(Fine(e._Data.position.X) && Math.Abs(e._Data.rotation.LengthSquared() - 1) < .001, $"interior piece {i}: bad placement");
                foreach (var (r, i) in m.rooms.Select((r, i) => (r, i))) { Check(r._Data.portalCount == m.portals.Count(p => p._Data.roomFrom == i || p._Data.roomTo == i), $"room {i}: wrong portal count"); foreach (var o in r.AttachedObjects ?? new uint[0]) Check(o < m.entities.Length, $"room {i}: piece {o} does not exist"); }
                foreach (var (p, i) in m.portals.Select((p, i) => (p, i)))
                {
                    var c = p.Corners.Select(P3).ToArray(); Check(p._Data.roomFrom < m.rooms.Length && p._Data.roomTo < m.rooms.Length && p._Data.roomFrom != p._Data.roomTo, $"portal {i}: rooms"); if (!Check2(c.Length == 4, $"portal {i}: {c.Length} corners")) continue;
                    var n = SharpDX.Vector3.Cross(c[1] - c[0], c[2] - c[0]); var area = (n.Length() + SharpDX.Vector3.Cross(c[2] - c[0], c[3] - c[0]).Length()) / 2; Check(area > .5, $"portal {i} is flat: {area:0.00} m2"); n.Normalize(); Check(Math.Abs(SharpDX.Vector3.Dot(c[3] - c[0], n)) < .01, $"portal {i} is bent");
                    foreach (var o in p.AttachedObjects ?? new uint[0]) Check(o < m.entities.Length, $"portal {i}: piece {o} does not exist");
                }
            }
        }
        Console.WriteLine($"{files.Length} files, {models.Count} models, {geos} meshes, {tris:N0} triangles, {video / MB} MB of textures");
        Console.WriteLine(bad.Count == 0 ? "AUDIT PASSED: nothing known to crash a client" : string.Join("\n", bad.Distinct().Take(40)));
        return bad.Count == 0 ? 0 : 1;
    }
    static SharpDX.Vector3 P3(SharpDX.Vector4 v) => new(v.X, v.Y, v.Z);
    static bool Check2(bool ok, string what) { Check(ok, what); return ok; }

    static int Main(string[] a)
    {
        foreach (var n in new[] { "normal_spec", "normal", "emissive", "emissivenight", "default", "spec", "glass" }) JenkIndex.Ensure(n);
        if (a[0] == "unpack") return Unpack(a[1], a[2]);
        if (a[0] == "audit") return Audit(a[1], a.Length > 2 ? a[2] : null);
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
