// Made by port.sh from ClawdAndroid/src/clawd/wallpaper/Scene.java. Change that file, not this one.
namespace Clawd {

/**
 * Clawd on plain black. Things turn up one at a time and Clawd reacts to each. A port of ClawdWallpaper/Sources/Scene.swift.
 *
 * Positions are in "units": one unit is one Clawd pixel, x = 0 is the middle, y = 0 is the floor, y goes up.
 * ClawdWindows/Scene.cs is made from this file by ClawdWindows/port.sh, so keep to what both languages share.
 */
public sealed class Scene {
    static readonly int BUTTERFLY = 0, BALL = 1, BUG = 2, STAR = 3, SAUCER = 4, RAIN = 5, GHOST = 6, BALLOON = 7, COFFEE = 8, DISCO = 9, CAT = 10, ROCKET = 11, SNOW = 12, BUBBLES = 13, FLOWER = 14, GIFT = 15, FIREWORKS = 16, SKATE = 17, CAKE = 18, NIGHT = 19;
    static readonly int OPEN = 0, HAPPY = 1, WIDE = 2, SAD = 3, SHUT = 4;
    static readonly double[] LENGTHS = {10, 8, 9, 8.5, 10, 11.5, 9.5, 10, 9, 10.5, 10, 10, 11, 9, 10.5, 9.5, 11, 9, 10, 11};
    static readonly double REST = 3, CYCLE = 257;
    static readonly int BLACK = -16777216;

    public readonly int w, h;
    /** One pixel each, 0xAARRGGBB, always opaque. */
    public readonly int[] px;
    /** Where the pointer or finger is, in scene pixels from the top left. Clawd watches it between acts. Below 0: nowhere. */
    public double pointerX = -1, pointerY = -1;

    readonly int s, floorY;
    readonly double edge;

    // Clawd's pose, set anew for each frame.
    double poseX, lift, squash, armL, armR, lookX, lookY;
    int eyes;
    bool walking, dangling;

    public Scene(int width, int height) {
        w = width; h = height;
        bool portrait = height > width;
        s = M.imax(2, portrait ? width / 48 : height / 72);
        floorY = (int) (height * (portrait ? 0.68 : 0.63));
        edge = width / (double) (2 * s) + 9; // just out of sight
        px = new int[width * height];
    }

    public static double start(int act) {
        double t = 0;
        for (int a = 0; a <= act; a++) { t += REST; if (a < act) t += LENGTHS[a]; }
        return t;
    }

    public void render(double time) {
        for (int i = 0; i < px.Length; i++) px[i] = BLACK;
        poseX = 0; lift = 0; squash = 0; armL = 4; armR = 4; lookX = 0; lookY = 0; eyes = OPEN; walking = false; dangling = false;
        double t = time % CYCLE, u = 0;
        int act = -1;
        for (int a = 0; a < LENGTHS.Length; a++) if (t >= start(a) && t < start(a) + LENGTHS[a]) { act = a; u = t - start(a); }
        if (act == BUTTERFLY) butterfly(u);
        else if (act == BALL) ball(u);
        else if (act == BUG) bug(u);
        else if (act == STAR) star(u);
        else if (act == SAUCER) saucer(u);
        else if (act == RAIN) rain(u);
        else if (act == GHOST) ghost(u);
        else if (act == BALLOON) balloon(u);
        else if (act == COFFEE) coffee(u);
        else if (act == DISCO) disco(u);
        else if (act == CAT) cat(u);
        else if (act == ROCKET) rocket(u);
        else if (act == SNOW) snow(u);
        else if (act == BUBBLES) bubbles(u);
        else if (act == FLOWER) flower(u);
        else if (act == GIFT) gift(u);
        else if (act == FIREWORKS) fireworks(u);
        else if (act == SKATE) skate(u);
        else if (act == CAKE) cake(u);
        else if (act == NIGHT) night(u);
        else { idle(); clawd(time); }
    }

    // Acts

    void idle() {
        if (pointerX < 0 || pointerY < 0) return;
        double dx = (pointerX - w / 2.0) / s, dy = (floorY - pointerY) / s - 7;
        toward(dx, dy + 7);
        if (M.hypot(dx, dy) < 9) eyes = HAPPY; // the pointer is petting it
    }

    /** Flutters in, lands on Clawd's head, then gets waved goodbye. */
    void butterfly(double u) {
        double fx = edge * (1 - ease(u, 0, 3.4)) + 9 * M.sin(u * 1.9), fy = 17 + 4 * M.sin(u * 2.7);
        double landed = ease(u, 3.2, 4.2), leaving = ease(u, 7, 9.8);
        double x = fx + (0 - fx) * landed, y = fy + (12.6 - fy) * landed;
        x = x - (edge + 4) * leaving;
        y = y + 14 * leaving + 3 * M.sin(u * 4) * M.min(1, leaving * 4);
        toward(x, y);
        bool resting = u > 4.2 && u < 7;
        if (resting) { lookX = 0; lookY = 1; if (u > 5) eyes = HAPPY; }
        if (u > 7.4 && u < 9.4) armR = wave(u);
        clawd(u);
        bool open = resting ? M.sin(u * 3) > -0.2 : (int) (u * 11) % 2 == 0;
        glow(x, y, 9, 90, 120, 255, 0.22);
        sprite(open ? new string[] {"pp...pp", "pbp.pbp", "pbbkbbp", ".pbkbp.", ".ppkpp.", ".p...p."} : new string[] {"..p.p..", "..pkp..", "..bkb..", "..pkp..", "...k..."}, x, y);
        if (!resting) for (int k = 1; k < 7; k++) add(x + 3 + k * (leaving > 0 ? 0.9 : 1.1), y - 1 + M.sin(u * 9 + k * 2.0), 140, 170, 255, 0.7 - k * 0.1);
    }

    /** Bounces in; Clawd heads it three times and knocks it away. */
    void ball(double u) {
        double[] hits = {2.0, 2.9, 3.8, 4.7};
        double top = 13, x, y, q;
        if (u < 1.2) { q = (u / 0.6) % 1; x = edge * (1 - u / 2); y = 3 + 36 * q * (1 - q); }
        else if (u < 2) { q = (u - 1.2) / 0.8; x = edge * (1 - u / 2); y = 3 + (top - 3) * q + 28 * q * (1 - q); }
        else if (u < 4.7) { q = ((u - 2) / 0.9) % 1; x = M.sin((u - 2) / 0.9 * M.PI) * 1.5; y = top + 40 * q * (1 - q); }
        else { q = u - 4.7; x = edge * q / 1.3; y = top + 26 * q - 22 * q * q; }
        for (int i = 0; i < 4; i++) {
            lift = M.max(lift, hop(u, hits[i] - 0.22, 0.44, i == 3 ? 5 : 1.6));
            if (u > hits[i] - 0.4 && u < hits[i] - 0.22) squash = 1;
        }
        y += u >= 1.9 && u < 4.8 ? lift * 0.5 : 0;
        toward(x, y);
        if (u > 4.6 && u < 5) { armL = 1; armR = 1; }
        if (u > 6) { eyes = HAPPY; lookX = 0; lookY = 0; lift = M.max(hop(u, 6.2, 0.5, 4), hop(u, 6.8, 0.5, 4)); if (lift > 0) { armL = 1; armR = 1; } }
        clawd(u);
        double spin = x * 0.35 + (u >= 2 && u < 4.7 ? u * 3 : 0);
        int[] colors = {0xFF5D73, 0xFFF3E0, 0x3EC6FF, 0xFFF3E0, 0xFFD23F, 0xFFF3E0};
        int n = 3 * s;
        for (int j = -n; j <= n; j++) for (int i = -n; i <= n; i++) if (i * i + j * j <= n * n) {
            double a = M.atan2(j, i) + spin;
            int wedge = (int) M.floor((a / (2 * M.PI) + 8) * 6) % 6;
            int c = i * i + j * j < n * n / 16 ? 0xFFFFFF : colors[wedge];
            put(sx(x) + i, sy(y) + j, shade(c, i + j > n ? 0.72 : 1));
        }
        for (int i = 0; i < 4; i++) burst(0, top - 2, u - hits[i], 255, 230, 150, 6, 7);
    }

    /** A bug crawls in. Clawd is startled, then squashes it. Bug fixed. */
    void bug(double u) {
        double reach = 13, stomp = 4.2;
        double bx = -edge + (edge - reach) * M.min(1, u / 3) + (u > 3 && u < stomp ? M.sin(u * 30) * 0.15 : 0);
        if (u < 1.3) lookX = u > 0.7 ? -1 : 0;
        else if (u < 3.4) { eyes = WIDE; lookX = -1; lookY = -0.4; lift = hop(u, 1.3, 0.4, 3); }
        else if (u < stomp) { lookX = -1; lookY = -1; squash = u < 3.6 ? 1 : 0; }
        poseX = -reach * ease(u, 3.6, stomp);
        lift = M.max(lift, hop(u, 3.6, stomp - 3.6, 11));
        if (lift > 4) { armL = 1; armR = 1; }
        if (u >= stomp) { squash = u < stomp + 0.15 ? 1 : 0; eyes = u < 6.4 ? HAPPY : OPEN; }
        if (u > 6.4 && u < 8.4) { poseX = -reach * (1 - (u - 6.4) / 2); walking = true; lookX = 1; lookY = 0; }
        if (u < stomp) {
            bool legs = (int) (u * 10) % 2 == 0;
            sprite(new string[] {"g.....g", ".g...g.", "..GGG..", legs ? "gGGkGGg" : ".GGkGG.", ".rGkGr.", legs ? ".GGkGG." : "gGGkGGg", legs ? "g.GGG.g" : "..GGG.."}, bx, 4);
        }
        clawd(u);
        if (u > 1.3 && u < 2.3) sprite(new string[] {"yy", "yy", "yy", "..", "yy"}, 0, 14 + lift);
        burst(-reach, 1, u - stomp, 120, 255, 110, 14, 12);
        double c = u - stomp - 0.2;
        if (c > 0 && c < 2) {
            double y = 14 + 3 * ease(c, 0, 0.5);
            glow(-reach, y, 9, 60, 255, 120, 0.25 * M.min(1, 2 - c));
            sprite(new string[] {"........G", ".......GG", "GG....GG.", ".GG..GG..", "..GGGG...", "...GG...."}, -reach, y);
        }
    }

    /** A shooting star falls and Clawd catches it. */
    void star(double u) {
        double caught = 2, away = ease(u, 5.8, 8);
        if (u < caught) { lookX = u < 0.3 ? 0 : 0.6; lookY = 1; eyes = u > 0.5 ? WIDE : OPEN; if (u > 1.4) { armL = 1; armR = 1; } }
        squash = u > 1.55 && u < 1.72 ? 1 : 0;
        lift = M.max(hop(u, 1.72, 0.6, 5), u > 2.6 && u < 5.6 ? M.abs(M.sin((u - 2.6) * M.PI / 0.6)) * 2.2 : 0);
        if (u >= caught && u < 6) { eyes = HAPPY; armL = 0; armR = 0; }
        if (u >= 6) { lookX = 0; lookY = 1; if (u < 7.8) armR = wave(u); }
        clawd(u);
        double q = M.min(1, u / caught);
        double x = u < caught ? edge * 0.8 * (1 - q) : 0, y = u < caught ? 17.6 + 44 * (1 - q) : 15.2 + lift + away * 48;
        if (u < caught) for (int k = 0; k < 60; k++) { double d = k * 0.45; add(x + d * edge * 0.8 / 46, y + d * 44 / 46, 255, 215, 120, 0.8 * (1 - k / 60.0)); }
        glow(x, y, u < caught ? 10 : 14 + M.sin(u * 5), 255, 190, 70, 0.4);
        sprite(new string[] {"....y....", "....y....", "...yyy...", "yyywwwyyy", ".yywwwyy.", "..ywwwy..", "..yyyyy..", ".yy...yy.", ".y.....y."}, x, y);
        if (u > caught && u < 6) for (int k = 0; k < 8; k++) {
            double a = k / 8.0 * 6.28 + u * 1.5, r = 12 + 1.5 * M.sin(u * 4 + k);
            twinkle(M.cos(a) * r, 14 + M.sin(a) * r * 0.55 + lift * 0.4, 0.5 + 0.5 * M.sin(u * 6 + k * 2.0));
        }
        burst(0, 15, u - caught, 255, 220, 130, 16, 16);
    }

    /** A saucer beams Clawd up, thinks better of it, and drops it. */
    void saucer(double u) {
        double drop = 6.4, landed = 6.85, gone = M.max(0, u - 7.2);
        double x = -edge * (1 - ease(u, 0, 2.6)) + (edge + 6) * (gone * gone) / 2.2;
        double y = 27 + M.sin(u * 2.2) * 0.7 + 7 * (gone * gone);
        bool beam = u > 2.9 && u < drop;
        if (u < 2.9) { toward(x, y); if (u > 1.4) eyes = WIDE; }
        if (beam) {
            eyes = WIDE; lookX = 0; lookY = 1;
            lift = 10 * ease(u, 3.2, 4.8) + (u > 4.8 ? M.sin(u * 5) * 0.4 : 0);
            dangling = lift > 0.5; poseX = M.sin(u * 9) * 0.3; armL = 2 + wave(u) * 0.5; armR = 3 - wave(u) * 0.5;
        }
        if (u >= drop && u < landed) { double q = (u - drop) / (landed - drop); lift = 10 * (1 - q * q); eyes = WIDE; armL = 0; armR = 0; dangling = true; }
        if (u >= landed) {
            squash = u < landed + 0.3 ? 1 : 0; lookX = u < 8.6 ? 0.8 : 0; lookY = lookX; eyes = u < landed + 0.3 ? SHUT : OPEN;
            if (u > 7.6 && u < 9) { armL = wave(u); armR = wave(u + 0.17); }
        }
        if (beam) {
            double on = ease(u, 2.9, 3.2);
            int from = sy(y - 2);
            for (int py = from; py < floorY; py++) {
                double v = (py - from) / (double) (floorY - from);
                int half = (int) ((4 + 7 * v) * s);
                for (int i = -half; i <= half; i++) if (((i + py + (int) (u * 12)) & 3) != 0) blend(sx(x) + i, py, 110, 255, 215, (0.36 - 0.2 * v) * on);
            }
        }
        clawd(u);
        glow(x, y, 16, 110, 255, 215, 0.16);
        bool blinkA = (int) (u * 5) % 2 == 0;
        sprite(new string[] {"......ccccc......", ".....cwccccc.....", "....ccwcccccc....", "..vvvvvvvvvvvvv..", ".vvvvvvvvvvvvvvv.", blinkA ? "vVyVVrVVyVVrVVyVv" : "vVrVVyVVrVVyVVrVv", "..VVVVVVVVVVVVV..", "....VVVVVVVVV...."}, x, y);
        burst(-5, 0.5, u - landed, 190, 190, 210, 10, 10);
        burst(5, 0.5, u - landed, 190, 190, 210, 10, 10);
    }

    /** A rain cloud parks overhead. Clawd sulks, then remembers the umbrella. */
    void rain(double u) {
        double x = edge * (1 - ease(u, 0, 2.4)) - (edge + 6) * ease(u, 8, 10.6), y = 25;
        double brolly = ease(u, 4.6, 4.9) * (1 - ease(u, 8.9, 9.2));
        bool raining = u > 2.4 && u < 8.2, up = brolly > 0.05;
        if (u < 2.6 || u > 8) toward(x, y);
        if (raining && !up) { eyes = SAD; poseX = M.sin(u * 40) * 0.25; squash = 1; }
        if (up) { armR = 1; if (u < 8) { eyes = HAPPY; lift = u > 5.4 ? M.abs(M.sin(u * 4)) * 0.8 : 0; } }
        if (u > 9.5) { eyes = HAPPY; lift = hop(u, 9.8, 0.5, 4); if (lift > 0) { armL = 0; armR = 0; } }
        clawd(u);
        double roof = 16 + lift;
        if (u > 2.4 && u < 8.8) for (int i = 0; i < 34; i++) {
            double dx = (M.hash(i, 3) - 0.5) * 18, period = 0.6 + M.hash(i, 4) * 0.25, q = (u + M.hash(i, 5)) / period;
            double fall = q - M.floor(q), born = u - fall * period;
            if (born <= 2.4 || born >= 8.2) continue;
            double xx = x * 0.2 + dx, stop = up && M.abs(xx - 1) < 10 ? roof - M.abs(xx - 1) * 0.3 : (M.abs(xx) < 6 ? 10 : 0), yy = 22 - 22 * fall * fall;
            if (yy > stop) { for (int k = 0; k < 4; k++) blend(sx(xx), sy(yy) - k, 110, 180, 255, 1 - k * 0.2); }
            else if (yy > stop - 3) {
                blend(sx(xx - (stop - yy) * 0.6), sy(stop + 0.6), 150, 205, 255, 0.7);
                blend(sx(xx + (stop - yy) * 0.6), sy(stop + 0.6), 150, 205, 255, 0.7);
            }
        }
        if (up) {
            int half = (int) (10 * brolly * s), cx = sx(1), bottom = sy(roof - 3);
            for (int i = -half; i <= half; i++) {
                double v = i / (double) M.imax(1, half);
                int tall = (int) (M.sqrt(1 - v * v) * 5 * s), panel = (int) M.floor((v + 1) * 2.499), hem = (int) (M.abs(M.sin((v + 1) * 2.5 * M.PI)) * s * 0.8);
                for (int j = 0; j < tall - hem; j++) put(cx + i, bottom - hem - j, shade(panel % 2 == 0 ? 0xFF5D8F : 0xFFD1DF, j > tall - hem - s ? 1 : 0.86));
            }
            for (int j = bottom; j < sy(lift + 7); j++) for (int i = 0; i < M.imax(1, s / 2); i++) put(sx(poseX + 8) + i, j, 0xD8D8E8);
        }
        sprite(new string[] {".......wwww.........", "....wwwwwwwww.......", "...wwwwwwwwwwwwww...", ".wwwwwwwwwwwwwwwwww.", "wwwwwwwwwwwwwwwwwwww", "sssswwwwwwwwwwwsssss", ".ssssssssssssssssss."}, x, y);
    }

    /** A ghost sneaks up and says boo. It only wanted a friend. */
    void ghost(double u) {
        double boo = 2.8, away = ease(u, 7.6, 9.4);
        bool friends = u > 5.4;
        double x = edge * (1 - ease(u, 0, 2.4)) + 14 - 3 * hop(u, boo, 0.5, 1) + 5 * away, y = 9 + M.sin(u * 2.6) * 1.2 + 44 * away;
        if (u < boo) { lookX = -1; lookY = u < 1.6 ? 0.4 : 0; }
        else if (u < 3.4) { eyes = WIDE; lookX = 1; lookY = 0; armL = 0; armR = 0; }
        else if (u < 4.7) { eyes = SHUT; squash = 1; armL = 2; armR = 2; }
        else if (!friends) { lookX = 1; lookY = 0.3; }
        else { eyes = u < 7.6 ? HAPPY : OPEN; toward(x, y); if (u < 6.6 || u > 7.8) armR = wave(u); }
        lift = M.max(hop(u, boo, 0.5, 6), M.max(hop(u, 6.7, 0.4, 3), hop(u, 7.1, 0.4, 3)));
        poseX = -5 * ease(u, boo, boo + 0.4) + 5 * ease(u, 7.8, 9) + (u > 3.4 && u < 4.7 ? M.sin(u * 45) * 0.25 : 0);
        clawd(u);
        glow(x, y, 11, 170, 190, 255, 0.22 * (1 - away));
        string face1 = "wwwkkkwww", face2 = "wwkwwwkww";
        if (u < boo) { face1 = "wwwwwwwww"; face2 = "wwwwkkwww"; }
        else if (u < 3.6) face2 = "wwwkkkwww";
        else if (friends) { face1 = "wrkwwwkrw"; face2 = "wwwkkkwww"; }
        sprite(new string[] {"..wwwww..", ".wwwwwww.", "wwkwwwkww", "wwkwwwkww", face1, face2, "wwwwwwwws", "wwwwwwwss", (int) (u * 4) % 2 == 0 ? "ww.www.ss" : "w.www.wws"}, x, y);
        if (u > boo && u < 3.6) sprite(new string[] {"yy", "yy", "yy", "..", "yy"}, poseX, 14 + lift);
        double heart = u - 5.8;
        if (heart > 0 && heart < 1.8) sprite(new string[] {".rr.rr.", "rrrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."}, 4.5, 17 + 4 * ease(heart, 0, 1.6));
    }

    /** A balloon carries Clawd off, and pops. */
    void balloon(double u) {
        double grab = 2.7, pop = 6.0, fall = 6.5, landed = 6.95;
        double rise = 12 * ease(u, 3.1, 5.4) + (u > 3.1 ? M.sin(u * 2.4) * 0.6 * ease(u, 3.1, 4) : 0);
        if (u < grab) toward(edge * (1 - ease(u, 0, grab)) + 8, 21);
        else if (u < pop) { armR = 0; lift = M.max(0, rise); poseX = M.sin((u - 3.1) * 1.6) * 3 * ease(u, 3.1, 4.4); dangling = lift > 0.5; eyes = u < 4.2 ? WIDE : HAPPY; lookX = 0.4; lookY = 1; }
        else if (u < landed) {
            double q = M.max(0, (u - fall) / (landed - fall));
            eyes = WIDE; lookX = 0; lookY = u < fall ? 1 : -1; armL = 0; armR = 0; dangling = true; lift = 12.58 * (1 - q * q); poseX = M.sin((pop - 3.1) * 1.6) * 3;
        } else {
            poseX = M.sin((pop - 3.1) * 1.6) * 3 * (1 - ease(u, 8.4, 9.4)); walking = u > 8.4 && u < 9.4;
            squash = u < landed + 0.35 ? 1 : 0; eyes = u < landed + 0.35 ? SHUT : u < 8.3 ? SAD : HAPPY;
        }
        clawd(u);
        double x = u < grab ? edge * (1 - ease(u, 0, grab)) + 8 : poseX + 8, y = u < grab ? 21 + 1.5 * M.sin(u * 2.2) * (1 - ease(u, 2.2, grab)) : lift + 21;
        if (u < pop) {
            int knot = sy(y - 5), a = (int) (4.2 * s), b = (int) (5.2 * s);
            for (int j = knot; j < sy(y - 11.5); j++) put(sx(x + M.sin((j - knot) / (double) s + u * 3) * 0.4), j, 0xD8D8E8);
            for (int j = -b; j <= b; j++) for (int i = -a; i <= a; i++) {
                double d = (double) (i * i) / (a * a) + (double) (j * j) / (b * b);
                if (d > 1) continue;
                bool shine = M.abs(i / (double) s + 1.7) < 0.7 && M.abs(j / (double) s + 2.3) < 1.1;
                put(sx(x) + i, sy(y) + j, shine ? 0xFFF6DC : shade(0xFF5D73, d > 0.62 && i + j > 0 ? 0.74 : 1));
            }
            rect(sx(x) - s / 2, knot, s, s, 0xC94659);
        }
        burst(x, 33.6, u - pop, 255, 110, 130, 18, 13);
        burst(x - 13, 0.5, u - landed, 190, 190, 210, 10, 10);
        burst(x - 3, 0.5, u - landed, 190, 190, 210, 10, 10);
    }

    /** Coffee. Clawd drinks it all, and then has rather a lot of energy. */
    void coffee(double u) {
        double toss = 4.6, go = 5.2, stop = 7.6, up = ease(u, 2.4, 3);
        double x = edge * (1 - ease(u, 0, 1.9)) + 12, y = 3;
        x = x - 12 * up;
        y = y + 1.2 * up + (u > 3 && u < toss ? M.sin(u * 9) * 0.3 : 0);
        if (u >= toss) { double q = u - toss; x = edge * q / 0.8; y = 4.2 + 30 * q - 30 * q * q; }
        if (u < 2.4) { toward(x, y); lookY = -0.4; if (u > 1.9) lift = hop(u, 1.9, 0.4, 2); }
        else if (u < toss) { eyes = u < 3 ? OPEN : HAPPY; armL = 3; armR = 3; lookX = 0; lookY = -0.6; }
        else if (u < go) { eyes = WIDE; poseX = M.sin(u * 70) * 0.35; armL = wave(u * 3); armR = wave(u * 3); }
        else if (u < stop) {
            double q = (u - go) / (stop - go) * 4 * M.PI, way = M.cos(q) > 0 ? 1 : -1;
            poseX = 15 * M.sin(q); walking = true; eyes = WIDE; lookX = way; lookY = 0; armL = 1; armR = 1;
            for (int k = 1; k < 9; k++) for (int row = 0; row < 4; row++) add(poseX - way * (6 + k * 1.1), 2 + row * 2.4, 240, 151, 122, M.abs(M.cos(q)) * (0.6 - k * 0.065));
        } else { eyes = HAPPY; lift = M.max(hop(u, 7.8, 0.4, 3), hop(u, 8.2, 0.4, 3)); if (lift > 0) { armL = 0; armR = 0; } }
        clawd(u);
        if (u < toss + 0.8) {
            sprite(new string[] {".nnnn...", "wwwwwww.", "wwwwww.w", "wwrrww.w", "wwwwwww.", ".ssss..."}, x + 0.8, y);
            if (u < 3) for (int k = 0; k < 12; k++) { double q = (u * 0.7 + k / 12.0) % 1; add(x + (k % 2 == 0 ? -1.2 : 0.8) + M.sin(q * 7 + k) * 0.7, y + 3.6 + q * 6, 230, 230, 240, 0.75 * (1 - q)); }
        }
        burst(0, 8, u - go, 255, 230, 150, 14, 13);
    }

    /** A mirror ball comes down, and Clawd can't help dancing. */
    void disco(double u) {
        double y = 30 + 40 * (1 - ease(u, 0, 1.8)) + 40 * ease(u, 8.4, 10), on = ease(u, 1.8, 2.4) * (1 - ease(u, 8, 8.5)), beat = (u - 2.2) * 2;
        if (u < 2.2) { toward(0, y); if (u > 1.2) eyes = WIDE; }
        else if (u < 8.2) {
            bool side = (int) M.floor(beat) % 2 == 0, big = u > 5.2;
            eyes = HAPPY; lift = M.abs(M.sin(beat * M.PI)) * (big ? 3.4 : 1.6); poseX = M.sin(beat * M.PI / 2) * (big ? 7 : 4);
            armL = side ? 0 : 3; armR = side ? 3 : 0;
            if (big && (int) M.floor(beat / 2) % 2 == 0) { armL = side ? 0 : 2; armR = side ? 0 : 2; }
        } else { lookX = 0; lookY = u < 9.4 ? 1 : 0; squash = u > 9.6 && u < 10 ? 1 : 0; eyes = u > 9.6 ? HAPPY : OPEN; }
        int[] lights = {0xFF5D73, 0x3EC6FF, 0xFFD23F, 0x6BE675};
        if (on > 0) for (int k = 0; k < 4; k++) {
            double aim = M.sin(u * 1.4 + k * 1.6) * 20;
            int lamp = sy(y - 3), c = lights[k];
            for (int py = lamp; py < floorY + s; py++) {
                double v = (py - lamp) / (double) (floorY - lamp);
                int half = (int) ((0.5 + 3 * v) * s), middle = sx(aim * v);
                for (int i = -half; i <= half; i++) if (((i + py) & 3) != 0) blend(middle + i, py, c >> 16 & 255, c >> 8 & 255, c & 255, (0.42 - 0.2 * v) * on);
            }
        }
        clawd(u);
        int n = 4 * s;
        int[] tiles = {0xC4BEEA, 0x7E76B8, 0xFFF6DC, 0x6FE8E0, 0x9FA9C6};
        for (int j = 0; j < sy(y + 4); j++) put(sx(0), j, 0x7E76B8);
        glow(0, y, 10, 200, 200, 255, 0.2);
        for (int j = -n; j <= n; j++) for (int i = -n; i <= n; i++) if (i * i + j * j <= n * n) {
            int tile = ((i + n) / s * 3 + (j + n) / s * 2 + (int) (u * 5)) % 5;
            put(sx(0) + i, sy(y) + j, shade(tiles[tile], i + j > n ? 0.62 : 1));
        }
        if (on > 0.5) for (int k = 0; k < 4; k++) {
            double q = (u * 0.35 + k / 4.0) % 1, x = (k % 2 == 0 ? -1 : 1) * (19 + 2 * M.sin(q * 6 + k));
            if (q < 0.85) sprite(k < 2 ? new string[] {".yy", ".y.", ".y.", "yy.", "yy."} : new string[] {".cccc", ".c..c", ".c..c", "cc.cc", "cc.cc"}, x, 6 + q * 20);
        }
    }

    /** A cat strolls in and decides that Clawd's head is a fine place for a nap. */
    void cat(double u) {
        double up = ease(u, 3.2, 3.7), down = ease(u, 7.3, 7.8), leave = ease(u, 7.9, 9.9);
        double x = (edge * (1 - ease(u, 0, 2.6)) + 14) * (1 - up) - 14 * down - edge * leave;
        double y = 3.5 + 10 * up - 10 * down + hop(u, 3.2, 0.5, 6) + hop(u, 7.3, 0.5, 5);
        bool nap = u > 4.4 && u < 7.1, moving = u < 2.5 || u > 7.9;
        if (u < 3.2) { toward(x, y); }
        else if (u < 4.4) { eyes = WIDE; lookY = 1; squash = u > 3.65 && u < 4 ? 1 : 0; }
        else if (u < 7.3) { eyes = HAPPY; }
        else { toward(x, y); if (u > 8.1 && u < 9.5) { armL = wave(u); } }
        y = y - squash;
        clawd(u);
        string[] walk = {"s...s......s", "sssss......s", "sksks.....ss", "ssrssssssss.", ".sssssssssw.", "..ssssssss..", "..s.s..s.s.."};
        string[] step = {"s...s.....s.", "sssss......s", "sksks.....ss", "ssrssssssss.", ".sssssssssw.", "..ssssssss..", "...ss...ss.."};
        string[] loaf = {"s...s.......", "sssss.......", "sssssssss...", "kkskksssssw.", "ssrssssssssw", ".sssssssssss", "..wwssssssss"};
        sprite(nap ? loaf : moving && flip(u * 6) ? step : walk, x, y);
        if (nap) for (int k = 0; k < 2; k++) {
            double q = frac(u * 0.45 + k * 0.5);
            if (q < 0.8) { sprite(new string[] {"vvv", ".v.", "vvv"}, -9 - 4 * q, 16 + 11 * q); }
        }
        double heart = u - 5.2;
        if (heart > 0 && heart < 1.7) { sprite(new string[] {".r.r.", "rrrrr", "rrrrr", ".rrr.", "..r.."}, 9.5, 11 + 5 * ease(heart, 0, 1.6)); }
    }

    /** A little rocket lands. Clawd finds the button. */
    void rocket(double u) {
        double press = 4.4, go = 5.3, fly = M.max(0, u - go), land = ease(u, 0, 2.6);
        double x = 15, y = 5.5 + 44 * (1 - land) + 9 * fly * fly;
        bool burning = u < 2.6 || u > press + 0.2;
        if (u < 2.8) { toward(x, y); if (u > 1.4) { eyes = WIDE; } }
        else if (u < press) { poseX = 2.2 * ease(u, 2.9, 3.6); walking = u > 2.9 && u < 3.6; lookX = 1; armR = u > 4 ? 3 : 4; }
        else if (u < 6.6) { poseX = 2.2 - 6.2 * ease(u, press + 0.2, go); eyes = u < go ? WIDE : SHUT; lookX = 1; armL = 1; armR = 1; squash = u > go ? 1 : 0; }
        else { poseX = -4 + 4 * ease(u, 8.4, 9.4); walking = u > 8.4 && u < 9.4; lookX = 0.4; lookY = u < 8.4 ? 1 : 0; eyes = u < 7.2 ? WIDE : HAPPY; if (u > 7.2 && u < 8.6) { armR = wave(u); } }
        if (u > press + 0.2 && u < 6.4) { x = x + M.sin(u * 60) * 0.3; poseX = poseX + M.sin(u * 50) * 0.2; }
        if (burning) { glow(x, M.max(2, y - 6), 12, 255, 150, 60, 0.4 * (1 - ease(y, 46, 60))); }
        clawd(u);
        if (burning && y < 70) {
            for (int k = 0; k < 26; k++) {
                double q = frac(u * 2.6 + M.hash(k, 21)), side = (M.hash(k, 22) - 0.5) * (2.5 + 5 * q), fy = y - 5.5 - 9 * q;
                if (fy > 0) { add(x + side, fy, 255, 220 - 130 * q, 110 - 80 * q, 1 - q); }
            }
            if (y > 6.9) sprite(flip(u * 14) ? new string[] {"oyyo", ".yy.", ".oo."} : new string[] {".yy.", "oyyo", ".o.."}, x, y - 6.5);
        }
        sprite(new string[] {"...r...", "..rrr..", ".wwwww.", ".wuuuw.", ".wuuuw.", ".wwwww.", ".wwrww.", "rwwrwwr", "rwwwwwr", "r.aaa.r"}, x, y);
        double smoke = u - go + 0.5;
        if (smoke > 0 && smoke < 2.4) for (int k = 0; k < 40; k++) {
            double way = flip(k) ? 1 : -1, far = (2 + 15 * M.hash(k, 23)) * ease(smoke, 0, 1.8);
            add(15 + way * far, 0.5 + 5 * M.hash(k, 24) * ease(smoke, 0, 2), 190, 190, 205, 0.8 * (1 - smoke / 2.4));
        }
        if (u > 6 && u < 9) { double q = (u - 6) / 3; for (int k = 0; k < 3; k++) { twinkle(15 + k * 2.2 - 2, 39 + k * 1.5, (1 - q) * (flip(u * 5 + k) ? 1 : 0.4)); } }
    }

    /** Snow piles up on Clawd's head until it has had enough. */
    void snow(double u) {
        double shake = 6.2, pile = ease(u, 2, 6) * (1 - ease(u, shake, shake + 0.25)), drift = ease(u, 2, 6.5) * (1 - ease(u, 9.4, 10.8));
        if (u < 2.2) { lookX = M.sin(u * 2) * 0.6; lookY = 1; }
        else if (u < shake) { eyes = u < 3.4 ? HAPPY : SAD; if (u > 3.6) { poseX = M.sin(u * 42) * 0.25; armL = 5; armR = 5; } }
        else if (u < 7) { eyes = SHUT; poseX = M.sin(u * 30) * 1.4; armL = 1; armR = 1; }
        else { eyes = HAPPY; lift = M.max(hop(u, 7.2, 0.45, 4), hop(u, 7.8, 0.45, 4)); if (lift > 0) { armL = 0; armR = 0; } }
        clawd(u);
        for (int k = 0; k < 60; k++) {
            double period = 3.2 + 2 * M.hash(k, 31), q = u / period + M.hash(k, 32), fall = frac(q), born = u - fall * period;
            double fx = (M.hash(k, 33) - 0.5) * 2 * (edge - 8) + M.sin(u * 1.3 + k) * 1.5, fy = 46 * (1 - fall);
            bool blocked = M.abs(fx - poseX) < 6 && fy < 10 + lift + 4 * pile;
            if (born > -2 && born < 6.4 && !blocked) { add(fx, fy, 225, 235, 255, 0.9); if (k % 3 == 0) { add(fx + 0.5, fy, 225, 235, 255, 0.9); add(fx, fy + 0.5, 225, 235, 255, 0.9); add(fx + 0.5, fy + 0.5, 225, 235, 255, 0.9); } }
        }
        for (int k = 0; k < 5; k++) {
            double row = k, tall = 5 * pile, wide = 12 - 2.4 * row;
            if (tall > row + 0.4) for (int i = 0; i < wide * 2; i++) { double c = i; add(poseX - wide / 2 + c / 2, 10.5 + row + lift, 240, 245, 255, 1); add(poseX - wide / 2 + c / 2, 11 + row + lift, 240, 245, 255, 1); }
        }
        for (int k = 0; k < 96; k++) {
            double c = k, fx = (c - 48) / 2, tall = 2.4 * drift * (0.75 + 0.25 * M.sin(c * 0.31)) * (1 - M.abs(c - 48) / 48);
            for (int j = 0; j < 5; j++) { double r = j; if (r / 2 < tall - 0.2) { add(fx, r / 2 - 0.5, 215, 225, 250, 1); } }
        }
        burst(-3, 13, u - shake, 235, 240, 255, 26, 15);
        burst(4, 12, u - shake - 0.15, 235, 240, 255, 26, 17);
    }

    /** Bubbles. They have to be popped. */
    void bubbles(double u) {
        string[] big = {"..ccc..", ".c...c.", "c.w...c", "c.....c", "c.....c", ".c...c.", "..ccc.."}, small = {".cc.", "c.wc", "c..c", ".cc."};
        double first = 2.6, second = 3.7, last = 6.1;
        if (u < first) { toward(10, 12); armR = u > first - 0.2 ? 1 : 4; }
        else if (u < second) { toward(-10, 12); armL = u > second - 0.2 ? 1 : 4; eyes = u < first + 0.4 ? HAPPY : OPEN; }
        else if (u < last) { lookX = 0; lookY = 1; eyes = u > 5 ? WIDE : u < second + 0.4 ? HAPPY : OPEN; }
        else if (u < 6.8) { eyes = SHUT; squash = 1; }
        else { eyes = HAPPY; lift = M.max(hop(u, 7, 0.45, 4), hop(u, 7.6, 0.45, 4)); if (lift > 0) { armL = 0; armR = 0; } }
        clawd(u);
        for (int k = 0; k < 14; k++) {
            double born = 0.2 + 0.42 * k, age = u - born, way = flip(k) ? 1 : -1;
            double bx = way * (13 + 9 * M.hash(k, 41)) + M.sin(age * 1.8 + k) * 1.6, by = age * (6 + 3 * M.hash(k, 42)) - 3;
            if (age > 0 && by < 50) { sprite(k % 3 == 0 ? big : small, bx, by); }
        }
        if (u < first) { sprite(small, 11 + 12 * (1 - ease(u, 0.6, first)), 9 + 10 * (1 - ease(u, 0.6, first))); }
        if (u < second) { sprite(small, -11 - 14 * (1 - ease(u, 1, second)), 9 + 12 * (1 - ease(u, 1, second))); }
        if (u > 1.5 && u < last) { sprite(big, 3 * M.sin(u * 1.7) * (1 - ease(u, 5, last)), 14 + 34 * (1 - ease(u, 1.5, last))); }
        burst(11, 9, u - first, 130, 235, 230, 10, 6);
        burst(-11, 9, u - second, 130, 235, 230, 10, 6);
        burst(0, 14, u - last, 130, 235, 230, 18, 11);
    }

    /** Clawd waters a seed, and wears what comes up. */
    void flower(double u) {
        double grow = ease(u, 4, 6), bloom = ease(u, 5.7, 6.2), pick = ease(u, 7, 7.5), gone = ease(u, 9.2, 10.4);
        bool watering = u > 2.2 && u < 4.8;
        double canX = 9.5 + 26 * (1 - ease(u, 0.9, 2)) + 30 * ease(u, 4.9, 6), x = 15 - 15 * pick - (edge + 4) * gone, y = 12.5 * pick + 12 * gone + hop(u, 7, 0.5, 5);
        if (u < 0.9) { toward(15, 20 * (1 - u)); }
        else if (u < 4.9) { lookX = 1; lookY = -0.3; armR = u > 2 ? 3 : 4; }
        else if (u < 7) { toward(15, 9); eyes = u > 5.8 ? HAPPY : WIDE; }
        else if (u < 9.2) { eyes = HAPPY; lift = u > 7.8 ? M.abs(M.sin((u - 7.8) * M.PI / 0.7)) * 1.6 : 0; armR = u < 7.6 ? 0 : 4; }
        else { toward(x, y + 6); eyes = u < 9.8 ? WIDE : OPEN; armL = u > 9.6 ? wave(u) : 4; }
        clawd(u);
        if (u < 0.75) { sprite(new string[] {"nn", "nn"}, 15, 1 + 40 * (1 - u / 0.75)); }
        else if (u < 7) { sprite(new string[] {".nnnn.", "nnnnnn"}, 15, 0.5); }
        if (u > 0.9 && u < 6) { sprite(watering ? new string[] {"..uuu...", ".u...u..", "uuuuuuu.", ".uuuuuuu", "..uuuu.w"} : new string[] {"..uuu...", ".u...u.w", "uuuuuuww", "uuuuuu..", "uuuuuu.."}, canX, 9 + 0.4 * M.sin(u * 3)); }
        if (watering) for (int k = 0; k < 12; k++) {
            double q = frac(u * 1.7 + M.hash(k, 51)); add(13.6 + 2.6 * q + M.hash(k, 52), 6.5 - 6 * q, 110, 180, 255, 0.95);
        }
        double root = pick > 0 ? y + lift : 0, tall = pick > 0 ? 9 - 6 * pick : 9 * grow;
        for (int k = 0; k < 18; k++) { double c = k; if (c / 2 < tall) { add(x - 0.25, root + c / 2 + 0.5, 47, 168, 79, 1); add(x + 0.25, root + c / 2 + 0.5, 47, 168, 79, 1); } }
        if (grow > 0.5 && pick < 0.5) { sprite(new string[] {"GG...GG", ".GG.GG.", "..G.G.."}, x, root + 3); }
        if (grow > 0 && bloom < 0.4) { sprite(new string[] {".G.", "GGG"}, x, root + tall + 1); }
        else if (bloom >= 0.4) { sprite(new string[] {"..rrr..", ".rrrrr.", "rryyyrr", "rryyyrr", "rryyyrr", ".rrrrr.", "..rrr.."}, x, root + tall + 2); }
        burst(15, 11, u - 5.95, 255, 150, 170, 16, 10);
        if (gone > 0) for (int k = 0; k < 10; k++) { double c = k; add(x + 5 + c * 1.6, y + 5 + M.sin(u * 6 + c) * 1.5, 220, 230, 245, 0.5 * (1 - c / 10) * (1 - gone)); }
    }

    /** A present! Something springy is in it. */
    void gift(double u) {
        double open = 4, since = M.max(0, u - open), away = ease(u, 7.4, 9.4);
        double box = 14 + (edge + 6) * away, jump = away > 0 && away < 1 ? M.abs(M.sin((u - 7.4) * 5)) * 3.5 : 0;
        double drop = u < 1.1 ? 46 * (1 - (u / 1.1) * (u / 1.1)) : hop(u, 1.1, 0.5, 5) + hop(u, 1.6, 0.3, 1.5), y = 4.5 + drop + jump;
        double spring = u > open ? 9 + 5 * M.sin(since * 13) / (1 + since * 3) : 0;
        if (u < 1.9) { toward(14, y); if (u > 0.6) { eyes = WIDE; } squash = u > 1.1 && u < 1.3 ? 1 : 0; }
        else if (u < open) { poseX = 1.6 * ease(u, 2, 2.6); walking = u < 2.6; lookX = 1; eyes = u < 3 ? OPEN : HAPPY; armR = u > 3.1 ? wave(u * 1.5) + 1 : 4; }
        else if (u < 5.2) { eyes = WIDE; lookX = 1; lookY = 0.6; armL = 0; armR = 0; lift = hop(u, open, 0.55, 7); poseX = 1.6 - 5 * ease(u, open, open + 0.5); }
        else { poseX = -3.4 + 3.4 * ease(u, 8.4, 9.2); walking = u > 8.4 && u < 9.2; eyes = HAPPY; lift = M.max(hop(u, 5.5, 0.4, 3), hop(u, 6, 0.4, 3)); if (u > 7.4 && u < 8.6) { armR = wave(u); } }
        clawd(u);
        if (u > open) {
            for (int k = 0; k < 36; k++) { double c = k; if (c / 2.4 < spring) { add(box + M.sin(c * 0.9) * 1.8, y + 3 + c / 2.4, 200, 205, 225, 1); add(box + M.sin(c * 0.9) * 1.8 + 0.5, y + 3 + c / 2.4, 159, 169, 198, 1); } }
            sprite(new string[] {"..r.r.r..", ".yyyyyyy.", "yykyyykyy", "yykyyykyy", "yyyyyyyyy", "yrkyyykry", ".yykkkyy.", "..yyyyy.."}, box + M.sin(since * 9) / (1 + since), y + 7 + spring);
        }
        sprite(new string[] {"pppprpppp", "pppprpppp", "rrrrrrrrr", "pppprpppp", "pppprpppp", "pppprpppp"}, box, y - 1);
        double lid = since * since * 34;
        if (u < open + 1.4) { sprite(new string[] {".rr...rr.", "..rr.rr..", "bbbbrbbbb", "bbbbrbbbb"}, box + since * 14, y + 4 + since * 34 - lid + (u > 3.1 && u < open ? M.abs(M.sin(u * 16)) * 0.8 : 0)); }
        burst(14, 10, u - open, 255, 215, 110, 22, 15);
        burst(14, 12, u - open - 0.1, 110, 235, 230, 18, 19);
    }

    /** Fireworks, just for Clawd. */
    void fireworks(double u) {
        double[] when = {1.6, 2.9, 4.1, 5.2, 6.1, 6.9, 7.5, 7.7}, spot = {-13, 14, -5, -17, 16, 1, -12, 12}, high = {30, 33, 37, 27, 29, 35, 34, 31};
        int[] red = {255, 110, 255, 120, 255, 255, 110, 200}, green = {93, 235, 210, 230, 130, 246, 200, 140}, blue = {115, 230, 63, 120, 200, 220, 255, 255};
        int now = 0;
        for (int k = 0; k < 8; k++) { if (u > when[k] - 0.8) { now = k; } }
        if (u < 8.8) { toward(spot[now], high[now] - 4); eyes = u < 3.2 ? WIDE : u > 6.9 ? HAPPY : OPEN; }
        else { eyes = HAPPY; }
        if (u > 2.9 && u < 3.2) { squash = 1; }
        lift = M.max(hop(u, 7.6, 0.5, 5), M.max(hop(u, 8.2, 0.5, 5), hop(u, 9.4, 0.4, 2)));
        if (lift > 0 || (u > 5.2 && u < 7)) { armL = 0; armR = 0; }
        for (int k = 0; k < 8; k++) { double q = u - when[k]; if (q > 0 && q < 0.7) { glow(spot[k], high[k], 15, red[k], green[k], blue[k], 0.35 * (1 - q / 0.7)); } }
        clawd(u);
        for (int k = 0; k < 8; k++) {
            double q = u - when[k], x = spot[k], y = high[k], r = red[k], g = green[k], b = blue[k];
            if (q > -0.8 && q < 0) {
                double t = (q + 0.8) / 0.8, height = y * (1 - (1 - t) * (1 - t));
                for (int i = 0; i < 7; i++) { double c = i; if (height - c * 0.8 > 0) { add(x, height - c * 0.8, 255, 225, 150, 1 - c / 7); } }
            }
            if (q > 0 && q < 2) for (int i = 0; i < 48; i++) {
                double c = i, ring = i % 3, a = c / 48 * 2 * M.PI, far = (5 + 4 * ring) * (1 - M.pow(1 - M.min(1, q / 1.1), 3)), sag = 3.2 * q * q;
                for (int j = 0; j < 3; j++) { double d = j, reach = far * (1 - d * 0.09); add(x + M.cos(a) * reach, y + M.sin(a) * reach - sag, r, g, b, (1 - q / 2) * (1 - d * 0.3)); }
                if (q > 0.8 && M.hash(i, 61) > 0.6 && flip(u * 9 + i)) { add(x + M.cos(a) * far, y + M.sin(a) * far - sag, 255, 250, 230, 1 - q / 2); }
            }
        }
    }

    /** A skateboard rolls by, and Clawd turns out to be rather good at it. */
    void skate(double u) {
        double on = 2.2, trick = 4.4, off = 6.9;
        double ride = 13 * M.sin((u - 2.6) * M.PI / 2.15), jump = hop(u, trick, 0.9, 13), board = 0;
        bool riding = u > on + 0.4 && u < off;
        if (u < on + 0.4) { board = -(edge + 4) * (1 - ease(u, 0, on)); toward(board, 2); eyes = u > 1.5 ? WIDE : OPEN; lift = hop(u, on, 0.4, 5) + 2.5 * ease(u, on, on + 0.3); if (u > on) { armL = 1; armR = 1; } }
        else if (riding) {
            poseX = ride; board = ride; lift = 2.5 + jump; eyes = u > trick - 0.2 && u < trick + 1 ? WIDE : HAPPY; lookX = M.cos((u - 2.6) * M.PI / 2.15) > 0 ? 0.7 : -0.7;
            armL = jump > 0 ? 0 : 2 + M.sin(u * 7); armR = jump > 0 ? 0 : 2 - M.sin(u * 7); squash = (u > trick - 0.25 && u < trick) || (u > trick + 0.9 && u < trick + 1.1) ? 1 : 0;
        } else {
            double q = u - off; poseX = 13 * M.sin((off - 2.6) * M.PI / 2.15) * (1 - ease(u, off + 0.4, off + 1)); board = poseX + edge * q / 1.1 + 30 * q * q;
            lift = u < off + 0.4 ? 2.5 * (1 - q / 0.4) + hop(u, off, 0.4, 4) : hop(u, 8.1, 0.4, 3); lookX = u < 8 ? 1 : 0; eyes = u > 7.6 ? HAPPY : OPEN; if (u > 7.4 && u < 8.4) { armR = wave(u); }
        }
        if (riding && jump == 0) for (int k = 1; k < 9; k++) { double c = k, way = lookX > 0 ? 1 : -1, speed = M.abs(M.cos((u - 2.6) * M.PI / 2.15)); for (int j = 0; j < 3; j++) { double d = j; add(poseX - way * (8 + c * 1.2), 4 + d * 2.6, 240, 151, 122, speed * (0.5 - c * 0.055)); } }
        clawd(u);
        double height = jump * 0.75;
        string[] flat = {"r............r", ".cccccccccccc.", "..ww......ww..", "..ww......ww.."}, thin = {"..............", "vvvvvvvvvvvvvv", "..............", ".............."}, under = {"..ww......ww..", ".oooooooooooo.", "r............r", ".............."};
        double turn = (u - trick) / 0.9 * 2;
        sprite(jump > 0 && turn > 0.3 && turn < 1.7 ? (turn < 0.6 || turn > 1.4 ? thin : under) : flat, board, 1.5 + height);
        burst(poseX - 6, 0.5, u - trick - 0.9, 255, 220, 130, 10, 8);
        burst(poseX + 6, 0.5, u - trick - 0.9, 255, 220, 130, 10, 8);
        if (jump > 9) for (int k = 0; k < 4; k++) { double c = k; twinkle(poseX - 12 + c * 8, 24 + M.sin(c * 2) * 4, 0.9); }
    }

    /** It is Clawd's birthday. One deep breath, and a wish. */
    void cake(double u) {
        double blow = 5.4, arrive = ease(u, 0, 2), x = 14 + edge * (1 - arrive) + (edge + 6) * ease(u, 8.6, 10), y = 5;
        bool lit = u < blow + 0.35;
        if (u < 2.2) { toward(x, y); if (u > 1.2) { eyes = WIDE; } }
        else if (u < 4.6) { eyes = HAPPY; poseX = M.sin(u * 5) * 1.5; armL = flip(u * 1.6) ? 2 : 4; armR = flip(u * 1.6) ? 4 : 2; }
        else if (u < blow) { eyes = SHUT; poseX = -1.5 * ease(u, 4.6, 5.2); lift = 0; armL = 3; armR = 3; }
        else if (u < 6) { eyes = SHUT; lookX = 1; poseX = -1.5 + 3.5 * ease(u, blow, blow + 0.2); squash = 1; }
        else { eyes = HAPPY; poseX = 2 * (1 - ease(u, 6, 6.6)); lift = M.max(hop(u, 6.2, 0.45, 5), M.max(hop(u, 6.8, 0.45, 5), hop(u, 7.4, 0.45, 3))); if (lift > 0) { armL = 0; armR = 0; } else if (u > 8.6) { armR = wave(u); } }
        if (lit) { glow(x, y + 7.5, 12, 255, 180, 80, 0.35 + 0.06 * M.sin(u * 17)); }
        clawd(u);
        if (lit) { sprite(flip(u * 7) ? new string[] {".y.", "yyy", ".o."} : new string[] {"y..", "yyy", ".o."}, x + (u > blow ? 0.7 : 0), y + 7.5); }
        sprite(new string[] {".....u.....", ".....w.....", ".....u.....", ".mmmmmmmmm.", "mmmwmmmwmmm", "wmwwwmwwwmw", "nnnnnnnnnnn", "mmmmmmmmmmm", "nnnnnnnnnnn", "wwwwwwwwwww"}, x, y + 1);
        if (u > 2.2 && u < 4.6) for (int k = 0; k < 2; k++) {
            double c = k, q = frac(u * 0.6 + c / 2);
            if (q < 0.85) { sprite(k == 0 ? new string[] {".yy", ".y.", ".y.", "yy.", "yy."} : new string[] {".cccc", ".c..c", ".c..c", "cc.cc", "cc.cc"}, -11 - 3 * c - 2 * q, 10 + 14 * q); }
        }
        if (u > blow && u < blow + 0.5) for (int k = 0; k < 14; k++) { double c = k, q = (u - blow) / 0.5; add(8 + c * 0.6 * q + 1, 7 + M.sin(c * 3) * 0.9 + 5 * q * c / 14, 225, 235, 250, 0.8 * (1 - q)); }
        double smoke = u - blow - 0.35;
        if (smoke > 0 && smoke < 1.4) for (int k = 0; k < 8; k++) { double c = k; add(x + M.sin(c + u * 4) * 0.7, y + 6.5 + c * smoke, 170, 170, 185, 0.7 * (1 - smoke / 1.4)); }
        double party = u - 6;
        if (party > 0 && party < 3.4) for (int k = 0; k < 60; k++) {
            double c = k, cx = (M.hash(k, 71) - 0.5) * 44 + M.sin(party * 3 + c) * 1.4, cy = 42 - party * (12 + 7 * M.hash(k, 72)) + 10 * M.hash(k, 73);
            int kind = k % 4;
            double r = kind == 0 ? 255 : kind == 1 ? 62 : kind == 2 ? 255 : 107, g = kind == 0 ? 93 : kind == 1 ? 198 : kind == 2 ? 210 : 230, b = kind == 0 ? 115 : kind == 1 ? 255 : kind == 2 ? 63 : 117;
            if (cy > 0 && cy < 42) { add(cx, cy, r, g, b, 1); if (flip(party * 6 + c)) { add(cx + 0.5, cy, r, g, b, 1); } else { add(cx, cy + 0.5, r, g, b, 1); } }
        }
    }

    /** The moon comes up. Clawd can't keep its eyes open. */
    void night(double u) {
        double rise = ease(u, 0, 3), set = ease(u, 8, 10.4), mx = 17 + (edge - 8) * (1 - rise) - (edge + 24) * set, my = 20 + 14 * rise - 10 * set;
        double dark = ease(u, 0.8, 2.6) * (1 - ease(u, 8.4, 9.8));
        bool asleep = u > 4.2 && u < 8.4;
        if (u < 2.6) { toward(mx, my); }
        else if (u < 4.2) { bool yawn = u > 3 && u < 3.7; eyes = yawn || flip(u * 2.2) ? SHUT : OPEN; armL = yawn ? 1 : 4; armR = yawn ? 1 : 4; lift = 0; squash = u > 3.7 ? 1 : 0; }
        else if (asleep) { eyes = SHUT; squash = M.sin(u * 2.2) > 0 ? 1 : 0; armL = 5; armR = 5; }
        else { eyes = u < 9 ? WIDE : HAPPY; lift = M.max(hop(u, 8.5, 0.4, 3), hop(u, 9.6, 0.45, 4)); if (lift > 0) { armL = 0; armR = 0; } }
        for (int k = 0; k < 26; k++) {
            double stars = (M.hash(k, 81) - 0.5) * 2 * (edge - 10), high = 16 + 28 * M.hash(k, 82), shine = 0.55 + 0.45 * M.sin(u * (1.5 + M.hash(k, 83) * 2) + k);
            if (M.abs(stars - mx) > 7 || M.abs(high - my) > 7) { if (k % 5 == 0) { twinkle(stars, high, dark * shine); } else { add(stars, high, 200, 210, 255, dark * shine * 0.8); } }
        }
        glow(mx, my, 14, 255, 236, 170, 0.28);
        clawd(u);
        sprite(new string[] {"...yyyy..", ".yyyy....", ".yyy.....", "yyyy.....", "yyyy.....", "yyyy....y", ".yyyy..yy", ".yyyyyyy.", "...yyyy.."}, mx, my);
        if (asleep) for (int k = 0; k < 3; k++) {
            double c = k, q = frac(u * 0.4 + c / 3);
            if (q < 0.9 && u - q / 0.4 > 3.9) { sprite(q < 0.4 ? new string[] {"vvv", ".v.", "vvv"} : new string[] {"vvvv", "..v.", ".v..", "vvvv"}, 8 + 6 * q + M.sin(q * 9), 12 + 15 * q); }
        }
    }

    // Clawd

    void clawd(double u) {
        int half = M.imax(1, s / 2), step = (int) M.floor(u * 8) % 2;
        bool still = lift < 0.05 && !walking;
        int sink = squash > 0 ? s : (still && M.sin(u * 2.4) > 0.55 ? half : (walking && step == 1 ? half : 0));
        int left = sx(poseX) - 9 * s, foot = floorY - M.round(lift * s), top = foot - 10 * s + sink;
        int body = 0xD97757, light = 0xF0977A, dark = 0xA9523A, eye = 0x140A0E;
        int[] legs = {4, 6, 11, 13};
        for (int i = 0; i < 4; i++) {
            int len = 2 * s - sink, dx = 0;
            if (walking && i % 2 == step) len -= half;
            else if (dangling) dx = ((int) (u * 9) + i) % 2 == 0 ? half : -half;
            else if (lift > 1) len = s;
            rect(left + legs[i] * s + dx, top + 8 * s, s, M.imax(1, len), i % 2 == 0 ? body : dark);
        }
        rect(left + 3 * s, top, 12 * s, 8 * s, body);
        rect(left + 3 * s, top, 12 * s, half, light);
        rect(left + 3 * s, top + 8 * s - half, 12 * s, half, dark);
        rect(left + s, top + (int) (armL * s), 2 * s, 2 * s, body);
        rect(left + 15 * s, top + (int) (armR * s), 2 * s, 2 * s, body);

        bool blink = u % 3.3 < 0.13 && eyes == OPEN;
        int lx = M.round(lookX * s), ly = -M.round(lookY * s), look = blink ? SHUT : eyes;
        for (int side = 0; side < 2; side++) {
            int ex = left + (side == 0 ? 5 : 12) * s, ey = top + 2 * s;
            if (look == OPEN) rect(ex + lx, ey + ly, s, 2 * s, eye);
            else if (look == WIDE) { rect(ex - half + lx, ey - half + ly, 2 * s, 3 * s, eye); rect(ex + lx + half, ey + ly, half, half, 0xFFF3E8); }
            else if (look == SHUT) rect(ex - half, ey + s, 2 * s, half, eye);
            else if (look == HAPPY) { rect(ex - half, ey + half, 2 * s, half, eye); rect(ex - s, ey + s, half, half, eye); rect(ex + s + half, ey + s, half, half, eye); }
            else { rect(ex, ey + s, s, s + half, eye); rect(side == 0 ? ex - half : ex + half, ey + half, s, half, dark); rect(side == 0 ? ex + half : ex - half, ey, s, half, dark); }
        }
    }

    // Drawing helpers

    static double ease(double u, double a, double b) { double q = M.max(0, M.min(1, (u - a) / (b - a))); return q * q * (3 - 2 * q); }
    static double hop(double u, double start, double length, double height) { double q = (u - start) / length; return q > 0 && q < 1 ? 4 * q * (1 - q) * height : 0; }
    static bool flip(double t) { return (int) M.floor(t) % 2 == 0; }
    static double frac(double t) { return t - M.floor(t); }
    static double wave(double u) { return (int) M.floor(u * 6) % 2 == 0 ? 0 : 2; }
    /** Turns the eyes to watch a spot. */
    void toward(double x, double y) { double dx = x - poseX, dy = y - 7 - lift, d = M.max(6, M.hypot(dx, dy)); lookX = dx / d; lookY = dy / d; }
    int sx(double x) { return w / 2 + M.round(x * s); }
    int sy(double y) { return floorY - M.round(y * s); }
    static int shade(int c, double k) { return (int) ((c >> 16 & 255) * k) << 16 | (int) ((c >> 8 & 255) * k) << 8 | (int) ((c & 255) * k); }
    void put(int x, int y, int c) { if (x >= 0 && y >= 0 && x < w && y < h) px[y * w + x] = BLACK | c; }
    void blend(int x, int y, double r, double g, double b, double a) {
        if (x < 0 || y < 0 || x >= w || y >= h || a <= 0.01) return;
        int o = px[y * w + x];
        double k = M.min(1, a);
        px[y * w + x] = BLACK | (int) ((o >> 16 & 255) * (1 - k) + r * k) << 16 | (int) ((o >> 8 & 255) * (1 - k) + g * k) << 8 | (int) ((o & 255) * (1 - k) + b * k);
    }
    void rect(int x, int y, int rw, int rh, int c) { for (int j = y; j < y + rh; j++) for (int i = x; i < x + rw; i++) put(i, j, c); }
    /** A speck half a unit wide. */
    void add(double x, double y, double r, double g, double b, double a) {
        int n = M.imax(1, s / 2);
        for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) blend(sx(x) + i, sy(y) + j, r, g, b, a);
    }
    void twinkle(double x, double y, double a) {
        add(x, y, 255, 245, 210, a);
        add(x + 0.5, y, 255, 200, 100, a * 0.6); add(x - 0.5, y, 255, 200, 100, a * 0.6);
        add(x, y + 0.5, 255, 200, 100, a * 0.6); add(x, y - 0.5, 255, 200, 100, a * 0.6);
    }
    void burst(double x, double y, double u, double r, double g, double b, int count, double reach) {
        if (u <= 0 || u >= 0.6) return;
        for (int k = 0; k < count; k++) {
            double a = k / (double) count * 2 * M.PI + 0.3, far = reach * (0.4 + 0.6 * M.hash(k, 9)) * (1 - M.pow(1 - u / 0.6, 2));
            add(x + M.cos(a) * far, M.max(0, y + M.sin(a) * far), r, g, b, 1 - u / 0.6);
        }
    }
    /** Light on what is already there, in steps, fading to true black. */
    void glow(double x, double y, double radius, double r, double g, double b, double a) {
        int n = (int) (radius * s), cx = sx(x), cy = sy(y);
        for (int j = -n; j <= n; j++) for (int i = -n; i <= n; i++) {
            double d = M.sqrt(i * i + j * j) / n;
            if (d < 1) blend(cx + i, cy + j, r, g, b, a * M.floor((1 - d) * 6) / 6);
        }
    }
    static int color(char c) {
        switch (c) {
            case 'p': return 0x6E8BFF;
            case 'b': return 0xC9D6FF;
            case 'k': return 0x2A2440;
            case 'g': return 0x2FA84F;
            case 'G': return 0x6BE675;
            case 'r': return 0xFF5D73;
            case 'y': return 0xFFD23F;
            case 'w': return 0xFFF6DC;
            case 'c': return 0x6FE8E0;
            case 'v': return 0xC4BEEA;
            case 'V': return 0x7E76B8;
            case 's': return 0x9FA9C6;
            case 'n': return 0x8A5A3C;
            case 'o': return 0xFF9A3D;
            case 'u': return 0x3EC6FF;
            case 'm': return 0xFF9EC4;
            case 'a': return 0x565B73;
            default: return -1;
        }
    }
    /** Draws rows of letters centered on a spot, each letter one unit wide. */
    void sprite(string[] rows, double x, double y) {
        int x0 = sx(x) - rows[0].Length * s / 2, y0 = sy(y) - rows.Length * s / 2;
        for (int j = 0; j < rows.Length; j++) for (int i = 0; i < rows[j].Length; i++) {
            int c = color(rows[j][i]);
            if (c >= 0) rect(x0 + i * s, y0 + j * s, s, s, c);
        }
    }
}
}
