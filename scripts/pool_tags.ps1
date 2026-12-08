Add-Type @'
using System; using System.Runtime.InteropServices; using System.Collections.Generic;
public class Pool {
  [DllImport("ntdll.dll")] static extern int NtQuerySystemInformation(int c, IntPtr b, int l, out int r);
  public class Tag { public string Name; public long Paged; public long NonPaged; }
  public static List<Tag> Get() {
    int len = 1 << 20; IntPtr buf; int ret; int st;
    while (true) { buf = Marshal.AllocHGlobal(len); st = NtQuerySystemInformation(22, buf, len, out ret); if (st == unchecked((int)0xC0000004)) { Marshal.FreeHGlobal(buf); len = Math.Max(ret, len * 2); continue; } break; }
    var res = new List<Tag>();
    int count = Marshal.ReadInt32(buf);
    int size = 40; IntPtr p = buf + 8;
    for (int i = 0; i < count; i++) {
      IntPtr e = p + i * size;
      byte[] t = new byte[4]; Marshal.Copy(e, t, 0, 4);
      string name = System.Text.Encoding.ASCII.GetString(t);
      res.Add(new Tag { Name = name, Paged = Marshal.ReadInt64(e + 16), NonPaged = Marshal.ReadInt64(e + 32) });
    }
    Marshal.FreeHGlobal(buf); return res;
  }
}
'@
$t = [Pool]::Get()
"--- Top paginado"
$t | sort Paged -desc | select -First 15 | % { "{0}  {1,8:N0} MB" -f $_.Name, ($_.Paged/1MB) }
"--- Top nao paginado"
$t | sort NonPaged -desc | select -First 15 | % { "{0}  {1,8:N0} MB" -f $_.Name, ($_.NonPaged/1MB) }
"soma paginado {0:N0} MB, nao paginado {1:N0} MB" -f (($t | measure Paged -Sum).Sum/1MB), (($t | measure NonPaged -Sum).Sum/1MB)
