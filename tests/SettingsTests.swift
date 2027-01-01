// Settings: every one can be found, and a result leads to a row that exists.
import Foundation

var failed = 0
func check(_ what: String, _ ok: Bool) { print("  \(ok ? "ok  " : "FAIL") \(what)"); if !ok { failed += 1 } }

MainActor.assumeIsolated {
    Preferences.forget()
    let files = try! FileManager.default.contentsOfDirectory(atPath: "src").filter { $0.hasSuffix(".swift") && $0 != "SettingsSearch.swift" }
    let source = files.map { try! String(contentsOfFile: "src/\($0)", encoding: .utf8) }.joined(separator: "\n")
    func titles(_ pattern: Regex<(Substring, Substring)>) -> Set<String> { Set(source.matches(of: pattern).map { String($0.1) }) }
    let switches = titles(#/SettingToggle\("([^"]+)"/#)
    let rows = switches.union(titles(#/\.setting\("([^"]+)"\)/#)).union(titles(#/GroupTitle\("([^"]+)"\)/#)).union(titles(#/PermissionRow\(title: "([^"]+)"/#))

    let listed = Set(Setting.listed.map(\.title))
    check("every switch is in the search, missing: \(switches.subtracting(listed).sorted())", switches.count > 50 && switches.isSubset(of: listed))
    let lost = Setting.all.map(\.target).filter { !rows.contains($0) }
    check("every result leads to a row, lost: \(lost)", lost.isEmpty)
    check("no result appears twice", Set(Setting.all.map(\.id)).count == Setting.all.count)
    let links = titles(#/PaneLink\("[^"]+", \.\w+, at: "([^"]+)"\)/#)
    check("every link leads to a row, lost: \(links.subtracting(rows).sorted())", links.count > 5 && links.isSubset(of: rows))

    for (typed, pane, title) in [
        ("focus", SettingsPane.focus, "Show Focus in the island"), ("hide undo", .recent, "Show Undo in the island"),
        ("airpods", .alerts, "Headphones and devices connecting"), ("delete", .clips, "Clear Copies (Keep Pinned)"),
        ("animal", .appearance, "Pet"), ("living light", .appearance, "Show light effects on the screen"),
        ("audio visualizer", .media, "Show sound bars"), ("KEEP CLIPBOARD", .clips, "Save what I copy"),
        ("light up a dark screen to show it, then turn it off again", .appearance, "Even if the screen is off"), ("two-finger swipes (skip songs, open, close)", .gestures, "Swipe with two fingers"),
        ("lock clipboard history", .privacy, "Ask for Touch ID to open"), ("resting the pointer on it", .gestures, "Open the island by"), ("clicking it", .gestures, "Open the island by"),
        ("alarm", .today, "Show Today in the island"), ("timer", .focus, "Show Focus in the island"), ("show my desktops in the island", .spaces, "Show Desktops in the island"),
        ("peek", .alerts, "New song"), ("touch id", .privacy, "Ask for Touch ID to open"),
    ] {
        check("“\(typed)” finds \(title)", Setting.find(typed).contains { $0.pane == pane && $0.title == title })
    }
    check("a title comes before other words", Setting.find("volume").first?.title == "Volume")
    check("nothing typed or nothing found", Setting.find("  ").isEmpty && Setting.find("zzz").isEmpty)
    Preferences.forget()
    print(failed == 0 ? "All settings checks passed." : "\(failed) failed."); exit(failed == 0 ? 0 : 1)
}
