## Anggota Kelompok 1 — Teknologi Berkembang A

| Nama | NRP | Username GitHub |
|---|---|---|
| Ichsan Ramadhan | 5026241126 | [Ichsan3321](https://github.com/Ichsan3321) |
| Muhammad Hanif Syahnandra | 5026241176 | [Hanif1410](https://github.com/Hanif1410) |
| Lenno Andhika Pramudya Arkadewa | 5026241057 | [lenno057](https://github.com/lenno057) |
| Muhammad Rifqi Ahnaf Novanto | 5026241118 | [rifqiahnaf](https://github.com/rifqiahnaf) |
| Fachriza Rizky Susanto | 5026241092 | [fachrizarizky](https://github.com/fachrizarizky) |
| Ahmad Farhad Mabrury | 5026241034 | [Gopaarrr](https://github.com/Gopaarrr) |
| Muhammad Ziyaad Syafiq | 5026241193 | [Uziey](https://github.com/Uziey) |

# JobTrail V2

JobTrail membantu mahasiswa dan lulusan baru mencatat lamaran kerja atau magang, memantau tahapan rekrutmen, mengatur agenda, dan mengelola metadata dokumen. Proyek ini dibuat untuk mata kuliah Emerging Technology di Institut Teknologi Sepuluh Nopember.

**Rilis akademik selesai dan berada dalam feature freeze.** Gunakan [JobTrail V2 Web](https://jobtrail-v2-its.vercel.app/) untuk demonstrasi terhubung. [JobTrail V1.2.0](https://jobtrail-its.vercel.app/) tetap tersedia secara terpisah. Rilis akademik ini tidak memberikan persetujuan produksi. [Catatan rilis dan handoff](design/redesign/JOBTRAIL_V2_ACADEMIC_RELEASE_NOTES.md)

## Fitur utama

- **Beranda dan Statistik** menampilkan ringkasan, target mingguan, tren, dan distribusi yang dihitung dari data akun.
- **Board, Detail, dan Form Lamaran** menyediakan pencarian, filter, CRUD, riwayat status, dan perlindungan draf. Pilih perusahaan dari direktori bawaan atau masukkan nama secara manual.
- **Jadwal** mengelola agenda wawancara atau tes yang terkait dengan lamaran, dengan tampilan waktu WIB.
- **Dokumen** mengelola metadata CV dan portofolio serta relasi dengan lamaran. Dokumen yang masih ditautkan dilindungi dari penghapusan.
- **Akun** mendukung tema Light dan Midnight serta autentikasi sesuai platform.

## Arsitektur

Flutter dan Dart menjalankan antarmuka Android dan Web. Auth provider mengelola sesi Supabase Auth. AppShell dan lima tab menggunakan satu `JobTrailStore`. Store mengirim operasi melalui `JobTrailRepository`. Implementasi Supabase membaca snapshot akun dan menulis melalui RPC PostgreSQL dengan pemeriksaan revisi dan pemilik. Indikator di Beranda dan Statistik berasal dari snapshot yang sama. Mode mock memakai repository lokal untuk demonstrasi tanpa backend. Web akademik disajikan sebagai berkas statis di Vercel. [Arsitektur](docs/ARCHITECTURE.md) · [Kontrak backend](docs/BACKEND_CONTRACT.md)

## Menjalankan dan membangun

Gunakan Flutter 3.47.9 (Dart 3.13.7) dengan `pubspec.lock` yang tersedia.

```powershell
flutter pub get
flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=JOBTRAIL_AUTH_MODE=mock
```

Untuk mode terhubung, salin [contoh konfigurasi](.env.jobtrail.example) ke file lokal yang diabaikan Git, `.env.jobtrail.json`. Gunakan mode `supabase`, URL proyek yang disetujui, publishable key, dan origin yang tepat. Definisi Dart disertakan dalam hasil build, sehingga file ini hanya boleh memuat konfigurasi klien publik.

```powershell
flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define-from-file=.env.jobtrail.json --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false
flutter build web --release --no-web-resources-cdn --target=lib/main.dart --dart-define-from-file=.env.jobtrail.json --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false
flutter build apk --release --target=lib/main.dart --dart-define-from-file=.env.jobtrail.json --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false
```

Web yang mendukung Google harus dibangun dengan `JOBTRAIL_GOOGLE_OAUTH_ENABLED=true` dan `JOBTRAIL_WEB_ORIGIN` sesuai origin yang diizinkan. Untuk mereproduksi artefak akademik, gunakan flag dan versi toolchain pada [Checkpoint Web](design/redesign/FLUTTER_BATCH_12B_CHECKPOINT.md) dan [Checkpoint APK](design/redesign/FLUTTER_BATCH_12A_CHECKPOINT.md), termasuk konfigurasi NDK lokal bila toolchain default mengalami kegagalan yang sama.

## Autentikasi dan batasan

| Platform | Dukungan dan bukti |
| --- | --- |
| Web akademik | Login email/password dan pemulihan sesi setelah reload diverifikasi. Pemilik proyek mengonfirmasi signup melalui email, reset password, dan Google Sign-In pada origin HTTPS. |
| Android | Email/password dan deep link konfirmasi/pemulihan tersedia dalam kode. APK akademik terbukti terpasang dan mencapai layar login pada emulator. Perjalanan terhubung lengkap pada APK ini belum diverifikasi. Google Sign-In dibatasi ke Web. |

Isolasi dua akun pada proyek hosted belum terverifikasi. PDF privat hosted nonaktif dan alur terhubung memakai metadata dokumen. Pratinjau PDF lokal telah diuji pada bukti terpisah Batch 05, sedangkan pratinjau PDF dan penggantian tema kontekstual belum dituntaskan pada paket akhir. Email signup sebelumnya pernah masuk Spam. APK memakai tanda tangan debug untuk sideload akademik. Pengujian native Windows standar pernah terhambat toolchain MSVC/PDFium. [Ringkasan bukti akademik](design/redesign/JOBTRAIL_V2_ACADEMIC_EVIDENCE.md) · [Roadmap](design/redesign/JOBTRAIL_V2_ACADEMIC_ROADMAP.md)
