# MacPulse v4.0: Apple Pro Bento & Aurora Glass Suite untuk macOS

**MacPulse** menggabungkan aplikasi Menu Bar ringan (`LSUIElement`), **Notch Hover HUD**, dan **Jendela Desktop Dashboard lengkap** (`1140 × 740`) dalam desain **Apple Pro Bento & Aurora Glass** native Swift (`SwiftUI` + `AppKit` + `IOKit` + `CoreWLAN` + `CryptoKit` + `ImageIO`), dilengkapi ikon `.icns` native macOS.

## Fitur Utama (v4.0.0)

1. **Menu Bar Kustomizable, Notch Hover HUD & Popover Translucent**:
   - **Notch Hover HUD**: Arahkan kursor ke tepi atas tengah layar (area Notch / top bezel) untuk membuka pil interaktif berisi status SSD, RAM, CPU, kecepatan jaringan, indikator kebocoran RAM, dan tombol cepat **Awake**, **Smart Clean**, serta **Dashboard**.
   - Pilih metrik di Menu Bar (**SSD Bebas**, **RAM %**, **CPU %**, **Daya Watt**, **Jaringan**, atau **Ikon Saja**) atau tekan `⌘D` untuk membuka Dashboard Desktop.
2. **Storage Explorer, Visual Treemap & Storage Delta Timeline**:
   - **Linimasa Ruang SSD ("Siapa yang Bikin Penuh?")**: Rekam snapshot berkala setiap 1 jam dan lacak pertumbuhan folder dalam 24 Jam, 3 Hari, atau 7 Hari terakhir lengkap dengan kontribusi `%`, tombol `Finder`, dan pembersihan aman ke `Trash`.
   - **Peta Folder (Daftar & Treemap)**, **File Besar** (`≥ 50/100/500 MB`), dan **Radar Proyek** (`node_modules`, `.next`, `build`, `dist`, `.venv`, `.gradle`, `target`, `DerivedData`).
3. **Suite Pembersih Lengkap & Aman via Trash (`⌘5`)**:
   - **Smart Clean (System Junk)**, **Browser Cleaner** (Safari, Chrome, Arc, Brave, Firefox, Edge), **Foto Mirip & Buram** (`dHash` 64-bit + ketajaman Laplacian), **Dev Cleanup**, **App Uninstaller**, **Sisa App (Orphans)**, dan **File Duplikat (SHA-256 Bertahap)**.
4. **Memory Leak Watchdog, Safe App Freeze, Live Speed Test & Network Radar**:
   - **Uji Kecepatan & Responsivitas Native Apple (`networkQuality`)**: Ukur kecepatan Unduh/Unggah (Mbps), idle latency, dan skor Responsivitas / Bufferbloat (RPM) secara paralel atau berurutan lengkap dengan riwayat uji.
   - **Memory Leak Watchdog**: Deteksi proses dengan kenaikan RAM berkelanjutan (`>8 MB/menit`) lengkap dengan aksi **Bekukan** (`SIGSTOP`, CPU 0%, dicairkan otomatis saat MacPulse keluar) atau **Tutup**.
   - **Per-App Live Network Radar**: Pantau kecepatan `↓ B/s` & `↑ B/s` real-time serta total sesi per proses dengan **Mode Hotspot** untuk menandai proses latar penyedot kuota.
5. **Smart Context Profile & Battery Drain Estimator**:
   - Deteksi otomatis konteks kerja (**Meeting**, **Coding**, atau **Hemat Daya**) untuk mengatur perilaku **Keep-Awake** secara aman, serta estimasi konsumsi daya (`~W`) per proses dan tambahan menit baterai bila proses tersebut dihentikan/dibekukan.
6. **Developer Action Center & Startup Agents Manager**:
   - Kelola port `localhost`, `docker system df`, **Xcode Simulators** (`xcrun simctl`), dan `~/Library/LaunchAgents` non-Apple melalui `launchctl`.

## Persyaratan Sistem

- macOS 14.0 (Sonoma) atau lebih baru
- Apple Silicon atau Intel Mac
- Xcode Command Line Tools (`swiftc`)

## Build, Uji, & Instal Autostart

```bash
git clone <url-repositori-anda> MacPulse
cd MacPulse
swift scripts/generate_icon.swift
./build.sh
./build/MacPulse.app/Contents/MacOS/MacPulse --self-test
./install-autostart.sh
```

## Lisensi

Proyek ini dirilis di bawah lisensi MIT. Lihat file [LICENSE](LICENSE) untuk detail lengkap.
