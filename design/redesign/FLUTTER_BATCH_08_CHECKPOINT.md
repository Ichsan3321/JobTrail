# Batch 08 · Integrasi database terlebih dahulu

Worktree `C:/JobTrail/.build/flutter-v2-recovered-20261207-190510-299491` dimulai bersih pada `recovery/flutter-v2-baseline`. HEAD dan ref lokal `origin/redesign/flutter-v2` sama-sama `0b39bb994addcbb84f83482a766621934342dfdc`. Tag stabil v1.2.0 menunjuk `d55b3e652d45e4048967beffd58c4bd514733ae5`. Matriks di bawah didasarkan pada kode dan diff migrasi terhadap tag lokal. Versi dan status migrasi proyek hosted belum diperiksa.

## Kontrak dan jalur aktual

`main.dart` memvalidasi konfigurasi build `supabase` dan publishable key. `SupabaseAuthProvider.repositoryFor` mengikat user, session ID dan token per permintaan. Logout atau pergantian sesi menutup repository lama. `JobTrailApp` memasang store pada sesi terautentikasi. `JobTrailStore` memuat snapshot akun sebagai satu sumber untuk AppShell dan menjalankan mutasi melalui `SupabaseJobTrailRepository`. Setelah receipt, store membaca ulang sebelum UI mengandalkan data baru. Write yang hasilnya tidak pasti tetap memakai mekanisme review/replay yang ada.

Pembanding backend adalah tiga migrasi yang sudah ada di tag v1.2.0. `20261126000100` memperkenalkan revisi agenda/dokumen. Tanpa marker `entity_revision_version: 1` dan record revision yang valid, Edit/Hapus tetap digate. Tiga migrasi 7 Desember menambah PDF privat, RPC PDF client dan identitas perusahaan. Alur inti Batch 08 tidak memerlukan ketiganya. [Kontrak RPC](../../docs/BACKEND_CONTRACT.md) · [Kontrak revisi](../../docs/ENTITY_REVISION_CONTRACT.md)

| Layar | Alur dan kompatibilitas | Batch 09 |
| --- | --- | --- |
| Beranda | Membaca `jobtrail_load_snapshot` melalui store. Target mingguan, riwayat aktivitas, agenda dan lamaran terbaru berasal dari snapshot akun dan tanggal WIB. | Tambah record sintetis pada minggu berjalan, baca ulang, cocokkan total, status dan target. |
| Board | Membaca lamaran dari snapshot. Pencarian, urutan dan filter lokal. Preview dan Detail membawa ID record. | Buka kembali ID yang sama setelah create dan edit. Uji filter serta konteks kembali. |
| Detail | Membaca record, agenda, tautan dan history dari snapshot. Status dan hapus menggunakan `jobtrail_change_status` dan `jobtrail_delete_application` dengan expected revision. | Uji transisi, satu event, no-op status yang sama, stale revision dan penghapusan. Pastikan dokumen yang dibagikan tidak ikut terhapus. |
| Tambah/Edit | `jobtrail_create_application` / `jobtrail_update_application` memakai payload lama jika marker identitas tidak ada. Nama manual atau hasil directory tetap tersimpan sebagai teks. Tautan dikirim sebagai UUID dan edit membawa revisi. | Uji create, edit nama manual dan hasil directory, reload, amend tautan, safe retry dengan ID yang sama, dan konflik revisi. |
| Jadwal | `jobtrail_save_agenda` dan `jobtrail_delete_agenda`. Agenda terkait dengan ID lamaran dan instant UTC yang ditampilkan WIB. Edit/Hapus koneksi tersedia hanya pada snapshot revisi terkini dengan `JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true`. | Aktifkan flag pada build uji. Uji create/edit/delete, eligibility, stale revision, WIB dan rujukan ke lamaran yang sama. |
| Dokumen | `jobtrail_save_document` / `jobtrail_delete_document` menangani metadata dengan revisi, tanggal dari server dan linked-delete guard. Tautan diubah melalui RPC aplikasi. | Buat/edit metadata, tautkan, pastikan hapus ditolak, lepas tautan, hapus dan verifikasi setelah reload. |
| Statistik | Membaca snapshot dan menghitung distribusi, periode, tren serta konversi dari status/history yang sama. | Bandingkan metrik dengan data sintetis terkonfirmasi setelah perubahan status, create dan delete. Pertahankan state metrik yang belum tersedia. |

## Temuan dan perbaikan

- **Perbandingan Edit setelah write ambigu.** Directory dapat memilih LEI. Backend rilis menerima nama tanpa LEI. Form sebelumnya membandingkan LEI lokal dengan nilai null dari server dan bisa mengarahkan pengguna ke review konflik yang tidak sesuai. Snapshot sekarang mengekspos capability yang sama pada repository dan store. Form mengirim identitas opsional dan mencocokkannya hanya jika backend mendukung. Pencarian dan input manual tetap tersedia. Mencocokkan nilai server tetap bukan receipt.
- **Agenda Edit/Hapus tidak tersedia dengan flag default.** Ini gate rilis yang terdokumentasi. Pertahankan gate dan aktifkan secara eksplisit hanya pada build verifikasi Batch 09. Create memakai jalur lama yang tetap kompatibel.
- **PDF hosted belum terverifikasi.** Flag eksperimental tetap nonaktif dalam alur akademik. Gunakan metadata dan linkage rilis. Tidak ada perubahan PDF, migrasi, UI, email atau infrastruktur.
- **Petunjuk lama menyebut write belum terintegrasi.** README dan checkpoint lama kini menunjuk prioritas Batch 08/09, sementara kontrak dan riwayat lama tetap tersedia.

## Bukti verifikasi Batch 08

Analyzer `flutter --suppress-analytics analyze --no-pub` dijalankan sekali. Exit 1, nol error, nol warning, empat lint tingkat info pada file yang identik dengan HEAD awal:

- `lib/core/theme/theme_preference.dart:10`: `prefer_initializing_formals`.
- `lib/screens/application_form/company_directory_field.dart:226` dan `test/company_directory_test.dart:151`: `prefer_interpolation_to_compose_strings`.
- `test/supabase_document_pdf_repository_test.dart:234`: `curly_braces_in_flow_control_structures`.

`git diff --check` lulus. Tidak ada regresi penuh, login eksternal, akses data produksi, mutasi hosted, atau migrasi. Source review tidak membuktikan persistensi hosted.

## Batch 09 · Langkah berikutnya

1. Dapatkan izin eksplisit untuk target **nonproduksi yang sudah tersedia**, alamat Web yang diizinkan, dua akun sintetis dan cleanup fixture dengan ID tercatat. Gunakan konfigurasi lokal dan publishable key. Jangan masukkan rahasia dalam Git/chat atau mengarahkan QA ke proyek produksi. Jika target dan izin belum tersedia, laporkan verifikasi hosted sebagai BLOCKED.
2. Pada target yang telah disetujui, validasi RPC yang tersedia dan marker snapshot. Jika kontrak tidak cocok, rekam perbedaannya sebelum menulis. Jangan menjalankan migrasi otomatis. Jalankan Chrome lokal dengan konfigurasi tersebut, PDF eksperimental dimatikan, serta flag agenda yang eksplisit.

   ```powershell
   flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define-from-file=<approved-local-config.json> --dart-define=JOBTRAIL_ENABLE_CONNECTED_AGENDA_ACTIONS=true --dart-define=JOBTRAIL_EXPERIMENTAL_CLOUD_PDF=false
   ```

3. Login A. Buat metadata dan lamaran sintetis, tautkan keduanya, edit lamaran, ubah status, dan buat/edit agenda. Cocokkan ID, revisi, history serta metrik Home/Statistik. Reload dan login ulang untuk membedakan data persisten dari state sesi.
4. Login B dan pastikan record A tidak muncul atau dapat dibaca/ditautkan/diubah dengan ID fixture. Kembali ke A, coba satu stale revision dari sesi lain dan cek bahwa data yang lebih baru bertahan. Jalur write yang tidak pasti boleh diperiksa dengan fault injection terkontrol dan pembacaan ulang, tanpa mengulang mutasi yang belum terkonfirmasi.
5. Uji linked-delete guard, lepas tautan, hapus agenda, dokumen dan lamaran uji melalui UI dan verifikasi setelah reload. Catat command, akun sintetis, revision/receipt yang disanitasi dan hasil per layar. Cleanup hanya fixture yang disetujui.

Proposed commit `fix(integration): align V2 with released Supabase persistence contracts`.
