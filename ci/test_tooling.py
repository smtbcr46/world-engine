"""Tooling unit tests only: synthetic fixtures are NOT browser validation evidence."""
import io,json,tempfile,unittest,zipfile,stat
from pathlib import Path
import merge,finalize

class MergeSafety(unittest.TestCase):
    def archive(self,items):
        b=io.BytesIO()
        with zipfile.ZipFile(b,'w') as z:
            for n,data in items:z.writestr(n,data)
        b.seek(0);return zipfile.ZipFile(b)
    def test_parent_traversal_rejected(self):
        with self.archive([('../escape','x')]) as z:
            with self.assertRaises(ValueError):merge.entries(z)
    def test_absolute_path_rejected(self):
        with self.archive([('/etc/probe','x')]) as z:
            with self.assertRaises(ValueError):merge.entries(z)
    def test_windows_path_rejected(self):
        with self.archive([('C:\\temp\\probe','x')]) as z:
            with self.assertRaises(ValueError):merge.entries(z)
    def test_case_collision_rejected(self):
        with self.archive([('a','1'),('A','2')]) as z:
            with self.assertRaises(ValueError):merge.entries(z)
    def test_symlink_rejected(self):
        b=io.BytesIO()
        with zipfile.ZipFile(b,'w') as z:
            i=zipfile.ZipInfo('link');i.external_attr=(stat.S_IFLNK|0o777)<<16;z.writestr(i,'../outside')
        b.seek(0)
        with zipfile.ZipFile(b) as z:
            with self.assertRaises(ValueError):merge.entries(z)
    def test_baseline_never_overwrites_checkpoint(self):
        with tempfile.TemporaryDirectory() as t:
            p=Path(t)
            with self.archive([('src/current.ts','new'),('package.json','{}')]) as z:merge.extract(z,p,False)
            with self.archive([('src/current.ts','old'),('public/legacy.glb','old-asset')]) as z:merge.extract(z,p,True)
            self.assertEqual((p/'src/current.ts').read_text(),'new')
            self.assertEqual((p/'public/legacy.glb').read_text(),'old-asset')
    def test_archive_roundtrip_includes_historical_manifests(self):
        with tempfile.TemporaryDirectory() as t:
            root=Path(t)/'tree';(root/'history').mkdir(parents=True)
            (root/'history/RELEASE_MANIFEST.json').write_text('{}')
            (root/'source.ts').write_text('fixture')
            finalize.manifest(root,'UNIT_TEST_FIXTURE_NOT_RELEASE')
            target=Path(t)/'tooling-test.zip';finalize.archive(root,target)
            with zipfile.ZipFile(target) as z:
                m=json.loads(z.read('RELEASE_MANIFEST.json'))
                self.assertEqual(len(m['files']),2)
                self.assertEqual(len(z.namelist()),3)

class FinalGate(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.work=self.root/'work';self.e=self.root/'evidence';self.work.mkdir();self.e.mkdir()
        for n in ['dist/index.html','Baslat.cmd','Kur.cmd','package-lock.json','src/protected.ts']:
            p=self.work/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_text('fixture')
        self.browser={'passed':True,'errors':[],'checks':list(finalize.REQUIRED),'environment':{'sandbox':True,'uid':1001,'playwright':'1.64.1'},'images':['image.png']}
        (self.e/'image.png').write_bytes(b'x'*10001)
        self.write('browser.json',self.browser)
        self.write('stages.json',[{'name':n,'passed':True} for n in finalize.STAGES])
        self.write('merge.json',{'passed':True});self.write('glb.json',{'passed':True})
        self.write('protected.json',{'src/protected.ts':merge.sha(self.work/'src/protected.ts')})
    def tearDown(self):self.tmp.cleanup()
    def write(self,n,x):(self.e/n).write_text(json.dumps(x))
    def test_complete_fixture_gate(self):finalize.gate(self.e,self.work)
    def test_missing_browser_check_blocks_final(self):
        self.browser['checks'].remove('gltf');self.write('browser.json',self.browser)
        with self.assertRaises(AssertionError):finalize.gate(self.e,self.work)
    def test_disabled_sandbox_blocks_final(self):
        self.browser['environment']['sandbox']=False;self.write('browser.json',self.browser)
        with self.assertRaises(AssertionError):finalize.gate(self.e,self.work)
    def test_failed_test_stage_blocks_final(self):
        self.write('stages.json',[{'name':n,'passed':n!='node-tests'} for n in finalize.STAGES])
        with self.assertRaises(AssertionError):finalize.gate(self.e,self.work)
    def test_changed_source_blocks_final(self):
        (self.work/'src/protected.ts').write_text('changed')
        with self.assertRaises(AssertionError):finalize.gate(self.e,self.work)
    def test_missing_screenshot_blocks_final(self):
        (self.e/'image.png').unlink()
        with self.assertRaises(FileNotFoundError):finalize.gate(self.e,self.work)

if __name__=='__main__':unittest.main(verbosity=2)
