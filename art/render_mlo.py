"""Renders the furnished salon: blender -b -P render_mlo.py -- street | inside | back | plan"""
import bpy, json, math, pathlib, sys
from mathutils import Vector
HERE = pathlib.Path(__file__).resolve().parent; view = sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend')); sc = bpy.context.scene; M = json.loads((HERE / 'mlo.json').read_text())
need = sorted({f['name'] + '_high' for f in M['furniture']})
with bpy.data.libraries.load(str(HERE / 'nz_salon_props.blend')) as (src, dst): dst.meshes = [n for n in need if n in src.meshes]
def put(n, x, y, z, w):
    o = bpy.data.objects.new(n, bpy.data.meshes[n + '_high']); o.location = (x, y, z); o.rotation_euler.z = math.radians(w); sc.collection.objects.link(o)
for f in M['furniture']: put(f['name'], f['x'], f['y'], f['z'], f['w'])
principled = lambda m: next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
sc.render.engine = 'CYCLES'; sc.cycles.samples = 9; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5; sc.view_settings.view_transform = 'AgX'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 1
w = bpy.data.worlds.new('w'); sc.world = w; w.node_tree or setattr(w, 'use_nodes', True); bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.62, .76, .9, 1); bg.inputs[1].default_value = .8
s = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); s.data.energy = 2.6; s.data.angle = .02; s.rotation_euler = (.85, 0, .5); sc.collection.objects.link(s)
for room, ls in M['lights'].items():
    for x, y, z, p, r in ls: l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'POINT')); l.data.energy = p * 22; l.data.color = (1, .92, .82); l.data.shadow_soft_size = .25; l.location = (x, y, z - .15); sc.collection.objects.link(l)
g = bpy.data.meshes.new('g'); g.from_pydata([(-40, -40, -.05), (40, -40, -.05), (40, 40, -.05), (-40, 40, -.05)], [], [(0, 1, 2, 3)]); go = bpy.data.objects.new('g', g); sc.collection.objects.link(go); gm = bpy.data.materials.new('g'); gm.node_tree or setattr(gm, 'use_nodes', True); principled(gm).inputs['Base Color'].default_value = (.12, .12, .125, 1); g.materials.append(gm)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .05
def aim(a, b, lens): cam.location = a; cam.rotation_euler = (Vector(b) - Vector(a)).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens
if view == 'street': aim((-5.5, -10.5, 2.4), (.2, 1, 1.9), 26)
elif view == 'inside': aim((.9, .6, 1.75), (-1.4, 9, 1.0), 17)
elif view == 'back': aim((-2.6, 12.2, 1.95), (1.2, 3, .8), 16)
else:
    for o in list(sc.objects):
        if o.name.startswith('nz_salon_ext'): o.hide_render = True
    import bmesh
    for o in sc.objects:   # lift the ceilings off
        if o.name in ('nz_salon_int_main_high', 'nz_salon_int_stock_high'):
            b = bmesh.new(); b.from_mesh(o.data); lim = 2.55 if 'main' in o.name else 2.4; bmesh.ops.delete(b, geom=[f for f in b.faces if min(v.co.z for v in f.verts) > lim], context='FACES'); b.to_mesh(o.data); b.free()
    aim((0, -3.5, 25), (0, 8.2, 0), 36)
sc.render.resolution_x, sc.render.resolution_y = (960, 540) if view != 'plan' else (800, 900); sc.render.filepath = str(HERE / f'preview_salon_{view}.png'); bpy.ops.render.render(write_still=True)
