import SwiftUI

struct Panel: View {
    @ObservedObject var mixer: Mixer
    @ObservedObject var chrome: ChromeTabs

    var body: some View {
        VStack(spacing: 12) {
            header
            Divider()
            if mixer.channels.isEmpty && chrome.tabs.isEmpty {
                Text("Play audio to see apps here.")
                    .foregroundStyle(.secondary).padding(.vertical, 14)
            } else {
                ScrollView {
                    VStack(spacing: 14) {
                        ForEach(mixer.channels) { channel in
                            row(channel)
                            if channel.id == "com.google.Chrome" { tabRows }
                        }
                        if !mixer.channels.contains(where: { $0.id == "com.google.Chrome" }) {
                            tabRows
                        }
                    }
                }.scrollBounceBehavior(.basedOnSize)
                .frame(height: min(360, CGFloat((mixer.channels.count + chrome.tabs.count) * 60 - 14 + mixer.errors.count * 38)))
            }
        }
        .padding(16).frame(width: 292)
        .onAppear { mixer.refresh() }
    }

    private var header: some View {
        HStack {
            MasterKnob(level: Binding(get: { mixer.master }, set: mixer.setMaster))
            VStack(alignment: .leading, spacing: 1) {
                Text("Master").font(.callout).foregroundStyle(.primary.opacity(0.8))
                Text(mixer.master, format: .percent.precision(.fractionLength(0)))
                    .font(.title3.weight(.semibold)).monospacedDigit()
            }
            Spacer()
            Button(action: mixer.toggleMaster) {
                Image(systemName: mixer.master == 0 ? "speaker.slash.fill" : "speaker.wave.3.fill")
                    .frame(width: 28, height: 28)
            }.buttonStyle(.plain)
                .accessibilityLabel(mixer.master == 0 ? "Unmute mix" : "Mute mix")
            Divider().frame(height: 16)
            Button { mixer.stop(); NSApp.terminate(nil) } label: {
                Image(systemName: "power").frame(width: 20, height: 20)
            }.buttonStyle(.plain).foregroundStyle(.secondary).help("Quit Mixy")
            .accessibilityLabel("Quit Mixy")
        }
    }

    private var tabRows: some View {
        ForEach(chrome.tabs) { tab in
            VStack(spacing: 4) {
                HStack {
                    Image(systemName: "macwindow")
                    Text(tab.title).lineLimit(1).truncationMode(.tail)
                    Spacer()
                    Text(tab.level, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit().foregroundStyle(.secondary)
                }.frame(height: 22).help(tab.title)
                Slider(value: Binding(get: { tab.level },
                    set: { chrome.set(tab.id, $0) }), in: 0...1)
                    .tint(Color(red: 0.14, green: 0.76, blue: 0.69)).accessibilityLabel("Chrome tab \(tab.title)")
            }.padding(.leading, 15)
        }
    }

    private func row(_ channel: Channel) -> some View {
        let value = mixer.level(channel)
        return VStack(spacing: 4) {
            HStack(spacing: 7) {
                Image(nsImage: channel.icon).resizable().frame(width: 22, height: 22)
                Text(channel.name).fontWeight(.medium).lineLimit(1)
                Spacer()
                Text(value, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack(spacing: 9) {
                Button { mixer.toggle(channel) } label: {
                    Image(systemName: value == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .frame(width: 22, height: 20)
                }.buttonStyle(.plain)
                    .accessibilityLabel("\(value == 0 ? "Unmute" : "Mute") \(channel.name)")
                Slider(value: Binding(get: { mixer.level(channel) },
                                      set: { mixer.set(channel, $0) }), in: 0...1)
                    .tint(.primary).accessibilityLabel("\(channel.name) volume")
            }
            if let error = mixer.errors[channel.id] {
                Text("Can’t adjust audio (\(error)). Check system audio access and try again.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

@main
struct Mixy: App {
    @StateObject private var mixer = Mixer()
    @StateObject private var chrome = ChromeTabs()
    var body: some Scene {
        MenuBarExtra {
            Panel(mixer: mixer, chrome: chrome)
        } label: {
            Image(nsImage: MixyMark.menuIcon).accessibilityLabel("Mixy")
        }.menuBarExtraStyle(.window)
    }
}
