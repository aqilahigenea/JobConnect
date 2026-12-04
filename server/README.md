# JobConnect – REST API Server

Backend REST API berbasis **Node.js + Express** untuk aplikasi mobile **JobConnect**, terhubung ke database **TiDB Cloud** (atau MySQL lokal untuk uji coba).

## 1. Persiapan & Instalasi

Pastikan **Node.js versi LTS (18+)** sudah terpasang dan database `jobconnect` sudah dibuat menggunakan skrip di folder `../database/`.

```bash
cd server
npm install
```

## 2. Mengisi File `.env`

Salin template `.env.example` menjadi `.env`:

```bash
cp .env.example .env
```

Isi nilai pada `.env`:

- `PORT=3000`
- `JWT_SECRET` — string acak panjang untuk menandatangani token JWT
- `EMPLOYER_KEY` — kunci rahasia untuk endpoint `/employer/*`
- `EMAIL_SUFFIX=.ac.id` — akhiran email institusi yang diizinkan saat registrasi
- `TIDB_HOST`, `TIDB_PORT`, `TIDB_USER`, `TIDB_PASSWORD`, `TIDB_DATABASE` — samakan dengan `database/.env`
- `DB_SSL=true` (untuk TiDB Cloud) atau `DB_SSL=false` (untuk MySQL lokal)

> **Catatan:** Jangan pernah memasukkan file `.env` ke Git.

## 3. Menjalankan Server & Pengujian

Jalankan server di localhost:

```bash
npm start
```

Di terminal lain, jalankan smoke test (pastikan server sudah berjalan):

```bash
npm test
```

## 4. Daftar Endpoint

Semua endpoint (kecuali `/auth/*`, `/employer/*`, dan `/`) wajib menyertakan header:
`Authorization: Bearer <token>`

### Auth
- `POST /auth/register` — Registrasi akun mahasiswa (`{ nama, email, password }`)
- `POST /auth/login` — Login mahasiswa (`{ email, password }`)

### Lowongan & Kategori
- `GET /categories` — Daftar `job_types` dan `fields`
- `GET /jobs?type=&field=` — Daftar lowongan berstatus `dibuka`
- `GET /jobs/:id` — Detail lowongan (otomatis mencatat `viewed_jobs`)

### Lamaran
- `POST /applications` — Kirim lamaran (`multipart/form-data`: `job_id`, `catatan`, `cv` PDF maks 2 MB)
- `GET /applications` — Daftar lamaran milik pengguna
- `GET /applications/:id` — Detail lamaran milik pengguna
- `GET /applications/:id/cv` — Unduh file CV milik pengguna
- `PUT /applications/:id` — Ubah `catatan` dan/atau `cv` (hanya saat status `dikirim`)
- `DELETE /applications/:id` — Batalkan lamaran

### Preferensi
- `POST /preferences` — Simpan preferensi awal (`{ job_type_ids, field_ids }`)
- `GET /preferences` — Lihat preferensi pengguna
- `PUT /preferences` — Perbarui preferensi pengguna
- `DELETE /preferences` — Hapus/reset preferensi

### Notifikasi
- `POST /notifications/sync?since=<ISO>` — Sinkronisasi notifikasi (deadline, status lamaran, lowongan baru)
- `GET /notifications` — Riwayat notifikasi pengguna
- `PATCH /notifications/:id/read` — Tandai notifikasi sudah dibaca

### Simulasi Employer (Header `X-Employer-Key`)
- `POST /employer/jobs` — Tambah lowongan baru
- `PATCH /employer/jobs/:id/close` — Tutup lowongan
- `PATCH /employer/applications/:id/status` — Ubah status lamaran manual untuk demo
- `GET /employer/applications` — Lihat semua lamaran (tanpa blob CV)

## 5. Contoh `curl`

### Auth
```bash
curl -X POST http://localhost:3000/auth/register \
  -H "Content-Type: application/json" \
  -d '{"nama":"Budi","email":"budi@student.unand.ac.id","password":"password123"}'

curl -X POST http://localhost:3000/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"budi@student.unand.ac.id","password":"password123"}'
```

### Lowongan
```bash
curl http://localhost:3000/categories -H "Authorization: Bearer <TOKEN>"
curl "http://localhost:3000/jobs?type=1" -H "Authorization: Bearer <TOKEN>"
curl http://localhost:3000/jobs/1 -H "Authorization: Bearer <TOKEN>"
```

### Lamaran
```bash
curl -X POST http://localhost:3000/applications \
  -H "Authorization: Bearer <TOKEN>" \
  -F "job_id=1" \
  -F "catatan=Siap bekerja paruh waktu" \
  -F "cv=@cv.pdf;type=application/pdf"

curl http://localhost:3000/applications -H "Authorization: Bearer <TOKEN>"
```

### Preferensi
```bash
curl -X POST http://localhost:3000/preferences \
  -H "Authorization: Bearer <TOKEN>" \
  -H "Content-Type: application/json" \
  -d '{"job_type_ids":[1,2],"field_ids":[1]}'
```

### Notifikasi
```bash
curl -X POST http://localhost:3000/notifications/sync -H "Authorization: Bearer <TOKEN>"
curl http://localhost:3000/notifications -H "Authorization: Bearer <TOKEN>"
curl -X PATCH http://localhost:3000/notifications/1/read -H "Authorization: Bearer <TOKEN>"
```

### Simulasi Employer
```bash
curl -X PATCH http://localhost:3000/employer/applications/1/status \
  -H "X-Employer-Key: <EMPLOYER_KEY>" \
  -H "Content-Type: application/json" \
  -d '{"status":"diterima"}'
```
