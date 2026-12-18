import os
import sys

if os.path.isdir("/tmp/pydocx") and "/tmp/pydocx" not in sys.path:
    sys.path.insert(0, "/tmp/pydocx")

from docx import Document
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Cm, Inches, Pt, RGBColor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS_IMG = os.path.join(ROOT, "docs", "dokumentasi")
OUT_PATH = os.path.join(ROOT, "docs", "NIM_Nama_VR_ODMGearSimulator.docx")

PRIMARY = RGBColor(0x1B, 0x43, 0x32)
SUBTLE = RGBColor(0x4A, 0x55, 0x68)
HEADER_BG = "E6EFE9"
BORDER_HEX = "CBD5E1"


def set_cell_shading(cell, fill_hex: str) -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    shd = OxmlElement("w:shd")
    shd.set(qn("w:fill"), fill_hex)
    tc_pr.append(shd)


def set_table_borders(table) -> None:
    tbl_pr = table._tbl.tblPr
    borders = OxmlElement("w:tblBorders")
    for edge in ("top", "left", "bottom", "right", "insideH", "insideV"):
        el = OxmlElement(f"w:{edge}")
        el.set(qn("w:val"), "single")
        el.set(qn("w:sz"), "4")
        el.set(qn("w:space"), "0")
        el.set(qn("w:color"), BORDER_HEX)
        borders.append(el)
    tbl_pr.append(borders)


def add_heading(doc: Document, text: str, level: int = 2) -> None:
    p = doc.add_heading(text, level=level)
    for run in p.runs:
        run.font.name = "Calibri"
        run.font.color.rgb = PRIMARY
        if level == 1:
            run.font.size = Pt(18)
        elif level == 2:
            run.font.size = Pt(13.5)
        else:
            run.font.size = Pt(11.5)
    p.paragraph_format.space_before = Pt(12 if level == 2 else 8)
    p.paragraph_format.space_after = Pt(4)


def add_body(doc: Document, text: str, bold_prefix: str = "", space_after: float = 5.0):
    p = doc.add_paragraph()
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.line_spacing = 1.15
    if bold_prefix:
        rb = p.add_run(bold_prefix)
        rb.bold = True
        rb.font.name = "Calibri"
        rb.font.size = Pt(11)
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(11)
    return p


def add_bullet(doc: Document, bold_prefix: str, text: str) -> None:
    p = doc.add_paragraph(style="List Bullet")
    p.paragraph_format.space_after = Pt(3)
    p.paragraph_format.line_spacing = 1.12
    rb = p.add_run(bold_prefix)
    rb.bold = True
    rb.font.name = "Calibri"
    rb.font.size = Pt(10.5)
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(10.5)


def add_styled_table(doc: Document, headers: list[str], rows: list[list[str]], col_widths_cm=None) -> None:
    table = doc.add_table(rows=1 + len(rows), cols=len(headers))
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    set_table_borders(table)
    hdr_cells = table.rows[0].cells
    for i, h in enumerate(headers):
        set_cell_shading(hdr_cells[i], HEADER_BG)
        p = hdr_cells[i].paragraphs[0]
        p.paragraph_format.space_before = Pt(3)
        p.paragraph_format.space_after = Pt(3)
        r = p.add_run(h)
        r.bold = True
        r.font.name = "Calibri"
        r.font.size = Pt(10)
        r.font.color.rgb = PRIMARY
    for r_idx, row_vals in enumerate(rows):
        cells = table.rows[r_idx + 1].cells
        for c_idx, val in enumerate(row_vals):
            p = cells[c_idx].paragraphs[0]
            p.paragraph_format.space_before = Pt(2.5)
            p.paragraph_format.space_after = Pt(2.5)
            r = p.add_run(val)
            r.font.name = "Calibri"
            r.font.size = Pt(9.5)
    if col_widths_cm:
        for row in table.rows:
            for i, w in enumerate(col_widths_cm):
                row.cells[i].width = Cm(w)
    sp = doc.add_paragraph()
    sp.paragraph_format.space_after = Pt(4)


def add_figure(doc: Document, filename: str, caption: str, width_inches: float = 5.7) -> None:
    path = os.path.join(DOCS_IMG, filename)
    if not os.path.exists(path):
        add_body(doc, f"[Gambar tidak ditemukan: {filename}]")
        return
    p_img = doc.add_paragraph()
    p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_img.paragraph_format.space_before = Pt(4)
    p_img.paragraph_format.space_after = Pt(2)
    p_img.add_run().add_picture(path, width=Inches(width_inches))

    p_cap = doc.add_paragraph()
    p_cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
    p_cap.paragraph_format.space_after = Pt(8)
    rc = p_cap.add_run(caption)
    rc.italic = True
    rc.font.name = "Calibri"
    rc.font.size = Pt(9.5)
    rc.font.color.rgb = SUBTLE


def main() -> None:
    doc = Document()
    for section in doc.sections:
        section.top_margin = Cm(2.2)
        section.bottom_margin = Cm(2.2)
        section.left_margin = Cm(2.4)
        section.right_margin = Cm(2.4)

    normal = doc.styles["Normal"]
    normal.font.name = "Calibri"
    normal.font.size = Pt(11)

    # Judul & Identitas
    add_heading(doc, "Tugas VR Interaktif ODM Gear Simulator Menggunakan Godot Engine", level=1)
    add_body(doc, "[Nama Lengkap Mahasiswa]", bold_prefix="Nama: ", space_after=1.5)
    add_body(doc, "[NIM]", bold_prefix="NIM: ", space_after=1.5)
    add_body(doc, "Augmented and Virtual Reality", bold_prefix="Mata Kuliah: ", space_after=8.0)

    # 1. Deskripsi Singkat
    add_heading(doc, "Deskripsi Singkat", level=2)
    add_body(
        doc,
        "Aplikasi ODM Gear VR Simulator adalah simulasi Virtual Reality (VR) interaktif yang "
        "terinspirasi dari manuver Omni-Directional Mobility (ODM) Gear milik Survey Corps (104th Cadet Corps) "
        "pada serial Attack on Titan. Pengguna berperan sebagai kadet yang bermanuver di tengah hutan pohon "
        "raksasa berkabut menggunakan dua kait pengait (dual-hook grapple), dorongan gas (gas boost), dan dua "
        "bilah pedang baja untuk menebas titik lemah tengkuk (nape) Titan sebelum batas waktu habis.",
    )
    add_body(
        doc,
        "Aplikasi dikembangkan menggunakan Godot Engine 4.6.3 (renderer GL Compatibility / OpenGL ES 3) yang "
        "terintegrasi langsung dengan OpenXR 1.1 (Khronos OpenXR Loader for Android 1.1.54) untuk perangkat "
        "standalone PICO 4 (PICO OS 5). Pemilihan Godot Engine didasarkan pada efisiensi resource (ukuran binary "
        "sekitar 100 MB, gratis/open-source, serta seluruh file scene dan script berbasis teks sehingga mudah "
        "diotomatisasi melalui CLI), sambil tetap menghasilkan paket .apk native OpenXR tanpa ketergantungan "
        "pada SDK PICO OS 6. Karena perangkat headset fisik belum tersedia saat pengembangan, aplikasi juga "
        "menyertakan mode Desktop Fallback (keyboard dan mouse) yang aktif otomatis ketika runtime OpenXR tidak "
        "terdeteksi.",
    )
    add_body(doc, "Berikut adalah tampilan antarmuka dan preview gameplay aplikasi dari sudut pandang pengguna:")

    add_figure(doc, "intro.png", "Gambar 1. Scene menu utama (menu.tscn) dengan pemilih tingkat kesulitan.")
    add_figure(doc, "instruksi.png", "Gambar 2. Halaman instruksi misi yang menampilkan kontrol PICO 4 (VR) dan Desktop.")
    add_figure(doc, "gameplay-1.png", "Gambar 3. Tampilan gameplay berhadapan dengan Titan 3D animasi di hutan berkabut.")
    add_figure(doc, "gameplay-2.png", "Gambar 4. Manuver udara ODM Gear dengan dua bilah pedang, kompas Titan, dan counter FPS.")

    add_body(doc, "Tabel 1 merangkum pemetaan kontrol yang didukung oleh aplikasi pada mode PICO 4 (VR) dan Desktop:")
    add_styled_table(
        doc,
        ["Aksi", "Kontrol PICO 4 (VR)", "Kontrol Desktop (Testing)"],
        [
            ["Melihat & Membidik", "Gerakan kepala (6DoF)", "Gerakan Mouse"],
            ["Tembak & Tahan Hook", "Trigger Kiri / Kanan", "Klik Kiri / Klik Kanan"],
            ["Reel-in + Gas Boost", "Grip atau tombol A / X", "Space atau Shift"],
            ["Tebas Tengkuk Titan", "Ayun tangan (>= batas kecepatan)", "E / F (atau melaju cepat)"],
            ["Jalan / Geser Ringan", "Room-scale / fisik", "W A S D"],
            ["Putar Kamera", "Stick Kanan (Snap Turn 35°)", "Gerakan Mouse"],
            ["Jeda / Instruksi", "Tombol Menu (controller)", "Tab"],
            ["Restart Ronde", "Tombol B / Y", "R"],
            ["Lepas / Kunci Kursor", "—", "Esc"],
        ],
        [4.4, 5.8, 5.8],
    )

    # 2. Komponen yang Digunakan
    add_heading(doc, "Komponen yang Digunakan", level=2)
    add_body(doc, "Perangkat lunak, SDK, dan alat build yang digunakan dalam pengembangan meliputi:")
    add_bullet(doc, "Godot Engine 4.6.3 (Stable, Linux x86_64): ", "Game engine utama dengan renderer GL Compatibility (OpenGL ES 3) dan Android Export Template.")
    add_bullet(doc, "OpenXR & Khronos Loader 1.1.54: ", "Backend XR native (org.khronos.openxr:openxr_loader_for_android:1.1.54) dengan fallback OpenXR 1.0 untuk PICO OS 5.")
    add_bullet(doc, "Android SDK, NDK, & OpenJDK 17: ", "Build-tools 35.0.0, platform API 29–35 (arm64-v8a), Gradle 8.11.1, serta ADB untuk instalasi APK dan logcat.")
    add_bullet(doc, "Skrip Automasi (build.sh & smoke_test.gd): ", "Build headless satu perintah (--export-debug) dan pengujian otomatis tanpa membuka GUI.")

    add_body(doc, "Arsitektur aplikasi dipisahkan menjadi dua scene utama:")
    add_bullet(doc, "menu.tscn (scenes/menu.tscn): ", "Scene awal berisi latar hutan berkabut, satu siluet Titan animasi, audio angin, tombol pilih level kesulitan (MUDAH, NORMAL, SULIT), serta halaman instruksi misi.")
    add_bullet(doc, "main.tscn (scenes/main.tscn): ", "Scene gameplay utama yang memuat WorldEnvironment, Sun, Ground, Forest, TitanManager, Player (CharacterBody3D + XROrigin3D), HudUi, dan Sfx.")

    add_body(doc, "Komponen dan script utama yang menyusun interaksi VR:")
    add_bullet(doc, "XROrigin3D, XRCamera3D, & XRController3D: ", "Rig kamera dan kedua controller tangan kiri/kanan (left_hand, right_hand) sebagai dasar tracking 6DoF, haptic, dan penempatan bilah pedang.")
    add_bullet(doc, "odm_player.gd: ", "Mengelola input OpenXR dan Desktop Fallback, raycast hook, fisika ayunan pendulum, reel-in, konsumsi/regenerasi gas, partikel uap gas, deteksi tebasan, langkah kaki, dan vignette kenyamanan.")
    add_bullet(doc, "forest.gd: ", "Membangkitkan 36 pohon raksasa grappleable, 20 pohon perimeter, serta properti lantai hutan (85 batu, 26 batang tumbang, 130 semak) menggunakan MultiMeshInstance3D.")
    add_bullet(doc, "titan_manager.gd: ", "Mengelola spawn Titan 3D animasi, AI patroli/flank chase, pemisahan antar Titan, kolisi pohon, hitbox tengkuk, efek jatuh dan uap saat mati, skor, timer, serta combo.")
    add_bullet(doc, "hud_ui.gd & ui_theme.gd: ", "Antarmuka taktis bergaya dark-glass (StyleBoxFlat) berisi bar waktu, gas, kecepatan, indikator hook L/R, kompas Titan, badge FPS, badge level, crosshair dinamis, serta kartu Pause dan Game Over.")
    add_bullet(doc, "game_config.gd & sfx.gd: ", "Menyimpan preset 3 tingkat kesulitan secara statis antar-scene dan membangkitkan efek suara serta audio atmosfer secara prosedural (AudioStreamWAV).")

    # 2.5 Workspace Godot Editor & Timeline Pengembangan
    add_heading(doc, "Workspace Godot Editor dan Timeline Editing", level=2)
    add_body(
        doc,
        "Proses penyusunan scene, pemetaan input OpenXR, dan penulisan script dilakukan pada Godot Engine 4.6.3. "
        "Gambar 5 hingga Gambar 7 memperlihatkan tampilan workspace Godot Editor (Scene Tree, 3D Viewport, "
        "Inspector, FileSystem, dock OpenXR Action Map, dan Script Editor).",
    )
    add_figure(
        doc,
        "editor-main.png",
        "Gambar 5. Workspace 3D Godot Editor pada main.tscn menampilkan Scene Tree (Player, XROrigin3D), "
        "Inspector CharacterBody3D, dan struktur FileSystem proyek.",
    )
    add_figure(
        doc,
        "editor-openxr.png",
        "Gambar 6. Dock OpenXR Action Map (openxr_action_map.tres) yang memetakan input controller VR "
        "(trigger, trigger_click, grip, dan profil controller).",
    )
    add_figure(
        doc,
        "editor-script.png",
        "Gambar 7. Script Editor Godot menampilkan odm_player.gd (konstanta fisika ODM Gear, sinyal, "
        "dan daftar metode) bersama dock OpenXR Action Map.",
    )

    add_body(
        doc,
        "Alur pengerjaan dilakukan secara bertahap (iteratif) mulai dari verifikasi pipeline build hingga "
        "penyempurnaan visual dan pengujian. Ringkasan timeline pengembangan ditampilkan pada Tabel 2:",
    )
    add_styled_table(
        doc,
        ["Tahap", "Fokus Pengerjaan", "Hasil Utama"],
        [
            ["1. Setup & Pipeline", "Instalasi Godot 4.6.3, Android Export Template, JDK 17, Android SDK, & skrip CLI.", "APK 'Hello VR' OpenXR pertama berhasil dibangun via build.sh."],
            ["2. MVP ODM Gear", "Dual-hook raycast, fisika pendulum, gas boost, bilah pedang, & Desktop Fallback.", "Proyek dapat dimainkan dan diuji di PC tanpa headset + smoke_test.gd."],
            ["3. Aset CC0 & Atmosfer", "Integrasi HDRI 2K & 15 tekstur PBR 1K Poly Haven, ACES tonemap, fog, & MultiMesh.", "Hutan pohon raksasa bertekstur PBR, batu, semak, dan kabut."],
            ["4. Titan 3D & Audio", "Impor model humanoid animasi (titan.glb), BoneAttachment3D nape, & audio prosedural.", "Titan kelas 13–17 m, uap kematian, angin hutan, & wind rush dinamis."],
            ["5. Menu, AI & UI Modern", "Pemisahan menu.tscn & main.tscn, AI patroli/flank, efek jatuh Titan, & HUD bar.", "UI dark-glass (bar gas, waktu, kecepatan, hook L/R), langkah kaki, & combo."],
            ["6. Balancing & VR Polish", "3 level kesulitan, kolisi Titan-pohon, instruksi ganda VR/PC, FPS, & manifest PICO.", "Tag pvr.app.type=\"vr\", pause VR (menu_button), & tinggi lantai VR 0,0 m."],
            ["7. Perbaikan Visual & Uji", "Fix anchor HUD bawah, rotasi batang tumbang, perluas ground 900 m, & MSAA 2×.", "Smoke test lulus bersih, APK final, dan laporan dokumentasi .docx."],
        ],
        [3.3, 6.4, 6.3],
    )

    # 3. Pengaturan Komponen dan Aset Utama
    add_heading(doc, "Pengaturan Komponen dan Aset Utama", level=2)

    add_heading(doc, "1. Tingkat Kesulitan (GameConfig)", level=3)
    add_body(doc, "Pengguna dapat memilih tingkat kesulitan pada menu utama. Parameter tiap level tercantum pada Tabel 3:")
    add_styled_table(
        doc,
        ["Level", "Jumlah Titan", "Durasi", "Skala Hitbox Nape", "Kecepatan Titan", "Batas Tebas (VR / PC)", "Konsumsi Gas"],
        [
            ["MUDAH", "6", "75 detik", "1,65×", "0,72×", "2,2 / 4,5 m/s", "18 / detik"],
            ["NORMAL", "6", "60 detik", "1,32×", "0,95×", "3,0 / 6,0 m/s", "23 / detik"],
            ["SULIT", "8", "50 detik", "1,00×", "1,25×", "4,0 / 8,5 m/s", "28 / detik"],
        ],
        [2.0, 2.0, 1.8, 2.4, 2.2, 3.2, 2.2],
    )

    add_heading(doc, "2. Fisika ODM Gear dan Mekanik Tebasan", level=3)
    add_bullet(doc, "Dual-Hook Grapple: ", "Menggunakan PhysicsRayQueryParameters3D dengan jangkauan 85 m terhadap grup grappleable (36 batang pohon dan tubuh Titan). Titik bidik berubah warna (biru kiri, merah kanan) dan menyesuaikan skala terhadap jarak.")
    add_bullet(doc, "Gaya Tarik & Ayunan: ", "Gravitasi 12 m/s², tarikan hook 22 m/s², reel-in tambahan 28 m/s², dorongan gas 34 m/s² (regenerasi 11/detik saat tidak digunakan), batas kecepatan 48 m/s, hambatan udara 0,22, dan kendala tegangan tali (pendulum constraint) agar pengguna dapat berayun melingkari batang pohon.")
    add_bullet(doc, "Deteksi Tebasan: ", "Kedua bilah baja dilengkapi Area3D (BoxShape3D 0,45 × 0,45 × 1,55 m) yang memantau grup titan_nape. Selain sinyal area_entered, sistem memeriksa get_overlapping_areas() setiap physics tick untuk mencegah tebasan terlewat (anti-tunneling), ditambah jangkauan bantu 5,2 m saat menekan E/F di desktop. Crosshair menyala merah dengan petunjuk TEBAS ketika tengkuk berada dalam jarak 11 m.")

    add_heading(doc, "3. Kenyamanan VR (Motion Sickness Mitigation)", level=3)
    add_bullet(doc, "Vignette Dinamis: ", "QuadMesh transparan di depan kamera menggunakan shader shaders/vignette.gdshader (unshaded, depth_test_disabled) yang menggelapkan tepi pandangan secara halus saat kecepatan melebihi 10 m/s, bekerja identik pada render stereo VR.")
    add_bullet(doc, "Snap Turn & Haptic: ", "Rotasi kamera di VR menggunakan snap turn 35° (bukan smooth turn). Controller bergetar melalui trigger_haptic_pulse saat hook menancap, gas boost aktif, dan tebasan mengenai tengkuk.")
    add_bullet(doc, "Penyesuaian Stereo VR: ", "Head-bob dan crosshair tengah otomatis dimatikan di VR. Tinggi lantai awal diset 0,0 m agar sejajar dengan ruang fisik PICO 4. Menu dan HUD dirender melalui SubViewport transparan pada QuadMesh 3D.")

    add_heading(doc, "4. AI, Kolisi, dan Efek Jatuh Titan", level=3)
    add_body(
        doc,
        "Setiap Titan menggunakan model humanoid rigged dan beranimasi (titan.glb) dengan skala 7,2–9,5 (~13–17 m) "
        "dalam tiga varian warna (Armored, Pure flesh, dan Colossal merah otot). Titan disebar merata berdasarkan "
        "sektor sudut dengan jarak spawn minimum 34 m. Saat aktif, Titan berpatroli antar-waypoint, mengejar dengan "
        "sudut flank unik (radius 16 m), saling menjaga jarak minimum 24 m (separation steering), dan berhenti "
        "dengan animasi idle pada jarak 11,5 m agar tidak berjalan di tempat. Resolusi kolisi lingkaran terhadap "
        "tree_colliders mencegah Titan menembus batang pohon.",
    )
    add_body(
        doc,
        "Hitbox tengkuk merah berdenyut mengikuti bone leher melalui BoneAttachment3D. Ketika ditebas, Titan masuk "
        "ke state dying (mencegah skor ganda), menyemburkan uap CPUParticles3D, tumbang ±84° dengan akselerasi "
        "gravitasi (Tween, 1,25 detik), memicu efek suara benturan dan uap tanah, lalu tenggelam menguap sebelum "
        "respawn. Tebasan beruntun dalam 8,5 detik menambah pengali combo.",
    )

    add_heading(doc, "5. Pencahayaan, Atmosfer, dan Audio Prosedural", level=3)
    add_body(
        doc,
        "Lingkungan memakai PanoramaSkyMaterial (HDRI 2K), tonemap ACES (exposure 0,72), ambient light energy 0,52, "
        "fog eksponensial (density 0,0115), glow halus (intensity 0,2), MSAA 2× (msaa_3d = 1), serta DirectionalLight3D "
        "(energy 0,76, bayangan ortogonal 1024 dengan jarak 55 m). Lantai hutan berukuran 900 × 900 m dengan tekstur "
        "PBR berulang agar batas horizon menyatu dengan kabut. Seluruh audio dibangkitkan secara prosedural "
        "tanpa file eksternal (Tabel 4).",
    )
    add_styled_table(
        doc,
        ["Efek Suara", "Tipe", "Pemicu / Keterangan"],
        [
            ["Angin Hutan", "Loop (3,5 s)", "Ambien latar terus-menerus sejak menu utama"],
            ["Wind Rush Dinamis", "Loop (2,2 s)", "Volume & pitch naik sesuai kecepatan ayunan ODM"],
            ["Kicau Burung Jauh", "One-shot acak", "Diputar berkala tiap 4,5–10,5 detik"],
            ["Langkah Kaki & Mendarat", "One-shot", "Berjalan di tanah (> 1,2 m/s) dan mendarat keras"],
            ["Hook, Boost, & Tebasan", "One-shot", "Menembak kait, dorongan gas, dan ayunan pedang"],
            ["Dentuman & Uap Titan", "One-shot", "Saat tengkuk ditebas dan saat tubuh Titan jatuh"],
            ["Rumble Titan Jauh", "One-shot acak", "Dentuman langkah raksasa tiap 6–12 detik"],
            ["Horn Mulai / Selesai", "One-shot", "Penanda awal ronde dan waktu habis"],
        ],
        [4.2, 3.0, 8.8],
    )

    add_heading(doc, "6. Konfigurasi Build OpenXR & PICO 4", level=3)
    add_body(
        doc,
        "Pada project.godot, openxr/enabled dan xr/shaders/enabled diaktifkan. Pada export_presets.cfg, preset "
        "Android menggunakan Gradle Build dengan xr_features/xr_mode=1 (OpenXR), arsitektur arm64-v8a, min SDK 29, "
        "dan target SDK 35. Pada android/build/src/main/AndroidManifest.xml ditambahkan tag "
        "<meta-data android:name=\"pvr.app.type\" android:value=\"vr\" /> agar PICO OS 5 meluncurkan aplikasi "
        "dalam mode VR imersif penuh (bukan jendela 2D). Hasil inspeksi aapt2 pada APK mengonfirmasi keberadaan "
        "OPENXR, android.hardware.vr.headtracking, org.khronos.openxr.intent.category.IMMERSIVE_HMD, dan pvr.app.type.",
    )

    add_heading(doc, "7. Atribusi Aset Gratis & Open Source", level=3)
    add_styled_table(
        doc,
        ["Aset", "Sumber", "Lisensi", "Penggunaan"],
        [
            ["kloofendal_48d_partly_cloudy_puresky", "Poly Haven (2K HDR)", "CC0 1.0", "Langit HDRI & IBL"],
            ["bark_brown_02", "Poly Haven (1K PBR)", "CC0 1.0", "Batang & cabang pohon"],
            ["forest_floor", "Poly Haven (1K PBR)", "CC0 1.0", "Tekstur tanah hutan"],
            ["moss_wood", "Poly Haven (1K PBR)", "CC0 1.0", "Akar banir & batang tumbang"],
            ["rock_boulder_dry", "Poly Haven (1K PBR)", "CC0 1.0", "Batu lantai hutan"],
            ["leaves_forest_ground", "Poly Haven (1K PBR)", "CC0 1.0", "Kanopi daun & semak (tinted)"],
            ["Xbot.glb (titan.glb)", "Three.js / Mixamo", "MIT", "Model 3D Titan beranimasi"],
            ["Pedang, shader, ikon, SFX", "Prosedural (Godot 4)", "—", "ODM Gear, vignette, audio"],
        ],
        [5.0, 3.6, 2.2, 5.2],
    )

    # 4. Pengujian
    add_heading(doc, "Pengujian Aplikasi", level=2)
    add_bullet(doc, "Automated Smoke Test (Headless): ", "Skrip tests/smoke_test.gd dijalankan via CLI dan lulus (SMOKE_TEST_PASSED) untuk verifikasi load menu.tscn dan main.tscn, jumlah 42 objek grappleable (36 pohon + 6 Titan), sebaran jarak spawn antar Titan (>= 20 m), translasi gerak Titan, resolusi kolisi Titan-pohon, penembakan hook, state jatuh dying, anti-duplikat skor, combo, dan restart.")
    add_bullet(doc, "Pengujian Fungsional Desktop: ", "Seluruh alur menu, pemilih level, instruksi, manuver ODM Gear, audio atmosfer, HUD, dan efek jatuh Titan telah diuji pada mode Desktop Fallback (Linux x86_64).")
    add_bullet(doc, "Catatan Perangkat PICO 4 Fisik: ", "Karena perangkat PICO 4 fisik belum tersedia saat penyusunan laporan, pengujian langsung pada headset (sudut pegangan pedang, jarak FOV SubViewport, dan FPS aktual 72 Hz) belum dilakukan. Namun, struktur APK dan manifest OpenXR/PICO telah diverifikasi menggunakan aapt2.")

    # 5. Link Aplikasi & Lampiran
    add_heading(doc, "Link Aplikasi dan Panduan Instalasi", level=2)
    add_body(doc, "[Masukkan link Google Drive / GitHub untuk file odm-gear-vr.apk (~106 MB)]", bold_prefix="File APK (PICO 4): ")
    add_body(doc, "[Masukkan link Video Demo YouTube / Google Drive (opsional)]", bold_prefix="Video Demo: ")
    add_body(
        doc,
        "1. Aktifkan Developer Mode dan USB Debugging pada PICO 4, lalu hubungkan ke PC via kabel USB.\n"
        "2. Install APK melalui terminal dengan perintah: adb install -r odm-gear-vr.apk\n"
        "3. Buka Library > Unknown Sources pada PICO 4, lalu jalankan ODM Gear VR.\n"
        "4. Untuk mencoba tanpa headset di PC, buka proyek dengan Godot 4.6.3: godot --path .",
        bold_prefix="Cara Instalasi & Menjalankan:\n",
    )

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    doc.save(OUT_PATH)
    print(f"Saved report: {OUT_PATH}")


if __name__ == "__main__":
    main()
