// desk.cs: what Norton needs to know about the screen. Window edges he can stand on, whether an app is full screen,
// and how loud one app is right now. Loudness is a single number from Windows' own volume mixer; no sound is captured.
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public class Perch { public IntPtr Window; public double Left, Right, Top; }

public static class Desk
{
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
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int i);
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

    static RECT Frame(IntPtr h) { RECT r; if (DwmGetWindowAttribute(h, 9, out r, 16) != 0) GetWindowRect(h, out r); return r; }      // the edge you see, without the shadow
    static string Kind(IntPtr h) { StringBuilder s = new StringBuilder(80); GetClassName(h, s, 80); return s.ToString(); }
    static bool Shown(IntPtr h) { int cloaked; return IsWindowVisible(h) && !IsIconic(h) && !(DwmGetWindowAttribute(h, 14, out cloaked, 4) == 0 && cloaked != 0); }

    // Every stretch of a window's top edge that can be seen. Windows come front to back, so whatever is in front hides what is behind.
    public static Perch[] Perches(int me, double minWidth, double minTop, double maxTop)
    {
        List<Perch> found = new List<Perch>(); List<RECT> front = new List<RECT>();
        EnumWindows(delegate(IntPtr h, IntPtr p)
        {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (pid == me || !Shown(h) || GetWindowTextLength(h) == 0) return true;
            string kind = Kind(h); if (kind == "Progman" || kind == "WorkerW" || kind == "Shell_TrayWnd") return true;
            RECT r = Frame(h); if (r.R - r.L < 40 || r.B - r.T < 40) return true;
            if ((GetWindowLong(h, -20) & 0x20) != 0) return true;      // an overlay that clicks fall through: nothing to stand on, hides nothing
            if (!IsZoomed(h) && r.T >= minTop && r.T <= maxTop) foreach (double[] s in Seen(r, front, minWidth)) found.Add(new Perch { Window = h, Left = s[0], Right = s[1], Top = r.T });
            front.Add(r); return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }
    static List<double[]> Seen(RECT r, List<RECT> front, double minWidth)
    {
        List<double[]> open = new List<double[]>(); open.Add(new double[] { Math.Max(0, r.L), Math.Min(GetSystemMetrics(0), r.R) });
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

    public static bool FullScreen()      // a film, a game or slides fill the main screen
    {
        IntPtr h = GetForegroundWindow(); if (h == IntPtr.Zero) return false;
        string kind = Kind(h); if (kind == "Progman" || kind == "WorkerW" || kind == "Shell_TrayWnd") return false;
        RECT r; GetWindowRect(h, out r); return r.L == 0 && r.T == 0 && r.R == GetSystemMetrics(0) && r.B == GetSystemMetrics(1);
    }
}

public static class Loudness
{
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Devices { }
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown), ComImport] interface IDevices { [PreserveSig] int All(int flow, int state, out IDeviceList l); }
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
        meters = found; others = rest; otherIds = ids; return found.Count;
    }
    public static double Now() { float top = 0, f; foreach (IMeter m in meters) if (m.Peak(out f) == 0 && f > top) top = f; for (int i = 0; i < others.Count; i++) if (others[i].Peak(out f) == 0 && f > OtherTop) { OtherTop = f; OtherId = otherIds[i]; } return top; }      // 0 to 1
}
