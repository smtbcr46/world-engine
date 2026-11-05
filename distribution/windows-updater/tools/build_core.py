"""Rebuild the fixed-version runtime from the shipped native/template sources. No app build."""
from pathlib import Path
import hashlib,re,argparse

def build(root):
 native=(root/'src/WorldEngine.NativeIO.cs').read_text(encoding='utf-8-sig');template=(root/'src/WorldEngine.Updater.template.ps1').read_text(encoding='utf-8-sig');engine=b'\xef\xbb\xbf'+template.replace('__NATIVE_SOURCE__',native).replace('\n','\r\n').encode('utf-8')
 (root/'WorldEngine.Updater.ps1').write_bytes(engine);h=hashlib.sha256(engine).hexdigest();cmd=(root/'GUNCELLE.cmd').read_text(encoding='ascii');cmd,n=re.subn(r"(if\(\$h -ne ')[a-f0-9]{64}",lambda m:m.group(1)+h,cmd)
 if n!=1:raise ValueError('Expected one immutable engine pin in the launcher')
 (root/'GUNCELLE.cmd').write_bytes(cmd.replace('\n','\r\n').encode('ascii'));return h
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1]);print(build(p.parse_args().root))
