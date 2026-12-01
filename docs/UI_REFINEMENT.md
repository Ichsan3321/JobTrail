# Revisi visual JobTrail

Baseline rilis adalah `8b06812fbe08f26d33664af417f5f6a024f6705e` pada `develop`. Revisi ini memakai Flutter dan kontrak presentasi yang disetujui untuk layar autentikasi, S01–S07, navigasi, dialog, dan bottom sheet. Commit baseline tetap menjadi rujukan bukti implementasi awal dan kontribusi tiap PIC. [Baseline rilis](https://github.com/Ichsan3321/JobTrail/commit/8b06812fbe08f26d33664af417f5f6a024f6705e) · [GSM awal](GSM.md) · [Arsitektur awal](ARCHITECTURE.md)

## Keputusan desain

- Home menempatkan agenda berikutnya di atas target dan ringkasan. Target memakai angka dan meter datar. Nama hari pada detail target tampil utuh dengan label tanggal lengkap bagi pembaca layar.
- Board menjadikan perusahaan, posisi, dan status sebagai isi utama. Ringkasan pipeline menggunakan satu baris angka dan bar tipis. Filter status terlihat tanpa menggulir mendatar.
- Detail memakai panel beraksen hanya untuk agenda terkait. Riwayat dan catatan mengikuti tinggi isi. Form tambah dan edit memakai bagian berjudul dan pemisah dengan aksi tetap dapat dijangkau saat keyboard terbuka.
- Jadwal menekankan kolom waktu WIB dan membedakan daftar pada minggu yang dipilih dari ringkasan tujuh hari yang dihitung dari hari ini. Dokumen menampilkan judul, versi, dan tanggal metadata. Pratinjau tetap menjelaskan bahwa file belum diunggah.
- Statistik memakai ringkasan datar, distribusi berangka, dan tren dengan garis dasar bersama. Angka nol tampil tanpa batang terisi. Periode, definisi metrik, dan catatan keterbatasan respons tetap tersedia.
- Autentikasi memakai judul langsung, jarak vertikal lebih ringkas, dan aksi Google sekunder. JobTrail mempertahankan tanda resmi dan storyboard splash V2.

## Token dan komponen

Poppins 24/32 bobot 600 dipakai untuk judul. Plus Jakarta Sans 16/24 untuk bagian, 14/21 untuk isi, dan 12/18 untuk label serta metadata. Metrik menggunakan angka tabular. Permukaan menggunakan putih dan `#F7F7FC`. Teks utama `#1E2A4A`, sekunder `#5A6380`, dan redup `#686F84`. Aksi primer `#5B5BF0`, tautan serta fokus `#4343C9`, dan pilihan `#EEEEFF`. Garis `#E4E4F0` memisahkan isi dan `#828AA1` menandai batas kontrol yang memerlukan kontras lebih kuat. Nama dan warna semantik status tetap mengikuti GSM awal.

Jarak utama 8, 12, 16, 24, dan 32 logical px. Radius kontrol 10, panel 14, label status 8, dan sheet 20. Navigasi mempertahankan lima tujuan dalam urutan asal. Kontrol beralih ke dua baris jika ukuran teks membuat label melebihi lebar satu baris. Kanvas desktop dibatasi 1.040 px, Auth 440 px, Detail dan Form 720 px, sheet 560 px, dan dialog 480 px. Home dan Statistik memakai dua kolom ketika kanvas mencapai lebar yang sesuai.

## Bukti sebelum dan sesudah

Setiap pasangan menampilkan baseline di kiri dan revisi di kanan. Keduanya memakai fixture offline, ukuran viewport yang sama, dan preferensi pengurangan gerakan. Akun demo visual memuat data sintetis.

- [Masuk dengan aksi Google ditampilkan](qa/ui-refinement/mobile-auth.png)
- [Beranda dengan agenda di bagian atas](qa/ui-refinement/mobile-home.png)
- [Detail target mingguan dengan label hari utuh](qa/ui-refinement/mobile-weekly-goal.png)
- [Board dengan seluruh filter status terlihat](qa/ui-refinement/mobile-board.png)
- [Statistik desktop dengan distribusi dan tren](qa/ui-refinement/desktop-statistics.png)
- [Navigasi pada pembesaran teks 150%](qa/ui-refinement/large-text-navigation.png)

## Pemolesan visual akhir

Tindak lanjut tinjauan PR #38 berangkat dari kandidat `ae7c97080eda4a86d89aff70094e9c3ab64bdd3a`. Lima tujuan utama memakai tata letak judul, keterangan, tanda merek, dan aksi yang sama. Beranda tetap memakai avatar untuk menu akun. Metadata lamaran memakai warna teks sekunder yang lebih kuat agar lokasi dan tanggal mudah dipindai.

Board memakai dua baris filter pada lebar ponsel standar. Pada 320 px, jumlah ditampilkan di bawah label agar nama status tetap utuh. Statistik memakai dua baris periode yang seimbang dan menjaga tiga metrik dalam satu baris bila area dan ukuran teks mencukupi. Nilai total diberi penekanan indigo. Navigasi membedakan tujuan aktif dengan garis di atas ikon dan fokus dengan garis bawah pada label.

Pasangan berikut menggunakan fixture offline yang sama pada kandidat awal dan hasil pemolesan.

- [Filter Board pada 320 px](qa/ui-refinement/polish-board-320.png)
- [Periode dan ringkasan Statistik pada 320 px](qa/ui-refinement/polish-statistics-320.png)
- [Statistik dan navigasi pada pembesaran teks 150%](qa/ui-refinement/polish-statistics-150.png)

[Cuplikan desktop](qa/ui-refinement/polish-desktop-focus.png) menampilkan fokus keyboard di Statistik saat Dokumen aktif.

## Catatan akademik

Catatan Jadwal Week 11 pada baseline berbunyi “Rancangan Week 11: pengingat ditampilkan sebagai rencana. Notifikasi push dan sinkronisasi kalender direncanakan pada tahap implementasi.” Catatan berpindah dari layar Jadwal ke riwayat revisi ini. Pengingat, notifikasi push, dan sinkronisasi kalender masih berupa rencana desain. [Sumber baseline Jadwal](https://github.com/Ichsan3321/JobTrail/blob/8b06812fbe08f26d33664af417f5f6a024f6705e/lib/screens/schedule/schedule_screen.dart#L1104)

Sebelum pengumpulan akademik, sinkronkan frame yang disetujui dan perbarui gambar serta caption pada laporan. Perubahan yang perlu dicatat meliputi urutan Home, ringkasan Board, panel Detail, bagian Form, kalender dan isi Jadwal, metadata Dokumen, hierarki Statistik, judul Auth, serta contoh desktop dan state overlay. Pertahankan screenshot lama sebagai bukti baseline.

Perbedaan yang sudah ada pada baseline perlu disebutkan terpisah dalam laporan. Implementasi S04 mewajibkan lokasi. Implementasi S06 menangani metadata CV dan portofolio. Frame S06 menggambarkan kuota berkas dan kategori transkrip. Frame S05 menampilkan pengingat dalam rancangan. [Figma JobTrail](https://www.figma.com/design/292w6TVRmn1YCYbVXuRNp5/JobTrail?node-id=1-3)

## Atribusi

Metode audit, penetapan arah, dan tahapan revisi diadaptasi dari **Unslop** oleh **Damir Sokolovsky (@heydamir)**, berlisensi **CC BY 4.0**. Adaptasi menggunakan widget Flutter, aset dan fixture JobTrail, serta pengujian browser dan widget yang sudah ada. [Unslop](https://github.com/heydamir/unslop) · [Lisensi CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
