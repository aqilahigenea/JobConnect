'use strict';

const multer = require('multer');
const config = require('../config');
const { AppError } = require('../utils/helpers');

// Simpan file di memori (RAM), bukan ke disk agar kompatibel dengan serverless
const storage = multer.memoryStorage();
const limits = { fileSize: config.MAX_CV_SIZE_BYTES };

// Satu file (dipakai bila hanya perlu 'cv')
const uploadCv = multer({ storage, limits });

// Dua berkas: 'cv' (wajib saat POST) dan 'dokumen_tambahan' (opsional)
const uploadDocs = multer({ storage, limits }).fields([
  { name: 'cv', maxCount: 1 },
  { name: 'dokumen_tambahan', maxCount: 1 },
]);

// Ambil berkas pertama dari field multer.fields(), atau null
function getUploadedFile(req, fieldName) {
  const list = req.files && req.files[fieldName];
  return list && list.length > 0 ? list[0] : null;
}

// Validasi ganda file PDF: cek MIME type dan magic bytes "%PDF-"
function validatePdfBuffer(file, label = 'File CV') {
  if (!file) {
    throw new AppError(400, `${label} wajib diunggah`);
  }

  if (file.mimetype !== 'application/pdf') {
    throw new AppError(400, `${label} harus berformat PDF`);
  }

  if (!file.buffer || file.buffer.length < 5) {
    throw new AppError(400, `${label} tidak valid atau kosong`);
  }

  const header = file.buffer.subarray(0, 5).toString('ascii');
  if (header !== '%PDF-') {
    throw new AppError(400, `Isi ${label.toLowerCase()} bukan dokumen PDF yang valid`);
  }
}

module.exports = {
  uploadCv,
  uploadDocs,
  getUploadedFile,
  validatePdfBuffer,
};
