import SwiftUI

@main
@MainActor
final class Mixy: Shell {
    private let mixer = Mixer()

    static func main() {
        let mixy = Mixy()
        run(mixy)
    }

    override var content: AnyView { AnyView(MixerView(mixer: mixer, updater: updater)) }
    override var options: AnyView { AnyView(MixerOptions(mixer: mixer)) }
    override var optionsSymbol: String { "slider.horizontal.3" }
    override var quickActionName: String { "Mutes everything" }
    override func quickAction() { mixer.toggleMaster(); updateItem() }
    override func willOpen() { mixer.refresh() }
    override func willQuit() { mixer.stop() }

    override func updateItem() {
        guard let button = item.button else { return }
        button.image = updater.release == nil ? Mark.menuIcon : Look.badged(Mark.menuIcon)
        button.title = UserDefaults.standard.bool(forKey: MixerKey.showsVolume) ? "\(Int((mixer.master * 100).rounded()))%" : ""
        // Faded while everything is muted.
        button.appearsDisabled = mixer.master == 0
    }
}

struct MixerView: View {
    @ObservedObject var mixer: Mixer
    @ObservedObject var updater: Updater

    var body: some View {
        VStack(spacing: 12) {
            header
            UpdateRow(updater: updater)
            if mixer.channels.isEmpty {
                Text("Play audio to see apps here.").font(.label).foregroundStyle(.secondary).padding(.vertical, 14)
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(mixer.channels) { Fader(mixer: mixer, channel: $0) }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(height: min(398, CGFloat(mixer.channels.count * 50 - 6 + mixer.errors.count * 38)))
            }
        }
        .padding(16).frame(width: 312)
    }

    private var header: some View {
        HStack(spacing: 10) {
            MasterKnob(level: Binding(get: { mixer.master }, set: mixer.setMaster))
            VStack(alignment: .leading, spacing: 1) {
                Text("Master").font(.label).foregroundStyle(.secondary)
                Text(mixer.master, format: .percent.precision(.fractionLength(0))).font(.hero)
            }
            Spacer()
            Button(action: mixer.toggleMaster) {
                Image(systemName: mixer.master == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill")
                    .frame(width: 28, height: 28).contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(mixer.master == 0 ? "Unmute everything" : "Mute everything")
            .accessibilityLabel(mixer.master == 0 ? "Unmute everything" : "Mute everything")
            OptionsButton()
        }
    }
}

/// One app: a bar filled to its volume, in the color of its icon. Drag anywhere on it.
struct Fader: View {
    @ObservedObject var mixer: Mixer
    let channel: Channel
    @AppStorage(MixerKey.appColors) private var appColors = true
    @Environment(\.accent) private var accent
    @State private var hovering = false

    private var value: Double { mixer.level(channel) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Image(nsImage: channel.icon).resizable().frame(width: 26, height: 26).opacity(value == 0 ? 0.5 : 1)
                Text(channel.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    .foregroundStyle(value == 0 ? .secondary : .primary)
                Spacer(minLength: 4)
                Text(value, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 13, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
                Button { mixer.toggle(channel) } label: {
                    Image(systemName: value == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill").font(.system(size: 12))
                        .frame(width: 24, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(value == 0 ? .primary : .secondary)
                .help(value == 0 ? "Unmute" : "Mute").accessibilityLabel("\(value == 0 ? "Unmute" : "Mute") \(channel.name)")
            }
            .padding(.leading, 9).padding(.trailing, 7).frame(height: 44)
            .background { bar }
            .onHover { hovering = $0 }
            if let error = mixer.errors[channel.id] {
                Text("Can’t adjust audio (\(error)). Check system audio access and try again.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var bar: some View {
        GeometryReader { box in
            let tint = appColors ? mixer.tint(channel) : accent
            ZStack(alignment: .leading) {
                Rectangle().fill(.primary.opacity(0.07))
                Rectangle().fill(tint.opacity(hovering ? 0.62 : 0.48)).frame(width: box.size.width * value)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                let level = min(1, max(0, drag.location.x / box.size.width))
                // Easy to land exactly on silent, half and full.
                mixer.set(channel, [0, 0.5, 1].first { abs($0 - level) < 0.015 } ?? (level * 100).rounded() / 100)
            })
        }
        .accessibilityRepresentation {
            Slider(value: Binding(get: { value }, set: { mixer.set(channel, $0) }), in: 0...1) { Text("\(channel.name) volume") }
        }
    }
}

struct MixerOptions: View {
    @ObservedObject var mixer: Mixer
    @AppStorage(MixerKey.showsVolume) private var showsVolume = false
    @AppStorage(MixerKey.appColors) private var appColors = true
    @AppStorage(MixerKey.remembers) private var remembers = true
    @AppStorage(MixerKey.newLevel) private var newLevel = 1.0
    @AppStorage(MixerKey.loudestFirst) private var loudestFirst = false

    var body: some View {
        Section {
            Toggle("Show master volume in the menu bar", isOn: $showsVolume)
            Toggle("Color each bar to match its app", isOn: $appColors)
            Picker("Sort apps by", selection: Binding(get: { loudestFirst }, set: { loudestFirst = $0; mixer.refresh() })) {
                Text("Name").tag(false)
                Text("Volume").tag(true)
            }
        }
        Section {
            Toggle("Remember volumes after quitting", isOn: $remembers)
            LabeledContent("Volume for new apps") {
                HStack {
                    Slider(value: Binding(get: { newLevel }, set: { newLevel = ($0 * 20).rounded() / 20; mixer.refresh() }), in: 0.05...1)
                        .labelsHidden().frame(width: 160)
                    Text(newLevel, format: .percent.precision(.fractionLength(0))).monospacedDigit().frame(width: 40, alignment: .trailing)
                }
            }
        }
        let known = mixer.knownApps
        if !known.isEmpty {
            Section("Apps in the mixer") {
                ForEach(known, id: \.id) { app in
                    Toggle(isOn: Binding(get: { !mixer.hidden.contains(app.id) }, set: { mixer.setHidden(app.id, !$0) })) {
                        Label { Text(app.name) } icon: { Image(nsImage: app.icon).resizable().frame(width: 20, height: 20) }
                    }
                }
            }
        }
    }
}
