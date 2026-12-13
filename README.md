# Math Duel

Game duel matematika 1 lawan 1 untuk anak: jawab soal secepat mungkin,
tembakkan gelembung ke lawan, dan kalahkan CPU dalam 3 level bos.

Dibuat dengan **Godot Engine 4.7** (GDScript). Seluruh UI dibangun dari kode
di satu file utama, `main_game.gd`, supaya scene tetap sederhana.

## Cara Bermain

- Soal muncul dengan 4 pilihan jawaban — klik/tap jawabanmu, atau tekan tombol **1–4**.
- Jawaban benar = menembak lawan. Jawaban cepat memberi damage bonus, dan
  combo kelipatan 3 memberi serangan critical.
- Jawaban salah atau waktu habis = lawan menembakmu dan HP-mu berkurang 1.
- Menangkan semua level CPU untuk jadi juara. Kalah? Coba lagi dari level yang sama.
- Tombol **JEDA** (atau `Esc` / `P`) untuk jeda kapan saja.

## Fitur

- **4 karakter pemain** yang bisa dipilih: Cheris, Tian, Aruna, dan Mika —
  masing-masing dengan sprite sheet 5 pose bubble battle (standby, menyerang,
  kena hit di dalam gelembung, menang, KO) dan arah hadap konsisten
  (pemain selalu menghadap kanan).
- **3 level CPU berjenjang:** Poop Karate → Combro Punk → Mi Goreng Pedas.
  Menang satu level membuka level berikutnya.
- **5 tingkat kesulitan:** Pemula, Mudah, Sedang, Sulit, dan Custom
  (pilih sendiri operator + dan − × ÷ serta jumlah digit).
- **Pertarungan gelembung:** serangan bukan lagi pukulan fisik — karakter
  menembakkan gelembung yang terbang, menabrak, lalu pecah menjadi splash.
  Lawan yang kena serangan terperangkap di dalam gelembung.
- Efek suara synth (tembakan gelembung, ledakan gelembung, benar/salah, menang/kalah)
  dan musik latar, semuanya di-generate dari kode.
- Pengaturan tersimpan otomatis: kesulitan, karakter terpilih, musik, SFX, volume.
- Layar fullscreen penuh di semua perangkat (landscape 1280×720).

## Teknologi

- Godot Engine 4.7, GDScript, single-file game logic (`main_game.gd`)
- Resolusi desain 1280×720 landscape, stretch mode `canvas_items`
- Android (arm64) dan iOS (Xcode project hasil export)

## Menjalankan di Editor

1. Install [Godot 4.7](https://godotengine.org/download/).
2. Clone repo ini, lalu buka `project.godot` di Godot Editor.
3. Tekan **Run** (F5).

> Setelah menambahkan aset gambar baru, import dulu lewat editor
> (atau `Godot --headless --editor --path . --quit`) agar `.import`-nya ter-generate.

## Build

Preset export ada di `export_presets.cfg` (Android & iOS).

**Android** — butuh Android SDK terpasang & debug keystore:

```bash
Godot --headless --path . --export-debug "Android" MathDuel.apk
```

**iOS** — export menghasilkan proyek Xcode (`.xcodeproj` + `.pck`):

```bash
Godot --headless --path . --export-debug "iOS" MathDuel-iOS
```

File `.ipa` memerlukan signing lewat Xcode: di tab **Signing & Capabilities**
pilih team kamu (Personal Team untuk Apple ID gratis, atau Apple Developer
Program berbayar untuk distribusi), lalu build dari Xcode.

## Struktur Proyek

| File | Isi |
|---|---|
| `main_game.gd` | Seluruh logika game & UI (dibangun dari kode) |
| `main_game.tscn` | Scene utama minimal |
| `player_*_bubble.png` | Sprite sheet 4 karakter pemain (5 pose) |
| `cpu_*_bubble.png` | Sprite sheet 3 level CPU (5 pose) |
| `bubble_projectile.png` | Sprite proyektil gelembung (terbang → splash) |
| `background_tk.jpg`, `splash_tk.png`, `icon_tk.png` | Background, splash screen, ikon |
| `spectator.png` | Sprite guru penonton |
| `export_presets.cfg` | Preset export Android & iOS |

> File sprite lama (`player_sheet.png`, `player_bima.png`, `cpu_sheet.png`, dst.)
> tetap disimpan di repo sebagai arsip dan tidak lagi dipakai game.

## Lisensi

Belum ditentukan — hak cipta tetap pada pemilik repo.
