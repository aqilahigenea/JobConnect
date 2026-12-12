'use strict';

const pool = require('../db');

// Simpan notifikasi ke tabel notifications (dedupe lewat UNIQUE index).
// Dengan begitu /notifications/sync dan pemicu ini tidak menghasilkan notifikasi ganda.
async function notifyUser(userId, kind, targetId, dedupeKey, judul, pesan) {
  const [result] = await pool.query(
    `INSERT IGNORE INTO notifications
       (user_id, kind, target_id, dedupe_key, judul, pesan)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [userId, kind, targetId, dedupeKey, judul, pesan]
  );
  if (result.affectedRows === 0) return false; // sudah pernah dikirim
  return true;
}

module.exports = { notifyUser };