// Headless preview: node render.mjs <build folder> <out folder> [filter] [--icons] [--size 640]
// Needs `three` and `playwright` resolvable (npm i three playwright).
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module';
const [build, out, filter = ''] = process.argv.slice(2).filter(a => !a.startsWith('--')); const icons = process.argv.includes('--icons');
const req = createRequire(path.join(process.env.NODE_ROOT || process.cwd(), 'x.js')); const { chromium } = req('playwright');
const three = path.dirname(req.resolve('three')).replace(/build$/, '');
const html = `<!doctype html><body style="margin:0;background:transparent"><script type="importmap">{"imports":{"three":"/three/build/three.module.js"}}</script><script type="module">
import * as T from 'three'; import { RoomEnvironment } from '/three/examples/jsm/environments/RoomEnvironment.js';
const S=640, r=new T.WebGLRenderer({antialias:true,alpha:true,preserveDrawingBuffer:true}); r.setSize(S,S); r.toneMapping=T.ACESFilmicToneMapping; r.toneMappingExposure=1.15; document.body.append(r.domElement);
const env=new T.PMREMGenerator(r).fromScene(new RoomEnvironment(),.04).texture, tl=new T.TextureLoader(), cache={};
const tex=(n,srgb)=>cache[n]??=new Promise(res=>tl.load('/build/png/nzg_'+n+'.png',t=>{t.colorSpace=srgb?T.SRGBColorSpace:T.NoColorSpace;t.flipY=false;t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=8;res(t)},undefined,()=>res(null)));
const mats={}; async function mat(g){ if(mats[g.mat])return mats[g.mat]; const map=await tex(g.tex+'_d',true); const al=/glass$|^dust$|^fluid$|s_atlas/.test(g.mat); if(g.em) return mats[g.mat]=new T.MeshBasicMaterial({map,toneMapped:false,transparent:al,depthWrite:!al});
 const nm=await tex(g.tex+'_n'), sp=await tex(g.tex+'_s'); const m=new T.MeshStandardMaterial({map,normalMap:nm,normalScale:new T.Vector2(.6,-.6),transparent:al,depthWrite:!al,metalness:/nickel|steel|alu|copper|gold|charcoal|fins/.test(g.mat)?.75:.1,roughness:1});
 m.onBeforeCompile=s=>{s.uniforms.sp={value:sp};s.fragmentShader='uniform sampler2D sp;\\n'+s.fragmentShader.replace('#include <roughnessmap_fragment>','float roughnessFactor=1.0-0.75*texture2D(sp,vMapUv).r;')}; return mats[g.mat]=m; }
window.render=async(name,view,lod,bg)=>{ const d=await(await fetch('/build/preview/'+name+'.json')).json(); const sc=new T.Scene(); sc.environment=env; if(bg) sc.background=new T.Color(bg);
 const grp=new T.Group(); const all=[...d.lods[lod]]; if(/shell/.test(name)&&!/_lights/.test(name)&&view!=='dark'){ const l=await(await fetch('/build/preview/'+name+'_lights.json')).json(); all.push(...l.lods[0]); } for(const g of all){ const b=new T.BufferGeometry(); b.setAttribute('position',new T.Float32BufferAttribute(g.p,3)); b.setAttribute('normal',new T.Float32BufferAttribute(g.n,3)); b.setAttribute('uv',new T.Float32BufferAttribute(g.uv,2)); b.setAttribute('tangent',new T.Float32BufferAttribute(g.t,4)); b.setIndex(g.i); grp.add(new T.Mesh(b,await mat(g))); }
 sc.add(grp); const box=new T.Box3(new T.Vector3(...d.min),new T.Vector3(...d.max)), c=box.getCenter(new T.Vector3()), R=box.getSize(new T.Vector3()).length()/2;
 const k=new T.DirectionalLight(0xffffff,2.4); k.position.set(c.x-1,c.y-1.6,c.z+2.4); k.target=grp; sc.add(k); const f=new T.DirectionalLight(0xbfe8ff,.9); f.position.set(2,-1,.6); sc.add(f);
 const cam=new T.PerspectiveCamera(26,1,.001,200); cam.up.set(0,0,1); const V={iso:[-.62,-.95,.55],right:[.8,-.8,.5],back:[.6,1,.5],top:[0,-.35,1],front:[0,-1,.12],inside:[-.9,-.8,.1]}[view]||[1,1,1]; const v=new T.Vector3(...V).normalize();
 if(view==='inside'){ const X=d.max[0]-1,Y=d.max[1]-1; cam.fov=72; cam.updateProjectionMatrix(); cam.position.set(-X*.88,-Y*.80,Math.min(2.4,d.max[2]*.4)); cam.lookAt(X*.55,Y*.55,d.max[2]*.28); sc.environmentIntensity=.55;} else if(view==='booth'){ const X=d.max[0]-1,Y=d.max[1]-1; cam.fov=66; cam.updateProjectionMatrix(); cam.position.set(X*.1,Y*.35,1.9); cam.lookAt(X*.85,-Y*.75,1.2); sc.environmentIntensity=.55;} else if(view==='rear'){ const X=d.max[0]-1,Y=d.max[1]-1; cam.fov=72; cam.updateProjectionMatrix(); cam.position.set(X*.75,Y*.2,2.2); cam.lookAt(-X*.7,Y*.6,d.max[2]*.25); sc.environmentIntensity=.55;} else { cam.position.copy(c).addScaledVector(v,R/Math.sin(13*Math.PI/180)*.98); cam.lookAt(c);} r.toneMappingExposure=!bg&&/rack/.test(name)?3.4:!bg?1.5:1.15; r.render(sc,cam); return r.domElement.toDataURL('image/png'); };
window.ready=true;</script>`;
const types = { '.js': 'text/javascript', '.json': 'application/json', '.png': 'image/png' };
const srv = http.createServer((q, s) => { const u = decodeURIComponent(q.url.split('?')[0]); if (u === '/') { s.setHeader('content-type', 'text/html'); return s.end(html); }
  const f = u.startsWith('/three/') ? path.join(three, u.slice(7)) : u.startsWith('/build/') ? path.join(build, u.slice(7)) : ''; if (!f || !fs.existsSync(f)) { s.statusCode = 404; return s.end(); }
  s.setHeader('content-type', types[path.extname(f)] || 'application/octet-stream'); fs.createReadStream(f).pipe(s); }).listen(0);
await new Promise(r => srv.once('listening', r)); const url = 'http://127.0.0.1:' + srv.address().port;
fs.mkdirSync(out, { recursive: true });
const names = fs.readdirSync(path.join(build, 'preview')).map(f => f.slice(0, -5)).filter(n => new RegExp(filter).test(n)); const views = (process.env.VIEWS || 'iso').split(','), lod = +(process.env.LOD || 0);
const br = await chromium.launch({ args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
const jobs = names.flatMap(n => views.map(v => [n, v])); const work = async () => { const pg = await br.newPage(); pg.on('pageerror', e => console.log('ERR', e.message)); await pg.goto(url); await pg.waitForFunction('window.ready');
  for (let j; (j = jobs.shift());) { const [n, v] = j; const d = await pg.evaluate(([n, v, l, b]) => window.render(n, v, l, b), [n, v, lod, icons ? null : '#22252b']); fs.writeFileSync(path.join(out, `${n}__${v}.png`), Buffer.from(d.split(',')[1], 'base64')); } };
await Promise.all([work(), work(), work()]); await br.close(); srv.close();
