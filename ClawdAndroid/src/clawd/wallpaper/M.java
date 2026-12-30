package clawd.wallpaper;

/** Math that Scene uses, under names that the Windows version has too (see ClawdWindows/M.cs). */
final class M {
    static final double PI = Math.PI;
    static double sin(double x) { return Math.sin(x); }
    static double cos(double x) { return Math.cos(x); }
    static double atan2(double y, double x) { return Math.atan2(y, x); }
    static double sqrt(double x) { return Math.sqrt(x); }
    static double pow(double x, double y) { return Math.pow(x, y); }
    static double floor(double x) { return Math.floor(x); }
    static double abs(double x) { return Math.abs(x); }
    static double min(double a, double b) { return Math.min(a, b); }
    static double max(double a, double b) { return Math.max(a, b); }
    static int imax(int a, int b) { return Math.max(a, b); }
    static double hypot(double x, double y) { return Math.sqrt(x * x + y * y); }
    /** Halves go away from zero, as in Swift. */
    static int round(double x) { return (int) (x < 0 ? -Math.floor(-x + 0.5) : Math.floor(x + 0.5)); }
    /** The same "random" number from 0 to 1 for the same input. */
    static double hash(int a, int b) {
        long x = a * 374761393L + b * 668265263L;
        x = (x ^ (x >>> 13)) * 1274126177L;
        x ^= x >>> 16;
        return (x & 0xFFFFFF) / (double) 0x1000000;
    }
}
