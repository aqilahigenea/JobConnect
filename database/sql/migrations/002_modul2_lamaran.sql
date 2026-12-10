-- =============================================================
-- Migrasi 002 – Modul 2 (Lamaran & Tracking)
-- Menambah data kontak pelamar dan dokumen tambahan pada tabel applications.
--
-- Jalankan SEKALI di database yang sudah ada (TiDB Cloud / Laragon),
-- karena CREATE TABLE IF NOT EXISTS di schema.sql tidak mengubah tabel lama.
-- Aman dijalankan ulang? TIDAK: ALTER ... ADD COLUMN akan gagal jika kolom sudah ada.
-- =============================================================

ALTER TABLE applications
  ADD COLUMN nama_pelamar           VARCHAR(150) NULL COMMENT 'Nama pelamar saat melamar' AFTER catatan,
  ADD COLUMN email_pelamar          VARCHAR(255) NULL COMMENT 'Email pelamar saat melamar' AFTER nama_pelamar,
  ADD COLUMN no_hp                  VARCHAR(30)  NULL COMMENT 'Nomor HP pelamar' AFTER email_pelamar,
  ADD COLUMN dok_tambahan_filename  VARCHAR(255) NULL AFTER cv_size,
  ADD COLUMN dok_tambahan_mime      VARCHAR(100) NULL AFTER dok_tambahan_filename,
  ADD COLUMN dok_tambahan_size      INT          NULL AFTER dok_tambahan_mime,
  ADD COLUMN dok_tambahan_data      MEDIUMBLOB   NULL AFTER dok_tambahan_size;
