'use strict';

const express = require('express');
const pool = require('../db');
const { requireAuth } = require('../middleware/auth');
const { uploadCv, validatePdfBuffer } = require('../middleware/uploadCv');
const advanceStatuses = require('../utils/advanceStatuses');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');

const router = express.Router();

router.use(requireAuth);

// Helper: ambil lamaran tanpa blob cv_data dan cek kepemilikan
async function getOwnedApplication(applicationId, userId) {
  const [rows] = await pool.query(
    `SELECT
       a.id, a.user_id, a.job_id, a.status, a.catatan,
       a.cv_filename, a.cv_mime, a.cv_size,
       a.created_at, a.updated_at, a.status_updated_at,
       j.judul AS job_judul, j.nama_pemberi_kerja, j.status AS job_status, j.deadline_at
     FROM applications a
     JOIN jobs j ON a.job_id = j.id
     WHERE a.id = ?
     LIMIT 1`,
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

// POST /applications (multipart/form-data: job_id, catatan opsional, file cv)
router.post('/', uploadCv.single('cv'), asyncHandler(async (req, res) => {
  const jobId = parsePositiveInt(req.body?.job_id);
  if (!jobId) {
    throw new AppError(400, 'job_id wajib diisi dengan angka bulat positif');
  }

  let catatan = null;
  if (req.body?.catatan !== undefined && req.body.catatan !== null) {
    if (typeof req.body.catatan !== 'string') {
      throw new AppError(400, 'Format catatan tidak valid');
    }
    const trimmed = req.body.catatan.trim();
    catatan = trimmed.length > 0 ? trimmed : null;
  }

  // Validasi file PDF (MIME + magic bytes)
  validatePdfBuffer(req.file);

  // Cek lowongan ada dan masih dibuka
  const [jobs] = await pool.query('SELECT id, status FROM jobs WHERE id = ? LIMIT 1', [jobId]);
  if (jobs.length === 0) {
    throw new AppError(404, 'Lowongan tidak ditemukan');
  }
  if (jobs[0].status !== 'dibuka') {
    throw new AppError(409, 'Lowongan sudah ditutup');
  }

  // Cek apakah pengguna sudah melamar lowongan ini
  const [existing] = await pool.query(
    'SELECT id FROM applications WHERE user_id = ? AND job_id = ? LIMIT 1',
    [req.user.id, jobId]
  );
  if (existing.length > 0) {
    throw new AppError(409, 'Anda sudah melamar lowongan ini');
  }

  const originalName = (req.file.originalname || 'cv.pdf').slice(0, 255);
  const [result] = await pool.query(
    `INSERT INTO applications
       (user_id, job_id, status, catatan, cv_filename, cv_mime, cv_size, cv_data)
     VALUES (?, ?, 'dikirim', ?, ?, ?, ?, ?)`,
    [
      req.user.id,
      jobId,
      catatan,
      originalName,
      req.file.mimetype,
      req.file.size,
      req.file.buffer,
    ]
  );

  const created = await getOwnedApplication(result.insertId, req.user.id);
  res.status(201).json({ application: created });
}));

// GET /applications -> daftar lamaran milik pengguna (tanpa cv_data)
router.get('/', asyncHandler(async (req, res) => {
  await advanceStatuses();

  const [rows] = await pool.query(
    `SELECT
       a.id, a.user_id, a.job_id, a.status, a.catatan,
       a.cv_filename, a.cv_mime, a.cv_size,
       a.created_at, a.updated_at, a.status_updated_at,
       j.judul AS job_judul, j.nama_pemberi_kerja, j.status AS job_status, j.deadline_at
     FROM applications a
     JOIN jobs j ON a.job_id = j.id
     WHERE a.user_id = ?
     ORDER BY a.created_at DESC`,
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

// GET /applications/:id/cv -> unduh file CV milik sendiri
router.get('/:id/cv', asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const [rows] = await pool.query(
    'SELECT user_id, cv_filename, cv_mime, cv_size, cv_data FROM applications WHERE id = ? LIMIT 1',
    [applicationId]
  );

  if (rows.length === 0) {
    throw new AppError(404, 'Lamaran tidak ditemukan');
  }
  if (rows[0].user_id !== req.user.id) {
    throw new AppError(403, 'Anda tidak memiliki akses ke CV ini');
  }

  const { cv_filename, cv_mime, cv_size, cv_data } = rows[0];
  const safeFilename = cv_filename.replace(/["\\]/g, '_');

  res.setHeader('Content-Type', cv_mime || 'application/pdf');
  res.setHeader('Content-Length', cv_size);
  res.setHeader('Content-Disposition', `inline; filename="${safeFilename}"`);
  res.send(cv_data);
}));

// PUT /applications/:id -> ubah catatan dan/atau CV selama status masih 'dikirim'
router.put('/:id', uploadCv.single('cv'), asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const existing = await getOwnedApplication(applicationId, req.user.id);
  if (existing.status !== 'dikirim') {
    throw new AppError(409, 'Lamaran hanya bisa diubah selama status masih dikirim');
  }

  const hasCatatan = req.body && req.body.catatan !== undefined;
  const hasFile = Boolean(req.file);

  if (!hasCatatan && !hasFile) {
    throw new AppError(400, 'Kirim catatan atau file CV baru untuk memperbarui lamaran');
  }

  const updates = [];
  const params = [];

  if (hasCatatan) {
    if (req.body.catatan !== null && typeof req.body.catatan !== 'string') {
      throw new AppError(400, 'Format catatan tidak valid');
    }
    const trimmed = req.body.catatan ? req.body.catatan.trim() : '';
    updates.push('catatan = ?');
    params.push(trimmed.length > 0 ? trimmed : null);
  }

  if (hasFile) {
    validatePdfBuffer(req.file);
    const originalName = (req.file.originalname || 'cv.pdf').slice(0, 255);
    updates.push('cv_filename = ?, cv_mime = ?, cv_size = ?, cv_data = ?');
    params.push(originalName, req.file.mimetype, req.file.size, req.file.buffer);
  }

  params.push(applicationId);
  await pool.query(
    `UPDATE applications SET ${updates.join(', ')} WHERE id = ?`,
    params
  );

  const updated = await getOwnedApplication(applicationId, req.user.id);
  res.json({ application: updated });
}));

// DELETE /applications/:id -> batalkan lamaran milik sendiri
router.delete('/:id', asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  await getOwnedApplication(applicationId, req.user.id);
  await pool.query('DELETE FROM applications WHERE id = ?', [applicationId]);

  res.json({ message: 'Lamaran berhasil dibatalkan' });
}));

module.exports = router;
