-- =============================================================
-- JobConnect – Skrip Verifikasi Database
-- Jalankan setelah schema.sql dan seed.sql berhasil dieksekusi.
-- Gunakan di editor SQL TiDB Cloud atau MySQL Workbench.
-- =============================================================

USE jobconnect;

-- -------------------------------------------------------------
-- [1] Jumlah baris per tabel
--     Pastikan seed berhasil: job_types=3, fields=6, jobs=8
-- -------------------------------------------------------------
SELECT 'users'             AS tabel, COUNT(*) AS jumlah_baris FROM users
UNION ALL
SELECT 'job_types'         AS tabel, COUNT(*) AS jumlah_baris FROM job_types
UNION ALL
SELECT 'fields'            AS tabel, COUNT(*) AS jumlah_baris FROM fields
UNION ALL
SELECT 'jobs'              AS tabel, COUNT(*) AS jumlah_baris FROM jobs
UNION ALL
SELECT 'viewed_jobs'       AS tabel, COUNT(*) AS jumlah_baris FROM viewed_jobs
UNION ALL
SELECT 'applications'      AS tabel, COUNT(*) AS jumlah_baris FROM applications
UNION ALL
SELECT 'preferences'       AS tabel, COUNT(*) AS jumlah_baris FROM preferences
UNION ALL
SELECT 'preference_types'  AS tabel, COUNT(*) AS jumlah_baris FROM preference_types
UNION ALL
SELECT 'preference_fields' AS tabel, COUNT(*) AS jumlah_baris FROM preference_fields
UNION ALL
SELECT 'notifications'     AS tabel, COUNT(*) AS jumlah_baris FROM notifications;

-- -------------------------------------------------------------
-- [2] Lowongan dengan deadline < 24 jam dari sekarang
--     Minimal harus ada 2 baris (job id=1 dan id=2)
--     Ini dipakai untuk demo fitur pengingat deadline
-- -------------------------------------------------------------
SELECT
  id,
  judul,
  nama_pemberi_kerja,
  status,
  deadline_at,
  TIMESTAMPDIFF(HOUR, NOW(), deadline_at) AS sisa_jam
FROM jobs
WHERE deadline_at > NOW()
  AND deadline_at < NOW() + INTERVAL 24 HOUR
ORDER BY deadline_at ASC;

-- -------------------------------------------------------------
-- [3] Lowongan yang sudah ditutup
--     Harus ada 1 baris (job id=3) atau lebih
-- -------------------------------------------------------------
SELECT id, judul, status, deadline_at
FROM jobs
WHERE status = 'ditutup';

-- -------------------------------------------------------------
-- [4] JOIN lowongan + jenis pekerjaan + bidang
--     Periksa relasi FK berjalan benar
-- -------------------------------------------------------------
SELECT
  j.id,
  j.judul,
  j.nama_pemberi_kerja,
  jt.nama  AS jenis_pekerjaan,
  f.nama   AS bidang,
  j.kompensasi,
  j.status,
  j.deadline_at
FROM jobs j
JOIN job_types jt ON j.job_type_id = jt.id
JOIN fields    f  ON j.field_id    = f.id
ORDER BY j.published_at DESC;

-- -------------------------------------------------------------
-- [5] Cek UNIQUE constraint: viewed_jobs
--     Insert duplikat HARUS gagal (error 1062 Duplicate entry)
--     Jalankan baris ini HANYA jika ada user dan job di database.
--     Contoh (uncomment dan ganti id sesuai data nyata):
-- -------------------------------------------------------------
-- INSERT INTO viewed_jobs (user_id, job_id) VALUES (1, 1);  -- baris pertama OK
-- INSERT INTO viewed_jobs (user_id, job_id) VALUES (1, 1);  -- baris kedua HARUS error

-- -------------------------------------------------------------
-- [6] Cek UNIQUE constraint: applications
--     Sama seperti viewed_jobs, uncomment setelah ada user nyata
-- -------------------------------------------------------------
-- INSERT INTO applications (user_id, job_id, cv_filename, cv_mime, cv_size, cv_data)
--   VALUES (1, 1, 'cv_test.pdf', 'application/pdf', 100, 'dummy');  -- OK
-- INSERT INTO applications (user_id, job_id, cv_filename, cv_mime, cv_size, cv_data)
--   VALUES (1, 1, 'cv_test2.pdf', 'application/pdf', 100, 'dummy'); -- HARUS error

-- -------------------------------------------------------------
-- [7] Cek UNIQUE constraint: notifications (deduplikasi)
--     Contoh: notifikasi deadline yang sama tidak boleh ganda
-- -------------------------------------------------------------
-- INSERT INTO notifications (user_id, kind, target_id, dedupe_key, judul, pesan)
--   VALUES (1, 'deadline', 1, '24h', 'Deadline Besok!', 'Lowongan X deadline besok');  -- OK
-- INSERT INTO notifications (user_id, kind, target_id, dedupe_key, judul, pesan)
--   VALUES (1, 'deadline', 1, '24h', 'Deadline Besok!', 'Lowongan X deadline besok');  -- HARUS error

-- -------------------------------------------------------------
-- [8] Distribusi lowongan per jenis dan per bidang
--     Periksa apakah seed mencakup berbagai kombinasi
-- -------------------------------------------------------------
SELECT
  jt.nama  AS jenis_pekerjaan,
  f.nama   AS bidang,
  COUNT(*) AS jumlah_lowongan
FROM jobs j
JOIN job_types jt ON j.job_type_id = jt.id
JOIN fields    f  ON j.field_id    = f.id
GROUP BY jt.nama, f.nama
ORDER BY jt.nama, f.nama;

-- -------------------------------------------------------------
-- [9] Periksa koordinat GPS ada dalam rentang Padang
--     Padang: latitude -1.15 s.d. -0.75, longitude 100.25 s.d. 100.55
-- -------------------------------------------------------------
SELECT
  id, judul,
  latitude, longitude,
  CASE
    WHEN latitude BETWEEN -1.15 AND -0.75
     AND longitude BETWEEN 100.25 AND 100.55
    THEN '✓ Dalam area Padang'
    ELSE '✗ Di luar area Padang – periksa koordinat!'
  END AS validasi_koordinat
FROM jobs
ORDER BY id;

-- -------------------------------------------------------------
-- [10] Ringkasan status lowongan
-- -------------------------------------------------------------
SELECT
  status,
  COUNT(*) AS jumlah
FROM jobs
GROUP BY status;
