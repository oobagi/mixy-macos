import SwiftUI

struct MasterKnob: View {
    @Binding var level: Double
    @Environment(\.accent) private var accent
    @State private var start: Double?

    var body: some View {
        let arc = Circle().trim(from: 0, to: 0.75)
        let stroke = StrokeStyle(lineWidth: 4.5, lineCap: .round)
        ZStack {
            arc.stroke(.secondary.opacity(0.25), style: stroke)
            Circle().trim(from: 0, to: 0.75 * level)
                .stroke(accent, style: stroke)
            Circle().fill(.primary.opacity(0.09)).padding(5.5)
            Capsule().fill(Color.primary.opacity(0.95)).frame(width: 10, height: 3)
                .offset(x: 13).rotationEffect(.degrees(270 * level))
        }
        .rotationEffect(.degrees(135))
        .frame(width: 52, height: 52).padding(2)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { drag in
                let initial = start ?? level
                start = initial
                let delta = (drag.translation.width - drag.translation.height) / 150
                level = min(1, max(0, initial + delta))
            }.onEnded { _ in start = nil })
        .onTapGesture(count: 2) { level = 1 }
        .help("Drag up or right to raise the mix. Double-click to reset.")
        .accessibilityElement()
        .accessibilityLabel("Master volume")
        .accessibilityValue("\(Int((level * 100).rounded())) percent")
        .accessibilityAdjustableAction { direction in
            level = min(1, max(0, level + (direction == .increment ? 0.05 : -0.05)))
        }
    }
}
