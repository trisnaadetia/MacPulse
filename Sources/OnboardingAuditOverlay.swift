import SwiftUI

struct OnboardingAuditOverlay: View {
    @ObservedObject var viewModel: MacPulseViewModel

    var body: some View {
        ZStack {
            Color.black.opacity(0.46)
                .onTapGesture {
                    if !viewModel.isRunningHealthAudit {
                        viewModel.completeOnboarding()
                    }
                }

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    MacPulseBrandMark(size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(viewModel.onboardingStep == 0 ? "Selamat Datang di MacPulse v2.2" : "Hasil Quick Health Audit")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)
                        Text(viewModel.onboardingStep == 0
                             ? "Utilitas macOS native untuk memantau SSD, RAM, Baterai, dan Pembersih aman."
                             : "Ringkasan skor kesehatan sistem serta potensi ruang aman yang dapat dibebaskan.")
                            .font(.system(size: 11.5))
                            .foregroundColor(MacPulseTheme.textSecondary)
                    }
                    Spacer()
                }

                Divider().opacity(0.5)

                if viewModel.onboardingStep == 0 {
                    welcomeStepBody
                } else {
                    auditStepBody
                }
            }
            .padding(22)
            .frame(width: 560)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .fill(MacPulseTheme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.card, style: .continuous)
                    .strokeBorder(MacPulseTheme.border, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.30), radius: 20, y: 8)
        }
        .onExitCommand {
            if !viewModel.isRunningHealthAudit {
                viewModel.completeOnboarding()
            }
        }
    }

    private var welcomeStepBody: some View {
        VStack(alignment: .leading, spacing: 12) {
            permissionRow(
                icon: "bell.badge.fill",
                title: "Izin Notifikasi macOS",
                status: viewModel.notificationAuthLabel,
                isReady: viewModel.notificationAuthLabel == "Diizinkan",
                actionTitle: "Pengaturan",
                action: { viewModel.openNotificationSettings() }
            )

            permissionRow(
                icon: "externaldrive.badge.checkmark",
                title: "Akses Baca Folder Pengguna",
                status: viewModel.hasFullDiskReadAccess ? "Aktif" : "Terbatas",
                isReady: viewModel.hasFullDiskReadAccess,
                actionTitle: "Privasi Disk",
                action: { viewModel.openPrivacyDiskSettings() }
            )

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundColor(MacPulseTheme.healthy)
                    .font(.system(size: 14))
                Text("100% Lokal & Aman via Trash: tidak ada telemetri keluar Mac Anda, dan seluruh penghapusan selalu melalui konfirmasi manual ke Trash macOS.")
                    .font(.system(size: 11.5))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(MacPulseTheme.healthySoftFill)
            )

            HStack {
                Button("Cek Ulang Izin") {
                    viewModel.checkPermissionsStatus()
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)

                Spacer()

                Button("Lewati") {
                    viewModel.completeOnboarding()
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)
                .keyboardShortcut(.cancelAction)

                Button {
                    viewModel.startQuickHealthAudit()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "stethoscope")
                        Text("Jalankan Quick Health Audit (5 Detik)")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(MacPulseTheme.accentSolidFill)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private var auditStepBody: some View {
        if viewModel.isRunningHealthAudit {
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                Text("Memindai kapasitas SSD, tekanan RAM, cache developer, dan sisa aplikasi...")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Text("Proses ini berjalan cepat dan seluruh data diolah langsung di Mac Anda.")
                    .font(.system(size: 11))
                    .foregroundColor(MacPulseTheme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 190)
        } else if let report = viewModel.healthAuditReport {
            let gaugeColor: Color = report.score >= 85 ? MacPulseTheme.healthyStroke : (report.score >= 65 ? MacPulseTheme.warningStroke : MacPulseTheme.criticalStroke)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 18) {
                    CircularMetricGauge(
                        size: 94,
                        lineWidth: 8,
                        progress: Double(report.score) / 100.0,
                        accentColor: gaugeColor,
                        centerText: "\(report.score)",
                        subtitle: "SKOR",
                        centerFontSize: 24
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Status MacBook: \(report.gradeLabel)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(MacPulseTheme.textPrimary)

                        HStack(spacing: 8) {
                            scorePill(title: "SSD", value: "\(report.diskScore)")
                            scorePill(title: "RAM", value: "\(report.ramScore)")
                            scorePill(title: "Potensi Hemat", value: ByteFormatting.format(report.reclaimableBytes))
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Rekomendasi Prioritas")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(MacPulseTheme.textPrimary)
                    ForEach(report.recommendations, id: \.self) { rec in
                        HStack(alignment: .top, spacing: 7) {
                            Image(systemName: "arrow.right.circle.fill")
                                .font(.system(size: 11))
                                .foregroundColor(MacPulseTheme.accent)
                                .padding(.top, 2)
                            Text(rec)
                                .font(.system(size: 11.5))
                                .foregroundColor(MacPulseTheme.textSecondary)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                        .fill(MacPulseTheme.controlFill)
                )

                HStack {
                    Spacer()
                    Button("Buka Pembersih") {
                        viewModel.completeOnboarding()
                        viewModel.desktopTab = .cleaner
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)

                    Button("Masuk ke MacPulse") {
                        viewModel.completeOnboarding()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MacPulseTheme.accentSolidFill)
                    .controlSize(.regular)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
    }

    private func permissionRow(
        icon: String,
        title: String,
        status: String,
        isReady: Bool,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                    .fill(isReady ? MacPulseTheme.healthySoftFill : MacPulseTheme.warningSoftFill)
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .foregroundColor(isReady ? MacPulseTheme.healthy : MacPulseTheme.warningOnSoft)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(MacPulseTheme.textPrimary)
                Text("Status: \(status)")
                    .font(.system(size: 11))
                    .foregroundColor(isReady ? MacPulseTheme.healthy : MacPulseTheme.warningOnSoft)
            }
            Spacer()
            Button(actionTitle, action: action)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.control, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }

    private func scorePill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundColor(MacPulseTheme.textSecondary)
            Text(value)
                .font(.system(size: 12.5, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundColor(MacPulseTheme.textPrimary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: MacPulseTheme.Radius.badge, style: .continuous)
                .fill(MacPulseTheme.controlFill)
        )
    }
}
