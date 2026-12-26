// Reset Settings: how Veylit looks and what's in it go back to how they came.
// Every setting is in one of these two lists, and a test checks that.

import SwiftUI

enum Preferences {
    static let reset = Module.allCases.map(\.key) + [
        "clipsTab", "preferredDisplay", "alwaysVisible", "haptics", "islandStyle", "compactIsland",
        "hoverExpand", "trackPeek", "gestures", "idleMeeting", "tips", "idleClock",
        "spacesTab", "spacesDrag", "spacesPictures",
        "livingLight", "livingLightPower", "livingLightWake", "livingLightMoments", "livingLightCopies", "wakeStyle",
        "hudVolume", "hudBrightness", "hudBattery", "showCalendar", "iphoneActivities", "bluetoothCards",
        "notesStart", "dropAutoDiscover", "dropPreference", "dropNotify", "dropLinkMinutes", "dropGuideWindows",
    ]
    /// What you keep, who can see it, and what leaves this Mac. Going back to the
    /// usual here could delete something or show it to someone.
    static let kept = [
        "clipboardHistory", "clipWords", "clipLinkPreviews", "clipSources", "undoHistory", "historyHours", "clearShelf",
        "autoPrivacyShare", "autoPrivacyMirror", "autoPrivacyCamera", "lockCards", "lockTitles",
        "mirrorBanners", "allowLocalAlerts", "dropLink", "dropBluetoothPush", "dropKeepHistory", "dropSendAhead",
        "updateAutoCheck", "updateAutoDownload", "shareAnonymousStats",
    ]

    static func forget() { for key in reset { P.set(nil, key) } }

    @MainActor static func resetAll() {
        let hadLight = P.bool("livingLight", true), hadDevices = P.bluetooth
        forget()
        Module.allCases.forEach { $0.changed() }
        let island = IslandModel.shared
        island.clipsChanged()
        island.setStyle(P.style)
        withAnimation(Motion.pick(Motion.morph)) { island.compact = P.compactIsland }
        FocusTasks.shared.minutes = FocusTasks.usualMinutes
        WindowDrag.shared.sync()
        if !hadLight { LivingLight.shared.prepare() }
        if !hadDevices { BluetoothEngine.shared.start() }
        IslandController.shared?.layout()
        IslandController.shared?.scheduleFullscreenCheck()
    }
}
