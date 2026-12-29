"""Renders the furnished salon: blender -b -P render_mlo.py -- street | inside | front | lounge | booth | styling | nails | colour | wash | suite | stock | plan"""
import bpy, json, math, pathlib, sys
from mathutils import Vector
HERE = pathlib.Path(__file__).resolve().parent; view = sys.argv[-1]
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend')); sc = bpy.context.scene; M = json.loads((HERE / 'mlo.json').read_text())
need = sorted({f['name'] + '_high' for f in M['furniture'] if f['name'].startswith('nz_')})
with bpy.data.libraries.load(str(HERE / 'nz_salon_props.blend')) as (src, dst): dst.meshes = [n for n in need if n in src.meshes]
def put(n, x, y, z, w):
    o = bpy.data.objects.new(n, bpy.data.meshes[n + '_high']); o.location = (x, y, z); o.rotation_euler.z = math.radians(w); sc.collection.objects.link(o)
# The game's own props are not in these files: plain blocks of about the right size stand in for them
blk = bpy.data.materials.new('stand-in'); blk.node_tree or setattr(blk, 'use_nodes', True)
def block(f):
    w, d, h = M['sizes'].get(f['name'], (.09, .09, .16) if 'prod' in f['name'] or 'bottle' in f['name'] else (.16, .16, .14)); a = math.radians(f['w'])
    seat = any(k in f['name'] for k in ('chair', 'couch')); parts = [((0, 0, h * .25), (w, d, h * .5)), ((0, d * .42, h * .72), (w, d * .16, h * .56))] if seat else [((0, 0, h / 2), (w, d, h))]
    if 'bed' in f['name']: parts.append(((0, d * .38, h + .05), (w * .6, d * .16, .1)))
    for (x, y, z), size in parts:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(f['x'] + x * math.cos(a) - y * math.sin(a), f['y'] + x * math.sin(a) + y * math.cos(a), f['z'] + z), rotation=(0, 0, a)); o = bpy.context.object; o.scale = size; o.data.materials.append(blk)
        m = o.modifiers.new('b', 'BEVEL'); m.width = min(size) * .15; m.segments = 3
for f in M['furniture']: put(f['name'], f['x'], f['y'], f['z'], f['w']) if f['name'].startswith('nz_') else block(f)
principled = lambda m: next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
principled(blk).inputs['Base Color'].default_value = (.30, .33, .35, 1)
sc.render.engine = 'CYCLES'; sc.cycles.samples = 9; sc.cycles.use_denoising = True; sc.cycles.max_bounces = 5; sc.view_settings.view_transform = 'AgX'; sc.render.threads_mode = 'FIXED'; sc.render.threads = 1
w = bpy.data.worlds.new('w'); sc.world = w; w.node_tree or setattr(w, 'use_nodes', True); bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.62, .76, .9, 1); bg.inputs[1].default_value = .8
s = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); s.data.energy = 2.6; s.data.angle = .02; s.rotation_euler = (.85, 0, .5); sc.collection.objects.link(s)
for room, ls in M['lights'].items():
    for x, y, z, p, r, col in ls: l = bpy.data.objects.new('l', bpy.data.lights.new('l', 'POINT')); l.data.energy = p * 12; l.data.color = [c / 255 for c in col]; l.data.shadow_soft_size = .25; l.location = (x, y, z - .15); sc.collection.objects.link(l)
g = bpy.data.meshes.new('g'); g.from_pydata([(-40, -40, -.01), (40, -40, -.01), (40, 0, -.01), (-40, 0, -.01)], [], [(0, 1, 2, 3)]); go = bpy.data.objects.new('g', g); sc.collection.objects.link(go); gm = bpy.data.materials.new('g'); gm.node_tree or setattr(gm, 'use_nodes', True); principled(gm).inputs['Base Color'].default_value = (.12, .12, .125, 1); g.materials.append(gm)
cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera = cam; cam.data.clip_start = .05
def aim(a, b, lens): cam.location = a; cam.rotation_euler = (Vector(b) - Vector(a)).to_track_quat('-Z', 'Y').to_euler(); cam.data.lens = lens
SHOTS = {'street': ((-6.5, -8.5, 1.9), (.4, 2, 1.8), 24), 'inside': ((-1.6, .7, 1.75), (1.6, 9, 1.35), 15), 'styling': ((-2.1, 6.9, 1.7), (4.9, 10.6, 1.3), 17), 'nails': ((4.2, 13.6, 1.8), (-2.4, 8.4, 1.1), 17),
         'colour': ((1.2, 9.6, 1.75), (.9, 14.2, 1.3), 17), 'wash': ((2.6, 14.6, 1.8), (2.7, 18.9, 1.1), 15), 'suite': ((.2, 15.9, 1.75), (-3.2, 18.2, .8), 15), 'front': ((1.4, 4.6, 1.8), (-5.4, 2.2, 1.2), 16), 'lounge': ((-1.6, 3.9, 1.8), (5.6, 1.6, .9), 16), 'booth': ((.9, 9.0, 1.7), (4.4, 5.9, 1.2), 17), 'stock': ((5.0, 14.7, 1.75), (8.6, 18.4, .9), 16)}
if view in SHOTS: aim(*SHOTS[view])
else:
    import bmesh
    for o in list(sc.objects):   # lift the ceilings off
        if o.name.startswith('nz_salon_int_') and o.type == 'MESH':
            b = bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b, geom=[f for f in b.faces if min(v.co.z for v in f.verts) > 2.55], context='FACES'); b.to_mesh(o.data); b.free()
    aim((1.9, 1.0, 27), (1.9, 9.6, 0), 40)
sc.render.resolution_x, sc.render.resolution_y = (960, 540) if view != 'plan' else (760, 900); sc.render.filepath = str(HERE / f'preview_salon_{view}.png'); bpy.ops.render.render(write_still=True)
