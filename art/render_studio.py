"""Studio shots of the real prop models, for the prop sheet.
    python render_studio.py <out folder> <scale> <samples> <part> <of> [name ...]
The shapes and textures are what the game gets. The lighting and the way light
bends through glass are Blender's, which the game only approximates."""
import bpy, math, sys, json, pathlib
from mathutils import Vector, Matrix
HERE = pathlib.Path(__file__).resolve().parent; OUT, SC, SAMP, PART, OF, *ONLY = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
SC, SAMP, PART, OF = float(SC), int(SAMP), int(PART), int(OF)
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_props.blend')); sc = bpy.context.scene; pal = json.loads((HERE / 'palettes.json').read_text())
roots = {o.name[9:]: o for o in sc.objects if o.type == 'EMPTY'}
for o in sc.objects: o.hide_render = True
B = lambda m: next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
lin = lambda c: tuple((v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for v in (x / 255 for x in c)) + (1,)
def setup(name, colour=None, smudge=0, **kw):
    m = bpy.data.materials.get('nz_' + name)
    if not m: return
    b = B(m); nt = m.node_tree
    if colour:
        for l in list(b.inputs['Base Color'].links): nt.links.remove(l)
        b.inputs['Base Color'].default_value = (*colour, 1)
    for k, v in kw.items(): b.inputs[k.replace('_', ' ')].default_value = v
    if smudge:      # handling marks: roughness that wanders a little
        n, r, c = nt.nodes.new('ShaderNodeTexNoise'), nt.nodes.new('ShaderNodeMapRange'), nt.nodes.new('ShaderNodeTexCoord'); n.inputs['Scale'].default_value = 160; n.inputs['Detail'].default_value = 6; nt.links.new(c.outputs['Object'], n.inputs['Vector']); nt.links.new(n.outputs[0], r.inputs['Value']); q = b.inputs['Roughness'].default_value; r.inputs['From Min'].default_value, r.inputs['From Max'].default_value, r.inputs['To Min'].default_value, r.inputs['To Max'].default_value = .4, .7, q, q + smudge; nt.links.new(r.outputs[0], b.inputs['Roughness'])
def lit_through(name):
    """Lets light reach what is inside: without this everything in a bottle sits in its own shadow."""
    nt = bpy.data.materials['nz_' + name].node_tree; out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'); src = out.inputs['Surface'].links[0].from_socket
    lp, tr, mx = nt.nodes.new('ShaderNodeLightPath'), nt.nodes.new('ShaderNodeBsdfTransparent'), nt.nodes.new('ShaderNodeMixShader'); tr.inputs['Color'].default_value = (.93, .92, .90, 1); mt = nt.nodes.new('ShaderNodeMath'); mt.operation = 'MAXIMUM'
    nt.links.new(lp.outputs['Is Shadow Ray'], mt.inputs[0]); nt.links.new(lp.outputs['Is Diffuse Ray'], mt.inputs[1]); nt.links.new(mt.outputs[0], mx.inputs['Fac']); nt.links.new(src, mx.inputs[1]); nt.links.new(tr.outputs[0], mx.inputs[2]); nt.links.new(mx.outputs[0], out.inputs['Surface'])
clear = dict(Transmission_Weight=1.0, Alpha=1.0, IOR=1.5)
setup('glass', (1, 1, 1), .06, Roughness=.0, **clear); setup('acrylic', (.985, .99, .99), .05, Roughness=.02, **{**clear, 'IOR': 1.45})
setup('frost', (.97, .95, .91), 0, Roughness=.24, Transmission_Weight=.96, Alpha=1.0, IOR=1.30, Coat_Weight=.25, Coat_Roughness=.25)
for n in ('glass', 'acrylic', 'frost'): lit_through(n)
B(bpy.data.materials['nz_uv_glow']).inputs['Emission Strength'].default_value = 110
for n, s in (('steel', .10), ('chrome', .07), ('alu', .08), ('gunmetal', .10), ('gold', .06)): setup(n, None, s)
setup('gloss_dark', None, .06, Coat_Weight=.6); setup('dye_cream', None, 0, Subsurface_Weight=.25, Subsurface_Scale=.004, Coat_Weight=.5, Coat_Roughness=.12); setup('tip_nat', None, 0, Transmission_Weight=.35, Coat_Weight=.6, Coat_Roughness=.06)
for n in ('sil_rose', 'sil_terracotta', 'sil_olive', 'soft_espresso', 'soft_cream'): setup(n, None, .08, Sheen_Weight=.10, Sheen_Roughness=.5)
setup('tape', None, .10, Roughness=.20, Coat_Weight=.4)
def tint(rgb, base='nz_tint'):
    m = bpy.data.materials[base].copy(); b = B(m)
    for l in list(b.inputs['Base Color'].links): m.node_tree.links.remove(l)
    b.inputs['Base Color'].default_value = lin(rgb); hair = base == 'nz_hair'; b.inputs['Roughness'].default_value = .34 if hair else .16; b.inputs['Coat Weight'].default_value = .15 if hair else .5; b.inputs['Coat Roughness'].default_value = .08
    if hair: b.inputs['Anisotropic'].default_value = .7
    return m
sc.render.engine = 'CYCLES'; cy = sc.cycles; cy.samples = SAMP; cy.use_denoising = True; cy.max_bounces = 14; cy.transmission_bounces = 12; cy.transparent_max_bounces = 12; cy.caustics_reflective = cy.caustics_refractive = False; cy.film_transparent_glass = False
sc.render.film_transparent = True; sc.view_settings.view_transform = 'Khronos PBR Neutral'; sc.view_settings.look = 'None'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 1
w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (1, .95, .89, 1); bg.inputs[1].default_value = .55
lp, b2, mx = w.node_tree.nodes.new('ShaderNodeLightPath'), w.node_tree.nodes.new('ShaderNodeBackground'), w.node_tree.nodes.new('ShaderNodeMixShader'); b2.inputs[0].default_value = lin((244, 237, 228)); w.node_tree.links.new(lp.outputs['Is Transmission Ray'], mx.inputs['Fac']); w.node_tree.links.new(bg.outputs[0], mx.inputs[1]); w.node_tree.links.new(b2.outputs[0], mx.inputs[2]); w.node_tree.links.new(mx.outputs[0], next(n for n in w.node_tree.nodes if n.type == 'OUTPUT_WORLD').inputs['Surface'])      # through glass you see the card
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 110; cam.data.clip_start = .01; cam.data.clip_end = 100
fl = bpy.data.meshes.new('f'); fl.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)]); floor = bpy.data.objects.new('f', fl); sc.collection.objects.link(floor); floor.is_shadow_catcher = True
fm = bpy.data.materials.new('f'); fm.use_nodes = True; B(fm).inputs['Base Color'].default_value = (.86, .78, .68, 1); fl.materials.append(fm)
def area(at, to, sx, sy, power, col):
    l = bpy.data.lights.new('a', 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y, l.energy, l.color = sx, sy, power, col; o = bpy.data.objects.new('a', l); o.location = at; o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o); return o
def shot(file, items, W, H, el=10, gap=0, lay=None, az=0, fill=.86, pitch=0):
    """items: (prop, colour). lay: degrees of turn for tools lying on the table; otherwise things stand."""
    if ONLY and file not in ONLY: return
    obs, x = [], 0
    for name, rgb in items:
        src = next(c for c in roots[name].children if c.name.endswith('_high')); me = src.data.copy()
        if rgb:
            for i, m in enumerate(me.materials):
                if m.name in ('nz_tint', 'nz_hair'): me.materials[i] = tint(rgb, m.name)
        else:
            for i, m in enumerate(me.materials):
                if m.name == 'nz_tint': me.materials[i] = tint((246, 243, 238))
        o = bpy.data.objects.new('p', me); sc.collection.objects.link(o); R = Matrix.Rotation(math.radians(lay), 4, 'Z') @ Matrix.Rotation(math.radians(90 - pitch), 4, 'X') if lay is not None else Matrix.Rotation(math.radians(az), 4, 'Z')
        q = [R @ v.co for v in me.vertices]; lo = [min(p[k] for p in q) for k in range(3)]; hi = [max(p[k] for p in q) for k in range(3)]
        o.matrix_world = Matrix.Translation((x - hi[0], -(lo[1] + hi[1]) / 2, -lo[2])) @ R; x -= hi[0] - lo[0] + gap; obs.append(o)      # the camera looks from +Y, so left to right runs towards -X
    bpy.context.view_layer.update(); pts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]; c = Vector([(min(p[k] for p in pts) + max(p[k] for p in pts)) / 2 for k in range(3)]); rad = max((p - c).length for p in pts)
    a = math.radians(el); back = Vector((0, math.cos(a), math.sin(a))); cam.rotation_euler = (-back).to_track_quat('-Z', 'Y').to_euler(); M = cam.rotation_euler.to_matrix(); rt, up = M.col[0], M.col[1]
    sc.render.resolution_x, sc.render.resolution_y = int(W * SC), int(H * SC); tw = 36 / cam.data.lens / 2; th = tw * H / W
    if H > W: tw, th = tw * W / H, tw
    d, mid = rad * 6, c
    for _ in range(12):       # back off until it fills the frame, keeping it centred
        e = mid + back * d; u = [((p - e).dot(rt) / -(p - e).dot(back), (p - e).dot(up) / -(p - e).dot(back)) for p in pts]; lu, hu, lv, hv = min(q[0] for q in u), max(q[0] for q in u), min(q[1] for q in u), max(q[1] for q in u)
        mid = mid + rt * (lu + hu) / 2 * d + up * (lv + hv) / 2 * d; d *= max((hu - lu) / 2 / tw, (hv - lv) / 2 / th) / fill
    cam.location = mid + back * d; r = max(rad, .02); size = min(r, .16) if len(items) > 1 else r; L = []
    wide = r * 1.3 if len(items) > 1 else r * 2.2; P = 34
    L.append(area(c + Vector((0, size * 1.0, size * 4.2)), c, wide * 2, size * 3.2, P * wide * size * 1.5, (1, .965, .92)))                    # overhead diffuser
    L.append(area(c + back * size * 5 + rt * -(wide * 1.2) + Vector((0, 0, size * 2.4)), c, size * 2.2, size * 3.2, P * .55 * size * wide, (1, .95, .90)))      # front left
    for s in (-1, 1): L.append(area(c + rt * s * (rad + size * 2.6) - Vector((0, back.y, 0)) * size * 2.4 + Vector((0, 0, size * 1.4)), c, size * .8, size * 3.6, P * .75 * size * size, (1, .80, .60)))      # warm rims
    sc.render.filepath = f'{OUT}/{file}.png'; bpy.ops.render.render(write_still=True); print('SHOT', file)
    for o in obs + L: bpy.data.objects.remove(o)
H = pal['hair']; polish, dyes = pal['polish'], pal['dye']
J = [('dyes', [('dye_5', c) for c in dyes], 1680, 300, dict(el=9, gap=.020)), ('polishes', [('polish', c) for c in polish], 1680, 270, dict(el=11, gap=.017)),
     ('levels', [(f'dye_{k}', dyes[2]) for k in range(5, -1, -1)], 660, 250, dict(el=9, gap=.018)), ('hairs', [('hair_floor', H[i]) for i in (5, 3, 2, 0)], 660, 250, dict(el=58, gap=.012, fill=.94)), ('box', [('box', None)], 320, 250, dict(el=26, az=-24)),
     ('tip_tray', [('tip_tray', None)], 220, 250, dict(el=56, az=172)), ('uv_lamp', [('uv_lamp', None)], 220, 250, dict(el=14, az=158)), ('bowl', [('bowl', None)], 220, 250, dict(el=38, az=24))]
for n, t, c in (('efile', 22, None), ('glue', 20, None), ('nail_clipper', 18, None), ('polish_brush', 24, polish[0]), ('nail_file', 20, None), ('scissors', 20, None), ('thinning_shears', 20, None), ('sprayer', 14, None), ('whisk', 24, None), ('tint_brush', 22, dyes[2]), ('vac_body', 0, None)): J.append((n, [(n, c)], 220, 250, dict(el=66, lay=t, fill=.9, pitch=38 if n == 'sprayer' else 0) if n != 'vac_body' else dict(el=16, az=-58)))
for i, (f, it, W, Hh, k) in enumerate(J):
    if i % OF == PART: shot(f, it, W, Hh, **k)
