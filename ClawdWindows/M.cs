using System;

namespace Clawd {
/// <summary>Math that Scene uses, under the names of the Android version's M.java.</summary>
static class M {
    public const double PI = Math.PI;
    public static double sin(double x) { return Math.Sin(x); }
    public static double cos(double x) { return Math.Cos(x); }
    public static double atan2(double y, double x) { return Math.Atan2(y, x); }
    public static double sqrt(double x) { return Math.Sqrt(x); }
    public static double pow(double x, double y) { return Math.Pow(x, y); }
    public static double floor(double x) { return Math.Floor(x); }
    public static double abs(double x) { return Math.Abs(x); }
    public static double min(double a, double b) { return Math.Min(a, b); }
    public static double max(double a, double b) { return Math.Max(a, b); }
    public static int imax(int a, int b) { return Math.Max(a, b); }
    public static double hypot(double x, double y) { return Math.Sqrt(x * x + y * y); }
    public static int round(double x) { return (int)(x < 0 ? -Math.Floor(-x + 0.5) : Math.Floor(x + 0.5)); }
    public static double hash(int a, int b) {
        unchecked {
            ulong x = (ulong)(a * 374761393L + b * 668265263L);
            x = (x ^ (x >> 13)) * 1274126177UL;
            x ^= x >> 16;
            return (x & 0xFFFFFF) / (double)0x1000000;
        }
    }
}
}
