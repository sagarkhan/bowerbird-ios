#if os(macOS) && DEBUG
import AppKit
import SwiftData
import SwiftUI

/// Debug builds started with BOWERBIRD_DEBUG_HOOKS=<folder> run the commands written
/// to `<folder>/commands.txt`, one per line, so the Mac window can be driven
/// and photographed from a script without screen recording access.
/// Commands: `shot:<name>`, `section:<home|inbox|reminders|library|<collection>>`,
/// `query:<text>`, `drop:<count>`, `quicksave`, `settings`, `look:<system|light|dark>`, `inspector`.
@MainActor
enum MacDebugHooks {
    static func install(state: MacState, settings: AppSettings) {
        // An environment variable, not an argument: AppKit opens a path
        // argument as a document, and then no main window appears.
        guard let path = ProcessInfo.processInfo.environment["BOWERBIRD_DEBUG_HOOKS"], !path.isEmpty else { return }
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        let inbox = folder.appendingPathComponent("commands.txt")
        Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard let text = try? String(contentsOf: inbox, encoding: .utf8) else { return }
                try? FileManager.default.removeItem(at: inbox)
                for line in text.split(separator: "\n") where !line.isEmpty {
                    run(String(line), state: state, settings: settings, folder: folder)
                }
            }
        }
    }

    private static func run(_ command: String, state: MacState, settings: AppSettings, folder: URL) {
        let (verb, value) = command.firstIndex(of: ":").map {
            (String(command[..<$0]), String(command[command.index(after: $0)...]))
        } ?? (command, "")
        switch verb {
        case "shot":
            for window in NSApp.windows where window.isVisible && window.frame.width > 80 {
                let title = window.title.isEmpty ? "untitled" : window.title.replacingOccurrences(of: " ", with: "-")
                snapshot(window, to: folder.appendingPathComponent("\(value)-\(title).png"))
            }
        case "ax":
            var lines: [String] = []
            for window in NSApp.windows where window.isVisible && window.frame.width > 80 {
                lines.append("# \(window.title)")
                dump(window, depth: 0, into: &lines)
                var stack = window.contentView.map { [$0] } ?? []
                while let next = stack.first {
                    stack.removeFirst()
                    let name = String(describing: type(of: next))
                    if name.hasPrefix("NSHostingView") || name.contains("OutlineListView") {
                        lines.append("## \(name.prefix(60)) @\(Int(next.convert(next.bounds, to: nil).minX))")
                        dump(next, depth: 1, into: &lines)
                    }
                    stack.append(contentsOf: next.subviews)
                }
            }
            try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("\(value)-ax.txt"),
                                                    atomically: true, encoding: .utf8)
        case "views":
            var lines: [String] = []
            func walk(_ view: NSView, _ depth: Int) {
                guard depth < 30 else { return }
                let layer = view.layer.map { " layer=\(type(of: $0)) sub=\($0.sublayers?.count ?? 0)" } ?? ""
                lines.append(String(repeating: "  ", count: depth) + "\(type(of: view)) \(Int(view.frame.minX)),\(Int(view.frame.minY)) \(Int(view.frame.width))x\(Int(view.frame.height)) hidden=\(view.isHidden)\(layer)")
                view.subviews.forEach { walk($0, depth + 1) }
            }
            for window in NSApp.windows where window.isVisible && window.frame.width > 80 {
                if let root = window.contentView?.superview { walk(root, 0) }
            }
            try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("\(value)-views.txt"),
                                                    atomically: true, encoding: .utf8)
        case "inspectors":
            // Each of the newest saves as the inspector draws it.
            var descriptor = FetchDescriptor<Item>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
            descriptor.fetchLimit = Int(value) ?? 4
            for (index, item) in ((try? state.context.fetch(descriptor)) ?? []).enumerated() {
                let view = MacInspector(item: item, scrolls: false)
                    .frame(width: 300)
                    .environment(settings)
                    .environment(state)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                if let image = renderer.nsImage, let tiff = image.tiffRepresentation,
                   let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                    try? png.write(to: folder.appendingPathComponent("inspector-\(index).png"))
                }
            }
        case "rows":
            var lines: [String] = []
            var stack = NSApp.windows.compactMap(\.contentView)
            while let next = stack.first {
                stack.removeFirst()
                if let table = next as? NSTableView { lines.append("\(type(of: table)) rows=\(table.numberOfRows)") }
                stack.append(contentsOf: next.subviews)
            }
            try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("rows.txt"), atomically: true, encoding: .utf8)
        case "dupes":
            // What two devices reading the same saves at once would leave.
            let context = state.context
            let collections = (try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []
            if let first = collections.first, let item = first.items?.first {
                let copy = VaultCollection(name: first.name.uppercased(), hue: first.hue, glyph: first.glyph, sortIndex: 99)
                copy.createdAt = first.createdAt.addingTimeInterval(60)
                context.insert(copy)
                item.collection = copy
            }
            let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
            if let original = reminders.first(where: { $0.item != nil }) {
                let copy = Reminder(title: original.title, dueDate: original.dueDate,
                                    eventDate: original.eventDate, eventLabel: original.eventLabel)
                copy.item = original.item
                context.insert(copy)
            }
            try? context.save()
        case "tidy":
            Task { await SyncMaintenance.run(in: state.context) }
        case "counts":
            let context = state.context
            let collections = (try? context.fetch(FetchDescriptor<VaultCollection>())) ?? []
            let reminders = (try? context.fetch(FetchDescriptor<Reminder>())) ?? []
            let lines = ["collections=\(collections.count) reminders=\(reminders.count)"]
                + collections.map { "\($0.name): \($0.items?.count ?? 0)" }
            try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("counts-\(value).txt"),
                                                    atomically: true, encoding: .utf8)
        case "section":
            state.query = ""
            switch value {
            case "home": state.section = .home
            case "inbox": state.section = .inbox
            case "reminders": state.section = .reminders
            case "library": state.section = .library
            default:
                let collections = (try? state.context.fetch(FetchDescriptor<VaultCollection>())) ?? []
                if let match = collections.first(where: { $0.name == value }) { state.section = .collection(match.id) }
            }
        case "query": state.query = value
        case "drop":
            state.drop.count = Int(value) ?? 0
            state.drop.allFiles = true
        case "quicksave": state.openQuickSave?()
        case "settings": state.openSettings?()
        case "look": settings.appearance = Appearance(rawValue: value) ?? .system
        case "inspector": state.showInspector.toggle()
        default: break
        }
    }

    /// The accessibility tree: role, label, value and frame of everything shown.
    private static func dump(_ element: Any, depth: Int, into lines: inout [String]) {
        guard depth < 40, let element = element as? NSAccessibilityProtocol else { return }
        let role = element.accessibilityRole()?.rawValue ?? "?"
        let label = element.accessibilityLabel() ?? ""
        let value = (element.accessibilityValue() as? CustomStringConvertible)?.description ?? ""
        let title = element.accessibilityTitle() ?? ""
        let frame = element.accessibilityFrame()
        let text = [title, label, value].filter { !$0.isEmpty }.joined(separator: " | ")
        if !text.isEmpty || depth < 3 {
            lines.append(String(repeating: "  ", count: depth) + "\(role) \(text) @\(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))")
        }
        for child in element.accessibilityChildren() ?? [] {
            dump(child, depth: depth + 1, into: &lines)
        }
    }

    /// Draws the window's layers into a bitmap. Glass and other backdrop
    /// effects come out flat, but every view's content is there.
    private static func snapshot(_ window: NSWindow, to url: URL) {
        guard let view = window.contentView?.superview ?? window.contentView, let layer = view.layer else { return }
        let scale = window.backingScaleFactor
        let size = view.bounds.size
        guard let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue) else { return }
        context.setFillColor(NSColor.windowBackgroundColor.cgColor)
        context.fill(CGRect(origin: .zero, size: CGSize(width: size.width * scale, height: size.height * scale)))
        context.scaleBy(x: scale, y: scale)
        if layer.isGeometryFlipped || view.isFlipped {
            context.translateBy(x: 0, y: size.height)
            context.scaleBy(x: 1, y: -1)
        }
        let flipped = layer.isGeometryFlipped || view.isFlipped
        layer.render(in: context)
        // Glass panels (sidebar, inspector) draw their content through a
        // portal that render(in:) skips, so draw each one's content on top.
        func glass(in parent: NSView) {
            for child in parent.subviews where !child.isHidden {
                if String(describing: type(of: child)).contains("GlassEffectView") {
                    let rect = child.convert(child.bounds, to: nil)
                    context.saveGState()
                    let y = flipped ? size.height - rect.maxY : rect.minY
                    context.translateBy(x: rect.minX, y: y)
                    context.setFillColor(NSColor.windowBackgroundColor.blended(withFraction: 0.04, of: .black)!.cgColor)
                    context.fill(CGRect(origin: .zero, size: rect.size))
                    // The hosting view inside, drawn directly: the holder
                    // layers between are portal sources and draw nothing.
                    var stack = child.subviews
                    while let next = stack.first {
                        stack.removeFirst()
                        if String(describing: type(of: next)).hasPrefix("NSHostingView") || next is NSTableView {
                            let inner = next.convert(next.bounds, to: child)
                            context.saveGState()
                            context.translateBy(x: inner.minX, y: flipped ? rect.height - inner.maxY : inner.minY)
                            context.translateBy(x: 0, y: inner.height)
                            context.scaleBy(x: 1, y: -1)
                            next.layer?.render(in: context)
                            context.restoreGState()
                        } else {
                            stack.append(contentsOf: next.subviews)
                        }
                    }
                    context.restoreGState()
                } else {
                    glass(in: child)
                }
            }
        }
        glass(in: view)
        guard let image = context.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
