"""The finished nails people wear: curved, thin-edged press-on nails.

Origin: the middle of the cuticle, on the skin. X runs along the finger to the
tip, Y out of the back of the finger, Z across it. Those are the axes of GTA's own
fingertip bones (Finger?2), so a nail attached to one needs no guesswork:
Y is mirrored on the right hand, which client/nails.lua takes care of.

    nz_salon_set_<width><length><shape>_<colour>    polish, one model per colour
    nz_salon_art_<width><shape>_<design>            nail art, laid over a medium set
    nz_salon_own_<set><nail><shape>                 a player's own design: medium length, four sets, nail 0-9
"""
from kit import *
WIDTH = {'t': .0074, 'm': .0058, 's': .0048}       # half widths: thumb, three middle fingers, little finger
LENGTH = (.012, .017, .022)                        # Config.Nails.lengths
def outline(shape, t):
    """Half width along the nail, 1 = full. Follows shared/logic.lua, with smooth curves."""
    k = lambda a: max(0.0, (t - a) / (1 - a))
    return [1 - .10 * k(.93) ** 2 - .02 * k(.3), math.sqrt(max(0, 1 - .985 * k(.60) ** 2.1)), max(.0, 1 - k(.26) ** 1.9) ** .72 * .97 + .03 * (1 - k(.9)), 1 - .52 * k(.30) ** 1.12, max(0, 1 - k(.14) ** 1.22) * .985 + .015][shape]
def plate(mat, hw, L, shape, lift=0.0, skin=False):
    """lift raises the surface a hair; skin leaves only that surface, for the art."""
    T = np.array([0, .045, .095, .16, .26, .38, .50, .61, .71, .80, .87, .925, .965, .99, 1]); C = np.sin(np.linspace(-pi / 2, pi / 2, 11)) * .55 + np.linspace(-1, 1, 11) * .45; R = hw / math.sin(math.radians(50))
    w = np.array([outline(shape, q) for q in T]) * hw
    def at(i, s, d):
        t = T[i]; x = t * L; a = math.asin(min(.999, abs(w[i] * s) / R)) * (1 if s >= 0 else -1); bend = -.06 * L * t ** 2.2      # a gentle arch from cuticle to tip
        x += .0034 * (1 - math.sqrt(1 - .95 * s * s)) * max(0, 1 - t / .42)                                              # the cuticle is round
        r = R + d; return (x, r * math.cos(a) - R + bend, r * math.sin(a))
    edge = lambda i: .00032 + .00030 * min(1, T[i] * 1.4)                         # thinnest at the cuticle, so it blends into the finger
    bm = bmesh.new(); top = [[bm.verts.new(at(i, s, edge(i) * (1 - .55 * abs(s) ** 6) * (.30 if i == 0 else 1) + lift)) for s in C] for i in range(len(T))]
    # Wound the same way everywhere. Judging each face by its own normal goes wrong at the steep cuticle corners.
    def quad(a, b, c, d, up): bm.faces.new((d, c, b, a) if up else (a, b, c, d))
    for i in range(len(T) - 1):
        for j in range(len(C) - 1): quad(top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1], True)
    if not skin:
        low = [[bm.verts.new(at(i, s, -.00012)) for s in C] for i in range(len(T))]
        for i in range(len(T) - 1):
            for j in range(len(C) - 1): quad(low[i][j], low[i + 1][j], low[i + 1][j + 1], low[i][j + 1], False)
        rim = lambda: [(i, 0) for i in range(len(T))] + [(len(T) - 1, j) for j in range(1, len(C))] + [(i, len(C) - 1) for i in range(len(T) - 2, -1, -1)] + [(0, j) for j in range(len(C) - 2, 0, -1)]
        E = rim()
        for (i, j), (k, l) in zip(E, E[1:] + E[:1]):
            bm.faces.new((top[i][j], top[k][l], low[k][l], low[i][j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)          # it is closed, so outwards is certain
        if bm.calc_volume(signed=True) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.normal_update()
    n = (len(T) - 1) * (len(C) - 1); assert all(f.normal.y > 0 for f in list(bm.faces)[:n] if f.calc_area() > 1e-10), 'the nail folds over itself'
    add(bm, mat)
def register(prop, PROPS):
    known = set(PROPS)
    for w, hw in WIDTH.items():
        for k in range(5):
            for n, L in enumerate(LENGTH): prop(f'set_{w}{n + 1}{k + 1}', 12, None)(lambda hw=hw, L=L, k=k: plate('nail', hw, L, k))
            for d in DESIGNS: prop(f'art_{w}{k + 1}_{d}', 12, None)(lambda hw=hw, k=k, d=d: plate('art_' + d, hw, LENGTH[1], k, .00010, True))
    for s in range(1, 5):
        for i in range(10):
            for k in range(5): prop(f'own_{s}{i}{k + 1}', 12, None)(lambda s=s, hw=WIDTH['tmmms'[i % 5]], k=k: plate(f'own{s}', hw, LENGTH[1], k))
    for n in set(PROPS) - known: PROPS[n].update(dict='nz_salon_tex_n', single=True)
