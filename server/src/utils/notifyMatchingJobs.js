'use strict';

const pool = require('../db');
const { sendToUser } = require('./push');

const WINDOW_DAYS = 7;

async function notifyMatchingJobs(userId, typeIds, fieldIds) {
  if (!typeIds.length || !fieldIds.length) return 0;

  const typePh = typeIds.map(() => '?').join(',');
  const fieldPh = fieldIds.map(() => '?').join(',');

  const [jobs] = await pool.query(
    `SELECT id, judul, nama_pemberi_kerja
     FROM jobs
     WHERE status = 'dibuka'
       AND published_at >= NOW() - INTERVAL ? DAY
       AND job_type_id IN (${typePh})
       AND field_id IN (${fieldPh})
     ORDER BY published_at DESC`,
    [WINDOW_DAYS, ...typeIds, ...fieldIds]
  );

  let created = 0;
  for (const job of jobs) {
    const [result] = await pool.query(
      `INSERT IGNORE INTO notifications
         (user_id, kind, target_id, dedupe_key, judul, pesan)
       VALUES (?, 'lowongan_baru', ?, 'baru', ?, ?)`,
      [
        userId,
        job.id,
        `Lowongan Baru: ${job.judul}`,
        `Lowongan baru "${job.judul}" dari ${job.nama_pemberi_kerja} cocok dengan preferensi Anda.`,
      ]
    );
    if (result.affectedRows > 0) {
      created += 1;
      await sendToUser(userId, {
        title: `Lowongan Baru: ${job.judul}`,
        body: `Lowongan baru "${job.judul}" dari ${job.nama_pemberi_kerja} cocok dengan preferensi Anda.`,
        type: 'lowongan_baru',
        targetId: job.id,
      });
    }
  }
  return created;
}

module.exports = { notifyMatchingJobs };
