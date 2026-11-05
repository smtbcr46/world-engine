"""Reference filesystem tests for the PS publication algorithm; NOT native Windows execution."""
import os,json,hashlib,uuid,unittest,tempfile,shutil,subprocess,sys
from pathlib import Path
H=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
class Publisher:
 def __init__(self,rows,move=None,copy=None,mkdir=None,fallback_parent=None):self.fallback_parent=fallback_parent;self.rows=rows;self.move=move or os.rename;self.copy=copy or self.copy_closed;self.mkdir=mkdir or(lambda p:p.mkdir());self.success=False;self.preserved=[]
 def verify(self,root):
  files={p.relative_to(root).as_posix()for p in root.rglob('*')if p.is_file()}
  if files!={r['path']for r in self.rows}:raise ValueError('inventory')
  for r in self.rows:
   p=root/r['path']
   if p.is_symlink()or p.stat().st_size!=r['bytes']or H(p)!=r['sha256']:raise ValueError('hash')
 def fresh(self,parent,prefix):
  while True:
   p=parent/(prefix+uuid.uuid4().hex)
   if not p.exists():return p
 @staticmethod
 def copy_closed(src,dst):
  dst.parent.mkdir(parents=True,exist_ok=True)
  # ExitStack closes source even if destination creation fails.
  with open(src,'rb')as r:
   with open(dst,'xb')as w:shutil.copyfileobj(r,w);w.flush()
 def copy_stage(self,src,parent):
  self.verify(src);dst=self.fresh(parent,'WORLD-ENGINE_WE-03.0.2_GFX02_RC_COPY_');self.mkdir(dst)
  try:
   for r in self.rows:self.copy(src/r['path'],dst/r['path'])
   self.verify(dst);return dst
  except Exception:self.preserved.append(dst);raise
 def publish(self,src,parent,preserve=False):
  self.verify(src);os.chdir(src.parent)
  dst=parent/'WORLD-ENGINE_WE-03.0.2_GFX02_RC'
  if dst.exists():dst=self.fresh(parent,'WORLD-ENGINE_WE-03.0.2_GFX02_RC_')
  if preserve:dst=self.copy_stage(src,parent)
  else:
   try:self.move(src,dst)
   except OSError:
    if not src.exists():raise
    try:dst=self.copy_stage(src,parent)
    except Exception:
     if self.fallback_parent is None or self.fallback_parent==parent:raise
     dst=self.copy_stage(src,self.fallback_parent)
  self.verify(dst);self.success=True;return dst

def denied(*a):raise PermissionError('Injected Move Access Denied')
class Cases(unittest.TestCase):
 def setUp(self):
  self.cwd=Path.cwd();self.tmp=tempfile.TemporaryDirectory(prefix='we302-');self.parent=Path(self.tmp.name)/"Belgeler Şehir & Eren'in [test]";self.parent.mkdir();self.src=self.parent/'WE302_GFX02_UPDATE_INCOMPLETE_abc';self.src.mkdir();self.rows=[]
  for n,b in [('src/Engine.ts',b'unchanged app'),('public/a.glb',bytes(range(256))),('dist/index.html',b'production'),('.github/workflows/test.yml',b'ci')]:
   p=self.src/n;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(b);self.rows.append({'path':n,'bytes':len(b),'sha256':H(p)})
  self.before={r['path']:H(self.src/r['path'])for r in self.rows}
 def tearDown(self):os.chdir(self.cwd);self.tmp.cleanup()
 def unchanged(self):self.assertEqual(self.before,{r['path']:H(self.src/r['path'])for r in self.rows})
 def test_normal_move_revalidates_published_tree(self):
  p=Publisher(self.rows);out=p.publish(self.src,self.parent);self.assertTrue(p.success);p.verify(out);self.assertFalse(self.src.exists())
 def test_move_denied_uses_verified_copy_and_preserves_source(self):
  p=Publisher(self.rows,move=denied);out=p.publish(self.src,self.parent);p.verify(out);self.unchanged();self.assertTrue(p.success)
 def test_existing_destination_never_overwritten(self):
  existing=self.parent/'WORLD-ENGINE_WE-03.0.2_GFX02_RC';existing.mkdir();(existing/'personal.json').write_text('keep');p=Publisher(self.rows);out=p.publish(self.src,self.parent);self.assertNotEqual(out,existing);self.assertEqual((existing/'personal.json').read_text(),'keep')
 def test_move_target_race_never_overwrites_and_falls_back(self):
  def race(src,dst):dst.mkdir();(dst/'sentinel').write_text('other process');raise FileExistsError('race')
  p=Publisher(self.rows,move=race);out=p.publish(self.src,self.parent);self.assertIn('_COPY_',out.name);self.assertEqual((self.parent/'WORLD-ENGINE_WE-03.0.2_GFX02_RC'/'sentinel').read_text(),'other process');self.unchanged()
 def test_copy_permission_denied_no_success_preserves_source(self):
  p=Publisher(self.rows,move=denied,copy=denied)
  with self.assertRaises(PermissionError):p.publish(self.src,self.parent)
  self.assertFalse(p.success);self.unchanged();self.assertTrue(p.preserved)
 def test_denied_destination_uses_separate_user_fallback(self):
  fallback=self.parent/'LocalAppData';fallback.mkdir()
  def make(path):
   if path.parent==self.parent:raise PermissionError('target denied')
   path.mkdir()
  p=Publisher(self.rows,move=denied,mkdir=make,fallback_parent=fallback);out=p.publish(self.src,self.parent);self.assertEqual(out.parent,fallback);self.assertTrue(p.success);self.unchanged()
 def test_copy_corruption_rejected_after_copy(self):
  def bad(src,dst):Publisher.copy_closed(src,dst);dst.write_bytes(b'corrupt')
  p=Publisher(self.rows,move=denied,copy=bad)
  with self.assertRaises(ValueError):p.publish(self.src,self.parent)
  self.assertFalse(p.success);self.unchanged()
 def test_valid_incomplete_recovered_without_modification(self):
  p=Publisher(self.rows);out=p.publish(self.src,self.parent,preserve=True);p.verify(out);self.unchanged()
 def test_corrupt_incomplete_rejected_and_preserved(self):
  file=self.src/'src/Engine.ts';file.write_bytes(b'corrupt');p=Publisher(self.rows)
  with self.assertRaises(ValueError):p.publish(self.src,self.parent,preserve=True)
  self.assertFalse(p.success);self.assertEqual(file.read_bytes(),b'corrupt');self.assertTrue(self.src.exists())
 def test_missing_file_incomplete_rejected(self):
  (self.src/'dist/index.html').unlink();p=Publisher(self.rows)
  with self.assertRaises(ValueError):p.publish(self.src,self.parent,preserve=True)
  self.assertFalse(p.success);self.assertTrue(self.src.exists())
 def test_extras_and_personal_files_in_recovery_not_silently_deleted(self):
  (self.src/'personal.json').write_text('keep');p=Publisher(self.rows)
  with self.assertRaises(ValueError):p.publish(self.src,self.parent,preserve=True)
  self.assertEqual((self.src/'personal.json').read_text(),'keep');self.assertFalse(p.success)
 def test_stage_is_not_current_directory_at_move_time(self):
  os.chdir(self.src/'src')
  def check(src,dst):self.assertEqual(Path.cwd(),src.parent);os.rename(src,dst)
  p=Publisher(self.rows,move=check);p.publish(self.src,self.parent);self.assertTrue(p.success)
 def test_destination_create_failure_closes_source_stream(self):
  out=self.parent/'out';out.write_text('existing')
  with self.assertRaises(FileExistsError):Publisher.copy_closed(self.src/'public/a.glb',out)
  # /proc records no leaked descriptor to the source after failed CreateNew.
  if Path('/proc/self/fd').exists():
   links=[]
   for f in Path('/proc/self/fd').iterdir():
    try:links.append(os.readlink(f))
    except FileNotFoundError:pass
   self.assertNotIn(str(self.src/'public/a.glb'),links)
 def test_real_posix_permission_denial_as_unprivileged_process(self):
  # Real POSIX EACCES, not Windows ACL evidence. Child drops privileges; no ACL bypass.
  protected=self.parent/'protected';protected.mkdir();protected.chmod(0o555)
  os.chmod(self.tmp.name,0o755);self.parent.chmod(0o755)
  code="import os,sys; os.setgid(65534); os.setuid(65534)\ntry: os.mkdir(sys.argv[1]);sys.exit(2)\nexcept PermissionError: print('EACCES CONFIRMED')"
  if os.getuid()==0:
   r=subprocess.run([sys.executable,'-c',code,str(protected/'denied')],text=True,capture_output=True)
   if r.returncode!=0 and 'Invalid argument' in r.stderr:
    protected.chmod(0o755);self.skipTest('Managed runtime disallows child UID/GID transition; POSIX ACL test unavailable, injected PermissionError cases ran.')
   self.assertEqual(r.returncode,0,r.stderr);self.assertIn('EACCES CONFIRMED',r.stdout)
  else:
   with self.assertRaises(PermissionError):(protected/'denied').mkdir()
  self.assertFalse((protected/'denied').exists());protected.chmod(0o755)

if __name__=='__main__':unittest.main(verbosity=2)
