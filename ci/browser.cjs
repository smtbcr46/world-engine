/* Real production UI + QA renderer. No application code changes, no browser download. */
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {createRequire}=require('node:module'),{spawn}=require('node:child_process');
const req=createRequire(path.join(process.cwd(),'package.json')),{chromium}=req('playwright');
const out=process.env.WE_EVIDENCE, expected=JSON.parse(fs.readFileSync(out+'/expected.json'));
const report={passed:false,checks:[],errors:[],console:[],requests:[],images:[],metrics:[],physicalRtx4050:false};
let browser,page;const servers=[];
const save=()=>fs.writeFileSync(out+'/browser.json',JSON.stringify(report,null,2));
const check=async(name,fn)=>{await fn();report.checks.push(name);save();};
const btn=name=>page.getByRole('button',{name,exact:true});
const newIds=['contemporary-residence','traditional-townhouse'];
const snap=()=>page.evaluate(()=>window.__WE.snapshot());
const ready=async()=>{
 await page.waitForFunction(()=>{
  const e=window.__WE;if(!e)return false;
  const failed=[...e.assets.entries].filter(([,a])=>a.state==='error');
  if(failed.length)throw Error(JSON.stringify(failed.map(([id,a])=>[id,a.error])));
  return e.data.objects.filter(o=>o.properties.assetId).every(o=>e.roots.get(o.id)?.userData.assetState==='ready');
 });
 await page.waitForFunction(()=>[...window.__WE.assets.trackedTextures()].every(t=>(t.image?.width||0)>0));
};
async function shot(name,camera){
 const qa=await page.evaluate(()=>!!window.__WE);
 if(qa){await ready();const metrics=await page.evaluate(camera=>{
  const e=window.__WE;if(camera)e.rig.restore(camera);
  e.rig.update(0);e.streetscape.updateCamera(e.rig.camera);e.batches.update(e.roots,e.rig.camera);
  e.renderer.shadowMap.needsUpdate=true;e.renderer.render(e.scene,e.rig.camera);
  const materials=new Set(),geometries=new Set();
  const visit=root=>root?.traverse(o=>{if(o.isMesh){geometries.add(o.geometry.uuid);for(const m of Array.isArray(o.material)?o.material:[o.material])materials.add(m.uuid);}});
  visit(e.scene);for(const r of e.assets.roots())visit(r);
  const gl=e.renderer.getContext(),ext=gl.getExtension('WEBGL_debug_renderer_info');
  // Read a small actual framebuffer sample immediately after rendering.
  const pixels=new Uint8Array(32*32*4);gl.readPixels(Math.max(0,Math.floor(gl.drawingBufferWidth/2)-16),Math.max(0,Math.floor(gl.drawingBufferHeight/2)-16),32,32,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
  const colors=new Set();for(let i=0;i<pixels.length;i+=4)colors.add(pixels.slice(i,i+3).join(','));
  return {calls:e.renderer.info.render.calls,triangles:e.renderer.info.render.triangles,geometries:e.renderer.info.memory.geometries,textures:e.renderer.info.memory.textures,uniqueRetainedMaterials:materials.size,uniqueRetainedGeometryIds:geometries.size,framebufferColors:colors.size,camera:e.rig.snapshot(),webglRenderer:ext?gl.getParameter(ext.UNMASKED_RENDERER_WEBGL):gl.getParameter(gl.RENDERER),webglVendor:ext?gl.getParameter(ext.UNMASKED_VENDOR_WEBGL):gl.getParameter(gl.VENDOR),viewport:[innerWidth,innerHeight],pixelRatio:e.renderer.getPixelRatio(),lodDistanceScale:e.batches.lodDistanceScale,streetscape:e.streetscape.diagnostics()};
 },camera);report.metrics.push({name,...metrics});assert(metrics.calls>0&&metrics.triangles>0&&metrics.geometries>0&&metrics.uniqueRetainedMaterials>0);}
 const file=`screenshots/${name}.png`;await page.screenshot({path:out+'/'+file});report.images.push(file);save();
}
async function downloadScene(name){
 const event=page.waitForEvent('download');await btn('↓ Kaydet').click();
 const file=out+'/'+name+'.json';await(await event).saveAs(file);return JSON.parse(fs.readFileSync(file));
}
async function server(dir,port){
 const log=fs.openSync(out+`/server-${port}.log`,'w');
 const child=spawn(process.execPath,['node_modules/vite/bin/vite.js','preview','--outDir',dir,'--host','127.0.0.1','--port',String(port),'--strictPort'],{stdio:['ignore',log,log]});
 servers.push(child);
 for(let i=0;i<100;i++){try{if((await fetch(`http://127.0.0.1:${port}/`)).ok)return;}catch{}if(child.exitCode!==null)throw Error('Preview exited');await new Promise(r=>setTimeout(r,100));}
 throw Error('Preview timeout');
}
function instrument(p){
 p.on('pageerror',e=>report.errors.push({kind:'pageerror',message:e.message}));
 p.on('console',m=>{report.console.push({type:m.type(),message:m.text()});if(m.type()==='error')report.errors.push({kind:'console',message:m.text()});});
 p.on('requestfailed',r=>report.errors.push({kind:'requestfailed',url:r.url(),error:r.failure()}));
 p.on('response',r=>{if(/\.glb(?:\?|$)/.test(r.url()))report.requests.push({url:r.url(),status:r.status()});if(r.status()>=400)report.errors.push({kind:'http',status:r.status(),url:r.url()});});
}
(async()=>{
 fs.mkdirSync(out+'/screenshots',{recursive:true});
 try{
  assert.equal(req('playwright/package.json').version,'1.64.1');
  assert(fs.existsSync(chromium.executablePath()),'Image Chromium missing');
  assert(process.getuid()!==0,'Chromium must run as non-root');
  report.environment={uid:process.getuid(),node:process.version,playwright:'1.64.1',executable:chromium.executablePath(),sandbox:true,requestedRenderer:'SwiftShader software WebGL; explicit opt-in, browser sandbox remains enabled'};
  // Playwright defaults disable sandbox; explicitly enable it. Do not add --no-sandbox.
  browser=await chromium.launch({channel:'chromium',headless:true,chromiumSandbox:true,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});report.environment.browserMode='chromium-new-headless';report.environment.chromium=browser.version();
  page=await browser.newPage({viewport:{width:1440,height:900},acceptDownloads:true});page.setDefaultTimeout(90000);instrument(page);
  await check('smoke',async()=>{await page.goto('data:text/html,<title>WE25 smoke</title>');assert.equal(await page.title(),'WE25 smoke');});
  await server('dist',4741);await server('dist-qa',4742);
  await check('production',async()=>{
   await page.goto('http://127.0.0.1:4741/');await page.locator('canvas').waitFor();
   await page.waitForLoadState('networkidle');
   assert.equal(await page.evaluate(()=>'__WE' in window),false);
   const initial=await downloadScene('production-legacy');assert.equal(initial.objects.length,71);
   await shot('production-legacy');
   for(const label of ['Dört Kollu Eğri Kavşağı','Mimari Mahalle — Architectural Streetscape','Mimari Çeşitlilik — Architectural Diversity Pilot']){
    await btn(label).click();const data=await downloadScene('production-'+(label.startsWith('Dört')?'crossing':label.includes('Çeşitlilik')?'diversity':'neighborhood'));
    if(label.includes('Çeşitlilik'))assert.deepEqual(data.objects,expected.diversity.objects);
    await page.waitForLoadState('networkidle');
    await shot('production-'+(label.startsWith('Dört')?'crossing':label.includes('Çeşitlilik')?'diversity':'neighborhood'));
   }
   const before=await downloadScene('production-before');
   const item=expected.layouts[0],panel=page.getByRole('region',{name:'Şehir adaları'});
   await panel.getByLabel('Ada seç',{exact:true}).selectOption(item.block);await panel.getByLabel('Ada parseli',{exact:true}).selectOption(item.parcel.id);
   const current=before.objects.find(o=>o.id===item.object.id).properties.streetscape.entry,next=current==='stone'?'gravel':'stone';
   await panel.getByLabel('Giriş yolu',{exact:true}).selectOption(next);
   assert.equal((await downloadScene('production-edit')).objects.find(o=>o.id===item.object.id).properties.streetscape.entry,next);
   await btn('↶ Geri al').click();assert.deepEqual((await downloadScene('production-undo')).objects,before.objects);
   await page.locator('input[type=file]').setInputFiles(out+'/production-edit.json');
   await page.getByText('Sahne doğrulandı ve yüklendi.',{exact:true}).waitFor();
   assert.equal((await downloadScene('production-reloaded')).objects.find(o=>o.id===item.object.id).properties.streetscape.entry,next);
  });
  await page.goto('http://127.0.0.1:4742/?static=1');await ready();
  await check('legacy-city',async()=>{assert.equal((await snap()).objects.length,71);await shot('qa-legacy-city');});
  await check('four-arm',async()=>{await btn('Dört Kollu Eğri Kavşağı').click();await ready();const s=await snap();assert(s.planning.nodes.some(n=>s.planning.segments.filter(r=>r.start===n.id||r.end===n.id).length===4));await shot('qa-four-arm');});
  await check('legacy-neighborhood',async()=>{await btn('Mimari Mahalle — Architectural Streetscape').click();await ready();const s=await snap();assert.deepEqual(s.objects,expected.legacy.objects);assert.deepEqual(s.planning,expected.legacy.planning);await shot('qa-legacy-neighborhood');});
  await check('diversity',async()=>{await btn('Mimari Çeşitlilik — Architectural Diversity Pilot').click();await ready();const s=await snap();assert.deepEqual(s.objects,expected.diversity.objects);assert.deepEqual(s.planning,expected.diversity.planning);await shot('qa-diversity',{mode:'orbit',position:[190,200,200],target:[0,0,0]});});
  await check('gltf',async()=>{
   report.gltf=await page.evaluate(ids=>ids.map(id=>{
    const a=window.__WE.assets.entries.get(id),lods=[];a.root.traverse(o=>{if(o.isLOD)lods.push(o.levels.map(l=>({distance:l.distance,name:l.object.name})));});return{id,state:a.state,error:a.error,loadMilliseconds:a.loadMilliseconds,lods};
   }),newIds);
   for(const a of report.gltf){assert.equal(a.state,'ready');assert(!a.error);assert(a.loadMilliseconds>=0);assert(a.lods.length>0);assert(a.lods.every(l=>l.length===3));assert(report.requests.some(r=>r.url.endsWith('/'+a.id+'.glb')&&r.status===200));}
  });
  await check('pbr',async()=>{
   report.pbr=await page.evaluate(ids=>ids.map(id=>{
    const mats=new Map();window.__WE.assets.entries.get(id).root.traverse(o=>{if(o.isMesh)for(const m of Array.isArray(o.material)?o.material:[o.material])mats.set(m.uuid,m);});
    return{id,materials:[...mats.values()].map(m=>({type:m.type,name:m.name,roughness:m.roughness,metalness:m.metalness,textures:['map','normalMap','roughnessMap','metalnessMap'].filter(k=>m[k]).map(k=>({slot:k,width:m[k].image?.width,height:m[k].image?.height}))}))};
   }),newIds);
   for(const a of report.pbr){assert(a.materials.length>0);assert(a.materials.every(m=>/Standard|Physical/.test(m.type)&&Number.isFinite(m.roughness)&&Number.isFinite(m.metalness)));assert(a.materials.some(m=>m.textures.length>0));assert(a.materials.flatMap(m=>m.textures).every(t=>t.width>0&&t.height>0));}
  });
  await check('transforms',async()=>{
   report.transforms=await page.evaluate(layouts=>layouts.map(({object:o})=>{
    const e=window.__WE,r=e.roots.get(o.id);return{id:o.id,position:r.position.toArray(),rotation:r.rotation.toArray().slice(0,3),scale:r.scale.toArray(),state:r.userData.assetState};
   }),expected.layouts);
   for(const r of report.transforms){const o=expected.layouts.find(l=>l.object.id===r.id).object;assert.deepEqual(r.position,o.position);assert.deepEqual(r.scale,o.scale);r.rotation.forEach((v,i)=>assert(Math.abs(v-o.rotation[i])<1e-6));assert.equal(r.state,'ready');}
  });
  await check('model-bounds',async()=>{
   report.bounds=await page.evaluate(ids=>ids.map(id=>{
    const root=window.__WE.assets.entries.get(id).root;root.updateMatrixWorld(true);
    let min=[Infinity,Infinity,Infinity],max=[-Infinity,-Infinity,-Infinity];
    root.traverse(n=>{if(!n.isMesh)return;const p=n.geometry.getAttribute('position'),m=n.matrixWorld.elements;
     for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),v=[m[0]*x+m[4]*y+m[8]*z+m[12],m[1]*x+m[5]*y+m[9]*z+m[13],m[2]*x+m[6]*y+m[10]*z+m[14]];for(let j=0;j<3;j++){min[j]=Math.min(min[j],v[j]);max[j]=Math.max(max[j],v[j]);}}
    });return{id,min,max};
   }),newIds);
   for(const r of report.bounds){const m=expected.metadata[r.id].bounds;for(let j=0;j<3;j++){assert(Math.abs(r.min[j]-m.min[j])<.025);assert(Math.abs(r.max[j]-m.max[j])<.025);}}
  });
  await check('parcels-entrances-gardens',async()=>{
   report.layouts=await page.evaluate(({layouts,metadata})=>layouts.map(({object:o,parcel,layout:l,curbDistance})=>{
    const e=window.__WE,c=e.streetscape.chunks.get(o.id);let vertices=[];
    c?.root.traverse(n=>{if(n.isMesh){const p=n.geometry.getAttribute('position');for(let i=0;i<p.count;i++)if(Math.abs(p.getY(i)-.205)<.001)vertices.push([p.getX(i),p.getZ(i)]);}});
    const root=e.roots.get(o.id);root.updateMatrixWorld(true);const m=root.matrixWorld.elements,[x,y,z]=metadata[o.properties.assetId].doorLocal,door=[m[0]*x+m[4]*y+m[8]*z+m[12],m[1]*x+m[5]*y+m[9]*z+m[13],m[2]*x+m[6]*y+m[10]*z+m[14]];
    return {id:o.id,parcelId:parcel.id,linked:e.data.planning.parcels.find(q=>q.id===parcel.id)?.buildingId,chunk:!!c,meshes:c?.root.children.length||0,pathVerticesMatch:l.path.every(a=>vertices.some(b=>Math.hypot(a[0]-b[0],a[1]-b[1])<.01)),doorWorld:door,doorToApron:Math.hypot(l.start[0]-door[0],l.start[1]-door[2]),curbDistance,start:l.start,end:l.end,gate:l.gate,fenceRuns:l.fence.length,lawnPolygons:l.lawn.length};
   }),{layouts:expected.layouts,metadata:expected.metadata});
   for(const r of report.layouts){assert.equal(r.linked,r.id);assert(r.chunk&&r.meshes>0&&r.pathVerticesMatch&&r.lawnPolygons>0);assert(Math.abs(r.doorToApron-2.8)<.001);}
   assert(report.layouts.some(r=>r.fenceRuns>0));
  });
  await check('lod',async()=>{
   report.lod=[];
   for(const id of newIds){const item=expected.layouts.find(l=>l.object.properties.assetId===id),o=item.object;
    const levels=await page.evaluate(id=>{let lod;window.__WE.roots.get(id).traverse(n=>{if(n.isLOD)lod=n;});return {distances:lod.levels.map(l=>l.distance),scale:window.__WE.batches.lodDistanceScale};},o.id);
    for(let level=0;level<3;level++){
     const distance=level===0?20:levels.distances[level]*levels.scale*1.3;
     const result=await page.evaluate(({id,level,distance})=>{
      const e=window.__WE,o=e.data.objects.find(o=>o.id===id),a=o.rotation[1];e.rig.restore({mode:'orbit',position:[o.position[0]+Math.sin(a)*distance,12,o.position[2]+Math.cos(a)*distance],target:[o.position[0],6,o.position[2]]});e.rig.update(0);e.batches.update(e.roots,e.rig.camera);e.streetscape.updateCamera(e.rig.camera);e.renderer.render(e.scene,e.rig.camera);
      let lod;e.roots.get(id).traverse(n=>{if(n.isLOD)lod=n;});
      const gs=[];lod.levels[level].object.traverse(n=>{if(n.isMesh)gs.push(n.geometry);});
      const active=[...e.batches.pool.values(),...e.batches.transparent.values()].filter(n=>n.visible&&(!n.isInstancedMesh||n.count>0));
      let triangles=0;lod.levels[level].object.traverse(n=>{if(n.isMesh)triangles+=(n.geometry.index?.count||n.geometry.getAttribute('position').count)/3;});
      return {selected:lod.userData.batchLod,activeGeometry:active.some(n=>gs.includes(n.geometry)),triangles,signature:e.batches.signature};
     },{id:o.id,level,distance});
     assert.equal(result.selected,level);assert(result.activeGeometry);assert.equal(result.triangles,expected.metadata[id].lods[level].triangles);
     report.lod.push({id,level,...result});await shot(`${id}-lod${level}`);
    }
    const l=item.layout,dx=l.end[0]-l.start[0],dz=l.end[1]-l.start[1],length=Math.hypot(dx,dz);
    await shot(id+'-entrance-garden',{mode:'orbit',position:[l.end[0]+dx/length*4,3,l.end[1]+dz/length*4],target:[l.start[0],1.2,l.start[1]]});
   }
  });
  await check('gpu-sharing',async()=>{
   const shared=await page.evaluate(ids=>ids.map(id=>{
    const e=window.__WE,roots=e.data.objects.filter(o=>o.properties.assetId===id).map(o=>e.roots.get(o.id));
    const geometries=r=>{const a=[];r.traverse(n=>{if(n.isMesh)a.push(n.geometry);});return a;};
    const a=geometries(roots[0]),b=geometries(roots[1]);return{id,instances:roots.length,shared:a.some(g=>b.includes(g))};
   }),newIds);assert(shared.every(s=>s.instances>=2&&s.shared));report.sharing=shared;
  });
  await check('new-placement',async()=>{
   const original=await snap();
   for(const id of newIds){
    const item=expected.layouts.find(l=>l.object.properties.assetId===id),fixture=structuredClone(original);
    fixture.objects=fixture.objects.filter(o=>o.id!==item.object.id);
    delete fixture.planning.parcels.find(q=>q.id===item.parcel.id).buildingId;
    const file=out+'/'+id+'-empty-parcel.json';fs.writeFileSync(file,JSON.stringify(fixture));
    let revision=await page.evaluate(()=>window.__WE.sceneRevision);
    await page.locator('input[type=file]').setInputFiles(file);await page.waitForFunction(r=>window.__WE.sceneRevision>r,revision);await ready();
    const before=await snap(),panel=page.getByRole('region',{name:'Şehir adaları'});
    await panel.getByLabel('Ada seç',{exact:true}).selectOption(item.block);await panel.getByLabel('Ada parseli',{exact:true}).selectOption(item.parcel.id);
    await panel.getByLabel('Ada binası',{exact:true}).selectOption('new:'+id);await btn('Binayı cepheye yerleştir ve bağla').click();await ready();
    const after=await snap(),q=after.planning.parcels.find(q=>q.id===item.parcel.id),added=after.objects.find(o=>o.id===q.buildingId);
    assert.equal(after.objects.length,before.objects.length+1);assert(added);assert.equal(added.properties.assetId,id);
    assert.equal(await page.evaluate(id=>window.__WE.roots.get(id)?.userData.assetState,added.id),'ready');
    await shot(id+'-new-parcel-placement');await btn('↶ Geri al').click();await ready();assert.deepEqual((await snap()).objects,before.objects);assert.deepEqual((await snap()).planning,before.planning);
   }
   const file=out+'/diversity-original.json';fs.writeFileSync(file,JSON.stringify(original));const revision=await page.evaluate(()=>window.__WE.sceneRevision);
   await page.locator('input[type=file]').setInputFiles(file);await page.waitForFunction(r=>window.__WE.sceneRevision>r,revision);await ready();
  });
  await check('placement-undo-json-atomic',async()=>{
   const panel=page.getByRole('region',{name:'Şehir adaları'});
   for(const id of newIds){const item=expected.layouts.find(l=>l.object.properties.assetId===id&&l.candidates.some(c=>JSON.stringify(c.object.position)!==JSON.stringify(l.object.position)));assert(item,'No safe moving candidate');
    await panel.getByLabel('Ada seç',{exact:true}).selectOption(item.block);await panel.getByLabel('Ada parseli',{exact:true}).selectOption(item.parcel.id);
    const before=await snap(),candidate=item.candidates.find(c=>JSON.stringify(c.object.position)!==JSON.stringify(item.object.position));
    await panel.getByLabel('Güvenli yerleşim adayı',{exact:true}).selectOption(String(candidate.index));await btn('Seçili adayı uygula').click();await ready();
    assert.deepEqual((await snap()).objects.find(o=>o.id===item.object.id).position,candidate.object.position);
    await shot(id+'-placed');await btn('↶ Geri al').click();await ready();assert.deepEqual((await snap()).objects,before.objects);assert.deepEqual((await snap()).planning,before.planning);
   }
   const before=await snap();const atomic=await page.evaluate(id=>{
    const e=window.__WE,before=JSON.stringify(e.data),roots=new Map(e.roots),chunks=new Map([...e.streetscape.chunks].map(([k,v])=>[k,v.root]));let rejected=false;const object=structuredClone(e.data.objects.find(o=>o.id===id));object.scale=[2,2,2];try{e.applyUrban(e.data.planning,object);}catch{rejected=true;}
    return {rejected,dataUnchanged:before===JSON.stringify(e.data),rootsUnchanged:[...roots].every(([k,v])=>e.roots.get(k)===v),chunksUnchanged:[...chunks].every(([k,v])=>e.streetscape.chunks.get(k)?.root===v)};
   },expected.layouts[0].object.id);assert(Object.values(atomic).every(Boolean));report.atomic=atomic;
   const saved=await downloadScene('qa-diversity-saved');assert.deepEqual(saved.objects,before.objects);const revision=await page.evaluate(()=>window.__WE.sceneRevision);
   await page.locator('input[type=file]').setInputFiles(out+'/qa-diversity-saved.json');await page.waitForFunction(r=>window.__WE.sceneRevision>r,revision);await ready();assert.deepEqual((await snap()).objects,saved.objects);assert.deepEqual((await snap()).planning,saved.planning);
   await shot('qa-json-reloaded',{mode:'orbit',position:[190,200,200],target:[0,0,0]});
  });
  await check('screenshots-metrics',async()=>{
   assert(report.images.length>=15&&report.metrics.length>=10);for(const name of report.images)assert(fs.statSync(out+'/'+name).size>10000);
   assert(report.metrics.some(m=>m.framebufferColors>8),'Rendered framebuffer appears blank');
   assert.equal(report.errors.length,0,JSON.stringify(report.errors));
  });
  report.renderMode=report.metrics.some(m=>/swiftshader|llvmpipe|software/i.test(m.webglRenderer))?'software':'See measured WebGL renderer; physical GPU not verified';
  report.passed=true;
 }catch(e){report.failure=e.stack;console.error(e);process.exitCode=1;if(page)try{report.assetsAtFailure=await page.evaluate(()=>window.__WE?[...window.__WE.assets.entries].map(([id,e])=>({id,state:e.state,error:e.error,loadMilliseconds:e.loadMilliseconds})):null);await page.screenshot({path:out+'/screenshots/failure.png'});}catch{}}
 finally{save();fs.writeFileSync(out+'/performance.json',JSON.stringify({browserPassed:report.passed,renderMode:report.renderMode||'See captured metrics; run incomplete',physicalRtx4050:false,measurements:report.metrics},null,2));await browser?.close();for(const child of servers)child.kill('SIGTERM');}
})();
