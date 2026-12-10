-- =============================================================
-- Migrasi 003 – Sinkron nama bidang dengan pilihan di aplikasi
-- Pilihan bidang minat di Flutter (Modul 3) harus sama persis dengan
-- kolom fields.nama. File ini aman dijalankan ulang (UPDATE & INSERT IGNORE).
-- =============================================================

UPDATE fields SET nama = 'IT & Software Development'   WHERE id = 1;
UPDATE fields SET nama = 'UI/UX & Desain Grafis'        WHERE id = 2;
UPDATE fields SET nama = 'F&B & Barista'                WHERE id = 3;
UPDATE fields SET nama = 'Administrasi & Data Entry'    WHERE id = 4;
UPDATE fields SET nama = 'Tutor & Pendidikan'           WHERE id = 5;

INSERT IGNORE INTO fields (id, nama) VALUES
  (7,  'Digital Marketing & Sosmed'),
  (8,  'Content Creator & Video'),
  (9,  'Keuangan & Akuntansi'),
  (10, 'Operasional & Logistik');
