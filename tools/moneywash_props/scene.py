import json, math, sys
import numpy as np
sys.path.insert(0,'.')
R='/home/user/Scripts/nayzeee-moneywash/'
import subprocess
lua='''dofile('tests/fake.lua') for _, f in ipairs({'config/config.lua','config/ops.lua','shared/utils.lua','shared/catalog.lua'}) do assert(loadfile(f))() end print(json.encode({seats=Catalog.Seats, table=Catalog.Table, laptop={at=Catalog.Laptop.at}, fans=Catalog.Fans}))'''
C=json.loads(subprocess.run(['lua5.4','-e',lua],cwd=R,capture_output=True,text=True,check=True).stdout)
def load(n): return json.load(open(f'out/preview/nzmw_{n}.json'))
def scene(name, parts):
    allg=[]; mn=np.full(3,9.); mx=-mn
    for n,(x,y,z),h in parts:
        d=load(n); a=math.radians(h); M=np.array([[math.cos(a),-math.sin(a),0],[math.sin(a),math.cos(a),0],[0,0,1]])
        for g in d['lods'][0]:
            g=dict(g); p=np.array(g['p']).reshape(-1,3)@M.T+np.array((x,y,z)); g['p']=p.ravel().tolist(); g['n']=(np.array(g['n']).reshape(-1,3)@M.T).ravel().tolist()
            t=np.array(g['t']).reshape(-1,4); t[:,:3]=t[:,:3]@M.T; g['t']=t.ravel().tolist(); allg.append(g); mn=np.minimum(mn,p.min(0)); mx=np.maximum(mx,p.max(0))
    json.dump(dict(name=name,min=mn.tolist(),max=mx.tolist(),lods=[allg]*3),open(f'out/preview/zz_{name}.json','w'))
def repair(k, off):
    s=C['seats']['washer_'+k]; c,m=s['cover'],s['motor']; P=[(f'washer_{k}',(0,0,0),0),(f'washer_{k}_drum',s['drum'][:3],0)]
    x,z=c[3]/2-.035,c[4]/2-.035
    if off: P+=[(f'washer_{k}_cover',(c[0]-(c[3]+.22),c[1]+.10,c[2]-.10),-14),('motor',(m[0],m[1],m[2]),0),('motor_worn',(m[0]-.46,m[1]+.44,.12),0)]+[('bolt',(m[0]+q,m[1]+.10,m[2]-.135),0) for q in (.115,-.115)]
    else: P+=[(f'washer_{k}_cover',c[:3],0)]+[('screw',(a*x,c[1]+.018,c[2]+b*z),0) for a in(1,-1) for b in (1,-1)]
    scene(f'repair_{k}_{"off" if off else "on"}',P)
for k in ('mk1','mk2','ind'):
    for o in (0,1): repair(k,o)
s=C['seats']['washer_mk1']['drum'][:3]
scene('stack',[q for i in range(4) for q in (lambda x,z:[('washer_mk1',(x,0,z),0),('washer_mk1_drum_cash',(x+s[0],s[1],z+s[2]),0),('washer_mk1_led_run',(x,0,z),0),('washer_mk1_cover',(x,.352,z+.53),0)])((i%2)*.72,(i//2)*1.02)])
T=C['table']; scene('counting',[('table_pack',(0,0,0),0),('counter',T['counter'],0)]+[('bundle',b,0) for b in T['bundles']]+[('bundle',T['feed'],0),('bundle',T['out'],0),('screw',T['key'],0)])
f=C['fans']; scene('cooler',[('cooler_industrial_on',(0,0,0),0)]+[('fan_rotor',q,0) for q in f])
scene('rack',[('storage_rack',(0,0,0),0),('storage_rack_cash_4',(0,0,0),0)]); scene('cage',[('storage_cage',(0,0,0),0),('storage_cage_cash_4',(0,0,0),0)])
