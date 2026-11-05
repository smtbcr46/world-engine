"""Release engineering only. Windows end users run the packaged CMD/PS engine, not Python."""
from pathlib import Path,PurePosixPath
import argparse,json,hashlib,zipfile,re,shutil
H=lambda b:hashlib.sha256(b).hexdigest()
def safe(n):
 if not n or n.startswith('/')or '\\'in n or ':'in n or re.search(r'[\x00-\x1f<>"|?*]',n):raise ValueError('unsafe path '+n)
 for p in n.split('/'):
  if p in ('','.','..')or p.endswith(('.',' '))or len(p)>255 or re.match(r'(?i)^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\.|$)',p):raise ValueError('unsafe component '+p)
def inventory(p):
 z=zipfile.ZipFile(p)
 try:
  assert z.testzip()is None;rows={};seen=set()
  for i in z.infolist():
   if i.is_dir():continue
   safe(i.filename)
   if i.filename.casefold()in seen:raise ValueError('case collision')
   seen.add(i.filename.casefold())
   if((i.external_attr>>16)&0o170000)==0o120000:raise ValueError('symlink')
   if 'node_modules'in PurePosixPath(i.filename).parts:raise ValueError('RC must not contain node_modules')
   b=z.read(i);rows[i.filename]={'bytes':len(b),'sha256':H(b)}
  return z,rows
 except BaseException:
  z.close();raise

def create(base,target,out,core,release,directory,windows_evidence=None,allow_candidate=False):
 safe(directory)
 if '/'in directory or not re.fullmatch('[A-Za-z0-9._-]{1,100}',release):raise ValueError('release/directory')
 engine=core/'WorldEngine.Updater.ps1';launcher=core/'GUNCELLE.cmd';eh=H(engine.read_bytes())
 if not allow_candidate:
  evidence=json.loads(Path(windows_evidence).read_bytes())if windows_evidence else{}
  if not(evidence.get('nativeTestsExecuted')and evidence.get('WindowsQAAccepted')and evidence.get('engineSha256')==eh and evidence.get('failed')==0):raise ValueError('Matching real native Windows evidence required. Use --allow-unverified-candidate only for clearly labelled engineering candidates.')
 if out.exists():raise FileExistsError('Output must be a new directory')
 bz,b=inventory(base);bz.close();tz,t=inventory(target)
 try:
  out.mkdir(parents=True);(out/'payload').mkdir()
  same={n for n in b.keys()&t.keys()if b[n]==t[n]};rows=[]
  for n in sorted(t):
   force=n.startswith('dist/')and(n.endswith(('.js','.css'))or n in ['dist/index.html','dist/WE30_LOCAL_BUILD.marker'])
   row={'path':n,**t[n],'origin':'base'if n in same and not force else'payload'}
   if row['origin']=='base':
    src='public/'+n[5:]if n.startswith('dist/assets/')and b.get('public/'+n[5:])==t[n]else n
    row.update(folderSource=src,archiveSource=n)
   else:
    p=out/'payload'/row['sha256']
    if not p.exists():p.write_bytes(tz.read(n))
   rows.append(row)
  m={'schemaVersion':1,'engineMajor':1,'releaseId':release,'source':{'version':Path(base).stem,'archive':{'bytes':Path(base).stat().st_size,'sha256':H(Path(base).read_bytes())},'files':[{'path':n,**b[n]}for n in sorted(b)if not n.startswith('dist/')]},'target':{'version':release,'directoryName':directory,'archive':{'bytes':Path(target).stat().st_size,'sha256':H(Path(target).read_bytes())},'files':rows},'legacyRecoveryPatterns':[]}
  data=json.dumps(m,ensure_ascii=True,indent=2).encode();(out/'update-manifest.json').write_bytes(data)
  envelope={'format':1,'engineVersion':'1.0.0','engineSha256':eh,'manifestPath':'update-manifest.json','manifestSha256':H(data)};(out/'updater-package.json').write_text(json.dumps(envelope,indent=2))
  for p in [engine,launcher]:shutil.copyfile(p,out/p.name)
  report={'releaseId':release,'engineSha256':eh,'status':'NATIVE_WINDOWS_CORE_VERIFIED'if not allow_candidate else'UNVERIFIED_DELTA_CANDIDATE','changed':sorted(n for n in t.keys()&b.keys()if n not in same),'added':sorted(t.keys()-b.keys()),'removed':sorted(b.keys()-t.keys()),'unchanged':len(same),'sourceArchivesUnchanged':True,'applicationVisualQA':'separate existing gates; updater acceptance does not grant application FINAL'}
  (out/'CHANGED_FILES.json').write_text(json.dumps(report,indent=2));(out/'DELIVERY_STATUS.json').write_text(json.dumps({'status':report['status'],'engineSha256':eh,'windowsEvidence':windows_evidence},indent=2))
  (out/'SHA256SUMS.txt').write_text(''.join(H(p.read_bytes())+'  '+p.relative_to(out).as_posix()+'\n'for p in sorted(out.rglob('*'))if p.is_file()and p.name!='SHA256SUMS.txt'))
  return m,report
 finally:bz.close();tz.close()
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--base',required=True,type=Path);a.add_argument('--target',required=True,type=Path);a.add_argument('--out',required=True,type=Path);a.add_argument('--core',required=True,type=Path);a.add_argument('--release',required=True);a.add_argument('--directory',required=True);a.add_argument('--windows-evidence');a.add_argument('--allow-unverified-candidate',action='store_true');args=a.parse_args();_,report=create(args.base,args.target,args.out,args.core,args.release,args.directory,args.windows_evidence,args.allow_unverified_candidate);print(json.dumps(report,indent=2))
