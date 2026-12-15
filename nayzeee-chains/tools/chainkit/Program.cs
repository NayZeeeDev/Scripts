// chainkit: turns chain clothing (a .ydd and its texture .ytd files) into props for nayzeee-chains.
// Built on CodeWalker.Core, the same way as the Wig Snatch hairkit.
//
//   chainkit scan  --out <props> [--drop dir]... [--roots-file f] [root ...]   what's new / changed / gone
//   chainkit build --out <props> [--all] [--tex 1024] [--icons 256] [--lod 60] [--drop dir]... [--roots-file f] [root ...]
//   chainkit icons --out <props> [--icons 256]                                  redraw the preview icons only
//
// Two kinds of source:
//   --drop dir   a folder of downloaded chains, one sub folder each ("Diamond Cuban Chain/teef_000_u.ydd" plus its
//                teef_diff_000_a_*.ytd, _b_, ...). The folder name becomes the chain's label.
//   root ...     server resources: every mp_[m|f]_freemode_01[_pack]^teef_###_u.ydd (and its ^teef_diff_ files).
//                These keep their gender / pack / number, so a chain someone wears as clothing can be snatched too.
//
// Every texture letter (a, b, c ...) becomes its own prop: props can't swap textures the way clothing does.
// Lines starting with '@' are JSON for the server script; everything else is a log line.

using System.Globalization;
using System.IO.Compression;
using System.Numerics;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using System.Xml;
using CodeWalker.GameFiles;

static class P
{
    static readonly Regex ServerYdd = new(@"^mp_([mf])_freemode_01(?:_([^\^]+))?\^([a-z]+)_(\d{3})_[a-z]+\.ydd$", RegexOptions.IgnoreCase);
    static readonly Regex AnyYdd = new(@"^(?:.*\^)?([a-z]+)_(\d{3})_[a-z]+\.ydd$", RegexOptions.IgnoreCase);
    static readonly Regex DiffYtd = new(@"^(?:(.*)\^)?([a-z]+)_diff_(\d{3})_([a-z])(?:_[^.]*)?\.ytd(?:\.ytd)?$", RegexOptions.IgnoreCase);
    static readonly CultureInfo IC = CultureInfo.InvariantCulture;

    static int texMax = 1024, iconSize = 256, lodDist = 60;
    static HashSet<string> comps = new(StringComparer.OrdinalIgnoreCase) { "teef" };

    static int Main(string[] args)
    {
        Console.OutputEncoding = new UTF8Encoding(false); // chain names like "Étoile" reach the server intact
        try
        {
            if (args.Length == 0) return Usage();
            var cmd = args[0];
            string outDir = null, rootsFile = null;
            bool all = false, prune = false;
            var roots = new List<string>();
            var drops = new List<string>();
            for (int i = 1; i < args.Length; i++)
            {
                switch (args[i])
                {
                    case "--out": outDir = args[++i]; break;
                    case "--drop": drops.Add(args[++i]); break;
                    case "--roots-file": rootsFile = args[++i]; break;
                    case "--all": all = true; break;
                    case "--prune": prune = true; break;
                    case "--tex": texMax = int.Parse(args[++i], IC); break;
                    case "--icons": iconSize = int.Parse(args[++i], IC); break;
                    case "--lod": lodDist = int.Parse(args[++i], IC); break;
                    case "--comps": comps = new(args[++i].Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries), StringComparer.OrdinalIgnoreCase); break;
                    default: roots.Add(args[i]); break;
                }
            }
            if (rootsFile != null)
            {
                foreach (var l in File.ReadAllLines(rootsFile).Select(l => l.Trim()).Where(l => l.Length > 0))
                {
                    if (l.StartsWith("drop:", StringComparison.Ordinal)) drops.Add(l.Substring(5));
                    else roots.Add(l);
                }
            }
            if (outDir == null) return Usage();
            outDir = Path.GetFullPath(outDir);
            texMax = Math.Clamp(texMax, 64, 2048);
            iconSize = Math.Clamp(iconSize, 0, 1024);
            var map = ChainMap.Load(outDir);
            map.Bind(outDir);

            switch (cmd)
            {
                case "scan":
                {
                    LayPass(outDir, map);
                    var found = Find(drops, roots, outDir);
                    var diff = map.Diff(found);
                    Emit("scan", diff.ToJson(found, map));
                    return 0;
                }
                case "build":
                {
                    var found = Find(drops, roots, outDir);
                    var diff = map.Diff(found);
                    var todo = all ? found : diff.New.Concat(diff.Changed).ToList();
                    Build(outDir, map, todo, diff.Removed, prune);
                    LayPass(outDir, map);
                    return 0;
                }
                case "icons":
                {
                    RedrawIcons(outDir, map);
                    return 0;
                }
                default: return Usage();
            }
        }
        catch (Exception e)
        {
            Emit("error", new JsonObject { ["message"] = e.Message });
            Console.Error.WriteLine(e);
            return 1;
        }
    }

    static int Usage()
    {
        Console.WriteLine("chainkit scan|build|icons --out <props folder> [--all] [--tex 1024] [--icons 256] [--lod 60] [--comps teef] [--drop folder]... [--roots-file file] [root ...]");
        return 2;
    }

    // a chain that couldn't be converted: the reason goes to the console AND the studio's Convert tab
    static void Skip(Src s, string reason)
    {
        Console.WriteLine($"skip {s.Key}: {reason}");
        Emit("skip", new JsonObject { ["key"] = s.Key, ["label"] = s.Label, ["file"] = Path.GetFileName(s.Ydd), ["reason"] = reason });
    }

    static void Emit(string kind, JsonNode data)
    {
        Console.WriteLine("@" + new JsonObject { ["kind"] = kind, ["data"] = data }.ToJsonString());
        Console.Out.Flush();
    }

    // finding chains -------------------------------------------------------------------------------

    public class Src
    {
        public string Key, Label, Gender = "u", Collection = "", Comp, Origin, Ydd, Folder;
        public int Local;
        public List<(char letter, string path)> Ytds = new();
        public string Sig;
    }

    static string Slug(string s)
    {
        var t = Regex.Replace(s.ToLowerInvariant(), "[^a-z0-9]+", "_").Trim('_');
        return t.Length == 0 ? "chain" : t;
    }

    static string FileSig(string path)
    {
        var fi = new FileInfo(path);
        return $"{fi.Length}:{new DateTimeOffset(fi.LastWriteTimeUtc).ToUnixTimeSeconds()}";
    }

    static string Pretty(string s)
    {
        s = Regex.Replace(s, "[_\\-]+", " ").Trim();
        return CultureInfo.InvariantCulture.TextInfo.ToTitleCase(s);
    }

    // case-insensitive (Linux), and a folder we can't read never stops the whole scan
    static readonly EnumerationOptions Walk = new() { RecurseSubdirectories = true, IgnoreInaccessible = true, MatchCasing = MatchCasing.CaseInsensitive };
    static readonly EnumerationOptions Flat = new() { RecurseSubdirectories = false, IgnoreInaccessible = true, MatchCasing = MatchCasing.CaseInsensitive };

    static readonly HashSet<string> Generic = new(StringComparer.OrdinalIgnoreCase)
    {
        "stream", "male", "female", "men", "women", "man", "woman", "m", "f", "mp_m_freemode_01", "mp_f_freemode_01",
        "ydd", "ytd", "files", "chains", "chain", "teef", "accessories", "accessory", "props", "clothing", "clothes", "fivem", "gta5", "data",
    };

    //  "Cuban Pack/stream/x.ydd" -> "Cuban Pack"; files straight in chains/ -> their pack or file name
    static string DropLabel(string rel, string prefix, string file)
    {
        if (rel != ".")
            foreach (var seg in rel.Split(new[] { '/', '\\' }, StringSplitOptions.RemoveEmptyEntries))
            {
                var bare = seg.Trim().Trim('[', ']', '(', ')').Trim();
                if (bare.Length > 0 && !Generic.Contains(bare)) return seg.Trim().Trim('[', ']').Trim();
            }
        if (prefix != "")
        {
            var coll = Regex.Replace(prefix, @"^mp_[mf]_freemode_01_?", "", RegexOptions.IgnoreCase);
            coll = Regex.Replace(coll, @"^mp_[mf]_", "", RegexOptions.IgnoreCase);
            if (coll.Length > 0) return Pretty(coll);
        }
        var stem = Path.GetFileNameWithoutExtension(file);
        if (stem.Contains('^')) stem = stem.Substring(stem.IndexOf('^') + 1);
        return Pretty(Regex.Replace(stem, @"_[a-z]$", "", RegexOptions.IgnoreCase));
    }

    static List<Src> Find(List<string> drops, List<string> roots, string outDir)
    {
        var list = new Dictionary<string, Src>();

        // drop folders: whatever .ydd is in there, its textures next to it
        foreach (var drop in drops.Distinct())
        {
            if (!Directory.Exists(drop)) { Console.WriteLine($"drop folder {drop} doesn't exist"); continue; }
            var dropFull = Path.GetFullPath(drop);
            var ydds = Directory.EnumerateFiles(dropFull, "*", Walk)
                .Where(f => f.EndsWith(".ydd", StringComparison.OrdinalIgnoreCase))
                .OrderBy(f => f, StringComparer.OrdinalIgnoreCase).ToList();
            var perFolder = ydds.GroupBy(f => Path.GetDirectoryName(f)).ToDictionary(g => g.Key, g => g.Count());
            var found = new List<(Src s, string baseLabel)>();
            foreach (var f in ydds)
            {
                var dir = Path.GetDirectoryName(f);
                var rel = Path.GetRelativePath(dropFull, dir);
                var name = Path.GetFileName(f);
                var m = AnyYdd.Match(name);
                var comp = m.Success ? m.Groups[1].Value.ToLowerInvariant() : "x";
                var num = m.Success ? int.Parse(m.Groups[2].Value, IC) : 0;
                // mp_m_freemode_01_mp_m_cuban^teef_000_u.ydd: the part before ^ tells male / female and the pack apart
                var prefix = name.Contains('^') ? name.Substring(0, name.IndexOf('^')) : "";
                var gender = prefix.StartsWith("mp_f_freemode_01", StringComparison.OrdinalIgnoreCase) ? "f"
                           : prefix.StartsWith("mp_m_freemode_01", StringComparison.OrdinalIgnoreCase) ? "m" : "u";
                var where = rel == "." ? Path.GetFileNameWithoutExtension(name) : rel;
                var s = new Src
                {
                    Origin = "drop", Comp = comp, Local = num, Ydd = f, Folder = rel, Gender = "u",
                    Key = $"drop|{Slug(where)}|{(prefix == "" ? "" : Slug(prefix) + "_")}{comp}_{num:000}",
                };
                var ytds = Directory.EnumerateFiles(dir, "*", Flat)
                    .Where(p => p.EndsWith(".ytd", StringComparison.OrdinalIgnoreCase)).ToList();
                foreach (var y in ytds)
                {
                    var ym = DiffYtd.Match(Path.GetFileName(y));
                    if (!ym.Success || !m.Success) continue;
                    if (!ym.Groups[2].Value.Equals(comp, StringComparison.OrdinalIgnoreCase) || int.Parse(ym.Groups[3].Value, IC) != num) continue;
                    // a male chain never takes the female texture of the same number (and the other way round)
                    var yprefix = ym.Groups[1].Success ? ym.Groups[1].Value : "";
                    if (prefix != "" && yprefix != "" && !yprefix.Equals(prefix, StringComparison.OrdinalIgnoreCase)) continue;
                    var letter = char.ToLowerInvariant(ym.Groups[4].Value[0]);
                    if (s.Ytds.All(t => t.letter != letter)) s.Ytds.Add((letter, y));
                }
                // a ydd with an odd name (pendant.ydd): textures with the same name first (pendant.ytd, pendant_b.ytd ...),
                // or every texture in the folder when it's the only model in its own folder
                if (!m.Success && s.Ytds.Count == 0)
                {
                    var stem = Path.GetFileNameWithoutExtension(name);
                    var same = ytds.Where(p => Path.GetFileName(p).StartsWith(stem, StringComparison.OrdinalIgnoreCase)).ToList();
                    if (same.Count == 0 && perFolder[dir] == 1 && rel != ".") same = ytds;
                    char c = 'a';
                    foreach (var y in same.OrderBy(p => p, StringComparer.OrdinalIgnoreCase)) s.Ytds.Add((c++, y));
                }
                s.Ytds.Sort((x, y) => x.letter.CompareTo(y.letter));
                s.Sig = FileSig(f) + ";" + string.Join(";", s.Ytds.Select(t => t.letter + "=" + FileSig(t.path)));
                s.Gender = gender; // only used for the label here: drop chains are worn by everyone
                found.Add((s, DropLabel(rel, prefix, name)));
            }
            // labels: the chain's folder name; several chains with the same one get "(Female)" / a number
            foreach (var g in found.GroupBy(x => x.baseLabel, StringComparer.OrdinalIgnoreCase))
            {
                var items = g.ToList();
                bool genders = items.Select(x => x.s.Gender).Distinct().Count() > 1;
                foreach (var (src, baseLabel) in items)
                {
                    var label = baseLabel;
                    // several chains in one folder: an odd-named one goes by its own file name (jesus_piece.ydd -> Jesus Piece)
                    if (items.Count > 1 && src.Comp == "x") { src.Label = Pretty(Path.GetFileNameWithoutExtension(src.Ydd)); src.Gender = "u"; list[src.Key] = src; continue; }
                    if (genders && src.Gender != "u") label += src.Gender == "f" ? " (Female)" : " (Male)";
                    if (items.Count(x => x.s.Comp != "x" && (genders ? x.s.Gender == src.Gender : true)) > 1) label += " " + (src.Local + 1);
                    src.Label = label;
                    src.Gender = "u";
                    if (list.ContainsKey(src.Key)) Console.WriteLine($"two files make the same chain {src.Key}, using {Path.GetFileName(src.Ydd)}");
                    list[src.Key] = src;
                }
            }
        }

        // server resources: freemode clothing files
        var sydds = new List<string>();
        var sytds = new Dictionary<string, List<string>>(StringComparer.OrdinalIgnoreCase);
        foreach (var r in roots.Distinct())
        {
            if (!Directory.Exists(r)) continue;
            if (Path.GetFullPath(r).StartsWith(outDir, StringComparison.OrdinalIgnoreCase)) continue;
            IEnumerable<string> files;
            try { files = Directory.EnumerateFiles(r, "*", Walk).ToList(); } catch { continue; }
            foreach (var f in files)
            {
                var n = Path.GetFileName(f);
                if (!n.Contains('^')) continue;
                if (n.EndsWith(".ydd", StringComparison.OrdinalIgnoreCase)) sydds.Add(f);
                else if (n.EndsWith(".ytd", StringComparison.OrdinalIgnoreCase))
                {
                    var prefix = n.Substring(0, n.IndexOf('^'));
                    if (!sytds.TryGetValue(prefix, out var l)) sytds[prefix] = l = new List<string>();
                    l.Add(f);
                }
            }
        }
        foreach (var f in sydds)
        {
            var n = Path.GetFileName(f);
            var m = ServerYdd.Match(n);
            if (!m.Success || !comps.Contains(m.Groups[3].Value)) continue;
            var prefix = n.Substring(0, n.IndexOf('^'));
            var s = new Src
            {
                Origin = "server", Gender = m.Groups[1].Value.ToLowerInvariant(),
                Collection = m.Groups[2].Success ? m.Groups[2].Value.ToLowerInvariant() : "",
                Comp = m.Groups[3].Value.ToLowerInvariant(), Local = int.Parse(m.Groups[4].Value, IC), Ydd = f,
            };
            s.Key = $"{s.Gender}|{s.Collection}|{s.Local}";
            s.Label = $"{(s.Collection == "" ? "Chain" : Pretty(s.Collection))} {s.Local}";
            foreach (var y in sytds.TryGetValue(prefix, out var l) ? l : new List<string>())
            {
                var ym = DiffYtd.Match(Path.GetFileName(y));
                if (!ym.Success || !ym.Groups[2].Value.Equals(s.Comp, StringComparison.OrdinalIgnoreCase) || int.Parse(ym.Groups[3].Value, IC) != s.Local) continue;
                var letter = char.ToLowerInvariant(ym.Groups[4].Value[0]);
                if (s.Ytds.All(t => t.letter != letter)) s.Ytds.Add((letter, y));
            }
            s.Ytds.Sort((a, b) => a.letter.CompareTo(b.letter));
            s.Sig = FileSig(f) + ";" + string.Join(";", s.Ytds.Select(t => t.letter + "=" + FileSig(t.path)));
            list[s.Key] = s; // a later resource overrides an earlier one, like streaming does
        }
        return list.Values.OrderBy(s => s.Key, StringComparer.Ordinal).ToList();
    }

    static string PropId(Src s)
    {
        if (s.Origin == "server")
        {
            var coll = s.Collection == "" ? "base" : JenkHash.GenHash(s.Collection).ToString("x8");
            return $"nzc_{s.Gender}{coll}_{s.Local}";
        }
        return $"nzc_d{JenkHash.GenHash(s.Key):x8}";
    }

    // building -------------------------------------------------------------------------------------

    static void Build(string outDir, ChainMap map, List<Src> todo, List<string> removed, bool prune)
    {
        Directory.CreateDirectory(Path.Combine(outDir, "stream"));
        int i = 0, ok = 0;
        foreach (var s in todo)
        {
            i++;
            Emit("progress", new JsonObject { ["i"] = i, ["n"] = todo.Count, ["key"] = s.Key, ["label"] = s.Label });
            try
            {
                if (Convert(outDir, map, s)) ok++;
            }
            catch (Exception e) { Skip(s, e.Message); }
        }
        // chains whose files are gone are only deleted when asked (--prune): a missing or emptied chains/ folder
        // (an update, a renamed folder, a stopped clothing resource) must never wipe props players already own
        if (prune) foreach (var k in removed) map.Remove(outDir, k);
        else if (removed.Count > 0) Console.WriteLine($"{removed.Count} chain(s) have no files any more, kept (Remove gone chains in the studio deletes them)");
        WriteYtyp(outDir, map);
        map.Save(outDir);
        var manifest = Path.Combine(outDir, "fxmanifest.lua");
        if (!File.Exists(manifest))
        {
            File.WriteAllText(manifest, "fx_version 'cerulean'\ngame 'gta5'\n\ndescription 'Chain props for nayzeee-chains (made by chainkit, do not edit)'\n\n" +
                "this_is_a_map 'yes'\ndata_file 'DLC_ITYP_REQUEST' 'stream/nzc_chains.ytyp'\nfiles { 'chainmap.json', 'icons/*.png' }\n");
        }
        Emit("done", new JsonObject { ["built"] = ok, ["tried"] = todo.Count, ["removed"] = prune ? removed.Count : 0, ["kept"] = prune ? 0 : removed.Count, ["chains"] = map.Entries.Count });
    }

    // the diamond tester's data for chains converted before chainkit made it (or whose clothing files are
    // gone since): read from the converted prop itself, which is the very mesh the game draws. Quick, no
    // reconversion, no source files needed.
    static void LayPass(string outDir, ChainMap map)
    {
        int laid = 0, failed = 0;
        foreach (var kv in map.Entries.ToList())
        {
            var e = kv.Value;
            var v = e["lay"]?["v"];
            if (v != null && v.GetValue<int>() >= 2) continue;
            var prop = e["variants"]?.AsArray().Select(x => x?["prop"]?.GetValue<string>()).FirstOrDefault(x => x != null);
            var ydrPath = prop == null ? null : Path.Combine(outDir, "stream", prop + ".ydr");
            var tmp = Path.Combine(Path.GetTempPath(), "chainkit_lay_" + Guid.NewGuid().ToString("n"));
            try
            {
                if (ydrPath == null || !File.Exists(ydrPath)) { e["lay"] = new JsonObject { ["v"] = 2 }; failed++; continue; }
                Directory.CreateDirectory(tmp);
                var ydr = new YdrFile(); ydr.Load(File.ReadAllBytes(ydrPath));
                var geos = ParseGeometries(YdrXml.GetXml(ydr, tmp));
                e["lay"] = geos.Count > 0 ? Lay(geos) : new JsonObject { ["v"] = 2 };
                if (geos.Count > 0) laid++; else failed++;
            }
            catch (Exception ex)
            {
                Console.WriteLine($"  {kv.Key}: could not work out how it lies flat ({ex.Message})");
                e["lay"] = new JsonObject { ["v"] = 2 };
                failed++;
            }
            finally { try { if (Directory.Exists(tmp)) Directory.Delete(tmp, true); } catch { } }
        }
        if (laid + failed == 0) return;
        map.Save(outDir);
        Console.WriteLine($"laid out {laid} chain(s) for the diamond tester" + (failed > 0 ? $", {failed} without a readable prop" : ""));
        Emit("laid", new JsonObject { ["laid"] = laid, ["failed"] = failed });
    }

    // laying the chain down ---------------------------------------------------------------------------
    //
    // A chain off the neck, on a pad: it settles the way a weight does, as low as its shape lets it (its
    // surface is its weight, so a heavy pendant lies flat), searched over every direction facing out when
    // worn, then refined. Nothing sinks into the pad: its lowest point rests on it. The pendant
    // (the lowest part when worn) gives the way it points along the pad. Then the stones: the densest
    // clusters of geometry (settings and gems are dense), seen from above, at least 3.2 cm apart, densest
    // first, each on the top of the chain there.
    //   v = 2, n = up (prop space), d = toward the pendant, b = height of the lowest point along n,
    //   c = middle of the footprint (at height b), w / l = footprint across / along d, s = stone spots
    static JsonObject Lay(List<Geo> geos)
    {
        var pts = geos.SelectMany(g => g.P).ToList();
        if (pts.Count < 3) return new JsonObject { ["v"] = 2 };
        var probe = pts;
        if (probe.Count > 40000) { int step = probe.Count / 40000 + 1; probe = pts.Where((_, i) => i % step == 0).ToList(); }
        // the surface, as weights: a chain's mass goes with its surface (links, settings, stones)
        var tc = new List<Vector3>(); var ta = new List<float>();
        foreach (var g in geos)
            for (int k = 0; k + 2 < g.I.Count; k += 3)
            {
                int ia = g.I[k], ib = g.I[k + 1], ic = g.I[k + 2];
                if (ia >= g.P.Count || ib >= g.P.Count || ic >= g.P.Count) continue;
                float ar = Vector3.Cross(g.P[ib] - g.P[ia], g.P[ic] - g.P[ia]).Length() * 0.5f;
                if (ar > 0) { tc.Add((g.P[ia] + g.P[ib] + g.P[ic]) / 3); ta.Add(ar); }
            }
        if (tc.Count > 40000) { int step = tc.Count / 40000 + 1; tc = tc.Where((_, i) => i % step == 0).ToList(); ta = ta.Where((_, i) => i % step == 0).ToList(); }
        float sumA = Math.Max(1e-9f, ta.Sum());
        // how settled a pose is: where its weight sits over the pad (it drops as far as it can), plus a little
        // for how tall it stands overall
        float Thick(Vector3 n)
        {
            float lo = float.MaxValue, hi = float.MinValue;
            foreach (var p in probe) { float h = Vector3.Dot(p, n); if (h < lo) lo = h; if (h > hi) hi = h; }
            float m = 0; for (int i = 0; i < tc.Count; i++) m += Vector3.Dot(tc[i], n) * ta[i];
            return (m / sumA - lo) + 0.02f * (hi - lo) + 0.03f * MathF.Abs(n.X); // and level side to side, as it was worn
        }
        // which way is "out" when worn: forward, a bit up
        var outward = Vector3.Normalize(new Vector3(0, 1, 0.5f));
        // every direction on the half sphere facing out, then a local refine
        Vector3 best = Vector3.UnitY; float bestT = float.MaxValue;
        const int K = 2400;
        for (int i = 0; i < K; i++)
        {
            float z = 1 - 2 * (i + 0.5f) / K, r = MathF.Sqrt(1 - z * z), phi = i * 2.39996323f;
            var n = new Vector3(r * MathF.Cos(phi), r * MathF.Sin(phi), z);
            if (Vector3.Dot(n, outward) < 0) continue;
            float t = Thick(n) + 0.004f * (1 - Vector3.Dot(n, outward)); // a hair's preference for "face out" on ties
            if (t < bestT) { bestT = t; best = n; }
        }
        float stepA = 0.05f;
        var rng = new Random(7);
        for (int it = 0; it < 300 && stepA > 0.002f; it++)
        {
            bool better = false;
            for (int k = 0; k < 8; k++)
            {
                var n = Vector3.Normalize(best + new Vector3((float)rng.NextDouble() - 0.5f, (float)rng.NextDouble() - 0.5f, (float)rng.NextDouble() - 0.5f) * stepA * 2);
                if (Vector3.Dot(n, outward) < 0) continue;
                float t = Thick(n) + 0.004f * (1 - Vector3.Dot(n, outward));
                if (t < bestT) { bestT = t; best = n; better = true; }
            }
            if (!better) stepA *= 0.7f;
        }
        var N = Vector3.Normalize(best);
        // toward the pendant: the lowest bit when worn, from the middle of it all, flat on the pad
        var byZ = pts.OrderBy(p => p.Z).ToList();
        int low = Math.Max(1, byZ.Count / 8);
        var pend = Vector3.Zero; for (int i = 0; i < low; i++) pend += byZ[i]; pend /= low;
        var mid0 = Vector3.Zero; foreach (var p in pts) mid0 += p; mid0 /= pts.Count;
        Vector3 Flat(Vector3 v) => v - N * Vector3.Dot(v, N);
        var D = Flat(pend - mid0);
        if (D.Length() < 0.01f) D = Flat(new Vector3(0, 1, 0));      // a ring: its front
        if (D.Length() < 0.01f) D = Flat(new Vector3(0, 0, -1));
        D = Vector3.Normalize(D);
        var Kx = Vector3.Cross(D, N);                                  // (Kx, D, N) right-handed
        float b = pts.Min(p => Vector3.Dot(p, N));
        float u0 = float.MaxValue, u1 = float.MinValue, v0 = float.MaxValue, v1 = float.MinValue;
        foreach (var p in pts)
        {
            float u = Vector3.Dot(p, Kx), v = Vector3.Dot(p, D);
            u0 = Math.Min(u0, u); u1 = Math.Max(u1, u); v0 = Math.Min(v0, v); v1 = Math.Max(v1, v);
        }
        // stones: surface area per 6 mm cell seen from above, its middle, and the top there
        const float Cell = 0.006f;
        var cells = new Dictionary<(int, int), (float a, Vector2 m, float h)>();
        foreach (var g in geos)
            for (int k = 0; k + 2 < g.I.Count; k += 3)
            {
                int ia = g.I[k], ib = g.I[k + 1], ic = g.I[k + 2];
                if (ia >= g.P.Count || ib >= g.P.Count || ic >= g.P.Count) continue;
                var A = g.P[ia]; var B = g.P[ib]; var C = g.P[ic];
                float ar = Vector3.Cross(B - A, C - A).Length() * 0.5f;
                if (ar <= 0) continue;
                var ce = (A + B + C) / 3;
                float u = Vector3.Dot(ce, Kx), v = Vector3.Dot(ce, D);
                float h = Math.Max(Vector3.Dot(A, N), Math.Max(Vector3.Dot(B, N), Vector3.Dot(C, N)));
                var key = ((int)MathF.Floor(u / Cell), (int)MathF.Floor(v / Cell));
                if (!cells.TryGetValue(key, out var c)) c = (0f, Vector2.Zero, float.MinValue);
                cells[key] = (c.a + ar, c.m + new Vector2(u, v) * ar, Math.Max(c.h, h));
            }
        var spots = new List<Vector3>();
        if (cells.Count > 0)
        {
            var ranked = cells.Select(kv =>
            {
                float sum = 0; var m = Vector2.Zero; float h = float.MinValue;
                for (int du = -1; du <= 1; du++) for (int dv = -1; dv <= 1; dv++)
                    if (cells.TryGetValue((kv.Key.Item1 + du, kv.Key.Item2 + dv), out var o)) { sum += o.a; m += o.m; h = Math.Max(h, o.h); }
                return (sum, at: m / sum, h);
            }).OrderByDescending(x => x.sum);
            foreach (var r in ranked)
            {
                if (spots.Count >= 8) break;
                if (spots.Any(q => Vector2.Distance(new Vector2(Vector3.Dot(q, Kx), Vector3.Dot(q, D)), r.at) < 0.032f)) continue;
                // the top of the chain right there (within 4 mm), not the highest thing nearby
                float top = float.MinValue;
                foreach (var q in pts)
                    if (Vector2.Distance(new Vector2(Vector3.Dot(q, Kx), Vector3.Dot(q, D)), r.at) < 0.004f) top = Math.Max(top, Vector3.Dot(q, N));
                if (top == float.MinValue) continue; // the middle of an empty cluster: nothing to touch
                spots.Add(Kx * r.at.X + D * r.at.Y + N * top);
            }
        }
        var mid = Kx * ((u0 + u1) / 2) + D * ((v0 + v1) / 2) + N * b;
        static JsonArray J(Vector3 v) => new(MathF.Round(v.X, 4), MathF.Round(v.Y, 4), MathF.Round(v.Z, 4));
        return new JsonObject
        {
            ["v"] = 2, ["n"] = J(N), ["d"] = J(D), ["b"] = MathF.Round(b, 4), ["c"] = J(mid),
            ["w"] = MathF.Round(u1 - u0, 4), ["l"] = MathF.Round(v1 - v0, 4), ["h"] = MathF.Round(pts.Max(p => Vector3.Dot(p, N)) - b, 4),
            ["s"] = new JsonArray(spots.Select(q => (JsonNode)J(q)).ToArray()),
        };
    }

    // drawable parsing -------------------------------------------------------------------------------

    static readonly Dictionary<string, int> Sizes = new()
    {
        ["Position"] = 3, ["BlendWeights"] = 4, ["BlendIndices"] = 4, ["Normal"] = 3, ["Colour0"] = 4, ["Colour1"] = 4, ["Tangent"] = 4,
        ["TexCoord0"] = 2, ["TexCoord1"] = 2, ["TexCoord2"] = 2, ["TexCoord3"] = 2, ["TexCoord4"] = 2, ["TexCoord5"] = 2, ["TexCoord6"] = 2, ["TexCoord7"] = 2,
    };

    public class Geo
    {
        public int Shader;
        public List<Vector3> P = new(), N = new();
        public List<Vector2> UV = new();
        public List<Vector4> T = new();
        public List<int> I = new();
        public bool HasTangent;
        public Dictionary<int, double> Weights = new(); // skeleton bone index -> how much of the mesh it moves
    }

    public class SrcShader
    {
        public string Diffuse, Bump, Spec;
        public float SpecInt = 0.6f, Falloff = 60f, Fresnel = 0.95f, Bumpiness = 1f;
        public Vector3 SpecMask = new(1, 0, 0);
    }

    static float F(string v) => float.Parse(v, NumberStyles.Float, IC);

    // the first drawable of the dictionary, as XML
    static string FirstItem(string xml)
    {
        int a = xml.IndexOf("\n <Item>", StringComparison.Ordinal);
        if (a < 0) return xml;
        int b = xml.IndexOf("\n <Item>", a + 8, StringComparison.Ordinal);
        if (b < 0) b = xml.Length;
        return xml.Substring(a, b - a);
    }

    static List<SrcShader> ParseShaders(string item)
    {
        var list = new List<SrcShader>();
        int s0 = item.IndexOf("<Shaders>", StringComparison.Ordinal), s1 = item.IndexOf("</Shaders>", StringComparison.Ordinal);
        if (s0 < 0 || s1 < 0) return list;
        var block = item.Substring(s0, s1 - s0);
        foreach (Match m in Regex.Matches(block, @"<Parameters>(.*?)</Parameters>", RegexOptions.Singleline))
        {
            var p = m.Groups[1].Value;
            var sh = new SrcShader();
            string Tex(string n)
            {
                var t = Regex.Match(p, $"<Item name=\"{n}\" type=\"Texture\">\\s*<Name>(.*?)</Name>", RegexOptions.Singleline);
                return t.Success ? t.Groups[1].Value.Trim() : null;
            }
            Vector3? Vec(string n)
            {
                var t = Regex.Match(p, $"<Item name=\"{n}\" type=\"Vector\" x=\"([^\"]*)\" y=\"([^\"]*)\" z=\"([^\"]*)\"");
                return t.Success ? new Vector3(F(t.Groups[1].Value), F(t.Groups[2].Value), F(t.Groups[3].Value)) : null;
            }
            sh.Diffuse = Tex("DiffuseSampler");
            sh.Bump = Tex("BumpSampler");
            sh.Spec = Tex("SpecSampler");
            if (Vec("specularIntensityMult") is Vector3 si) sh.SpecInt = si.X;
            if (Vec("specularFalloffMult") is Vector3 sf) sh.Falloff = sf.X;
            if (Vec("specularFresnel") is Vector3 fr) sh.Fresnel = fr.X;
            if (Vec("bumpiness") is Vector3 bu) sh.Bumpiness = bu.X;
            if (Vec("specMapIntMask") is Vector3 mk) sh.SpecMask = mk;
            list.Add(sh);
        }
        return list;
    }

    static List<Geo> ParseGeometries(string item)
    {
        var list = new List<Geo>();
        int h0 = item.IndexOf("<DrawableModelsHigh>", StringComparison.Ordinal);
        if (h0 < 0) return list;
        int h1 = item.IndexOf("</DrawableModelsHigh>", h0, StringComparison.Ordinal);
        var hi = item.Substring(h0, h1 - h0);
        var rx = new Regex(@"<ShaderIndex value=""(\d+)"" />(.*?)<VertexBuffer>(.*?)</VertexBuffer>\s*<IndexBuffer>\s*<Data>(.*?)</Data>", RegexOptions.Singleline);
        foreach (Match m in rx.Matches(hi))
        {
            var vb = m.Groups[3].Value;
            var ids = Regex.Match(m.Groups[2].Value, @"<BoneIDs>(.*?)</BoneIDs>", RegexOptions.Singleline);
            var boneIds = ids.Success ? ids.Groups[1].Value.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                .Select(v => int.TryParse(v, NumberStyles.Integer, IC, out var b) ? b : -1).ToArray() : Array.Empty<int>();
            int l0 = vb.IndexOf("<Layout", StringComparison.Ordinal), l1 = vb.IndexOf("</Layout>", StringComparison.Ordinal);
            var sems = Regex.Matches(vb.Substring(l0, l1 - l0), @"<(\w+) />").Select(x => x.Groups[1].Value).ToList();
            var off = new Dictionary<string, int>(); int cols = 0;
            foreach (var sem in sems) { off[sem] = cols; cols += Sizes.TryGetValue(sem, out var z) ? z : 0; }
            var data = Regex.Match(vb, @"<Data2?>(.*?)</Data2?>", RegexOptions.Singleline).Groups[1].Value;
            var g = new Geo { Shader = int.Parse(m.Groups[1].Value, IC), HasTangent = off.ContainsKey("Tangent") };
            foreach (var line in data.Split('\n'))
            {
                var t = line.Split((char[])null, StringSplitOptions.RemoveEmptyEntries);
                if (t.Length < cols || cols == 0) continue;
                int p = off["Position"];
                g.P.Add(new Vector3(F(t[p]), F(t[p + 1]), F(t[p + 2])));
                if (off.TryGetValue("Normal", out var n)) g.N.Add(SafeNormal(new Vector3(F(t[n]), F(t[n + 1]), F(t[n + 2]))));
                else g.N.Add(Vector3.UnitZ);
                if (off.TryGetValue("TexCoord0", out var u)) g.UV.Add(new Vector2(F(t[u]), F(t[u + 1]))); else g.UV.Add(Vector2.Zero);
                if (off.TryGetValue("Tangent", out var tg)) g.T.Add(new Vector4(F(t[tg]), F(t[tg + 1]), F(t[tg + 2]), F(t[tg + 3]))); else g.T.Add(new Vector4(1, 0, 0, 1));
                // which ped bone moves this vertex (clothing): the prop is later stuck to the bone that moves most of the chain
                if (off.TryGetValue("BlendWeights", out var bw) && off.TryGetValue("BlendIndices", out var bi))
                    for (int j = 0; j < 4; j++)
                    {
                        var w = F(t[bw + j]);
                        if (w <= 0) continue;
                        int idx = (int)F(t[bi + j]);
                        int bone = idx >= 0 && idx < boneIds.Length ? boneIds[idx] : idx;
                        g.Weights[bone] = g.Weights.GetValueOrDefault(bone) + w;
                    }
            }
            foreach (var v in m.Groups[4].Value.Split((char[])null, StringSplitOptions.RemoveEmptyEntries)) g.I.Add(int.Parse(v, IC));
            // drop triangles that point past the vertex list (broken exports)
            var clean = new List<int>(g.I.Count);
            for (int k = 0; k + 2 < g.I.Count; k += 3)
                if (g.I[k] < g.P.Count && g.I[k + 1] < g.P.Count && g.I[k + 2] < g.P.Count) { clean.Add(g.I[k]); clean.Add(g.I[k + 1]); clean.Add(g.I[k + 2]); }
            g.I = clean;
            if (g.P.Count > 0 && g.I.Count > 0) list.Add(g);
        }
        return list;
    }

    static Vector3 SafeNormal(Vector3 v)
    {
        var l = v.Length();
        return l < 1e-6f ? Vector3.UnitZ : v / l;
    }

    // textures ---------------------------------------------------------------------------------------

    static readonly Regex NotDiffuse = new("normal|_n$|_nrm|spec|_s$|metal|rough|gloss", RegexOptions.IgnoreCase);

    static Dictionary<string, CodeWalker.GameFiles.Texture> Embedded(YddFile ydd)
    {
        var d = new Dictionary<string, CodeWalker.GameFiles.Texture>(StringComparer.OrdinalIgnoreCase);
        foreach (var dr in ydd.Drawables ?? Array.Empty<Drawable>())
            foreach (var t in dr.ShaderGroup?.TextureDictionary?.Textures?.data_items ?? Array.Empty<CodeWalker.GameFiles.Texture>())
                if (t?.Name != null) d.TryAdd(t.Name, t);
        return d;
    }

    static CodeWalker.GameFiles.Texture VariantDiffuse(string ytdPath, string shaderDiffuse, out Dictionary<string, CodeWalker.GameFiles.Texture> all)
    {
        all = new Dictionary<string, CodeWalker.GameFiles.Texture>(StringComparer.OrdinalIgnoreCase);
        var ytd = new YtdFile(); ytd.Load(File.ReadAllBytes(ytdPath));
        var items = (ytd.TextureDict?.Textures?.data_items ?? Array.Empty<CodeWalker.GameFiles.Texture>()).Where(t => t != null).ToArray();
        foreach (var t in items) if (t.Name != null) all.TryAdd(t.Name, t);
        if (items.Length == 1) return items[0];
        var stem = Path.GetFileName(ytdPath).Split('.')[0];
        if (stem.Contains('^')) stem = stem.Substring(stem.IndexOf('^') + 1);
        return items.FirstOrDefault(t => shaderDiffuse != null && string.Equals(t.Name, shaderDiffuse, StringComparison.OrdinalIgnoreCase))
            ?? items.FirstOrDefault(t => stem.StartsWith(t.Name ?? "\0", StringComparison.OrdinalIgnoreCase) || (t.Name ?? "").StartsWith(stem, StringComparison.OrdinalIgnoreCase))
            ?? items.FirstOrDefault(t => !NotDiffuse.IsMatch(t.Name ?? ""))
            ?? items.FirstOrDefault();
    }

    public class Img { public byte[] Rgba; public int W, H; }

    static Img Pixels(CodeWalker.GameFiles.Texture t, int max)
    {
        byte[] bgra = null;
        try { bgra = CodeWalker.Utils.DDSIO.GetPixels(t, 0); } catch { }
        if (bgra == null || bgra.Length < t.Width * t.Height * 4)
            throw new Exception($"texture {t.Name} is in a format the converter can't read ({t.Format}, {t.Width}x{t.Height})");
        var rgba = new byte[t.Width * t.Height * 4];
        for (int i = 0; i < rgba.Length; i += 4) { rgba[i] = bgra[i + 2]; rgba[i + 1] = bgra[i + 1]; rgba[i + 2] = bgra[i]; rgba[i + 3] = bgra[i + 3]; }
        int tw = Pow2(t.Width, max), th = Pow2(t.Height, max);
        return new Img { Rgba = Resize(rgba, t.Width, t.Height, tw, th), W = tw, H = th };
    }

    // nearest power of two, 16 .. max
    static int Pow2(int v, int max) => Math.Clamp(1 << (int)Math.Round(Math.Log2(Math.Max(4, v))), 16, max);

    static byte[] Resize(byte[] src, int w, int h, int nw, int nh)
    {
        if (w == nw && h == nh) return src;
        // box-filter down by powers of two first so big textures don't alias, then bilinear for the rest
        while (w >= nw * 2 && h >= nh * 2)
        {
            var half = new byte[(w / 2) * (h / 2) * 4];
            for (int y = 0; y < h / 2; y++)
                for (int x = 0; x < w / 2; x++)
                    for (int c = 0; c < 4; c++)
                        half[(y * (w / 2) + x) * 4 + c] = (byte)((src[((2 * y) * w + 2 * x) * 4 + c] + src[((2 * y) * w + 2 * x + 1) * 4 + c] +
                                                                  src[((2 * y + 1) * w + 2 * x) * 4 + c] + src[((2 * y + 1) * w + 2 * x + 1) * 4 + c] + 2) / 4);
            src = half; w /= 2; h /= 2;
        }
        if (w == nw && h == nh) return src;
        var dst = new byte[nw * nh * 4];
        for (int y = 0; y < nh; y++)
        {
            float sy = Math.Clamp((y + 0.5f) * h / nh - 0.5f, 0, h - 1);
            int y0 = (int)sy, y1 = Math.Min(h - 1, y0 + 1); float fy = sy - y0;
            for (int x = 0; x < nw; x++)
            {
                float sx = Math.Clamp((x + 0.5f) * w / nw - 0.5f, 0, w - 1);
                int x0 = (int)sx, x1 = Math.Min(w - 1, x0 + 1); float fx = sx - x0;
                for (int c = 0; c < 4; c++)
                {
                    float a = src[(y0 * w + x0) * 4 + c] * (1 - fx) + src[(y0 * w + x1) * 4 + c] * fx;
                    float b = src[(y1 * w + x0) * 4 + c] * (1 - fx) + src[(y1 * w + x1) * 4 + c] * fx;
                    dst[(y * nw + x) * 4 + c] = (byte)Math.Clamp(a * (1 - fy) + b * fy + 0.5f, 0, 255);
                }
            }
        }
        return dst;
    }

    static bool UsesAlpha(byte[] rgba)
    {
        int low = 0, n = rgba.Length / 4;
        for (int i = 3; i < rgba.Length; i += 4) if (rgba[i] < 128) low++;
        return low > n * 0.04;
    }

    static Img Opaque(Img i)
    {
        var c = (byte[])i.Rgba.Clone();
        for (int k = 3; k < c.Length; k += 4) c[k] = 255;
        return new Img { Rgba = c, W = i.W, H = i.H };
    }

    // the conversion ---------------------------------------------------------------------------------

    class OutTex { public string Name; public Img Img; public string Usage; }
    class OutShader { public string Kind, Bump, Spec; public SrcShader Src; }

    static bool Convert(string outDir, ChainMap map, Src s)
    {
        var id = PropId(s);
        var tmp = Path.Combine(Path.GetTempPath(), "chainkit_" + Guid.NewGuid().ToString("n"));
        Directory.CreateDirectory(tmp);
        try
        {
            var ydd = new YddFile(); ydd.Load(File.ReadAllBytes(s.Ydd));
            if (ydd.Drawables == null || ydd.Drawables.Length == 0) { Skip(s, $"no model inside {Path.GetFileName(s.Ydd)}"); return false; }
            if (ydd.Drawables.Length > 1) Console.WriteLine($"  {s.Key}: {Path.GetFileName(s.Ydd)} holds {ydd.Drawables.Length} models, using the first");
            var item = FirstItem(YddXml.GetXml(ydd, tmp));
            foreach (var f in Directory.GetFiles(tmp)) File.Delete(f); // the XML export also dumps textures, we write our own
            var shaders = ParseShaders(item);
            var geos = ParseGeometries(item);
            if (geos.Count == 0) { Skip(s, "the model has no high detail mesh"); return false; }
            if (shaders.Count == 0) shaders.Add(new SrcShader());

            // pivot = centre of the mesh, so the prop turns in place and sits where you put it
            var allP = geos.SelectMany(g => g.P);
            var mn0 = allP.Aggregate(Vector3.Min); var mx0 = allP.Aggregate(Vector3.Max);
            var centre = (mn0 + mx0) / 2;
            foreach (var g in geos) for (int k = 0; k < g.P.Count; k++) g.P[k] -= centre;

            var emb = Embedded(ydd);

            // variants: one per texture letter; without any .ytd the drawable's own diffuse
            var variants = new List<(char letter, CodeWalker.GameFiles.Texture tex, string from)>();
            var extra = new Dictionary<string, CodeWalker.GameFiles.Texture>(StringComparer.OrdinalIgnoreCase);
            foreach (var (letter, path) in s.Ytds)
            {
                try
                {
                    var t = VariantDiffuse(path, shaders[0].Diffuse, out var inYtd);
                    foreach (var kv in inYtd) extra.TryAdd(kv.Key, kv.Value);
                    if (t != null) variants.Add((letter, t, Path.GetFileName(path)));
                }
                catch (Exception e) { Console.WriteLine($"  {s.Key}: could not read texture {Path.GetFileName(path)} ({e.Message}), that colour is left out"); }
            }
            if (variants.Count == 0)
            {
                var own = shaders.Select(sh => sh.Diffuse).Where(n => n != null && emb.ContainsKey(n)).Select(n => emb[n]).FirstOrDefault()
                          ?? emb.Values.FirstOrDefault(t => !NotDiffuse.IsMatch(t.Name ?? ""));
                if (own == null) { Skip(s, $"no texture: put its _diff_ .ytd file(s) next to {Path.GetFileName(s.Ydd)}"); return false; }
                variants.Add(('a', own, "embedded"));
            }

            CodeWalker.GameFiles.Texture Lookup(string n) => n == null ? null : emb.TryGetValue(n, out var t) ? t : extra.TryGetValue(n, out var e) ? e : null;

            // shared normal + spec maps, one output shader per input shader
            var shared = new List<OutTex>();
            var outShaders = new List<OutShader>();
            var cache = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            string Add(CodeWalker.GameFiles.Texture t, string suffix, int max, string usage)
            {
                if (cache.TryGetValue(t.Name + "|" + suffix, out var have)) return have;
                var name = $"{id}_{suffix}{shared.Count}";
                shared.Add(new OutTex { Name = name, Img = Opaque(Pixels(t, max)), Usage = usage });
                cache[t.Name + "|" + suffix] = name;
                return name;
            }
            for (int si = 0; si < shaders.Count; si++)
            {
                var sh = shaders[si];
                var users = geos.Where(g => g.Shader == si).ToList();
                var bump = Lookup(sh.Bump);
                var spec = Lookup(sh.Spec);
                var o = new OutShader { Src = sh };
                if (bump != null && users.Count > 0 && users.All(g => g.HasTangent)) o.Bump = Add(bump, "n", Math.Min(texMax, 1024), "BUMP");
                if (spec != null) o.Spec = Add(spec, "s", Math.Min(texMax, 512), "SPECULAR");
                o.Kind = o.Bump != null && o.Spec != null ? "normal_spec" : o.Spec != null ? "spec" : "default";
                outShaders.Add(o);
            }
            // clamp shader indices that point nowhere
            foreach (var g in geos) if (g.Shader < 0 || g.Shader >= outShaders.Count) g.Shader = 0;

            var built = new JsonArray();
            var tris = geos.Sum(g => g.I.Count / 3);
            var verts = geos.Sum(g => g.P.Count);
            long bytes = 0;
            foreach (var (letter, tex, from) in variants)
            {
                var prop = $"{id}_{letter}";
                var diff = Pixels(tex, texMax);
                bool alpha = UsesAlpha(diff.Rgba);
                var dname = prop + "_d";
                var texs = new List<OutTex> { new() { Name = dname, Img = alpha ? diff : Opaque(diff), Usage = "DIFFUSE" } };
                texs.AddRange(shared);
                var mips = new Dictionary<string, int>();
                foreach (var t in texs) mips[t.Name] = Dxt.WriteDds(Path.Combine(tmp, t.Name + ".dds"), t.Img.Rgba, t.Img.W, t.Img.H);

                var xml = PropXml(prop, geos, outShaders, texs, mips, dname, alpha);
                var ydr = XmlYdr.GetYdr(xml, tmp);
                var data = ydr.Save();
                var back = new YdrFile(); back.Load(data);  // must load back
                if (back.Drawable == null) throw new Exception("compiled prop did not load back");
                File.WriteAllBytes(Path.Combine(outDir, "stream", prop + ".ydr"), data);
                bytes += data.Length;
                foreach (var f in Directory.GetFiles(tmp)) File.Delete(f);

                if (iconSize > 0)
                {
                    try
                    {
                        Directory.CreateDirectory(Path.Combine(outDir, "icons"));
                        var spec = shared.FirstOrDefault(t => t.Usage == "SPECULAR")?.Img;
                        Raster.Icon(Path.Combine(outDir, "icons", prop + ".png"), geos, diff, spec, outShaders.Count > 0 ? outShaders[0].Src : new SrcShader(), iconSize);
                    }
                    catch (Exception e) { Console.WriteLine($"  icon for {prop} failed: {e.Message}"); }
                }
                built.Add(new JsonObject { ["letter"] = letter.ToString(), ["prop"] = prop, ["from"] = from, ["alpha"] = alpha });
            }

            var all = geos.SelectMany(g => g.P).ToList();
            var mn = all.Aggregate(Vector3.Min); var mx = all.Aggregate(Vector3.Max);
            map.Set(s, id, built, centre, mn, mx, tris, verts, outShaders.Select(o => o.Kind).Distinct().ToArray());
            // how it lies on a jeweller's pad, and where its stones are (the diamond tester)
            try { map.Entries[s.Key]["lay"] = Lay(geos); }
            catch (Exception e) { Console.WriteLine($"  {s.Key}: could not work out how it lies flat ({e.Message})"); map.Entries[s.Key]["lay"] = new JsonObject { ["v"] = 2 }; }
            // the ped bone the clothing was skinned to (most chains: 100% one bone), so the game can stick the prop to it
            var weights = new Dictionary<int, double>();
            foreach (var g in geos) foreach (var kv in g.Weights) weights[kv.Key] = weights.GetValueOrDefault(kv.Key) + kv.Value;
            if (weights.Count > 0)
            {
                var top = weights.OrderByDescending(kv => kv.Value).First();
                map.Entries[s.Key]["bone"] = top.Key;
                map.Entries[s.Key]["boneShare"] = Math.Round(top.Value / weights.Values.Sum(), 3);
            }
            else map.Entries[s.Key]["bone"] = -1; // not rigged: the game falls back to the neck
            if (bytes / Math.Max(1, variants.Count) > 14 * 1024 * 1024 || tris > 300000)
                Emit("warn", new JsonObject { ["key"] = s.Key, ["label"] = s.Label, ["reason"] = $"very heavy: {tris} triangles, {bytes / Math.Max(1, variants.Count) / 1048576} MB per texture. FiveM warns about props over 16 MB" });
            Console.WriteLine($"ok {s.Key} -> {id} x{variants.Count} ({verts} verts, {tris} tris, {bytes / 1024} KB, {string.Join("/", outShaders.Select(o => o.Kind))})");
            return true;
        }
        finally { try { Directory.Delete(tmp, true); } catch { } }
    }

    static string N(float v)
    {
        var s = v.ToString("0.######", IC);
        return s == "-0" ? "0" : s;
    }
    static string V3(string tag, Vector3 v, bool w = false) => $"<{tag} x=\"{N(v.X)}\" y=\"{N(v.Y)}\" z=\"{N(v.Z)}\"{(w ? " w=\"0\"" : "")} />";
    static string Vec(string name, float x, float y = 0, float z = 0, float w = 0) =>
        $"     <Item name=\"{name}\" type=\"Vector\" x=\"{N(x)}\" y=\"{N(y)}\" z=\"{N(z)}\" w=\"{N(w)}\" />\n";
    static string TexP(string name, string tex) => $"     <Item name=\"{name}\" type=\"Texture\">\n      <Name>{tex}</Name>\n     </Item>\n";

    static IEnumerable<Geo> Split(Geo g)
    {
        if (g.P.Count <= 65000) { yield return g; yield break; }
        var cur = new Geo { Shader = g.Shader, HasTangent = g.HasTangent }; var remap = new Dictionary<int, int>();
        for (int k = 0; k < g.I.Count; k += 3)
        {
            if (cur.P.Count > 64990) { yield return cur; cur = new Geo { Shader = g.Shader, HasTangent = g.HasTangent }; remap.Clear(); }
            for (int j = 0; j < 3; j++)
            {
                int v = g.I[k + j];
                if (!remap.TryGetValue(v, out var nv)) { nv = cur.P.Count; remap[v] = nv; cur.P.Add(g.P[v]); cur.N.Add(g.N[v]); cur.UV.Add(g.UV[v]); cur.T.Add(g.T[v]); }
                cur.I.Add(nv);
            }
        }
        if (cur.I.Count > 0) yield return cur;
    }

    static string PropXml(string name, List<Geo> geos, List<OutShader> shaders, List<OutTex> texs, Dictionary<string, int> mips, string diffuse, bool alpha)
    {
        var all = geos.SelectMany(g => g.P).ToList();
        var mn = all.Aggregate(Vector3.Min); var mx = all.Aggregate(Vector3.Max);
        var c = (mn + mx) / 2; float r = all.Max(p => Vector3.Distance(p, c));
        var sb = new StringBuilder();
        sb.Append($"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<Drawable>\n <Name>{name}</Name>\n {V3("BoundingSphereCenter", c)}\n <BoundingSphereRadius value=\"{N(r)}\" />\n");
        sb.Append($" {V3("BoundingBoxMin", mn)}\n {V3("BoundingBoxMax", mx)}\n");
        sb.Append(" <LodDistHigh value=\"9998\" />\n <LodDistMed value=\"9998\" />\n <LodDistLow value=\"9998\" />\n <LodDistVlow value=\"9998\" />\n");
        sb.Append(" <FlagsHigh value=\"1\" />\n <FlagsMed value=\"0\" />\n <FlagsLow value=\"0\" />\n <FlagsVlow value=\"0\" />\n");
        sb.Append(" <ShaderGroup>\n  <TextureDictionary>\n");
        foreach (var t in texs)
        {
            sb.Append($"   <Item>\n    <Name>{t.Name}</Name>\n    <Unk32 value=\"128\" />\n    <Usage>{t.Usage}</Usage>\n    <UsageFlags>UNK24</UsageFlags>\n    <ExtraFlags value=\"0\" />\n");
            sb.Append($"    <Width value=\"{t.Img.W}\" />\n    <Height value=\"{t.Img.H}\" />\n    <MipLevels value=\"{mips[t.Name]}\" />\n    <Format>D3DFMT_DXT5</Format>\n    <FileName>{t.Name}.dds</FileName>\n   </Item>\n");
        }
        sb.Append("  </TextureDictionary>\n  <Shaders>\n");
        foreach (var sh in shaders)
        {
            // a texture with see-through parts (cut-out links, a pendant's gaps) needs a cut-out shader, or the holes render solid
            var kind = !alpha ? sh.Kind : sh.Kind == "normal_spec" ? "normal_spec_cutout" : "cutout";
            var bucket = alpha ? 3 : 0;
            sb.Append($"   <Item>\n    <Name>{kind}</Name>\n    <FileName>{kind}.sps</FileName>\n    <RenderBucket value=\"{bucket}\" />\n    <Parameters>\n");
            sb.Append(TexP("DiffuseSampler", diffuse));
            var s = sh.Src;
            if (sh.Kind == "normal_spec")
            {
                sb.Append(TexP("BumpSampler", sh.Bump));
                sb.Append(TexP("SpecSampler", sh.Spec));
                sb.Append(Vec("specularFresnel", s.Fresnel));
                sb.Append(Vec("specularFalloffMult", s.Falloff));
                sb.Append(Vec("specularIntensityMult", s.SpecInt));
                sb.Append(Vec("specMapIntMask", s.SpecMask.X, s.SpecMask.Y, s.SpecMask.Z));
                sb.Append(Vec("bumpiness", s.Bumpiness));
                sb.Append(Vec("wetnessMultiplier", 1));
                sb.Append(Vec("useTessellation", 0));
                sb.Append(Vec("HardAlphaBlend", 1));
            }
            else if (sh.Kind == "spec" && !alpha)
            {
                sb.Append(TexP("SpecSampler", sh.Spec));
                sb.Append(Vec("globalAnimUV0", 1, 0, 0));
                sb.Append(Vec("globalAnimUV1", 0, 1, 0));
                sb.Append(Vec("specularFresnel", s.Fresnel));
                sb.Append(Vec("specularFalloffMult", s.Falloff));
                sb.Append(Vec("specularIntensityMult", s.SpecInt));
                sb.Append(Vec("specMapIntMask", s.SpecMask.X, s.SpecMask.Y, s.SpecMask.Z));
                sb.Append(Vec("wetnessMultiplier", 1));
                sb.Append(Vec("useTessellation", 0));
                sb.Append(Vec("HardAlphaBlend", 1));
            }
            else
            {
                sb.Append(Vec("matMaterialColorScale", 1, 0, 0, 1));
                sb.Append(Vec("HardAlphaBlend", 1));
                sb.Append(Vec("useTessellation", 0));
                sb.Append(Vec("wetnessMultiplier", 1));
                sb.Append(Vec("globalAnimUV0", 1, 0, 0));
                sb.Append(Vec("globalAnimUV1", 0, 1, 0));
            }
            sb.Append("    </Parameters>\n   </Item>\n");
        }
        sb.Append("  </Shaders>\n </ShaderGroup>\n <DrawableModelsHigh>\n  <Item>\n   <RenderMask value=\"255\" />\n   <Flags value=\"0\" />\n   <HasSkin value=\"0\" />\n   <BoneIndex value=\"0\" />\n   <Unknown1 value=\"0\" />\n   <Geometries>\n");
        foreach (var g in geos.SelectMany(Split))
        {
            bool tan = shaders[g.Shader].Kind == "normal_spec";
            var gmn = g.P.Aggregate(Vector3.Min); var gmx = g.P.Aggregate(Vector3.Max);
            sb.Append($"    <Item>\n     <ShaderIndex value=\"{g.Shader}\" />\n     {V3("BoundingBoxMin", gmn, true)}\n     {V3("BoundingBoxMax", gmx, true)}\n");
            sb.Append("     <VertexBuffer>\n      <Flags value=\"0\" />\n      <Layout type=\"GTAV1\">\n       <Position />\n       <Normal />\n       <Colour0 />\n       <TexCoord0 />\n");
            if (tan) sb.Append("       <Tangent />\n");
            sb.Append("      </Layout>\n      <Data>\n");
            for (int k = 0; k < g.P.Count; k++)
            {
                var p = g.P[k]; var n = g.N[k]; var uv = g.UV[k];
                sb.Append($"       {N(p.X)} {N(p.Y)} {N(p.Z)}   {N(n.X)} {N(n.Y)} {N(n.Z)}   255 255 255 255   {N(uv.X)} {N(uv.Y)}");
                if (tan) { var t = g.T[k]; sb.Append($"   {N(t.X)} {N(t.Y)} {N(t.Z)} {N(t.W)}"); }
                sb.Append('\n');
            }
            sb.Append("      </Data>\n     </VertexBuffer>\n     <IndexBuffer>\n      <Data>\n");
            for (int k = 0; k < g.I.Count; k += 24) sb.Append("       " + string.Join(' ', g.I.Skip(k).Take(24)) + "\n");
            sb.Append("      </Data>\n     </IndexBuffer>\n    </Item>\n");
        }
        sb.Append("   </Geometries>\n  </Item>\n </DrawableModelsHigh>\n <Lights />\n</Drawable>\n");
        return sb.ToString();
    }

    static void WriteYtyp(string outDir, ChainMap map)
    {
        var items = new StringBuilder();
        foreach (var e in map.Entries.Values.OrderBy(e => e["id"].GetValue<string>()))
        {
            var mn = new Vector3(e["min"][0].GetValue<float>(), e["min"][1].GetValue<float>(), e["min"][2].GetValue<float>());
            var mx = new Vector3(e["max"][0].GetValue<float>(), e["max"][1].GetValue<float>(), e["max"][2].GetValue<float>());
            var c = (mn + mx) / 2; var r = Vector3.Distance(mn, mx) / 2;
            foreach (var v in e["variants"].AsArray())
            {
                var name = v["prop"].GetValue<string>();
                items.Append($"  <Item type=\"CBaseArchetypeDef\">\n   <lodDist value=\"{lodDist}\" />\n   <flags value=\"32\" />\n   <specialAttribute value=\"0\" />\n");
                items.Append($"   <bbMin x=\"{N(mn.X)}\" y=\"{N(mn.Y)}\" z=\"{N(mn.Z)}\" />\n   <bbMax x=\"{N(mx.X)}\" y=\"{N(mx.Y)}\" z=\"{N(mx.Z)}\" />\n");
                items.Append($"   <bsCentre x=\"{N(c.X)}\" y=\"{N(c.Y)}\" z=\"{N(c.Z)}\" />\n   <bsRadius value=\"{N(r)}\" />\n   <hdTextureDist value=\"{Math.Max(10, lodDist / 2)}\" />\n");
                items.Append($"   <name>{name}</name>\n   <textureDictionary />\n   <clipDictionary />\n   <drawableDictionary />\n   <physicsDictionary />\n");
                items.Append($"   <assetType>ASSET_TYPE_DRAWABLE</assetType>\n   <assetName>{name}</assetName>\n   <extensions />\n  </Item>\n");
            }
        }
        var xml = $"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<CMapTypes>\n <extensions />\n <archetypes>\n{items}</archetypes>\n <name>nzc_chains</name>\n <dependencies />\n <compositeEntityTypes itemType=\"CCompositeEntityType\" />\n</CMapTypes>\n";
        var doc = new XmlDocument(); doc.LoadXml(xml);
        var data = XmlMeta.GetData(doc, MetaFormat.RSC, outDir);
        var back = new YtypFile(); back.Load(data);
        File.WriteAllBytes(Path.Combine(outDir, "stream", "nzc_chains.ytyp"), data);
    }

    // icons only: reload each prop and draw it again
    static void RedrawIcons(string outDir, ChainMap map)
    {
        Directory.CreateDirectory(Path.Combine(outDir, "icons"));
        int i = 0, n = map.Entries.Values.Sum(e => e["variants"].AsArray().Count), ok = 0;
        foreach (var e in map.Entries.Values)
        {
            foreach (var v in e["variants"].AsArray())
            {
                var prop = v["prop"].GetValue<string>();
                i++;
                Emit("progress", new JsonObject { ["i"] = i, ["n"] = n, ["key"] = prop, ["label"] = e["label"]?.GetValue<string>() });
                try
                {
                    var y = new YdrFile(); y.Load(File.ReadAllBytes(Path.Combine(outDir, "stream", prop + ".ydr")));
                    var tmp = Path.Combine(Path.GetTempPath(), "chainkit_" + Guid.NewGuid().ToString("n"));
                    Directory.CreateDirectory(tmp);
                    try
                    {
                        var xml = CodeWalker.GameFiles.YdrXml.GetXml(y, tmp);
                        var geos = ParseGeometries(xml);
                        var shaders = ParseShaders(xml);
                        var texd = y.Drawable.ShaderGroup?.TextureDictionary?.Textures?.data_items ?? Array.Empty<CodeWalker.GameFiles.Texture>();
                        var diff = texd.FirstOrDefault(t => t.Name == prop + "_d");
                        var spec = texd.FirstOrDefault(t => t.Name.Contains("_s"));
                        if (diff == null) continue;
                        Raster.Icon(Path.Combine(outDir, "icons", prop + ".png"), geos, Pixels(diff, 1024), spec != null ? Pixels(spec, 512) : null,
                            shaders.FirstOrDefault() ?? new SrcShader(), iconSize > 0 ? iconSize : 256);
                        ok++;
                    }
                    finally { try { Directory.Delete(tmp, true); } catch { } }
                }
                catch (Exception ex) { Console.WriteLine($"skip icon {prop}: {ex.Message}"); }
            }
        }
        Emit("done", new JsonObject { ["built"] = ok, ["tried"] = n, ["removed"] = 0, ["chains"] = map.Entries.Count, ["icons"] = true });
    }

    // chainmap.json: which props belong to which chain, and what they were made from ------------------

    public class ChainMap
    {
        public Dictionary<string, JsonObject> Entries = new();

        public static ChainMap Load(string dir)
        {
            var m = new ChainMap();
            var f = Path.Combine(dir, "chainmap.json");
            if (!File.Exists(f)) return m;
            try
            {
                var root = JsonNode.Parse(File.ReadAllText(f))?["chains"]?.AsObject();
                if (root != null) foreach (var kv in root) m.Entries[kv.Key] = kv.Value.AsObject();
            }
            catch { }
            return m;
        }

        public void Save(string dir)
        {
            var chains = new JsonObject();
            foreach (var kv in Entries.OrderBy(k => k.Key, StringComparer.Ordinal)) chains[kv.Key] = JsonNode.Parse(kv.Value.ToJsonString());
            var root = new JsonObject { ["version"] = 1, ["built"] = DateTimeOffset.UtcNow.ToUnixTimeSeconds(), ["chains"] = chains };
            File.WriteAllText(Path.Combine(dir, "chainmap.json"), root.ToJsonString(new JsonSerializerOptions { WriteIndented = true }));
        }

        static JsonArray A(Vector3 v) => new(MathF.Round(v.X, 5), MathF.Round(v.Y, 5), MathF.Round(v.Z, 5));

        public void Set(Src s, string id, JsonArray variants, Vector3 centre, Vector3 mn, Vector3 mx, int tris, int verts, string[] shaders)
        {
            // props of letters that are gone now
            if (Entries.TryGetValue(s.Key, out var old))
                foreach (var v in old["variants"]?.AsArray() ?? new JsonArray())
                {
                    var p = v?["prop"]?.GetValue<string>();
                    if (p != null && !variants.Any(n => n["prop"].GetValue<string>() == p)) DeleteProp(p);
                }
            Entries[s.Key] = new JsonObject
            {
                ["id"] = id, ["label"] = s.Label, ["origin"] = s.Origin, ["gender"] = s.Gender, ["collection"] = s.Collection,
                ["comp"] = s.Comp, ["local"] = s.Local, ["src"] = s.Ydd, ["sig"] = s.Sig, ["folder"] = s.Folder,
                ["variants"] = variants, ["centre"] = A(centre), ["min"] = A(mn), ["max"] = A(mx),
                ["tris"] = tris, ["verts"] = verts, ["shaders"] = new JsonArray(shaders.Select(x => (JsonNode)x).ToArray()),
            };
        }

        string dir;
        void DeleteProp(string p)
        {
            if (dir == null) return;
            try { File.Delete(Path.Combine(dir, "stream", p + ".ydr")); } catch { }
            try { File.Delete(Path.Combine(dir, "icons", p + ".png")); } catch { }
        }

        public void Remove(string outDir, string key)
        {
            dir = outDir;
            if (!Entries.TryGetValue(key, out var e)) return;
            foreach (var v in e["variants"]?.AsArray() ?? new JsonArray()) DeleteProp(v["prop"].GetValue<string>());
            Entries.Remove(key);
        }

        public void Bind(string outDir) => dir = outDir;

        public class DiffResult
        {
            public List<Src> New = new(), Changed = new();
            public List<string> Removed = new();
            public JsonObject ToJson(List<Src> found, ChainMap map) => new()
            {
                ["found"] = found.Count, ["chains"] = map.Entries.Count,
                ["new"] = new JsonArray(New.Select(s => (JsonNode)new JsonObject { ["key"] = s.Key, ["label"] = s.Label, ["variants"] = Math.Max(1, s.Ytds.Count) }).ToArray()),
                ["changed"] = new JsonArray(Changed.Select(s => (JsonNode)new JsonObject { ["key"] = s.Key, ["label"] = s.Label, ["variants"] = Math.Max(1, s.Ytds.Count) }).ToArray()),
                ["removed"] = new JsonArray(Removed.Select(k => (JsonNode)new JsonObject { ["key"] = k, ["label"] = map.Entries.TryGetValue(k, out var e) ? e["label"]?.GetValue<string>() : k }).ToArray()),
            };
        }

        public DiffResult Diff(List<Src> found)
        {
            var d = new DiffResult();
            var seen = new HashSet<string>();
            foreach (var s in found)
            {
                seen.Add(s.Key);
                if (!Entries.TryGetValue(s.Key, out var e)) d.New.Add(s);
                else if (e["sig"]?.GetValue<string>() != s.Sig || e["src"]?.GetValue<string>() != s.Ydd) d.Changed.Add(s);
                // converted before chainkit noted the clothing's bone: once more, so it can fit itself
                else if (e["bone"] == null) d.Changed.Add(s);
            }
            foreach (var kv in Entries) if (!seen.Contains(kv.Key)) d.Removed.Add(kv.Key);
            return d;
        }
    }

}
