# JobTrail

Job & Internship Application Tracker untuk mahasiswa dan fresh graduate. Flutter/Dart; target pengembangan Android dan Web.

Tujuh screen terintegrasi tersedia di mode demo dengan `JobTrailStore` in-memory.
Mode Supabase memuat snapshot akun setelah login email/password. Home, Board,
Detail, Jadwal, Dokumen dan Statistik membaca data akun yang sama dari AppShell.
V2 mengirim perubahan lewat RPC aplikasi, agenda, dan metadata dokumen. Verifikasi
persistensi hosted V2 menunggu Batch 09. Agenda Edit/Hapus dalam mode terhubung
memerlukan flag uji dan snapshot revisi yang didukung. PDF hosted tetap nonaktif.
Lihat [Roadmap Akademik V2](design/redesign/JOBTRAIL_V2_ACADEMIC_ROADMAP.md).

## Menjalankan

```powershell
flutter pub get
flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=JOBTRAIL_AUTH_MODE=mock
```

Untuk Chrome dengan konfigurasi Supabase lokal yang sudah disiapkan tim:

```powershell
flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define-from-file=.env.jobtrail.json
```

Lihat [konfigurasi Auth](docs/AUTH_UI.md#run-locally), [uji Chrome dua akun dan
handoff layar](docs/PERSISTENCE_HANDOFF.md), serta [kontrak repository](docs/BACKEND_CONTRACT.md).

## Interaksi di mode demo

- Home menampilkan target mingguan, ringkasan, agenda dan lamaran dari store; notifikasi bersifat lokal/demo.
- Board menyediakan pencarian, filter, urutan dan pratinjau sebelum Detail. Detail membuka ID yang benar, status/history, hapus dengan konfirmasi, agenda terkait dan pratinjau metadata dokumen.
- Form tambah/edit memvalidasi input, mempertahankan ID saat edit dan meminta konfirmasi pembatalan draft. Tambah sukses kembali ke Board; edit kembali ke Detail.
- Jadwal menampilkan filter dan kalender serta menambah agenda terkait lamaran yang memenuhi syarat. Simpan memperbarui store dan tampilan yang mendengarkan perubahan.
- Dokumen mendukung pencarian, tambah/edit/hapus dan pratinjau **metadata saja**. File tidak diunggah atau dibuka. Dokumen yang masih direferensikan tidak dapat dihapus.
- Statistik menghitung distribusi status terkini, target mingguan, konversi interview tercatat dan tren dari store; periode memfilter berdasarkan tanggal lamaran. Streak dan response rate tidak diklaim sebagai data nyata.

`referenceDate` adalah tanggal sipil demo; `referenceInstantUtc` menggunakan clock terinjeksi (default 17 November 2026 09:00 WIB). Instant agenda, history dan metadata disimpan UTC dan ditampilkan WIB. Agenda sebelum instant acuan adalah lewat; tepat pada atau setelahnya belum lewat.

App memiliki satu MaterialApp, root navigator dan AppShell lima tab; tiap tab memiliki header sendiri. Fokus keyboard/semantik target mingguan, label form, pilihan filter dan ukuran target telah diperbaiki dan diuji sebagian. QA screen reader/device tetap diperlukan.

## Verifikasi

```powershell
flutter analyze
flutter test
git diff --check
```

Lihat [QA](docs/QA.md) untuk bukti dan batasannya, [release checklist](docs/FRONTEND_RELEASE.md), [arsitektur](docs/ARCHITECTURE.md), [GSM](docs/GSM.md), [data dan metrik](docs/DUMMY_DATA.md), dan [kontribusi](docs/CONTRIBUTING.md). [AGENTS.md](AGENTS.md) tetap mengatur koordinasi dan ownership.
