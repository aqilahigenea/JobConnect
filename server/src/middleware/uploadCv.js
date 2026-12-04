'use strict';

const multer = require('multer');
const config = require('../config');
const { AppError } = require('../utils/helpers');

// Simpan file di memori (RAM), bukan ke disk agar kompatibel dengan serverless
const uploadCv = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: config.MAX_CV_SIZE_BYTES,
  },
});

// Validasi ganda file PDF: cek MIME type dan magic bytes "%PDF-"
function validatePdfBuffer(file) {
  if (!file) {
    throw new AppError(400, 'File CV wajib diunggah');
  }

  if (file.mimetype !== 'application/pdf') {
    throw new AppError(400, 'File CV harus berformat PDF');
  }

  if (!file.buffer || file.buffer.length < 5) {
    throw new AppError(400, 'File CV tidak valid atau kosong');
  }

  const header = file.buffer.subarray(0, 5).toString('ascii');
  if (header !== '%PDF-') {
    throw new AppError(400, 'Isi file bukan dokumen PDF yang valid');
  }
}

module.exports = {
  uploadCv,
  validatePdfBuffer,
};
