import SwiftUI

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
    @Published var levels = UserDefaults.standard.dictionary(forKey: "levels") as? [String: Double] ?? [:]
    @Published private(set) var errors: [String: OSStatus] = [:]
    @Published private(set) var master = UserDefaults.standard.object(forKey: "master") as? Double ?? 1
    private var lastMaster = 1.0
    private var previous: [String: Double] = [:]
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

    init() { refresh() }

    private func releaseRoute(_ key: String) {
        pendingStops.removeValue(forKey: key)?.cancel()
        routes.removeValue(forKey: key)?.stop()
    }

    private func discoverChannels() -> [Channel] {
        let previous = Dictionary(uniqueKeysWithValues: channels.map { ($0.id, $0) })
        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .map { (app: $0, pid: $0.processIdentifier, bundle: $0.bundleIdentifier ?? "") }
            .sorted { $0.bundle.count > $1.bundle.count }
        var groups: [String: ProcessGroup] = [:]
        for row in monitor.processes() {
            guard let pid = row["pid"] as? NSNumber, let object = row["id"] as? NSNumber,
                  let bundle = row["bundle"] as? String else { continue }
            let parent = apps.first { candidate in
                candidate.pid == pid.int32Value ||
                    (!candidate.bundle.isEmpty && (bundle == candidate.bundle ||
                        bundle.hasPrefix(candidate.bundle + ".")))
            }
            let process = parent?.app ?? NSRunningApplication(processIdentifier: pid.int32Value)
            guard let name = process?.localizedName ?? row["name"] as? String, !name.isEmpty else { continue }
            let key = process?.bundleIdentifier ?? "process.\(name)"
            if groups[key] == nil { groups[key] = ProcessGroup(name: name, app: process) }
            groups[key]?.processes.append(object)
            if (row["active"] as? NSNumber)?.boolValue == true { groups[key]?.active = true }
        }
        return groups.compactMap { key, group -> Channel? in
            let old = previous[key]
            guard group.active || (old != nil && (levels[key] ?? 1) < 1) else { return nil }
            let icon = old?.icon ?? group.app?.icon
                ?? NSImage(systemSymbolName: "waveform", accessibilityDescription: nil)!
            return Channel(id: key, name: group.name, icon: icon,
                           processes: group.processes, active: group.active)
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func refresh() {
        let next = discoverChannels()
        let device = MixOutput()
        for old in channels {
            let replacement = next.first { $0.id == old.id }
            guard device != output || old.processes != replacement?.processes else { continue }
            releaseRoute(old.id)
            if errors[old.id] != nil { errors[old.id] = nil }
        }
        output = device
        if channels != next { channels = next }
        for channel in next {
            if channel.active {
                pendingStops.removeValue(forKey: channel.id)?.cancel()
                if routes[channel.id] == nil && errors[channel.id] == nil { apply(channel) }
            } else if routes[channel.id] != nil && pendingStops[channel.id] == nil {
                let key = channel.id
                let work = DispatchWorkItem { [weak self] in self?.releaseRoute(key) }
                pendingStops[key] = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
            }
        }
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
        if value == 0, current > 0 { previous[key] = current }
        levels[key] = value
        UserDefaults.standard.set(levels, forKey: "levels")
        if errors[key] != nil { errors[key] = nil }
        apply(channel)
    }

    func level(_ channel: Channel) -> Double { levels[channel.id] ?? 1 }

    func toggle(_ channel: Channel) {
        set(channel, level(channel) > 0 ? 0 : previous[channel.id] ?? 1)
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
