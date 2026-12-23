// Compile with Mixer.swift alone. These stand-ins keep tests off the user's audio.
import AppKit

func MixOutput() -> String? { "Test device" }

final class MixMonitor {
    static var count = 1
    static var paused = false
    init(change: @escaping (Bool) -> Void) {}
    func processes() -> [[String: Any]] {
        (1...Self.count).map { index in
            ["id": NSNumber(value: index), "pid": NSNumber(value: 999999 + index),
             "bundle": "", "name": "Test \(index)", "active": NSNumber(value: !Self.paused)]
        }
    }
}

final class MixRoute {
    static var active: [Int: MixRoute] = [:]
    private var id = 0
    var gain: Float = 1
    func start(_ processes: [NSNumber], output: String) -> OSStatus {
        id = processes[0].intValue
        Self.active[id] = self
        return 0
    }
    func stop() { Self.active[id] = nil }
}

@main
struct MasterTest {
    @MainActor static func main() {
        let prefs = UserDefaults.standard
        let clear = { ["master", "levels", "hiddenApps", MixerKey.newLevel, MixerKey.loudestFirst].forEach(prefs.removeObject) }
        clear()
        defer { clear() }
        let mixer = Mixer()
        let first = mixer.channels[0]
        mixer.set(first, 0.5)
        mixer.setMaster(0.6)
        precondition(MixRoute.active[1]?.gain == 0.3 && mixer.level(first) == 0.5)
        MixMonitor.count = 2
        mixer.refresh()
        precondition(MixRoute.active[2]?.gain == 0.6)
        mixer.toggleMaster()
        precondition(MixRoute.active.count == 2 && MixRoute.active.values.allSatisfy { $0.gain == 0 })
        mixer.toggleMaster()
        precondition(MixRoute.active[1]?.gain == 0.3 && MixRoute.active[2]?.gain == 0.6)
        MixMonitor.paused = true
        mixer.refresh()
        precondition(MixRoute.active[2] == nil)
        precondition(mixer.channels.map(\.id) == [first.id] && !mixer.channels[0].active)
        mixer.setMaster(0.4)
        MixMonitor.paused = false
        mixer.refresh()
        precondition(MixRoute.active[1]?.gain == 0.2 && MixRoute.active[2]?.gain == 0.4)
        mixer.setMaster(1)
        precondition(MixRoute.active[1]?.gain == 0.5 && MixRoute.active[2] == nil)

        mixer.setHidden(first.id, true)
        precondition(MixRoute.active[1] == nil && !mixer.channels.contains { $0.id == first.id })
        precondition(mixer.knownApps.contains { $0.id == first.id })
        mixer.setHidden(first.id, false)
        precondition(MixRoute.active[1]?.gain == 0.5)

        prefs.set(true, forKey: MixerKey.loudestFirst)
        mixer.refresh()
        precondition(mixer.channels.first?.id != first.id)
        prefs.set(0.25, forKey: MixerKey.newLevel)
        MixMonitor.count = 3
        mixer.refresh()
        precondition(MixRoute.active[3]?.gain == 0.25)
        mixer.stop()
        print("Master gain, new playback, mute, restore, bypass, hidden apps, sorting and new app volume passed.")
    }
}
