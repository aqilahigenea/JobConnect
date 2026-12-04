'use strict';

const jwt = require('jsonwebtoken');
const config = require('../config');

// Middleware autentikasi JWT mahasiswa
function requireAuth(req, res, next) {
  if (!config.JWT_SECRET) {
    return res.status(500).json({ error: 'Konfigurasi JWT_SECRET belum diatur di server' });
  }

  const authHeader = req.headers.authorization || '';
  if (!authHeader.startsWith('Bearer ')) {
    return res.status(401).json({ error: 'Token autentikasi diperlukan' });
  }

  const token = authHeader.slice(7).trim();
  if (!token) {
    return res.status(401).json({ error: 'Token autentikasi tidak boleh kosong' });
  }

  try {
    const payload = jwt.verify(token, config.JWT_SECRET);
    req.user = {
      id: payload.id,
      email: payload.email,
      nama: payload.nama,
    };
    return next();
  } catch (err) {
    return res.status(401).json({ error: 'Token tidak valid atau sudah kedaluwarsa' });
  }
}

// Middleware proteksi endpoint simulasi employer
function requireEmployerKey(req, res, next) {
  if (!config.EMPLOYER_KEY) {
    return res.status(500).json({ error: 'Konfigurasi EMPLOYER_KEY belum diatur di server' });
  }

  const providedKey = req.headers['x-employer-key'];
  if (!providedKey || providedKey !== config.EMPLOYER_KEY) {
    return res.status(401).json({ error: 'Kunci employer tidak valid' });
  }

  return next();
}

module.exports = {
  requireAuth,
  requireEmployerKey,
};
