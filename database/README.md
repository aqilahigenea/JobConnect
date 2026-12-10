# JobConnect – Panduan Setup Database

> Panduan ini ditulis dalam bahasa Indonesia agar mudah dijelaskan saat **code review** mata kuliah Mobile Programming.

---

## Daftar Isi

1. [Struktur Folder](#1-struktur-folder)
2. [Membuat Cluster TiDB Cloud](#2-membuat-cluster-tidb-cloud)
3. [Mengisi File `.env`](#3-mengisi-file-env)
4. [Menjalankan Setup](#4-menjalankan-setup)
5. [Memeriksa di Editor SQL TiDB](#5-memeriksa-di-editor-sql-tidb)
6. [Pindah ke MySQL Lokal (Laragon)](#6-pindah-ke-mysql-lokal-laragon)
7. [Perintah Berguna](#7-perintah-berguna)
8. [Pemetaan Tabel → Entitas → Fitur](#8-pemetaan-tabel--entitas--fitur)
9. [Catatan Desain Penting](#9-catatan-desain-penting)

---

## 1. Struktur Folder

```
database/
├── sql/
│   ├── schema.sql   ← Definisi semua tabel dan relasi
│   ├── seed.sql     ← Data awal (job_types, fields, 8 lowongan fiktif)
│   └── verify.sql   ← Query pemeriksaan (jalankan manual di editor SQL)
├── setup.js         ← Skrip Node.js untuk menjalankan schema + seed
├── package.json
├── .env.example     ← Salin ini menjadi .env dan isi kredensial
├── .gitignore       ← .env tidak masuk Git
└── README.md        ← Panduan ini
```

---

## 2. Membuat Cluster TiDB Cloud

> **TiDB Cloud** adalah layanan database berbasis cloud yang kompatibel dengan MySQL. Gunakan tier **Serverless (gratis)**.

### Langkah-langkah:

1. Buka [https://tidbcloud.com](https://tidbcloud.com) → **Sign up** (bisa pakai akun Google).
2. Setelah login, klik **Create Cluster** → pilih **Serverless**.
3. Pilih region terdekat (mis. **Singapore – AWS**), beri nama cluster (mis. `jobconnect`).
4. Klik **Create** → tunggu ~1 menit sampai status **Active**.
5. Klik cluster → pilih tab **Connect**.
6. Pilih **Connect With: General** → **Driver: MySQL**.
7. Salin nilai berikut (akan diisi ke `.env`):
   - **Host** (contoh: `gateway01.ap-southeast-1.prod.aws.tidbcloud.com`)
   - **Port** (biasanya `4000`)
   - **Username** (contoh: `2abc1234.root`)
   - **Password** (klik *Generate Password* jika belum ada)
   - **Database**: ketik `jobconnect` (akan dibuat otomatis oleh skrip)

> [!IMPORTANT]
> TiDB Cloud Serverless **wajib SSL/TLS**. Skrip setup.js sudah menangani ini otomatis saat `DB_SSL=true`.

---

## 3. Mengisi File `.env`

```bash
# Di dalam folder database/
cp .env.example .env
```

Lalu buka `.env` dan isi dengan nilai yang kamu dapat dari TiDB Cloud:

```env
TIDB_HOST=gateway01.ap-southeast-1.prod.aws.tidbcloud.com
TIDB_PORT=4000
TIDB_USER=2abc1234.root
TIDB_PASSWORD=password_kamu_di_sini
TIDB_DATABASE=jobconnect
DB_SSL=true
```

> [!CAUTION]
> **JANGAN** pernah commit file `.env` ke Git. File `.gitignore` sudah mengecualikannya, tapi tetap hati-hati saat `git add`.

---

## 4. Menjalankan Setup

Pastikan Node.js versi 18+ sudah terinstal (`node --version`).

```bash
# Masuk ke folder database
cd database

# Install dependensi (hanya perlu sekali)
npm install

# Jalankan setup (schema + seed)
npm run setup
```

Output yang diharapkan jika berhasil:

```
════════════════════════════════════════════════════════════
  JobConnect – Setup Database
════════════════════════════════════════════════════════════
  Host     : gateway01.ap-southeast-1.prod.aws.tidbcloud.com:4000
  Database : jobconnect
  ...
[1/4] Menghubungkan ke database...
      ✓ Terhubung
[2/4] Mode normal (lewati reset)
[3/4] Menjalankan schema.sql...
      ✓ N pernyataan SQL dijalankan
[4/4] Menjalankan seed.sql...
      ✓ N pernyataan SQL dijalankan

════════════════════════════════════════════════════════════
  ✅ Setup Berhasil! Ringkasan data:
  job_types           : 3 baris
  fields              : 6 baris
  jobs                : 8 baris
  ...
  ⏰ Lowongan deadline < 24 jam (untuk demo pengingat):
     [1] "Asisten Kasir Part-time" – sisa 20 jam
     [2] "Desainer Konten Media Sosial" – sisa 22 jam
════════════════════════════════════════════════════════════
```

### Reset (hapus semua data dan mulai ulang):

```bash
npm run reset
```

> [!WARNING]
> Perintah `reset` akan menghapus **seluruh database** `jobconnect` dan membuatnya dari nol. Semua data user dan lamaran akan hilang. Gunakan hanya di lingkungan development.

---

## 5. Memeriksa di Editor SQL TiDB

1. Di konsol TiDB Cloud, klik cluster → tab **SQL Editor** (atau gunakan **Chat2Query**).
2. Klik **+ New** → tempel isi file `sql/verify.sql` → klik **Run**.
3. Periksa hasilnya:
   - Query [1]: `job_types` = 3 baris, `fields` = 6 baris, `jobs` = 8 baris
   - Query [2]: minimal 2 lowongan dengan `sisa_jam` < 24
   - Query [3]: 1 lowongan dengan `status = 'ditutup'`
   - Query [4]: JOIN berhasil menampilkan nama jenis dan bidang

---

## 6. Pindah ke MySQL Lokal (Laragon)

Untuk testing offline tanpa internet:

1. Pastikan **Laragon** berjalan dan MySQL aktif (port default `3306`).
2. Edit file `.env`:

```env
TIDB_HOST=localhost
TIDB_PORT=3306
TIDB_USER=root
TIDB_PASSWORD=
TIDB_DATABASE=jobconnect
DB_SSL=false   # ← WAJIB false untuk MySQL lokal
```

3. Jalankan setup seperti biasa:

```bash
npm run setup
```

> [!NOTE]
> Skema ini kompatibel dengan MySQL 5.7+ dan MySQL 8.x karena tidak memakai fitur khusus TiDB (tidak ada trigger, stored procedure, atau EVENT scheduler).

---

## 7. Perintah Berguna

| Perintah | Fungsi |
|---|---|
| `npm run setup` | Setup pertama kali (schema + seed) |
| `npm run reset` | Hapus database lama, buat ulang dari nol |
| `node setup.js` | Sama dengan `npm run setup` |
| `node setup.js --reset` | Sama dengan `npm run reset` |

---

## 8. Pemetaan Tabel → Entitas → Fitur

| Tabel | Entitas PRD | Fitur (FR) yang Memakainya |
|---|---|---|
| `users` | Mahasiswa / Akun | FR-1: Registrasi & Login |
| `job_types` | Referensi Jenis | FR-2: Filter lowongan per jenis |
| `fields` | Referensi Bidang | FR-2: Filter lowongan per bidang |
| `jobs` | Lowongan | FR-2: Daftar & detail lowongan; FR-3: Cari berdasarkan lokasi/kata kunci |
| `viewed_jobs` | Riwayat Lihat | FR-5: Pengingat deadline (tahu lowongan mana yang pernah dilihat) |
| `applications` | Lamaran | FR-4: Kirim lamaran + upload CV; FR-6: Pantau status lamaran |
| `preferences` | Preferensi User | FR-7: Rekomendasi lowongan sesuai minat |
| `preference_types` | Pivot Preferensi | FR-7: Pilihan jenis pekerjaan di preferensi |
| `preference_fields` | Pivot Preferensi | FR-7: Pilihan bidang pekerjaan di preferensi |
| `notifications` | Notifikasi | FR-5: Notif pengingat deadline; FR-6: Notif update status lamaran; FR-8: Notif lowongan baru |

---

## 9. Catatan Desain Penting

### Mengapa tidak ada trigger/stored procedure/EVENT?
TiDB Cloud Serverless memiliki keterbatasan pada fitur tersebut. Semua logika (update status lamaran, kirim notifikasi) dikerjakan oleh kode server Express.

### Mengapa `cv_data` disimpan di database?
Untuk menyederhanakan arsitektur proyek kuliah — tidak perlu layanan penyimpanan file eksternal. Ukuran CV dibatasi **2 MB** di sisi server. Kolom `MEDIUMBLOB` mendukung hingga ~16 MB, jadi lebih dari cukup.

### Mengapa `AUTO_INCREMENT` tidak dipakai untuk deteksi "lowongan baru"?
Di TiDB, nilai AUTO_INCREMENT tidak dijamin berurutan secara global (bisa ada celah). Gunakan kolom `published_at` (sudah terindeks) untuk mendeteksi lowongan yang baru dipublikasikan sejak pengecekan terakhir.

### SSL di TiDB Cloud
TiDB Cloud Serverless **mengharuskan SSL**. Node.js secara default sudah mempercayai sertifikat CA publik yang dipakai TiDB, jadi tidak perlu mengunduh file `.pem` khusus selama `rejectUnauthorized: true`.

### Koordinat GPS
Semua koordinat di `seed.sql` perlu diverifikasi di [OpenStreetMap](https://www.openstreetmap.org/). Koordinat yang sudah ada adalah perkiraan awal berdasarkan nama jalan fiktif di area Padang.

### Skema sebagai acuan SQLite (cache offline Flutter)
Tabel-tabel ini sengaja menggunakan tipe data sederhana (`VARCHAR`, `TEXT`, `BIGINT`, `DATETIME`, `DECIMAL`) yang mudah ditiru di SQLite lokal Flutter. Kolom `cv_data MEDIUMBLOB` **tidak perlu dicache** di SQLite — file CV hanya ada di server.


---

## 10. Migrasi Database

### 002 – Modul 2 (Lamaran)
File: `sql/migrations/002_modul2_lamaran.sql`

Menambah kolom kontak pelamar (`nama_pelamar`, `email_pelamar`, `no_hp`) dan dokumen tambahan (`dok_tambahan_*`) pada tabel `applications`.

- **Database baru:** tidak perlu, `schema.sql` sudah memuat kolom-kolom ini.
- **Database yang sudah ada (TiDB Cloud / Laragon):** jalankan file migrasi **sekali** di editor SQL. Menjalankannya dua kali akan gagal karena kolom sudah ada.

### 003 – Sinkron Bidang Minat (Modul 3)
File: `sql/migrations/003_sinkron_bidang_ui.sql`

Mengganti nama bidang di tabel `fields` agar sama dengan pilihan bidang minat di aplikasi, dan menambah 4 bidang yang belum ada. **Aman dijalankan ulang.** Setelah migrasi ini, `seed.sql` juga sudah memuat nama yang sama untuk instalasi baru.
