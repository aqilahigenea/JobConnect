'use strict';

const express = require('express');
const pool = require('../db');
const { requireAuth } = require('../middleware/auth');
const { AppError, asyncHandler } = require('../utils/helpers');

const router = express.Router();
router.use(requireAuth);

// Aplikasi mengirim Firebase Installation ID pada field "token"
function readFid(req) {
  const fid = req.body && req.body.token;
  if (typeof fid !== 'string' || !fid.trim() || fid.length > 255) {
    throw new AppError(400, 'token perangkat wajib diisi');
  }
  return fid.trim();
}

// POST /devices -> daftarkan perangkat. Jika perangkat dipakai akun lain,
// kepemilikannya pindah ke akun yang sedang login.
router.post('/', asyncHandler(async (req, res) => {
  await pool.query(
    `INSERT INTO user_devices (fid, user_id) VALUES (?, ?)
     ON DUPLICATE KEY UPDATE user_id = VALUES(user_id)`,
    [readFid(req), req.user.id]
  );
  res.status(201).json({ message: 'Perangkat terdaftar' });
}));

// DELETE /devices -> lepas perangkat saat logout
router.delete('/', asyncHandler(async (req, res) => {
  await pool.query(
    'DELETE FROM user_devices WHERE fid = ? AND user_id = ?',
    [readFid(req), req.user.id]
  );
  res.json({ message: 'Perangkat dilepas' });
}));

module.exports = router;
