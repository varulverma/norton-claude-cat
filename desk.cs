// desk.cs: what Norton needs to know about the screen. The screens, window edges he can stand on, whether an app fills a screen,
// and how loud one app is right now. Loudness is a single number from Windows' own volume mixer; no sound is captured.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public class Room { public string Id; public bool Main, Full; public double[] All, Work; }      // one screen: left, top, right, bottom, with and without its taskbar
public class Perch { public IntPtr Window; public double Left, Right, Top; }

public static class Desk
{
    // where a drawing really is inside its picture: left, top, right, bottom
    public static int[] Ink(int[] dots, int wide)
    {
        int l = wide, t = dots.Length / wide, r = 0, b = 0;
        for (int i = 0; i < dots.Length; i++) if (((uint)dots[i] >> 24) != 0) { int x = i % wide, y = i / wide; if (x < l) l = x; if (x >= r) r = x + 1; if (y < t) t = y; if (y >= b) b = y + 1; }
        return new[] { l, t, r, b };
    }
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    delegate bool Each(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr p);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsZoomed(IntPtr h);
    [DllImport("user32.dll")] static extern int GetWindowTextLength(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
    public static string Front() { uint p; GetWindowThreadProcessId(GetForegroundWindow(), out p); try { return System.Diagnostics.Process.GetProcessById((int)p).ProcessName; } catch { return ""; } }      // the app you are using
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint Size, At; }
    [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref INPUT i);
    public static double Idle() { INPUT i = new INPUT(); i.Size = 8; GetLastInputInfo(ref i); return unchecked((uint)Environment.TickCount - i.At) / 1000.0; }      // seconds since your last key press or mouse move. Which key, nobody asks.
    public static byte[] Softer(byte[] wav, double by)      // the same sound at another volume. 16-bit WAV only.
    {
        int at = 12; while (at + 8 <= wav.Length && Encoding.ASCII.GetString(wav, at, 4) != "data") at += 8 + BitConverter.ToInt32(wav, at + 4) + (BitConverter.ToInt32(wav, at + 4) & 1);
        if (at + 8 > wav.Length || BitConverter.ToInt16(wav, 34) != 16) throw new Exception("save it as a 16-bit WAV");
        byte[] b = (byte[])wav.Clone(); int end = (int)Math.Min(wav.Length - 1, at + 8L + (uint)BitConverter.ToInt32(wav, at + 4));
        for (int i = at + 8; i < end; i += 2) { short v = (short)(BitConverter.ToInt16(b, i) * by); b[i] = (byte)v; b[i + 1] = (byte)(v >> 8); }
        return b;
    }
    public static void Show(IntPtr h) { if (IsIconic(h)) ShowWindow(h, 9); SetForegroundWindow(h); }      // to the front, back from the taskbar if it was minimised
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out RECT r, int size);
    [DllImport("dwmapi.dll")] static extern int DwmGetWindowAttribute(IntPtr h, int a, out int v, int size);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);

    public static void SetKind(IntPtr h, int style) { SetWindowLong(h, -20, GetWindowLong(h, -20) | style); }

    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int t, uint how);
    public static void Move(IntPtr h, int x, int y) { SetWindowPos(h, IntPtr.Zero, x, y, 0, 0, 0x215); }      // both ways in one step, in screen pixels
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint how);
    public static IntPtr At(int x, int y) { POINT p; p.X = x; p.Y = y; return GetAncestor(WindowFromPoint(p), 2); }      // the window you see at this point

    public static void SetThrough(IntPtr h, bool on) { int s = GetWindowLong(h, -20); SetWindowLong(h, -20, on ? s | 0x20 : s & ~0x20); }      // clicks fall through

    // The edge you see, without the shadow. Windows gives that edge in real pixels, but everything else in the scale of the main screen, so on a screen with another scale it has to be converted.
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr c);
    static RECT Frame(IntPtr h)
    {
        RECT r, seen, real; GetWindowRect(h, out r); if (DwmGetWindowAttribute(h, 9, out seen, 16) != 0) return r;
        IntPtr was = SetThreadDpiAwarenessContext(new IntPtr(-3)); GetWindowRect(h, out real); if (was != IntPtr.Zero) SetThreadDpiAwarenessContext(was);
        double k = real.R > real.L ? (double)(r.R - r.L) / (real.R - real.L) : 1;
        r.L += (int)Math.Round((seen.L - real.L) * k); r.T += (int)Math.Round((seen.T - real.T) * k); r.R += (int)Math.Round((seen.R - real.R) * k); r.B += (int)Math.Round((seen.B - real.B) * k); return r;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)] struct SCREEN { public int Size; public RECT All, Work; public int Flags; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string Name; }
    delegate bool EachScreen(IntPtr m, IntPtr dc, IntPtr r, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr dc, IntPtr clip, EachScreen f, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr m, ref SCREEN s);
    static double[] Four(RECT r) { return new double[] { r.L, r.T, r.R, r.B }; }
    public static Room[] Screens(bool look)      // every screen that is on. look: also whether a film, a game or slides fill it
    {
        List<Room> all = new List<Room>();
        EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, delegate(IntPtr m, IntPtr dc, IntPtr r, IntPtr p)
        {
            SCREEN s = new SCREEN(); s.Size = Marshal.SizeOf(typeof(SCREEN)); if (!GetMonitorInfo(m, ref s)) return true;
            all.Add(new Room { Id = s.Name, Main = (s.Flags & 1) != 0, All = Four(s.All), Work = Four(s.Work), Full = look && Filled(s.All) }); return true;
        }, IntPtr.Zero);
        return all.ToArray();
    }
    static bool Filled(RECT a) { return Fills(GetForegroundWindow(), a) || Fills(At((a.L + a.R) / 2, (a.T + a.B) / 2), a); }      // the window you use, or the one you see in the middle of that screen
    static bool Fills(IntPtr h, RECT a)
    {
        if (h == IntPtr.Zero) return false; string kind = Kind(h); if (kind == "Progman" || kind == "WorkerW" || kind == "Shell_TrayWnd") return false;
        RECT r; GetWindowRect(h, out r); return r.L == a.L && r.T == a.T && r.R == a.R && r.B == a.B;
    }
    static string Kind(IntPtr h) { StringBuilder s = new StringBuilder(80); GetClassName(h, s, 80); return s.ToString(); }
    static bool Shown(IntPtr h) { int cloaked; return IsWindowVisible(h) && !IsIconic(h) && !(DwmGetWindowAttribute(h, 14, out cloaked, 4) == 0 && cloaked != 0); }

    // Every stretch of a window's top edge that can be seen. Windows come front to back, so whatever is in front hides what is behind.
    // under: how far below the top of a screen he needs. above: how far over its taskbar.
    public static Perch[] Perches(int me, double minWidth, double under, double above, bool every)
    {
        Room[] rooms = Array.FindAll(Screens(false), delegate(Room q) { return every || q.Main; }); Array.Sort(rooms, delegate(Room p, Room q) { return p.All[0].CompareTo(q.All[0]); });
        List<Perch> found = new List<Perch>(); List<RECT> front = new List<RECT>();
        EnumWindows(delegate(IntPtr h, IntPtr p)
        {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (pid == me || !Shown(h) || GetWindowTextLength(h) == 0) return true;
            string kind = Kind(h); if (kind == "Progman" || kind == "WorkerW" || kind == "Shell_TrayWnd") return true;
            RECT r = Frame(h); if (r.R - r.L < 40 || r.B - r.T < 40) return true;
            if ((GetWindowLong(h, -20) & 0x20) != 0) return true;      // an overlay that clicks fall through: nothing to stand on, hides nothing
            if (!IsZoomed(h)) foreach (double[] s in Seen(r, front, minWidth, rooms, under, above)) found.Add(new Perch { Window = h, Left = s[0], Right = s[1], Top = r.T });
            front.Add(r); return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }
    static List<double[]> Seen(RECT r, List<RECT> front, double minWidth, Room[] rooms, double under, double above)
    {
        List<double[]> open = new List<double[]>(); 
        foreach (Room q in rooms)      // the parts of the edge that are on a screen, joined where two screens touch
        {
            if (r.T < q.Work[1] + under || r.T > q.Work[3] - above) continue; double a = Math.Max(q.All[0], r.L), b = Math.Min(q.All[2], r.R); if (b <= a) continue;
            if (open.Count > 0 && a - open[open.Count - 1][1] < 2) open[open.Count - 1][1] = Math.Max(b, open[open.Count - 1][1]); else open.Add(new double[] { a, b });
        }
        foreach (RECT f in front)
        {
            if (f.T > r.T || f.B < r.T) continue;
            List<double[]> next = new List<double[]>();
            foreach (double[] s in open)
            {
                if (f.R <= s[0] || f.L >= s[1]) { next.Add(s); continue; }
                if (f.L > s[0]) next.Add(new double[] { s[0], f.L });
                if (f.R < s[1]) next.Add(new double[] { f.R, s[1] });
            }
            open = next;
        }
        open.RemoveAll(delegate(double[] s) { return s[1] - s[0] < minWidth; }); return open;
    }
    // Where a window is now: left, top, right, bottom. Null when it is closed, minimised or maximised.
    public static double[] TopOf(IntPtr h) { if (!Shown(h) || IsZoomed(h)) return null; RECT r = Frame(h); return new double[] { r.L, r.T, r.R, r.B }; }
}

public static class Loudness
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Devices { }
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IDevices { [PreserveSig] int All(int flow, int state, out IDeviceList l); }
    static List<IMeter> mics = new List<IMeter>();
    static void FindMics()      // Windows keeps one loudness number for each microphone. Reading it opens no microphone.
    {
        List<IMeter> found = new List<IMeter>(); IDeviceList all; int n; if (((IDevices)new Devices()).All(1, 1, out all) != 0) return; all.Count(out n);
        for (int i = 0; i < n; i++) { IDevice d; object o; Guid g = typeof(IMeter).GUID; if (all.Get(i, out d) == 0 && d.Activate(ref g, 23, IntPtr.Zero, out o) == 0) found.Add((IMeter)o); }
        mics = found;
    }
    public static double You() { float top = 0, f; foreach (IMeter m in mics) if (m.Peak(out f) == 0 && f > top) top = f; return top; }      // how loud you are: 0 to 1
    [Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IDeviceList { [PreserveSig] int Count(out int n); [PreserveSig] int Get(int i, out IDevice d); }
    [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IDevice { [PreserveSig] int Activate(ref Guid id, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o); }
    [Guid("77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IManager { int a(); int b(); [PreserveSig] int Sessions(out ISessions s); }
    [Guid("E2F5BB11-0570-40CA-ACDD-3AA01277DEE8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface ISessions { [PreserveSig] int Count(out int n); [PreserveSig] int Get(int i, [MarshalAs(UnmanagedType.IUnknown)] out object s); }
    [Guid("BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface ISession { int a(); int b(); int c(); int d(); int e(); int f(); int g(); int h(); int i(); int j(); int k(); [PreserveSig] int Pid(out uint p); }
    [Guid("C02216F6-8C67-4B5B-9D00-D008E73E0064"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IMeter { [PreserveSig] int Peak(out float f); }

    static List<IMeter> meters = new List<IMeter>(), others = new List<IMeter>(); static List<uint> otherIds = new List<uint>();
    public static float OtherTop; public static uint OtherId;      // the loudest other app, only to explain a mouth that stays shut
    // Find the app's entries in the mixer, on every output that is plugged in. Slow (tens of ms), so call it now and then.
    public static int Find(int[] pids)
    {
        List<IMeter> found = new List<IMeter>(), rest = new List<IMeter>(); List<uint> ids = new List<uint>(); IDeviceList all; int n;
        if (((IDevices)new Devices()).All(0, 1, out all) != 0) return 0; all.Count(out n);
        for (int i = 0; i < n; i++)
        {
            IDevice d; if (all.Get(i, out d) != 0) continue; object o; Guid g = typeof(IManager).GUID; if (d.Activate(ref g, 23, IntPtr.Zero, out o) != 0) continue;
            ISessions s; int m; if (((IManager)o).Sessions(out s) != 0) continue; s.Count(out m);
            for (int j = 0; j < m; j++) { object x; uint pid; if (s.Get(j, out x) != 0) continue; ((ISession)x).Pid(out pid); if (Array.IndexOf(pids, (int)pid) >= 0) found.Add((IMeter)x); else { rest.Add((IMeter)x); ids.Add(pid); } }
        }
        meters = found; others = rest; otherIds = ids; FindMics(); return found.Count;
    }
    public static double Now() { float top = 0, f; foreach (IMeter m in meters) if (m.Peak(out f) == 0 && f > top) top = f; for (int i = 0; i < others.Count; i++) if (others[i].Peak(out f) == 0 && f > OtherTop) { OtherTop = f; OtherId = otherIds[i]; } return top; }      // 0 to 1
}
