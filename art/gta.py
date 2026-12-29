"""CodeWalker XML writers for drawables and collision."""
import bpy, bmesh
import numpy as np
uv_cell = None   # set by compile.py
# --- shaders: the parameter lists already used by the other nayzeee props ---
SPEC = [('HardAlphaBlend', (1,)), ('useTessellation', (0,)), ('wetnessMultiplier', (1,))]
NS = [('DiffuseSampler', ''), ('BumpSampler', '_n'), ('SpecSampler', '_s'), *SPEC, ('bumpiness', (.7,)), ('specMapIntMask', (1, 0, 0)), ('specularIntensityMult', (.35,)), ('specularFalloffMult', (60,)), ('specularFresnel', (.8,))]
ANIM = [('globalAnimUV1', (0, 1, 0)), ('globalAnimUV0', (1, 0, 0))]
SHADERS = {
    'normal_spec': (0, NS, True), 'normal_spec_alpha': (1, NS, True),
    'spec': (0, [('DiffuseSampler', ''), ('SpecSampler', '_s'), *SPEC, ('specMapIntMask', (1, 0, 0)), ('specularIntensityMult', (.3,)), ('specularFalloffMult', (60,)), ('specularFresnel', (.9,)), *ANIM], False),
    'emissive': (0, [('DiffuseSampler', ''), ('matMaterialColorScale', (1, 0, 0, 1)), ('HardAlphaBlend', (1,)), ('useTessellation', (0,)), ('emissiveMultiplier', (1,)), *ANIM], False),
}
SHADERS['emissivenight'] = (0, [p for p in SHADERS['emissive'][1] if p not in ANIM], False)   # only lit at night, and it has no moving-texture settings
GLOW = {'nz_screen': 1, 'nz_uv_timer': 1.5, 'nz_front_sign': 2, 'nz_front_glow': 3, 'nz_front_hair': 1.2, 'nz_front_nails': 1.2}   # everything else that glows: 4
f6 = lambda x: f'{x:.6f}'
v3 = lambda v: f'x="{f6(v[0])}" y="{f6(v[1])}" z="{f6(v[2])}"'

FLAT = ('nz_tint', 'nz_hair', 'nz_nail')   # one flat colour per variant, from the palette
def shader_of(mat):
    if mat in FLAT: return 'spec', 'nz_palette'
    if mat[:6] == 'nz_own': return 'spec', mat
    s = bpy.data.materials[mat]['shader'][:-4]
    return (s if s in SHADERS else 'emissive' if s.startswith('emissive') else s), mat

def shader_xml(mat):
    s, tex = shader_of(mat); bucket, params, _ = SHADERS[s]; o = ''
    for n, d in params:
        if mat == 'nz_nail' or mat[:6] == 'nz_own': d = {'SpecSampler': '!nz_gloss_s', 'specularIntensityMult': (.75,), 'specularFalloffMult': (240,)}.get(n, d)      # wet-look polish
        if isinstance(d, str): o += f'<Item name="{n}" type="Texture"><Name>{d[1:] if d[:1] == '!' else tex + d}</Name></Item>'
        else:
            if n == 'emissiveMultiplier': d = (GLOW.get(mat, 4),)
            v = (*d, 0, 0, 0)[:4]; o += f'<Item name="{n}" type="Vector" x="{v[0]:g}" y="{v[1]:g}" z="{v[2]:g}" w="{v[3]:g}"/>'
    return f'<Item><Name>{s}</Name><FileName>{s}.sps</FileName><RenderBucket value="{bucket}"/><Parameters>{o}</Parameters></Item>'

def read(obj):
    """Triangles of a mesh by material: { material: (vertices, indices) }."""
    me = obj.data.copy(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    uv = me.uv_layers[0]; me.calc_tangents(uvmap=uv.name); col = me.color_attributes[0].data; out = {}
    for p in me.polygons:
        name = obj.data.materials[p.material_index].name; seen, vs, ix = out.setdefault(name, ({}, [], []))
        for li in p.loop_indices:
            l = me.loops[li]; t = l.tangent; u = uv.data[li].uv; c = int(round(col[li].color_srgb[0] * 255)) if hasattr(col[li], 'color_srgb') else 255
            row = (*me.vertices[l.vertex_index].co, *l.normal, c, u[0], 1 - u[1], *t, l.bitangent_sign)
            k = tuple(round(x, 5) for x in row)
            if k not in seen: seen[k] = len(vs); vs.append(k)
            ix.append(seen[k])
    return {m: (np.array(vs), ix) for m, (_, vs, ix) in out.items()}

def model_xml(tag, data, mats, cell):
    o = ''; u, w = uv_cell(cell)
    for m, (vs, ix) in data.items():
        flat = m in FLAT; tan = SHADERS[shader_of(m)[0]][2]; lo, hi = vs[:, :3].min(0), vs[:, :3].max(0)
        rows = '\n'.join(' '.join(f6(x) for x in r[:6]) + f' {int(r[6])} {int(r[6])} {int(r[6])} 255 ' + (f'{f6(u)} {f6(w)}' if flat else f'{f6(r[7])} {f6(r[8])}') + (' ' + ' '.join(f6(x) for x in r[9:13]) if tan else '') for r in vs)
        o += (f'<Item><ShaderIndex value="{mats.index(m)}"/><BoundingBoxMin {v3(lo)} w="0"/><BoundingBoxMax {v3(hi)} w="0"/><VertexBuffer><Flags value="0"/><Layout type="GTAV1"><Position/><Normal/><Colour0/><TexCoord0/>{"<Tangent/>" if tan else ""}</Layout><Data>\n{rows}\n</Data></VertexBuffer>'
              f'<IndexBuffer><Data>{" ".join(map(str, ix))}</Data></IndexBuffer></Item>')
    return f'<DrawableModels{tag}><Item><RenderMask value="255"/><Flags value="0"/><HasSkin value="0"/><BoneIndex value="0"/><Unknown1 value="0"/><Geometries>{o}</Geometries></Item></DrawableModels{tag}>'

def common(lo, hi, margin, vol, mat):
    c, e = (lo + hi) / 2, hi - lo; i = [(e[1] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[1] ** 2) / 12]
    return (f'<BoxMin {v3(lo)}/><BoxMax {v3(hi)}/><BoxCenter {v3(c)}/><SphereCenter {v3(c)}/><SphereRadius value="{f6(np.linalg.norm(e / 2))}"/><Margin value="{f6(margin)}"/><Volume value="{vol:.9f}"/><Inertia {v3(i)}/>'
            f'<MaterialIndex value="{mat}"/><MaterialColourIndex value="0"/><ProceduralID value="0"/><RoomID value="0"/><PedDensity value="0"/><UnkFlags value="0"/><PolyFlags value="0"/><UnkType value="1"/>')
F1 = 'MAP_WEAPON, MAP_DYNAMIC, MAP_ANIMAL, MAP_COVER, MAP_VEHICLE'
F2 = 'VEHICLE_NOT_BVH, VEHICLE_BVH, PED, RAGDOLL, ANIMAL, ANIMAL_RAGDOLL, OBJECT, PLANT, PROJECTILE, EXPLOSION, FORKLIFT_FORKS, TEST_WEAPON, TEST_CAMERA, TEST_AI, TEST_SCRIPT, TEST_VEHICLE_WHEEL, GLASS'
def lights_xml(lights):
    """Downlights that only light interiors, on at all hours."""
    o = ''
    for x, y, z, power, reach, (r, g, b) in lights:
        o += (f'<Item><Position x="{x}" y="{y}" z="{z}"/><Colour r="{r}" g="{g}" b="{b}"/><Flashiness value="0"/><Intensity value="{power}"/><Flags value="1"/><BoneId value="0"/><Type>Point</Type><GroupId value="0"/><TimeFlags value="16777215"/>'
              f'<Falloff value="{reach}"/><FalloffExponent value="16"/><CullingPlaneNormal x="0" y="0" z="-1"/><CullingPlaneOffset value="0"/><Unknown45 value="0"/><Unknown46 value="0"/><VolumeIntensity value="0"/><VolumeSizeScale value="1"/><VolumeOuterColour r="255" g="255" b="255"/><LightHash value="0"/><VolumeOuterIntensity value="0"/><CoronaSize value="0"/><VolumeOuterExponent value="1"/>'
              f'<LightFadeDistance value="0"/><ShadowBlur value="0"/><ShadowFadeDistance value="0"/><SpecularFadeDistance value="0"/><VolumetricFadeDistance value="0"/><ShadowNearClip value="0.01"/><CoronaIntensity value="0"/><CoronaZBias value="0.1"/><Direction x="0" y="0" z="-1"/><Tangent x="1" y="0" z="0"/><ConeInnerAngle value="0"/><ConeOuterAngle value="0"/><Extent x="1" y="1" z="1"/><ProjectedTextureHash/></Item>')
    return f'<Lights>{o}</Lights>' if o else ''

def drawable_xml(n, lods, mats, cell, boxes, far, lights=()):
    allv = np.concatenate([v[:, :3] for v, _ in lods['High'].values()]); lo, hi = allv.min(0), allv.max(0); ctr = (lo + hi) / 2; rad = np.linalg.norm(allv - ctr, axis=1).max(); k = len(lods) > 1
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n<Drawable><Name>{n}</Name><BoundingSphereCenter {v3(ctr)}/><BoundingSphereRadius value="{f6(rad)}"/><BoundingBoxMin {v3(lo)}/><BoundingBoxMax {v3(hi)}/>'
        f'<LodDistHigh value="{max(6, far * .3) if k else far:g}"/><LodDistMed value="{max(12, far * .6) if k else far:g}"/><LodDistLow value="{far:g}"/><LodDistVlow value="{far:g}"/><FlagsHigh value="1"/><FlagsMed value="{int(k)}"/><FlagsLow value="{int(k)}"/><FlagsVlow value="0"/>'
        f'<ShaderGroup><Shaders>{"".join(map(shader_xml, mats))}</Shaders></ShaderGroup>' + ''.join(model_xml(t, l, mats, cell) for t, l in lods.items()) + bounds_xml(boxes) + lights_xml(lights) + '</Drawable>'), (lo, hi, ctr, rad)

def bounds_xml(boxes):
    if not len(boxes): return ''
    if isinstance(boxes, tuple): return f'<Bounds type="Box">{common(*boxes, .0075, np.prod(boxes[1] - boxes[0]), 112)}</Bounds>'   # one swinging leaf
    kids = ''.join(f'<Item type="Box">{common(a, b, min(.04, (b - a).min() / 8), np.prod(b - a), 88)}<CompositeTransform>\n1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 0 1\n</CompositeTransform><CompositeFlags1>{F1}</CompositeFlags1><CompositeFlags2>{F2}</CompositeFlags2></Item>' for a, b in boxes)
    lo, hi = np.min([b[0] for b in boxes], 0), np.max([b[1] for b in boxes], 0)
    return f'<Bounds type="Composite">{common(lo, hi, 0, sum(np.prod(b - a) for a, b in boxes), 0)}<Children>{kids}</Children></Bounds>'

