// Regression tests for Veylit's models. Run with scripts/test.sh.
import Foundation
import AppKit

@MainActor
func check(_ condition: Bool, _ message: String) {
    if !condition { print("FAIL: \(message)"); exit(1) }
}

@MainActor
func runTests() {
    let own = FileManager.default.temporaryDirectory.appendingPathComponent("veylit-activities-\(getpid())")
    P.supportRoot = own; defer { try? FileManager.default.removeItem(at: own) }
    for module in Module.allCases { P.set(true, module.key) }
    defer { for module in Module.allCases { P.set(nil, module.key) } }
    // Focus timer
    let model = Activities.shared
    model.reset()
    model.start(minutes: 37)
    check(model.total == 2220 && model.remaining > 2218, "custom timer duration")
    check(IslandModel.shared.tab == .focus, "starting focus selects the Focus tab")
    model.reset()
    model.start(minutes: 1)
    check(model.running && model.remaining > 58 && model.remaining <= 60, "start uses an absolute deadline")
    model.togglePause()
    check(!model.running && model.paused > 58 && model.end == 0, "pause preserves remaining duration")
    let paused = model.paused
    model.extend()
    check(model.paused == paused + 300, "extend a paused session")
    model.togglePause()
    check(model.running && model.paused == 0, "resume reconstructs deadline")
    model.end = Date().addingTimeInterval(-1).timeIntervalSince1970
    model.privacy = true
    model.tick()
    check(model.completed && !model.running && model.end == 0, "completion after sleep happens once")
    model.tick()
    check(model.completed, "completion survives later ticks")
    model.reset()
    check(!model.hasTimer && model.remaining == 0, "reset clears timer")

    // Note
    model.note = "First task\nMore detail"
    model.taskPinned = true
    check(model.task == "First task", "compact task only shows the first line")
    check(UserDefaults.standard.string(forKey: "quickNote") == model.note, "note is persisted")
    model.note = ""; model.taskPinned = false

    // Audio
    let muted = AudioSnapshot(volume: 0.8, supported: true, muted: true)
    check(muted.effectiveVolume == 0, "muting renders zero even with a stored level")
    check(!model.accept([]), "empty drops are rejected")

    // Alarms and alerts
    let live = LiveCenter.shared
    live.stopAlarm()
    live.setAlarm(Date().addingTimeInterval(-1))
    live.tick()
    check(live.alarmRinging && live.alarmDate == nil, "expired alarm rings once")
    let count = live.notices.count
    live.tick()
    check(live.notices.count == count, "alarm tick does not duplicate notices")
    live.snooze()
    check(!live.alarmRinging && (live.alarmDate?.timeIntervalSinceNow ?? 0) > 298, "snooze uses five minutes")
    live.stopAlarm()
    check(!live.alarmRinging && live.alarmDate == nil, "stop clears alarm")
    for i in 0..<20 { live.post(title: "Test \(i)", detail: "local", kind: "test", notify: false) }
    check(live.notices.count == 12 && live.visible == nil, "history is bounded and privacy suppresses the peek")
    let now = Date()
    check(LiveCenter.nextAlarm(time: now.addingTimeInterval(-3600), now: now) > now, "a past clock time schedules the next occurrence")
    live.notices.removeAll()
    model.privacy = false

    // Island sizing and priorities
    let island = IslandModel.shared
    island.geometry = IslandGeometry(hasNotch: false, notchWidth: 0, barHeight: 24)
    island.mode = .compact; island.clearPeek()
    check(island.compactKind == .idle, "idle when nothing is happening")
    let idle = island.targetSize
    check(idle.height == 24 && idle.width == 180 + IslandModel.shared.flare * 2, "idle island is a virtual notch flush with the menu bar")
    model.start(minutes: 5)
    check(island.compactKind == .timer && island.targetSize.width > idle.width, "a running timer widens the island")
    model.privacy = true
    check(island.compactKind == .privacy && island.displayMode == .compact, "privacy wins over everything")
    model.privacy = false
    model.reset()
    island.mode = .expanded
    check(island.displayMode == .expanded && island.targetSize.height > 100, "expanded card has room for content")
    island.mode = .compact
    island.geometry = IslandGeometry(hasNotch: true, notchWidth: 200, barHeight: 32)
    check(island.targetSize.width == 200 + IslandModel.shared.flare * 2 && island.targetSize.height == 32, "on a notched Mac the island matches the notch")

    // Files on the Shelf stay beside the notch
    let shelved = model.files
    func shelf(_ n: Int) { model.files = (0..<n).map { URL(fileURLWithPath: "/tmp/file\($0).txt") } }
    for (n, wing) in [(1, 36.0), (2, 58), (3, 80), (4, 102), (30, 102)] {
        shelf(n)
        check(island.compactKind == .shelf && island.wing(for: .shelf) == wing, "\(n) on the Shelf")
    }
    shelf(1); model.start(minutes: 5)
    check(island.compactKind == .timer && island.showsShelf(for: .timer) && island.wing(for: .timer) == 58, "the timer keeps the right side, and its room")
    shelf(3)
    check(island.wing(for: .timer) == 80, "three files need more")
    check(![CompactKind.privacy, .alarm, .hud, .echo, .drop, .task].contains { island.showsShelf(for: $0) }, "these take both sides")
    shelf(0)
    check(!island.showsShelf(for: .timer) && island.wing(for: .timer) == 58, "an empty Shelf leaves the timer as it was")
    model.reset(); model.files = shelved

    // What was copied or brought back
    let clip = ClipItem(kind: .text, text: "hello"), back = RecentAction(kind: .trash, name: "Invoice.pdf")
    func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
    model.start(minutes: 5)
    check(island.showEcho(.copied(clip)) && island.compactKind == .echo && island.targetSize.width == 200 + 72 + island.flare * 2, "a copy shows beside the notch, ahead of the timer")
    check(IslandEcho.copied(clip).tab == .clips && IslandEcho.undone(back).tab == .recent, "each wears its own tab's icon")
    island.showHUD(.volume, value: 0.5)
    check(island.compactKind == .hud, "volume comes first")
    island.hud = nil
    model.privacy = true
    check(island.compactKind == .privacy && !island.showEcho(.copied(clip)), "privacy hides it and takes no more")
    model.privacy = false
    wait(1.4)
    island.showEcho(.undone(back))
    wait(1.4)
    check(island.echo == .undone(back), "a second one replaces it and starts the time again")
    wait(1.2)
    check(island.echo == nil && island.compactKind == .timer, "then the timer is back")
    model.reset()
    island.mode = .expanded
    check(!island.showEcho(.copied(clip)), "not while the island is open")
    island.mode = .compact
    let notices = live.notices.count
    RecentsModel.shared.tell([back], problem: nil)
    check(island.echo == .undone(back) && live.visible == nil && live.notices.count == notices, "undo answers in the island, without a notice")
    wait(IslandModel.echoSeconds + 0.3)
    RecentsModel.shared.tell([], problem: "It's gone.")
    check(island.echo == nil && live.visible?.title == "Couldn't undo", "what couldn't be undone is still explained")
    live.dismissVisible()
    RecentsModel.shared.tell([back], problem: "One is gone.")
    check(island.echo == nil && live.visible != nil, "and so is half an undo")
    live.dismissVisible()
    UserDefaults.standard.set(false, forKey: "livingLightCopies")
    RecentsModel.shared.tell([back], problem: nil)
    check(!island.showEcho(.copied(clip)) && live.visible?.title == "Back where it was", "switched off, undo says it in words as before")
    UserDefaults.standard.removeObject(forKey: "livingLightCopies")
    live.dismissVisible(); live.notices.removeAll()

    // Meeting links
    check(CalendarEngine.meetingURL(in: ["Join: https://us02web.zoom.us/j/123456"])?.host == "us02web.zoom.us", "finds Zoom links")
    check(CalendarEngine.meetingURL(in: ["https://meet.google.com/abc-defg-hij"]) != nil, "finds Meet links")
    check(CalendarEngine.meetingURL(in: ["https://example.com/agenda"]) == nil, "ignores ordinary links")

    // Styles
    island.geometry = IslandGeometry(hasNotch: false, notchWidth: 0, barHeight: 24)
    island.setStyle(.floating)
    check(island.flare == 0 && island.topInset == 3 && island.targetSize.height == 18, "floating style is a detached capsule")
    island.setStyle(.notch)
    check(island.flare == 7 && island.topInset == 0, "notch style is flush and flared")

    // Live activities
    let live2 = LiveCenter.shared
    live2.upsertActivity(LiveActivity(id: "t", app: "Uber", symbol: "car.fill", title: "Driver arriving", detail: "Toyota · 4 min away", progress: nil, source: .shortcut), announce: false)
    check(island.compactKind == .activity, "a live activity shows in the compact island")
    check(live2.activities.first?.shortValue == "4 min", "compact value pulls out the time")
    check(island.relevantTab == .today, "opening goes straight to Today while an activity is live")
    live2.endActivity("t")
    check(live2.activities.isEmpty, "activities end cleanly")
    check(LiveActivity(id: "s", app: "", symbol: "", title: "Arsenal 2–1 Chelsea", detail: "", progress: nil, source: .iphone).shortValue == "2–1", "scores are recognised")

    // Clipboard and devices
    check(ClipItem.color(from: "#5E5CE6") != nil && ClipItem.color(from: "#FFF") != nil && ClipItem.color(from: "hello") == nil, "colour clips are recognised")
    check(BTDevice.kind(name: "Eric's AirPods Pro", major: 0, minor: 0) == .airpodsPro, "AirPods Pro are recognised by name")
    check(BTDevice.kind(name: "AirPods Max", major: 0, minor: 0) == .airpodsMax, "AirPods Max are recognised by name")
    let buds = BTDevice(id: "x", name: "AirPods", kind: .airpods, connected: true, single: nil, left: 40, right: 15, caseLevel: 80)
    check(buds.lowest == 15 && buds.isEarbuds && buds.isAudio, "lowest earbud level is what matters")

    // Switched off modules
    func turn(_ module: Module, _ on: Bool) { P.set(on, module.key); island.modules = Module.enabled; island.leaveIfOff() }
    island.mode = .compact; model.reset(); live.activities = []; live.stopAlarm()
    turn(.media, true); island.tab = .media
    turn(.media, false)
    check(IslandTab.home == .focus && island.tab == .focus && !IslandTab.bar.contains(.media), "without Now Playing the island lands on Focus")
    island.select(.media)
    check(island.tab == .focus, "a tab that's off can't be opened")
    island.tab = .help
    check(island.relevantTab == .focus, "leaving Shortcuts goes to Focus too")

    turn(.today, false)
    check(!IslandTab.bar.contains(.today), "Today is gone")
    live.upsertActivity(LiveActivity(id: "off", app: "Test", symbol: "bolt.fill", title: "Hidden", detail: "", progress: nil, source: .shortcut))
    check(live.activities.isEmpty, "no live activity without the tab that shows it")
    live.setAlarm(Date().addingTimeInterval(60))
    check(IslandTab.bar.contains(.today) && TodayLayout.height == 46, "an alarm keeps Today, down to its own row")
    model.privacy = true
    live.alarmDate = Date().addingTimeInterval(-1); live.tick()
    model.privacy = false
    check(live.alarmRinging && island.relevantTab == .today, "a ringing alarm can still be stopped")
    live.snooze()
    check(IslandTab.bar.contains(.today), "and snoozed")
    live.stopAlarm()
    check(!IslandTab.bar.contains(.today), "then Today goes")

    model.note = "Pinned line"; model.taskPinned = true
    turn(.notes, true)
    check(island.compactKind == .task, "a pinned line shows in the notch")
    turn(.notes, false)
    check(island.compactKind == .idle && model.taskPinned, "not without Notes, which keeps the choice")
    check(!Help.shortcuts.contains { $0.id == 2 } && !Help.gestures().contains { $0.name.contains("song") }, "help leaves out what's off")
    model.note = ""; model.taskPinned = false
    P.set(true, "clipsTab"); island.clipsChanged(); island.select(.clips)
    check(island.tab == .clips && IslandTab.bar.contains(.clips), "Clipboard can have its own tab")
    P.set(false, "clipboardHistory"); island.clipsChanged()
    check(island.tab == .focus && !IslandTab.bar.contains(.clips), "and leaves with the history")

    // What a new Mac gets, what an update keeps, and Reset Settings
    func start() { Preferences.forget(); P.set(nil, "clipboardHistory"); P.set(nil, "modulesSettled") }
    func look() { island.modules = Module.enabled; island.clipsChanged() }
    start(); Module.launched(knownUser: false); look()
    check(IslandTab.bar == [.clips, .shelf, .focus, .recent] && IslandTab.home == .focus, "a new Mac starts with four tabs, got \(IslandTab.bar)")
    check(!TourScene.everything.contains(.music) && !TourStep.all.contains { $0.scene == .send }, "the tour shows only those")
    for module in Module.allCases { P.set(true, module.key) }; look()
    check(IslandTab.bar == [.clips, .shelf, .focus, .media, .today, .drop, .recent], "what you add goes before Undo, got \(IslandTab.bar)")
    start(); P.set(false, Module.media.key); Module.launched(knownUser: true)
    check(Module.enabled == [.today, .drop, .notes], "an update keeps what was on, and what was switched off")
    P.set(true, "touchIDClips"); P.set(168.0, "historyHours"); P.set(true, "compactIsland")
    Preferences.forget(); Module.launched(knownUser: true); look()
    check(Module.enabled.isEmpty && !P.compactIsland, "a reset goes back to the simple island, and stays there")
    check(P.bool("touchIDClips", false) && P.double("historyHours", 24) == 168, "but not locks or history")
    P.set(nil, "touchIDClips"); P.set(nil, "historyHours"); P.set(nil, "modulesSettled")

    let source = try! FileManager.default.contentsOfDirectory(atPath: "src").map { try! String(contentsOfFile: "src/\($0)", encoding: .utf8) }.joined()
    let settings = Set(source.matches(of: #/@AppStorage\("([^"]+)"\)/#).map { String($0.1) })
    check(settings.count > 40 && Set(Preferences.reset).isDisjoint(with: Preferences.kept), "each setting is in one list")
    let unsorted = settings.subtracting(Preferences.reset + Preferences.kept)
    check(unsorted.isEmpty, "Preferences doesn't say what a reset does to \(unsorted.sorted())")

    // The window never grows, so the tallest card has to fit in it
    let tasks = FocusTasks.shared
    for i in 1...8 { tasks.add("Task \(i)") }
    tasks.remove(tasks.tasks[0].id, completed: true)
    let before = (island.style, island.geometry)
    island.mode = .expanded; island.tab = .focus
    for timed in [false, true] {
        if timed { model.start(minutes: 25) } else { model.reset() }
        for style in IslandStyle.allCases { for bar in [24.0, 32, 38] { for notch in [false, true] {
            island.style = style; island.geometry.barHeight = bar; island.geometry.hasNotch = notch
            let need = island.topInset + island.targetSize.height + Tips.height
            check(need <= IslandController.canvas.height, "\(style) at \(bar) needs \(need)")
        } } }
    }
    model.reset()

    // The header sits either side of the notch, whatever is switched on
    let optional = Module.allCases.map(\.key) + ["spacesTab", "clipsTab"]
    let modulesBefore = island.modules, clipsBefore = island.clips
    var most = 0
    for mask in 0..<(1 << optional.count) {
        for (i, key) in optional.enumerated() { P.set(mask & (1 << i) != 0, key) }
        island.modules = Module.enabled; island.clips = P.clipsTab
        most = max(most, IslandTab.bar.count)
        for compact in [false, true] { for notch in stride(from: 180.0, through: 230, by: 10) {
            island.compact = compact; island.style = .notch
            island.geometry = IslandGeometry(hasNotch: true, notchWidth: notch, barHeight: 38)
            let free = (island.expandedWidth - notch) / 2 - island.cardInset
            check(island.tabsWidth(island.tabWidth) + 8 <= free && island.toolsWidth + 8 <= free, "\(IslandTab.bar.count) tabs run into a \(notch) pt notch")
            check(island.targetSize.width + 52 <= IslandController.canvas.width, "\(IslandTab.bar.count) tabs and the shadow don't fit in the window")
            let width = island.expandedWidth
            for tab in IslandTab.bar { island.tab = tab; check(island.expandedWidth == width, "\(tab) changes the width") }
        } }
    }
    check(most == 8, "every tab was tried")
    for key in optional { P.set(nil, key) }
    island.modules = Module.enabled; island.clips = P.clipsTab; island.tab = .focus; island.compact = false
    island.geometry = IslandGeometry(hasNotch: true, notchWidth: 220, barHeight: 38)
    check(island.expandedTop == 38 && (650...700).contains(island.expandedWidth), "the header is level with the notch, and four tabs keep it small: \(island.expandedWidth)")
    island.geometry.barHeight = 32
    check(island.expandedTop == 36, "a shallow notch still leaves room for the tabs")
    island.style = .floating
    check(island.expandedTop == 44 && island.expandedWidth == 500, "floating keeps its header in one row")
    island.style = .notch; island.geometry = IslandGeometry(hasNotch: false, notchWidth: 0, barHeight: 24)
    check(island.expandedTop == 36 && island.expandedWidth == 500, "so does a screen without a notch")
    island.compact = true
    check(island.expandedWidth == 432, "and the smaller size")
    island.compact = false; island.modules = modulesBefore; island.clips = clipsBefore
    island.mode = .compact; (island.style, island.geometry) = before

    print("PASS: focus timer, note, audio, alarms, alerts, island sizing, styles, live activities, clipboard, devices, meeting links")
}

MainActor.assumeIsolated { runTests() }

// Somewhere that isn't temporary, or the Shelf would rightly make its own copy.
let fixture = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches").appendingPathComponent("veylit-shelf-test-" + UUID().uuidString + ".txt")
try "Shelf regression fixture".write(to: fixture, atomically: true, encoding: .utf8)
Task { @MainActor in
    let model = Activities.shared
    IslandModel.shared.mode = .expanded
    check(model.accept([NSItemProvider(object: fixture as NSURL)]), "drop accepted")
    for _ in 0..<30 {
        if model.files.contains(fixture) { break }
        try? await Task.sleep(nanoseconds: 100_000_000)
    }
    check(model.files.contains(fixture), "file provider loads an actual local URL")
    IslandModel.shared.tab = .today
    IslandModel.shared.tab = .shelf
    check(model.files.contains(fixture), "switching tabs keeps staged files")
    try? await Task.sleep(for: .seconds(0.5))
    check(model.shelfLightDue, "the light waits while the island is open")
    IslandModel.shared.mode = .compact; model.lightShelf()
    try? await Task.sleep(for: .seconds(0.5))
    check(!model.shelfLightDue, "and plays once it has closed")
    model.remove(fixture)
    check(!model.shelfLightDue, "taking a file off the Shelf lights nothing")
    check(!model.files.contains(fixture) && FileManager.default.fileExists(atPath: fixture.path), "removing from the shelf never deletes the original")
    try? FileManager.default.removeItem(at: fixture)
    print("PASS: file drop, shelf retention, original files untouched")
    exit(0)
}
dispatchMain()
