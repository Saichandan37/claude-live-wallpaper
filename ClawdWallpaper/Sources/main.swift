import AppKit
import ServiceManagement

final class WallpaperView: NSView {
    private var scene: Scene?
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.magnificationFilter = .nearest
        layer?.contentsGravity = .resizeAspectFill
        layer?.actions = ["contents": NSNull()]
    }
    required init?(coder: NSCoder) { fatalError() }

    func draw(at t: Double) {
        if scene == nil {
            let backing = window?.backingScaleFactor ?? 1
            let W = bounds.width * backing, H = bounds.height * backing
            let k = max(1, (min(W, H) / 288).rounded())
            scene = Scene(width: Int((W / k).rounded(.up)), height: Int((H / k).rounded(.up)))
        }
        // Reading the pointer's position needs no permission.
        if let frame = window?.frame {
            let m = NSEvent.mouseLocation, k = CGFloat(scene!.w) / bounds.width
            scene!.pointer = frame.contains(m) ? CGPoint(x: (m.x - frame.minX) * k, y: (frame.maxY - m.y) * k) : nil
        }
        layer?.contents = scene!.render(t)
    }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var windows: [NSWindow] = []
    private var status: NSStatusItem!
    private var timer: Timer?
    private var time = 0.0, last = CACurrentMediaTime(), paused = false, asleep = false
    private let pauseItem = NSMenuItem(title: "Pause", action: #selector(togglePause), keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ n: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.image = App.icon()
        status.button?.toolTip = "Clawd Wallpaper"
        let menu = NSMenu()
        menu.delegate = self
        for item in [pauseItem, loginItem, .separator(),
                     NSMenuItem(title: "Add iPhone Wallpapers to Photos…", action: #selector(addToPhotos), keyEquivalent: ""),
                     .separator(),
                     NSMenuItem(title: "Quit Clawd Wallpaper", action: #selector(quit), keyEquivalent: "")] {
            if item.action != nil { item.target = self }
            menu.addItem(item)
        }
        status.menu = menu

        rebuild()
        NotificationCenter.default.addObserver(self, selector: #selector(rebuild), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(sleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(wake), name: NSWorkspace.screensDidWakeNotification, object: nil)
        let t = Timer(timeInterval: 1.0 / 24, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.008
        RunLoop.main.add(t, forMode: .common)
        timer = t
        DispatchQueue.main.async { self.offerLogin() }
    }

    /// Asked once. Without it, the wallpaper is gone after a restart.
    private func offerLogin() {
        guard !UserDefaults.standard.bool(forKey: "askedAboutLogin") else { return }
        UserDefaults.standard.set(true, forKey: "askedAboutLogin")
        guard SMAppService.mainApp.status != .enabled else { return }
        let a = NSAlert()
        a.messageText = "Keep Clawd after a restart?"
        a.informativeText = "Clawd Wallpaper can open by itself when you log in. You can change this in its menu at any time."
        a.addButton(withTitle: "Open at Login"); a.addButton(withTitle: "Not Now")
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { toggleLogin() }
    }

    /// One window per display, under the desktop icons and on every Space.
    @objc private func rebuild() {
        windows.forEach { $0.orderOut(nil) }
        windows = NSScreen.screens.map { screen in
            let win = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            win.isReleasedWhenClosed = false
            win.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            win.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            win.ignoresMouseEvents = true
            win.backgroundColor = .black
            let view = WallpaperView(frame: NSRect(origin: .zero, size: screen.frame.size))
            win.contentView = view
            win.setFrame(screen.frame, display: true)
            win.orderFront(nil)
            view.draw(at: time)
            return win
        }
    }

    private func tick() {
        let now = CACurrentMediaTime(), dt = min(now - last, 0.1)
        last = now
        guard !paused, !asleep else { return }
        time += dt
        // A display fully covered by other windows isn't redrawn, to save power.
        for w in windows where w.occlusionState.contains(.visible) { (w.contentView as? WallpaperView)?.draw(at: time) }
    }

    @objc private func sleep() { asleep = true }
    @objc private func wake() { asleep = false }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func togglePause() { paused.toggle(); pauseItem.title = paused ? "Resume" : "Pause" }
    func menuWillOpen(_ menu: NSMenu) { loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off }
    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { tell("Couldn't change Open at Login", error.localizedDescription) }
    }
    @objc private func addToPhotos() {
        Task { @MainActor in
            do {
                let files = try await LivePhoto.exportAll(to: FileManager.default.temporaryDirectory.appendingPathComponent("ClawdWallpaper"))
                try await LivePhoto.addToPhotos(files)
                tell("Twenty Live Photos added to Photos", "With iCloud Photos on, they will reach your iPhone by themselves. Otherwise, AirDrop them from the Photos app. Then on the iPhone: Settings > Wallpaper > Add New Wallpaper > Live Photo. Set up one Lock Screen for each reaction you want.")
            } catch { tell("Couldn't add the wallpaper", error.localizedDescription) }
        }
    }
    private func tell(_ title: String, _ text: String) {
        let a = NSAlert(); a.messageText = title; a.informativeText = text
        NSApp.activate(ignoringOtherApps: true); a.runModal()
    }

    /// Clawd's outline on an 18 x 12 grid.
    static let shape: [(Int, Int, Int, Int)] = [(3, 0, 12, 2), (3, 2, 2, 2), (6, 2, 6, 2), (13, 2, 2, 2), (1, 4, 16, 2), (3, 6, 12, 2), (4, 8, 1, 2), (6, 8, 1, 2), (11, 8, 1, 2), (13, 8, 1, 2)]
    static func icon() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 12), flipped: true) { _ in
            NSColor.black.setFill()
            for (x, y, w, h) in shape { NSRect(x: x, y: y + 1, width: w, height: h).fill() }
            return true
        }
        img.isTemplate = true
        return img
    }
}

func savePNG(_ image: CGImage, _ scale: Int, _ path: String) {
    let c = CGContext(data: nil, width: image.width * scale, height: image.height * scale, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .none
    c.draw(image, in: CGRect(x: 0, y: 0, width: c.width, height: c.height))
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let args = CommandLine.arguments
if args.count == 7, args[1] == "--frame" { // --frame width height scale time file.png
    savePNG(Scene(width: Int(args[2])!, height: Int(args[3])!).render(Double(args[5])!), Int(args[4])!, args[6])
} else if args.count == 3, args[1] == "--export" { // --export folder
    Task {
        do {
            for files in try await LivePhoto.exportAll(to: URL(fileURLWithPath: args[2])) {
                print(files.photo.deletingPathExtension().lastPathComponent, "- accepted as a Live Photo:", await LivePhoto.isValid(files))
            }
            exit(0)
        } catch { print("failed:", error); exit(1) }
    }
    RunLoop.main.run()
} else if args.count == 6, args[1] == "--sheet" { // --sheet width height scale file.png: moments from every act
    let W = Int(args[2])!, H = Int(args[3])!, k = Int(args[4])!, cols = 5, rows = Scene.Act.allCases.count, scene = Scene(width: W, height: H)
    let c = CGContext(data: nil, width: W * k * cols, height: H * k * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    c.interpolationQuality = .none
    let moments: [Scene.Act: [Double]] = [.butterfly: [1.8, 2.8, 5.6, 7.8, 8.6], .ball: [0.9, 2.05, 3.3, 5.1, 6.4], .bug: [1.5, 3.1, 3.9, 4.35, 5.2],
                                          .star: [1.2, 2.05, 3.48, 5, 7], .saucer: [2, 3.8, 5.5, 6.7, 7.9], .rain: [1.8, 3.8, 5.8, 8.6, 10],
                                          .ghost: [1.7, 3, 4.2, 6.3, 8.2], .balloon: [1.5, 3.6, 5.4, 6.2, 7.6], .coffee: [1.5, 3.6, 4.9, 5.4, 8], .disco: [1.3, 3, 5.4, 7, 9],
                                          .cat: [1.4, 3.45, 5.9, 7.55, 8.8], .rocket: [1.4, 3.7, 4.9, 5.9, 8], .snow: [2, 4.2, 6, 6.35, 7.4], .bubbles: [1.8, 2.7, 3.8, 5.5, 7.2],
                                          .flower: [0.4, 3.4, 5, 6.6, 8.2], .gift: [0.6, 3.3, 4.15, 6.2, 8.4], .fireworks: [1.3, 2, 3.3, 5, 7.9], .skate: [1.8, 3.4, 4.6, 4.85, 7.3],
                                          .cake: [1.4, 3.4, 5.6, 6.6, 7.3], .night: [1.4, 3.4, 5.2, 7, 9]]
    for (r, act) in Scene.Act.allCases.enumerated() { for (i, m) in moments[act]!.enumerated() {
        c.draw(scene.render(Scene.start(of: act) + m), in: CGRect(x: i * W * k + 1, y: (rows - 1 - r) * H * k + 1, width: W * k - 2, height: H * k - 2))
    } }
    savePNG(c.makeImage()!, 1, args[5])
} else if args.count == 2, args[1] == "--open-at-login" { // the same as the menu item, for scripts
    do {
        if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
        UserDefaults.standard.set(true, forKey: "askedAboutLogin")
        print("open at login:", SMAppService.mainApp.status == .enabled ? "on" : "not on, status \(SMAppService.mainApp.status.rawValue)")
    } catch { print("failed:", error.localizedDescription); exit(1) }
} else if args.count == 2, args[1] == "--bench" {
    let s = Scene(width: 512, height: 288), a = CACurrentMediaTime()
    for i in 0..<240 { _ = s.render(Double(i) / 24) }
    print("ms per frame:", (CACurrentMediaTime() - a) / 240 * 1000)
} else {
    let app = NSApplication.shared, delegate = App()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
