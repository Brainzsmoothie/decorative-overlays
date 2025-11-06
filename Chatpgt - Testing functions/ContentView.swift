import SwiftUI
import AppKit

// MARK: - Simple Overlay Icon
struct OverlayIconView: View {
    private let size: CGFloat = 108
    private let corner: CGFloat = 20
    private let borderWidth: CGFloat = 2

    var body: some View {
        Image("MyOverlayIcon")
            .resizable()
            .scaledToFill()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .stroke(.white.opacity(0.95), lineWidth: borderWidth)
            )
            .shadow(radius: 0) // 🔥 remove window shadow glow
    }
}




// MARK: - Overlay Window Controller
final class OverlayWindowController {
    static let shared = OverlayWindowController()
    private var panel: NSPanel?
    private var globalMonitor: Any?
    
    private var localMonitor: Any?

    func showOverlay() {
        guard panel == nil else {
            bringToFront()
            return
        }

        let size: CGFloat = 108
        let rect = NSRect(x: 0, y: 0, width: size, height: size)

        // Use NSPanel + .nonactivatingPanel so clicks don’t steal focus
        let p = NSPanel(contentRect: rect,
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered,
                        defer: false)

        // Highest generally available level; bump one notch to be extra sticky
        let top = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        p.level = top

        // Float across all Spaces and above full-screen apps; don’t participate in Cmd-`
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.isFloatingPanel = true
        p.becomesKeyOnlyIfNeeded = true
        p.hidesOnDeactivate = false

        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.ignoresMouseEvents = false              // set true for click-through
        p.isMovableByWindowBackground = true
        p.titleVisibility = .hidden
        p.titlebarAppearsTransparent = true

        // SwiftUI content
        let hosting = NSHostingView(rootView: OverlayIconView())
        hosting.translatesAutoresizingMaskIntoConstraints = false
        p.contentView = NSView()
        p.contentView?.addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: p.contentView!.leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: p.contentView!.trailingAnchor),
            hosting.topAnchor.constraint(equalTo: p.contentView!.topAnchor),
            hosting.bottomAnchor.constraint(equalTo: p.contentView!.bottomAnchor),
        ])

        // Position near top-center of main screen
        if let s = NSScreen.main {
            let x = s.frame.midX - size / 2
            let y = s.frame.maxY - (size + 120)
            p.setFrameOrigin(NSPoint(x: x, y: y))
        }

        self.panel = p
        bringToFront()
        installMonitors()
    }

    func hideOverlay() {
        removeMonitors()
        panel?.orderOut(nil)
    }

    private func bringToFront() {
        panel?.orderFrontRegardless()
    }

    private func installMonitors() {
        // Reassert top-most order after clicks (tabs, titlebars, etc.)
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            self?.bringToFront()
        }
        // Local too, so clicks on our app also refresh ordering
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            self?.bringToFront()
            return event
        }

        // Also re-bring to front when Spaces change or app de/activates
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.bringToFront()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.bringToFront()
        }
    }

    private func removeMonitors() {
        if let g = globalMonitor { NSEvent.removeMonitor(g) }
        if let l = localMonitor { NSEvent.removeMonitor(l) }
        globalMonitor = nil
        localMonitor = nil
        NotificationCenter.default.removeObserver(self)
    }
}

// MARK: - Control UI
struct ContentView: View {
    @State private var showing = false

    var body: some View {
        VStack(spacing: 16) {
            Text("🪟 Overlay / HUD Layer Test").font(.title2).bold()
            Text("Click “Show Overlay”, then click Chrome tabs.\nThe icon should remain on top.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            HStack {
                Button(showing ? "Bring to Front" : "Show Overlay") {
                    OverlayWindowController.shared.showOverlay()
                    showing = true
                }
                Button("Hide Overlay") {
                    OverlayWindowController.shared.hideOverlay()
                    showing = false
                }
                .disabled(!showing)
            }

            Toggle("Click-through (let clicks go to apps beneath)", isOn: Binding(
                get: { false },
                set: { _ in
                    // quick toggle: rebuild with desired value in controller if needed
                }
            )).disabled(true).opacity(0.5)
        }
        .padding(20)
        .frame(width: 380)
    }
}

// MARK: - App entry
@main
struct OverlayHUDTestApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}
