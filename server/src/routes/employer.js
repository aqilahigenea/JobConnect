'use strict';

const express = require('express');
const pool = require('../db');
const { requireEmployerKey } = require('../middleware/auth');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');
const { notifyUser } = require('../utils/notify');

const router = express.Router();

const VALID_APPLICATION_STATUSES = ['dikirim', 'diproses', 'diterima', 'ditolak'];

// Semua endpoint simulasi employer dilindungi header X-Employer-Key
router.use(requireEmployerKey);

function requireNonEmptyString(val, label, maxLen) {
  if (typeof val !== 'string' || val.trim().length === 0) {
    throw new AppError(400, `${label} wajib diisi`);
  }
  const trimmed = val.trim();
  if (maxLen && trimmed.length > maxLen) {
    throw new AppError(400, `${label} maksimal ${maxLen} karakter`);
  }
  return trimmed;
}

// POST /employer/jobs -> tambah lowongan baru (simulasi sistem employer)
router.post('/jobs', asyncHandler(async (req, res) => {
  const body = req.body || {};

  const judul = requireNonEmptyString(body.judul, 'judul', 200);
  const namaPemberiKerja = requireNonEmptyString(body.nama_pemberi_kerja, 'nama_pemberi_kerja', 150);
  const deskripsi = requireNonEmptyString(body.deskripsi, 'deskripsi');
  const syarat = requireNonEmptyString(body.syarat, 'syarat');
  const kompensasi = requireNonEmptyString(body.kompensasi, 'kompensasi', 100);
  const alamat = requireNonEmptyString(body.alamat, 'alamat', 300);
  const kontak = requireNonEmptyString(body.kontak, 'kontak', 150);

  const jobTypeId = parsePositiveInt(body.job_type_id);
  const fieldId = parsePositiveInt(body.field_id);
  if (!jobTypeId || !fieldId) {
    throw new AppError(400, 'job_type_id dan field_id wajib berupa angka bulat positif');
  }

  const latitude = Number(body.latitude);
  const longitude = Number(body.longitude);
  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90) {
    throw new AppError(400, 'latitude harus berupa angka valid antara -90 dan 90');
  }
  if (!Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    throw new AppError(400, 'longitude harus berupa angka valid antara -180 dan 180');
  }

  if (!body.deadline_at) {
    throw new AppError(400, 'deadline_at wajib diisi (format ISO datetime)');
  }
  const deadlineDate = new Date(body.deadline_at);
  if (Number.isNaN(deadlineDate.getTime())) {
    throw new AppError(400, 'Format deadline_at tidak valid');
  }

  let publishedDate = new Date();
  if (body.published_at !== undefined && body.published_at !== null && body.published_at !== '') {
    publishedDate = new Date(body.published_at);
    if (Number.isNaN(publishedDate.getTime())) {
      throw new AppError(400, 'Format published_at tidak valid');
    }
  }

  let logoUrl = null;
  if (body.logo_url !== undefined && body.logo_url !== null && body.logo_url !== '') {
    if (typeof body.logo_url !== 'string' || body.logo_url.trim().length > 500) {
      throw new AppError(400, 'logo_url maksimal 500 karakter');
    }
    logoUrl = body.logo_url.trim();
  }

  // Pastikan job_type_id dan field_id ada di database
  const [types] = await pool.query('SELECT id FROM job_types WHERE id = ? LIMIT 1', [jobTypeId]);
  if (types.length === 0) {
    throw new AppError(400, 'job_type_id tidak ditemukan');
  }
  const [fields] = await pool.query('SELECT id FROM fields WHERE id = ? LIMIT 1', [fieldId]);
  if (fields.length === 0) {
    throw new AppError(400, 'field_id tidak ditemukan');
  }

  const [result] = await pool.query(
    `INSERT INTO jobs
       (judul, nama_pemberi_kerja, deskripsi, syarat, kompensasi,
        job_type_id, field_id, logo_url, alamat, latitude, longitude,
        kontak, published_at, deadline_at, status)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'dibuka')`,
    [
      judul,
      namaPemberiKerja,
      deskripsi,
      syarat,
      kompensasi,
      jobTypeId,
      fieldId,
      logoUrl,
      alamat,
      latitude,
      longitude,
      kontak,
      publishedDate,
      deadlineDate,
    ]
  );

  const [rows] = await pool.query('SELECT * FROM jobs WHERE id = ?', [result.insertId]);

  // FR-15: beri tahu pengguna yang preferensi jenis DAN bidangnya cocok
  const [targets] = await pool.query(
    `SELECT DISTINCT p.user_id
     FROM preferences p
     JOIN preference_types  pt ON pt.preference_id = p.id AND pt.job_type_id = ?
     JOIN preference_fields pf ON pf.preference_id = p.id AND pf.field_id = ?`,
    [jobTypeId, fieldId]
  );
  for (const t of targets) {
    await notifyUser(
      t.user_id, 'lowongan_baru', result.insertId, 'baru',
      `Lowongan Baru: ${judul}`,
      `Lowongan baru "${judul}" dari ${namaPemberiKerja} cocok dengan preferensi Anda.`
    );
  }

  res.status(201).json({ job: rows[0] });
}));

// PATCH /employer/jobs/:id/close -> tutup lowongan
router.patch('/jobs/:id/close', asyncHandler(async (req, res) => {
  const jobId = parsePositiveInt(req.params.id);
  if (!jobId) {
    throw new AppError(400, 'ID lowongan tidak valid');
  }

  const [result] = await pool.query(
    "UPDATE jobs SET status = 'ditutup' WHERE id = ?",
    [jobId]
  );
  if (result.affectedRows === 0) {
    throw new AppError(404, 'Lowongan tidak ditemukan');
  }

  const [rows] = await pool.query('SELECT * FROM jobs WHERE id = ?', [jobId]);
  res.json({ job: rows[0] });
}));

// PATCH /employer/applications/:id/status -> ubah status lamaran manual untuk demo
router.patch('/applications/:id/status', asyncHandler(async (req, res) => {
  const applicationId = parsePositiveInt(req.params.id);
  if (!applicationId) {
    throw new AppError(400, 'ID lamaran tidak valid');
  }

  const { status } = req.body || {};
  if (!VALID_APPLICATION_STATUSES.includes(status)) {
    throw new AppError(
      400,
      `Status tidak valid. Pilih salah satu: ${VALID_APPLICATION_STATUSES.join(', ')}`
    );
  }

  const [result] = await pool.query(
    'UPDATE applications SET status = ?, status_updated_at = NOW() WHERE id = ?',
    [status, applicationId]
  );
  if (result.affectedRows === 0) {
    throw new AppError(404, 'Lamaran tidak ditemukan');
  }

  const [rows] = await pool.query(
    `SELECT id, user_id, job_id, status, catatan, cv_filename, cv_mime, cv_size,
            created_at, updated_at, status_updated_at
     FROM applications WHERE id = ?`,
    [applicationId]
  );

  // FR-10: beri tahu pelamar bahwa status lamarannya berubah
  const [info] = await pool.query(
    `SELECT j.judul, j.nama_pemberi_kerja
     FROM applications a JOIN jobs j ON a.job_id = j.id
     WHERE a.id = ?`,
    [applicationId]
  );
  if (info.length > 0) {
    await notifyUser(
      rows[0].user_id, 'status_lamaran', applicationId, status,
      `Status Lamaran: ${info[0].judul}`,
      `Lamaran Anda untuk "${info[0].judul}" di ${info[0].nama_pemberi_kerja} kini berstatus "${status}".`
    );
  }

  res.json({ application: rows[0] });
}));

// GET /employer/applications -> lihat semua lamaran (tanpa data CV)
router.get('/applications', asyncHandler(async (req, res) => {
  const [rows] = await pool.query(
    `SELECT
       a.id, a.user_id, u.nama AS pelamar_nama, u.email AS pelamar_email,
       a.job_id, j.judul AS job_judul, j.nama_pemberi_kerja,
       a.status, a.catatan, a.cv_filename, a.cv_mime, a.cv_size,
       a.created_at, a.updated_at, a.status_updated_at
     FROM applications a
     JOIN users u ON a.user_id = u.id
     JOIN jobs j ON a.job_id = j.id
     ORDER BY a.created_at DESC`
  );
  res.json({ applications: rows });
}));

module.exports = router;