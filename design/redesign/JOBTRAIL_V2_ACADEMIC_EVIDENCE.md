# JobTrail V2 | Bahan bukti laporan akademik

Ringkasan sumber untuk laporan Emerging Technology ITS. Dokumen ini tidak mengubah naskah laporan akademik atau logbook. Gunakan hasil sesuai kategori bukti di bawah.

## Implementasi dan struktur data

Antarmuka Flutter/Dart di Android dan Web memakai satu AppShell dengan lima tab utama. Detail dan form adalah rute turunan. `JobTrailStore` menjaga keadaan bersama dan memakai kontrak `JobTrailRepository`. Mode demo menyediakan data lokal. Pada mode terhubung, `SupabaseJobTrailRepository` memuat `jobtrail_load_snapshot` dengan sesi akun dan menggunakan RPC untuk perubahan. Kontrak revisi menolak penulisan lama. Ringkasan Home dan Statistik dihitung dari data lamaran yang sama. Tanggal agenda disimpan sebagai instant dan ditampilkan dalam WIB. [Arsitektur](../../docs/ARCHITECTURE.md) · [Kontrak backend](../../docs/BACKEND_CONTRACT.md)

| Tabel inti | Peran yang dipakai rilis akademik |
| --- | --- |
| `applications` | Lamaran milik akun dengan status terkini dan token revisi. |
| `application_status_history` | Peristiwa status yang berurutan per lamaran, termasuk status awal. |
| `agendas` | Agenda tes atau wawancara terkait lamaran. |
| `documents` | Identitas dan metadata CV/portofolio, termasuk nama, kategori, dan versi. |
| `application_documents` | Relasi banyak-ke-banyak lamaran dan dokumen dengan integritas pemilik. Dokumen bertaut tidak dapat dihapus. |

Supabase Auth memverifikasi identitas akun. Kebijakan RLS pada skema dan RPC membatasi akses menurut pemilik. Bukti kontrak isolasi berasal dari PostgreSQL lokal. Satu akun sintetis dipakai untuk pengujian CRUD hosted, sehingga pengujian isolasi dua akun hosted tetap terbuka. Nama perusahaan dari direktori bawaan atau input manual tersimpan pada backend yang dirilis. Versi RPC tambahan untuk identitas perusahaan dan penyimpanan PDF privat bukan bagian dari bukti penyimpanan hosted rilis ini. [Migrasi skema](../../supabase/migrations/20261124000100_jobtrail_schema.sql) · [Kontrak revisi](../../supabase/migrations/20261126000100_jobtrail_entity_revisions.sql)

## Bukti integrasi, autentikasi, dan deployment

| Klaim untuk laporan | Bukti dan ruang lingkup |
| --- | --- |
| CRUD Flutter terhubung ke PostgreSQL | Batch 09B merekam create/edit/delete lamaran, penulisan riwayat status, CRUD agenda, CRUD metadata dokumen, relasi, dan baca ulang snapshot. Penolakan hapus dokumen tertaut diamati pada RPC terautentikasi. |
| Beranda dan Statistik memakai data tersimpan | Batch 09B mencocokkan ringkasan aplikasi terhadap snapshot serta memeriksa entri manual dan Directory. |
| Web V2 berjalan terhubung di HTTPS | Batch 12B mencocokkan deployment dengan source SHA, memeriksa 74 checksum, dan menjalankan tampilan desktop/mobile serta lima tab. Login email/password dan refresh sesi diamati langsung pada akun sintetis. |
| Persistensi pada deployment akhir | Satu lamaran sintetis dibuat di UI. Snapshot HTTP 200 setelah reload menunjukkan revisi 1. Setelah penghapusan yang tepat, snapshot berikutnya menunjukkan fixture hilang dan total kembali 20 → 19. |
| Verifikasi auth lanjutan | Pemilik melaporkan PASS untuk signup dan konfirmasi email, Forgot Password hingga pemulihan, serta Google Sign-In pada HTTPS V2. Bukti pemilik ini berbeda dari observasi agen pada login kata sandi. Dua template branded dipasang oleh pemilik. |
| Paket Android | APK `1.2.0+3` terpasang dan cold-launch mencapai login pada emulator x86-64. APK memakai debug signing. Tidak ada klaim CRUD lengkap pada APK tersebut. |
| Verifikasi UI dan keamanan artefak | Batch 11 mencatat analyzer tanpa error/warning dan empat lint informasi. Batch 12 memverifikasi hash, sign-in mobile/desktop, dan tidak menemukan pola kredensial istimewa dalam hasil scan artefak. Keduanya adalah hasil dengan cakupan terbatas. |

**Batas bukti.** Isolasi hosted dua akun, Google OAuth Android, dan runtime terhubung penuh pada APK belum terverifikasi. PDF privat hosted nonaktif. Bukti pratinjau PDF lokal berasal dari Batch 05. Penggantian tema kontekstual pada paket akhir belum dituntaskan. Signup pernah masuk Spam. Native Windows standar pernah terhambat MSVC/PDFium. Persetujuan produksi umum berada di luar cakupan rilis akademik.

[Bukti Batch 09](FLUTTER_BATCH_09_CHECKPOINT.md) · [Bukti PDF lokal](FLUTTER_BATCH_05_CHECKPOINT.md) · [Bukti UI](FLUTTER_BATCH_11_CHECKPOINT.md) · [Bukti APK](FLUTTER_BATCH_12A_CHECKPOINT.md) · [Bukti deployment Web](FLUTTER_BATCH_12B_CHECKPOINT.md) · [Catatan rilis](JOBTRAIL_V2_ACADEMIC_RELEASE_NOTES.md)
