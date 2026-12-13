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
const uploadDocsRaw = multer({ storage, limits }).fields([
  { name: 'cv', maxCount: 1 },
  { name: 'dokumen_tambahan', maxCount: 1 },
]);

// Terjemahkan error multer menjadi pesan yang dimengerti pengguna
function wrapMulter(middleware) {
  return (req, res, next) =>
    middleware(req, res, (err) => {
      if (!err) return next();
      if (err.code === 'LIMIT_FILE_SIZE') {
        return next(new AppError(413, 'Ukuran berkas maksimal 5 MB'));
      }
      if (err.code === 'LIMIT_UNEXPECTED_FILE') {
        return next(new AppError(400, 'Field berkas tidak dikenali'));
      }
      return next(err);
    });
}

const uploadDocs = wrapMulter(uploadDocsRaw);

// Ambil berkas pertama dari field multer.fields(), atau null
function getUploadedFile(req, fieldName) {
  const list = req.files && req.files[fieldName];
  return list && list.length > 0 ? list[0] : null;
}

const PDF_HEADER = '%PDF-';
const ZIP_HEADER = [0x50, 0x4b, 0x03, 0x04]; // "PK\x03\x04": DOCX adalah arsip ZIP
const DOCX_MIME = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

// Validasi isi berkas (magic bytes), bukan hanya MIME dari klien.
// Diterima: PDF (diawali "%PDF-") atau DOCX (diawali signature ZIP + MIME DOCX/octet-stream).
function validateCvBuffer(file, label = 'File CV') {
  if (!file) {
    throw new AppError(400, `${label} wajib diunggah`);
  }
  if (!file.buffer || file.buffer.length < 5) {
    throw new AppError(400, `${label} tidak valid atau kosong`);
  }

  const head = file.buffer.subarray(0, 5).toString('ascii');
  if (head === PDF_HEADER) return 'pdf';

  const isZip = ZIP_HEADER.every((b, i) => file.buffer[i] === b);
  const mimeOk = file.mimetype === DOCX_MIME || file.mimetype === 'application/octet-stream';
  if (isZip && mimeOk) return 'docx';

  throw new AppError(400, `${label} harus berformat PDF atau DOCX`);
}

module.exports = {
  uploadCv,
  uploadDocs,
  getUploadedFile,
  validateCvBuffer,
};
