'use strict';

const multer = require('multer');
const { AppError } = require('../utils/helpers');

// Middleware error handler terpusat agar semua error berformat JSON konsisten
function errorHandler(err, req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  // Error ukuran/upload dari Multer
  if (err instanceof multer.MulterError) {
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json({ error: 'Ukuran file CV melebihi batas maksimal 2 MB' });
    }
    return res.status(400).json({ error: `Gagal mengunggah file: ${err.message}` });
  }

  // Error JSON body tidak valid
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'Format JSON tidak valid' });
  }

  // Error terstruktur dari aplikasi
  if (err instanceof AppError) {
    return res.status(err.statusCode).json({ error: err.message });
  }

  // Error duplikat MySQL/TiDB jika lolos validasi awal
  if (err.code === 'ER_DUP_ENTRY') {
    return res.status(409).json({ error: 'Data sudah terdaftar' });
  }

  console.error('Unhandled error:', err);
  return res.status(500).json({ error: 'Terjadi kesalahan pada server' });
}

module.exports = errorHandler;
