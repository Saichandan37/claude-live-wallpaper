import CoreGraphics
import Foundation

/// The whole world, drawn into a small pixel buffer that gets scaled up with hard edges.
final class Scene {
    typealias RGB = (r: Double, g: Double, b: Double)

    let w: Int, h: Int
    private var px: [UInt32]
    private let sky: [UInt32]
    private let planet: [Bool] // pixels the planet and its ring cover, so stars and aurora stay behind
    private let stars: [(x: Int, y: Int, phase: Double, speed: Double, big: Bool)]
    private let portrait: Bool
    private let groundY: Int
    private let unit: Int // size of one Clawd pixel, in scene pixels

    init(width: Int, height: Int) {
        w = width; h = height
        portrait = height > width
        groundY = Int(Double(height) * (portrait ? 0.74 : 0.79))
        unit = max(2, portrait ? width / 48 : height / 72)
        px = [UInt32](repeating: 0, count: width * height)
        (sky, planet) = Scene.makeSky(width, height, portrait)
        stars = (0..<(width * height / 750)).map { i in
            (Int(Scene.hash(i, 1) * Double(width)), Int(pow(Scene.hash(i, 2), 1.3) * Double(height) * 0.66),
             Scene.hash(i, 3) * 6.28, 0.5 + Scene.hash(i, 4) * 1.2, Scene.hash(i, 5) > 0.93)
        }
    }

    // MARK: Helpers

    static func hash(_ a: Int, _ b: Int) -> Double {
        var x = UInt64(bitPattern: Int64(a &* 374_761_393 &+ b &* 668_265_263))
        x = (x ^ (x >> 13)) &* 1_274_126_177
        x ^= x >> 16
        return Double(x & 0xFFFFFF) / Double(0x1000000)
    }
    static func noise(_ x: Double, _ seed: Int) -> Double {
        let i = Int(floor(x)), f = x - floor(x), s = f * f * (3 - 2 * f)
        return hash(i, seed) * (1 - s) + hash(i + 1, seed) * s
    }
    static func hex(_ v: Int) -> RGB { (Double(v >> 16 & 255), Double(v >> 8 & 255), Double(v & 255)) }
    static func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB {
        (a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t)
    }
    @inline(__always) static func pack(_ c: RGB) -> UInt32 {
        UInt32(max(0, min(255, c.r))) << 16 | UInt32(max(0, min(255, c.g))) << 8 | UInt32(max(0, min(255, c.b)))
    }
    @inline(__always) private func put(_ x: Int, _ y: Int, _ c: UInt32) {
        if x >= 0, y >= 0, x < w, y < h { px[y * w + x] = c }
    }
    /// Adds light to a pixel, for anything that glows.
    @inline(__always) private func add(_ x: Int, _ y: Int, _ c: RGB, _ a: Double) {
        guard x >= 0, y >= 0, x < w, y < h, a > 0.01 else { return }
        let o = px[y * w + x]
        px[y * w + x] = Scene.pack((Double(o >> 16 & 255) + c.r * a, Double(o >> 8 & 255) + c.g * a, Double(o & 255) + c.b * a))
    }
    private func rect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ c: UInt32) {
        guard rw > 0, rh > 0 else { return }
        for j in y..<(y + rh) { for i in x..<(x + rw) { put(i, j, c) } }
    }
    private func glow(_ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ c: RGB, _ a: Double) {
        for j in -ry...ry { for i in -rx...rx {
            let d = sqrt(Double(i * i) / Double(rx * rx) + Double(j * j) / Double(ry * ry))
            if d < 1 { add(cx + i, cy + j, c, a * floor((1 - d) * 5 + 0.5) / 5) } // stepped, to stay pixel-like
        } }
    }

    // MARK: Still sky and ringed planet

    private static func makeSky(_ w: Int, _ h: Int, _ portrait: Bool) -> ([UInt32], [Bool]) {
        let stops: [(Double, RGB)] = [(0, hex(0x060818)), (0.3, hex(0x11123A)), (0.55, hex(0x2E1C62)), (0.72, hex(0x6A2F86)), (0.85, hex(0xB0508F))]
        let bayer: [Double] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
        var out = [UInt32](repeating: 0, count: w * h), covered = [Bool](repeating: false, count: w * h)
        for y in 0..<h { for x in 0..<w {
            let v = floor(Double(y) / Double(h) * 40 + bayer[(y & 3) * 4 + (x & 3)] / 16) / 40
            var c = stops.last!.1
            for k in 1..<stops.count where v < stops[k].0 {
                c = mix(stops[k - 1].1, stops[k].1, max(0, (v - stops[k - 1].0) / (stops[k].0 - stops[k - 1].0))); break
            }
            out[y * w + x] = pack(c)
        } }
        let R = Double(portrait ? w : h) * (portrait ? 0.19 : 0.15)
        let cx = Double(w) * (portrait ? 0.7 : 0.76), cy = Double(h) * (portrait ? 0.4 : 0.27)
        let tilt = -0.35
        for y in 0..<h { for x in 0..<w {
            let dx = Double(x) - cx, dy = Double(y) - cy, d = sqrt(dx * dx + dy * dy)
            let u = dx * cos(tilt) + dy * sin(tilt), q = -dx * sin(tilt) + dy * cos(tilt)
            let ring = sqrt(u * u + q * q * 14) / R
            let dither = (bayer[(y & 3) * 4 + (x & 3)] / 16 - 0.5) * 0.2
            if d < R {
                let light = max(0.12, min(1, 0.62 - (dx * 0.7 + dy * 0.6) / R * 0.6 + dither))
                let band = sin(q / R * 11 + sin(u / R * 3) * 0.6) > 0.25
                let c = mix(hex(0x1C1448), band ? hex(0x5CE0D2) : hex(0x3AA6C4), floor(light * 5) / 5)
                out[y * w + x] = pack(c); covered[y * w + x] = true
            }
            if ring > 1.35, ring < 2.1, !(ring > 1.72 && ring < 1.79), d >= R || q > 0 {
                out[y * w + x] = pack(mix(hex(0x6B4C9A), hex(0xFFD9A8), max(0, min(1, 0.55 - dx / R * 0.22 + dither)))); covered[y * w + x] = true
            }
        } }
        return (out, covered)
    }

    // MARK: Clawd's routine (repeats every `cycle` seconds)

    static let cycle = 24.0
    private static let walkEnd = 14.0, speed = 26.0, ramp = 0.6

    static func distance(_ t: Double) -> Double {
        let n = floor(t / cycle), u = t - n * cycle
        func d(_ u: Double) -> Double { // speed ramps up, holds, then ramps down
            let a = min(u, ramp), c = min(max(u - (walkEnd - ramp), 0), ramp)
            return speed * (a * a / (2 * ramp) + max(0, min(u, walkEnd - ramp) - ramp) + c - c * c / (2 * ramp))
        }
        return n * d(walkEnd) + d(min(u, walkEnd))
    }
    private static func hop(_ u: Double, _ start: Double, _ length: Double, _ height: Double) -> Double {
        let p = (u - start) / length
        return p > 0 && p < 1 ? 4 * p * (1 - p) * height : 0
    }

    // MARK: Frame

    func render(_ t: Double) -> CGImage {
        px = sky
        let travel = Scene.distance(t) * (portrait ? 0.8 : 1)
        drawStars(t); drawAurora(t); drawMeteor(t); drawSaucer(t)
        ridge(base: 0.70, amp: 0.2, scale: 38, scroll: travel * 0.12, seed: 11, top: Scene.hex(0x5B3A8C), body: Scene.hex(0x3A2670), fade: Scene.hex(0x7A3E8C))
        ridge(base: 0.745, amp: 0.15, scale: 24, scroll: travel * 0.3, seed: 23, top: Scene.hex(0x37307A), body: Scene.hex(0x211B52), fade: Scene.hex(0x3E2A74))
        drawGround(t, travel)
        drawPlants(t, travel)
        drawClawd(t)
        drawFireflies(t, travel)
        drawForeground(travel)
        return image()
    }

    private func drawStars(_ t: Double) {
        for s in stars {
            let i = s.y * w + s.x
            if planet[i] { continue }
            let a = 0.45 + 0.4 * sin(t * s.speed + s.phase)
            add(s.x, s.y, (190, 210, 255), a)
            if s.big { for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { add(s.x + dx, s.y + dy, (150, 180, 255), a * 0.4) } }
        }
    }

    private func drawAurora(_ t: Double) {
        let ribbons: [(Double, Double, RGB, Double)] = [(0.30, 0.20, (30, 235, 170), 0), (0.40, 0.17, (120, 90, 255), 2.4)]
        for (base, tall, color, ph) in ribbons {
            for x in 0..<w {
                let f = Double(x) / 90
                let bottom = Double(h) * (base + 0.035 * sin(f + t * 0.16 + ph) + 0.02 * sin(f * 2.3 - t * 0.11 + ph))
                let rays = 0.55 + 0.45 * Scene.noise(Double(x) / 5 + t * 0.7, 40 + Int(ph))
                let power = rays * max(0, 0.35 + 0.65 * sin(f * 0.8 - t * 0.13 + ph)) * 0.42
                let len = Double(h) * tall * (0.6 + 0.4 * rays)
                guard power > 0.02 else { continue }
                for y in max(0, Int(bottom - len))..<max(1, Int(bottom)) where !planet[y * w + x] {
                    let v = (Double(y) - (bottom - len)) / len
                    add(x, y, color, floor(v * v * 8) / 8 * power)
                }
            }
        }
    }

    private func drawMeteor(_ t: Double) {
        let n = Int(floor(t / 8)), u = t - Double(n) * 8 - 2
        guard u > 0, u < 1.1 else { return }
        let x0 = (0.35 + 0.6 * Scene.hash(n, 71)) * Double(w), y0 = (0.05 + 0.2 * Scene.hash(n, 72)) * Double(h)
        for k in 0..<26 {
            let s = u * 110 - Double(k)
            if s > 0 { add(Int(x0 - s), Int(y0 + s * 0.45), (255, 240, 220), (1 - Double(k) / 26) * (1 - u / 1.1)) }
        }
    }

    private func drawSaucer(_ t: Double) {
        let p = (t + 6).truncatingRemainder(dividingBy: 48) / 30
        guard p < 1 else { return }
        let x = Int(Double(w + 60) * p) - 30, y = Int(Double(h) * (portrait ? 0.53 : 0.44) + sin(t * 1.4) * 4)
        for j in 0..<30 { let half = 3 + j / 3; for i in -half...half where (i + j) & 1 == 0 { add(x + i, y + 4 + j, (110, 255, 220), 0.3 * (1 - Double(j) / 30)) } }
        rect(x - 3, y - 4, 7, 1, 0x9FF5E6); rect(x - 4, y - 3, 9, 3, 0x57C7D6)
        rect(x - 9, y, 19, 2, 0xB9B4DC); rect(x - 12, y + 1, 25, 1, 0x8780BC); rect(x - 7, y + 2, 15, 1, 0x5C5596)
        for k in 0..<5 where (Int(t * 4) + k) % 5 < 2 { put(x - 8 + k * 4, y + 1, 0xFFE27A) }
    }

    private func ridge(base: Double, amp: Double, scale: Double, scroll: Double, seed: Int, top: RGB, body: RGB, fade: RGB) {
        for x in 0..<w {
            let wx = (Double(x) + floor(scroll)) / scale
            let n = abs(Scene.noise(wx, seed) - 0.5) * 1.3 + Scene.noise(wx * 2.7, seed + 1) * 0.25 + Scene.noise(wx * 9, seed + 2) * 0.07
            let y0 = Int(Double(h) * (base - amp * n * (portrait ? 0.6 : 1)))
            for y in max(0, y0)..<max(y0, groundY) where y < h {
                let v = Double(y - y0) / Double(max(1, groundY - y0))
                put(x, y, Scene.pack(y - y0 < 2 ? top : Scene.mix(body, fade, floor(v * 6) / 6)))
            }
        }
    }

    private func bump(_ wx: Int) -> Int { Int(Scene.noise(Double(wx) / 14, 31) * 3) }

    private func drawGround(_ t: Double, _ travel: Double) {
        let off = Int(floor(travel))
        for x in 0..<w {
            let wx = x + off, y0 = groundY - 1 + bump(wx)
            for y in y0..<h {
                let d = y - y0
                var c = Scene.mix(Scene.hex(0x1D1748), Scene.hex(0x070715), min(1, floor(Double(d) / Double(h - groundY) * 7) / 6))
                if d < 1 { c = Scene.hex(0x4FE0C0) } else if d < 3 { c = Scene.hex(0x247C86) } else if Scene.hash(wx, y) > 0.985 { c = Scene.hex(0x4B3A8E) }
                put(x, y, Scene.pack(c))
            }
        }
    }

    private func drawPlants(_ t: Double, _ travel: Double) {
        let gap = 34, off = Int(floor(travel))
        for k in (off / gap - 2)...((off + w) / gap + 2) {
            let r = Scene.hash(k, 51), wx = k * gap + Int(Scene.hash(k, 52) * 20), x = wx - off, y = groundY - 1 + bump(wx)
            let pulse = 0.6 + 0.4 * sin(t * 1.3 + Double(k) * 1.7)
            if r < 0.36 { // crystals
                let tint = Scene.hash(k, 53) > 0.5 ? Scene.hex(0x4DE3FF) : Scene.hex(0xE66BFF)
                glow(x, y - 8, 20, 16, tint, 0.28 * pulse)
                for (dx, tall, half) in [(-5, 9, 2), (0, 17, 3), (6, 12, 2)] {
                    let hgt = tall + Int(r * 22)
                    for j in 0..<hgt {
                        let hw = min(half, j)
                        for i in -hw...hw {
                            let c = Scene.mix(tint, i < 0 ? (255, 255, 255) : (30, 20, 90), i < 0 ? 0.45 * pulse : (i == 0 ? 0.1 : 0.5))
                            put(x + dx + i, y - hgt + j, Scene.pack(c))
                        }
                    }
                }
            } else if r < 0.66 { // glowing mushrooms
                let tall = 7 + Int(r * 14), sway = Int((sin(t * 0.9 + Double(k)) * 1.2).rounded())
                rect(x, y - tall, 2, tall, 0x8F86D8)
                glow(x + sway, y - tall, 14, 10, Scene.hex(0x57FFB0), 0.3 * pulse)
                rect(x - 3 + sway, y - tall - 3, 8, 1, 0x9DFFD2); rect(x - 5 + sway, y - tall - 2, 12, 2, 0x35D69A); rect(x - 5 + sway, y - tall, 12, 1, 0x1B8E78)
            } else { // tufts of grass
                for i in 0..<5 {
                    let b = 3 + Int(Scene.hash(k, 60 + i) * 6), sway = Int((sin(t * 1.6 + Double(k + i)) * 1.3).rounded())
                    for j in 0..<b { put(x + i * 2 + (j > b / 2 ? sway : 0), y - j, j > b / 2 ? 0x4FE0C0 : 0x247C86) }
                }
            }
        }
    }

    private func drawClawd(_ t: Double) {
        let u = t - floor(t / Scene.cycle) * Scene.cycle, walking = u < Scene.walkEnd
        // Hops over the course of a walk, then three happy jumps on the spot.
        let hops = [(4.6, 0.9, 6.0), (10.2, 0.9, 6.0), (17.0, 0.7, 7.0), (17.9, 0.7, 7.0), (18.8, 0.8, 9.0)]
        let lift = hops.map { Scene.hop(u, $0.0, $0.1, $0.2) }.max()!
        let airborne = lift > 0.05, step = Int(floor(u * 7)) % 4
        let bob = walking && !airborne && step % 2 == 1 ? 1 : (!walking && !airborne && sin(u * 3) > 0.6 ? 1 : 0)
        let s = unit, cx = Int(Double(w) * (portrait ? 0.5 : 0.42)), foot = groundY + 2
        let left = cx - 9 * s, top = foot - 10 * s - Int(lift * Double(s)) + bob * max(1, s / 2)

        glow(cx, foot, 11 * s, 2 * s + 2, Scene.hex(0xFF8A5C), airborne ? 0.18 : 0.34)
        for j in 0..<max(2, s / 2) {
            let half = Int(Double(6 * s) * (1 - lift / 18)) - j * 2
            rect(cx - half, foot + j, half * 2, 1, 0x0B0A22)
        }

        let main: UInt32 = 0xD97757, light: UInt32 = 0xF0977A, dark: UInt32 = 0xA9523A, eye: UInt32 = 0x1A0F14
        func part(_ x: Int, _ y: Int, _ pw: Int, _ ph: Int, _ c: UInt32) { rect(left + x * s, top + y * s, pw * s, ph * s, c) }

        // Legs: pairs alternate while walking, tuck in while in the air.
        let bodyDrop = bob * max(1, s / 2)
        for (i, x) in [4, 6, 11, 13].enumerated() {
            let up = walking && !airborne && (step / 2 == i % 2)
            let len = airborne ? s : (up ? s : 2 * s) - bodyDrop
            rect(left + x * s + (up ? s / 2 : 0), top + 8 * s, s, max(1, len), i % 2 == 0 ? main : dark)
        }
        part(3, 0, 12, 8, main); part(3, 0, 12, 1, light)
        rect(left + 3 * s, top + 8 * s - max(1, s / 2), 12 * s, max(1, s / 2), dark)

        // Arms: down at the sides, up when jumping, one waving at the end.
        let waving = u > 20.4 && u < 23.2, wave = Int(floor(u * 6)) % 2
        let armL = airborne ? 2 : 4, armR = airborne ? 2 : (waving ? 1 + wave : 4)
        part(1, armL, 2, 2, main); part(15, armR, 2, 2, main)

        // Eyes: look around when stopped, blink now and then, happy squint in mid-jump.
        var look = walking ? s : 0
        if u > 14.6 && u < 15.5 { look = -s } else if u > 15.5 && u < 16.5 { look = s }
        let blink = u.truncatingRemainder(dividingBy: 3.7) < 0.14
        for x in [5, 12] {
            let ex = left + x * s + look
            if airborne && !walking || waving {
                rect(ex - s / 2, top + 2 * s + s / 2, 2 * s, max(1, s / 2), eye)
                rect(ex - s / 2, top + 3 * s, max(1, s / 2), max(1, s / 2), eye); rect(ex + s, top + 3 * s, max(1, s / 2), max(1, s / 2), eye)
            } else if blink { rect(ex, top + 3 * s, s, max(1, s / 3), eye) } else { rect(ex, top + 2 * s, s, 2 * s, eye) }
        }

        // Puffs of dust when it lands, sparkles for the last jumps.
        for (i, hop) in hops.enumerated() {
            let since = u - hop.0 - hop.1
            if since > 0, since < 0.5 { for k in 0..<10 {
                let dir = k % 2 == 0 ? 1.0 : -1.0, far = (Double(6 * s) + since * 60 * (0.4 + Scene.hash(k, 80))) * dir
                add(cx + Int(far), foot - Int(since * 22 * Scene.hash(k, 81)), (150, 235, 215), 0.9 - since * 1.8)
            } }
            let into = u - hop.0
            if i >= 2, into > 0.2, into < 1 { for k in 0..<7 {
                let a = Double(k) / 7 * 6.28 + Double(i), r = Double(s) * (7 + into * 9)
                star(cx + Int(cos(a) * r), foot - 9 * s + Int(sin(a) * r * 0.7), 1 - into, k)
            } }
        }
    }
    private func star(_ x: Int, _ y: Int, _ a: Double, _ k: Int) {
        let c: RGB = k % 2 == 0 ? (255, 200, 120) : (255, 130, 100)
        for d in -2...2 { add(x + d, y, c, a); add(x, y + d, c, a); if abs(d) == 1 { add(x + d, y + d, c, a * 0.6); add(x + d, y - d, c, a * 0.6) } }
    }

    private func drawFireflies(_ t: Double, _ travel: Double) {
        for i in 0..<(w / 14) {
            let span = Double(w + 20), drift = Scene.hash(i, 90) * span + sin(t * 0.5 + Double(i)) * 12 - travel * 0.7
            let x = Int(drift - floor(drift / span) * span) - 10
            let y = groundY - 6 - Int(Scene.hash(i, 91) * Double(h) * 0.2 + sin(t * 0.8 + Double(i) * 2) * 5)
            let a = max(0, sin(t * (0.7 + Scene.hash(i, 92)) + Double(i)))
            add(x, y, (200, 255, 150), a); for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { add(x + dx, y + dy, (120, 220, 90), a * 0.35) }
        }
    }

    private func drawForeground(_ travel: Double) {
        let off = floor(travel * 1.7), depth = Double(h - groundY)
        for x in 0..<w {
            let wx = Double(x) + off
            let y0 = h - Int(depth * (0.12 + 0.34 * Scene.noise(wx / 46, 61) + 0.08 * Scene.noise(wx / 7, 62)))
            for y in y0..<h { put(x, y, y == y0 ? 0x2A2160 : 0x05050F) }
        }
    }

    private func image() -> CGImage {
        let data = px.withUnsafeBytes { Data($0) } as CFData
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}
