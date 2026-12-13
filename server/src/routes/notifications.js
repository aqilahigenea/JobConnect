'use strict';

const express = require('express');
const pool = require('../db');
const config = require('../config');
const { requireAuth } = require('../middleware/auth');
const advanceStatuses = require('../utils/advanceStatuses');
const { AppError, asyncHandler, parsePositiveInt } = require('../utils/helpers');
const { sendToUser } = require('../utils/push');

const router = express.Router();

router.use(requireAuth);

// Helper: insert notifikasi dengan INSERT IGNORE (dedupe via UNIQUE index)
async function insertNotificationIfNew(userId, kind, targetId, dedupeKey, judul, pesan) {
  const [result] = await pool.query(
    `INSERT IGNORE INTO notifications
       (user_id, kind, target_id, dedupe_key, judul, pesan)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [userId, kind, targetId, dedupeKey, judul, pesan]
  );
  if (result.affectedRows === 0) return null;
  await sendToUser(userId, { title: judul, body: pesan, type: kind, targetId });
  return result.insertId;
}

// POST /notifications/sync?since=<ISO datetime>
// Menjalankan simulasi status lamaran lalu 3 pengecekan notifikasi
router.post('/sync', asyncHandler(async (req, res) => {
  let sinceDate = null;
  if (req.query.since !== undefined && req.query.since !== '') {
    const parsed = new Date(req.query.since);
    if (Number.isNaN(parsed.getTime())) {
      throw new AppError(400, 'Format parameter since tidak valid (gunakan ISO datetime)');
    }
    sinceDate = parsed;
  }

  // Ambil waktu server sebelum pengecekan untuk nilai since berikutnya
  const serverTime = new Date().toISOString();

  await advanceStatuses();

  const createdIds = [];

  // a) Pengingat deadline < 24 jam untuk lowongan yang pernah dilihat
  const [deadlineJobs] = await pool.query(
    `SELECT j.id, j.judul, j.nama_pemberi_kerja, j.deadline_at
     FROM viewed_jobs vj
     JOIN jobs j ON vj.job_id = j.id
     WHERE vj.user_id = ?
       AND j.status = 'dibuka'
       AND j.deadline_at > NOW()
       AND j.deadline_at <= NOW() + INTERVAL ? HOUR`,
    [req.user.id, config.DEADLINE_REMINDER_HOURS]
  );

  for (const job of deadlineJobs) {
    const id = await insertNotificationIfNew(
      req.user.id,
      'deadline',
      job.id,
      '24h',
      `Pengingat Deadline: ${job.judul}`,
      `Lowongan "${job.judul}" di ${job.nama_pemberi_kerja} akan ditutup kurang dari 24 jam lagi.`
    );
    if (id) createdIds.push(id);
  }

  // b) Perubahan status lamaran (diproses / diterima / ditolak)
  const [appRows] = await pool.query(
    `SELECT a.id, a.status, j.judul, j.nama_pemberi_kerja
     FROM applications a
     JOIN jobs j ON a.job_id = j.id
     WHERE a.user_id = ?
       AND a.status IN ('diproses', 'diterima', 'ditolak')`,
    [req.user.id]
  );

  for (const appRow of appRows) {
    const id = await insertNotificationIfNew(
      req.user.id,
      'status_lamaran',
      appRow.id,
      appRow.status,
      `Status Lamaran: ${appRow.judul}`,
      `Lamaran Anda untuk "${appRow.judul}" di ${appRow.nama_pemberi_kerja} kini berstatus "${appRow.status}".`
    );
    if (id) createdIds.push(id);
  }

  // c) Lowongan baru sesuai preferensi (berdasarkan published_at > since, bukan id)
  if (sinceDate) {
    const [prefRows] = await pool.query(
      'SELECT id FROM preferences WHERE user_id = ? LIMIT 1',
      [req.user.id]
    );

    if (prefRows.length > 0) {
      const prefId = prefRows[0].id;
      const [prefTypes] = await pool.query(
        'SELECT job_type_id FROM preference_types WHERE preference_id = ?',
        [prefId]
      );
      const [prefFields] = await pool.query(
        'SELECT field_id FROM preference_fields WHERE preference_id = ?',
        [prefId]
      );

      const typeIds = prefTypes.map((r) => r.job_type_id);
      const fieldIds = prefFields.map((r) => r.field_id);

      if (typeIds.length > 0 && fieldIds.length > 0) {
        const typePlaceholders = typeIds.map(() => '?').join(',');
        const fieldPlaceholders = fieldIds.map(() => '?').join(',');

        const [newJobs] = await pool.query(
          `SELECT id, judul, nama_pemberi_kerja
           FROM jobs
           WHERE status = 'dibuka'
             AND published_at > ?
             AND job_type_id IN (${typePlaceholders})
             AND field_id IN (${fieldPlaceholders})
           ORDER BY published_at DESC`,
          [sinceDate, ...typeIds, ...fieldIds]
        );

        for (const job of newJobs) {
          const id = await insertNotificationIfNew(
            req.user.id,
            'lowongan_baru',
            job.id,
            'baru',
            `Lowongan Baru: ${job.judul}`,
            `Lowongan baru "${job.judul}" dari ${job.nama_pemberi_kerja} cocok dengan preferensi Anda.`
          );
          if (id) createdIds.push(id);
        }
      }
    }
  }

  let newNotifications = [];
  if (createdIds.length > 0) {
    const [rows] = await pool.query(
      `SELECT id, user_id, kind, target_id, dedupe_key, judul, pesan, created_at, read_at
       FROM notifications
       WHERE id IN (${createdIds.map(() => '?').join(',')})
       ORDER BY created_at DESC, id DESC`,
      createdIds
    );
    newNotifications = rows;
  }

  res.json({
    server_time: serverTime,
    notifications: newNotifications,
  });
}));

// GET /notifications -> riwayat notifikasi pengguna, terbaru dulu
router.get('/', asyncHandler(async (req, res) => {
  const [rows] = await pool.query(
    `SELECT id, user_id, kind, target_id, dedupe_key, judul, pesan, created_at, read_at
     FROM notifications
     WHERE user_id = ?
     ORDER BY created_at DESC, id DESC`,
    [req.user.id]
  );
  res.json({ notifications: rows });
}));

// PATCH /notifications/:id/read -> tandai notifikasi sudah dibaca
router.patch('/:id/read', asyncHandler(async (req, res) => {
  const notificationId = parsePositiveInt(req.params.id);
  if (!notificationId) {
    throw new AppError(400, 'ID notifikasi tidak valid');
  }

  const [rows] = await pool.query(
    'SELECT id, user_id FROM notifications WHERE id = ? LIMIT 1',
    [notificationId]
  );
  if (rows.length === 0) {
    throw new AppError(404, 'Notifikasi tidak ditemukan');
  }
  if (rows[0].user_id !== req.user.id) {
    throw new AppError(403, 'Anda tidak memiliki akses ke notifikasi ini');
  }

  await pool.query(
    'UPDATE notifications SET read_at = COALESCE(read_at, NOW()) WHERE id = ?',
    [notificationId]
  );

  const [updated] = await pool.query(
    'SELECT id, user_id, kind, target_id, dedupe_key, judul, pesan, created_at, read_at FROM notifications WHERE id = ?',
    [notificationId]
  );
  res.json({ notification: updated[0] });
}));

module.exports = router;
