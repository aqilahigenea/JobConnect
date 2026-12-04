'use strict';

// Konfigurasi terpusat aplikasi server JobConnect
module.exports = {
  PORT: parseInt(process.env.PORT || '3000', 10),
  JWT_SECRET: process.env.JWT_SECRET || '',
  JWT_EXPIRES_IN: '7d',
  EMPLOYER_KEY: process.env.EMPLOYER_KEY || '',
  EMAIL_SUFFIX: (process.env.EMAIL_SUFFIX || '.ac.id').toLowerCase(),

  // Batas ukuran file CV: 2 MB
  MAX_CV_SIZE_BYTES: 2 * 1024 * 1024,

  // Ambang waktu simulasi perubahan status lamaran otomatis (dalam menit)
  STATUS_DIPROSES_DELAY_MINUTES: 1,
  STATUS_FINAL_DELAY_MINUTES: 2,

  // Jendela waktu pengingat deadline (dalam jam)
  DEADLINE_REMINDER_HOURS: 24,
};
