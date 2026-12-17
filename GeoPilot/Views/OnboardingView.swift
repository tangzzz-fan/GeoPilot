import SwiftUI

struct OnboardingView: View {
    let onOpenDevice: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    titleBlock
                    steps
                    notices
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 16)
            }

            VStack(spacing: 10) {
                Button {
                    onOpenDevice()
                } label: {
                    Label("Open Device", systemImage: "iphone")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    onDismiss()
                } label: {
                    Text("Not now")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.accentColor)
                Image(systemName: "location.north.fill")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .rotationEffect(.degrees(45))
            }
            .frame(width: 56, height: 56)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("GeoPilot")
                    .font(.headline)
                Text("Version \(appVersion)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Set up GeoPilot")
                .font(.largeTitle.weight(.bold))
            Text("Simulate your iPhone's location for development and testing — entirely on this device.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 18) {
            OnboardingStep(
                number: 1,
                title: "Pair this iPhone",
                detail: "Enable Developer Mode, then pair GeoPilot with this iPhone using a 6-digit PIN."
            )
            OnboardingStep(
                number: 2,
                title: "Connect the built-in tunnel",
                detail: "A local loopback connection links GeoPilot to your device. No remote service is involved."
            )
            OnboardingStep(
                number: 3,
                title: "Find your device",
                detail: "GeoPilot discovers your iPhone automatically and reports when it's ready to simulate."
            )
        }
    }

    private var notices: some View {
        VStack(spacing: 12) {
            OnboardingNotice(
                icon: "location.fill",
                tint: .blue,
                text: "Location access lets GeoPilot simulate your position and keep the session alive while the app is in the background."
            )
            OnboardingNotice(
                icon: "exclamationmark.shield.fill",
                tint: .orange,
                text: "Use GeoPilot on a device you own and control. Location simulation affects every app on this iPhone — restore your real location when you finish testing."
            )
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "Unknown"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}

private struct OnboardingStep: View {
    let number: Int
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background(Color(.secondarySystemFill), in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct OnboardingNotice: View {
    let icon: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(width: 22)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
