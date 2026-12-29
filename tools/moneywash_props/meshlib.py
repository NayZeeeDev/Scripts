"""Small polygon builder: every prop is a function that adds primitives to a Builder.

Units are metres, Z up, props face -Y (towards the player). Triangles are counter
clockwise seen from outside. UVs are in texture space with v growing downwards.
A Builder is run three times per prop (lod 0, 1, 2); small details are skipped on
the lower levels and cylinders lose segments.
"""
import math
from contextlib import contextmanager

import numpy as np


def rot(rx=0.0, ry=0.0, rz=0.0):
    rx, ry, rz = (math.radians(a) for a in (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    mx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], float)
    my = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], float)
    mz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], float)
    return mz @ my @ mx


def unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


class Geo:
    def __init__(self):
        self.p, self.n, self.uv, self.t, self.c, self.i = [], [], [], [], [], []


class Builder:
    def __init__(self, lod=0, materials=None, atlas=None):
        self.lod = lod
        self.mats = materials
        self.atlas = atlas or {}
        self.geo = {}
        self.stack = [(np.eye(3), np.zeros(3))]
        self.colour = (255, 255, 255, 255)
        self.cap = 24
        self.sub = 0.0              # split large quads into cells of this size, so baked shading has points to sit on

    # ── transforms ────────────────────────────────────────────────────────
    @contextmanager
    def at(self, x=0.0, y=0.0, z=0.0, rx=0.0, ry=0.0, rz=0.0):
        R, T = self.stack[-1]
        self.stack.append((R @ rot(rx, ry, rz), T + R @ np.array((x, y, z), float)))
        try:
            yield self
        finally:
            self.stack.pop()

    @property
    def hi(self):
        return self.lod == 0

    @property
    def mid(self):
        return self.lod <= 1

    def seg(self, n):
        return max(5, int(n * (1.0, 0.6, 0.34)[self.lod]))

    # ── core ──────────────────────────────────────────────────────────────
    def poly(self, mat, pts, uvs=None, normals=None, rect=None):
        """Convex polygon. uvs: explicit, or `rect` (atlas region, quad only), or planar."""
        R, T = self.stack[-1]
        P = [T + R @ np.asarray(p, float) for p in pts]
        nf = None
        for k in range(1, len(P) - 1):
            c = np.cross(P[k] - P[0], P[k + 1] - P[0])
            if np.linalg.norm(c) > 1e-14:
                nf = unit(c)
                break
        if nf is None:
            return
        if rect is not None:
            u0, v0, u1, v1 = self.atlas[rect]
            uvs = [(u0, v1), (u1, v1), (u1, v0), (u0, v0)]
        if uvs is None:
            s = 1.0 / self.mats[mat]['tile']
            loc = [np.asarray(p, float) for p in pts]
            ln = unit(R.T @ nf)
            a = int(np.argmax(np.abs(ln)))
            sg = 1.0 if ln[a] >= 0 else -1.0
            if a == 2:
                uvs = [(q[0] * s, -q[1] * s) for q in loc]
            elif a == 1:
                uvs = [(-sg * q[0] * s, -q[2] * s) for q in loc]
            else:
                uvs = [(sg * q[1] * s, -q[2] * s) for q in loc]
        N = [unit(R @ np.asarray(q, float)) for q in normals] if normals is not None else [nf] * len(P)
        if self.sub and self.lod == 0 and len(P) == 4:
            nu = int(min(self.cap, np.ceil(max(np.linalg.norm(P[1] - P[0]), np.linalg.norm(P[2] - P[3])) / self.sub)))
            nv = int(min(self.cap, np.ceil(max(np.linalg.norm(P[3] - P[0]), np.linalg.norm(P[2] - P[1])) / self.sub)))
            if nu > 1 or nv > 1:
                Q, UV = np.asarray(P), np.asarray(uvs, float)
                NN = np.asarray(N)
                w = lambda u, v: np.array([(1 - u) * (1 - v), u * (1 - v), u * v, (1 - u) * v])  # noqa: E731
                keep, self.sub = self.sub, 0.0
                self.stack.append((np.eye(3), np.zeros(3)))
                for i in range(nu):
                    for j in range(nv):
                        W = [w(a / nu, c / nv) for a, c in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                        self.poly(mat, [k @ Q for k in W], [tuple(k @ UV) for k in W], [k @ NN for k in W])
                self.stack.pop()
                self.sub = keep
                return
        # tangent frame: T = dP/du, bitangent reconstructed in game as cross(T, N) * w
        tan = None
        for k in range(1, len(P) - 1):
            e1, e2 = P[k] - P[0], P[k + 1] - P[0]
            d1, d2 = np.subtract(uvs[k], uvs[0]), np.subtract(uvs[k + 1], uvs[0])
            det = d1[0] * d2[1] - d2[0] * d1[1]
            if abs(det) > 1e-12:
                tan = unit((e1 * d2[1] - e2 * d1[1]) / det)
                bit = (e2 * d1[0] - e1 * d2[0]) / det
                break
        if tan is None:
            tan, bit = unit(P[1] - P[0]), np.cross(nf, unit(P[1] - P[0]))
        g = self.geo.setdefault(mat, Geo())
        base = len(g.p)
        for p, n, uv in zip(P, N, uvs):
            t = unit(tan - n * np.dot(n, tan))
            w = 1.0 if np.dot(np.cross(t, n), bit) >= 0 else -1.0
            g.p.append(p); g.n.append(n); g.uv.append((float(uv[0]), float(uv[1])))
            g.t.append((t[0], t[1], t[2], w)); g.c.append(self.colour)
        for k in range(1, len(P) - 1):
            if np.linalg.norm(np.cross(P[k] - P[0], P[k + 1] - P[0])) > 1e-14:
                g.i.extend((base, base + k, base + k + 1))

    # ── primitives ────────────────────────────────────────────────────────
    def box(self, mat, c, s, bevel=0.0, skip='', faces=None):
        """Box centred on c. skip: letters of faces to leave out (l r f b u d).
        faces: {letter: (material, atlas rect or None)} overrides."""
        cx, cy, cz = c
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        b = bevel if self.lod == 0 else 0.0
        b = min(b, hx * .9, hy * .9, hz * .9)
        faces = faces or {}
        if b >= .008 and not faces and not skip:
            return self._rounded(mat, c, (hx, hy, hz), b)
        ix, iy, iz = hx - b, hy - b, hz - b

        def v(x, y, z):
            return (cx + x, cy + y, cz + z)
        quads = {
            'f': [v(-ix, -hy, -iz), v(ix, -hy, -iz), v(ix, -hy, iz), v(-ix, -hy, iz)],
            'b': [v(ix, hy, -iz), v(-ix, hy, -iz), v(-ix, hy, iz), v(ix, hy, iz)],
            'r': [v(hx, -iy, -iz), v(hx, iy, -iz), v(hx, iy, iz), v(hx, -iy, iz)],
            'l': [v(-hx, iy, -iz), v(-hx, -iy, -iz), v(-hx, -iy, iz), v(-hx, iy, iz)],
            'u': [v(-ix, -iy, hz), v(ix, -iy, hz), v(ix, iy, hz), v(-ix, iy, hz)],
            'd': [v(-ix, iy, -hz), v(ix, iy, -hz), v(ix, -iy, -hz), v(-ix, -iy, -hz)],
        }
        for k, q in quads.items():
            if k in skip:
                continue
            m, r = faces.get(k, (mat, None))
            self.poly(m, q, rect=r)
        if b <= 0:
            return
        # the edges take the normals of the faces they join: light rolls over them like over a radius
        for sz in (-1, 1):          # horizontal edges
            Z = (0, 0, sz)
            for sy in (-1, 1):
                q = [v(-ix, sy * hy, sz * iz), v(ix, sy * hy, sz * iz), v(ix, sy * iy, sz * hz), v(-ix, sy * iy, sz * hz)]
                self._edge(mat, q, (0, sy, sz), [(0, sy, 0), (0, sy, 0), Z, Z])
            for sx in (-1, 1):
                q = [v(sx * hx, -iy, sz * iz), v(sx * hx, iy, sz * iz), v(sx * ix, iy, sz * hz), v(sx * ix, -iy, sz * hz)]
                self._edge(mat, q, (sx, 0, sz), [(sx, 0, 0), (sx, 0, 0), Z, Z])
        for sx in (-1, 1):          # vertical edges + corners
            for sy in (-1, 1):
                q = [v(sx * hx, sy * iy, -iz), v(sx * ix, sy * hy, -iz), v(sx * ix, sy * hy, iz), v(sx * hx, sy * iy, iz)]
                self._edge(mat, q, (sx, sy, 0), [(sx, 0, 0), (0, sy, 0), (0, sy, 0), (sx, 0, 0)])
                for sz in (-1, 1):
                    self._edge(mat, [v(sx * hx, sy * iy, sz * iz), v(sx * ix, sy * hy, sz * iz), v(sx * ix, sy * iy, sz * hz)], (sx, sy, sz), [(sx, 0, 0), (0, sy, 0), (0, 0, sz)])

    def _rounded(self, mat, c, h, r, n=2):
        """Box with real radii: every face is a small grid that bends into its neighbours."""
        c, h = np.asarray(c, float), np.asarray(h, float)
        a = [math.tan(math.radians(-45 + 45 * k / n)) for k in range(n + 1)] + [math.tan(math.radians(45 * k / n)) for k in range(n + 1)]
        m = len(a)
        for ax in range(3):
            for s in (-1, 1):
                u, v = (ax + 1) % 3, (ax + 2) % 3
                P, N = {}, {}
                for i in range(m):
                    for j in range(m):
                        d = np.zeros(3)
                        d[ax], d[u], d[v] = s, a[i], a[j]
                        d /= np.linalg.norm(d)
                        o = np.zeros(3)
                        o[ax], o[u], o[v] = s * (h[ax] - r), (-1 if i <= n else 1) * (h[u] - r), (-1 if j <= n else 1) * (h[v] - r)
                        P[i, j], N[i, j] = c + o + d * r, d
                for i in range(m - 1):
                    for j in range(m - 1):
                        q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                        q = q if s > 0 else q[::-1]
                        if np.linalg.norm(P[q[0]] - P[q[2]]) > 1e-9:
                            self.poly(mat, [P[k] for k in q], normals=[N[k] for k in q])

    def _edge(self, mat, pts, out, normals=None):
        a, b, c = (np.asarray(p, float) for p in pts[:3])
        if np.dot(np.cross(b - a, c - a), out) > 0:
            self.poly(mat, pts, normals=normals)
        else:
            self.poly(mat, pts[::-1], normals=normals[::-1] if normals else None)

    @staticmethod
    def _frame(axis):
        return {'z': (np.array((1., 0, 0)), np.array((0, 1., 0)), np.array((0, 0, 1.))),
                'x': (np.array((0, 1., 0)), np.array((0, 0, 1.)), np.array((1., 0, 0))),
                'y': (np.array((0, 0, 1.)), np.array((1., 0, 0)), np.array((0, 1., 0)))}[axis]

    def cyl(self, mat, c, r, h, axis='z', seg=16, r2=None, caps='ab', capmat=None, caprect=None):
        """Cylinder/cone centred on c along axis. caps: a = +axis end, b = -axis end."""
        seg = self.seg(seg)
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        r2 = r if r2 is None else r2
        a = [2 * math.pi * k / seg for k in range(seg + 1)]
        s = 1.0 / self.mats[mat]['tile']
        slope = (r - r2) / h
        for k in range(seg):
            d0, d1 = (U * math.cos(x) + V * math.sin(x) for x in (a[k], a[k + 1]))
            p = [c - W * h / 2 + d0 * r, c - W * h / 2 + d1 * r, c + W * h / 2 + d1 * r2, c + W * h / 2 + d0 * r2]
            u0, u1 = a[k] * r * s, a[k + 1] * r * s
            self.poly(mat, p, [(u0, h * s), (u1, h * s), (u1, 0), (u0, 0)],
                      [d0 + W * slope, d1 + W * slope, d1 + W * slope, d0 + W * slope])
        for end, rr, sg in (('a', r2, 1), ('b', r, -1)):
            if end in caps and rr > 1e-6:
                self.disc(capmat or mat, c + W * sg * h / 2, rr, axis, sg, seg, caprect, raw=True)

    def disc(self, mat, c, r, axis='z', sign=1, seg=16, rect=None, raw=False):
        if not raw:
            seg = self.seg(seg)
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        ang = [2 * math.pi * k / seg for k in range(seg)]
        if sign < 0:
            ang = ang[::-1]
        pts = [c + (U * math.cos(x) + V * math.sin(x)) * r for x in ang]
        uvs = None
        if rect:
            u0, v0, u1, v1 = self.atlas[rect]
            up, rt = (math.cos, math.sin) if axis == 'y' else (math.sin, math.cos)       # upright when it looks to -Y
            uvs = [((u0 + u1) / 2 + rt(x) * (u1 - u0) / 2, (v0 + v1) / 2 - up(x) * (v1 - v0) / 2) for x in ang]
        self.poly(mat, pts, uvs)

    def ring(self, mat, c, r_in, r_out, axis='z', sign=1, seg=20):
        """Flat annulus."""
        seg = self.seg(seg)
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        for k in range(seg):
            x0, x1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
            d0, d1 = U * math.cos(x0) + V * math.sin(x0), U * math.cos(x1) + V * math.sin(x1)
            q = [c + d0 * r_in, c + d0 * r_out, c + d1 * r_out, c + d1 * r_in]
            self.poly(mat, q if sign > 0 else q[::-1])

    def bore(self, mat, c, r, h, axis='z', seg=20):
        """Inward facing cylinder wall (hole)."""
        seg = self.seg(seg)
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        for k in range(seg):
            x0, x1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
            d0, d1 = U * math.cos(x0) + V * math.sin(x0), U * math.cos(x1) + V * math.sin(x1)
            self.poly(mat, [c - W * h / 2 + d1 * r, c - W * h / 2 + d0 * r, c + W * h / 2 + d0 * r, c + W * h / 2 + d1 * r],
                      normals=[-d1, -d0, -d0, -d1])

    def plate_holes(self, mat, z, sx, sy, holes, sign=1, seg=20):
        """Square cells in a row, each with a round hole: used for fan shrouds.
        Lies in the local XY plane at height z; holes = [(x, y, r, cell_w, cell_h)]."""
        seg = max(8, self.seg(seg) // 4 * 4)
        for (x, y, r, cw, ch) in holes:
            for k in range(seg):
                a0, a1 = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg

                def edge(a):
                    ca, sa = math.cos(a), math.sin(a)
                    t = min(cw / 2 / abs(ca) if abs(ca) > 1e-9 else 1e9, ch / 2 / abs(sa) if abs(sa) > 1e-9 else 1e9)
                    return (x + ca * t, y + sa * t, z)
                p0, p1 = (x + math.cos(a0) * r, y + math.sin(a0) * r, z), (x + math.cos(a1) * r, y + math.sin(a1) * r, z)
                if self.lod == 0 and r > .06:              # a narrow collar keeps the shading of the rim out of the plate
                    for f, lim in ((1.06, .97), (1.17, .995)):
                        R = min(r * f, min(cw, ch) / 2 * lim)
                        m0, m1 = (x + math.cos(a0) * R, y + math.sin(a0) * R, z), (x + math.cos(a1) * R, y + math.sin(a1) * R, z)
                        q = [p0, m0, m1, p1]
                        self.poly(mat, q if sign > 0 else q[::-1])
                        p0, p1 = m0, m1
                e0, e1 = edge(a0), edge(a1)
                q = [p0, e0]
                for cn in range(4):                 # keep the cell corners sharp
                    qx, qy = [(1, 1), (-1, 1), (-1, -1), (1, -1)][cn]
                    ca = math.atan2(qy * ch, qx * cw) % (2 * math.pi)
                    if a0 + 1e-9 < ca < a1 - 1e-9:
                        q.append((x + qx * cw / 2, y + qy * ch / 2, z))
                q += [e1, p1]
                self.poly(mat, q if sign > 0 else q[::-1])

    def extrude(self, mat, outline, z0, z1, caps=False, axis='z', smooth=False):
        """Extrude a CCW 2D outline along an axis. Caps only for convex outlines."""
        U, V, W = self._frame(axis)
        n = len(outline)
        pt = lambda q, z: U * q[0] + V * q[1] + W * z  # noqa: E731
        for k in range(n):
            a, b = outline[k], outline[(k + 1) % n]
            self.poly(mat, [pt(a, z0), pt(b, z0), pt(b, z1), pt(a, z1)])
        if caps:
            self.poly(mat, [pt(q, z1) for q in outline])
            self.poly(mat, [pt(q, z0) for q in reversed(outline)])

    # ── assemblies ────────────────────────────────────────────────────────
    def tslot(self, mat, a, b, w=0.04):
        """Slotted T-channel aluminium extrusion between two points on one axis."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        k = int(np.argmax(np.abs(b - a)))
        axis = 'xyz'[k]
        z0, z1 = sorted((a[k], b[k]))
        if self.lod > 0:
            s = [w, w, w]; s[k] = z1 - z0
            self.box(mat, (a + b) / 2, s)
            return
        h, g, d, o = w / 2, w * .13, w * .2, w * .08
        side = [(h, -h + o), (h, -g), (h - d, -g), (h - d, g), (h, g), (h, h - o)]
        out = []
        for q in range(4):
            c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][q]
            out += [(x * c - y * s, x * s + y * c) for x, y in side]
        U, V, W = self._frame(axis)
        with self.at(*(np.where(np.arange(3) == k, 0, a))):
            self.extrude(mat, out, z0, z1, axis=axis)
            for z, sg in ((z0, -1), (z1, 1)):
                f = [(-h, -h), (h, -h), (h, h), (-h, h)]
                f = f if sg > 0 else f[::-1]
                self.poly('plastic', [U * q[0] + V * q[1] + W * (z + sg * .0004) for q in f])

    def bolt(self, c, r=0.005, axis='z', sign=1, mat='nickel'):
        if self.lod > 0:
            return
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        self.cyl(mat, c + W * sign * r * .35, r, r * .7, axis, 8, caps='ab')

    def fan(self, c, r, axis='y', sign=-1, on=False, depth=0.02, blades=9):
        """Axial fan looking out along sign*axis: recessed blades, hub, or a motion blur disc when powered."""
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        back = c - W * sign * depth
        self.bore('plastic', c - W * sign * depth / 2, r, depth, axis, 22)
        if on:
            self.disc('atlas', back + W * sign * depth * .45, r * .985, axis, sign, 22, 'fan_blur')
            if self.mid:
                self.ring('em_teal', back + W * sign * depth * .5, r * .335, r * .365, axis, sign, 20)
            return
        if self.lod > 0:
            self.disc('atlas', back + W * sign * depth * .4, r * .985, axis, sign, 22, 'fan_off')
            return
        self.disc('plastic', back + W * sign * .0006, r, axis, sign, 22)
        hub = r * .34
        self.cyl('plastic', back + W * sign * depth * .4, hub, depth * .8, axis, 16)
        self.disc('atlas', back + W * sign * (depth * .8 + .0004), hub * .8, axis, sign, 14, 'hub')
        for k in range(blades):
            a = 2 * math.pi * k / blades
            pr = []
            for rr, tw, da in ((hub * .98, .8, 0.0), (r * .66, .62, .16), (r * .95, .42, .30)):
                arc = .32 * hub / rr * 2.0 + .16
                for s_, hh in ((-1, -tw), (1, tw)):
                    th = a + da + s_ * arc
                    d = U * math.cos(th) + V * math.sin(th)
                    pr.append(back + d * rr + W * sign * (depth * .42 + hh * depth * .36))
            for j in (0, 2):
                q = [pr[j], pr[j + 1], pr[j + 3], pr[j + 2]]
                n = np.cross(q[1] - q[0], q[2] - q[0])
                if np.dot(n, W * sign) < 0:
                    q = q[::-1]
                self.poly('fanblade', q)

    # ── finer shapes ──────────────────────────────────────────────────────
    def lathe(self, mat, c, prof, axis='z', seg=24, sign=1, hard=38, rect=None):
        """Turned part. prof = [(radius, height)] from the base upwards along sign*axis. Corners sharper than
        `hard` degrees stay edges, everything flatter is shaded round."""
        seg = self.seg(seg)
        U, V, W = self._frame(axis)
        if sign < 0:
            V, W = -V, -W
        c = np.asarray(c, float)
        if self.lod == 2 and len(prof) > 5:
            prof = [prof[0]] + prof[1:-1][::2] + [prof[-1]]
        t = [unit(np.array((h1 - h0, r0 - r1), float)) for (r0, h0), (r1, h1) in zip(prof, prof[1:])]     # radial, axial
        lim = math.cos(math.radians(hard))
        s = 1.0 / self.mats[mat]['tile']
        run = [0.0]
        for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
            run.append(run[-1] + math.hypot(r1 - r0, h1 - h0))
        rm = max(r for r, _ in prof)
        flat = None
        if rect:
            u0, v0, u1, v1 = self.atlas[rect]
            flat = ((u0 + u1) / 2, (v0 + v1) / 2)
        for k, ((r0, h0), (r1, h1)) in enumerate(zip(prof, prof[1:])):
            if abs(r0 - r1) + abs(h0 - h1) < 1e-9:
                continue
            n0 = unit(t[k] + t[k - 1]) if k and np.dot(t[k], t[k - 1]) > lim else t[k]
            n1 = unit(t[k] + t[k + 1]) if k + 1 < len(t) and np.dot(t[k], t[k + 1]) > lim else t[k]
            for j in range(seg):
                a0, a1 = 2 * math.pi * j / seg, 2 * math.pi * (j + 1) / seg
                d0, d1 = U * math.cos(a0) + V * math.sin(a0), U * math.cos(a1) + V * math.sin(a1)
                p = [c + d0 * r0 + W * h0, c + d1 * r0 + W * h0, c + d1 * r1 + W * h1, c + d0 * r1 + W * h1]
                n = [d0 * n0[0] + W * n0[1], d1 * n0[0] + W * n0[1], d1 * n1[0] + W * n1[1], d0 * n1[0] + W * n1[1]]
                uv = [flat] * 4 if flat else [(a0 * rm * s, -run[k] * s), (a1 * rm * s, -run[k] * s), (a1 * rm * s, -run[k + 1] * s), (a0 * rm * s, -run[k + 1] * s)]
                if r0 < 1e-6:
                    p, n, uv = [p[0], p[2], p[3]], [n[0], n[2], n[3]], [uv[0], uv[2], uv[3]]
                elif r1 < 1e-6:
                    p, n, uv = p[:3], n[:3], uv[:3]
                self.poly(mat, p, uv, n)

    def torus(self, mat, c, R, r, axis='z', seg=28, sides=8):
        q = max(4, self.seg(sides))
        # start on the outside and go round, outward normals come from the lathe
        prof = [(R + r * math.cos(a), r * math.sin(a)) for a in (2 * math.pi * k / q for k in range(q + 1))]
        self.lathe(mat, c, prof, axis, seg, hard=100)

    def tube(self, mat, pts, r, seg=8, soft=4, caps=False, rect=None):
        """Cable, hose or bent bar along a path of points; the bends are rounded."""
        P = [np.asarray(p, float) for p in pts]
        n = soft if self.lod == 0 else 1
        if len(P) > 2 and n > 1:
            Q = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
            out = []
            for i in range(1, len(Q) - 2):
                a, b, c, d = Q[i - 1:i + 3]
                for k in range(n):
                    t = k / n
                    out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            P = out + [P[-1]]
        seg = max(4, self.seg(seg))
        T = [unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]) for i in range(len(P))]
        u = np.cross(T[0], (0, 0, 1.0) if abs(T[0][2]) < .9 else (1.0, 0, 0))
        u = unit(u)
        rings = []
        for i, t in enumerate(T):
            u = unit(u - t * np.dot(u, t))
            v = np.cross(t, u)
            rings.append([u * math.cos(2 * math.pi * k / seg) + v * math.sin(2 * math.pi * k / seg) for k in range(seg + 1)])
        s, run = 1.0 / self.mats[mat]['tile'], 0.0
        flat = None
        if rect:
            u0, v0, u1, v1 = self.atlas[rect]
            flat = ((u0 + u1) / 2, (v0 + v1) / 2)
        for i in range(len(P) - 1):
            L = float(np.linalg.norm(P[i + 1] - P[i]))
            for k in range(seg):
                d = [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
                p = [P[i] + d[0] * r, P[i] + d[1] * r, P[i + 1] + d[2] * r, P[i + 1] + d[3] * r]
                a0, a1 = 2 * math.pi * k / seg * r * s, 2 * math.pi * (k + 1) / seg * r * s
                self.poly(mat, p, [flat] * 4 if flat else [(a0, run * s), (a1, run * s), (a1, (run + L) * s), (a0, (run + L) * s)], d)
            run += L
        if caps:
            self.poly(mat, [P[-1] + d * r for d in rings[-1][:-1]], [flat] * seg if flat else None)
            self.poly(mat, [P[0] + d * r for d in rings[0][:-1]][::-1], [flat] * seg if flat else None)

    def rplate(self, mat, c, w, h, d, r=.01, bev=.002, seg=5, back=False, rect=None):
        """Plate with round corners that faces -Y. c = centre of the front face, d = depth behind it."""
        x, y, z = c
        r = min(r, w / 2 - 1e-4, h / 2 - 1e-4)
        n = (seg if self.lod == 0 else 2 if self.lod == 1 else 1)
        if self.lod:
            bev = 0
        ang = []
        for q, (sx, sz) in enumerate(((1, -1), (1, 1), (-1, 1), (-1, -1))):
            for k in range(n + 1):
                a = math.radians(-90 + q * 90 + 90 * k / n)
                ang.append((sx * (w / 2 - r), sz * (h / 2 - r), math.cos(a), math.sin(a)))
        ring = lambda e, yy: [(x + cx + ca * (r - e), yy, z + cz + sa * (r - e)) for cx, cz, ca, sa in ang]  # noqa: E731
        front, edge, rear = ring(bev, y), ring(0, y + bev), ring(0, y + d)
        uv = None
        if rect:
            u0, v0, u1, v1 = self.atlas[rect]
            uv = [(u0 + (p[0] - x + w / 2) / w * (u1 - u0), v1 - (p[2] - z + h / 2) / h * (v1 - v0)) for p in front]
        self.poly(mat, front, uv)
        m = len(ang)
        for k in range(m):
            j = (k + 1) % m
            a, b = (ang[k][2], 0, ang[k][3]), (ang[j][2], 0, ang[j][3])
            if bev:
                self.poly(mat, [front[k], edge[k], edge[j], front[j]], normals=[(0, -1, 0), a, b, (0, -1, 0)])
            self.poly(mat, [edge[k], rear[k], rear[j], edge[j]], normals=[a, a, b, b])
        if back:
            self.poly(mat, rear[::-1])

    def rframe(self, mat, c, w, h, t, d, bev=.002):
        """Rectangular bezel that faces -Y: four bars of width t around an opening of w x h."""
        x, y, z = c
        for s in (-1, 1):
            self.box(mat, (x + s * (w / 2 + t / 2), y + d / 2, z), (t, d, h + 2 * t), bev)
            self.box(mat, (x, y + d / 2, z + s * (h / 2 + t / 2)), (w, d, t), bev)

    def screw(self, c, r=.004, axis='y', sign=-1, mat='nickel', drive='hex'):
        """Screw with a domed head and a recess."""
        if self.lod:
            return
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        self.lathe(mat, c, [(r * 1.25, 0), (r * 1.25, r * .12), (r, r * .18), (r * .96, r * .55), (r * .62, r * .82), (r * .60, r * .82)], axis, 10, sign)
        top = c + W * sign * r * .82
        k = 6 if drive == 'hex' else 4
        p = [top + (U * math.cos(2 * math.pi * i / k) + V * math.sin(2 * math.pi * i / k)) * r * .62 for i in range(k)]
        self.poly('dark', p if sign > 0 else p[::-1])

    def nut(self, mat, c, r, h, axis='z'):
        """Hexagonal nut or gland body."""
        if self.lod == 2:
            return
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        a = [2 * math.pi * k / 6 for k in range(6)]
        d = [U * math.cos(x) + V * math.sin(x) for x in a]
        for k in range(6):
            p, q = d[k], d[(k + 1) % 6]
            self.poly(mat, [c - W * h / 2 + p * r, c - W * h / 2 + q * r, c + W * h / 2 + q * r, c + W * h / 2 + p * r])
        self.poly(mat, [c + W * h / 2 + q * r for q in d])
        self.poly(mat, [c - W * h / 2 + q * r for q in d[::-1]])

    def gland(self, c, r, axis='z', sign=1, mat='nickel', cable=None, length=.05, bodies=True):
        """Cable gland: lock nut, dome nut, and the cable that comes out."""
        U, V, W = self._frame(axis)
        c = np.asarray(c, float)
        w = W * sign
        self.nut(mat, c + w * r * .30, r * 1.35, r * .6, axis)
        self.lathe(mat, c + w * r * .6, [(r * 1.12, 0), (r * 1.12, r * .55), (r * .95, r * .95), (r * .72, r * 1.12)], axis, 14, sign)
        if cable:
            self.cyl(cable, c + w * (r * 1.6 + length / 2), r * .70, length, axis, 12, caps='ab')

    def louvers(self, mat, c, w, n, pitch, d=.008):
        """Row of pressed vents on a face that looks to -Y; c = centre of the field."""
        x, y, z = c
        for k in range(n):
            z0 = z + (k - (n - 1) / 2) * pitch
            a, h = w / 2, pitch * .36
            if self.lod:
                if self.lod == 1:
                    self.box('glass_off', (x, y - .0004, z0 - h * .6), (w, .0008, h * .6))
                continue
            top, low = z0 + h, z0 - h
            self.poly(mat, [(x - a, y - d, low), (x + a, y - d, low), (x + a, y, top), (x - a, y, top)])
            for s in (-1, 1):
                self._edge(mat, [(x + s * a, y, top), (x + s * a, y - d, low), (x + s * a, y, low)], (s, 0, 0))
            t = min(.0035, pitch * .16)
            self.poly('dark', [(x - a, y - .0016, top), (x + a, y - .0016, top), (x + a, y - .0016, top + t), (x - a, y - .0016, top + t)])
            self._edge('dark', [(x - a, y, low), (x + a, y, low), (x + a, y - d, low), (x - a, y - d, low)], (0, 0, -1))

    def rotor(self, c, r, axis='y', sign=-1, on=False, depth=.05, blades=7, mat='fanblade'):
        """Fan with twisted, rounded blades; a motion blur disc when it runs."""
        U, V, W = self._frame(axis)
        c, w = np.asarray(c, float), W * sign
        back = c - w * depth
        self.bore('abs', c - w * depth / 2, r, depth, axis, 32)
        self.disc('abs', back + w * .0005, r, axis, sign, 32)
        hub = r * .27
        self.lathe('abs', back, [(hub, 0), (hub, depth * .55), (hub * .94, depth * .68), (hub * .70, depth * .78), (0, depth * .82)], axis, 24, sign)
        if on:
            self.disc('fanblur', back + w * depth * .46, r * .985, axis, sign, 32, 'full')
            if self.mid:
                self.ring('em_teal', back + w * depth * .50, r * .285, r * .315, axis, sign, 28)
            return
        if self.lod:
            self.disc('fanoff', back + w * depth * .4, r * .985, axis, sign, 24, 'full')
            return
        nr, nc = 6, 4
        for b in range(blades):
            a0 = 2 * math.pi * b / blades
            G = []
            for i in range(nr + 1):
                t = i / nr
                rr = hub * .96 + (r * .965 - hub * .96) * t
                half = (.42 - .10 * t) * (7 / blades) * (1 - max(0, t - .86) * 2.4)
                sweep, tw = a0 + .34 * t ** 1.4, 1 - .52 * t
                row = []
                for j in range(nc + 1):
                    s = j / nc * 2 - 1
                    d = U * math.cos(sweep + s * half) + V * math.sin(sweep + s * half)
                    row.append(back + d * rr + w * (depth * .40 + s * depth * .30 * tw - (1 - s * s) * depth * .07))
                G.append(row)
            G = np.asarray(G)
            N = np.zeros_like(G)
            for i in range(nr + 1):
                for j in range(nc + 1):
                    e = np.cross(G[min(i + 1, nr), j] - G[max(i - 1, 0), j], G[i, min(j + 1, nc)] - G[i, max(j - 1, 0)])
                    e = unit(e)
                    N[i, j] = e if np.dot(e, w) > 0 else -e
            for i in range(nr):
                for j in range(nc):
                    q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                    p = [G[k] for k in q]
                    if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), w) < 0:
                        q = q[::-1]
                    self.poly(mat, [G[k] for k in q], normals=[N[k] for k in q])

    def guard(self, c, r, axis='y', rings=6, spokes=8, wire=.0022, mat='nickel', dome=.0, sign=-1):
        """Wire guard in front of a fan."""
        if self.lod == 2:
            return
        U, V, W = self._frame(axis)
        c, w = np.asarray(c, float), W * sign
        lift = lambda q: w * dome * (1 - q * q)  # noqa: E731
        for k in range(rings):
            q = .20 + .78 * k / (rings - 1)
            if self.lod == 0:
                self.torus(mat, c + lift(q), r * q, wire, axis, 40, 5)
            else:
                self.ring(mat, c + lift(q), r * q - wire, r * q + wire, axis, sign, 32)
        for k in range(spokes):
            a = 2 * math.pi * k / spokes + math.pi / spokes
            d = U * math.cos(a) + V * math.sin(a)
            self.tube(mat, [c + d * r * q + lift(q) - w * wire * 1.6 for q in (.17, .6, 1.0)], wire * 1.15, 5, 2)
        self.lathe('abs', c + lift(0) - w * .002, [(r * .20, 0), (r * .20, .004), (r * .17, .007), (0, .008)], axis, 22, sign)
