import SwiftUI

enum MixerKey {
    static let showsVolume = "showsVolume"
    static let appColors = "appColors"
    static let remembers = "remembersVolumes"
    static let newLevel = "newAppVolume"
    static let loudestFirst = "loudestFirst"
}

struct Channel: Identifiable, Equatable {
    let id: String
    let name: String
    let icon: NSImage
    let processes: [NSNumber]
    let active: Bool
}

private struct ProcessGroup {
    let name: String
    let app: NSRunningApplication?
    var processes: [NSNumber] = []
    var active = false
}

@MainActor
final class Mixer: ObservableObject {
    @Published private(set) var channels: [Channel] = []
    @Published private var levels = UserDefaults.standard.dictionary(forKey: "levels") as? [String: Double] ?? [:]
    @Published private(set) var errors: [String: OSStatus] = [:]
    @Published private(set) var master = UserDefaults.standard.object(forKey: "master") as? Double ?? 1
    private var lastMaster = 1.0
    private var unmutedLevels: [String: Double] = [:]
    private var routes: [String: MixRoute] = [:]
    private var pendingStops: [String: DispatchWorkItem] = [:]
    private var output: String?
    private var refreshPending = false
    private lazy var monitor = MixMonitor { [weak self] restarted in
        guard let self else { return }
        if restarted {
            stop()
            errors.removeAll()
        }
        // One audio transition can produce a burst of HAL notifications.
        guard !refreshPending else { return }
        refreshPending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(40)) { [weak self] in
            self?.refreshPending = false
            self?.refresh()
        }
    }

    /// Apps left out of the mixer. They always play at full volume.
    @Published private(set) var hidden = Set(UserDefaults.standard.stringArray(forKey: "hiddenApps") ?? [])
    private var tints: [String: Color] = [:]

    init() {
        if UserDefaults.standard.object(forKey: MixerKey.remembers) as? Bool == false {
            levels = [:]
            master = 1
        }
        refresh()
    }

    private static let plainIcon = NSImage(systemSymbolName: "waveform", accessibilityDescription: nil)!
    private var newLevel: Double { UserDefaults.standard.object(forKey: MixerKey.newLevel) as? Double ?? 1 }

    /// The mixer's apps, plus hidden ones.
    var knownApps: [(id: String, name: String, icon: NSImage)] {
        let shown = channels.map { ($0.id, $0.name, $0.icon) }
        let others = hidden.map { id -> (String, String, NSImage) in
            guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
                return (id, id.replacingOccurrences(of: "process.", with: ""), Self.plainIcon)
            }
            return (id, url.deletingPathExtension().lastPathComponent, NSWorkspace.shared.icon(forFile: url.path).thumbnail)
        }
        return (shown + others).sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
    }

    func setHidden(_ id: String, _ hide: Bool) {
        if hide { hidden.insert(id) } else { hidden.remove(id) }
        UserDefaults.standard.set(hidden.sorted(), forKey: "hiddenApps")
        if hide { releaseRoute(id) }
        refresh()
    }

    func tint(_ channel: Channel) -> Color {
        if let tint = tints[channel.id] { return tint }
        let tint = dominantColor(channel.icon)
        tints[channel.id] = tint
        return tint
    }

    private func releaseRoute(_ key: String) {
        pendingStops.removeValue(forKey: key)?.cancel()
        routes.removeValue(forKey: key)?.stop()
    }

    private func discoverChannels() -> [Channel] {
        let rows = monitor.processes()
        guard rows.contains(where: { ($0["active"] as? NSNumber)?.boolValue == true })
                || channels.contains(where: { level($0) < 1 }) else { return [] }

        let previous = Dictionary(uniqueKeysWithValues: channels.map { ($0.id, $0) })
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let byPID = Dictionary(uniqueKeysWithValues: apps.map { ($0.processIdentifier, $0) })
        let byBundle = Dictionary(apps.compactMap { app in
            app.bundleIdentifier.map { ($0, app) }
        }, uniquingKeysWith: { first, _ in first })

        // Group helper processes under their parent app.
        func owner(of bundle: String) -> NSRunningApplication? {
            var id = bundle[...]
            while !id.isEmpty {
                if let app = byBundle[String(id)] { return app }
                guard let dot = id.lastIndex(of: ".") else { break }
                id = id[..<dot]
            }
            return nil
        }

        var groups: [String: ProcessGroup] = [:]
        for row in rows {
            guard let pid = row["pid"] as? NSNumber, let object = row["id"] as? NSNumber,
                  let bundle = row["bundle"] as? String else { continue }
            let process = byPID[pid.int32Value] ?? owner(of: bundle)
                ?? NSRunningApplication(processIdentifier: pid.int32Value)
            guard let name = process?.localizedName ?? row["name"] as? String, !name.isEmpty else { continue }
            let key = process?.bundleIdentifier ?? "process.\(name)"
            groups[key, default: ProcessGroup(name: name, app: process)].processes.append(object)
            if (row["active"] as? NSNumber)?.boolValue == true { groups[key]?.active = true }
        }
        return groups.compactMap { key, group -> Channel? in
            let old = previous[key]
            guard !hidden.contains(key), group.active || (old != nil && (levels[key] ?? newLevel) < 1) else { return nil }
            let icon = old?.icon ?? group.app?.icon?.thumbnail ?? Self.plainIcon
            return Channel(id: key, name: group.name, icon: icon,
                           processes: group.processes, active: group.active)
        }.sorted {
            if UserDefaults.standard.bool(forKey: MixerKey.loudestFirst), level($0) != level($1) { return level($0) > level($1) }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    func refresh() {
        let next = discoverChannels()
        let device = MixOutput()
        let processes = Dictionary(uniqueKeysWithValues: next.map { ($0.id, $0.processes) })
        for old in channels where device != output || old.processes != processes[old.id] {
            releaseRoute(old.id)
            if errors[old.id] != nil { errors[old.id] = nil }
        }
        output = device
        if channels != next { channels = next }
        for channel in next { updateRoute(for: channel) }
    }

    private func updateRoute(for channel: Channel) {
        let key = channel.id
        if channel.active {
            let pending = pendingStops.removeValue(forKey: key)
            pending?.cancel()
            guard errors[key] == nil, routes[key] == nil || pending != nil else { return }
            if master < 1 || level(channel) < 1 { apply(channel) }
            return
        }
        guard routes[key] != nil, pendingStops[key] == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.releaseRoute(key) }
        pendingStops[key] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }

    func setMaster(_ value: Double) {
        guard master != value else { return }
        if master > 0 && value == 0 { lastMaster = master }
        master = value
        UserDefaults.standard.set(value, forKey: "master")
        for channel in channels where channel.active {
            if errors[channel.id] != nil {
                guard value == 1 else { continue }
                errors[channel.id] = nil
            }
            apply(channel)
        }
    }

    func toggleMaster() { setMaster(master == 0 ? lastMaster : 0) }

    func set(_ channel: Channel, _ value: Double) {
        let key = channel.id
        let current = level(channel)
        guard current != value || errors[key] != nil else { return }
        if value == 0, current > 0 { unmutedLevels[key] = current }
        levels[key] = value
        UserDefaults.standard.set(levels, forKey: "levels")
        if errors[key] != nil { errors[key] = nil }
        apply(channel)
    }

    func level(_ channel: Channel) -> Double { levels[channel.id] ?? newLevel }

    func toggle(_ channel: Channel) {
        set(channel, level(channel) > 0 ? 0 : unmutedLevels[channel.id] ?? 1)
    }

    private func apply(_ channel: Channel) {
        let key = channel.id
        let value = level(channel) * master
        guard value < 1, channel.active, let output else {
            releaseRoute(key)
            return
        }
        if let route = routes[key] {
            route.gain = Float(value)
            return
        }
        let route = MixRoute()
        route.gain = Float(value)
        let result = route.start(channel.processes, output: output)
        if result == 0 { routes[key] = route }
        else { errors[key] = result }
    }

    func stop() {
        for work in pendingStops.values { work.cancel() }
        pendingStops.removeAll()
        for route in routes.values { route.stop() }
        routes.removeAll()
    }
}
