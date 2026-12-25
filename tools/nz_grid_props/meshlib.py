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
        for sz in (-1, 1):          # horizontal edges
            for sy in (-1, 1):
                q = [v(-ix, sy * hy, sz * iz), v(ix, sy * hy, sz * iz), v(ix, sy * iy, sz * hz), v(-ix, sy * iy, sz * hz)]
                self._edge(mat, q, (0, sy, sz))
            for sx in (-1, 1):
                q = [v(sx * hx, -iy, sz * iz), v(sx * hx, iy, sz * iz), v(sx * ix, iy, sz * hz), v(sx * ix, -iy, sz * hz)]
                self._edge(mat, q, (sx, 0, sz))
        for sx in (-1, 1):          # vertical edges + corners
            for sy in (-1, 1):
                q = [v(sx * hx, sy * iy, -iz), v(sx * ix, sy * hy, -iz), v(sx * ix, sy * hy, iz), v(sx * hx, sy * iy, iz)]
                self._edge(mat, q, (sx, sy, 0))
                for sz in (-1, 1):
                    self._edge(mat, [v(sx * hx, sy * iy, sz * iz), v(sx * ix, sy * hy, sz * iz), v(sx * ix, sy * iy, sz * hz)], (sx, sy, sz))

    def _edge(self, mat, pts, out):
        a, b, c = (np.asarray(p, float) for p in pts[:3])
        self.poly(mat, pts if np.dot(np.cross(b - a, c - a), out) > 0 else pts[::-1])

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
            uvs = [((u0 + u1) / 2 + math.cos(x) * (u1 - u0) / 2, (v0 + v1) / 2 - math.sin(x) * (v1 - v0) / 2) for x in ang]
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
