'use strict';

const express = require('express');
const pool = require('../db');
const { requireAuth } = require('../middleware/auth');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');
const { applyDemoDeadline } = require('../utils/demoDeadline');

const router = express.Router();

// GET /categories -> daftar jenis pekerjaan dan bidang
router.get('/categories', requireAuth, asyncHandler(async (req, res) => {
  const [jobTypes] = await pool.query('SELECT id, nama FROM job_types ORDER BY id ASC');
  const [fields] = await pool.query('SELECT id, nama FROM fields ORDER BY id ASC');
  res.json({ job_types: jobTypes, fields });
}));

// GET /jobs?type=&field= -> daftar lowongan berstatus 'dibuka', urut published_at terbaru
router.get('/jobs', requireAuth, asyncHandler(async (req, res) => {
  const conditions = ["j.status = 'dibuka'"];
  const params = [];

  if (req.query.type !== undefined && req.query.type !== '') {
    const typeId = parsePositiveInt(req.query.type);
    if (!typeId) {
      throw new AppError(400, 'Parameter type harus berupa angka bulat positif');
    }
    conditions.push('j.job_type_id = ?');
    params.push(typeId);
  }

  if (req.query.field !== undefined && req.query.field !== '') {
    const fieldId = parsePositiveInt(req.query.field);
    if (!fieldId) {
      throw new AppError(400, 'Parameter field harus berupa angka bulat positif');
    }
    conditions.push('j.field_id = ?');
    params.push(fieldId);
  }

  const sql = `
    SELECT
      j.id, j.judul, j.nama_pemberi_kerja, j.kompensasi,
      j.job_type_id, jt.nama AS job_type_nama,
      j.field_id, f.nama AS field_nama,
      j.logo_url, j.alamat, j.latitude, j.longitude,
      j.published_at, j.deadline_at, j.status
    FROM jobs j
    JOIN job_types jt ON j.job_type_id = jt.id
    JOIN fields f ON j.field_id = f.id
    WHERE ${conditions.join(' AND ')}
    ORDER BY j.published_at DESC
  `;

  const [rows] = await pool.query(sql, params);
  res.json({ jobs: applyDemoDeadline(rows) });
}));

// GET /jobs/:id -> detail lengkap lowongan + catat ke viewed_jobs
router.get('/jobs/:id', requireAuth, asyncHandler(async (req, res) => {
  const jobId = parsePositiveInt(req.params.id);
  if (!jobId) {
    throw new AppError(400, 'ID lowongan tidak valid');
  }

  const [rows] = await pool.query(
    `SELECT
       j.id, j.judul, j.nama_pemberi_kerja, j.deskripsi, j.syarat, j.kompensasi,
       j.job_type_id, jt.nama AS job_type_nama,
       j.field_id, f.nama AS field_nama,
       j.logo_url, j.alamat, j.latitude, j.longitude, j.kontak,
       j.published_at, j.deadline_at, j.status, j.created_at
     FROM jobs j
     JOIN job_types jt ON j.job_type_id = jt.id
     JOIN fields f ON j.field_id = f.id
     WHERE j.id = ?
     LIMIT 1`,
    [jobId]
  );

  if (rows.length === 0) {
    throw new AppError(404, 'Lowongan tidak ditemukan');
  }

  // Catat riwayat lihat untuk fitur pengingat deadline
  await pool.query(
    `INSERT INTO viewed_jobs (user_id, job_id, viewed_at)
     VALUES (?, ?, NOW())
     ON DUPLICATE KEY UPDATE viewed_at = NOW()`,
    [req.user.id, jobId]
  );

  res.json({ job: applyDemoDeadline(rows)[0] });
}));

module.exports = router;
