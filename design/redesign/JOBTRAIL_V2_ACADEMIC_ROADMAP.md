# JobTrail V2 · Roadmap akademik

**Keputusan setelah demo 7 Desember 2026.** Ichsan Ramadhan memprioritaskan fungsi dan integrasi sesuai arahan Mas Arya. CRUD harus persisten, dapat dibaca ulang, dan terisolasi per akun. Autentikasi yang ada tetap digunakan. Email tambahan opsional. Revisi UI hanya dikerjakan bila menghambat penggunaan inti.

| Urutan | Lingkup | Bukti keluar |
| --- | --- | --- |
| Batch 08 | Cocokkan Flutter V2 dengan kontrak Supabase v1.2.0, perbaiki hambatan minimum, jalankan analyzer. | Matriks tujuh layar, diff kecil dan rencana uji. |
| Batch 09 | Verifikasi CRUD nyata pada target uji yang sudah ada dan diotorisasi, dengan kontrak rilis serta dua akun sintetis. | Receipt, ID/revisi, baca ulang setelah login dan reload, isolasi akun, fixture cleanup. |
| Setelah Batch 09 | Perbaiki hanya cacat yang menghalangi demo akademik. Rekam bukti siap demo dan koordinasikan keputusan berikutnya dengan integrator. | Skenario demo berulang dan daftar keterbatasan yang jujur. |

PDF hosted, infrastruktur email baru, sandbox baru, migrasi tambahan, paritas visual menyeluruh dan audit independen ditunda. Mode demo dan PDF lokal tetap berguna untuk demonstrasi lokal. Basis rilis v1.2.0, branch produksi, proyek Supabase produksi dan backup pemulihan dilindungi. [Checkpoint Batch 08](FLUTTER_BATCH_08_CHECKPOINT.md) · [Kontrak backend](../../docs/BACKEND_CONTRACT.md)
