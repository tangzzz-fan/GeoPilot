import SwiftUI

struct JoystickOverlayView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var knobOffset: CGSize = .zero

    private let outerRadius: CGFloat = 58
    private let knobRadius: CGFloat = 24

    var body: some View {
        @Bindable var bindableEngine = engine
        VStack(spacing: 10) {
            HStack {
                Label("Joystick", systemImage: "gamecontroller.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(engine.unitSystem.formatSpeed(mps: engine.joystickCurrentSpeedMPS))
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
                Button {
                    engine.isJoystickPresented = false
                    engine.updateJoystickVector(.zero)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close joystick")
            }

            Picker("Mode", selection: $bindableEngine.joystickMode) {
                ForEach(MovementMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            ZStack {
                Circle()
                    .fill(.thinMaterial)
                    .frame(width: outerRadius * 2, height: outerRadius * 2)
                    .overlay(Circle().stroke(Color.primary.opacity(0.15), lineWidth: 1.5))

                Image(systemName: "arrow.up")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .offset(y: -outerRadius + 12)

                ZStack {
                    Color.clear
                        .frame(width: knobRadius * 2, height: knobRadius * 2)
                        .glassEffect(.regular.interactive(), in: Circle())
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: knobRadius * 0.75, height: knobRadius * 0.75)
                }
                .frame(width: knobRadius * 2, height: knobRadius * 2)
                .shadow(radius: 4)
                .offset(knobOffset)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let dx = value.translation.width
                            let dy = value.translation.height
                            let dist = hypot(dx, dy)
                            let maxDrag = outerRadius - knobRadius
                            if dist > maxDrag {
                                let scale = maxDrag / dist
                                knobOffset = CGSize(width: dx * scale, height: dy * scale)
                            } else {
                                knobOffset = value.translation
                            }
                            engine.updateJoystickVector(
                                CGVector(
                                    dx: knobOffset.width / maxDrag,
                                    dy: knobOffset.height / maxDrag
                                )
                            )
                        }
                        .onEnded { _ in
                            if reduceMotion {
                                knobOffset = .zero
                            } else {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                                    knobOffset = .zero
                                }
                            }
                            engine.updateJoystickVector(.zero)
                        }
                )
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Joystick")
            .accessibilityValue(
                engine.joystickCurrentSpeedMPS > 0.01
                    ? "Moving at \(engine.unitSystem.formatSpeed(mps: engine.joystickCurrentSpeedMPS))"
                    : "Centered"
            )
            .accessibilityHint("Drag to move the simulated location. Release to stop.")
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
