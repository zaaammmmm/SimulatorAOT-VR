<p align="center">
  <img src="icon.svg" alt="ODM Gear VR Icon" width="92" />
</p>

<h1 align="center">ODM Gear AOT VR Simulator</h1>

<p align="center">
  Simulasi Virtual Reality interaktif manuver <strong>Omni-Directional Mobility (ODM) Gear</strong> di hutan pohon raksasa.<br />
  Dibangun dengan <strong>Godot Engine 4.6.3</strong> + <strong>OpenXR 1.1</strong> untuk <strong>PICO 4 (PICO OS 5)</strong>, dilengkapi mode <strong>Desktop Fallback</strong>.
</p>

---

## Ringkasan

**ODM Gear VR Simulator** terinspirasi dari pelatihan _104th Cadet Corps_ Survey Corps pada serial _Attack on Titan_. Pengguna menembakkan dua kait pengait (_dual-hook grapple_) ke batang pohon raksasa atau tubuh Titan, memacu kecepatan dengan dorongan gas, lalu menebas titik lemah tengkuk (_nape_) merah Titan sebelum waktu habis.

Proyek ini memilih **Godot 4.6.3** (renderer `GL Compatibility` / OpenGL ES 3) agar ringan, sepenuhnya gratis/open-source, dan mudah diotomatisasi melalui CLI, sambil tetap menghasilkan paket `.apk` native OpenXR tanpa ketergantungan pada SDK PICO OS 6.

---

## Preview & Dokumentasi

### Menu & Gameplay

|         Menu Utama (`menu.tscn`)          |       Instruksi Kontrol (VR & Desktop)       |
| :---------------------------------------: | :------------------------------------------: |
| ![Menu Utama](docs/dokumentasi/intro.png) | ![Instruksi](docs/dokumentasi/instruksi.png) |

|       Gameplay — Berhadapan dengan Titan       |       Gameplay — Manuver Udara ODM Gear        |
| :--------------------------------------------: | :--------------------------------------------: |
| ![Gameplay 1](docs/dokumentasi/gameplay-1.png) | ![Gameplay 2](docs/dokumentasi/gameplay-2.png) |

- **Video Demo (1280×720 @ 60 FPS, 40 detik, H.264 + AAC)**: [`docs/dokumentasi/demo_odm_gear_vr.mp4`](docs/dokumentasi/demo_odm_gear_vr.mp4)

### Workspace Godot Editor

|               Workspace 3D (`main.tscn`)                |                 Dock `OpenXR Action Map`                 |
| :-----------------------------------------------------: | :------------------------------------------------------: |
| ![Godot 3D Workspace](docs/dokumentasi/editor-main.png) | ![OpenXR Action Map](docs/dokumentasi/editor-openxr.png) |

<p align="center">
  <img src="docs/dokumentasi/editor-script.png" alt="Script Editor odm_player.gd" width="75%" /><br />
  <em>Script Editor menampilkan <code>scripts/odm_player.gd</code> bersama dock OpenXR Action Map.</em>
</p>

---

## Fitur Utama

- **Fisika ODM Gear**: _dual-hook_ raycast (`85 m`), indikator titik bidik (biru kiri, merah kanan) yang menyesuaikan jarak, tegangan tali pendulum, _reel-in_, _gas boost_ dengan partikel uap (`CPUParticles3D`), regenerasi gas otomatis, dan dua bilah pedang baja reflektif.
- **Titan 3D Beranimasi & AI**: model humanoid _rigged_ (`titan.glb`) setinggi ~13–17 m dalam 3 varian warna (_Armored_, _Pure flesh_, _Colossal_). Mendukung sebaran spawn per sektor (min. `34 m`), patroli antar-_waypoint_, _flank chase_ (radius `16 m`), _separation steering_ (`24 m`), kolisi terhadap batang pohon, tubuh _grappleable_, hitbox tengkuk mengikuti `BoneAttachment3D` leher, serta animasi tumbang (`±84°`) dengan semburan uap dan sistem _combo_ (`8,5 detik`).
- **Hutan Pohon Raksasa PBR**: 36 pohon raksasa _grappleable_, 20 pohon perimeter, langit HDRI 2K, tonemap ACES, kabut eksponensial, lantai 900×900 m, serta 85 batu, 26 batang tumbang, dan 130 semak yang di-batch menggunakan `MultiMeshInstance3D`.
- **UI Modern & 2 Scene Terpisah**: scene `menu.tscn` dan `main.tscn` terpisah. HUD _dark-glass_ menampilkan bar waktu, bar gas ODM, bar kecepatan, indikator hook `L`/`R`, kompas Titan terdekat, badge `LEVEL`, counter `FPS` (tersembunyi otomatis saat mode Movie Maker), banner `TITAN SLAIN!`, crosshair dinamis dengan hint `TEBAS!`, serta layar Pause dan Game Over dengan peringkat (`S`/`A`/`B`/`C`).
- **Kenyamanan VR**: _vignette_ dinamis berbasis kecepatan (`shaders/vignette.gdshader`, _stereo-safe_), _snap turn_ `35°`, getaran _haptic_, tinggi lantai VR `0,0 m`, serta penonaktifan _head-bob_ dan _crosshair_ di mode VR. Menu dan HUD dirender melalui `SubViewport` 3D di VR dan `CanvasLayer` di desktop.
- **Audio Atmosfer Prosedural**: seluruh SFX dibangkitkan lewat `AudioStreamWAV` tanpa file audio eksternal (angin hutan, _wind rush_ dinamis sesuai kecepatan, kicau burung jauh, langkah kaki & pendaratan, hook/boost/tebasan, dentuman & uap Titan, serta horn ronde).
- **Mode Desktop Fallback & Demo Autopilot**: aktif otomatis saat OpenXR tidak terdeteksi untuk pengujian di PC, plus mode rekam demo sinematik opt-in (`-- --demo`).

### Tingkat Kesulitan

| Level      | Jumlah Titan |  Durasi  | Skala Hitbox Nape | Kecepatan Titan | Batas Tebas (VR / PC) | Konsumsi Gas |
| :--------- | :----------: | :------: | :---------------: | :-------------: | :-------------------: | :----------: |
| **MUDAH**  |      6       | 75 detik |       1,65×       |      0,72×      |     2,2 / 4,5 m/s     |  18 / detik  |
| **NORMAL** |      6       | 60 detik |       1,32×       |      0,95×      |     3,0 / 6,0 m/s     |  23 / detik  |
| **SULIT**  |      8       | 50 detik |       1,00×       |      1,25×      |     4,0 / 8,5 m/s     |  28 / detik  |

---

## Kontrol

| Aksi                 | PICO 4 (VR)                        | Desktop (Testing)             |
| :------------------- | :--------------------------------- | :---------------------------- |
| Melihat & Membidik   | Gerakan kepala (6DoF)              | Gerakan Mouse                 |
| Tembak & Tahan Hook  | Trigger Kiri / Kanan               | Klik Kiri / Klik Kanan        |
| Reel-in + Gas Boost  | Grip atau A / X                    | `Space` atau `Shift`          |
| Tebas Tengkuk Titan  | Ayun tangan (`>=` batas kecepatan) | `E` / `F` (atau melaju cepat) |
| Jalan / Geser Ringan | Room-scale / fisik                 | `W` `A` `S` `D`               |
| Putar Kamera         | Stick Kanan (Snap Turn `35°`)      | Gerakan Mouse                 |
| Jeda / Instruksi     | Tombol Menu (controller)           | `Tab`                         |
| Restart Ronde        | Tombol B / Y                       | `R`                           |
| Lepas / Kunci Kursor | —                                  | `Esc`                         |

---

## Struktur Proyek

```text
.
├── assets/
│   ├── models/titan.glb          # Model humanoid Titan animasi (MIT)
│   ├── sky/puresky_2k.hdr        # Langit HDRI 2K (CC0)
│   └── textures/                 # Tekstur PBR 1K (bark, floor, moss, rock, canopy)
├── docs/
│   ├── dokumentasi/              # Screenshot & video demo MP4
│   ├── generate_report.py        # Generator laporan Word (.docx)
│   └── .gdignore                 # Mencegah folder docs ikut terkemas ke APK
├── scenes/
│   ├── menu.tscn                 # Scene menu utama & instruksi (main scene)
│   └── main.tscn                 # Scene gameplay utama
├── scripts/
│   ├── demo_director.gd          # Autopilot demo opt-in (-- --demo)
│   ├── forest.gd                 # Generator hutan raksasa, MultiMesh, & tree_colliders
│   ├── game_config.gd            # Preset statis 3 tingkat kesulitan
│   ├── hud_ui.gd                 # HUD taktis, bar, FPS, Pause & Game Over
│   ├── main.gd                   # State manager gameplay
│   ├── menu.gd                   # Controller menu utama & instruksi
│   ├── odm_player.gd             # Fisika ODM Gear, input VR/PC, tebasan, langkah kaki
│   ├── sfx.gd                    # Generator audio & atmosfer prosedural
│   ├── titan_manager.gd          # AI Titan, kolisi pohon, efek jatuh, combo, timer
│   └── ui_theme.gd               # Helper gaya panel dark-glass (StyleBoxFlat)
├── shaders/
│   └── vignette.gdshader         # Vignette kenyamanan VR (stereo-safe)
├── tests/
│   └── smoke_test.gd             # Pengujian otomatis headless
├── ATTRIBUTION.md                # Daftar lisensi aset eksternal
├── LICENSE                       # Lisensi MIT
├── build.sh                      # Skrip build & install APK CLI
├── export_presets.cfg            # Preset export Android OpenXR
├── icon.svg                      # Ikon aplikasi
├── openxr_action_map.tres        # Pemetaan action OpenXR
└── project.godot                 # Konfigurasi proyek Godot 4.6
```

---

## Prasyarat & Cara Menjalankan

### 1. Prasyarat

- **Godot Engine 4.6.3** (Linux x86_64/Windows/macOS) + **Android Export Template** (untuk build APK).
- **OpenJDK 17** (direkomendasikan untuk Gradle Godot 4).
- **Android SDK** (`platform-tools`, `build-tools` 35, `platforms` API 29–35, `ndk`) & `debug.keystore`.
- **ADB** untuk instalasi ke PICO 4.
- **FFmpeg** (opsional, untuk encode video demo MP4) & **python-docx** (opsional, untuk generate laporan `.docx`).

### 2. Menjalankan di Desktop (Tanpa Headset)

```bash
godot --path .
```

Mode Desktop Fallback aktif otomatis apabila runtime OpenXR tidak terdeteksi.

### 3. Build & Install APK ke PICO 4 (PICO OS 5)

> **Penting:** Folder `android/` berada di `.gitignore`. Setelah clone baru, pasang Android Build Template Godot (`Project > Install Android Build Template...`) lalu tambahkan tag berikut di dalam `<application>` pada `android/build/src/main/AndroidManifest.xml` agar PICO OS 5 meluncurkan aplikasi dalam mode VR imersif penuh:
>
> ```xml
> <meta-data android:name="pvr.app.type" android:value="vr" />
> ```

Sesuaikan path `JAVA_HOME`, `ANDROID_HOME`, dan `GODOT_BIN` di [`build.sh`](build.sh) bila perlu, lalu jalankan:

```bash
# Build APK debug ke build/odm-gear-aot-vr.apk
./build.sh

# Build sekaligus install ke PICO 4 via USB (Developer Mode + USB Debugging aktif)
./build.sh --install

# Pantau log runtime di headset
adb logcat -s godot
```

Buka **Library > Unknown Sources** pada PICO 4, lalu jalankan **ODM Gear VR**.

### 4. Pengujian Otomatis (Headless Smoke Test)

```bash
godot --headless --path . --script res://tests/smoke_test.gd
```

Memverifikasi load `menu.tscn` & `main.tscn`, 42 objek _grappleable_ (36 pohon + 6 Titan), sebaran spawn Titan (`>= 20 m`), gerak Titan, resolusi kolisi Titan-pohon, penembakan hook, state jatuh `dying`, anti-duplikat skor, combo, dan restart.

---

## Status Dukungan VR

- **Terverifikasi pada APK (`aapt2`)**: `openxr_loader_for_android:1.1.54`, `org.khronos.openxr.permission.OPENXR`, `android.hardware.vr.headtracking`, `org.khronos.openxr.intent.category.IMMERSIVE_HMD`, dan `pvr.app.type="vr"`.
- **Belum diuji di perangkat fisik**: pengujian runtime langsung di headset PICO 4 (sudut pegangan pedang, jarak FOV `SubViewport`, dan FPS aktual 72 Hz) belum dilakukan karena perangkat belum tersedia saat pengembangan.

---

## Atribusi & Lisensi

- Daftar lengkap sumber dan lisensi aset eksternal (Poly Haven CC0 1.0 & Three.js/Mixamo MIT) tersedia di [`ATTRIBUTION.md`](ATTRIBUTION.md).
- Kode sumber proyek dilisensikan di bawah **MIT License** — lihat [`LICENSE`](LICENSE) (© 2026 Ahmad Zamroni Trikarta).
