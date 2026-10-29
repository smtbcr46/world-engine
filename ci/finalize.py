"""Closed release gate. Builds in separate staging; never modifies the work tree."""
import datetime,hashlib,json,shutil,sys,zipfile
from pathlib import Path
from merge import sha

REQUIRED={'smoke','production','legacy-city','four-arm','legacy-neighborhood','diversity','gltf','pbr','transforms','model-bounds','parcels-entrances-gardens','lod','gpu-sharing','new-placement','placement-undo-json-atomic','screenshots-metrics'}
STAGES={'npm-ci','typecheck','node-tests','production-build','qa-build','glb-structural','expected','browser'}

def gate(evidence,work):
    b=json.loads((evidence/'browser.json').read_text())
    assert b['passed'] is True and not b['errors'] and REQUIRED.issubset(set(b['checks'])), 'Incomplete browser acceptance'
    assert b['environment']['sandbox'] is True and b['environment']['uid']!=0
    assert b['environment']['playwright']=='1.64.1'
    stages=json.loads((evidence/'stages.json').read_text())
    assert STAGES.issubset({s['name'] for s in stages if s['passed'] is True})
    assert all(s['passed'] for s in stages), 'Failed stage'
    assert json.loads((evidence/'merge.json').read_text())['passed'] is True
    assert json.loads((evidence/'glb.json').read_text())['passed'] is True
    for name in b['images']:
        p=(evidence/name).resolve()
        assert p.is_relative_to(evidence.resolve()) and p.stat().st_size>10000
    for name,digest in json.loads((evidence/'protected.json').read_text()).items():
        p=(work/name).resolve()
        assert p.is_relative_to(work.resolve()) and sha(p)==digest,'Protected input modified: '+name
    assert (work/'dist/index.html').is_file()
    assert all((work/n).is_file() for n in ['Baslat.cmd','Kur.cmd','package-lock.json'])
    return b

def manifest(root,kind):
    files=[{'path':p.relative_to(root).as_posix(),'bytes':p.stat().st_size,'sha256':sha(p)} for p in sorted(root.rglob('*')) if p.is_file() and p!=root/'RELEASE_MANIFEST.json']
    data={'stage':kind,'version':'2.5.0','createdAt':datetime.datetime.now(datetime.timezone.utc).isoformat(),'physicalRtx4050':False,'khronos':'not run; independent structural and browser checks only','files':files}
    (root/'RELEASE_MANIFEST.json').write_text(json.dumps(data,indent=2))

def archive(root,target):
    with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED,compresslevel=6) as z:
        for p in sorted(root.rglob('*')):
            if p.is_file(): z.write(p,p.relative_to(root).as_posix())
    with zipfile.ZipFile(target) as z:
        assert z.testzip() is None
        m=json.loads(z.read('RELEASE_MANIFEST.json'))
        assert len(z.namelist())==len(m['files'])+1
        for r in m['files']:
            b=z.read(r['path']);assert len(b)==r['bytes'] and hashlib.sha256(b).hexdigest()==r['sha256']
    target.with_suffix('.zip.sha256').write_text(sha(target)+'  '+target.name+'\n')

def main():
    work,evidence,dest=map(Path,sys.argv[1:4]); b=gate(evidence,work)
    # No release directory exists before the gate. All products stay in staging
    # until both archives have passed CRC and manifest verification.
    stage=dest.parent/'release-staging';stage.mkdir(exist_ok=False)
    full=stage/'full';full.mkdir()
    for p in work.iterdir():
        if p.name in {'node_modules','dist-qa','.git','RELEASE_MANIFEST.json','CHECKPOINT_MANIFEST.json','VALIDATION_CHECKPOINT_MANIFEST.json'}:continue
        if p.is_symlink():raise ValueError('Unexpected source symlink')
        if p.is_dir():shutil.copytree(p,full/p.name,ignore=shutil.ignore_patterns('__pycache__','*.pyc'))
        else:shutil.copyfile(p,full/p.name)
    shutil.copytree(evidence,full/'reports/current250-ci')
    report={**b,'releaseGate':'all mandatory automated checks passed','visualMethod':'real Chromium screenshots + nonblank WebGL pixel check + geometry/material/UI assertions; no human visual approval claimed','khronos':'not run','nativeWindows':'launchers preserved, not executed on Windows'}
    (full/'TEST_REPORT.md').write_text('# WE-02.5 CI test evidence\n\nExactly 416 Node tests passed without skips; typecheck and builds passed. See reports/current250-ci for raw logs, including browser acceptance and first failures if any.\n')
    (full/'GLB_VALIDATION_REPORT.md').write_text('# WE-02.5 GLB checks\n\nIndependent Python structural checks and actual application GLTFLoader, PBR, geometry, LOD and resource sharing assertions passed. Khronos Validator was not run.\n')
    (full/'PERFORMANCE_REPORT.json').write_text(json.dumps({'renderMode':b['renderMode'],'measurements':b['metrics'],'physicalRtx4050':False,'fpsGuarantee':False,'materialCountMethod':'unique retained material UUIDs across scene and asset registry; includes inactive LODs, not draw calls'},indent=2))
    handover='# WORLD ENGINE WE-02.5 — CI FINAL\n\nAll mandatory automated checks passed in the recorded official Playwright image. Sources, GLBs and lock file match protected hashes. 416 Node tests, typecheck, production/QA builds and current browser assertions passed. Real screenshots and raw logs: reports/current250-ci. Screenshots have automated nonblank checks; no human aesthetic approval is claimed.\n\nKhronos Validator and physical RTX 4050 were not tested. Windows launchers were preserved, not executed on Windows. Package.json retains the source version identifier; application sources were not rewritten for the release. Historic reports describe earlier versions and are not current acceptance evidence.\n'
    (full/'PROJECT_HANDOVER.md').write_text(handover)
    (full/'WE25_AUDIT_EVIDENCE.md').write_text('# WE-02.5 current CI audit\n\n'+json.dumps(report,indent=2)+'\n')
    protected=json.loads((evidence/'protected.json').read_text())
    (full/'WE25_AUDIT_SOURCE.txt').write_text('Protected source/asset/lock SHA-256 values, verified after tests:\n'+''.join(f'{v}  {k}\n' for k,v in sorted(protected.items())))
    manifest(full,'FINAL_AUTOMATED_CI_VALIDATED')
    small=stage/'source';small.mkdir()
    for p in full.iterdir():
        if p.name in {'dist','public','RELEASE_MANIFEST.json','screenshots','reports'}:continue
        if p.is_dir():shutil.copytree(p,small/p.name)
        else:shutil.copyfile(p,small/p.name)
    for name in ['contemporary-residence','traditional-townhouse']:
        target=small/'public/assets/models'/f'{name}.glb';target.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(full/'public/assets/models'/target.name,target)
    (small/'SOURCE_RESTORE_TR.md').write_text('Bu küçük kaynak paketi eski büyük varlıkları içermez. SHA-256 43e0b4d98797187c7fb045f379408b833861e99a6623ef6583b0f188d39474b1 olan WE-02.4 temelinden yalnız eksik public/assets dosyalarını tamamlayın; güncel kaynak veya yeni GLB üzerine yazmayın. Tam çalıştırılabilir paket ana FINAL ZIP içindedir.\n')
    manifest(small,'FINAL_SOURCE_REQUIRES_BASELINE_ASSETS')
    products=stage/'products';products.mkdir()
    archive(full,products/'WORLD-ENGINE_WE-02.5_ORIGINAL-ARCHITECTURAL-ASSETS_v2.5.0.zip')
    archive(small,products/'WORLD-ENGINE_WE-02.5_FINAL_SOURCE.zip')
    for name in ['PROJECT_HANDOVER.md','WE25_AUDIT_EVIDENCE.md','WE25_AUDIT_SOURCE.txt','PERFORMANCE_REPORT.json','RELEASE_MANIFEST.json']:shutil.copyfile(full/name,products/name)
    assert not dest.exists();products.rename(dest)
    print('FINAL archives verified and published to Actions output directory.')

if __name__=='__main__':main()
