// Telling a notification from everything else Notification Center draws. Widgets on the desktop
// belong to the same app, and their text changes all day.

import AppKit

protocol BannerNode {
    var role: String { get }
    var subrole: String { get }
    var identifier: String { get }
    var label: String { get }
    var value: String { get }
    var children: [Self] { get }
}

struct AXNode: BannerNode {
    let element: AXUIElement
    init(_ element: AXUIElement) { self.element = element }
    private func raw(_ key: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(element, key as CFString, &v) == .success ? v : nil }
    private func text(_ key: String) -> String { raw(key) as? String ?? "" }
    func kids(_ key: String) -> [AXNode] { (raw(key) as? [AXUIElement] ?? []).map(AXNode.init) }
    var role: String { text(kAXRoleAttribute) }
    var subrole: String { text(kAXSubroleAttribute) }
    var identifier: String { text(kAXIdentifierAttribute) }
    var label: String { text(kAXDescriptionAttribute) }
    var value: String { text(kAXValueAttribute) }
    var children: [AXNode] { kids(kAXChildrenAttribute) }
}

struct Banner: Equatable {
    /// macOS gives each notification its own. Empty when it doesn't.
    var id = ""
    var app = ""
    /// What the banner shows, and nothing more: with previews hidden, that's all there is.
    var lines: [String] = []

    static func all<N: BannerNode>(in window: N) -> [Banner] {
        var found: [Banner] = [], visited = 0
        func texts(_ n: N, _ depth: Int, _ out: inout [String]) {
            guard depth < 8, visited < 160 else { return }; visited += 1
            if n.role == kAXStaticTextRole { let v = n.value; if !v.isEmpty, !out.contains(v) { out.append(String(v.prefix(240))) }; return }
            for child in n.children.prefix(20) { texts(child, depth + 1, &out) }
        }
        func walk(_ n: N, _ depth: Int) {
            guard depth < 10, visited < 160 else { return }; visited += 1
            let id = n.identifier
            if id.hasPrefix("widget") { return }
            if n.subrole.hasPrefix("AXNotificationCenter") {
                var b = Banner(id: id)
                // "Mail, Subject, First line": the app comes first. The rest may hold text the banner is hiding, so it isn't used.
                b.app = n.label.components(separatedBy: ", ").first ?? ""
                texts(n, 0, &b.lines)
                if !b.lines.isEmpty { found.append(b) }
                return
            }
            for child in n.children.prefix(20) { walk(child, depth + 1) }
        }
        walk(window, 0)
        return found
    }
}

/// Announces each notification once, however long it stays on screen.
struct BannerMemory {
    private var seen: [String] = [], onScreen: Set<String> = []

    mutating func fresh(_ now: [Banner]) -> [Banner] {
        var new: [Banner] = [], here: Set<String> = []
        for b in now {
            let key = b.id.isEmpty ? b.app + "|" + b.lines.joined(separator: "|") : b.id
            here.insert(key)
            if onScreen.contains(key) || (!b.id.isEmpty && seen.contains(key)) { continue }
            if !b.id.isEmpty { seen.append(key) }
            new.append(b)
        }
        onScreen = here
        if seen.count > 400 { seen.removeFirst(seen.count - 400) }
        // Opening Notification Center brings up everything that piled up. None of that is news.
        return new.count > 3 ? [] : new
    }
}
