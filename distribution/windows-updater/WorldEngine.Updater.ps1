#Requires -Version 5.1
param([string]$BaseFolder,[string]$BaseZip,[string]$OutputParent,[string]$RecoveryFolder,[string]$PackagePath,[string]$ConfigPath,[switch]$NoUI,[string]$ResultPath)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2.0
$WEEngineVersion='1.0.0'
if($env:OS -ne 'Windows_NT'){throw 'WE_UPDATER_PLATFORM: Windows gereklidir.'}
if(-not ('WorldEngineUpdaterV1.IO' -as [type])){
 $nativeSource=@'
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.ComponentModel;
using System.Security.Cryptography;
using Microsoft.Win32.SafeHandles;
namespace WorldEngineUpdaterV1 {
 public sealed class Node {public string Path; public string Name; public bool Directory; public bool Reparse;}
 public static class IO {
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern uint GetFullPathNameW(string p,uint n,StringBuilder b,IntPtr f);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern uint GetFileAttributesW(string p);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool CreateDirectoryW(string p,IntPtr s);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool RemoveDirectoryW(string p);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool DeleteFileW(string p);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool MoveFileExW(string a,string b,uint flags);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern SafeFileHandle CreateFileW(string p,uint access,uint share,IntPtr s,uint creation,uint flags,IntPtr t);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileSizeEx(SafeFileHandle h,out long n);
  [StructLayout(LayoutKind.Sequential,CharSet=CharSet.Unicode)] struct FindData {public uint attributes;public System.Runtime.InteropServices.ComTypes.FILETIME c,a,w;public uint high,low,reserved0,reserved1;[MarshalAs(UnmanagedType.ByValTStr,SizeConst=260)] public string name;[MarshalAs(UnmanagedType.ByValTStr,SizeConst=14)]public string alt;}
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr FindFirstFileW(string p,out FindData d);
  [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern bool FindNextFileW(IntPtr h,out FindData d);
  [DllImport("kernel32.dll",SetLastError=true)] static extern bool FindClose(IntPtr h);
  static Exception Error(string operation,string path){int code=Marshal.GetLastWin32Error();return new Win32Exception(code,operation+": "+path+" | Win32="+code+" "+new Win32Exception(code).Message);}
  public static string Full(string p){
   if(String.IsNullOrWhiteSpace(p))throw new ArgumentException("Empty path");
   if(p.StartsWith(@"\\?\UNC\",StringComparison.OrdinalIgnoreCase))p=@"\\"+p.Substring(8);
   else if(p.StartsWith(@"\\?\"))p=p.Substring(4);
   if(p.StartsWith(@"\\.\")||p.StartsWith(@"\??\"))throw new ArgumentException("Device paths rejected");
   StringBuilder b=new StringBuilder(32768);uint n=GetFullPathNameW(p,(uint)b.Capacity,b,IntPtr.Zero);if(n==0)throw Error("FullPath",p);if(n>=32760)throw new PathTooLongException(p);
   string r=b.ToString();if(!(r.Length>2&&r[1]==':')&&!r.StartsWith(@"\\"))throw new ArgumentException("Expected drive or UNC path");
   while(r.EndsWith(@"\")&&r.Length>3)r=r.Substring(0,r.Length-1);return r;
  }
  public static string Native(string p){p=Full(p);return p.StartsWith(@"\\")?@"\\?\UNC\"+p.Substring(2):@"\\?\"+p;}
  public static string Join(string p,string rel){return Full(Full(p)+@"\"+rel.Replace('/', '\\'));}
  public static string Parent(string p){p=Full(p);int i=p.LastIndexOf('\\');if(i<2)return p;return i==2?p.Substring(0,3):p.Substring(0,i);}
  public static uint Attributes(string p){uint a=GetFileAttributesW(Native(p));if(a==UInt32.MaxValue){int e=Marshal.GetLastWin32Error();if(e==2||e==3)return UInt32.MaxValue;throw Error("Attributes",p);}return a;}
  public static bool Exists(string p){return Attributes(p)!=UInt32.MaxValue;}
  public static bool IsDirectory(string p){uint a=Attributes(p);return a!=UInt32.MaxValue&&(a&16)!=0;}
  public static void NewDirectory(string p){if(!CreateDirectoryW(Native(p),IntPtr.Zero))throw Error("CreateDirectory exclusive",p);}
  public static void EnsureDirectory(string p){p=Full(p);if(Exists(p)){if(!IsDirectory(p))throw new IOException("Not a directory: "+p);return;}string parent=Parent(p);if(parent==p)throw new IOException("Root unavailable: "+p);EnsureDirectory(parent);NewDirectory(p);}
  public static void RemoveEmptyDirectory(string p){if(!RemoveDirectoryW(Native(p)))throw Error("Remove probe",p);}
  public static void DeleteOwnFile(string p){if(!DeleteFileW(Native(p)))throw Error("Delete probe",p);}
  public static void MoveExclusive(string a,string b){if(!MoveFileExW(Native(a),Native(b),0))throw Error("Rename (no replace, no cross-volume copy)",a+" -> "+b);}
  static FileStream Open(string p,uint access,uint share,uint create,FileAccess mode){SafeFileHandle h=CreateFileW(Native(p),access,share,IntPtr.Zero,create,0x08000000,IntPtr.Zero);if(h.IsInvalid){h.Dispose();throw Error("Open",p);}try{return new FileStream(h,mode,131072,false);}catch{h.Dispose();throw;}}
  public static FileStream Read(string p){return Open(p,0x80000000,1,3,FileAccess.Read);}
  public static FileStream Create(string p){EnsureDirectory(Parent(p));return Open(p,0x40000000,0,1,FileAccess.Write);}
  public static FileStream SessionLock(string p){return Open(p,0xC0000000,0,4,FileAccess.ReadWrite);}
  public static string Hash(string p){using(FileStream s=Read(p))using(SHA256 h=SHA256.Create()){return BitConverter.ToString(h.ComputeHash(s)).Replace("-","").ToLowerInvariant();}}
  public static long Length(string p){using(FileStream s=Read(p)){return s.Length;}}
  public static string ReadText(string p){using(FileStream f=Read(p))using(StreamReader r=new StreamReader(f,new UTF8Encoding(false,true),true)){return r.ReadToEnd();}}
  public static void WriteNew(string p,string text){using(FileStream s=Create(p)){byte[] b=new UTF8Encoding(false,true).GetBytes(text);s.Write(b,0,b.Length);s.Flush(true);}}
  public static void Append(string p,string text){using(FileStream s=Open(p,0x40000000,1,4,FileAccess.Write)){s.Seek(0,SeekOrigin.End);byte[] b=new UTF8Encoding(false,true).GetBytes(text);s.Write(b,0,b.Length);s.Flush(true);}}
  public static void Copy(string a,string b){using(FileStream r=Read(a))using(FileStream w=Create(b)){r.CopyTo(w);w.Flush(true);}}
  public static void CopyStream(Stream r,string b){using(r)using(FileStream w=Create(b)){r.CopyTo(w);w.Flush(true);}}
  public static Node[] Children(string p){
   List<Node> result=new List<Node>();FindData d;IntPtr h=FindFirstFileW(Native(p)+@"\*",out d);
   if(h==new IntPtr(-1)){int e=Marshal.GetLastWin32Error();if(e==2)return result.ToArray();throw Error("Enumerate",p);}
   try{do{if(d.name=="."||d.name=="..")continue;result.Add(new Node{Path=Join(p,d.name),Name=d.name,Directory=(d.attributes&16)!=0,Reparse=(d.attributes&1024)!=0});}while(FindNextFileW(h,out d));int error=Marshal.GetLastWin32Error();if(error!=18)throw new Win32Exception(error,"Enumerate: "+p);}
   finally{FindClose(h);}return result.ToArray();
  }
  public static string[] Files(string root){List<string> files=new List<string>();Stack<string> dirs=new Stack<string>();dirs.Push(Full(root));while(dirs.Count>0){foreach(Node n in Children(dirs.Pop())){if(n.Directory){if(n.Reparse)throw new IOException("Directory link/cloud placeholder rejected: "+n.Path);dirs.Push(n.Path);}else files.Add(n.Path);}}return files.ToArray();}
 }
}

'@
 Add-Type -TypeDefinition $nativeSource -Language CSharp
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
function Get-WEHash([string]$path){return [WorldEngineUpdaterV1.IO]::Hash($path)}
function Assert-WERel([string]$rel){
 if(!$rel -or $rel.StartsWith('/') -or $rel.Contains('\') -or $rel.Contains(':') -or $rel -match '[\x00-\x1f<>"|?*]'){throw "Guvenli olmayan manifest yolu: $rel"}
 foreach($part in $rel.Split('/')){if(!$part -or $part -in @('.','..') -or $part.Length -gt 255 -or $part.EndsWith('.') -or $part.EndsWith(' ') -or $part -match '^(?i:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\.|$)'){throw "Guvenli olmayan yol bileseni: $rel"}}
}
function Write-WEEvent($c,[string]$message,[string]$kind='INFO'){
 $row=@{utc=[DateTime]::UtcNow.ToString('o');engine='1.0.0';phase=$c.Phase;kind=$kind;message=$message;transaction=$c.Transaction;manifest=$c.ManifestHash}
 $line=ConvertTo-Json -InputObject $row -Compress -Depth 6
 Write-Host ("[{0}] {1}" -f $c.Phase,$message)
 # Event and journal handles close on each append; journal is outside app data.
 [WorldEngineUpdaterV1.IO]::Append($c.Log,$line+[Environment]::NewLine)
 if($c.Journal){[WorldEngineUpdaterV1.IO]::Append($c.Journal,$line+[Environment]::NewLine)}
}
function Set-WEPhase($c,[string]$phase){$c.Phase=$phase;Write-WEEvent $c $phase}
function Assert-WEFile([string]$path,$r){
 if(![WorldEngineUpdaterV1.IO]::Exists($path) -or [WorldEngineUpdaterV1.IO]::IsDirectory($path)){throw "Eksik/erisilemeyen dosya: $path"}
 if([WorldEngineUpdaterV1.IO]::Length($path) -ne [long]$r.bytes -or (Get-WEHash $path) -ne $r.sha256){throw "Boyut/SHA256 uyusmazligi: $path"}
}
function Assert-WETree($c,[string]$root){
 $root=[WorldEngineUpdaterV1.IO]::Full($root)
 $files=@([WorldEngineUpdaterV1.IO]::Files($root));if($files.Count -ne $c.Manifest.target.files.Count){throw "Hedef dosya sayisi uyusmuyor: $($files.Count)/$($c.Manifest.target.files.Count) | $root"}
 foreach($file in $files){$rel=$file.Substring($root.Length+1).Replace('\','/');if(!$c.Expected.ContainsKey($rel)){throw "Beklenmeyen hedef dosyasi: $rel"}}
 foreach($r in $c.Manifest.target.files){Assert-WEFile ([WorldEngineUpdaterV1.IO]::Join($root,$r.path)) $r}
}
function Get-WELocalParent(){
 $p=[WorldEngineUpdaterV1.IO]::Join([Environment]::GetFolderPath('LocalApplicationData'),'WORLD-ENGINE/Versions');[WorldEngineUpdaterV1.IO]::EnsureDirectory($p);return $p
}
function Assert-WEWritable([string]$parent){
 if(![WorldEngineUpdaterV1.IO]::IsDirectory($parent)){throw "Hedef ust klasor erisilemiyor: $parent"}
 $p=[WorldEngineUpdaterV1.IO]::Join($parent,('WE_UPDATER_PROBE_'+[guid]::NewGuid().ToString('N')))
 [WorldEngineUpdaterV1.IO]::NewDirectory($p)
 $file=[WorldEngineUpdaterV1.IO]::Join($p,'probe');[WorldEngineUpdaterV1.IO]::WriteNew($file,'probe');[WorldEngineUpdaterV1.IO]::DeleteOwnFile($file);[WorldEngineUpdaterV1.IO]::RemoveEmptyDirectory($p)
 return [WorldEngineUpdaterV1.IO]::Full($parent)
}
function Get-WEParent($c,[string]$preferred){
 try{return (Assert-WEWritable $preferred)}catch{Write-WEEvent $c ('Hedef yazma denetimi reddedildi: '+$_.Exception.Message) 'WARNING';$local=Get-WELocalParent;Write-WEEvent $c ('Kullanici klasoru deneniyor: '+$local) 'WARNING';return (Assert-WEWritable $local)}
}
function New-WETransaction($c,[string]$parent){
 $id=[guid]::NewGuid().ToString('N');$root=[WorldEngineUpdaterV1.IO]::Join($parent,('WE_UPDATER_INCOMPLETE_'+$id));[WorldEngineUpdaterV1.IO]::NewDirectory($root)
 $c.Transaction=$id;$c.Control=$root;$c.Journal=[WorldEngineUpdaterV1.IO]::Join($root,'journal.jsonl');$c.Data=[WorldEngineUpdaterV1.IO]::Join($root,'app')
 $c.Lock=[WorldEngineUpdaterV1.IO]::SessionLock([WorldEngineUpdaterV1.IO]::Join($root,'session.lock'));[WorldEngineUpdaterV1.IO]::NewDirectory($c.Data)
 [WorldEngineUpdaterV1.IO]::WriteNew([WorldEngineUpdaterV1.IO]::Join($root,'transaction.json'),(ConvertTo-Json -InputObject @{format=1;id=$id;engine='1.0.0';manifest=$c.ManifestHash;release=$c.Manifest.releaseId;data='app'} -Compress))
 Write-WEEvent $c ('Transaction olusturuldu: '+$root)
}
function Read-WEManifest($c,[string]$config){
 $c.ConfigPath=[WorldEngineUpdaterV1.IO]::Full($config);$envelope=ConvertFrom-Json ([WorldEngineUpdaterV1.IO]::ReadText($c.ConfigPath))
 if($envelope.format -ne 1 -or $envelope.engineVersion -ne '1.0.0'){throw 'Desteklenmeyen motor/paket surumu.'}
 if((Get-WEHash $c.EnginePath) -ne $envelope.engineSha256){throw 'Motor SHA256 uyusmazligi.'}
 Assert-WERel $envelope.manifestPath
 $c.ManifestPath=[WorldEngineUpdaterV1.IO]::Join($c.Package,$envelope.manifestPath);$c.ManifestHash=Get-WEHash $c.ManifestPath
 if($c.ManifestHash -ne $envelope.manifestSha256){throw 'Manifest SHA256 uyusmazligi.'}
 # Legacy binding is optional for future releases. It pins the original GFX02 delta metadata when present.
 if($envelope.PSObject.Properties.Name -contains 'legacyManifest'){
  Assert-WERel $envelope.legacyManifest.path
  if((Get-WEHash ([WorldEngineUpdaterV1.IO]::Join($c.Package,$envelope.legacyManifest.path))) -ne $envelope.legacyManifest.sha256){throw 'Orijinal delta manifesti degismis/eksik.'}
 }
 $c.Manifest=ConvertFrom-Json ([WorldEngineUpdaterV1.IO]::ReadText($c.ManifestPath));$m=$c.Manifest
 if($m.schemaVersion -ne 1 -or $m.engineMajor -ne 1 -or $m.releaseId -notmatch '^[A-Za-z0-9._-]{1,100}$'){throw 'Gecersiz manifest semasi/surum kimligi.'}
 Assert-WERel $m.target.directoryName
 if($m.target.directoryName -notmatch '^[A-Za-z0-9._-]{1,100}$'){throw 'Gecersiz hedef klasor adi.'}
 if($m.target.files.Count -lt 1){throw 'Bos hedef manifesti.'}
 $c.Expected=@{};$sourceNames=@{}
 foreach($r in $m.target.files){Assert-WERel $r.path;if($c.Expected.ContainsKey($r.path)){throw "Hedef isim cakismasi: $($r.path)"};$c.Expected[$r.path]=$true
  if($r.sha256 -notmatch '^[a-f0-9]{64}$' -or [long]$r.bytes -lt 0 -or $r.origin -notin @('base','payload')){throw 'Gecersiz hedef kaydi.'}
  if($r.origin -eq 'base'){Assert-WERel $r.folderSource;Assert-WERel $r.archiveSource}
 }
 foreach($r in $m.source.files){Assert-WERel $r.path;if($sourceNames.ContainsKey($r.path)){throw 'Kaynak isim cakismasi.'};$sourceNames[$r.path]=$true;if($r.sha256 -notmatch '^[a-f0-9]{64}$' -or [long]$r.bytes -lt 0){throw 'Gecersiz kaynak kaydi.'}}
 if($m.source.archive.sha256 -notmatch '^[a-f0-9]{64}$'){throw 'Kaynak ZIP SHA gecersiz.'}
}
function Test-WEBase($c){
 Set-WEPhase $c 'BASE_VERIFY'
 if($c.BaseFolder){foreach($r in $c.Manifest.source.files){$p=[WorldEngineUpdaterV1.IO]::Join($c.BaseFolder,$r.path);Assert-WEFile $p $r}}
 elseif($c.BaseZip){Assert-WEFile $c.BaseZip $c.Manifest.source.archive}
 else{throw 'Gecerli kaynak klasor veya orijinal ZIP gerekli.'}
 Write-WEEvent $c 'Kaynak dogrulandi; kaynakta yazma/silme yapilmadi.'
}
function Test-WEPayload($c){
 Set-WEPhase $c 'DELTA_VERIFY';$seen=@{}
 foreach($r in $c.Manifest.target.files){if($r.origin -ne 'payload'){continue};$path=[WorldEngineUpdaterV1.IO]::Join($c.Package,('payload/'+$r.sha256));if(!$seen.ContainsKey($r.sha256)){Assert-WEFile $path $r;$seen[$r.sha256]=[long]$r.bytes}elseif($seen[$r.sha256] -ne [long]$r.bytes){throw 'Ayni payload hash icin boyut cakismasi.'}}
 Write-WEEvent $c ('Delta bloblari dogrulandi: '+$seen.Count)
}
function Apply-WEFiles($c){
 Set-WEPhase $c 'FILE_APPLY';$zip=$null;$zipStream=$null
 try{
  $entries=@{}
  if($c.BaseZip){$zipStream=[WorldEngineUpdaterV1.IO]::Read($c.BaseZip);$zip=[IO.Compression.ZipArchive]::new($zipStream,[IO.Compression.ZipArchiveMode]::Read,$true)
   foreach($e in $zip.Entries){$name=$e.FullName.Replace('\','/');if($name.EndsWith('/')){Assert-WERel $name.TrimEnd('/');continue};Assert-WERel $name;if($entries.ContainsKey($name)){throw 'Kaynak ZIP isim cakismasi.'};if((($e.ExternalAttributes -shr 16) -band 61440) -eq 40960){throw 'Kaynak ZIP symlink reddedildi.'};$entries[$name]=$e}
  }
  foreach($r in $c.Manifest.target.files){$to=[WorldEngineUpdaterV1.IO]::Join($c.Data,$r.path)
   if($r.origin -eq 'payload'){$from=[WorldEngineUpdaterV1.IO]::Join($c.Package,('payload/'+$r.sha256));Assert-WEFile $from $r;[WorldEngineUpdaterV1.IO]::Copy($from,$to)}
   elseif($c.BaseFolder){$from=[WorldEngineUpdaterV1.IO]::Join($c.BaseFolder,$r.folderSource);Assert-WEFile $from $r;[WorldEngineUpdaterV1.IO]::Copy($from,$to)}
   else{if(!$entries.ContainsKey($r.archiveSource)){throw "ZIP dosyasi eksik: $($r.archiveSource)"};[WorldEngineUpdaterV1.IO]::CopyStream($entries[$r.archiveSource].Open(),$to)}
  }
 }finally{if($zip){$zip.Dispose()};if($zipStream){$zipStream.Dispose()}}
}
function Save-WEReceipt($c,[string]$path,[string]$method){
 $receipt=@{format=1;state='COMMITTED';engine='1.0.0';transaction=$c.Transaction;manifest=$c.ManifestHash;release=$c.Manifest.releaseId;path=$path;files=$c.Manifest.target.files.Count;method=$method;verifiedUtc=[DateTime]::UtcNow.ToString('o')}
 [WorldEngineUpdaterV1.IO]::WriteNew([WorldEngineUpdaterV1.IO]::Join($c.Control,'COMMITTED.json'),(ConvertTo-Json -InputObject $receipt -Depth 8))
 Write-WEEvent $c ('COMMITTED: '+$path)
}
function Copy-WEPublication($c,[string]$from,[string]$parent){
 Assert-WETree $c $from
 # Copy commit keeps an explicit control container; app/ is not advertised as installed before receipt + FINAL_VERIFY.
 $copyRoot=[WorldEngineUpdaterV1.IO]::Join($parent,($c.Manifest.target.directoryName+'_RECOVERED_'+[guid]::NewGuid().ToString('N')))
 [WorldEngineUpdaterV1.IO]::NewDirectory($copyRoot);$data=[WorldEngineUpdaterV1.IO]::Join($copyRoot,'app');[WorldEngineUpdaterV1.IO]::NewDirectory($data)
 [WorldEngineUpdaterV1.IO]::WriteNew([WorldEngineUpdaterV1.IO]::Join($copyRoot,'INCOMPLETE.json'),(ConvertTo-Json -Compress -InputObject @{state='INCOMPLETE';manifest=$c.ManifestHash;source=$from}))
 Write-WEEvent $c ('Kopya henuz yayinda degil: '+$copyRoot)
 try{foreach($r in $c.Manifest.target.files){$source=[WorldEngineUpdaterV1.IO]::Join($from,$r.path);Assert-WEFile $source $r;[WorldEngineUpdaterV1.IO]::Copy($source,[WorldEngineUpdaterV1.IO]::Join($data,$r.path))};Assert-WETree $c $data}
 catch{Write-WEEvent $c ('Yarim kopya korundu; kurulum olarak kullanmayin: '+$copyRoot) 'ERROR';throw}
 return $data
}
function Publish-WE($c,[string]$from,[switch]$PreserveSource){
 Set-WEPhase $c 'PUBLISH';$from=[WorldEngineUpdaterV1.IO]::Full($from);Assert-WETree $c $from
 $outside=[WorldEngineUpdaterV1.IO]::Full([IO.Path]::GetTempPath());Set-Location -LiteralPath $outside;[Environment]::CurrentDirectory=$outside
 $parent=Get-WEParent $c $c.OutputParent;$dest=[WorldEngineUpdaterV1.IO]::Join($parent,$c.Manifest.target.directoryName)
 if([WorldEngineUpdaterV1.IO]::Exists($dest)){$dest=[WorldEngineUpdaterV1.IO]::Join($parent,($c.Manifest.target.directoryName+'_'+[guid]::NewGuid().ToString('N')))}
 $method='RENAME';$copy=[bool]$PreserveSource
 if(!$copy){try{[WorldEngineUpdaterV1.IO]::MoveExclusive($from,$dest)}catch{Write-WEEvent $c ('Rename reddedildi: '+$_.Exception.ToString()+' | kaynak='+$from+' | hedef='+$dest) 'WARNING';if(![WorldEngineUpdaterV1.IO]::IsDirectory($from)){throw 'Rename sonrasi kaynak yok; basari bildirilmedi.'};$copy=$true}}
 if($copy){$method='VERIFIED_COPY';try{$dest=Copy-WEPublication $c $from $parent}catch{Write-WEEvent $c ('Kopya reddedildi: '+$_.Exception.Message) 'WARNING';$alternate=Get-WELocalParent;if([string]::Equals($parent,$alternate,[StringComparison]::OrdinalIgnoreCase)){throw};$dest=Copy-WEPublication $c $from $alternate};Write-WEEvent $c ('Kurtarma kaynagi korundu: '+$from)}
 Set-WEPhase $c 'FINAL_VERIFY';Assert-WETree $c $dest
 # Receipt is outside app/ and written only after final verification. No application-owned file is changed.
 if($method -eq 'VERIFIED_COPY'){[WorldEngineUpdaterV1.IO]::WriteNew([WorldEngineUpdaterV1.IO]::Join([WorldEngineUpdaterV1.IO]::Parent($dest),'COMMITTED.json'),(ConvertTo-Json -Compress -InputObject @{state='COMMITTED';manifest=$c.ManifestHash;path=$dest;files=$c.Manifest.target.files.Count}));[WorldEngineUpdaterV1.IO]::DeleteOwnFile([WorldEngineUpdaterV1.IO]::Join([WorldEngineUpdaterV1.IO]::Parent($dest),'INCOMPLETE.json'))}
 Save-WEReceipt $c $dest $method
 return $dest
}
function Find-WERecovery($c,[string]$parent){
 if(![WorldEngineUpdaterV1.IO]::IsDirectory($parent)){return $null}
 foreach($item in [WorldEngineUpdaterV1.IO]::Children($parent)){
  if(!$item.Directory -or $item.Reparse){continue}
  if($item.Name -like 'WE_UPDATER_INCOMPLETE_*'){
   $lock=$null
   try{
    if([WorldEngineUpdaterV1.IO]::Exists([WorldEngineUpdaterV1.IO]::Join($item.Path,'COMMITTED.json'))){continue}
    $meta=ConvertFrom-Json ([WorldEngineUpdaterV1.IO]::ReadText([WorldEngineUpdaterV1.IO]::Join($item.Path,'transaction.json')));if($meta.manifest -ne $c.ManifestHash){continue}
    $lock=[WorldEngineUpdaterV1.IO]::SessionLock([WorldEngineUpdaterV1.IO]::Join($item.Path,'session.lock'))
    $app=[WorldEngineUpdaterV1.IO]::Join($item.Path,'app');Assert-WETree $c $app
    # Keep this lock held through the whole recovery copy; never rename an existing recovery source.
    return @{Data=$app;Lock=$lock;Control=$item.Path}
   }catch{if($lock){$lock.Dispose()};Write-WEEvent $c ('Kurtarma kullanilmadi, kaynak korundu: '+$item.Path+' | '+$_.Exception.Message) 'WARNING'}
  }else{
   foreach($pattern in $c.Manifest.legacyRecoveryPatterns){if($item.Name -like $pattern){try{Assert-WETree $c $item.Path;return @{Data=$item.Path;Lock=$null;Control=$item.Path}}catch{Write-WEEvent $c ('Eski yarim klasor reddedildi/korundu: '+$item.Path+' | '+$_.Exception.Message) 'WARNING'};break}}
  }
 }
 return $null
}
function New-WEContext([string]$package,[string]$engine){
 $temp=[WorldEngineUpdaterV1.IO]::Full([IO.Path]::GetTempPath());$log=[WorldEngineUpdaterV1.IO]::Join($temp,('WORLD_ENGINE_UPDATER_'+[guid]::NewGuid().ToString('N')+'.jsonl'))
 return @{Phase='BOOTSTRAP';Log=$log;Journal=$null;Transaction=$null;Control=$null;Data=$null;Lock=$null;ManifestHash=$null;Manifest=$null;Expected=@{};Package=[WorldEngineUpdaterV1.IO]::Full($package);EnginePath=$engine;BaseFolder=$null;BaseZip=$null;OutputParent=$null;ConfigPath=$null}
}
function Invoke-WorldEngineUpdate([string]$Package,[string]$Config,[string]$Folder,[string]$Zip,[string]$Output,[string]$Recovery,[bool]$Interactive=$true,[string]$Engine){
 $savedLocation=(Get-Location).Path;$savedCwd=[Environment]::CurrentDirectory
 $c=New-WEContext $Package $Engine;$recoveryLock=$null;$result=$null
 try{
  Write-WEEvent $c ('Motor 1.0.0 | gunluk='+$c.Log)
  Read-WEManifest $c $Config
  if(!$Folder -and !$Zip){if(!$Interactive){throw 'NoUI icin BaseFolder veya BaseZip zorunlu.'};Add-Type -AssemblyName System.Windows.Forms;$choice=[Windows.Forms.MessageBox]::Show('Kurulu kaynak klasoru icin Evet; orijinal ZIP icin Hayir.','WORLD ENGINE Guncelleyici',[Windows.Forms.MessageBoxButtons]::YesNoCancel);if($choice -eq 'Cancel'){throw 'Islem iptal edildi.'};if($choice -eq 'Yes'){$d=New-Object Windows.Forms.FolderBrowserDialog;try{$d.Description='package.json bulunan eski surum klasorunu secin';if($d.ShowDialog() -ne 'OK'){throw 'Secim iptal edildi.'};$Folder=$d.SelectedPath}finally{$d.Dispose()}}else{$d=New-Object Windows.Forms.OpenFileDialog;try{$d.Filter='ZIP (*.zip)|*.zip';if($d.ShowDialog() -ne 'OK'){throw 'Secim iptal edildi.'};$Zip=$d.FileName}finally{$d.Dispose()}}}
  if($Folder){$c.BaseFolder=[WorldEngineUpdaterV1.IO]::Full($Folder);$preferred=[WorldEngineUpdaterV1.IO]::Parent($c.BaseFolder)}else{$c.BaseZip=[WorldEngineUpdaterV1.IO]::Full($Zip);$preferred=[WorldEngineUpdaterV1.IO]::Parent($c.BaseZip)}
  if($Output){$preferred=[WorldEngineUpdaterV1.IO]::Full($Output)}
  Test-WEBase $c
  Test-WEPayload $c
  Set-WEPhase $c 'STAGING'
  if($c.BaseFolder -and ([string]::Equals($preferred,$c.BaseFolder,[StringComparison]::OrdinalIgnoreCase) -or $preferred.StartsWith($c.BaseFolder+'\',[StringComparison]::OrdinalIgnoreCase))){throw 'Hedef eski kaynak klasorunun icinde olamaz; kaynak korunuyor.'}
  $c.OutputParent=Get-WEParent $c $preferred
  $found=$null
  if($Recovery){$data=[WorldEngineUpdaterV1.IO]::Full($Recovery);Assert-WETree $c $data;$found=@{Data=$data;Lock=$null;Control=$null}}
  else{try{$found=Find-WERecovery $c $preferred}catch{Write-WEEvent $c ('Kurtarma taramasi yapilamadi: '+$_.Exception.Message) 'WARNING'}}
  New-WETransaction $c $c.OutputParent
  if($found){$recoveryLock=$found.Lock;Write-WEEvent $c ('Dogrulanmis kurtarma kopyalanacak: '+$found.Data);Set-WEPhase $c 'HASH_VERIFY';Assert-WETree $c $found.Data;$dest=Publish-WE $c $found.Data -PreserveSource}
  else{Apply-WEFiles $c;Set-WEPhase $c 'HASH_VERIFY';Assert-WETree $c $c.Data;$dest=Publish-WE $c $c.Data}
  Write-WEEvent $c ('BASARILI: '+$dest+' | dosya='+$c.Manifest.target.files.Count)
  $result=@{success=$true;exitCode=0;phase='COMMITTED';path=$dest;log=$c.Log;transaction=$c.Control;manifest=$c.ManifestHash;files=$c.Manifest.target.files.Count}
  if($Interactive){try{Start-Process explorer.exe -ArgumentList ('"'+$dest+'"')}catch{Write-WEEvent $c ('Explorer acilamadi: '+$_.Exception.Message) 'WARNING'}}
 }catch{
  $codes=@{BOOTSTRAP=10;BASE_VERIFY=20;DELTA_VERIFY=21;STAGING=30;FILE_APPLY=31;HASH_VERIFY=40;PUBLISH=50;FINAL_VERIFY=51}
  $message=$_.Exception.ToString();try{Write-WEEvent $c $message 'ERROR';if($c.Control){Write-WEEvent $c ('Yarim islem korundu; kurulum degildir: '+$c.Control) 'ERROR'}}catch{Write-Host $message;Write-Host 'Gunluk yazilamadi.'}
  $result=@{success=$false;exitCode=$codes[$c.Phase];phase=$c.Phase;error=$message;log=$c.Log;transaction=$c.Control;manifest=$c.ManifestHash}
 }finally{if($c.Lock){$c.Lock.Dispose()};if($recoveryLock){$recoveryLock.Dispose()};if([WorldEngineUpdaterV1.IO]::IsDirectory($savedLocation)){Set-Location -LiteralPath $savedLocation};if([WorldEngineUpdaterV1.IO]::IsDirectory($savedCwd)){[Environment]::CurrentDirectory=$savedCwd}}
 return $result
}
# Dot-sourcing imports the identical production functions for native Windows tests; no mock publication engine.
if($MyInvocation.InvocationName -ne '.'){
 $pkg=if($PackagePath){$PackagePath}elseif($env:WE_UPDATER_PACKAGE){$env:WE_UPDATER_PACKAGE}else{$PSScriptRoot}
 $engine=if($env:WE_UPDATER_ENGINE){$env:WE_UPDATER_ENGINE}else{$PSCommandPath}
 $config=if($ConfigPath){$ConfigPath}elseif($env:WE_UPDATER_CONFIG){$env:WE_UPDATER_CONFIG}else{[WorldEngineUpdaterV1.IO]::Join($pkg,'updater-package.json')}
 if(!$BaseFolder -and $env:WE_UPDATER_BASE){$BaseFolder=$env:WE_UPDATER_BASE}
 if(!$OutputParent -and $env:WE_UPDATER_OUTPUT){$OutputParent=$env:WE_UPDATER_OUTPUT}
 $quiet=$NoUI.IsPresent -or $env:WE_UPDATER_NONINTERACTIVE -eq '1'
 $result=Invoke-WorldEngineUpdate $pkg $config $BaseFolder $BaseZip $OutputParent $RecoveryFolder (!$quiet) $engine
 if($ResultPath){[WorldEngineUpdaterV1.IO]::WriteNew($ResultPath,(ConvertTo-Json -Depth 8 -InputObject $result))}
 if($env:WE_UPDATER_RESULT){[WorldEngineUpdaterV1.IO]::WriteNew($env:WE_UPDATER_RESULT,(ConvertTo-Json -Depth 8 -InputObject $result))}
 exit $result.exitCode
}
