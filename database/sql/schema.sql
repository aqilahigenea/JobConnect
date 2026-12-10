-- =============================================================
-- JobConnect – Skema Database
-- Database: jobconnect
-- Engine  : InnoDB, utf8mb4
-- Kompatibel dengan TiDB Cloud (MySQL 8.x) dan MySQL lokal
--
-- CATATAN: Trigger, Stored Procedure, dan EVENT SCHEDULER
-- sengaja TIDAK dipakai agar kompatibel dengan TiDB Cloud.
-- Semua logika bisnis ada di kode server (Express).
-- =============================================================

-- CREATE DATABASE dan USE dijalankan oleh setup.js, bukan di sini.
-- Ini supaya TiDB Cloud dan MySQL lokal sama-sama bisa dipakai
-- tanpa masalah urutan eksekusi multi-statement.

-- =============================================================
-- 1. users
--    Menyimpan akun mahasiswa. Password harus sudah di-hash
--    dengan bcrypt sebelum disimpan ke sini.
-- =============================================================
CREATE TABLE IF NOT EXISTS users (
  id            BIGINT       NOT NULL AUTO_INCREMENT,
  email         VARCHAR(255) NOT NULL COMMENT 'Email institusi kampus (unik)',
  password_hash VARCHAR(255) NOT NULL COMMENT 'Hash bcrypt, JANGAN simpan password asli',
  nama          VARCHAR(150) NOT NULL,
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Akun mahasiswa pengguna aplikasi JobConnect';

-- =============================================================
-- 2. job_types
--    Kategori jenis pekerjaan: Part-time, Magang, Freelance
-- =============================================================
CREATE TABLE IF NOT EXISTS job_types (
  id         BIGINT       NOT NULL AUTO_INCREMENT,
  nama       VARCHAR(50)  NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  UNIQUE KEY uq_job_types_nama (nama)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Jenis pekerjaan (Part-time, Magang, Freelance)';

-- =============================================================
-- 3. fields
--    Bidang/kategori pekerjaan: IT, Desain, F&B, dsb.
-- =============================================================
CREATE TABLE IF NOT EXISTS fields (
  id         BIGINT       NOT NULL AUTO_INCREMENT,
  nama       VARCHAR(50)  NOT NULL,
  created_at DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  UNIQUE KEY uq_fields_nama (nama)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Bidang/kategori pekerjaan (IT, Desain, F&B, dll.)';

-- =============================================================
-- 4. jobs
--    Lowongan pekerjaan dari employer (diisi via mock API).
--    - logo_url boleh NULL jika employer tidak punya logo.
--    - latitude/longitude untuk fitur "di sekitar kampus".
--    - JANGAN andalkan urutan id untuk deteksi "lowongan baru"
--      karena AUTO_INCREMENT TiDB tidak dijamin berurutan global.
--      Gunakan kolom published_at untuk deteksi lowongan baru.
-- =============================================================
CREATE TABLE IF NOT EXISTS jobs (
  id                 BIGINT          NOT NULL AUTO_INCREMENT,
  judul              VARCHAR(200)    NOT NULL,
  nama_pemberi_kerja VARCHAR(150)    NOT NULL COMMENT 'Nama employer, hanya teks biasa',
  deskripsi          TEXT            NOT NULL,
  syarat             TEXT            NOT NULL COMMENT 'Persyaratan pelamar',
  kompensasi         VARCHAR(100)    NOT NULL COMMENT 'Contoh: Rp 1.500.000/bulan atau Nego',
  job_type_id        BIGINT          NOT NULL,
  field_id           BIGINT          NOT NULL,
  logo_url           VARCHAR(500)    NULL     COMMENT 'URL logo employer, boleh NULL',
  alamat             VARCHAR(300)    NOT NULL,
  latitude           DECIMAL(10, 7)  NOT NULL COMMENT 'Koordinat GPS – verifikasi di OpenStreetMap',
  longitude          DECIMAL(10, 7)  NOT NULL COMMENT 'Koordinat GPS – verifikasi di OpenStreetMap',
  kontak             VARCHAR(150)    NOT NULL COMMENT 'WhatsApp, email, atau nomor telepon',
  published_at       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP
                       COMMENT 'Pakai kolom ini (bukan id) untuk deteksi lowongan baru',
  deadline_at        DATETIME        NOT NULL,
  status             ENUM('dibuka','ditutup') NOT NULL DEFAULT 'dibuka',
  created_at         DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  -- Index untuk query umum: filter status, sort tanggal
  KEY idx_jobs_published_at  (published_at),
  KEY idx_jobs_deadline_at   (deadline_at),
  KEY idx_jobs_status        (status),
  -- Index gabungan untuk filter lowongan aktif terbaru
  KEY idx_jobs_status_published (status, published_at),

  CONSTRAINT fk_jobs_job_type FOREIGN KEY (job_type_id)
    REFERENCES job_types (id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT fk_jobs_field    FOREIGN KEY (field_id)
    REFERENCES fields (id)    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Lowongan pekerjaan part-time/magang/freelance di sekitar Padang';

-- =============================================================
-- 5. viewed_jobs
--    Riwayat lowongan yang pernah dilihat detailnya oleh user.
--    Dipakai untuk fitur pengingat deadline.
--    UNIQUE(user_id, job_id) → satu user, satu lowongan, satu baris.
-- =============================================================
CREATE TABLE IF NOT EXISTS viewed_jobs (
  id         BIGINT   NOT NULL AUTO_INCREMENT,
  user_id    BIGINT   NOT NULL,
  job_id     BIGINT   NOT NULL,
  viewed_at  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
               COMMENT 'Waktu terakhir user melihat detail lowongan ini',
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  UNIQUE KEY uq_viewed_jobs_user_job (user_id, job_id),
  KEY idx_viewed_jobs_job_id (job_id),

  CONSTRAINT fk_viewed_jobs_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_viewed_jobs_job  FOREIGN KEY (job_id)
    REFERENCES jobs  (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Riwayat lowongan yang dilihat user (untuk pengingat deadline)';

-- =============================================================
-- 6. applications
--    Lamaran yang dikirim user ke lowongan tertentu.
--    - cv_data MEDIUMBLOB mendukung file sampai 16 MB
--      (batas upload CV kita 2 MB, jadi MEDIUMBLOB lebih dari cukup).
--    - UNIQUE(user_id, job_id) → satu lowongan hanya bisa dilamar
--      sekali per user.
--    - status_updated_at diisi/diupdate oleh kode server saat
--      status lamaran berubah.
-- =============================================================
CREATE TABLE IF NOT EXISTS applications (
  id                BIGINT       NOT NULL AUTO_INCREMENT,
  user_id           BIGINT       NOT NULL,
  job_id            BIGINT       NOT NULL,
  status            ENUM('dikirim','diproses','diterima','ditolak')
                      NOT NULL DEFAULT 'dikirim',
  catatan           TEXT         NULL     COMMENT 'Catatan opsional dari user saat melamar',
  nama_pelamar      VARCHAR(150) NULL     COMMENT 'Nama pelamar saat melamar',
  email_pelamar     VARCHAR(255) NULL     COMMENT 'Email pelamar saat melamar',
  no_hp             VARCHAR(30)  NULL     COMMENT 'Nomor HP pelamar',
  -- Data CV disimpan langsung di database
  cv_filename       VARCHAR(255) NOT NULL COMMENT 'Nama file asli CV',
  cv_mime           VARCHAR(100) NOT NULL COMMENT 'MIME type, contoh: application/pdf',
  cv_size           INT          NOT NULL COMMENT 'Ukuran file CV dalam byte (maks 2 MB)',
  dok_tambahan_filename VARCHAR(255) NULL,
  dok_tambahan_mime     VARCHAR(100) NULL,
  dok_tambahan_size     INT          NULL,
  dok_tambahan_data     MEDIUMBLOB   NULL COMMENT 'Dokumen tambahan opsional (PDF, maks 2 MB)',
  cv_data           MEDIUMBLOB   NOT NULL COMMENT 'Isi binary file CV (maks ~16 MB, kita batasi 2 MB di server)',
  created_at        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                      ON UPDATE CURRENT_TIMESTAMP,
  status_updated_at DATETIME     NULL     COMMENT 'Diisi server saat status berubah',

  PRIMARY KEY (id),
  -- Satu user hanya boleh melamar satu lowongan satu kali
  UNIQUE KEY uq_applications_user_job (user_id, job_id),
  KEY idx_applications_status (status),
  KEY idx_applications_job_id (job_id),

  CONSTRAINT fk_applications_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_applications_job  FOREIGN KEY (job_id)
    REFERENCES jobs  (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Lamaran pekerjaan - CV disimpan sebagai MEDIUMBLOB';

-- =============================================================
-- 7. preferences
--    Preferensi jenis & bidang pekerjaan per user (1 baris/user).
--    Detail preferensi ada di tabel pivot:
--      preference_types  → pilihan job_type
--      preference_fields → pilihan field (bidang)
-- =============================================================
CREATE TABLE IF NOT EXISTS preferences (
  id         BIGINT   NOT NULL AUTO_INCREMENT,
  user_id    BIGINT   NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
               ON UPDATE CURRENT_TIMESTAMP,

  PRIMARY KEY (id),
  UNIQUE KEY uq_preferences_user_id (user_id),

  CONSTRAINT fk_preferences_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Header preferensi user - detail ada di preference_types dan preference_fields';

-- Jenis pekerjaan yang dipilih user dalam preferensinya
CREATE TABLE IF NOT EXISTS preference_types (
  preference_id BIGINT NOT NULL,
  job_type_id   BIGINT NOT NULL,

  PRIMARY KEY (preference_id, job_type_id),

  CONSTRAINT fk_pref_types_pref     FOREIGN KEY (preference_id)
    REFERENCES preferences (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pref_types_job_type FOREIGN KEY (job_type_id)
    REFERENCES job_types   (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Pivot: preferensi user ↔ jenis pekerjaan';

-- Bidang pekerjaan yang dipilih user dalam preferensinya
CREATE TABLE IF NOT EXISTS preference_fields (
  preference_id BIGINT NOT NULL,
  field_id      BIGINT NOT NULL,

  PRIMARY KEY (preference_id, field_id),

  CONSTRAINT fk_pref_fields_pref  FOREIGN KEY (preference_id)
    REFERENCES preferences (id) ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT fk_pref_fields_field FOREIGN KEY (field_id)
    REFERENCES fields      (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Pivot: preferensi user ↔ bidang pekerjaan';

-- =============================================================
-- 8. notifications
--    Notifikasi untuk user: pengingat deadline, update status
--    lamaran, atau info lowongan baru.
--
--    dedupe_key mencegah notifikasi duplikat, contoh:
--      - Pengingat deadline: '24h', '1h'
--      - Status lamaran    : 'diproses', 'diterima', 'ditolak'
--      - Lowongan baru     : 'new' (atau tanggal publish)
--
--    UNIQUE(user_id, kind, target_id, dedupe_key) →
--      satu notifikasi unik per user per kejadian.
--
--    read_at NULL = belum dibaca; diisi server saat user membuka notif.
-- =============================================================
CREATE TABLE IF NOT EXISTS notifications (
  id          BIGINT        NOT NULL AUTO_INCREMENT,
  user_id     BIGINT        NOT NULL,
  kind        ENUM('deadline','status_lamaran','lowongan_baru')
                NOT NULL,
  target_id   BIGINT        NOT NULL COMMENT 'id lowongan atau id lamaran tergantung kind',
  dedupe_key  VARCHAR(100)  NOT NULL COMMENT 'Kunci deduplikasi, contoh: 24h / diterima / new',
  judul       VARCHAR(200)  NOT NULL,
  pesan       TEXT          NOT NULL,
  created_at  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  read_at     DATETIME      NULL     COMMENT 'NULL = belum dibaca - diisi saat user membuka notif',

  PRIMARY KEY (id),
  -- Kunci utama deduplikasi
  UNIQUE KEY uq_notifications_dedupe (user_id, kind, target_id, dedupe_key),
  KEY idx_notifications_user_read (user_id, read_at),

  CONSTRAINT fk_notifications_user FOREIGN KEY (user_id)
    REFERENCES users (id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Notifikasi untuk user (deadline, status lamaran, lowongan baru)';

-- Perangkat penerima push notification (Firebase Installation ID)
CREATE TABLE IF NOT EXISTS user_devices (
  fid        VARCHAR(255) NOT NULL PRIMARY KEY,
  user_id    BIGINT NOT NULL,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  INDEX idx_user_devices_user (user_id)
);
