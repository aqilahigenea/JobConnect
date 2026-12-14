'use strict';

const pool = require('../db');
const { sendToUser } = require('./push');

async function notifyUser(userId, kind, targetId, dedupeKey, judul, pesan) {
  const [result] = await pool.query(
    `INSERT IGNORE INTO notifications
       (user_id, kind, target_id, dedupe_key, judul, pesan)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [userId, kind, targetId, dedupeKey, judul, pesan]
  );
  if (result.affectedRows === 0) return false;

  await sendToUser(userId, {
    title: judul,
    body: pesan,
    type: kind,
    targetId,
  });
  return true;
}

module.exports = { notifyUser };