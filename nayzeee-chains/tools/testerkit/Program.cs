// testerkit: builds the diamond tester prop for nayzeee-chains (run once by the developer, the result ships in
// nayzeee-chains/stream). Everything is made here: the shapes, the textures (print, grip, LED glass), the GTA files.
//
//   testerkit <stream folder> <preview folder> [font.otf]
//
// Writes nzc_tester.ydr (the tester), nzc_tester_led_g/_a.ydr (lit LED bar cells), nzc_tester_dot_r/_g.ydr (lit round
// LEDs), nzc_tester.ytyp, ../client/tester_parts.lua (where the LEDs and the probe tip are) and, for checking it,
// an OBJ + PNG copy in the preview folder.
//
// Units are metres. The tester points along +Y (probe tip forward), its top (the LED window) faces +Z.

using System.Globalization;
using System.Numerics;
using System.Text;
using System.Xml;
using CodeWalker.GameFiles;
using SixLabors.Fonts;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Drawing;
using SixLabors.ImageSharp.Drawing.Processing;
using SixLabors.ImageSharp.PixelFormats;
using SixLabors.ImageSharp.Processing;
using SLPath = SixLabors.ImageSharp.Drawing.Path;
using V2 = System.Numerics.Vector2;
using V3 = System.Numerics.Vector3;

static class T
{
    static readonly CultureInfo IC = CultureInfo.InvariantCulture;
    static string N(float v) { var s = v.ToString("0.######", IC); return s == "-0" ? "0" : s; }

    // ------------------------------------------------------------------ meshes

    public class Mesh
    {
        public string Mat;
        public List<V3> P = new(), Nrm = new();
        public List<V2> UV = new();
        public List<int> I = new();
        public int Add(V3 p, V2 uv) { P.Add(p); UV.Add(uv); Nrm.Add(V3.Zero); return P.Count - 1; }
        public void Tri(int a, int b, int c) { I.Add(a); I.Add(b); I.Add(c); }
        public void Quad(int a, int b, int c, int d) { Tri(a, b, c); Tri(a, c, d); }

        /// smooth normals from the faces; `weld` also averages across seams (same position)
        public void Smooth(bool weld = true)
        {
            var acc = new V3[P.Count];
            for (int k = 0; k < I.Count; k += 3)
            {
                var a = P[I[k]]; var b = P[I[k + 1]]; var c = P[I[k + 2]];
                var n = V3.Cross(b - a, c - a); // area weighted
                acc[I[k]] += n; acc[I[k + 1]] += n; acc[I[k + 2]] += n;
            }
            if (weld)
            {
                var groups = new Dictionary<(long, long, long), V3>();
                (long, long, long) K(V3 p) => ((long)MathF.Round(p.X * 1e6f), (long)MathF.Round(p.Y * 1e6f), (long)MathF.Round(p.Z * 1e6f));
                for (int i = 0; i < P.Count; i++) { var k = K(P[i]); groups[k] = groups.GetValueOrDefault(k) + acc[i]; }
                for (int i = 0; i < P.Count; i++) acc[i] = groups[K(P[i])];
            }
            for (int i = 0; i < P.Count; i++) Nrm[i] = acc[i].LengthSquared() > 1e-30f ? V3.Normalize(acc[i]) : V3.UnitZ;
        }

        public void Append(Mesh o)
        {
            int b = P.Count;
            P.AddRange(o.P); Nrm.AddRange(o.Nrm); UV.AddRange(o.UV);
            foreach (var i in o.I) I.Add(i + b);
        }
    }

    /// a grid of rows x cols points; closeU joins the last column to the first
    static void Grid(Mesh m, int rows, int cols, bool closeU, Func<int, int, (V3 p, V2 uv)> at, bool flip = false)
    {
        int cc = closeU ? cols + 1 : cols; // closed: an extra seam column with u = 1
        var idx = new int[rows, cc];
        for (int r = 0; r < rows; r++)
            for (int c = 0; c < cc; c++)
            {
                var (p, uv) = at(r, closeU ? c % cols : c);
                if (closeU && c == cols) uv.X = uv.X + 1f;
                idx[r, c] = m.Add(p, uv);
            }
        for (int r = 0; r < rows - 1; r++)
            for (int c = 0; c < cc - 1; c++)
            {
                int a = idx[r, c], b = idx[r, c + 1], d = idx[r + 1, c], e = idx[r + 1, c + 1];
                if (flip) m.Quad(a, d, e, b); else m.Quad(a, b, e, d);
            }
    }

    static float Smooth01(float a, float b, float x) { var t = Math.Clamp((x - a) / (b - a), 0f, 1f); return t * t * (3 - 2 * t); }
    static float Lerp(float a, float b, float t) => a + (b - a) * t;
    static float SPow(float v, float e) => MathF.Sign(v) * MathF.Pow(MathF.Abs(v), e);

    /// a surface of revolution around +Y: radius r(y, angle), cols segments; caps at radius 0 close by themselves
    static Mesh Lathe(string mat, float[] ys, Func<float, float, float> r, int cols, float vScale = 1f)
    {
        var m = new Mesh { Mat = mat };
        float y0 = ys[0], len = ys[^1] - ys[0];
        Grid(m, ys.Length, cols, true, (ri, ci) =>
        {
            float y = ys[ri];
            float th = ci / (float)cols * MathF.Tau;
            float rad = MathF.Max(0f, r(y, th));
            // rotation around +Y: x = r cos, z = r sin
            return (new V3(rad * MathF.Cos(th), y, rad * MathF.Sin(th)), new V2(ci / (float)cols, (y - y0) / len * vScale));
        }, flip: true);
        m.Smooth();
        return m;
    }

    static float[] Range(float a, float b, int n) { var o = new float[n]; for (int i = 0; i < n; i++) o[i] = a + (b - a) * i / (n - 1); return o; }

    /// a superellipsoid (rounded box / button / pill): half extents, e1 = vertical roundness, e2 = plan roundness
    static Mesh Superellipsoid(string mat, V3 c, V3 half, float e1, float e2, int seg = 32, Func<V3, V2> uv = null)
    {
        var m = new Mesh { Mat = mat };
        int rows = seg / 2 + 1;
        Grid(m, rows, seg, true, (ri, ci) =>
        {
            float v = -MathF.PI / 2 + MathF.PI * ri / (rows - 1);
            float u = -MathF.PI + MathF.Tau * ci / seg;
            float cv = MathF.Cos(v), sv = MathF.Sin(v);
            var p = new V3(half.X * SPow(cv, e1) * SPow(MathF.Cos(u), e2), half.Y * SPow(cv, e1) * SPow(MathF.Sin(u), e2), half.Z * SPow(sv, e1));
            var w = c + p;
            return (w, uv != null ? uv(w) : new V2(ci / (float)seg, ri / (float)(rows - 1)));
        });
        m.Smooth();
        return m;
    }

    /// a ring (torus) around +Y at y, or around +Z when aroundZ
    static Mesh Torus(string mat, V3 c, float R, float r, bool aroundZ = false, int seg = 48, int tube = 12)
    {
        var m = new Mesh { Mat = mat };
        Grid(m, tube + 1, seg, true, (ri, ci) =>
        {
            float a = ci / (float)seg * MathF.Tau, b = ri / (float)tube * MathF.Tau;
            float rr = R + r * MathF.Cos(b);
            var p = aroundZ ? new V3(rr * MathF.Cos(a), rr * MathF.Sin(a), r * MathF.Sin(b)) : new V3(rr * MathF.Cos(a), r * MathF.Sin(b), rr * MathF.Sin(a));
            return (c + p, new V2(ci / (float)seg, ri / (float)tube));
        }, flip: !aroundZ);
        m.Smooth();
        return m;
    }

    // ------------------------------------------------------------------ the tester's shape

    const float Y0 = -0.060f, Y1 = 0.040f;        // body
    const float A0 = 0.0125f, B0 = 0.0095f;       // half width / height of the body
    static readonly V3 Tip = new(0, 0.0842f, 0);   // the end of the probe

    static void BodySection(float y, out float a, out float b, out float n)
    {
        float t = Smooth01(0.010f, 0.040f, y);       // front taper into the round collar
        a = Lerp(A0, 0.0066f, t); b = Lerp(B0, 0.0066f, t); n = Lerp(4.2f, 2.0f, t);
        // the back edge rounds off (3 mm fillet)
        float f = 0.003f;
        if (y < Y0 + f) { float k = (Y0 + f - y) / f; float s = f * (1 - MathF.Sqrt(MathF.Max(0, 1 - k * k))); a -= s; b -= s; }
    }

    /// point on the body section at parameter th (0 = bottom, going +x side, top, -x side)
    static V3 SectionPoint(float y, float th)
    {
        BodySection(y, out var a, out var b, out var n);
        // th = 0 at the bottom: angle phi = th - pi/2 measured from +x
        float phi = th - MathF.PI / 2;
        float c = MathF.Cos(phi), s = MathF.Sin(phi);
        return new V3(a * SPow(c, 2f / n), y, b * SPow(s, 2f / n));
    }

    static float TopZ(float x, float y)
    {
        BodySection(y, out var a, out var b, out var n);
        float q = MathF.Min(0.9999f, MathF.Abs(x / a));
        return b * MathF.Pow(1 - MathF.Pow(q, n), 1f / n);
    }

    // body texture layout: u = around (arc length, bottom seam, +x side at 0.75, top 0.5, -x side 0.25), v = along
    const float VLen = Y1 - Y0;
    static float Perimeter0;

    static Mesh Body()
    {
        var m = new Mesh { Mat = "body" };
        int cols = 80;
        // denser rows near the ends
        var ys = new List<float>();
        for (int i = 0; i <= 96; i++) { float t = i / 96f; float e = 0.5f - 0.5f * MathF.Cos(t * MathF.PI); ys.Add(Lerp(Y0, Y1, Lerp(t, e, 0.55f))); }
        // per row arc length -> u
        var rows = new List<(V3[] p, float[] u)>();
        foreach (var y in ys)
        {
            var pts = new V3[cols + 1];
            var acc = new float[cols + 1];
            for (int c = 0; c <= cols; c++) pts[c] = SectionPoint(y, c / (float)cols * MathF.Tau);
            for (int c = 1; c <= cols; c++) acc[c] = acc[c - 1] + V3.Distance(pts[c], pts[c - 1]);
            var u = new float[cols + 1];
            for (int c = 0; c <= cols; c++) u[c] = 1f - acc[c] / acc[cols];
            rows.Add((pts, u));
            if (MathF.Abs(y - (-0.03f)) < 0.002f && Perimeter0 == 0) Perimeter0 = acc[cols];
        }
        if (Perimeter0 == 0) Perimeter0 = 0.08f;
        var idx = new int[rows.Count, cols + 1];
        for (int r = 0; r < rows.Count; r++)
            for (int c = 0; c <= cols; c++)
                idx[r, c] = m.Add(rows[r].p[c], new V2(rows[r].u[c], (Y1 - ys[r]) / VLen));
        for (int r = 0; r < rows.Count - 1; r++)
            for (int c = 0; c < cols; c++)
                m.Quad(idx[r, c], idx[r, c + 1], idx[r + 1, c + 1], idx[r + 1, c]);
        // close the back (fan) — the battery cap covers it, but no hole is ever seen
        int centre = m.Add(new V3(0, Y0, 0), new V2(0.5f, 1f));
        for (int c = 0; c < cols; c++) m.Tri(centre, idx[0, c + 1], idx[0, c]);
        m.Smooth();
        return m;
    }

    static Mesh LedGlass(out float x0, out float x1, out float y0, out float y1)
    {
        x0 = -0.0078f; x1 = 0.0078f; y0 = -0.0180f; y1 = 0.0175f;
        float rad = 0.0022f;
        var m = new Mesh { Mat = "glass" };
        float gx0 = x0, gx1 = x1, gy0 = y0, gy1 = y1;
        Grid(m, 44, 22, false, (ri, ci) =>
        {
            float x = Lerp(gx0, gx1, ci / 21f), y = Lerp(gy0, gy1, ri / 43f);
            // round the corners: points outside the corner circles move onto them
            float cx = Math.Clamp(x, gx0 + rad, gx1 - rad), cy = Math.Clamp(y, gy0 + rad, gy1 - rad);
            var d = new V2(x - cx, y - cy);
            if (d.Length() > rad) { d = V2.Normalize(d) * rad; x = cx + d.X; y = cy + d.Y; }
            var p = new V3(x, y, TopZ(x, y) + 0.00018f);
            return (p, new V2((x - gx0) / (gx1 - gx0), (gy1 - y) / (gy1 - gy0)));
        }, flip: true);
        m.Smooth(false);
        return m;
    }

    static Mesh Clip()
    {
        // a sprung pocket clip under the tester: a rounded strip swept along a path in the y-z plane
        var m = new Mesh { Mat = "chrome" };
        var path = new List<V3>();
        int n = 60;
        for (int i = 0; i <= n; i++)
        {
            float t = i / (float)n;
            float y = Lerp(-0.0625f, -0.020f, t);
            float zb = -(B0 + 0.0013f);
            // rises into the cap at the back, a small curl toward the body at the front
            float z = zb + 0.0016f * (1 - Smooth01(-0.0625f, -0.057f, y)) + 0.00055f * Smooth01(-0.025f, -0.020f, y);
            path.Add(new V3(0, y, z));
        }
        int ring = 20;
        float hw = 0.00285f, ht = 0.00045f;
        Grid(m, path.Count, ring, true, (ri, ci) =>
        {
            var p = path[ri];
            var tng = V3.Normalize(path[Math.Min(path.Count - 1, ri + 1)] - path[Math.Max(0, ri - 1)]);
            var side = V3.UnitX;
            var up = V3.Normalize(V3.Cross(side, tng));
            float a = ci / (float)ring * MathF.Tau;
            float sx = hw * SPow(MathF.Cos(a), 0.35f), sz = ht * SPow(MathF.Sin(a), 0.6f);
            // the front end tapers to a rounded tip
            float tipK = 1f - 0.35f * Smooth01(-0.0235f, -0.020f, p.Y);
            return (p + side * sx * tipK + up * sz, new V2(ci / (float)ring, ri / (float)path.Count));
        }, flip: true);
        // the front end is closed by a little dome
        m.Append(Superellipsoid("chrome", path[^1], new V3(hw * 0.65f, 0.0009f, ht), 0.8f, 0.5f, 16));
        m.Smooth();
        return m;
    }

    static List<Mesh> Build(out (float x0, float x1, float y0, float y1) glass, out List<(V3 pos, string kind)> leds)
    {
        var parts = new List<Mesh>();
        parts.Add(Body());

        // chrome collar with a fine groove, then the black o-ring, the nose cone and the probe
        parts.Add(Lathe("chrome", Range(0.0388f, 0.0468f, 40), (y, th) =>
        {
            float r = 0.0068f;
            r -= 0.0004f * (1 - Smooth01(0.0388f, 0.0395f, y));          // back chamfer
            r -= 0.0003f * Smooth01(0.0460f, 0.0468f, y);                  // front chamfer
            r -= 0.00035f * MathF.Exp(-MathF.Pow((y - 0.0428f) / 0.00025f, 2)); // groove
            return r;
        }, 56));
        parts.Add(Torus("rubber", new V3(0, 0.0474f, 0), 0.0057f, 0.00075f));
        parts.Add(Lathe("chrome", Range(0.0466f, 0.0683f, 40), (y, th) =>
        {
            float t = (y - 0.0466f) / (0.0683f - 0.0466f);
            return Lerp(0.0062f, 0.00135f, MathF.Pow(t, 0.62f)) - 0.0002f * MathF.Exp(-MathF.Pow((y - 0.0505f) / 0.0003f, 2));
        }, 56));
        parts.Add(Lathe("needle", Range(0.0680f, Tip.Y, 40), (y, th) =>
        {
            float rTip = 0.00072f, yEnd = Tip.Y;
            float r = Lerp(0.00105f, rTip, Smooth01(0.068f, 0.072f, y));
            if (y > yEnd - rTip) { float k = (y - (yEnd - rTip)) / rTip; r = rTip * MathF.Sqrt(MathF.Max(0, 1 - k * k)); }
            return r;
        }, 40));

        // knurled battery cap at the back, with a dark seam where it screws on
        parts.Add(Lathe("gunmetal", Range(-0.0747f, -0.0594f, 64), (y, th) =>
        {
            float r = 0.0091f;
            float k = Smooth01(-0.0712f, -0.0702f, y) * (1 - Smooth01(-0.0634f, -0.0624f, y));
            r += k * 0.00042f * (MathF.Pow(MathF.Abs(MathF.Cos(th * 16f)), 0.35f) - 0.5f);  // knurl ridges
            r -= 0.00025f * MathF.Exp(-MathF.Pow((y + 0.0598f) / 0.00025f, 2));     // seam
            float e = 0.0028f;
            if (y < -0.0747f + e) { float q = (-0.0747f + e - y) / e; r *= MathF.Sqrt(MathF.Max(0, 1 - q * q)); }
            return r;
        }, 96));

        // power button behind the window: chrome bezel + soft red cap
        float by = -0.0345f, bz = TopZ(0, by);
        parts.Add(Torus("chrome", new V3(0, by, bz + 0.0002f), 0.0036f, 0.00038f, aroundZ: true, seg: 48, tube: 10));
        parts.Add(Superellipsoid("button", new V3(0, by, bz + 0.0006f), new V3(0.0031f, 0.0031f, 0.0010f), 0.35f, 1f, 40));

        // the LED window, conforming to the body's top
        parts.Add(LedGlass(out var gx0, out var gx1, out var gy0, out var gy1));
        glass = (gx0, gx1, gy0, gy1);

        parts.Add(Clip());

        // the LEDs (lit by separate emissive props in game): bar cells along the length, MOISS + power dots
        leds = new List<(V3, string)>();
        for (int i = 0; i < 10; i++)
        {
            float y = -0.0118f + i * 0.0024f;
            leds.Add((new V3(-0.0012f, y, TopZ(-0.0012f, y) + 0.00032f), i < 4 ? "a" : "g"));
        }
        leds.Add((new V3(-0.0042f, 0.0142f, TopZ(-0.0042f, 0.0142f) + 0.00032f), "dot_r"));
        leds.Add((new V3(-0.0046f, -0.0152f, TopZ(-0.0046f, -0.0152f) + 0.00032f), "dot_g"));
        return parts;
    }

    // ------------------------------------------------------------------ textures

    static Font FontOf(string path, float px, FontStyle style = FontStyle.Regular)
    {
        var fc = new FontCollection();
        var fam = fc.Add(path);
        return fam.CreateFont(px, style);
    }

    static string FontPath(string want, string fallback) => File.Exists(want) ? want : fallback;

    static Image<Rgba32> BodyDiffuse(int W, int H, string bold, string medium, out Image<Rgba32> height, out Image<Rgba32> spec)
    {
        var img = new Image<Rgba32>(W, H);
        height = new Image<Rgba32>(W, H);
        spec = new Image<Rgba32>(W, H);
        var rnd = new Random(7);
        // mm -> px
        float pxU = W / (Perimeter0 * 1000f), pxV = H / (VLen * 1000f);
        float VPx(float yMetres) => (Y1 - yMetres) / VLen * H;
        // u of a point on the top at x (main body): top centre is u = 0.5, +x to the right (u grows)
        float UPxTop(float xMetres) => (0.5f + xMetres / Perimeter0) * W;

        // base: graphite soft-touch plastic with a fine speckle
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                float n = (float)rnd.NextDouble() * 0.035f - 0.0175f;
                byte g = (byte)Math.Clamp((0.145f + n) * 255, 0, 255);
                img[x, y] = new Rgba32(g, (byte)(g + 3), (byte)(g + 7), 255);
                byte hv = (byte)(128 + (int)(n * 120));
                height[x, y] = new Rgba32(hv, hv, hv, 255);
                spec[x, y] = new Rgba32(70, 70, 70, 255);
            }

        // rubber grip pads on both sides (u 0.25 and 0.75), between y -52 mm and -18 mm: darker, matte, with dots
        float gy0 = VPx(-0.018f), gy1 = VPx(-0.052f);
        foreach (var uc in new[] { 0.25f, 0.75f })
        {
            float half = 0.0085f / Perimeter0 * W; // 8.5 mm either side of the side line
            float cx = uc * W;
            for (int y = (int)gy0; y < (int)gy1; y++)
                for (int x = (int)(cx - half); x < (int)(cx + half); x++)
                {
                    int xx = (x % W + W) % W;
                    float ex = MathF.Min(MathF.Abs(x - (cx - half)), MathF.Abs(x - (cx + half))), ey = MathF.Min(y - gy0, gy1 - y);
                    float edge = Math.Clamp(MathF.Min(ex, ey) / 6f, 0f, 1f);
                    var o = img[xx, y];
                    img[xx, y] = new Rgba32((byte)Lerp(o.R, 22, edge), (byte)Lerp(o.G, 24, edge), (byte)Lerp(o.B, 27, edge), 255);
                    spec[xx, y] = new Rgba32((byte)Lerp(70, 18, edge), (byte)Lerp(70, 18, edge), (byte)Lerp(70, 18, edge), 255);
                    // dots: 1.1 mm bumps on a 1.9 mm staggered grid
                    float mmU = (x - (cx - half)) / pxU, mmV = (y - gy0) / pxV;
                    int row = (int)MathF.Floor(mmV / 1.65f);
                    float off = (row % 2) * 0.95f;
                    float du = ((mmU + off) % 1.9f) - 0.95f, dv = (mmV % 1.65f) - 0.825f;
                    float d = MathF.Sqrt(du * du + dv * dv);
                    float bump = d < 0.55f ? MathF.Sqrt(1 - (d / 0.55f) * (d / 0.55f)) : 0f;
                    byte hv = (byte)Math.Clamp(128 + bump * 110 * edge, 0, 255);
                    height[xx, y] = new Rgba32(hv, hv, hv, 255);
                    if (bump > 0) { var c2 = img[xx, y]; img[xx, y] = new Rgba32((byte)(c2.R + 6 * bump), (byte)(c2.G + 6 * bump), (byte)(c2.B + 7 * bump), 255); }
                }
        }

        // print: brand + model on the top behind the window, the spec line underneath
        var teal = Color.ParseHex("#08AFA2");
        var white = Color.ParseHex("#E8ECEE");
        var grey = Color.ParseHex("#8A949A");
        var fBrand = FontOf(bold, 2.5f * pxV * 1.05f);
        var fSmall = FontOf(medium, 1.05f * pxV);
        var fTiny = FontOf(medium, 0.85f * pxV);
        img.Mutate(ctx =>
        {
            void Text(string s, Font f, Color c, float xMm, float yMetres, float squeeze = 1f)
            {
                var opt = new RichTextOptions(f) { Origin = new PointF(UPxTop(xMm / 1000f), VPx(yMetres)), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center };
                // texture pixels aren't square (u and v have different mm per pixel): draw squeezed to match
                ctx.SetDrawingTransform(Matrix3x2.CreateScale(pxU / pxV * squeeze, 1f, new V2(UPxTop(xMm / 1000f), VPx(yMetres))));
                ctx.DrawText(opt, s, c);
                ctx.SetDrawingTransform(Matrix3x2.Identity);
            }
            Text("NAYZEEE", fBrand, teal, 0, -0.0447f);
            Text("DUO  DIAMOND · MOISSANITE", fSmall, white, 0, -0.0505f);
            Text("TESTER", fTiny, grey, 0, -0.0535f);
            // front: an arrow toward the probe + "PROBE"
            Text("▲ PROBE", fTiny, grey, 0, 0.0318f);
        });
        // the bottom (u 0 / 1): serial line, readable from below
        img.Mutate(ctx =>
        {
            var f = FontOf(medium, 0.8f * pxV);
            float cx = 0.0f * W + 0.02f * W;
            var opt = new RichTextOptions(f) { Origin = new PointF(W * 0.06f, VPx(-0.012f)), HorizontalAlignment = HorizontalAlignment.Center };
            ctx.SetDrawingTransform(Matrix3x2.CreateScale(pxU / pxV, 1f, new V2(W * 0.06f, VPx(-0.012f))));
            ctx.DrawText(opt, "NZ-D2  ·  3V CR2032  ·  CE", Color.ParseHex("#6E777C"));
            ctx.SetDrawingTransform(Matrix3x2.Identity);
        });
        return img;
    }

    static Image<Rgba32> NormalFromHeight(Image<Rgba32> h, float strength)
    {
        int W = h.Width, H = h.Height;
        var n = new Image<Rgba32>(W, H);
        float At(int x, int y) => h[(x % W + W) % W, Math.Clamp(y, 0, H - 1)].R / 255f;
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++)
            {
                float dx = (At(x + 1, y) - At(x - 1, y)) * strength, dy = (At(x, y + 1) - At(x, y - 1)) * strength;
                var v = V3.Normalize(new V3(-dx, dy, 1f));
                n[x, y] = new Rgba32((byte)((v.X * 0.5f + 0.5f) * 255), (byte)((v.Y * 0.5f + 0.5f) * 255), (byte)((v.Z * 0.5f + 0.5f) * 255), 255);
            }
        return n;
    }

    static Image<Rgba32> GlassDiffuse(int W, int H, (float x0, float x1, float y0, float y1) g, List<(V3 pos, string kind)> leds, string bold, string medium)
    {
        var img = new Image<Rgba32>(W, H, new Rgba32(10, 13, 16, 255));
        float wMm = (g.x1 - g.x0) * 1000f, hMm = (g.y1 - g.y0) * 1000f;
        float sx = W / wMm, sy = H / hMm;
        PointF P(float xM, float yM) => new((xM - g.x0) * 1000f * sx, (g.y1 - yM) * 1000f * sy);
        var fLbl = FontOf(bold, 1.05f * sy);
        var fSm = FontOf(medium, 0.8f * sy);
        img.Mutate(ctx =>
        {
            // a faint vertical sheen
            for (int i = 0; i < 6; i++)
                ctx.Fill(Color.FromRgba(255, 255, 255, (byte)(6 - i)), new RectangularPolygon(W * 0.62f + i * 3, 0, 6, H));
            // the bar housing
            var first = leds[0].pos; var last = leds[9].pos;
            var tl = P(first.X - 0.0036f, last.Y + 0.0019f); var br = P(first.X + 0.0036f, first.Y - 0.0019f);
            ctx.Fill(Color.ParseHex("#05070A"), new RectangularPolygon(tl.X, tl.Y, br.X - tl.X, br.Y - tl.Y));
            ctx.Draw(Pens.Solid(Color.ParseHex("#20262B"), MathF.Max(1, 0.12f * sx)), new RectangularPolygon(tl.X, tl.Y, br.X - tl.X, br.Y - tl.Y));
            // unlit cells: dark tinted lenses with a top highlight
            foreach (var (pos, kind) in leds)
            {
                if (kind == "a" || kind == "g")
                {
                    var c = P(pos.X, pos.Y);
                    float hw = 2.4f * sx, hh = 0.85f * sy;
                    var tint = kind == "a" ? Color.ParseHex("#2A2212") : Color.ParseHex("#0F2A1E");
                    ctx.Fill(tint, new EllipsePolygon(c.X, c.Y, hw * 2, hh * 2).Clip(new RectangularPolygon(c.X - hw, c.Y - hh, hw * 2, hh * 2)));
                    ctx.Fill(tint, new RectangularPolygon(c.X - hw, c.Y - hh, hw * 2, hh * 2));
                    ctx.Fill(Color.FromRgba(255, 255, 255, 22), new RectangularPolygon(c.X - hw + 2, c.Y - hh + 1, hw * 2 - 4, hh * 0.55f));
                }
                else
                {
                    var c = P(pos.X, pos.Y);
                    float r = (kind == "dot_r" ? 1.05f : 0.7f) * sx;
                    ctx.Fill(kind == "dot_r" ? Color.ParseHex("#2B0E10") : Color.ParseHex("#0D2416"), new EllipsePolygon(c.X, c.Y, r));
                    ctx.Fill(Color.FromRgba(255, 255, 255, 30), new EllipsePolygon(c.X - r * 0.3f, c.Y - r * 0.35f, r * 0.35f));
                }
            }
            // labels
            void L(string s, Font f, Color c, float xM, float yM, HorizontalAlignment ha = HorizontalAlignment.Left)
            {
                var p = P(xM, yM);
                ctx.SetDrawingTransform(Matrix3x2.CreateScale(sx / sy, 1f, new V2(p.X, p.Y)));
                ctx.DrawText(new RichTextOptions(f) { Origin = p, HorizontalAlignment = ha, VerticalAlignment = VerticalAlignment.Center }, s, c);
                ctx.SetDrawingTransform(Matrix3x2.Identity);
            }
            var teal = Color.ParseHex("#2BD9C9"); var amber = Color.ParseHex("#E0A33A"); var red = Color.ParseHex("#F0525A"); var grey = Color.ParseHex("#7C878D");
            float lx = leds[0].pos.X + 0.0038f;
            var fLblS = FontOf(bold, 0.9f * sy);
            L("DIAMOND", fLblS, teal, lx, leds[7].pos.Y);
            L("SIMULANT", fSm, amber, lx, leds[1].pos.Y + 0.0013f);
            L("MOISS", fLbl, red, leds[10].pos.X + 0.0018f, leds[10].pos.Y);
            L("PWR", fSm, grey, leds[11].pos.X + 0.0014f, leds[11].pos.Y);
            // thin scale ticks next to the bar
            for (int i = 0; i < 10; i++)
            {
                var c = P(leds[i].pos.X + 0.0031f, leds[i].pos.Y);
                ctx.Fill(i < 4 ? amber : teal, new RectangularPolygon(c.X, c.Y - 0.12f * sy, 0.55f * sx, 0.24f * sy));
            }
        });
        return img;
    }

    static Image<Rgba32> Solid(int w, int h, Rgba32 c, Func<int, int, Rgba32> f = null)
    {
        var img = new Image<Rgba32>(w, h);
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) img[x, y] = f != null ? f(x, y) : c;
        return img;
    }

    static byte[] Bytes(Image<Rgba32> img)
    {
        var b = new byte[img.Width * img.Height * 4];
        img.CopyPixelDataTo(b);
        return b;
    }

    // ------------------------------------------------------------------ GTA files (CodeWalker XML -> ydr)

    class Mat
    {
        public string Name, Shader, Diffuse, Bump, Spec;
        public float SpecInt = 0.6f, Falloff = 60f, Fresnel = 0.95f, Bumpiness = 1f, Emissive = 0f;
        public bool Tangent => Shader == "normal_spec";
    }

    static string V3x(string tag, V3 v, bool w = false) => $"<{tag} x=\"{N(v.X)}\" y=\"{N(v.Y)}\" z=\"{N(v.Z)}\"{(w ? " w=\"0\"" : "")} />";
    static string VecP(string name, float x, float y = 0, float z = 0, float w = 0) => $"     <Item name=\"{name}\" type=\"Vector\" x=\"{N(x)}\" y=\"{N(y)}\" z=\"{N(z)}\" w=\"{N(w)}\" />\n";
    static string TexP(string name, string tex) => $"     <Item name=\"{name}\" type=\"Texture\">\n      <Name>{tex}</Name>\n     </Item>\n";

    static List<V4> Tangents(Mesh m)
    {
        var t1 = new V3[m.P.Count]; var t2 = new V3[m.P.Count];
        for (int k = 0; k < m.I.Count; k += 3)
        {
            int a = m.I[k], b = m.I[k + 1], c = m.I[k + 2];
            var e1 = m.P[b] - m.P[a]; var e2 = m.P[c] - m.P[a];
            var d1 = m.UV[b] - m.UV[a]; var d2 = m.UV[c] - m.UV[a];
            float r = d1.X * d2.Y - d2.X * d1.Y;
            if (MathF.Abs(r) < 1e-12f) continue;
            r = 1f / r;
            var sdir = (e1 * d2.Y - e2 * d1.Y) * r; var tdir = (e2 * d1.X - e1 * d2.X) * r;
            t1[a] += sdir; t1[b] += sdir; t1[c] += sdir; t2[a] += tdir; t2[b] += tdir; t2[c] += tdir;
        }
        var o = new List<V4>();
        for (int i = 0; i < m.P.Count; i++)
        {
            var n = m.Nrm[i]; var t = t1[i];
            var tt = t - n * V3.Dot(n, t);
            tt = tt.LengthSquared() > 1e-20f ? V3.Normalize(tt) : V3.UnitX;
            float w = V3.Dot(V3.Cross(n, tt), t2[i]) < 0 ? -1f : 1f;
            o.Add(new V4(tt, w));
        }
        return o;
    }

    record V4(V3 xyz, float w);

    static string Ydr(string name, List<Mesh> meshes, List<Mat> mats, List<(string name, int w, int h, int mips, string usage)> texs)
    {
        var all = meshes.SelectMany(m => m.P).ToList();
        var mn = all.Aggregate(V3.Min); var mx = all.Aggregate(V3.Max);
        var c = (mn + mx) / 2; float r = all.Max(p => V3.Distance(p, c));
        var sb = new StringBuilder();
        sb.Append($"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<Drawable>\n <Name>{name}</Name>\n {V3x("BoundingSphereCenter", c)}\n <BoundingSphereRadius value=\"{N(r)}\" />\n");
        sb.Append($" {V3x("BoundingBoxMin", mn)}\n {V3x("BoundingBoxMax", mx)}\n");
        sb.Append(" <LodDistHigh value=\"9998\" />\n <LodDistMed value=\"9998\" />\n <LodDistLow value=\"9998\" />\n <LodDistVlow value=\"9998\" />\n");
        sb.Append(" <FlagsHigh value=\"1\" />\n <FlagsMed value=\"0\" />\n <FlagsLow value=\"0\" />\n <FlagsVlow value=\"0\" />\n");
        sb.Append(" <ShaderGroup>\n  <TextureDictionary>\n");
        foreach (var t in texs)
            sb.Append($"   <Item>\n    <Name>{t.name}</Name>\n    <Unk32 value=\"128\" />\n    <Usage>{t.usage}</Usage>\n    <UsageFlags>UNK24</UsageFlags>\n    <ExtraFlags value=\"0\" />\n    <Width value=\"{t.w}\" />\n    <Height value=\"{t.h}\" />\n    <MipLevels value=\"{t.mips}\" />\n    <Format>D3DFMT_DXT5</Format>\n    <FileName>{t.name}.dds</FileName>\n   </Item>\n");
        sb.Append("  </TextureDictionary>\n  <Shaders>\n");
        foreach (var m in mats)
        {
            sb.Append($"   <Item>\n    <Name>{m.Shader}</Name>\n    <FileName>{m.Shader}.sps</FileName>\n    <RenderBucket value=\"0\" />\n    <Parameters>\n");
            sb.Append(TexP("DiffuseSampler", m.Diffuse));
            if (m.Shader == "normal_spec")
            {
                sb.Append(TexP("BumpSampler", m.Bump)); sb.Append(TexP("SpecSampler", m.Spec));
                sb.Append(VecP("specularFresnel", m.Fresnel)); sb.Append(VecP("specularFalloffMult", m.Falloff)); sb.Append(VecP("specularIntensityMult", m.SpecInt));
                sb.Append(VecP("specMapIntMask", 1, 0, 0)); sb.Append(VecP("bumpiness", m.Bumpiness)); sb.Append(VecP("wetnessMultiplier", 1));
                sb.Append(VecP("useTessellation", 0)); sb.Append(VecP("HardAlphaBlend", 1));
            }
            else if (m.Shader == "spec")
            {
                sb.Append(TexP("SpecSampler", m.Spec));
                sb.Append(VecP("globalAnimUV0", 1, 0, 0)); sb.Append(VecP("globalAnimUV1", 0, 1, 0));
                sb.Append(VecP("specularFresnel", m.Fresnel)); sb.Append(VecP("specularFalloffMult", m.Falloff)); sb.Append(VecP("specularIntensityMult", m.SpecInt));
                sb.Append(VecP("specMapIntMask", 1, 0, 0)); sb.Append(VecP("wetnessMultiplier", 1)); sb.Append(VecP("useTessellation", 0)); sb.Append(VecP("HardAlphaBlend", 1));
            }
            else if (m.Shader == "emissive")
            {
                sb.Append(VecP("globalAnimUV0", 1, 0, 0)); sb.Append(VecP("globalAnimUV1", 0, 1, 0));
                sb.Append(VecP("emissiveMultiplier", m.Emissive)); sb.Append(VecP("useTessellation", 0)); sb.Append(VecP("HardAlphaBlend", 1));
                sb.Append(VecP("matMaterialColorScale", 1, 0, 0, 1));
            }
            sb.Append("    </Parameters>\n   </Item>\n");
        }
        sb.Append("  </Shaders>\n </ShaderGroup>\n <DrawableModelsHigh>\n  <Item>\n   <RenderMask value=\"255\" />\n   <Flags value=\"0\" />\n   <HasSkin value=\"0\" />\n   <BoneIndex value=\"0\" />\n   <Unknown1 value=\"0\" />\n   <Geometries>\n");
        foreach (var m in meshes)
        {
            int si = mats.FindIndex(x => x.Name == m.Mat);
            var mat = mats[si];
            var tg = mat.Tangent ? Tangents(m) : null;
            var gmn = m.P.Aggregate(V3.Min); var gmx = m.P.Aggregate(V3.Max);
            sb.Append($"    <Item>\n     <ShaderIndex value=\"{si}\" />\n     {V3x("BoundingBoxMin", gmn, true)}\n     {V3x("BoundingBoxMax", gmx, true)}\n");
            sb.Append("     <VertexBuffer>\n      <Flags value=\"0\" />\n      <Layout type=\"GTAV1\">\n       <Position />\n       <Normal />\n       <Colour0 />\n       <TexCoord0 />\n");
            if (tg != null) sb.Append("       <Tangent />\n");
            sb.Append("      </Layout>\n      <Data>\n");
            for (int k = 0; k < m.P.Count; k++)
            {
                var p = m.P[k]; var n = m.Nrm[k]; var uv = m.UV[k];
                sb.Append($"       {N(p.X)} {N(p.Y)} {N(p.Z)}   {N(n.X)} {N(n.Y)} {N(n.Z)}   255 255 255 255   {N(uv.X)} {N(uv.Y)}");
                if (tg != null) { var t = tg[k]; sb.Append($"   {N(t.xyz.X)} {N(t.xyz.Y)} {N(t.xyz.Z)} {N(t.w)}"); }
                sb.Append('\n');
            }
            sb.Append("      </Data>\n     </VertexBuffer>\n     <IndexBuffer>\n      <Data>\n");
            for (int k = 0; k < m.I.Count; k += 24) sb.Append("       " + string.Join(' ', m.I.Skip(k).Take(24)) + "\n");
            sb.Append("      </Data>\n     </IndexBuffer>\n    </Item>\n");
        }
        sb.Append("   </Geometries>\n  </Item>\n </DrawableModelsHigh>\n <Lights />\n</Drawable>\n");
        return sb.ToString();
    }

    static void WriteYdr(string outDir, string name, List<Mesh> meshes, List<Mat> mats, Dictionary<string, (Image<Rgba32> img, string usage)> textures)
    {
        var tmp = System.IO.Path.Combine(System.IO.Path.GetTempPath(), "testerkit_" + Guid.NewGuid().ToString("n"));
        Directory.CreateDirectory(tmp);
        try
        {
            var texs = new List<(string, int, int, int, string)>();
            foreach (var kv in textures)
            {
                int mips = Dxt.WriteDds(System.IO.Path.Combine(tmp, kv.Key + ".dds"), Bytes(kv.Value.img), kv.Value.img.Width, kv.Value.img.Height);
                texs.Add((kv.Key, kv.Value.img.Width, kv.Value.img.Height, mips, kv.Value.usage));
            }
            var xml = Ydr(name, meshes, mats, texs);
            var ydr = XmlYdr.GetYdr(xml, tmp);
            var data = ydr.Save();
            var back = new YdrFile(); back.Load(data);
            if (back.Drawable == null) throw new Exception(name + " did not load back");
            File.WriteAllBytes(System.IO.Path.Combine(outDir, name + ".ydr"), data);
            Console.WriteLine($"{name}.ydr  {data.Length / 1024} KB, {meshes.Sum(m => m.I.Count / 3)} triangles");
        }
        finally { try { Directory.Delete(tmp, true); } catch { } }
    }

    static void WriteYtyp(string outDir, List<(string name, V3 mn, V3 mx)> arch)
    {
        var items = new StringBuilder();
        foreach (var (name, mn, mx) in arch)
        {
            var c = (mn + mx) / 2; var r = V3.Distance(mn, mx) / 2;
            items.Append($"  <Item type=\"CBaseArchetypeDef\">\n   <lodDist value=\"40\" />\n   <flags value=\"32\" />\n   <specialAttribute value=\"0\" />\n");
            items.Append($"   <bbMin x=\"{N(mn.X)}\" y=\"{N(mn.Y)}\" z=\"{N(mn.Z)}\" />\n   <bbMax x=\"{N(mx.X)}\" y=\"{N(mx.Y)}\" z=\"{N(mx.Z)}\" />\n");
            items.Append($"   <bsCentre x=\"{N(c.X)}\" y=\"{N(c.Y)}\" z=\"{N(c.Z)}\" />\n   <bsRadius value=\"{N(r)}\" />\n   <hdTextureDist value=\"20\" />\n");
            items.Append($"   <name>{name}</name>\n   <textureDictionary />\n   <clipDictionary />\n   <drawableDictionary />\n   <physicsDictionary />\n");
            items.Append($"   <assetType>ASSET_TYPE_DRAWABLE</assetType>\n   <assetName>{name}</assetName>\n   <extensions />\n  </Item>\n");
        }
        var xml = $"<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<CMapTypes>\n <extensions />\n <archetypes>\n{items}</archetypes>\n <name>nzc_tester</name>\n <dependencies />\n <compositeEntityTypes itemType=\"CCompositeEntityType\" />\n</CMapTypes>\n";
        var doc = new XmlDocument(); doc.LoadXml(xml);
        var data = XmlMeta.GetData(doc, MetaFormat.RSC, outDir);
        var back = new YtypFile(); back.Load(data);
        File.WriteAllBytes(System.IO.Path.Combine(outDir, "nzc_tester.ytyp"), data);
    }

    // ------------------------------------------------------------------ preview copy (OBJ) for rendering

    static void WriteObj(string dir, string name, List<Mesh> meshes)
    {
        var sb = new StringBuilder();
        sb.Append($"mtllib {name}.mtl\n");
        int b = 1;
        foreach (var m in meshes)
        {
            sb.Append($"o {m.Mat}_{b}\nusemtl {m.Mat}\n");
            foreach (var p in m.P) sb.Append($"v {N(p.X)} {N(p.Z)} {N(-p.Y)}\n");   // Blender OBJ import: Y up
            foreach (var uv in m.UV) sb.Append($"vt {N(uv.X)} {N(1 - uv.Y)}\n");
            foreach (var n in m.Nrm) sb.Append($"vn {N(n.X)} {N(n.Z)} {N(-n.Y)}\n");
            for (int k = 0; k < m.I.Count; k += 3)
            {
                int a = m.I[k] + b, c = m.I[k + 1] + b, d = m.I[k + 2] + b;
                sb.Append($"f {a}/{a}/{a} {c}/{c}/{c} {d}/{d}/{d}\n");
            }
            b += m.P.Count;
        }
        File.WriteAllText(System.IO.Path.Combine(dir, name + ".obj"), sb.ToString());
    }

    static int Main(string[] args)
    {
        if (args.Length < 2) { Console.WriteLine("testerkit <stream folder> <preview folder> [bold font] [medium font]"); return 2; }
        string stream = args[0], preview = args[1];
        Directory.CreateDirectory(stream); Directory.CreateDirectory(preview);
        string bold = FontPath(args.Length > 2 ? args[2] : "/usr/share/fonts/opentype/inter/Inter-Bold.otf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf");
        string medium = FontPath(args.Length > 3 ? args[3] : "/usr/share/fonts/opentype/inter/Inter-SemiBold.otf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf");

        var parts = Build(out var glass, out var leds);

        // textures
        var bodyD = BodyDiffuse(1024, 1024, bold, medium, out var bodyH, out var bodyS);
        var bodyN = NormalFromHeight(bodyH, 3.2f);
        var glassD = GlassDiffuse(512, 1024, glass, leds, bold, medium);
        var white = new Rgba32(255, 255, 255, 255);
        var chromeD = Solid(64, 256, white, (x, y) => { float t = y / 255f; byte g = (byte)(170 + 50 * MathF.Sin(t * 9f) * MathF.Sin(t * 3.1f)); return new Rgba32(g, g, (byte)Math.Min(255, g + 6), 255); });
        var gunD = Solid(64, 64, new Rgba32(58, 61, 66, 255));
        var rubberD = Solid(32, 32, new Rgba32(14, 15, 16, 255));
        var buttonD = Solid(64, 64, white, (x, y) => { float d = MathF.Sqrt((x - 32) * (x - 32) + (y - 32) * (y - 32)) / 32f; byte r = (byte)(150 - 40 * d); return new Rgba32(r, 24, 30, 255); });
        var specHi = Solid(16, 16, new Rgba32(255, 255, 255, 255));
        var specMid = Solid(16, 16, new Rgba32(150, 150, 150, 255));
        var specLo = Solid(16, 16, new Rgba32(40, 40, 40, 255));

        var mats = new List<Mat>
        {
            new() { Name = "body", Shader = "normal_spec", Diffuse = "nzct_body_d", Bump = "nzct_body_n", Spec = "nzct_body_s", SpecInt = 0.45f, Falloff = 38f, Bumpiness = 1.4f },
            new() { Name = "chrome", Shader = "spec", Diffuse = "nzct_chrome_d", Spec = "nzct_spec_hi", SpecInt = 1.6f, Falloff = 180f, Fresnel = 0.98f },
            new() { Name = "needle", Shader = "spec", Diffuse = "nzct_chrome_d", Spec = "nzct_spec_hi", SpecInt = 2.0f, Falloff = 240f, Fresnel = 0.98f },
            new() { Name = "gunmetal", Shader = "spec", Diffuse = "nzct_gun_d", Spec = "nzct_spec_mid", SpecInt = 0.9f, Falloff = 90f },
            new() { Name = "rubber", Shader = "spec", Diffuse = "nzct_rubber_d", Spec = "nzct_spec_lo", SpecInt = 0.15f, Falloff = 12f },
            new() { Name = "button", Shader = "spec", Diffuse = "nzct_button_d", Spec = "nzct_spec_mid", SpecInt = 0.35f, Falloff = 30f },
            new() { Name = "glass", Shader = "spec", Diffuse = "nzct_glass_d", Spec = "nzct_spec_hi", SpecInt = 1.3f, Falloff = 220f, Fresnel = 0.98f },
        };
        var tex = new Dictionary<string, (Image<Rgba32>, string)>
        {
            ["nzct_body_d"] = (bodyD, "DIFFUSE"), ["nzct_body_n"] = (bodyN, "BUMP"), ["nzct_body_s"] = (bodyS, "SPECULAR"),
            ["nzct_chrome_d"] = (chromeD, "DIFFUSE"), ["nzct_gun_d"] = (gunD, "DIFFUSE"), ["nzct_rubber_d"] = (rubberD, "DIFFUSE"),
            ["nzct_button_d"] = (buttonD, "DIFFUSE"), ["nzct_glass_d"] = (glassD, "DIFFUSE"),
            ["nzct_spec_hi"] = (specHi, "SPECULAR"), ["nzct_spec_mid"] = (specMid, "SPECULAR"), ["nzct_spec_lo"] = (specLo, "SPECULAR"),
        };
        // one geometry per material
        var merged = mats.Select(m => { var g = new Mesh { Mat = m.Name }; foreach (var p in parts.Where(x => x.Mat == m.Name)) g.Append(p); return g; }).Where(g => g.P.Count > 0).ToList();
        WriteYdr(stream, "nzc_tester", merged, mats.Where(m => merged.Any(g => g.Mat == m.Name)).ToList(), tex);

        // the lit LEDs: separate tiny emissive props (the client lights them one by one), centred on their own pivot
        var arch = new List<(string, V3, V3)>();
        var all = parts.SelectMany(p => p.P).ToList();
        arch.Add(("nzc_tester", all.Aggregate(V3.Min), all.Aggregate(V3.Max)));
        void Led(string name, V3 half, float e1, float e2, Rgba32 core, Rgba32 rim)
        {
            var m = Superellipsoid("led", V3.Zero, half, e1, e2, 24, w => new V2(w.X / (half.X * 2) + 0.5f, w.Y / (half.Y * 2) + 0.5f));
            var img = Solid(32, 32, core, (x, y) =>
            {
                float d = MathF.Min(1f, MathF.Sqrt((x - 15.5f) * (x - 15.5f) + (y - 15.5f) * (y - 15.5f)) / 16f);
                return new Rgba32((byte)Lerp(core.R, rim.R, d), (byte)Lerp(core.G, rim.G, d), (byte)Lerp(core.B, rim.B, d), 255);
            });
            var mat = new Mat { Name = "led", Shader = "emissive", Diffuse = name + "_e", Emissive = 6f };
            WriteYdr(stream, name, new List<Mesh> { m }, new List<Mat> { mat }, new() { [name + "_e"] = (img, "DIFFUSE") });
            arch.Add((name, -half, half));
            WriteObj(preview, name, new List<Mesh> { m });
        }
        Led("nzc_tester_led_g", new V3(0.0024f, 0.00085f, 0.00022f), 0.35f, 0.35f, new Rgba32(190, 255, 225, 255), new Rgba32(20, 210, 150, 255));
        Led("nzc_tester_led_a", new V3(0.0024f, 0.00085f, 0.00022f), 0.35f, 0.35f, new Rgba32(255, 236, 180, 255), new Rgba32(240, 150, 30, 255));
        Led("nzc_tester_dot_r", new V3(0.00105f, 0.00105f, 0.00025f), 0.5f, 1f, new Rgba32(255, 200, 200, 255), new Rgba32(235, 40, 50, 255));
        Led("nzc_tester_dot_g", new V3(0.0007f, 0.0007f, 0.0002f), 0.5f, 1f, new Rgba32(210, 255, 220, 255), new Rgba32(40, 220, 110, 255));
        // the jeweller's pad the chain lies on during a test: black velvet, a stitched teal edge
        {
            var half = new V3(0.115f, 0.08f, 0.0045f);
            var pad = Superellipsoid("pad", new V3(0, 0, -half.Z), half, 0.22f, 0.18f, 64, w => new V2(w.X / (half.X * 2) + 0.5f, 0.5f - w.Y / (half.Y * 2)));
            var rnd = new Random(3);
            var velvet = Solid(512, 360, default, (x, y) =>
            {
                float n = (float)rnd.NextDouble();
                float fx = x / 511f, fy = y / 359f;
                // the stitched line 7 mm in from the edge
                float ex = MathF.Min(fx, 1 - fx) * 230f, ey = MathF.Min(fy, 1 - fy) * 160f;
                float d = MathF.Min(ex, ey);
                bool stitch = d > 6.2f && d < 7.4f && ((int)((ex < ey ? fy * 160f : fx * 230f) / 2.2f) % 2 == 0);
                if (stitch) return new Rgba32(20, 160, 150, 255);
                byte g = (byte)(14 + n * 10);
                return new Rgba32(g, (byte)(g + 2), (byte)(g + 4), 255);
            });
            var padMat = new Mat { Name = "pad", Shader = "spec", Diffuse = "nzct_pad_d", Spec = "nzct_spec_lo", SpecInt = 0.08f, Falloff = 8f };
            WriteYdr(stream, "nzc_tester_pad", new List<Mesh> { pad }, new List<Mat> { padMat },
                new() { ["nzct_pad_d"] = (velvet, "DIFFUSE"), ["nzct_spec_lo"] = (specLo, "SPECULAR") });
            arch.Add(("nzc_tester_pad", new V3(-half.X, -half.Y, -half.Z * 2), new V3(half.X, half.Y, 0)));
            WriteObj(preview, "nzc_tester_pad", new List<Mesh> { pad });
            velvet.SaveAsPng(System.IO.Path.Combine(preview, "nzct_pad_d.png"));
        }
        WriteYtyp(stream, arch);

        // where things are, for the client (prop space)
        var lua = new StringBuilder("-- made by tools/testerkit: where the diamond tester's LEDs and probe tip are (prop space, metres)\nTesterParts = {\n");
        lua.Append($"    tip = vector3({N(Tip.X)}, {N(Tip.Y)}, {N(Tip.Z)}),\n    leds = {{\n");
        foreach (var (pos, kind) in leds)
        {
            string model = kind switch { "a" => "nzc_tester_led_a", "g" => "nzc_tester_led_g", "dot_r" => "nzc_tester_dot_r", _ => "nzc_tester_dot_g" };
            lua.Append($"        {{ model = '{model}', pos = vector3({N(pos.X)}, {N(pos.Y)}, {N(pos.Z)}) }},\n");
        }
        lua.Append("    },\n}\n");
        File.WriteAllText(System.IO.Path.Combine(stream, "..", "client", "tester_parts.lua"), lua.ToString());

        // previews: OBJ + PNG textures
        WriteObj(preview, "nzc_tester", parts);
        foreach (var kv in tex) kv.Value.Item1.SaveAsPng(System.IO.Path.Combine(preview, kv.Key + ".png"));
        Console.WriteLine($"{parts.Sum(p => p.I.Count / 3)} triangles in {parts.Count} parts; LEDs: {leds.Count}");
        return 0;
    }
}
