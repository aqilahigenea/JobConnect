-- =============================================================
-- JobConnect – Data Awal (Seed)
-- Jalankan SETELAH schema.sql berhasil dieksekusi.
--
-- IDEMPOTENT: Semua INSERT memakai INSERT IGNORE sehingga aman
-- dijalankan ulang. Jika ingin reset penuh, jalankan:
--   node setup.js --reset
-- atau DROP DATABASE jobconnect; lalu jalankan setup ulang.
--
-- KOORDINAT: Semua koordinat perlu diverifikasi di
--   https://www.openstreetmap.org/
-- Pusat kota Padang ≈ (-0.9471, 100.4172)
-- =============================================================

-- USE jobconnect dijalankan oleh setup.js sebelum seed ini.

-- =============================================================
-- job_types: Jenis pekerjaan
-- =============================================================
INSERT IGNORE INTO job_types (id, nama) VALUES
  (1, 'Part-time'),
  (2, 'Magang'),
  (3, 'Freelance');

-- =============================================================
-- fields: Bidang pekerjaan
-- =============================================================
-- Nama bidang HARUS sama persis dengan pilihan bidang minat di aplikasi Flutter
-- (preferensi_form_screen.dart). Preferensi disimpan lewat nama ini.
INSERT IGNORE INTO fields (id, nama) VALUES
  (1, 'IT & Software Development'),
  (2, 'UI/UX & Desain Grafis'),
  (3, 'F&B & Barista'),
  (4, 'Administrasi & Data Entry'),
  (5, 'Tutor & Pendidikan'),
  (6, 'Retail'),
  (7, 'Digital Marketing & Sosmed'),
  (8, 'Content Creator & Video'),
  (9, 'Keuangan & Akuntansi'),
  (10, 'Operasional & Logistik');

-- =============================================================
-- jobs: 8 lowongan fiktif di sekitar Padang
--
-- Semua nama usaha adalah FIKTIF – bukan merek nyata.
-- Koordinat perlu diverifikasi di OpenStreetMap.
--
-- Distribusi deadline (relatif dari waktu seed dijalankan):
--   Job 1  → deadline NOW() + 20 jam  (< 24 jam, untuk demo pengingat)
--   Job 2  → deadline NOW() + 22 jam  (< 24 jam, untuk demo pengingat)
--   Job 3  → deadline NOW() - 2 hari  (sudah DITUTUP)
--   Job 4  → deadline NOW() + 3 hari
--   Job 5  → deadline NOW() + 5 hari
--   Job 6  → deadline NOW() + 7 hari
--   Job 7  → deadline NOW() + 10 hari
--   Job 8  → deadline NOW() + 14 hari
-- =============================================================
INSERT IGNORE INTO jobs
  (id, judul, nama_pemberi_kerja, deskripsi, syarat, kompensasi,
   job_type_id, field_id, logo_url, alamat,
   latitude, longitude, kontak,
   published_at, deadline_at, status)
VALUES

-- [1] DEADLINE < 24 JAM — demo pengingat deadline
(1,
 'Asisten Kasir Part-time',
 'Toko Kelontong Sejahtera Bersama',
 'Membantu kasir utama melayani transaksi pembayaran pelanggan, merapikan rak, dan mencatat stok harian di toko kelontong area Padang Selatan.',
 'Mahasiswa aktif semester 2 ke atas. Jujur dan teliti. Bisa mengoperasikan kasir sederhana. Bersedia bekerja 4 jam/hari (pagi atau sore).',
 'Rp 700.000/bulan + bonus kehadiran',
 1, 6,  -- Part-time, Retail
 NULL,
 'Jl. Nipah No. 15, Padang Selatan, Kota Padang',
 -0.9612000, 100.3741000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0812-9900-1122',
 NOW() - INTERVAL 2 DAY,
 NOW() + INTERVAL 20 HOUR,
 'dibuka'),

-- [2] DEADLINE < 24 JAM — demo pengingat deadline
(2,
 'Desainer Konten Media Sosial',
 'Warung Kopi Minang Digital',
 'Membuat konten visual (feed Instagram, story, poster promo) untuk warung kopi lokal dengan konsep modern-Minang. Kerja remote, deadline mingguan.',
 'Mahasiswa jurusan Desain, Komunikasi, atau bidang terkait. Menguasai Canva atau Adobe Illustrator. Punya portofolio (boleh dari tugas kuliah). Responsif dan kreatif.',
 'Rp 150.000/konten (estimasi 6–8 konten/bulan)',
 3, 2,  -- Freelance, Desain
 NULL,
 'Remote – berbasis di Padang Utara, Kota Padang',
 -0.9280000, 100.3620000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0813-7788-9900',
 NOW() - INTERVAL 1 DAY,
 NOW() + INTERVAL 22 HOUR,
 'dibuka'),

-- [3] STATUS DITUTUP — lowongan yang sudah berakhir
(3,
 'Staf Administrasi Magang',
 'CV Berkah Mandiri Usaha',
 'Membantu pengarsipan dokumen, input data, dan pengelolaan surat menyurat di kantor kontraktor kecil. Cocok untuk mahasiswa jurusan Administrasi atau Manajemen.',
 'Mahasiswa semester 4 ke atas jurusan Administrasi/Manajemen/Bisnis. Bisa MS Office (Word, Excel). Rapi dan teliti.',
 'Uang saku Rp 500.000/bulan + sertifikat magang',
 2, 4,  -- Magang, Administrasi
 NULL,
 'Jl. Imam Bonjol No. 88, Padang Barat, Kota Padang',
 -0.9490000, 100.3590000,  -- ⚠️ Verifikasi di OpenStreetMap
 'Email: hrd@cvberkahmandirifiktif.id',
 NOW() - INTERVAL 20 DAY,
 NOW() - INTERVAL 2 DAY,
 'ditutup'),  -- ← Sudah ditutup

-- [4] Deadline 3 hari lagi
(4,
 'Asisten Pengajar Pemrograman Web',
 'Bimbel Teknologi Andalas Muda',
 'Mengajar dasar-dasar HTML, CSS, dan JavaScript kepada siswa SMA/SMK di bimbingan belajar. Jadwal fleksibel 2–3 kali seminggu, durasi 90 menit per sesi.',
 'Mahasiswa jurusan IT/Informatika/Ilmu Komputer semester 4 ke atas. Memahami HTML, CSS, JavaScript dasar. Sabar dan komunikatif. Diutamakan yang pernah mengajar/tutor.',
 'Rp 60.000/sesi',
 1, 5,  -- Part-time, Pendidikan
 NULL,
 'Jl. Gajah Mada No. 22, Padang Timur, Kota Padang',
 -0.9430000, 100.3860000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0821-5544-3322',
 NOW() - INTERVAL 3 DAY,
 NOW() + INTERVAL 3 DAY,
 'dibuka'),

-- [5] Deadline 5 hari lagi
(5,
 'Barista Part-time Akhir Pekan',
 'Kafe Sudut Pandang Padang',
 'Menyeduh kopi manual dan espresso, melayani pelanggan, serta menjaga kebersihan area kafe. Hanya Sabtu dan Minggu, cocok untuk mahasiswa yang sibuk kuliah di hari biasa.',
 'Minimal lulusan SMA/sederajat (mahasiswa diutamakan). Mau belajar membuat kopi (pelatihan disediakan). Ramah, cekatan, dan tahan berdiri lama.',
 'Rp 85.000/hari + makan siang',
 1, 3,  -- Part-time, F&B
 NULL,
 'Jl. Damar No. 5, Padang Barat, Kota Padang',
 -0.9510000, 100.3680000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0812-3344-5566',
 NOW() - INTERVAL 2 DAY,
 NOW() + INTERVAL 5 DAY,
 'dibuka'),

-- [6] Deadline 7 hari lagi
(6,
 'Junior Web Developer Magang',
 'Startup Lokal Ranah Digital',
 'Membantu pengembangan fitur front-end aplikasi web UMKM lokal menggunakan React.js. Kesempatan mendapat pengalaman nyata di lingkungan startup. Bisa remote/hybrid.',
 'Mahasiswa IT/Informatika semester 5 ke atas. Menguasai HTML, CSS, JavaScript. Nilai plus: React.js atau Vue.js. Mau belajar, inisiatif tinggi, dan paham Git dasar.',
 'Rp 1.000.000/bulan + sertifikat + rekomendasi',
 2, 1,  -- Magang, IT
 NULL,
 'Jl. Proklamasi No. 11, Padang Utara, Kota Padang',
 -0.9340000, 100.3720000,  -- ⚠️ Verifikasi di OpenStreetMap
 'Email: rekrutmen@ranahdigitalfiktif.id',
 NOW() - INTERVAL 1 DAY,
 NOW() + INTERVAL 7 DAY,
 'dibuka'),

-- [7] Deadline 10 hari lagi
(7,
 'Fotografer Produk Freelance',
 'Butik Songket Minangkabau Asri',
 'Memotret produk kain songket dan aksesori tradisional untuk katalog online (Tokopedia/Shopee). Pemotretan dilakukan di toko, bisa disesuaikan jadwal kuliah.',
 'Memiliki kamera DSLR/mirrorless sendiri (minimal crop sensor). Bisa mengedit foto (Lightroom/Photoshop). Punya portofolio foto produk. Mahasiswa seni/desain/komunikasi diutamakan.',
 'Rp 200.000/sesi foto (estimasi 2–3 sesi/bulan)',
 3, 2,  -- Freelance, Desain
 NULL,
 'Jl. M. Yamin No. 34, Padang Selatan, Kota Padang',
 -0.9580000, 100.3800000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0813-2211-4455',
 NOW() - INTERVAL 4 DAY,
 NOW() + INTERVAL 10 DAY,
 'dibuka'),

-- [8] Deadline 14 hari lagi
(8,
 'Staf IT Support Magang',
 'Klinik Sehat Bersama Padang',
 'Membantu tim IT klinik dalam instalasi software, troubleshooting komputer, pengelolaan jaringan LAN sederhana, dan input data sistem rekam medis.',
 'Mahasiswa jurusan IT/Informatika/Teknik Komputer semester 3 ke atas. Memahami dasar jaringan komputer dan sistem operasi Windows. Bertanggung jawab dan bisa diandalkan.',
 'Uang saku Rp 800.000/bulan + sertifikat + pengalaman kerja nyata',
 2, 1,  -- Magang, IT
 NULL,
 'Jl. Khatib Sulaiman No. 77, Padang Utara, Kota Padang',
 -0.9270000, 100.3690000,  -- ⚠️ Verifikasi di OpenStreetMap
 'WA: 0811-6677-8899 (Pak Dedi – HRD)',
 NOW() - INTERVAL 1 DAY,
 NOW() + INTERVAL 14 DAY,
 'dibuka');
