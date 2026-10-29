const fs=require('node:fs'),path=require('node:path'),{spawnSync}=require('node:child_process');
const out=process.env.WE_EVIDENCE,ci='/ci',stages=[];
fs.mkdirSync(out,{recursive:true});
function run(name,cmd,args){
 const started=new Date().toISOString(),log=fs.openSync(path.join(out,name+'.log'),'w');
 const r=spawnSync(cmd,args,{cwd:process.cwd(),env:process.env,stdio:['ignore',log,log]});fs.closeSync(log);
 const passed=r.status===0;stages.push({name,passed,exit:r.status,signal:r.signal,error:r.error?.message,started,finished:new Date().toISOString()});
 fs.writeFileSync(out+'/stages.json',JSON.stringify(stages,null,2));
 console.log(name,passed?'PASS':'FAIL');if(!passed)throw Error(name+' failed; see evidence log');
}
try{
 if(process.getuid()===0)throw Error('Non-root required');
 if(require(path.join(process.cwd(),'package.json')).devDependencies.playwright!=='1.64.1')throw Error('Pinned version mismatch');
 run('npm-ci','npm',['ci','--no-audit','--no-fund']);
 run('typecheck','npm',['run','typecheck']);
 run('node-tests','npm',['test']);
 const tests=fs.readFileSync(out+'/node-tests.log','utf8');
 // Node TAP/spec reporter variants. Any skip/failure/count mismatch blocks release.
 if(!/tests\s+416\b/.test(tests)||!/pass\s+416\b/.test(tests)||!/fail\s+0\b/.test(tests)||!/(?:skipped|skip)\s+0\b/.test(tests))throw Error('Expected exactly 416 passed, 0 failed, 0 skipped');
 run('production-build','npm',['run','build']);
 run('qa-build','npm',['run','build:qa']);
 run('glb-structural','python3',[ci+'/glb.py',process.cwd(),out]);
 run('expected','node',['--import','tsx',ci+'/expected.mjs']);
 run('browser','node',[ci+'/browser.cjs']);
 run('final-package','python3',[ci+'/finalize.py',process.cwd(),out,'/output/releases']);
 fs.writeFileSync(out+'/status.json',JSON.stringify({passed:true,finalCreated:true,physicalRtx4050:false},null,2));
}catch(e){
 fs.writeFileSync(out+'/status.json',JSON.stringify({passed:false,finalCreated:false,error:e.stack,physicalRtx4050:false},null,2));
 console.error(e);process.exitCode=1;
}
