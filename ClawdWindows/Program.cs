// Clawd Wallpaper for Windows 10 and 11. Written in C# 5, so that the compiler that comes with Windows can build it.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Clawd {
static class Native {
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct BitmapInfo { public int Size, Width, Height; public short Planes, BitCount; public int Compression, SizeImage, XPels, YPels, ClrUsed, ClrImportant, Colors; }
    public delegate bool EnumProc(IntPtr window, IntPtr data);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string cls, string title);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string cls, string title);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc proc, IntPtr data);
    [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr w, int msg, IntPtr wp, IntPtr lp, int flags, int ms, out IntPtr result);
    [DllImport("user32.dll", SetLastError = true)] public static extern IntPtr SetParent(IntPtr child, IntPtr parent);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr w, IntPtr after, int x, int y, int cx, int cy, int flags);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr w, int index);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr w, int index, int value);
    [DllImport("user32.dll", SetLastError = true)] public static extern bool SetLayeredWindowAttributes(IntPtr w, int key, byte alpha, int flags);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr w, out Rect r);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr w);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr w, StringBuilder name, int max);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr w);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr w, IntPtr dc);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr icon);
    [DllImport("gdi32.dll")] public static extern int SetStretchBltMode(IntPtr dc, int mode);
    [DllImport("gdi32.dll")] public static extern int StretchDIBits(IntPtr dc, int x, int y, int w, int h, int sx, int sy, int sw, int sh, int[] bits, ref BitmapInfo info, int usage, int rop);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SystemParametersInfo(int action, int param, string value, int flags);
}

/// <summary>With "--log file", notes what the app finds and does, for when the wallpaper doesn't show.</summary>
static class Log {
    public static string File;
    public static int Way; // which way to attach, while testing
    public static void Add(string line) { if (File != null) System.IO.File.AppendAllText(File, line + "\r\n"); }
    public static string Describe(IntPtr w) {
        if (w == IntPtr.Zero) return "none";
        var name = new StringBuilder(64);
        Native.GetClassName(w, name, 64);
        Native.Rect r;
        Native.GetWindowRect(w, out r);
        return string.Format("{0:X} {1} style {2:X8} ex {3:X8} at {4},{5} to {6},{7}", w.ToInt64(), name, Native.GetWindowLong(w, -16), Native.GetWindowLong(w, -20), r.Left, r.Top, r.Right, r.Bottom);
    }
    public static void Tree(IntPtr parent, string indent) {
        for (IntPtr w = Native.FindWindowEx(parent, IntPtr.Zero, null, null); w != IntPtr.Zero; w = Native.FindWindowEx(parent, w, null, null)) { Add(indent + Describe(w)); if (indent.Length < 6) Tree(w, indent + "  "); }
    }
}

/// <summary>The place between the desktop picture and its icons. Windows has no public way there; this is the one that wallpaper apps use.</summary>
sealed class Desktop {
    public IntPtr Parent, Icons, Picture;
    /// <summary>From Windows 11 24H2 on, the icons and the picture are both inside Progman, and we go between them.</summary>
    public bool Raised;

    public static Desktop Find() {
        var d = new Desktop();
        IntPtr progman = Native.FindWindow("Progman", null), ignored;
        if (progman == IntPtr.Zero) return null;
        Native.SendMessageTimeout(progman, 0x052C, new IntPtr(0xD), new IntPtr(1), 0, 1000, out ignored); // makes the WorkerW behind the icons
        d.Raised = (Native.GetWindowLong(progman, -20) & 0x00200000) != 0;
        if (d.Raised) {
            d.Parent = progman;
            d.Icons = Native.FindWindowEx(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
            d.Picture = Native.FindWindowEx(progman, IntPtr.Zero, "WorkerW", null);
            return d.Icons == IntPtr.Zero ? null : d;
        }
        Native.EnumWindows((w, data) => {
            if (Native.FindWindowEx(w, IntPtr.Zero, "SHELLDLL_DefView", null) != IntPtr.Zero) {
                IntPtr behind = Native.FindWindowEx(IntPtr.Zero, w, "WorkerW", null);
                if (behind != IntPtr.Zero) d.Parent = behind;
            }
            return true;
        }, IntPtr.Zero);
        return d.Parent == IntPtr.Zero ? null : d;
    }
}

/// <summary>Clawd on one display.</summary>
sealed class Wallpaper : NativeWindow {
    readonly Rectangle area;
    readonly Scene scene;
    readonly int zoom;
    Native.BitmapInfo info;

    public Wallpaper(Rectangle display, Desktop desktop) {
        area = display;
        zoom = Math.Max(1, (int)Math.Round(Math.Min(display.Width, display.Height) / 288.0));
        scene = new Scene((display.Width + zoom - 1) / zoom, (display.Height + zoom - 1) / zoom);
        info.Size = 40; info.Width = scene.w; info.Height = -scene.h; info.Planes = 1; info.BitCount = 32;

        // Click-through, never in front, not in the taskbar or Alt+Tab.
        if (Log.Way == 1) { // made as a child from the start, inside Progman or the old WorkerW
            CreateHandle(new CreateParams { Caption = "Clawd Wallpaper", Parent = desktop.Parent, Width = display.Width, Height = display.Height, Style = 0x40000000, ExStyle = 0x08000000 | 0x20 | 0x80000 });
            Log.Add("attributes " + Native.SetLayeredWindowAttributes(Handle, 0, 255, 2) + " error " + Marshal.GetLastWin32Error());
        } else if (Log.Way == 2) { // inside the window that holds the picture
            CreateHandle(new CreateParams { Caption = "Clawd Wallpaper", Parent = desktop.Raised ? desktop.Picture : desktop.Parent, Width = display.Width, Height = display.Height, Style = 0x40000000, ExStyle = 0x08000000 | 0x20 });
        } else {
        CreateHandle(new CreateParams { Caption = "Clawd Wallpaper", X = display.X, Y = display.Y, Width = display.Width, Height = display.Height, Style = unchecked((int)0x80000000), ExStyle = 0x08000000 | 0x80 | 0x20 | 0x80000 });
        Native.SetLayeredWindowAttributes(Handle, 0, 255, 2);
        Native.SetWindowLong(Handle, -16, 0x40000000); // a child window
        IntPtr was = Native.SetParent(Handle, desktop.Parent);
        Log.Add("SetParent " + was + " error " + Marshal.GetLastWin32Error());
        }
        Native.Rect origin;
        Native.GetWindowRect(desktop.Parent, out origin);
        bool placed = Native.SetWindowPos(Handle, desktop.Raised && Log.Way != 2 ? desktop.Icons : IntPtr.Zero, display.X - origin.Left, display.Y - origin.Top, display.Width, display.Height, 0x0010 | 0x0040 | 0x0020);
        if (desktop.Raised && Log.Way != 2 && desktop.Picture != IntPtr.Zero) Native.SetWindowPos(desktop.Picture, Handle, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010);
        if (Log.File != null) { Log.Add("way " + Log.Way + ", placed " + placed + ", me " + Log.Describe(Handle)); Log.Add("Progman " + Log.Describe(Native.FindWindow("Progman", null))); Log.Tree(Native.FindWindow("Progman", null), "  "); }
    }

    int draws, hides;
    public bool Alive { get { return Handle != IntPtr.Zero && Native.IsWindow(Handle); } }

    /// <summary>True while a maximized or full-screen window hides this display. Then nothing is drawn, to save the battery.</summary>
    bool Hidden() {
        IntPtr front = Native.GetForegroundWindow();
        if (front == IntPtr.Zero) return false;
        var name = new StringBuilder(64);
        Native.GetClassName(front, name, 64);
        if (name.ToString() == "Progman" || name.ToString() == "WorkerW") return false;
        Rectangle work = Screen.FromRectangle(area).WorkingArea;
        Native.Rect r;
        return Native.GetWindowRect(front, out r) && r.Left <= work.Left && r.Top <= work.Top && r.Right >= work.Right && r.Bottom >= work.Bottom;
    }

    public void Draw(double time) {
        if (Hidden()) { if (hides++ % 50 == 0) Log.Add("hidden by " + Log.Describe(Native.GetForegroundWindow())); return; }
        Point p = Cursor.Position; // Clawd watches the pointer
        bool here = area.Contains(p);
        scene.pointerX = here ? (p.X - area.X) / (double)zoom : -1;
        scene.pointerY = here ? (p.Y - area.Y) / (double)zoom : -1;
        scene.render(time);
        IntPtr dc = Native.GetDC(Handle);
        if (dc == IntPtr.Zero) return;
        Native.SetStretchBltMode(dc, 3); // no smoothing: the pixels stay crisp
        int lines = Native.StretchDIBits(dc, 0, 0, scene.w * zoom, scene.h * zoom, 0, 0, scene.w, scene.h, scene.px, ref info, 0, 0x00CC0020);
        Native.ReleaseDC(Handle, dc);
        if (draws++ % 50 == 0) Log.Add("drew " + lines + " lines, front " + Log.Describe(Native.GetForegroundWindow()));
    }
}

sealed class App : ApplicationContext {
    const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run", OwnKey = @"Software\ClawdWallpaper", Name = "ClawdWallpaper";
    readonly List<Wallpaper> walls = new List<Wallpaper>();
    readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer { Interval = 42 };
    readonly NotifyIcon tray = new NotifyIcon();
    readonly ToolStripMenuItem pause = new ToolStripMenuItem("Pause"), login = new ToolStripMenuItem("Open at sign-in");
    readonly Stopwatch clock = Stopwatch.StartNew();
    double time = 2, last;   // starts just before the first visitor
    bool locked, rebuild = true;
    double nextTry;

    public App(bool quiet) {
        pause.Click += delegate { pause.Checked = !pause.Checked; };
        login.Click += delegate { OpenAtSignIn = !OpenAtSignIn; };
        var quit = new ToolStripMenuItem("Quit");
        quit.Click += delegate { ExitThread(); };
        tray.ContextMenuStrip = new ContextMenuStrip();
        tray.ContextMenuStrip.Items.AddRange(new ToolStripItem[] { pause, login, new ToolStripSeparator(), quit });
        tray.ContextMenuStrip.Opening += delegate { login.Checked = OpenAtSignIn; };
        tray.Text = "Clawd Wallpaper";
        tray.Icon = MakeIcon();
        tray.Visible = true;
        SystemEvents.DisplaySettingsChanged += delegate { rebuild = true; };
        SystemEvents.SessionSwitch += (s, e) => {
            if (e.Reason == SessionSwitchReason.SessionLock) locked = true;
            if (e.Reason == SessionSwitchReason.SessionUnlock) locked = false;
        };
        timer.Tick += delegate { Tick(); };
        timer.Start();
        if (OpenAtSignIn) OpenAtSignIn = true; // the app may have been moved
        else if (!quiet) Offer();
    }

    void Tick() {
        double now = clock.Elapsed.TotalSeconds, step = Math.Min(now - last, 0.1);
        last = now;
        if (now >= nextTry && (rebuild || walls.Count == 0 || !walls.TrueForAll(w => w.Alive))) { // also after Explorer restarts
            nextTry = now + 2;
            Build();
        }
        if (pause.Checked || locked) return;
        time += step;
        foreach (Wallpaper w in walls) w.Draw(time);
    }

    void Build() {
        Clear();
        Desktop desktop = Desktop.Find();
        Log.Add(desktop == null ? "no desktop found" : "raised " + desktop.Raised + ", parent " + Log.Describe(desktop.Parent) + ", icons " + Log.Describe(desktop.Icons) + ", picture " + Log.Describe(desktop.Picture));
        if (desktop == null) return; // Explorer isn't up yet: try again
        foreach (Screen screen in Screen.AllScreens) walls.Add(new Wallpaper(screen.Bounds, desktop));
        rebuild = false;
    }

    void Clear() {
        foreach (Wallpaper w in walls) if (w.Alive) w.DestroyHandle();
        walls.Clear();
    }

    static bool OpenAtSignIn {
        get { using (RegistryKey k = Registry.CurrentUser.OpenSubKey(RunKey)) return k != null && k.GetValue(Name) != null; }
        set {
            using (RegistryKey k = Registry.CurrentUser.CreateSubKey(RunKey)) {
                if (value) k.SetValue(Name, "\"" + Application.ExecutablePath + "\""); else k.DeleteValue(Name, false);
            }
        }
    }

    /// <summary>Asked once. Without it, the wallpaper is gone after a restart.</summary>
    static void Offer() {
        using (RegistryKey k = Registry.CurrentUser.CreateSubKey(OwnKey)) {
            if (k.GetValue("Asked") != null) return;
            k.SetValue("Asked", 1);
        }
        if (MessageBox.Show("Open Clawd Wallpaper by itself when you sign in?\n\nYou can change this from its icon by the clock at any time.", "Clawd Wallpaper", MessageBoxButtons.YesNo, MessageBoxIcon.Question) == DialogResult.Yes) OpenAtSignIn = true;
    }

    static Icon MakeIcon() {
        using (var b = new Bitmap(36, 36)) {
            using (Graphics g = Graphics.FromImage(b)) {
                var body = new SolidBrush(Color.FromArgb(0xD9, 0x77, 0x57));
                foreach (int[] r in new[] { new[] { 3, 4, 12, 8 }, new[] { 1, 8, 16, 2 }, new[] { 4, 12, 1, 2 }, new[] { 6, 12, 1, 2 }, new[] { 11, 12, 1, 2 }, new[] { 13, 12, 1, 2 } }) g.FillRectangle(body, r[0] * 2, r[1] * 2, r[2] * 2, r[3] * 2);
                g.FillRectangle(Brushes.Black, 10, 12, 2, 4);
                g.FillRectangle(Brushes.Black, 24, 12, 2, 4);
            }
            IntPtr handle = b.GetHicon();
            Icon icon = (Icon)Icon.FromHandle(handle).Clone();
            return icon;
        }
    }

    protected override void ExitThreadCore() {
        timer.Stop();
        Clear();
        tray.Visible = false;
        Native.SystemParametersInfo(20, 0, null, 0); // Windows draws the person's own picture again
        base.ExitThreadCore();
    }
}

static class Program {
    [STAThread]
    static int Main(string[] args) {
        if (args.Length == 2 && args[0] == "--hash") { File.WriteAllLines(args[1], Hashes()); return 0; } // to compare with the other versions
        int log = Array.IndexOf(args, "--log"), way = Array.IndexOf(args, "--way");
        if (log >= 0 && log + 1 < args.Length) Log.File = Path.GetFullPath(args[log + 1]);
        if (way >= 0 && way + 1 < args.Length) Log.Way = int.Parse(args[way + 1]);
        bool first;
        using (new Mutex(true, "ClawdWallpaper", out first)) {
            if (!first) return 0;
            Application.EnableVisualStyles();
            Application.Run(new App(Array.IndexOf(args, "--quiet") >= 0));
        }
        return 0;
    }

    static IEnumerable<string> Hashes() {
        foreach (int[] size in new[] { new[] { 512, 288 }, new[] { 270, 585 }, new[] { 640, 427 } }) {
            var scene = new Scene(size[0], size[1]);
            var frame = new byte[size[0] * size[1] * 4];
            using (var sha = SHA256.Create()) {
                for (int i = 0; i <= 150; i++) { scene.render(i * 0.4987 + 0.013); Buffer.BlockCopy(scene.px, 0, frame, 0, frame.Length); sha.TransformBlock(frame, 0, frame.Length, null, 0); }
                sha.TransformFinalBlock(frame, 0, 0);
                yield return size[0] + "x" + size[1] + " " + BitConverter.ToString(sha.Hash).Replace("-", "").ToLowerInvariant();
            }
        }
    }
}
}
