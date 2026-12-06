# HIFZ - Murojaah Al-Qur'an (Flutter)

Aplikasi murojaah Al-Qur'an berbasis casual mini game. Tema emerald, cream, putih, dan emas.
Satu kode untuk **Android** dan **web (GitHub Pages)**.

## Fitur
- 114 surah & 30 juz; mushaf baca (tampilan per ayat atau mengalir), terjemahan Indonesia, ukuran huruf, penanda terakhir dibaca
- 4 game: **Tebak Ayat**, **Susun Ayat**, **Lengkapi Ayat**, **Tebak Audio** + mode Campuran
- Kesulitan Mudah / Sedang / Sulit (waktu, terjemahan bantuan, dan tingkat pengecoh berbeda)
- XP, level, streak harian, target murojaah harian, **target hafalan per surah**, tantangan harian (+50 XP)
- **Smart Review**: sistem kotak Leitner (interval 1-2-4-8-16-32 hari); ayat yang salah langsung masuk antrean ulang
- Statistik: 7 hari terakhir, akurasi per game, penguasaan per juz, isi kotak review
- Progres tersimpan di perangkat (shared_preferences)

## Deploy ke GitHub Pages
1. Buat repo GitHub baru, unggah **isi folder ini** (bukan folder induknya) ke branch `main`.
2. Repo > **Settings > Pages > Build and deployment > Source: GitHub Actions**.
3. Push ke `main` -> workflow `Deploy HIFZ ke GitHub Pages` berjalan otomatis.
4. Hasil di `https://<username>.github.io/<nama-repo>/`.

Workflow memakai `flutter create` hanya untuk melengkapi file platform yang belum ada, menjalankan uji logika inti, lalu `flutter build web --base-href "/<nama-repo>/"`.

## Build Android (APK)
Lokal: `bash tool/setup_android.sh && flutter pub get && flutter build apk --release`
Atau di GitHub: tab **Actions > Build APK Android > Run workflow**, unduh artefak `hifz-apk`.
(Skrip menambahkan izin INTERNET yang dibutuhkan game Tebak Audio.)

## Font Al-Qur'an (Traditional Arabic)
Traditional Arabic adalah font Microsoft berlisensi sehingga tidak disertakan. File
`assets/fonts/TraditionalArabic.ttf` saat ini **pengganti sementara (Amiri, OFL)**.
Timpa dengan file Traditional Arabic milik Anda, lihat `assets/fonts/BACA-SAYA.txt`.

## Sumber data
- Teks Utsmani: paket npm `quran-json` v3.1.2 (CC BY-SA 4.0) dari The Noble Qur'an Encyclopedia.
- Terjemahan Indonesia: Kemenag RI (quranenc.com).
- Audio: Mishary Alafasy via cdn.islamic.network.
- Pemeriksaan otomatis (`dart run tool/verify_core.dart`): 114 surah, 6.236 ayat, jumlah ayat per surah, 30 juz menutup 6.236 ayat tanpa tumpang tindih, nomor ayat global untuk audio, semua generator soal.
- Sebelum rilis publik, **cocokkan sampel ayat dengan mushaf Madinah / tanzil.net** dan minta ditashih oleh ahlinya.

## Struktur
`lib/core` logika murni (Al-Qur'an, SRS, generator soal) · `lib/state.dart` progres, XP, streak ·
`lib/ui` layar · `assets/data/quran.json` data · `web/` PWA · `.github/workflows` CI.
