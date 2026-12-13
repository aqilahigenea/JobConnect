'use strict';

const express = require('express');
const pool = require('../db');
const { requireAuth } = require('../middleware/auth');
const {
  uploadDocs,
  getUploadedFile,
  validateCvBuffer,
} = require('../middleware/uploadCv');
const advanceStatuses = require('../utils/advanceStatuses');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');

const router = express.Router();

router.use(requireAuth);

// Aturan PRD FR-08 & FR-09: lamaran hanya bisa diubah/dibatalkan selama
// statusnya masih "dikirim" (baru) atau "diproses" (sedang ditinjau).
const EDITABLE_STATUSES = ['dikirim', 'diproses'];

const EMAIL_REGEX = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Kolom yang dikembalikan ke klien (tanpa blob CV / dokumen tambahan)
const APP_COLUMNS = `
  a.id, a.user_id, a.job_id, a.status, a.catatan,
  a.nama_pelamar, a.email_pelamar, a.no_hp,
  a.cv_filename, a.cv_mime, a.cv_size,
  a.dok_tambahan_filename, a.dok_tambahan_mime, a.dok_tambahan_size,
  a.created_at, a.updated_at, a.status_updated_at,
  j.judul AS job_judul, j.nama_pemberi_kerja, j.status AS job_status,
  j.deadline_at, j.alamat AS job_alamat,
  jt.nama AS job_type_nama`;

const APP_FROM = `
  FROM applications a
  JOIN jobs j ON a.job_id = j.id
  JOIN job_types jt ON j.job_type_id = jt.id`;

// Ambil lamaran (tanpa blob) dan pastikan milik pengguna yang login
async function getOwnedApplication(applicationId, userId) {
  const [rows] = await pool.query(
    `SELECT ${APP_COLUMNS} ${APP_FROM} WHERE a.id = ? LIMIT 1`,
    [applicationId]
  );

  if (rows.length === 0) {
    throw new AppError(404, 'Lamaran tidak ditemukan');
  }
  if (rows[0].user_id !== userId) {
    throw new AppError(403, 'Anda tidak memiliki akses ke lamaran ini');
  }
  return rows[0];
}

// Nama: huruf, spasi, titik, apostrof, atau tanda hubung. Tanpa angka.
const NAMA_REGEX = /^\p{L}[\p{L} .'-]*$/u;

// Validasi data kontak pelamar yang dikirim dari form
function parseContact(body, { partial }) {
  const result = {};

  if (!partial || body.nama_pelamar !== undefined) {
    const nama = typeof body.nama_pelamar === 'string' ? body.nama_pelamar.trim() : '';
    if (nama.length < 3 || nama.length > 150) {
      throw new AppError(400, 'Nama pelamar wajib diisi (3–150 karakter)');
    }
    if (!NAMA_REGEX.test(nama)) {
      throw new AppError(400, 'Nama pelamar hanya boleh berisi huruf, spasi, titik, apostrof, atau tanda hubung');
    }
    result.nama_pelamar = nama;
  }

  if (!partial || body.email_pelamar !== undefined) {
    const email = typeof body.email_pelamar === 'string' ? body.email_pelamar.trim() : '';
    if (!EMAIL_REGEX.test(email) || email.length > 255) {
      throw new AppError(400, 'Format email pelamar tidak valid');
    }
    result.email_pelamar = email.toLowerCase();
  }

  if (!partial || body.no_hp !== undefined) {
    const noHp = typeof body.no_hp === 'string' ? body.no_hp.trim() : '';
    if (noHp.length < 6 || noHp.length > 30) {
      throw new AppError(400, 'Nomor HP wajib diisi (6–30 karakter)');
    }
    result.no_hp = noHp;
  }

  // Field "pesan" dari form; "catatan" diterima sebagai alias
  const rawPesan = body.pesan !== undefined ? body.pesan : body.catatan;
  if (rawPesan !== undefined) {
    if (rawPesan !== null && typeof rawPesan !== 'string') {
      throw new AppError(400, 'Format pesan tidak valid');
    }
    const trimmed = rawPesan ? rawPesan.trim() : '';
    result.catatan = trimmed.length > 0 ? trimmed : null;
  }

  return result;
}

// POST /applications (multipart/form-data: job_id, nama_pelamar, email_pelamar,
//                    no_hp, pesan?, cv (PDF), dokumen_tambahan? (PDF))
router.post('/', uploadDocs, asyncHandler(async (req, res) => {
  const jobId = parsePositiveInt(req.body?.job_id);
  if (!jobId) {
    throw new AppError(400, 'job_id wajib diisi dengan angka bulat positif');
  }

  const contact = parseContact(req.body || {}, { partial: false });

  const cvFile = getUploadedFile(req, 'cv');
  validateCvBuffer(cvFile, 'File CV');

  const extraFile = getUploadedFile(req, 'dokumen_tambahan');
  if (extraFile) {
    validateCvBuffer(extraFile, 'Dokumen tambahan');
  }

  // Cek lowongan ada dan masih dibuka
  const [jobs] = await pool.query('SELECT id, status FROM jobs WHERE id = ? LIMIT 1', [jobId]);
  if (jobs.length === 0) {
    throw new AppError(404, 'Lowongan tidak ditemukan');
  }
  if (jobs[0].status !== 'dibuka') {
    throw new AppError(409, 'Lowongan sudah ditutup');
  }

  // Satu pengguna hanya boleh melamar satu lowongan sekali
  const [existing] = await pool.query(
    'SELECT id FROM applications WHERE user_id = ? AND job_id = ? LIMIT 1',
    [req.user.id, jobId]
  );
  if (existing.length > 0) {
    throw new AppError(409, 'Anda sudah melamar lowongan ini');
  }

  const [result] = await pool.query(
    `INSERT INTO applications
       (user_id, job_id, status, catatan, nama_pelamar, email_pelamar, no_hp,
        cv_filename, cv_mime, cv_size, cv_data,
        dok_tambahan_filename, dok_tambahan_mime, dok_tambahan_size, dok_tambahan_data)
     VALUES (?, ?, 'dikirim', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      req.user.id,
      jobId,
      contact.catatan ?? null,
      contact.nama_pelamar,
      contact.email_pelamar,
      contact.no_hp,
      (cvFile.originalname || 'cv.pdf').slice(0, 255),
      cvFile.mimetype,
      cvFile.size,
      cvFile.buffer,
      extraFile ? (extraFile.originalname || 'dokumen.pdf').slice(0, 255) : null,
      extraFile ? extraFile.mimetype : null,
      extraFile ? extraFile.size : null,
      extraFile ? extraFile.buffer : null,
    ]
  );

  const created = await getOwnedApplication(result.insertId, req.user.id);
  res.status(201).json({ application: created });
}));

// GET /applications -> daftar lamaran milik pengguna (tanpa blob)
router.get('/', asyncHandler(async (req, res) => {
  await advanceStatuses();

  const [rows] = await pool.query(
    `SELECT ${APP_COLUMNS} ${APP_FROM} WHERE a.user_id = ? ORDER BY a.created_at DESC, a.id DESC`,
    [req.user.id]
  );

  res.json({ applications: rows });
}));

// GET /applications/:id -> detail satu lamaran milik pengguna
router.get('/:id', asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  await advanceStatuses();
  const application = await getOwnedApplication(applicationId, req.user.id);
  res.json({ application });
}));

// Kirim berkas PDF tersimpan sebagai unduhan inline
async function sendStoredPdf(req, res, { kind }) {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const [rows] = await pool.query(
    `SELECT user_id, cv_filename, cv_mime, cv_size, cv_data,
            dok_tambahan_filename, dok_tambahan_mime, dok_tambahan_size, dok_tambahan_data
       FROM applications WHERE id = ? LIMIT 1`,
    [applicationId]
  );

  if (rows.length === 0) {
    throw new AppError(404, 'Lamaran tidak ditemukan');
  }
  if (rows[0].user_id !== req.user.id) {
    throw new AppError(403, 'Anda tidak memiliki akses ke berkas ini');
  }

  const row = rows[0];
  const isCv = kind === 'cv';
  const filename = isCv ? row.cv_filename : row.dok_tambahan_filename;
  const mime = isCv ? row.cv_mime : row.dok_tambahan_mime;
  const size = isCv ? row.cv_size : row.dok_tambahan_size;
  const data = isCv ? row.cv_data : row.dok_tambahan_data;

  if (!data) {
    throw new AppError(404, 'Dokumen tambahan tidak tersedia');
  }

  const safeFilename = filename.replace(/["\\]/g, '_');
  res.setHeader('Content-Type', mime || 'application/pdf');
  res.setHeader('Content-Length', size);
  res.setHeader('Content-Disposition', `inline; filename="${safeFilename}"`);
  res.send(data);
}

// GET /applications/:id/cv -> unduh CV milik sendiri
router.get('/:id/cv', asyncHandler((req, res) => sendStoredPdf(req, res, { kind: 'cv' })));

// GET /applications/:id/dokumen-tambahan -> unduh dokumen tambahan milik sendiri
router.get('/:id/dokumen-tambahan', asyncHandler((req, res) =>
  sendStoredPdf(req, res, { kind: 'dokumen_tambahan' })
));

// PUT /applications/:id -> ubah data pelamar / berkas selama status belum final.
// Field: nama_pelamar, email_pelamar, no_hp, pesan (semua opsional),
// cv (PDF baru opsional), dokumen_tambahan (PDF baru opsional),
// hapus_dokumen_tambahan=true untuk menghapus dokumen tambahan.
router.put('/:id', uploadDocs, asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const existing = await getOwnedApplication(applicationId, req.user.id);
  if (!EDITABLE_STATUSES.includes(existing.status)) {
    throw new AppError(409, 'Lamaran hanya bisa diubah selama status masih diproses');
  }
  if (existing.job_status !== 'dibuka') {
    throw new AppError(409, 'Lowongan sudah ditutup');
  }

  const body = req.body || {};
  const contact = parseContact(body, { partial: true });
  const cvFile = getUploadedFile(req, 'cv');
  const extraFile = getUploadedFile(req, 'dokumen_tambahan');
  const hapusExtra = body.hapus_dokumen_tambahan === 'true' || body.hapus_dokumen_tambahan === true;

  if (Object.keys(contact).length === 0 && !cvFile && !extraFile && !hapusExtra) {
    throw new AppError(400, 'Tidak ada perubahan yang dikirim');
  }

  const sets = [];
  const params = [];

  for (const [column, value] of Object.entries(contact)) {
    sets.push(`${column} = ?`);
    params.push(value);
  }

  if (cvFile) {
    validateCvBuffer(cvFile, 'File CV');
    sets.push('cv_filename = ?, cv_mime = ?, cv_size = ?, cv_data = ?');
    params.push(
      (cvFile.originalname || 'cv.pdf').slice(0, 255),
      cvFile.mimetype,
      cvFile.size,
      cvFile.buffer
    );
  }

  if (extraFile) {
    validateCvBuffer(extraFile, 'Dokumen tambahan');
    sets.push('dok_tambahan_filename = ?, dok_tambahan_mime = ?, dok_tambahan_size = ?, dok_tambahan_data = ?');
    params.push(
      (extraFile.originalname || 'dokumen.pdf').slice(0, 255),
      extraFile.mimetype,
      extraFile.size,
      extraFile.buffer
    );
  } else if (hapusExtra) {
    sets.push('dok_tambahan_filename = NULL, dok_tambahan_mime = NULL, dok_tambahan_size = NULL, dok_tambahan_data = NULL');
  }

  params.push(applicationId);
  await pool.query(`UPDATE applications SET ${sets.join(', ')} WHERE id = ?`, params);

  const updated = await getOwnedApplication(applicationId, req.user.id);
  res.json({ application: updated });
}));

// DELETE /applications/:id -> batalkan lamaran selama status belum final
router.delete('/:id', asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const existing = await getOwnedApplication(applicationId, req.user.id);
  if (!EDITABLE_STATUSES.includes(existing.status)) {
    throw new AppError(409, 'Lamaran hanya bisa dibatalkan selama status masih diproses');
  }

  await pool.query('DELETE FROM applications WHERE id = ?', [applicationId]);

  res.json({ message: 'Lamaran berhasil dibatalkan' });
}));

module.exports = router;
