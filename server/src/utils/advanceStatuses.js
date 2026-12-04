'use strict';

const pool = require('../db');
const config = require('../config');

/**
 * Simulasi otomatis perubahan status lamaran oleh employer.
 * Dipanggil saat request masuk (GET /applications, GET /applications/:id, POST /notifications/sync)
 * karena lingkungan serverless tidak menjalankan background timer/cron.
 *
 * 1) 'dikirim' -> 'diproses' jika created_at sudah lewat > STATUS_DIPROSES_DELAY_MINUTES
 * 2) 'diproses' -> 'diterima' (id genap) / 'ditolak' (id ganjil) jika status_updated_at > STATUS_FINAL_DELAY_MINUTES
 */
async function advanceStatuses() {
  await pool.query(
    `UPDATE applications
     SET status = 'diproses',
         status_updated_at = NOW()
     WHERE status = 'dikirim'
       AND created_at < NOW() - INTERVAL ? MINUTE`,
    [config.STATUS_DIPROSES_DELAY_MINUTES]
  );

  await pool.query(
    `UPDATE applications
     SET status = CASE WHEN id % 2 = 0 THEN 'diterima' ELSE 'ditolak' END,
         status_updated_at = NOW()
     WHERE status = 'diproses'
       AND status_updated_at IS NOT NULL
       AND status_updated_at < NOW() - INTERVAL ? MINUTE`,
    [config.STATUS_FINAL_DELAY_MINUTES]
  );
}

module.exports = advanceStatuses;
