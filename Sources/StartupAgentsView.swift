import SwiftUI

struct StartupAgentsView: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        let userAgents = viewModel.launchAgents.filter { $0.scope == .user }
        let activeUserCount = userAgents.filter { $0.isLoaded && !$0.isDisabled }.count
        let globalCount = viewModel.launchAgents.filter { $0.scope == .global }.count
        let displayed = viewModel.launchAgentFilterUserOnly ? userAgents : viewModel.launchAgents

        VStack(spacing: 0) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.accentSoftFill)
                        .frame(width: 48, height: 48)
                    Image(systemName: "gearshape.2.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(MacPulseTheme.accentOnSoft)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("STARTUP & BACKGROUND AGENTS (LAUNCHAGENTS)")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundColor(MacPulseTheme.textSecondary)

                    HStack(spacing: 12) {
                        Text("\(activeUserCount) Aktif · \(max(0, userAgents.count - activeUserCount)) Nonaktif")
                            .font(.system(size: 18, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundColor(MacPulseTheme.textPrimary)

                        Text("\(globalCount) Global (Baca Saja)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                                    .fill(MacPulseTheme.controlFill)
                            )
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                }

                Spacer()

                Button {
                    viewModel.scanLaunchAgents()
                } label: {
                    HStack(spacing: 6) {
                        if viewModel.isScanningLaunchAgents {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        Text("Pindai Ulang")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                            .fill(MacPulseTheme.accentSolidFill)
                    )
                    .foregroundColor(.white)
                }
                .buttonStyle(InteractiveTileButtonStyle())
                .disabled(viewModel.isScanningLaunchAgents)
            }
            .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            HStack(spacing: 10) {
                Toggle("Tampilkan Agen Pengguna Saja (~/Library/LaunchAgents)", isOn: $viewModel.launchAgentFilterUserOnly)
                    .font(.system(size: 11.5, weight: .medium))

                Spacer()

                Text("Agen Apple sistem & MacPulse sendiri selalu dilindungi.")
                    .font(.system(size: 10.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 8)

            ScrollView {
                LazyVStack(spacing: 7) {
                    if viewModel.isScanningLaunchAgents && displayed.isEmpty {
                        ProgressView("Membaca daftar LaunchAgents macOS...")
                            .frame(maxWidth: .infinity, minHeight: 220)
                    } else if displayed.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.title2)
                                .foregroundColor(MacPulseTheme.healthy)
                            Text("Tidak Ada LaunchAgents Ditemukan")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(MacPulseTheme.textPrimary)
                            Text("Tidak ada file .plist startup di folder yang dipilih.")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                        .mpCard(padding: 14, cornerRadius: MacPulseTheme.Radius.card)
                    } else {
                        ForEach(displayed) { agent in
                            agentRow(agent)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
        }
    }

    private func agentRow(_ agent: LaunchAgentItem) -> some View {
        let isEffectivelyOn = agent.isLoaded && !agent.isDisabled
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(isEffectivelyOn ? MacPulseTheme.healthySoftFill : MacPulseTheme.controlFill)
                    .frame(width: 34, height: 34)
                Image(systemName: agent.isProtected ? "lock.shield.fill" : (isEffectivelyOn ? "bolt.fill" : "pause.circle.fill"))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(agent.isProtected ? MacPulseTheme.warningOnSoft : (isEffectivelyOn ? MacPulseTheme.healthy : MacPulseTheme.textSecondary))
            }

            VStack(alignment: .leading, spacing: 2.5) {
                HStack(spacing: 6) {
                    Text(agent.label)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                        .lineLimit(1)

                    statusBadge(
                        text: isEffectivelyOn ? "Aktif" : "Nonaktif",
                        tint: isEffectivelyOn ? MacPulseTheme.healthySoftFill : MacPulseTheme.controlFill,
                        fg: isEffectivelyOn ? MacPulseTheme.healthy : MacPulseTheme.textSecondary
                    )

                    statusBadge(
                        text: agent.scope.rawValue,
                        tint: agent.scope == .user ? MacPulseTheme.accentSoftFill : MacPulseTheme.controlFill,
                        fg: agent.scope == .user ? MacPulseTheme.accentOnSoft : MacPulseTheme.textSecondary
                    )

                    if agent.isProtected {
                        statusBadge(
                            text: "Dilindungi",
                            tint: MacPulseTheme.warningSoftFill,
                            fg: MacPulseTheme.warningOnSoft
                        )
                    }
                }

                Text(abbreviatedPath(agent.programSummary))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(MacPulseTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Button("Finder") {
                viewModel.revealInFinder(path: agent.plistPath)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Toggle("", isOn: Binding(
                get: { isEffectivelyOn },
                set: { _ in viewModel.toggleLaunchAgent(agent) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .disabled(!agent.canToggle || agent.isProtected)
            .help(agent.canToggle ? "Aktifkan atau nonaktifkan LaunchAgent ini via launchctl" : "Agen Global / Sistem hanya dapat dibaca dari sini")
            .accessibilityLabel("Toggle \(agent.label)")
        }
        .mpCard(padding: 11, cornerRadius: MacPulseTheme.Radius.card)
    }

    private func statusBadge(text: String, tint: Color, fg: Color) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                    .fill(tint)
            )
            .foregroundColor(fg)
    }

    private func abbreviatedPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
