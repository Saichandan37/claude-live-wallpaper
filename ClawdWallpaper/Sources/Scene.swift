import CoreGraphics
import Foundation

/// Clawd on plain black. Things turn up one at a time and Clawd reacts to each.
///
/// Positions are in "units": one unit is one Clawd pixel, x = 0 is the middle, y = 0 is the floor, y goes up.
final class Scene {
    typealias RGB = (r: Double, g: Double, b: Double)
    typealias Spot = (x: Double, y: Double)

    enum Act: CaseIterable { case butterfly, ball, bug, star, saucer, rain, ghost, balloon, coffee, disco }
    enum Eyes { case open, happy, wide, sad, shut }

    struct Pose {
        var x = 0.0, lift = 0.0, squash = 0.0
        var armL = 4.0, armR = 4.0 // rows down from the top of the body: 4 is at rest, 0 is up
        var look: Spot = (0, 0), eyes = Eyes.open
        var walking = false, dangling = false
    }

    let w: Int, h: Int
    /// Where the pointer is, in scene pixels from the top left. Clawd watches it between acts.
    var pointer: CGPoint?

    private var px: [UInt32]
    private let s: Int, floorY: Int, edge: Double
    private var pose = Pose()

    init(width: Int, height: Int) {
        w = width; h = height
        let portrait = height > width
        s = max(2, portrait ? width / 48 : height / 72)
        floorY = Int(Double(height) * (portrait ? 0.68 : 0.63))
        edge = Double(width) / Double(2 * s) + 9 // just out of sight
        px = [UInt32](repeating: 0, count: width * height)
    }

    // MARK: Timeline

    static let rest = 3.0
    static func length(_ a: Act) -> Double {
        switch a { case .butterfly: 10; case .ball: 8; case .bug: 9; case .star: 8.5; case .saucer: 10; case .rain: 11.5; case .ghost: 9.5; case .balloon: 10; case .coffee: 9; case .disco: 10.5 }
    }
    static let cycle = Act.allCases.reduce(0) { $0 + rest + length($1) }
    static func start(of act: Act) -> Double {
        var t = 0.0
        for a in Act.allCases { t += rest; if a == act { break }; t += length(a) }
        return t
    }

    func render(_ time: Double) -> CGImage {
        for i in px.indices { px[i] = 0 }
        pose = Pose()
        let t = time.truncatingRemainder(dividingBy: Scene.cycle)
        var act: Act?, u = 0.0
        for a in Act.allCases where t >= Scene.start(of: a) && t < Scene.start(of: a) + Scene.length(a) { act = a; u = t - Scene.start(of: a) }
        switch act {
        case .butterfly: butterfly(u)
        case .ball: ball(u)
        case .bug: bug(u)
        case .star: star(u)
        case .saucer: saucer(u)
        case .rain: rain(u)
        case .ghost: ghost(u)
        case .balloon: balloon(u)
        case .coffee: coffee(u)
        case .disco: disco(u)
        case nil: idle(); clawd(time)
        }
        return image()
    }

    // MARK: Acts

    private func idle() {
        guard let p = pointer else { return }
        let dx = (Double(p.x) - Double(w) / 2) / Double(s), dy = (Double(floorY) - Double(p.y)) / Double(s) - 7
        pose.look = toward((dx, dy + 7))
        if hypot(dx, dy) < 9 { pose.eyes = .happy } // pointer is petting it
    }

    /// Flutters in, lands on Clawd's head, then gets waved goodbye.
    private func butterfly(_ u: Double) {
        let flight: Spot = (edge * (1 - ease(u, 0, 3.4)) + 9 * sin(u * 1.9), 17 + 4 * sin(u * 2.7))
        let landed = ease(u, 3.2, 4.2), leaving = ease(u, 7, 9.8)
        let perch: Spot = (0, 12.6)
        var p: Spot = (flight.x + (perch.x - flight.x) * landed, flight.y + (perch.y - flight.y) * landed)
        p = (p.x - (edge + 4) * leaving, p.y + 14 * leaving + 3 * sin(u * 4) * min(1, leaving * 4))
        pose.look = toward(p)
        if u > 4.2 && u < 7 { pose.look = (0, 1); if u > 5 { pose.eyes = .happy } }
        if u > 7.4 && u < 9.4 { pose.armR = wave(u) }
        clawd(u)
        let resting = u > 4.2 && u < 7, open = resting ? sin(u * 3) > -0.2 : Int(u * 11) % 2 == 0
        glow(p, 9, (90, 120, 255), 0.22)
        sprite(open ? ["pp...pp", "pbp.pbp", "pbbkbbp", ".pbkbp.", ".ppkpp.", ".p...p."] : ["..p.p..", "..pkp..", "..bkb..", "..pkp..", "...k..."], at: p)
        for k in 1..<7 where !resting { add(p.x + 3 + Double(k) * (leaving > 0 ? 0.9 : 1.1), p.y - 1 + sin(u * 9 + Double(k) * 2), (140, 170, 255), 0.7 - Double(k) * 0.1) }
    }

    /// Bounces in; Clawd heads it three times and knocks it away.
    private func ball(_ u: Double) {
        let hits = [2.0, 2.9, 3.8, 4.7], top = 13.0
        var p: Spot
        if u < 1.2 { let q = (u / 0.6).truncatingRemainder(dividingBy: 1); p = (edge * (1 - u / 2), 3 + 36 * q * (1 - q)) }
        else if u < 2 { let q = (u - 1.2) / 0.8; p = (edge * (1 - u / 2), 3 + (top - 3) * q + 28 * q * (1 - q)) }
        else if u < 4.7 { let q = ((u - 2) / 0.9).truncatingRemainder(dividingBy: 1); p = (sin((u - 2) / 0.9 * .pi) * 1.5, top + 40 * q * (1 - q)) }
        else { let q = u - 4.7; p = (edge * q / 1.3, top + 26 * q - 22 * q * q) }
        for (i, hit) in hits.enumerated() {
            pose.lift = max(pose.lift, hop(u, hit - 0.22, 0.44, i == 3 ? 5 : 1.6))
            if u > hit - 0.4 && u < hit - 0.22 { pose.squash = 1 }
        }
        p.y += u >= 1.9 && u < 4.8 ? pose.lift * 0.5 : 0
        pose.look = toward(p)
        if u > 4.6 && u < 5 { pose.armL = 1; pose.armR = 1 }
        if u > 6 { pose.eyes = .happy; pose.look = (0, 0); pose.lift = max(hop(u, 6.2, 0.5, 4), hop(u, 6.8, 0.5, 4)); if pose.lift > 0 { pose.armL = 1; pose.armR = 1 } }
        clawd(u)
        let r = 3.0, spin = p.x * 0.35 + (u >= 2 && u < 4.7 ? u * 3 : 0)
        let colors = [0xFF5D73, 0xFFF3E0, 0x3EC6FF, 0xFFF3E0, 0xFFD23F, 0xFFF3E0], n = Int(r * Double(s))
        for j in -n...n { for i in -n...n where i * i + j * j <= n * n {
            let a = atan2(Double(j), Double(i)) + spin, wedge = Int(floor((a / (2 * .pi) + 8) * 6)) % 6
            let c = i * i + j * j < n * n / 16 ? 0xFFFFFF : colors[wedge]
            put(sx(p.x) + i, sy(p.y) + j, Scene.shade(c, i + j > n ? 0.72 : 1))
        } }
        for hit in hits { burst(at: (0, top - 2), since: u - hit, color: (255, 230, 150), count: 6, reach: 7) }
    }

    /// A bug crawls in. Clawd is startled, then squashes it. Bug fixed.
    private func bug(_ u: Double) {
        let reach = 13.0, stomp = 4.2
        let bx = -edge + (edge - reach) * min(1, u / 3) + (u > 3 && u < stomp ? sin(u * 30) * 0.15 : 0)
        if u < 1.3 { pose.look = (u > 0.7 ? -1 : 0, 0) }
        else if u < 3.4 { pose.eyes = .wide; pose.look = (-1, -0.4); pose.lift = hop(u, 1.3, 0.4, 3) }
        else if u < stomp { pose.look = (-1, -1); pose.squash = u < 3.6 ? 1 : 0 }
        pose.x = -reach * ease(u, 3.6, stomp)
        pose.lift = max(pose.lift, hop(u, 3.6, stomp - 3.6, 11))
        if pose.lift > 4 { pose.armL = 1; pose.armR = 1 }
        if u >= stomp { pose.squash = u < stomp + 0.15 ? 1 : 0; pose.eyes = u < 6.4 ? .happy : .open }
        if u > 6.4 && u < 8.4 { pose.x = -reach * (1 - (u - 6.4) / 2); pose.walking = true; pose.look = (1, 0) }
        if u < stomp {
            let legs = Int(u * 10) % 2 == 0
            sprite(["g.....g", ".g...g.", "..GGG..", legs ? "gGGkGGg" : ".GGkGG.", ".rGkGr.", legs ? ".GGkGG." : "gGGkGGg", legs ? "g.GGG.g" : "..GGG.."], at: (bx, 4))
        }
        clawd(u)
        if u > 1.3 && u < 2.3 { sprite(["yy", "yy", "yy", "..", "yy"], at: (0, 14 + pose.lift)) }
        burst(at: (-reach, 1), since: u - stomp, color: (120, 255, 110), count: 14, reach: 12)
        let c = u - stomp - 0.2
        if c > 0 && c < 2 {
            let p: Spot = (-reach, 14 + 3 * ease(c, 0, 0.5)); glow(p, 9, (60, 255, 120), 0.25 * min(1, 2 - c))
            sprite(["........G", ".......GG", "GG....GG.", ".GG..GG..", "..GGGG...", "...GG...."], at: p)
        }
    }

    /// A shooting star falls and Clawd catches it. The iPhone wallpaper is taken from this one.
    private func star(_ u: Double) {
        let caught = 2.0, away = ease(u, 5.8, 8)
        if u < caught { pose.look = (u < 0.3 ? 0 : 0.6, 1); pose.eyes = u > 0.5 ? .wide : .open; if u > 1.4 { pose.armL = 1; pose.armR = 1 } }
        pose.squash = u > 1.55 && u < 1.72 ? 1 : 0
        pose.lift = max(hop(u, 1.72, 0.6, 5), u > 2.6 && u < 5.6 ? abs(sin((u - 2.6) * .pi / 0.6)) * 2.2 : 0)
        if u >= caught && u < 6 { pose.eyes = .happy; pose.armL = 0; pose.armR = 0 }
        if u >= 6 { pose.look = (0, 1); if u < 7.8 { pose.armR = wave(u) } }
        clawd(u)
        let q = min(1, u / caught)
        let p: Spot = u < caught ? (edge * 0.8 * (1 - q), 17.6 + 44 * (1 - q)) : (0, 15.2 + pose.lift + away * 48)
        if u < caught { for k in 0..<60 { let d = Double(k) * 0.45; add(p.x + d * edge * 0.8 / 46, p.y + d * 44 / 46, (255, 215, 120), 0.8 * (1 - Double(k) / 60)) } }
        glow(p, u < caught ? 10 : 14 + sin(u * 5), (255, 190, 70), 0.4)
        sprite(["....y....", "....y....", "...yyy...", "yyywwwyyy", ".yywwwyy.", "..ywwwy..", "..yyyyy..", ".yy...yy.", ".y.....y."], at: p)
        if u > caught && u < 6 { for k in 0..<8 {
            let a = Double(k) / 8 * 6.28 + u * 1.5, r = 12 + 1.5 * sin(u * 4 + Double(k))
            twinkle((cos(a) * r, 14 + sin(a) * r * 0.55 + pose.lift * 0.4), 0.5 + 0.5 * sin(u * 6 + Double(k) * 2))
        } }
        burst(at: (0, 15), since: u - caught, color: (255, 220, 130), count: 16, reach: 16)
    }

    /// A saucer beams Clawd up, thinks better of it, and drops it.
    private func saucer(_ u: Double) {
        let drop = 6.4, landed = 6.85
        let x = -edge * (1 - ease(u, 0, 2.6)) + (edge + 6) * pow(max(0, u - 7.2), 2) / 2.2
        let y = 27 + sin(u * 2.2) * 0.7 + 7 * pow(max(0, u - 7.2), 2)
        let beam = u > 2.9 && u < drop
        if u < 2.9 { pose.look = toward((x, y)); if u > 1.4 { pose.eyes = .wide } }
        if beam { pose.eyes = .wide; pose.look = (0, 1); pose.lift = 10 * ease(u, 3.2, 4.8) + (u > 4.8 ? sin(u * 5) * 0.4 : 0); pose.dangling = pose.lift > 0.5; pose.x = sin(u * 9) * 0.3; pose.armL = 2 + wave(u) * 0.5; pose.armR = 3 - wave(u) * 0.5 }
        if u >= drop && u < landed { let q = (u - drop) / (landed - drop); pose.lift = 10 * (1 - q * q); pose.eyes = .wide; pose.armL = 0; pose.armR = 0; pose.dangling = true }
        if u >= landed { pose.squash = u < landed + 0.3 ? 1 : 0; pose.look = (u < 8.6 ? 0.8 : 0, u < 8.6 ? 0.8 : 0); pose.eyes = u < landed + 0.3 ? .shut : .open; if u > 7.6 && u < 9 { pose.armL = wave(u); pose.armR = wave(u + 0.17) } }
        if beam {
            let on = ease(u, 2.9, 3.2)
            for py in sy(y - 2)..<floorY { let v = Double(py - sy(y - 2)) / Double(floorY - sy(y - 2)), half = Int((4 + 7 * v) * Double(s))
                for i in -half...half where (i + py + Int(u * 12)) & 3 != 0 { blend(sx(x) + i, py, (110, 255, 215), (0.36 - 0.2 * v) * on) } }
        }
        clawd(u)
        glow((x, y), 16, (110, 255, 215), 0.16)
        let blinkA = Int(u * 5) % 2 == 0
        sprite(["......ccccc......", ".....cwccccc.....", "....ccwcccccc....", "..vvvvvvvvvvvvv..", ".vvvvvvvvvvvvvvv.", blinkA ? "vVyVVrVVyVVrVVyVv" : "vVrVVyVVrVVyVVrVv", "..VVVVVVVVVVVVV..", "....VVVVVVVVV...."], at: (x, y))
        burst(at: (-5, 0.5), since: u - landed, color: (190, 190, 210), count: 10, reach: 10)
        burst(at: (5, 0.5), since: u - landed, color: (190, 190, 210), count: 10, reach: 10)
    }

    /// A rain cloud parks overhead. Clawd sulks, then remembers the umbrella.
    private func rain(_ u: Double) {
        let x = edge * (1 - ease(u, 0, 2.4)) - (edge + 6) * ease(u, 8, 10.6), y = 25.0
        let raining = u > 2.4 && u < 8.2, brolly = ease(u, 4.6, 4.9) * (1 - ease(u, 8.9, 9.2)), up = brolly > 0.05
        pose.look = u < 2.6 || u > 8 ? toward((x, y)) : (0, 0)
        if raining && !up { pose.eyes = .sad; pose.x = sin(u * 40) * 0.25; pose.squash = 1 }
        if up { pose.armR = 1; if u < 8 { pose.eyes = .happy; pose.lift = u > 5.4 ? abs(sin(u * 4)) * 0.8 : 0 } }
        if u > 9.5 { pose.eyes = .happy; pose.lift = hop(u, 9.8, 0.5, 4); if pose.lift > 0 { pose.armL = 0; pose.armR = 0 } }
        clawd(u)
        let roof = 16 + pose.lift
        if u > 2.4 && u < 8.8 { for i in 0..<34 {
            let dx = (Scene.hash(i, 3) - 0.5) * 18, period = 0.6 + Scene.hash(i, 4) * 0.25, q = (u + Scene.hash(i, 5)) / period
            let fall = q - floor(q), born = u - fall * period
            guard born > 2.4, born < 8.2 else { continue }
            let xx = x * 0.2 + dx, stop = up && abs(xx - 1) < 10 ? roof - abs(xx - 1) * 0.3 : (abs(xx) < 6 ? 10 : 0), yy = 22 - 22 * fall * fall
            if yy > stop { for k in 0..<4 { blend(sx(xx), sy(yy) - k, (110, 180, 255), 1 - Double(k) * 0.2) } }
            else if yy > stop - 3 { for d in [-1.0, 1.0] { blend(sx(xx + d * (stop - yy) * 0.6), sy(stop + 0.6), (150, 205, 255), 0.7) } }
        } }
        if up {
            let half = Int(10 * brolly * Double(s)), cx = sx(1), base = sy(roof - 3)
            for i in -half...half {
                let v = Double(i) / Double(max(1, half)), tall = Int(sqrt(1 - v * v) * 5 * Double(s))
                let panel = Int(floor((v + 1) * 2.499)), hem = Int(abs(sin((v + 1) * 2.5 * .pi)) * Double(s) * 0.8)
                for j in 0..<max(0, tall - hem) { put(cx + i, base - hem - j, Scene.shade(panel % 2 == 0 ? 0xFF5D8F : 0xFFD1DF, j > tall - hem - s ? 1 : 0.86)) }
            }
            for j in base..<sy(pose.lift + 7) { for i in 0..<max(1, s / 2) { put(sx(pose.x + 8) + i, j, 0xD8D8E8) } }
        }
        sprite([".......wwww.........", "....wwwwwwwww.......", "...wwwwwwwwwwwwww...", ".wwwwwwwwwwwwwwwwww.", "wwwwwwwwwwwwwwwwwwww", "sssswwwwwwwwwwwsssss", ".ssssssssssssssssss."], at: (x, y))
    }

    /// A ghost sneaks up and says boo. It only wanted a friend.
    private func ghost(_ u: Double) {
        let boo = 2.8, away = ease(u, 7.6, 9.4), friends = u > 5.4
        let x = edge * (1 - ease(u, 0, 2.4)) + 14 - 3 * hop(u, boo, 0.5, 1) + 5 * away, y = 9 + sin(u * 2.6) * 1.2 + 44 * away
        if u < boo { pose.look = (-1, u < 1.6 ? 0.4 : 0) }
        else if u < 3.4 { pose.eyes = .wide; pose.look = (1, 0); pose.armL = 0; pose.armR = 0 }
        else if u < 4.7 { pose.eyes = .shut; pose.squash = 1; pose.armL = 2; pose.armR = 2 }
        else if !friends { pose.look = (1, 0.3) }
        else { pose.eyes = u < 7.6 ? .happy : .open; pose.look = toward((x, y)); if u < 6.6 || u > 7.8 { pose.armR = wave(u) } }
        pose.lift = max(hop(u, boo, 0.5, 6), max(hop(u, 6.7, 0.4, 3), hop(u, 7.1, 0.4, 3)))
        pose.x = -5 * ease(u, boo, boo + 0.4) + 5 * ease(u, 7.8, 9) + (u > 3.4 && u < 4.7 ? sin(u * 45) * 0.25 : 0)
        clawd(u)
        glow((x, y), 11, (170, 190, 255), 0.22 * (1 - away))
        let face = u < boo ? ["wwwwwwwww", "wwwwkkwww"] : u < 3.6 ? ["wwwkkkwww", "wwwkkkwww"] : friends ? ["wrkwwwkrw", "wwwkkkwww"] : ["wwwkkkwww", "wwkwwwkww"]
        sprite(["..wwwww..", ".wwwwwww.", "wwkwwwkww", "wwkwwwkww"] + face + ["wwwwwwwws", "wwwwwwwss", Int(u * 4) % 2 == 0 ? "ww.www.ss" : "w.www.wws"], at: (x, y))
        if u > boo && u < 3.6 { sprite(["yy", "yy", "yy", "..", "yy"], at: (pose.x, 14 + pose.lift)) }
        let heart = u - 5.8
        if heart > 0 && heart < 1.8 { sprite([".rr.rr.", "rrrrrrr", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."], at: (4.5, 17 + 4 * ease(heart, 0, 1.6))) }
    }

    /// A balloon carries Clawd off, and pops.
    private func balloon(_ u: Double) {
        let grab = 2.7, pop = 6.0, fall = 6.5, landed = 6.95
        let float = 12 * ease(u, 3.1, 5.4) + (u > 3.1 ? sin(u * 2.4) * 0.6 * ease(u, 3.1, 4) : 0)
        if u < grab { pose.look = toward((edge * (1 - ease(u, 0, grab)) + 8, 21)) }
        else if u < pop { pose.armR = 0; pose.lift = max(0, float); pose.x = sin((u - 3.1) * 1.6) * 3 * ease(u, 3.1, 4.4); pose.dangling = pose.lift > 0.5; pose.eyes = u < 4.2 ? .wide : .happy; pose.look = (0.4, 1) }
        else if u < landed {
            let q = max(0, (u - fall) / (landed - fall)), x = sin((pop - 3.1) * 1.6) * 3
            pose.eyes = .wide; pose.look = (0, u < fall ? 1 : -1); pose.armL = 0; pose.armR = 0; pose.dangling = true; pose.lift = 12.58 * (1 - q * q); pose.x = x
        } else {
            pose.x = sin((pop - 3.1) * 1.6) * 3 * (1 - ease(u, 8.4, 9.4)); pose.walking = u > 8.4 && u < 9.4
            pose.squash = u < landed + 0.35 ? 1 : 0; pose.eyes = u < landed + 0.35 ? .shut : u < 8.3 ? .sad : .happy
        }
        clawd(u)
        let x = u < grab ? edge * (1 - ease(u, 0, grab)) + 8 : pose.x + 8, y = u < grab ? 21 + 1.5 * sin(u * 2.2) * (1 - ease(u, 2.2, grab)) : pose.lift + 21
        if u < pop {
            for j in sy(y - 5)..<sy(y - 11.5) { put(sx(x + sin(Double(j - sy(y - 5)) / Double(s) + u * 3) * 0.4), j, 0xD8D8E8) }
            let a = Int(4.2 * Double(s)), b = Int(5.2 * Double(s))
            for j in -b...b { for i in -a...a {
                let d = Double(i * i) / Double(a * a) + Double(j * j) / Double(b * b)
                guard d <= 1 else { continue }
                let shine = abs(Double(i) / Double(s) + 1.7) < 0.7 && abs(Double(j) / Double(s) + 2.3) < 1.1
                put(sx(x) + i, sy(y) + j, shine ? 0xFFF6DC : Scene.shade(0xFF5D73, d > 0.62 && i + j > 0 ? 0.74 : 1))
            } }
            rect(sx(x) - s / 2, sy(y - 5), s, s, 0xC94659)
        }
        burst(at: (x, 33.6), since: u - pop, color: (255, 110, 130), count: 18, reach: 13)
        burst(at: (x - 13, 0.5), since: u - landed, color: (190, 190, 210), count: 10, reach: 10)
        burst(at: (x - 3, 0.5), since: u - landed, color: (190, 190, 210), count: 10, reach: 10)
    }

    /// Coffee. Clawd drinks it all, and then has rather a lot of energy.
    private func coffee(_ u: Double) {
        let toss = 4.6, go = 5.2, stop = 7.6
        var p: Spot = (edge * (1 - ease(u, 0, 1.9)) + 12, 3)
        let up = ease(u, 2.4, 3)
        p = (p.x - 12 * up, p.y + 1.2 * up + (u > 3 && u < toss ? sin(u * 9) * 0.3 : 0))
        if u >= toss { let q = u - toss; p = (edge * q / 0.8, 4.2 + 30 * q - 30 * q * q) }
        if u < 2.4 { pose.look = (toward(p).x, -0.4); if u > 1.9 { pose.lift = hop(u, 1.9, 0.4, 2) } }
        else if u < toss { pose.eyes = u < 3 ? .open : .happy; pose.armL = 3; pose.armR = 3; pose.look = (0, -0.6) }
        else if u < go { pose.eyes = .wide; pose.x = sin(u * 70) * 0.35; pose.armL = wave(u * 3); pose.armR = wave(u * 3) }
        else if u < stop {
            let q = (u - go) / (stop - go) * 4 * .pi
            pose.x = 15 * sin(q); pose.walking = true; pose.eyes = .wide; pose.look = (cos(q) > 0 ? 1 : -1, 0); pose.armL = 1; pose.armR = 1
            for k in 1..<9 { for row in 0..<4 { add(pose.x - (cos(q) > 0 ? 1 : -1) * (6 + Double(k) * 1.1), 2 + Double(row) * 2.4, (240, 151, 122), abs(cos(q)) * (0.6 - Double(k) * 0.065)) } }
        } else { pose.eyes = .happy; pose.lift = max(hop(u, 7.8, 0.4, 3), hop(u, 8.2, 0.4, 3)); if pose.lift > 0 { pose.armL = 0; pose.armR = 0 } }
        clawd(u)
        if u < toss + 0.8 {
            sprite([".nnnn...", "wwwwwww.", "wwwwww.w", "wwrrww.w", "wwwwwww.", ".ssss..."], at: (p.x + 0.8, p.y))
            if u < 3 { for k in 0..<12 { let q = (u * 0.7 + Double(k) / 12).truncatingRemainder(dividingBy: 1); add(p.x + (k % 2 == 0 ? -1.2 : 0.8) + sin(q * 7 + Double(k)) * 0.7, p.y + 3.6 + q * 6, (230, 230, 240), 0.75 * (1 - q)) } }
        }
        burst(at: (0, 8), since: u - go, color: (255, 230, 150), count: 14, reach: 13)
    }

    /// A mirror ball comes down, and Clawd can't help dancing.
    private func disco(_ u: Double) {
        let y = 30 + 40 * (1 - ease(u, 0, 1.8)) + 40 * ease(u, 8.4, 10), on = ease(u, 1.8, 2.4) * (1 - ease(u, 8, 8.5)), beat = (u - 2.2) * 2
        if u < 2.2 { pose.look = toward((0, y)); if u > 1.2 { pose.eyes = .wide } }
        else if u < 8.2 {
            let side = Int(floor(beat)) % 2 == 0, big = u > 5.2
            pose.eyes = .happy; pose.lift = abs(sin(beat * .pi)) * (big ? 3.4 : 1.6); pose.x = sin(beat * .pi / 2) * (big ? 7 : 4)
            pose.armL = side ? 0 : 3; pose.armR = side ? 3 : 0
            if big && Int(floor(beat / 2)) % 2 == 0 { pose.armL = side ? 0 : 2; pose.armR = side ? 0 : 2 }
        } else { pose.look = (0, u < 9.4 ? 1 : 0); pose.squash = u > 9.6 && u < 10 ? 1 : 0; pose.eyes = u > 9.6 ? .happy : .open }
        let lights: [RGB] = [(255, 93, 115), (62, 198, 255), (255, 210, 63), (107, 230, 117)]
        for (k, c) in lights.enumerated() where on > 0 {
            let aim = sin(u * 1.4 + Double(k) * 1.6) * 20, from = sy(y - 3)
            for py in from..<(floorY + s) {
                let v = Double(py - from) / Double(floorY - from), half = Int((0.5 + 3 * v) * Double(s)), middle = sx(aim * v)
                for i in -half...half where (i + py) & 3 != 0 { blend(middle + i, py, c, (0.42 - 0.2 * v) * on) }
            }
        }
        clawd(u)
        let n = 4 * s, tiles = [0xC4BEEA, 0x7E76B8, 0xFFF6DC, 0x6FE8E0, 0x9FA9C6]
        for j in 0..<max(0, sy(y + 4)) { put(sx(0), j, 0x7E76B8) }
        glow((0, y), 10, (200, 200, 255), 0.2)
        for j in -n...n { for i in -n...n where i * i + j * j <= n * n {
            let tile = ((i + n) / s * 3 + (j + n) / s * 2 + Int(u * 5)) % 5
            put(sx(0) + i, sy(y) + j, Scene.shade(tiles[tile], i + j > n ? 0.62 : 1))
        } }
        if on > 0.5 { for k in 0..<4 {
            let q = (u * 0.35 + Double(k) / 4).truncatingRemainder(dividingBy: 1), x = (k % 2 == 0 ? -1.0 : 1.0) * (19 + 2 * sin(q * 6 + Double(k)))
            if q < 0.85 { sprite(k < 2 ? [".yy", ".y.", ".y.", "yy.", "yy."] : [".cccc", ".c..c", ".c..c", "cc.cc", "cc.cc"], at: (x, 6 + q * 20)) }
        } }
    }

    // MARK: Clawd

    private func clawd(_ u: Double) {
        let p = pose, half = max(1, s / 2), step = Int(floor(u * 8)) % 2
        let still = p.lift < 0.05 && !p.walking
        let sink = p.squash > 0 ? s : (still && sin(u * 2.4) > 0.55 ? half : (p.walking && step == 1 ? half : 0))
        let left = sx(p.x) - 9 * s, foot = floorY - Int((p.lift * Double(s)).rounded()), top = foot - 10 * s + sink
        let main: UInt32 = 0xD97757, light: UInt32 = 0xF0977A, dark: UInt32 = 0xA9523A, eye: UInt32 = 0x140A0E

        for (i, x) in [4, 6, 11, 13].enumerated() {
            var len = 2 * s - sink, dx = 0
            if p.walking && i % 2 == step { len -= half } else if p.dangling { dx = (Int(u * 9) + i) % 2 == 0 ? half : -half } else if p.lift > 1 { len = s }
            rect(left + x * s + dx, top + 8 * s, s, max(1, len), i % 2 == 0 ? main : dark)
        }
        rect(left + 3 * s, top, 12 * s, 8 * s, main)
        rect(left + 3 * s, top, 12 * s, half, light)
        rect(left + 3 * s, top + 8 * s - half, 12 * s, half, dark)
        rect(left + s, top + Int(p.armL * Double(s)), 2 * s, 2 * s, main)
        rect(left + 15 * s, top + Int(p.armR * Double(s)), 2 * s, 2 * s, main)

        let blink = u.truncatingRemainder(dividingBy: 3.3) < 0.13 && p.eyes == .open
        let lx = Int((p.look.x * Double(s)).rounded()), ly = -Int((p.look.y * Double(s)).rounded())
        for x in [5, 12] {
            let ex = left + x * s, ey = top + 2 * s
            switch blink ? .shut : p.eyes {
            case .open: rect(ex + lx, ey + ly, s, 2 * s, eye)
            case .wide:
                rect(ex - half + lx, ey - half + ly, 2 * s, 3 * s, eye)
                rect(ex + lx + half, ey + ly, half, half, 0xFFF3E8)
            case .shut: rect(ex - half, ey + s, 2 * s, half, eye)
            case .happy:
                rect(ex - half, ey + half, 2 * s, half, eye)
                rect(ex - s, ey + s, half, half, eye); rect(ex + s + half, ey + s, half, half, eye)
            case .sad:
                rect(ex, ey + s, s, s + half, eye)
                rect(x == 5 ? ex - half : ex + half, ey + half, s, half, dark); rect(x == 5 ? ex + half : ex - half, ey, s, half, dark)
            }
        }
    }

    // MARK: Drawing helpers

    private func ease(_ u: Double, _ a: Double, _ b: Double) -> Double { let q = max(0, min(1, (u - a) / (b - a))); return q * q * (3 - 2 * q) }
    private func hop(_ u: Double, _ start: Double, _ length: Double, _ height: Double) -> Double {
        let q = (u - start) / length
        return q > 0 && q < 1 ? 4 * q * (1 - q) * height : 0
    }
    private func wave(_ u: Double) -> Double { Int(floor(u * 6)) % 2 == 0 ? 0 : 2 }
    /// Which way the eyes turn to watch a spot.
    private func toward(_ p: Spot) -> Spot {
        let dx = p.x - pose.x, dy = p.y - 7 - pose.lift, d = max(6, hypot(dx, dy))
        return (dx / d, dy / d)
    }
    private func sx(_ x: Double) -> Int { w / 2 + Int((x * Double(s)).rounded()) }
    private func sy(_ y: Double) -> Int { floorY - Int((y * Double(s)).rounded()) }

    static func hash(_ a: Int, _ b: Int) -> Double {
        var x = UInt64(bitPattern: Int64(a &* 374_761_393 &+ b &* 668_265_263))
        x = (x ^ (x >> 13)) &* 1_274_126_177
        x ^= x >> 16
        return Double(x & 0xFFFFFF) / Double(0x1000000)
    }
    static func shade(_ c: Int, _ k: Double) -> UInt32 {
        UInt32(Double(c >> 16 & 255) * k) << 16 | UInt32(Double(c >> 8 & 255) * k) << 8 | UInt32(Double(c & 255) * k)
    }
    @inline(__always) private func put(_ x: Int, _ y: Int, _ c: UInt32) { if x >= 0, y >= 0, x < w, y < h { px[y * w + x] = c } }
    @inline(__always) private func blend(_ x: Int, _ y: Int, _ c: RGB, _ a: Double) {
        guard x >= 0, y >= 0, x < w, y < h, a > 0.01 else { return }
        let o = px[y * w + x], k = min(1, a)
        func ch(_ old: UInt32, _ new: Double) -> UInt32 { UInt32(Double(old & 255) * (1 - k) + new * k) }
        px[y * w + x] = ch(o >> 16, c.r) << 16 | ch(o >> 8, c.g) << 8 | ch(o, c.b)
    }
    private func rect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: UInt32) {
        guard rw > 0, rh > 0 else { return }
        for j in y..<(y + rh) { for i in x..<(x + rw) { put(i, j, c) } }
    }
    /// A speck half a unit wide.
    private func add(_ x: Double, _ y: Double, _ c: RGB, _ a: Double) {
        let n = max(1, s / 2)
        for j in 0..<n { for i in 0..<n { blend(sx(x) + i, sy(y) + j, c, a) } }
    }
    private func twinkle(_ p: Spot, _ a: Double) {
        add(p.x, p.y, (255, 245, 210), a)
        for (dx, dy) in [(0.5, 0.0), (-0.5, 0.0), (0.0, 0.5), (0.0, -0.5)] { add(p.x + dx, p.y + dy, (255, 200, 100), a * 0.6) }
    }
    private func burst(at p: Spot, since u: Double, color: RGB, count: Int, reach: Double) {
        guard u > 0, u < 0.6 else { return }
        for k in 0..<count {
            let a = Double(k) / Double(count) * 2 * .pi + 0.3, r = reach * (0.4 + 0.6 * Scene.hash(k, 9)) * (1 - pow(1 - u / 0.6, 2))
            add(p.x + cos(a) * r, max(0, p.y + sin(a) * r), color, 1 - u / 0.6)
        }
    }
    /// Light on what is already there, in steps, fading to true black.
    private func glow(_ p: Spot, _ radius: Double, _ c: RGB, _ a: Double) {
        let n = Int(radius * Double(s)), cx = sx(p.x), cy = sy(p.y)
        for j in -n...n { for i in -n...n {
            let d = sqrt(Double(i * i + j * j)) / Double(n)
            if d < 1 { blend(cx + i, cy + j, c, a * floor((1 - d) * 6) / 6) }
        } }
    }
    private static let palette: [Character: UInt32] = [
        "p": 0x6E8BFF, "b": 0xC9D6FF, "k": 0x2A2440, "g": 0x2FA84F, "G": 0x6BE675, "r": 0xFF5D73, "y": 0xFFD23F, "w": 0xFFF6DC,
        "c": 0x6FE8E0, "v": 0xC4BEEA, "V": 0x7E76B8, "s": 0x9FA9C6, "n": 0x8A5A3C,
    ]
    /// Draws rows of letters centered on a spot, each letter one unit wide.
    private func sprite(_ rows: [String], at p: Spot) {
        let n = s, x0 = sx(p.x) - rows[0].count * n / 2, y0 = sy(p.y) - rows.count * n / 2
        for (j, row) in rows.enumerated() { for (i, ch) in row.enumerated() { if let c = Scene.palette[ch] { rect(x0 + i * n, y0 + j * n, n, n, c) } } }
    }

    private func image() -> CGImage {
        let data = px.withUnsafeBytes { Data($0) } as CFData
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}
