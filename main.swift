// Copyright (c) 2026 Joelle Maslak
// SPDX-License-Identifier: Artistic-2.0

import Cocoa
import ServiceManagement

// MARK: - Tunables

let reversalsNeeded = 10             // direction changes required to count as a jiggle
let jiggleWindow: TimeInterval = 0.6 // ...within this many seconds
let minSegment: CGFloat = 20         // px travelled in one direction for a reversal to count
let holdTime: TimeInterval = 2.0     // how long the overlay stays after the last jiggle
let arrowSize: CGFloat = 320
let cursorScale: CGFloat = 5

// MARK: - Jiggle detection (O(1) per event)

/// Counts direction reversals along one axis.
struct AxisTracker {
    var dir = 0
    var segment: CGFloat = 0

    /// Returns true when this delta reverses a sufficiently long stroke.
    mutating func feed(_ delta: CGFloat) -> Bool {
        guard delta != 0 else { return false }
        let sign = delta > 0 ? 1 : -1
        if sign == dir { segment += abs(delta); return false }
        let reversed = dir != 0 && segment >= minSegment
        dir = sign
        segment = abs(delta)
        return reversed
    }
}

struct JiggleDetector {
    var x = AxisTracker()
    var y = AxisTracker()
    var last: NSPoint?
    var reversals: [TimeInterval] = []

    mutating func feed(_ p: NSPoint, at t: TimeInterval) -> Bool {
        defer { last = p }
        guard let l = last else { return false }
        if x.feed(p.x - l.x) { reversals.append(t) }
        if y.feed(p.y - l.y) { reversals.append(t) }
        reversals.removeAll { t - $0 > jiggleWindow }
        return reversals.count >= reversalsNeeded
    }
}

// MARK: - Overlay windows

func makeOverlay(frame: NSRect, content: NSView) -> NSWindow {
    let w = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
    w.isOpaque = false
    w.backgroundColor = .clear
    w.hasShadow = false
    w.ignoresMouseEvents = true
    w.level = .screenSaver
    w.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
    w.contentView = content
    return w
}

final class ArrowView: NSView {
    var angle: CGFloat = 0 { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.translateBy(x: bounds.midX, y: bounds.midY)
        ctx.rotate(by: angle)
        let l = bounds.width * 0.45
        let p = NSBezierPath()
        p.move(to: NSPoint(x: l, y: 0))
        p.line(to: NSPoint(x: 0, y: l * 0.6))
        p.line(to: NSPoint(x: 0, y: l * 0.25))
        p.line(to: NSPoint(x: -l, y: l * 0.25))
        p.line(to: NSPoint(x: -l, y: -l * 0.25))
        p.line(to: NSPoint(x: 0, y: -l * 0.25))
        p.line(to: NSPoint(x: 0, y: -l * 0.6))
        p.close()
        p.lineJoinStyle = .round
        NSColor.systemYellow.withAlphaComponent(0.9).setFill()
        p.fill()
        NSColor.black.setStroke()
        p.lineWidth = 8
        p.stroke()
    }
}

struct ArrowOverlay {
    let screen: NSScreen
    let window: NSWindow
    let view: ArrowView

    init(screen: NSScreen) {
        self.screen = screen
        let f = screen.frame
        let r = NSRect(x: f.midX - arrowSize / 2, y: f.midY - arrowSize / 2, width: arrowSize, height: arrowSize)
        view = ArrowView(frame: NSRect(origin: .zero, size: r.size))
        window = makeOverlay(frame: r, content: view)
    }
}

// MARK: - Controller

final class Controller {
    var detector = JiggleDetector()
    var arrows: [ArrowOverlay] = []
    var cursorWindow: NSWindow!
    var hotSpot = NSPoint.zero
    var cursorSize = NSSize.zero
    var timer: Timer?
    var visibleUntil: TimeInterval = 0

    init() {
        let cur = NSCursor.arrow
        cursorSize = NSSize(width: cur.image.size.width * cursorScale, height: cur.image.size.height * cursorScale)
        hotSpot = NSPoint(x: cur.hotSpot.x * cursorScale, y: cur.hotSpot.y * cursorScale)
        let iv = NSImageView(frame: NSRect(origin: .zero, size: cursorSize))
        iv.image = cur.image
        iv.imageScaling = .scaleAxesIndependently
        cursorWindow = makeOverlay(frame: NSRect(origin: .zero, size: cursorSize), content: iv)

        rebuildArrows()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.rebuildArrows()
        }

        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] e in
            self?.handle(e)
        }
    }

    func rebuildArrows() {
        arrows.forEach { $0.window.orderOut(nil) }
        arrows = NSScreen.screens.map(ArrowOverlay.init)
        if timer != nil { arrows.forEach { $0.window.orderFrontRegardless() } }
    }

    func handle(_ e: NSEvent) {
        let now = e.timestamp
        guard detector.feed(NSEvent.mouseLocation, at: now) else { return }
        visibleUntil = ProcessInfo.processInfo.systemUptime + holdTime
        if timer == nil { show() }
    }

    func show() {
        cursorWindow.orderFrontRegardless()
        arrows.forEach { $0.window.orderFrontRegardless() }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60, repeats: true) { [weak self] _ in self?.tick() }
        tick()
    }

    func hide() {
        timer?.invalidate()
        timer = nil
        cursorWindow.orderOut(nil)
        arrows.forEach { $0.window.orderOut(nil) }
    }

    func tick() {
        if ProcessInfo.processInfo.systemUptime > visibleUntil { hide(); return }
        let m = NSEvent.mouseLocation
        cursorWindow.setFrameOrigin(NSPoint(x: m.x - hotSpot.x, y: m.y - (cursorSize.height - hotSpot.y)))
        for a in arrows {
            let f = a.screen.frame
            a.window.alphaValue = f.contains(m) ? 0 : 1
            a.view.angle = atan2(m.y - f.midY, m.x - f.midX)
        }
    }
}

// MARK: - Start at login

/// Menu item backed by the system's login item state, which the user can also change in System Settings.
final class LoginItem: NSObject, NSMenuDelegate {
    let item = NSMenuItem(title: "Start at Login", action: #selector(toggle), keyEquivalent: "")

    override init() {
        super.init()
        item.target = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        switch SMAppService.mainApp.status {
        case .enabled: item.state = .on
        case .requiresApproval: item.state = .mixed // registered, but switched off in System Settings
        default: item.state = .off
        }
    }

    @objc func toggle() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }
}

// MARK: - About window

final class AboutWindow: NSObject {
    static let sourceURL = "https://github.com/jmaslak/mouse-locate"

    private lazy var window = makeWindow()

    @objc func show() {
        if !window.isVisible { window.center() }
        NSApp.activate(ignoringOtherApps: true) // accessory apps are not activated by their own menu
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let info = Bundle.main.infoDictionary ?? [:]

        let icon = NSImageView(image: NSApp.applicationIconImage)
        let name = NSTextField(labelWithString: "Mouse Locate")
        name.font = .boldSystemFont(ofSize: 20)
        let version = NSTextField(labelWithString: "Version \(info["CFBundleShortVersionString"] as? String ?? "unknown")")
        let copyright = NSTextField(labelWithString: info["NSHumanReadableCopyright"] as? String ?? "")
        copyright.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        copyright.textColor = .secondaryLabelColor

        let stack = NSStackView(views: [icon, name, version, makeLink(), copyright, makeLicenseView()])
        stack.orientation = .vertical
        stack.setCustomSpacing(16, after: copyright)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            icon.widthAnchor.constraint(equalToConstant: 96),
            icon.heightAnchor.constraint(equalToConstant: 96),
        ])

        let w = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "About Mouse Locate"
        w.isReleasedWhenClosed = false
        w.contentView = content
        w.setContentSize(content.fittingSize)
        return w
    }

    private func makeLink() -> NSTextField {
        let link = NSTextField(labelWithAttributedString: NSAttributedString(string: Self.sourceURL, attributes: [
            .link: Self.sourceURL,
            .font: NSFont.systemFont(ofSize: NSFont.systemFontSize),
        ]))
        link.isSelectable = true // links in a text field are only clickable when both of these are set
        link.allowsEditingTextAttributes = true
        return link
    }

    private func makeLicenseView() -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.borderType = .bezelBorder
        let text = scroll.documentView as! NSTextView
        text.isEditable = false
        text.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        text.textContainerInset = NSSize(width: 6, height: 8)
        if let url = Bundle.main.url(forResource: "LICENSE", withExtension: nil),
           let license = try? String(contentsOf: url, encoding: .utf8) {
            text.string = license
        } else {
            text.string = "The license file is missing from this copy of the app. See \(Self.sourceURL)"
        }
        NSLayoutConstraint.activate([
            scroll.widthAnchor.constraint(equalToConstant: 560), // fits the license's 72 columns
            scroll.heightAnchor.constraint(equalToConstant: 280),
        ])
        return scroll
    }
}

// MARK: - Update check

/// Compares this copy's version with the latest GitHub release. Runs only when the user asks.
final class UpdateChecker: NSObject {
    private static let latestAPI = URL(string: "https://api.github.com/repos/jmaslak/mouse-locate/releases/latest")!
    private static let downloadPage = URL(string: AboutWindow.sourceURL + "/releases/latest")!

    private struct Release: Decodable { let tag_name: String }

    let item = NSMenuItem(title: "Check for Updates…", action: #selector(check), keyEquivalent: "")

    override init() {
        super.init()
        item.target = self
    }

    @objc func check() {
        item.action = nil // disables the item until this check finishes
        let request = URLRequest(url: Self.latestAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        URLSession.shared.dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                self.item.action = #selector(self.check)
                self.report(data, response as? HTTPURLResponse, error)
            }
        }.resume()
    }

    private func report(_ data: Data?, _ response: HTTPURLResponse?, _ error: Error?) {
        if let error { return showFailure(error.localizedDescription) }
        guard response?.statusCode == 200 else {
            return showFailure("GitHub returned status \(response?.statusCode ?? 0).")
        }
        // Release tags are the version with a "v" in front, such as v1.1.
        guard let data, let tag = try? JSONDecoder().decode(Release.self, from: data).tag_name,
              tag.range(of: #"^v\d+(\.\d+)*$"#, options: .regularExpression) != nil else {
            return showFailure("GitHub's reply didn't include a version number.")
        }
        let latest = String(tag.dropFirst())
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"

        if current.compare(latest, options: .numeric) == .orderedAscending {
            offerDownload("Mouse Locate \(latest) is available", """
                You have version \(current). To install the update:

                1. Click Open Download Page and download MouseLocate-\(latest).zip.
                2. Double-click the zip file to unpack it.
                3. Quit Mouse Locate from its menu bar icon.
                4. Drag the new MouseLocate to your Applications folder and choose Replace.
                5. Open MouseLocate from your Applications folder.
                """)
        } else {
            let alert = NSAlert()
            alert.messageText = "Mouse Locate is up to date"
            alert.informativeText = "You have version \(current). The latest release is \(latest)."
            run(alert)
        }
    }

    private func showFailure(_ reason: String) {
        offerDownload("Couldn't check for updates", "\(reason)\n\nYou can look for a new version on the download page.")
    }

    private func offerDownload(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.addButton(withTitle: "Open Download Page")
        alert.addButton(withTitle: "Not Now")
        if run(alert) == .alertFirstButtonReturn { NSWorkspace.shared.open(Self.downloadPage) }
    }

    @discardableResult
    private func run(_ alert: NSAlert) -> NSApplication.ModalResponse {
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }
}

// MARK: - App

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let controller = Controller()

let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
if let img = NSImage(systemSymbolName: "cursorarrow.rays", accessibilityDescription: "Mouse Locate") {
    img.isTemplate = true // macOS tints it for light/dark menu bars
    statusItem.button?.image = img
} else {
    statusItem.button?.title = "MouseLocate"
}
let menu = NSMenu()
let about = AboutWindow()
menu.addItem(withTitle: "About Mouse Locate", action: #selector(AboutWindow.show), keyEquivalent: "").target = about
let updates = UpdateChecker()
menu.addItem(updates.item)
menu.addItem(.separator())
let loginItem = LoginItem()
menu.delegate = loginItem
menu.addItem(loginItem.item)
menu.addItem(.separator())
menu.addItem(withTitle: "Quit Mouse Locate", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
statusItem.menu = menu

app.run()
