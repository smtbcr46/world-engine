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
