<p align="center">
  <img src="docs/app-icon.png" alt="Renggang App Icon" width="128" height="128" />
</p>

<h1 align="center">Renggang</h1>

<p align="center">
  <strong>Aplikasi widget notch & menu bar macOS untuk MacBook Apple Silicon (M1/M2/M3/M4)</strong><br/>
  Bundle ID: <code>com.siponi.app</code> · Swift 6 · SwiftUI · AppKit · macOS 15+
</p>

<p align="center">
  <img src="docs/screenshots/home.png" alt="Renggang Home Panel" width="880" />
</p>

---

## Ringkasan

**Renggang** adalah aplikasi menu bar (`LSUIElement`) macOS yang memanfaatkan area notch MacBook (dan menyediakan *pill* melayang pada layar tanpa notch seperti MacBook M1 13"/Air) sebagai pusat produktivitas cepat: melihat agenda & gabung rapat, mengontrol musik + lirik, menjalankan Pomodoro interaktif, mengatur volume sistem secara native lewat CoreAudio, mencatat cepat, mengirim berkas via Tray, teleprompter, cermin kamera, jadwal shalat Indonesia, perekaman + transkripsi, hingga integrasi Multica.

## Tangkapan Layar

| Fitur | Pratinjau |
| --- | --- |
| **Home** (Musik, Fokus Dial, Audio/Baterai/Codex, Kalender) | ![Home](docs/screenshots/home.png) |
| **Musik & Lirik** (Apple Music & Spotify) | ![Musik](docs/screenshots/music.png) |
| **Fokus (Pomodoro)** | ![Fokus](docs/screenshots/focus.png) |
| **Jadwal Shalat Indonesia** | ![Shalat](docs/screenshots/prayer.png) |
| **Tray Berkas & Klip Teks** | ![Tray](docs/screenshots/tray.png) |
| **Prompter** | ![Prompter](docs/screenshots/prompter.png) |
| **Quick Note** | ![Quick Note](docs/screenshots/notes.png) |
| **Pengaturan** | ![Pengaturan](docs/screenshots/settings.png) |

## Fitur Utama

- **Home 4 Kolom + Floating Dock Pill**: Kontrol Spotify/Apple Music, Pomodoro dengan *interactive ruler dial*, metrik sistem (*Audio CoreAudio*, *Baterai*, *Codex CLI*), dan strip kalender mingguan dengan tombol gabung rapat.
- **Kalender (EventKit)**: Grid bulanan, filter kalender, validasi tautan rapat HTTPS (Google Meet, Zoom, Teams, dll.).
- **Fokus (Pomodoro)**: Durasi fokus & jeda kustom, pemulihan *deadline* absolut setelah Mac sleep atau aplikasi dibuka ulang (`focus-state.json`).
- **Musik & Lirik**: Apple Music & Spotify Desktop via Apple Events, 3 mode tampilan (`⌘ 1`, `⌘ 2`, `⌘ 3`), impor `.txt` & `.lrc` tersimpan lokal.
- **Quick Note**: Autosave lokal (`notes.json`), pencarian cepat, dan ekspor Markdown (`.md`).
- **Tray**: Seret berkas ke panel notch, pilih berkas, atau tempel (`⌘ V`) dari Finder; salinan aman dengan `NSFileCoordinator` + staging `.renggang-part` ke folder lokal/iCloud/OneDrive/Google Drive/kustom, serta **Klip Teks**.
- **Prompter**: Naskah `.txt`, mode Scroll (`0.5×–3.0×`, `Spasi`, `↑`/`↓`, `⌘ R`), dan mode Voice (macOS 26+) dengan proteksi konflik mikrofon.
- **Cermin**: Pratinjau kamera `AVCaptureSession` tepat di bawah kamera MacBook, berhenti otomatis saat panel ditutup.
- **Shalat**: Jadwal Subuh–Isya kota Indonesia via Aladhan API + cache lokal + gelembung pengingat (`15 menit`, `5 menit`, atau tepat waktu).
- **Rekam & Transkripsi**: Memo Suara & Rapat ke segmen WAV + `manifest.json`, pemutaran, ekspor WAV, transkripsi on-device (macOS 26+) atau impor `.txt`.
- **Multica**: Simpan PAT aman di Keychain (`com.siponi.app.secrets`), pratinjau & persetujuan teks sebelum membuat issue.

## Pintasan Keyboard Bawaan

| Pintasan | Tindakan |
| --- | --- |
| `⌥ Spasi` | Buka atau tutup panel notch |
| `⌥ ⇧ N` | Buka Quick Note |
| `⌥ ⇧ R` | Hentikan rekaman |
| `⌘ 1`, `⌘ 2`, `⌘ 3` (di Musik) | Pilih Player, Player + Lirik, atau Lirik |
| `⌘ V` (di Tray) | Tempel berkas Finder atau simpan klip teks |
| `Spasi`, `↑` / `↓`, `⌘ R` (di Prompter) | Mulai/jeda, geser manual, atau kembali ke awal |

## Build & Jalankan

Persyaratan: Mac Apple Silicon (`arm64`), macOS 15.0+, Xcode / Swift 6 toolchain.

```bash
# Build bundle aplikasi rilis (arm64) + tanda tangan ad-hoc
./scripts/build-release.sh

# Jalankan aplikasi
open dist/Renggang.app
```

### Pengujian

```bash
swift run RenggangTestRunner
swift test
```

### Buat Installer DMG Lokal

```bash
./scripts/build-release.sh
bash scripts/package-dmg.sh --local-test
```

### Buat Ulang Ikon & Tangkapan Layar

```bash
swift scripts/generate-icon.swift "$(pwd)"
./dist/Renggang.app/Contents/MacOS/Renggang --capture-views docs/screenshots
```

## Kredit

Dikembangkan oleh **Beny Machmud Putra** ([@benymptra](https://github.com/benymptra)).
