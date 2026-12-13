'use strict';

const { initializeApp, cert, getApps } = require('firebase-admin/app');
const { getMessaging } = require('firebase-admin/messaging');
const pool = require('../db');

// Kunci service account dibaca dari environment variable, tidak disimpan di repo
function messaging() {
  const raw = process.env.FIREBASE_SERVICE_ACCOUNT;
  if (!raw) return null;
  if (getApps().length === 0) {
    initializeApp({ credential: cert(JSON.parse(raw)) });
  }
  return getMessaging();
}

// Kirim notifikasi ke semua perangkat milik satu pengguna.
// Gagal kirim tidak boleh menggagalkan request utama, jadi error hanya dicatat.
async function sendToUser(userId, { title, body, type, targetId }) {
  try {
    const fcm = messaging();
    if (!fcm) return console.warn('FIREBASE_SERVICE_ACCOUNT belum diisi');

    const [rows] = await pool.query(
      'SELECT fid FROM user_devices WHERE user_id = ?',
      [userId]
    );
    if (rows.length === 0) return;

    const result = await fcm.sendEach(rows.map((r) => ({
      fid: r.fid,
      notification: { title, body },
      data: { type, targetId: String(targetId) }, // nilai data FCM harus string
      android: { priority: 'high', notification: { channelId: 'jobconnect_deadline_channel' } },
    })));

    result.responses.forEach((res) => {
      if (!res.success) console.error('Gagal kirim FCM:', res.error.code);
    });
  } catch (err) {
    console.error('Gagal kirim FCM:', err.message);
  }
}

module.exports = { sendToUser };
