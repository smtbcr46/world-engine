import unittest,tempfile,zipfile,json,sys,hashlib
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from create_delta import create,inventory,safe,H
CORE=Path(__file__).resolve().parents[1]
class Tools(unittest.TestCase):
 def setUp(self):self.tmp=tempfile.TemporaryDirectory();self.r=Path(self.tmp.name);self.base=self.r/'base.zip';self.target=self.r/'target.zip';self.b={'src/app.ts':b'old','public/tree.glb':b'large-shared-glb'*100000,'dist/assets/tree.glb':b'large-shared-glb'*100000,'dist/index.html':b'old','Kur.cmd':b'launcher'};self.t={**self.b,'src/app.ts':b'new','dist/index.html':b'new','src/new.ts':b'added'};self.b['removed.txt']=b'remove';self.write(self.base,self.b);self.write(self.target,self.t)
 def tearDown(self):self.tmp.cleanup()
 def write(self,p,d):
  with zipfile.ZipFile(p,'w',zipfile.ZIP_DEFLATED)as z:
   for n,b in d.items():z.writestr(n,b)
 def build(self):return create(self.base,self.target,self.r/'delta',CORE,'TEST_TARGET','TEST_TARGET',allow_candidate=True)
 def test_unchanged_models_not_in_payload(self):
  m,r=self.build();self.assertEqual(r['removed'],['removed.txt']);self.assertTrue(all(x['origin']=='base'for x in m['target']['files']if x['path'].endswith('.glb')));self.assertLess(sum(p.stat().st_size for p in(self.r/'delta/payload').iterdir()),500)
 def test_source_folder_rebuild_dist_and_complete_target_hashes(self):
  m,_=self.build();delta=self.r/'delta'
  for r in m['target']['files']:
   data=(delta/'payload'/r['sha256']).read_bytes()if r['origin']=='payload'else self.b[r['folderSource']]
   self.assertEqual(data,self.t[r['path']]);self.assertEqual(H(data),r['sha256'])
 def test_no_windows_evidence_rejected_by_default(self):
  with self.assertRaises(ValueError):create(self.base,self.target,self.r/'no',CORE,'TEST','TEST')
  self.assertFalse((self.r/'no').exists())
 def test_mismatched_native_engine_evidence_rejected(self):
  p=self.r/'fake-evidence.json';p.write_text(json.dumps({'nativeTestsExecuted':True,'WindowsQAAccepted':True,'engineSha256':'0'*64,'failed':0}))
  with self.assertRaises(ValueError):create(self.base,self.target,self.r/'no',CORE,'TEST','TEST',str(p))
 def test_output_collision_not_merged(self):
  out=self.r/'delta';out.mkdir();(out/'keep').write_text('KEEP')
  with self.assertRaises(FileExistsError):self.build()
  self.assertEqual((out/'keep').read_text(),'KEEP')
 def test_relative_path_and_reserved_name_rejected(self):
  for n in ['../x','/x','C:/x','x/../y','CON.txt','a\\b','a:ads','a/','a?b','a/.','a/NUL','a/trailing.']:
   with self.assertRaises(ValueError,msg=n):safe(n)
 def test_archive_case_collision_rejected(self):
  bad=self.r/'bad.zip';self.write(bad,{'A.txt':b'a','a.txt':b'b'})
  with self.assertRaises(ValueError):inventory(bad)
 def test_input_archives_immutable(self):
  before=[H(p.read_bytes())for p in[self.base,self.target]];self.build();self.assertEqual(before,[H(p.read_bytes())for p in[self.base,self.target]])
if __name__=='__main__':unittest.main(verbosity=2)
