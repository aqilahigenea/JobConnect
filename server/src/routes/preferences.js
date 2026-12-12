'use strict';

const express = require('express');
const pool = require('../db');
const { requireAuth } = require('../middleware/auth');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');
const { notifyMatchingJobs } = require('../utils/notifyMatchingJobs');

const router = express.Router();

router.use(requireAuth);

// Validasi array ID positif unik dan pastikan seluruh ID ada di tabel referensi
async function validatePreferenceIds(jobTypeIds, fieldIds) {
  if (!Array.isArray(jobTypeIds) || jobTypeIds.length === 0) {
    throw new AppError(400, 'Pilih minimal 1 jenis pekerjaan (job_type_ids)');
  }
  if (!Array.isArray(fieldIds) || fieldIds.length === 0) {
    throw new AppError(400, 'Pilih minimal 1 bidang pekerjaan (field_ids)');
  }

  const uniqueTypes = [...new Set(jobTypeIds.map(parsePositiveInt))];
  const uniqueFields = [...new Set(fieldIds.map(parsePositiveInt))];

  if (uniqueTypes.includes(null)) {
    throw new AppError(400, 'Semua job_type_ids harus berupa angka bulat positif');
  }
  if (uniqueFields.includes(null)) {
    throw new AppError(400, 'Semua field_ids harus berupa angka bulat positif');
  }

  const [typeRows] = await pool.query(
    `SELECT id FROM job_types WHERE id IN (${uniqueTypes.map(() => '?').join(',')})`,
    uniqueTypes
  );
  if (typeRows.length !== uniqueTypes.length) {
    throw new AppError(400, 'Ada ID jenis pekerjaan yang tidak ditemukan');
  }

  const [fieldRows] = await pool.query(
    `SELECT id FROM fields WHERE id IN (${uniqueFields.map(() => '?').join(',')})`,
    uniqueFields
  );
  if (fieldRows.length !== uniqueFields.length) {
    throw new AppError(400, 'Ada ID bidang pekerjaan yang tidak ditemukan');
  }

  return { uniqueTypes, uniqueFields };
}

// Ambil preferensi lengkap beserta daftar job_types dan fields
async function fetchUserPreferences(userId) {
  const [prefRows] = await pool.query(
    'SELECT id, user_id, created_at, updated_at FROM preferences WHERE user_id = ? LIMIT 1',
    [userId]
  );
  if (prefRows.length === 0) {
    return null;
  }

  const pref = prefRows[0];
  const [jobTypes] = await pool.query(
    `SELECT jt.id, jt.nama
     FROM preference_types pt
     JOIN job_types jt ON pt.job_type_id = jt.id
     WHERE pt.preference_id = ?
     ORDER BY jt.id ASC`,
    [pref.id]
  );
  const [fields] = await pool.query(
    `SELECT f.id, f.nama
     FROM preference_fields pf
     JOIN fields f ON pf.field_id = f.id
     WHERE pf.preference_id = ?
     ORDER BY f.id ASC`,
    [pref.id]
  );

  return {
    id: pref.id,
    user_id: pref.user_id,
    job_type_ids: jobTypes.map((t) => t.id),
    field_ids: fields.map((f) => f.id),
    job_types: jobTypes,
    fields,
    created_at: pref.created_at,
    updated_at: pref.updated_at,
  };
}

// POST /preferences -> simpan preferensi awal dalam 1 transaksi
router.post('/', asyncHandler(async (req, res) => {
  const { job_type_ids, field_ids } = req.body || {};
  const { uniqueTypes, uniqueFields } = await validatePreferenceIds(job_type_ids, field_ids);

  const [existing] = await pool.query(
    'SELECT id FROM preferences WHERE user_id = ? LIMIT 1',
    [req.user.id]
  );
  if (existing.length > 0) {
    throw new AppError(409, 'Preferensi pengguna sudah ada, gunakan PUT untuk mengubah');
  }

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [prefResult] = await conn.query(
      'INSERT INTO preferences (user_id) VALUES (?)',
      [req.user.id]
    );
    const preferenceId = prefResult.insertId;

    const typeValues = uniqueTypes.map((typeId) => [preferenceId, typeId]);
    await conn.query(
      'INSERT INTO preference_types (preference_id, job_type_id) VALUES ?',
      [typeValues]
    );

    const fieldValues = uniqueFields.map((fieldId) => [preferenceId, fieldId]);
    await conn.query(
      'INSERT INTO preference_fields (preference_id, field_id) VALUES ?',
      [fieldValues]
    );

    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await notifyMatchingJobs(req.user.id, uniqueTypes, uniqueFields).catch((err) =>
    console.error('Gagal membuat notifikasi lowongan cocok:', err.message)
  );

  const preferences = await fetchUserPreferences(req.user.id);
  res.status(201).json({ preferences });
}));

// GET /preferences -> lihat preferensi pengguna
router.get('/', asyncHandler(async (req, res) => {
  const preferences = await fetchUserPreferences(req.user.id);
  if (!preferences) {
    throw new AppError(404, 'Preferensi belum diatur');
  }
  res.json({ preferences });
}));

// PUT /preferences -> ganti seluruh isi preferensi dalam 1 transaksi
router.put('/', asyncHandler(async (req, res) => {
  const { job_type_ids, field_ids } = req.body || {};
  const { uniqueTypes, uniqueFields } = await validatePreferenceIds(job_type_ids, field_ids);

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [prefRows] = await conn.query(
      'SELECT id FROM preferences WHERE user_id = ? LIMIT 1',
      [req.user.id]
    );
    if (prefRows.length === 0) {
      throw new AppError(404, 'Preferensi belum diatur');
    }

    const preferenceId = prefRows[0].id;
    await conn.query('DELETE FROM preference_types WHERE preference_id = ?', [preferenceId]);
    await conn.query('DELETE FROM preference_fields WHERE preference_id = ?', [preferenceId]);

    const typeValues = uniqueTypes.map((typeId) => [preferenceId, typeId]);
    await conn.query(
      'INSERT INTO preference_types (preference_id, job_type_id) VALUES ?',
      [typeValues]
    );

    const fieldValues = uniqueFields.map((fieldId) => [preferenceId, fieldId]);
    await conn.query(
      'INSERT INTO preference_fields (preference_id, field_id) VALUES ?',
      [fieldValues]
    );

    await conn.query('UPDATE preferences SET updated_at = NOW() WHERE id = ?', [preferenceId]);
    await conn.commit();
  } catch (err) {
    await conn.rollback();
    throw err;
  } finally {
    conn.release();
  }

  await notifyMatchingJobs(req.user.id, uniqueTypes, uniqueFields).catch((err) =>
    console.error('Gagal membuat notifikasi lowongan cocok:', err.message)
  );

  const preferences = await fetchUserPreferences(req.user.id);
  res.json({ preferences });
}));

// DELETE /preferences -> reset preferensi pengguna
router.delete('/', asyncHandler(async (req, res) => {
  const [result] = await pool.query(
    'DELETE FROM preferences WHERE user_id = ?',
    [req.user.id]
  );
  if (result.affectedRows === 0) {
    throw new AppError(404, 'Preferensi belum diatur');
  }
  res.json({ message: 'Preferensi berhasil direset' });
}));

module.exports = router;
