# Captures the store build (tools/store/app) frame by frame. Called by make_store.py.
#
#   capture.ps1 -OutDir tools/out/store/frames -Size 390 [-SlotMs 600] [-SyncLine 60] [-TimeoutS 90]
#
# No clicks and no keys: the app plays its timeline by itself, and PrintWindow reads the simulator
# window even when other windows cover it. The app starts with a magenta screen crossed by two black
# guide lines: the capture finds the watch screen there (Size x Size pixels, its origin SyncLine pixels
# before the lines), then times the end of the magenta. From then on the app
# shows one frame every SlotMs, and the capture grabs each one at 85 % of its slot (a frame shows 60 to
# 250 ms after its slot starts), until the yellow end screen.
# Writes f0000.png... (the screen only) and times.txt (slot, ms after the start).
param(
    [Parameter(Mandatory = $true)][string]$OutDir,
    [Parameter(Mandatory = $true)][int]$Size,
    [int]$SlotMs = 600,
    [int]$SyncLine = 60,
    [int]$TimeoutS = 90,
    [int]$MaxSlots = 1200
)
$ErrorActionPreference = "Stop"
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class StoreCapture {
    delegate bool EnumProc(IntPtr h, IntPtr p);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr hdc, int flags);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    struct RECT { public int Left, Top, Right, Bottom; }

    public static IntPtr FindSimulator() {
        IntPtr found = IntPtr.Zero;
        EnumWindows(delegate (IntPtr h, IntPtr p) {
            if (!IsWindowVisible(h)) return true;
            StringBuilder sb = new StringBuilder(256);
            GetWindowText(h, sb, 256);
            if (sb.ToString().StartsWith("CIQ Simulator")) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    static Bitmap Grab(IntPtr h) {
        RECT r;
        GetClientRect(h, out r);
        Bitmap bmp = new Bitmap(Math.Max(1, r.Right), Math.Max(1, r.Bottom), PixelFormat.Format24bppRgb);
        using (Graphics g = Graphics.FromImage(bmp)) {
            IntPtr hdc = g.GetHdc();
            PrintWindow(h, hdc, 3);    // PW_CLIENTONLY | PW_RENDERFULLCONTENT
            g.ReleaseHdc(hdc);
        }
        return bmp;
    }

    static bool Near(byte[] px, int i, int r, int g, int b) {
        return Math.Abs(px[i + 2] - r) < 12 && Math.Abs(px[i + 1] - g) < 12 && Math.Abs(px[i] - b) < 12;
    }

    static byte[] Pixels(Bitmap bmp, out int stride) {
        BitmapData d = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
        stride = d.Stride;
        byte[] px = new byte[d.Stride * bmp.Height];
        Marshal.Copy(d.Scan0, px, 0, px.Length);
        bmp.UnlockBits(d);
        return px;
    }

    // Bounding box of the pixels of one colour.
    static Rectangle FindBox(Bitmap bmp, int r, int g, int b) {
        int stride;
        byte[] px = Pixels(bmp, out stride);
        int x0 = int.MaxValue, y0 = int.MaxValue, x1 = -1, y1 = -1;
        for (int y = 0; y < bmp.Height; y++) {
            for (int x = 0; x < bmp.Width; x++) {
                if (Near(px, y * stride + x * 3, r, g, b)) {
                    if (x < x0) x0 = x;
                    if (x > x1) x1 = x;
                    if (y < y0) y0 = y;
                    if (y > y1) y1 = y;
                }
            }
        }
        return x1 < 0 ? Rectangle.Empty : new Rectangle(x0, y0, x1 - x0 + 1, y1 - y0 + 1);
    }

    // True when 9 points of the inner part of the round screen all have this colour.
    static bool IsColor(Bitmap bmp, Rectangle box, int r, int g, int b) {
        int stride;
        byte[] px = Pixels(bmp, out stride);
        for (int i = -1; i <= 1; i++) {
            for (int j = -1; j <= 1; j++) {
                int x = box.X + box.Width / 2 + i * box.Width / 4;
                int y = box.Y + box.Height / 2 + j * box.Height / 4;
                if (!Near(px, y * stride + x * 3, r, g, b)) return false;
            }
        }
        return true;
    }

    static double Ms(Stopwatch sw) { return sw.Elapsed.TotalMilliseconds; }

    public static string Run(string outDir, int slotMs, int timeoutS, int maxSlots, int size, int syncLine) {
        IntPtr h = FindSimulator();
        if (h == IntPtr.Zero) throw new Exception("The Connect IQ simulator window is not open.");
        Stopwatch sw = Stopwatch.StartNew();

        // 1. The magenta sync screen: where the watch screen is.
        Rectangle box = Rectangle.Empty;
        while (box.Width < 100) {
            if (Ms(sw) > timeoutS * 1000) throw new Exception("No magenta sync screen: is the store build running?");
            Thread.Sleep(40);
            using (Bitmap b = Grab(h)) box = FindBox(b, 255, 0, 255);
        }
        Thread.Sleep(300);    // the window may still be settling after the device change
        using (Bitmap b = Grab(h)) {
            box = FindBox(b, 255, 0, 255);
            // The bezel picture hides the edge of the round screen: the exact origin comes from the
            // two black guide lines of the sync screen, syncLine pixels from its left and top edges.
            int stride;
            byte[] px = Pixels(b, out stride);
            int lx = -1, ly = -1;
            for (int x = box.X; x < box.Right && lx < 0; x++)
                if (Near(px, (box.Y + box.Height / 2) * stride + x * 3, 0, 0, 0)) lx = x;
            for (int y = box.Y; y < box.Bottom && ly < 0; y++)
                if (Near(px, y * stride + (box.X + box.Width / 2) * 3, 0, 0, 0)) ly = y;
            if (lx < 0 || ly < 0) throw new Exception("No guide lines on the sync screen.");
            Rectangle exact = new Rectangle(lx - syncLine, ly - syncLine, size, size);
            if (Math.Abs(exact.X - box.X) > 4 || Math.Abs(exact.Y - box.Y) > 4 || Math.Abs(box.Width - size) > 4)
                throw new Exception(string.Format("Screen at {0} by the magenta, {1} by the guide lines", box, exact));
            box = exact;
        }

        // 2. The end of the sync screen starts the timeline.
        double lastSync = Ms(sw), firstOther;
        while (true) {
            double a = Ms(sw);
            bool sync;
            using (Bitmap b = Grab(h)) sync = IsColor(b, box, 255, 0, 255);
            double mid = (a + Ms(sw)) / 2;
            if (!sync) { firstOther = mid; break; }
            lastSync = mid;
            if (Ms(sw) > timeoutS * 1000) throw new Exception("The sync screen never ended.");
        }
        double start = (lastSync + firstOther) / 2;

        // 3. One grab at 85 % of each slot, up to the yellow end screen.
        List<Bitmap> frames = new List<Bitmap>();
        List<double> times = new List<double>();
        Rectangle all = new Rectangle(0, 0, box.Width, box.Height);
        for (int i = 0; i < maxSlots; i++) {
            double target = start + i * slotMs + slotMs * 0.85;
            while (Ms(sw) < target - 12) Thread.Sleep(4);
            while (Ms(sw) < target) { }
            double a = Ms(sw);
            Bitmap crop;
            using (Bitmap b = Grab(h)) crop = b.Clone(box, PixelFormat.Format24bppRgb);
            times.Add((a + Ms(sw)) / 2 - start);
            frames.Add(crop);
            if (IsColor(crop, all, 255, 255, 0)) break;
        }

        Directory.CreateDirectory(outDir);
        foreach (string f in Directory.GetFiles(outDir, "f*.png")) File.Delete(f);
        StringBuilder log = new StringBuilder();
        for (int i = 0; i < frames.Count; i++) {
            frames[i].Save(Path.Combine(outDir, string.Format("f{0:D4}.png", i)), ImageFormat.Png);
            frames[i].Dispose();
            log.AppendLine(string.Format(System.Globalization.CultureInfo.InvariantCulture, "{0} {1:F1}", i, times[i]));
        }
        File.WriteAllText(Path.Combine(outDir, "times.txt"), log.ToString());
        return string.Format("screen {0}x{1} at {2},{3}; {4} slots captured", box.Width, box.Height, box.X, box.Y, frames.Count);
    }
}
"@
[StoreCapture]::SetProcessDPIAware() | Out-Null
[StoreCapture]::Run([System.IO.Path]::GetFullPath($OutDir), $SlotMs, $TimeoutS, $MaxSlots, $Size, $SyncLine)
