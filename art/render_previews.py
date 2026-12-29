"""Renders one preview sheet from nz_salon_props.blend: furniture, tools or fixtures."""
import bpy, bmesh, math, pathlib, sys
from mathutils import Vector
HERE = pathlib.Path(__file__).resolve().parent
which = sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_props.blend'))
sc = bpy.context.scene
roots = [o for o in sc.objects if o.type == 'EMPTY']
FIX = ('shelf', 'vac_', 'sign', 'box', 'uv_lamp', 'bowl', 'hair_', 'tip_tray', 'door', 'dryer', 'scale')
def kind(o):
    if o['flags'] in ('furniture', 'door'): return 'furniture'
    return 'fixtures' if any(k in o.name for k in FIX) else 'tools'
def size(o):
    m = next(c for c in o.children if c.name.endswith('_high')).data
    lo = Vector([min(v.co[i] for v in m.vertices) for i in range(3)]); hi = Vector([max(v.co[i] for v in m.vertices) for i in range(3)]); return lo, hi
gap = {'furniture': .35, 'fixtures': .16, 'tools': .05}[which]; width = {'furniture': 4.6, 'fixtures': 2.6, 'tools': .80}[which]
mine = sorted((o for o in roots if kind(o) == which), key=lambda o: -size(o)[1].z + size(o)[0].z)
for o in roots:
    for c in o.children: c.hide_render = not (o in mine and c.name.endswith('_high'))
rows, x = [[]], 0
for o in mine:
    lo, hi = size(o)
    if x + hi.x - lo.x > width: rows.append([]); x = 0
    rows[-1].append((o, lo, hi)); x += hi.x - lo.x + gap
y = 0
for row in rows:   # tall things at the back, each row clear of the one behind it
    w = sum(h.x - l.x for _, l, h in row) + gap * (len(row) - 1); x = -w / 2; tall = max(h.z - l.z for _, l, h in row); deep = max(h.y - l.y for _, l, h in row)
    y += tall * .75
    for o, lo, hi in row: o.location = (x - lo.x, y - lo.y, -lo.z); x += hi.x - lo.x + gap
    y += deep + gap
bpy.context.view_layer.update()
sc.render.engine = 'CYCLES'; sc.cycles.samples = 12; sc.cycles.use_denoising = True; sc.view_settings.view_transform = 'AgX'; sc.view_settings.look = 'AgX - Medium High Contrast'
def principled(nt): return next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
w = bpy.data.worlds.new('w'); sc.world = w; w.node_tree or setattr(w, 'use_nodes', True); bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.8, .86, .88, 1); bg.inputs[1].default_value = .7
for e, rot in ((3.2, (.75, .3, 2.7)), (1.0, (.9, -.5, 3.9))):
    s = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); s.data.energy = e; s.data.angle = .35; s.rotation_euler = rot; sc.collection.objects.link(s)
me = bpy.data.meshes.new('f'); bm = bmesh.new(); bmesh.ops.create_grid(bm, size=40); bm.to_mesh(me); bm.free(); F = bpy.data.objects.new('f', me); F.location.z = -.001; sc.collection.objects.link(F)
fm = bpy.data.materials.new('f'); fm.node_tree or setattr(fm, 'use_nodes', True); principled(fm.node_tree).inputs['Base Color'].default_value = (.42, .46, .47, 1); me.materials.append(fm)
nt = bpy.data.materials['nz_tint'].node_tree; b = principled(nt)   # a sample tint; the game picks one per variant
for l in list(b.inputs['Base Color'].links): nt.links.remove(l)
b.inputs['Base Color'].default_value = (.52, .10, .02, 1)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.type = 'ORTHO'
a = math.radians(38); f = Vector((0, -math.cos(a), -math.sin(a))); right, up = Vector((-1, 0, 0)), Vector((0, -math.sin(a), math.cos(a)))
pts = [o.location + Vector((p, q, r)) for row in rows for o, lo, hi in row for p in (lo.x, hi.x) for q in (lo.y, hi.y) for r in (lo.z, hi.z)]
us, vs = [p.dot(right) for p in pts], [p.dot(up) for p in pts]
W, H = (max(us) - min(us)) * 1.08, (max(vs) - min(vs)) * 1.10
c = right * (max(us) + min(us)) / 2 + up * (max(vs) + min(vs)) / 2
cam.location = c - f * 30; cam.rotation_euler = f.to_track_quat('-Z', 'Y').to_euler(); cam.data.ortho_scale = max(W, H)
k = 1200 / max(W, H); sc.render.resolution_x, sc.render.resolution_y = int(W * k), int(H * k)
sc.render.threads_mode = 'FIXED'; sc.render.threads = 2
sc.render.filepath = str(HERE / f'preview_{which}.png'); bpy.ops.render.render(write_still=True)
