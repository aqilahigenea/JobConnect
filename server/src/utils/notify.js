'use strict';

const pool = require('../db');
const { sendToUser } = require('./push');

// Simpan notifikasi ke tabel notifications (dedupe lewat UNIQUE index),
// lalu kirim push FCM hanya jika notifikasi ini baru. Dengan begitu
// /notifications/sync dan pemicu ini tidak menghasilkan notifikasi ganda.
// Harus di-await: di Vercel (serverless) proses dibekukan setelah response.
async function notifyUser(userId, kind, targetId, dedupeKey, judul, pesan) {
  const [result] = await pool.query(
    `INSERT IGNORE INTO notifications
       (user_id, kind, target_id, dedupe_key, judul, pesan)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [userId, kind, targetId, dedupeKey, judul, pesan]
  );
  if (result.affectedRows === 0) return false; // sudah pernah dikirim

  await sendToUser(userId, {
    title: judul,
    body: pesan,
    type: kind,        // 'status_lamaran' | 'lowongan_baru' (dibaca aplikasi)
    targetId,
  });
  return true;
}

module.exports = { notifyUser };