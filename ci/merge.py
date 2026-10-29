"""Hash-pinned inputs; baseline fills gaps and never overrides checkpoint bytes."""
import hashlib, json, stat, sys, zipfile
from pathlib import Path, PurePosixPath

def sha(p):
    h=hashlib.sha256()
    with open(p,'rb') as f:
        for b in iter(lambda:f.read(1024*1024),b''): h.update(b)
    return h.hexdigest()

def entries(z):
    infos=[i for i in z.infolist() if not i.is_dir()]
    if len(infos)>20000 or sum(i.file_size for i in infos)>4*1024**3:
        raise ValueError('Archive limit exceeded')
    # A release may contain exactly one common wrapper directory.
    split=[PurePosixPath(i.filename).parts for i in infos]
    wrapped=all(len(p)>1 for p in split) and len({p[0] for p in split})==1
    seen=set(); out={}
    for i,parts in zip(infos,split):
        if '\\' in i.filename or PurePosixPath(i.filename).is_absolute() or any(p in ('..','.') or ':' in p for p in parts):
            raise ValueError('Unsafe path: '+i.filename)
        if stat.S_ISLNK(i.external_attr>>16): raise ValueError('Archive symlink')
        name='/'.join(parts[1:] if wrapped else parts)
        if not name or name.casefold() in seen: raise ValueError('Duplicate path')
        seen.add(name.casefold()); out[name]=i
    return out

def extract(z,out,missing_only):
    added=[]
    for name,info in entries(z).items():
        p=out/name
        if missing_only and p.exists(): continue
        p.parent.mkdir(parents=True,exist_ok=True)
        with z.open(info) as f, p.open('wb') as g:
            import shutil
            shutil.copyfileobj(f,g)
        added.append(name)
    return added

def main():
    inputs,output=map(Path,sys.argv[1:3]); config=json.loads(Path(__file__).with_name('inputs.json').read_text())
    output.mkdir(parents=True,exist_ok=False); work=output/'work'; work.mkdir()
    evidence=output/'evidence'; evidence.mkdir()
    for item in config['files']:
        p=inputs/item['name']
        if p.stat().st_size!=item['bytes'] or sha(p)!=item['sha256']: raise ValueError('Input hash mismatch: '+p.name)
    base=next(inputs.glob('*WE-02.4*.zip')); current=next(inputs.glob('*NOT-FINAL.zip'))
    with zipfile.ZipFile(current) as z:
        assert z.testzip() is None
        new=extract(z,work,False)
        manifest=json.loads((work/'VALIDATION_CHECKPOINT_MANIFEST.json').read_text())
        for record in manifest['files']:
            p=work/record['path']
            assert p.is_relative_to(work) and '..' not in Path(record['path']).parts
            assert p.stat().st_size==record['bytes'] and sha(p)==record['sha256'], record['path']
    current_hashes={n:sha(work/n) for n in new}
    with zipfile.ZipFile(base) as z:
        assert z.testzip() is None
        baseline=entries(z)
        bm=json.loads(z.read(baseline['RELEASE_MANIFEST.json']))
        for record in bm['files']:
            b=z.read(baseline[record['path']])
            assert len(b)==record.get('bytes',record.get('size')) and hashlib.sha256(b).hexdigest()==record['sha256'], record['path']
        restored=extract(z,work,True)
    assert all(sha(work/n)==h for n,h in current_hashes.items())
    # Historic builds and manifests cannot become current acceptance evidence.
    import shutil
    for n in ['dist','dist-qa','node_modules']:
        if (work/n).exists(): shutil.rmtree(work/n)
    if (work/'RELEASE_MANIFEST.json').exists(): (work/'RELEASE_MANIFEST.json').unlink()
    for item in config['files'][2:]: shutil.copyfile(inputs/item['name'],evidence/item['name'])
    (evidence/'merge.json').write_text(json.dumps({'passed':True,'checkpointFiles':len(new),'restoredOnlyMissing':restored,'checkpointPreserved':True,'inputs':config},indent=2))
    (evidence/'protected.json').write_text(json.dumps({str(p.relative_to(work)):sha(p) for p in work.rglob('*') if p.is_file() and (p.is_relative_to(work/'src') or p.name=='package-lock.json' or p.suffix=='.glb')},indent=2))
    print('Verified inputs, checkpoint overlay preserved, baseline gaps restored.')

if __name__=='__main__': main()
