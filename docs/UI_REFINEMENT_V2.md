# JobTrail Expressive Modern UI Refinement V2

Revisi ini menanggapi masukan pemilik bahwa antarmuka v1.0.0 terlalu datar. Baseline adalah tag `v1.0.0`, commit `01e9cd7e3033325fc06f2d3f468abe7eb7de6b20`, dengan tree `79a8982758196ee61c8d6dfccbed0c96ee65e0da`. Tree `develop` di `2ae46860b0bb22330bbcf83436c1c8437263999c` identik. Bukti revisi pertama tersedia pada [catatan Unslop JobTrail](UI_REFINEMENT.md).

## Eksplorasi

Tiga prototipe lokal dirender dengan Chromium di 393 × 852 dan 1280 × 900. Setiap konsep menampilkan Beranda, Board, Statistik, dan navigasi. Prototipe memakai data sintetis dan font lokal.

| Konsep | Komposisi | Hasil tinjauan |
| --- | --- | --- |
| A · Premium Productivity | Permukaan putih, aksen garis indigo, ringkasan Board di sisi daftar pada desktop, statistik tersusun vertikal | Daftar dan kontrol mudah dipindai. Penekanan visual pada Home masih terlalu tipis untuk masukan pemilik. |
| B · Expressive Modern | Header berwarna, hero lebar, kartu Board dua kolom pada desktop, bar navigasi gelap | Identitas kuat. Header, hero, dan navigasi bersaing untuk perhatian. Grid Board mengurangi ruang untuk metadata dan memperbesar perubahan layout. |
| C · Balanced Signature JobTrail | Hero indigo dan meter mint, agenda beraksen biru, pipeline lavender di atas daftar, distribusi dan tren berdampingan di desktop | Terpilih. Hierarki utama tetap terbaca pada mobile dan desktop. Aksen memandu pengguna ke target, status, dan periode dengan risiko perubahan navigasi yang rendah. |

Konsep C diterapkan dalam widget Flutter yang sudah ada. Hero memakai gradasi tanpa motif lingkaran prototipe. Baris Board dan Detail menggunakan inisial perusahaan, yang diturunkan dari nama tercatat. Ikon navigasi Flutter dan logomark resmi dipertahankan.

## Token dan komponen

| Peran | Nilai |
| --- | --- |
| Deep Ink, teks sekunder, metadata | `#181A35`, `#545D73`, `#616A80` |
| Indigo, indigo gelap, lavender | `#4E46D8`, `#3B32AA`, `#ECE9FF` |
| Kanvas, permukaan, isian kontrol | `#F6F7FB`, `#FFFFFF`, `#FAFAFD` |
| Garis permukaan, batas kontrol | `#E2E5F0`, `#8188A0` |
| Hero, teks pendukung, isian meter | `#272066` → `#4A3DC2`, `#EDE8FF`, `#A4F4CD` |
| Aksen agenda | `#EEF6FC` |

Judul memakai Poppins 26/34, judul bagian Plus Jakarta Sans 17/24, isi 14/21, serta label dan metadata 12/18. Angka display memakai Poppins 30–38 dengan permintaan karakter angka tabular. Jarak utama 8, 12, 16, 24, dan 32 logical px. Radius kontrol 12, panel 18, status 8, hero dan sheet 24. Warna status, label status, logomark, dan urutan lima tujuan mengikuti desain JobTrail yang sudah dirilis.

## Penerapan per layar

- **Beranda** memberi target fokus utama di samping agenda pada desktop. Angka target, persentase, streak, ringkasan, dan daftar terkini tetap membaca store. Ikon profil dan notifikasi tetap di header.
- **Board** menampilkan ringkasan pipeline dalam satu panel dan mengelompokkan baris lamaran dengan pemisah. Nama perusahaan dan posisi didahulukan, dengan inisial, status, lokasi, dan tanggal sebagai konteks.
- **Detail** mengelompokkan identitas, status, dan metadata pada satu panel lavender. Riwayat mempertahankan tata letak ringkas. Agenda dan dokumen tertaut tetap mengikuti entitas yang dipilih.
- **Tambah dan Edit** memakai penanda judul bagian, header lavender, dan isian kontrol bertonal. Pesan validasi, konfirmasi draft, dan footer tetap memakai jalur yang sama.
- **Jadwal** menampilkan tanggal terpilih dengan indigo gelap, batas untuk hari ini, serta baris dengan waktu WIB dan aksen tipe agenda. Agenda lampau memakai warna netral.
- **Dokumen** membedakan kategori lewat ikon, menempatkan judul di atas nama file, dan menyorot identitas pada pratinjau metadata. Keterangan lampiran tetap tersedia.
- **Statistik** menempatkan angka ringkasan di atas distribusi dan tren, dengan palet status semantik serta batang yang mengikuti nilai sumber. Nilai nol tetap berada pada garis dasar.
- **Autentikasi** menggunakan header merek lavender, kontrol bertonal, dan pemisah menuju Google. Splash dan penanganan callback tetap memakai implementasi rilis.
- **Navigasi dan overlay** memakai isi lavender untuk tab aktif dan garis fokus terpisah. Tema menyelaraskan bentuk menu, dialog, sheet, serta permukaan state kosong.

## Aksesibilitas dan QA

Kontras teks putih terhadap ujung terang gradasi adalah 7,67:1, teks lavender 6,42:1, dan label angka mint 5,99:1. Teks sekunder di kanvas 6,15:1. Batas input pada permukaan isian 3,38:1. Teks tab aktif terhadap lavender 7,95:1. Warna distribusi tetap disertai label, angka, dan persentase. Ringkasan Statistik menyesuaikan jumlah kolom dengan lebar kata pada ukuran teks aktif. Pada layar sempit dengan teks 150%, total memenuhi baris pertama dan dua metrik berikutnya memiliki ruang untuk membungkus antarkata. Tujuan aktif, batas fokus, serta teks yang diperbesar dapat diperiksa secara terpisah. Angka mingguan tetap memiliki satu nilai semantik, termasuk streak dan persentase.

Bukti lokal ada di `.build/ui-expressive-v2-evidence/`. Buka `concept-gallery.html` untuk eksplorasi dan `before-after.html` untuk pasangan dari fixture Flutter yang sama. Catatan verifikasi rilis dan log perintah tersedia di direktori bukti. Native Android, pembaca layar manual, dan alur autentikasi langsung memerlukan perangkat atau sesi yang sesuai. Data demo di tangkapan adalah sintetis.

Palet dan komposisi V2 menyimpang secara sengaja dari GSM akademik dan frame awal. Beranda mengangkat target mingguan, Board mengelompokkan daftar dengan pipeline, dan Statistik membagi distribusi dan tren pada desktop. Figma dan laporan bersama tetap menjadi arsip desain akademik.

Metode audit, penetapan arah, dan iterasi diadaptasi dari **Unslop** karya **Damir Sokolovsky (@heydamir)**, berlisensi **CC BY 4.0**. [Unslop](https://github.com/heydamir/unslop) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
