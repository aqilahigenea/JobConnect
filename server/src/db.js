'use strict';

const fs = require('fs');
const path = require('path');
const mysql = require('mysql2/promise');

// Konfigurasi SSL untuk TiDB Cloud atau non-SSL untuk MySQL lokal
function buildSslConfig() {
  const useSSL = (process.env.DB_SSL || 'true').toLowerCase() === 'true';
  if (!useSSL) {
    return undefined;
  }

  const sslOptions = { rejectUnauthorized: true };

  // Pertama coba server/certs/isrgrootx1.pem, jika tidak ada coba ../database/certs/isrgrootx1.pem
  const caCandidates = [
    path.join(__dirname, '../certs/isrgrootx1.pem'),
    path.join(__dirname, '../../database/certs/isrgrootx1.pem'),
  ];

  const foundCaPath = caCandidates.find((caPath) => fs.existsSync(caPath));
  if (foundCaPath) {
    sslOptions.ca = fs.readFileSync(foundCaPath, 'utf8');
  }

  return sslOptions;
}

// Pool koneksi kecil (maks 5) agar efisien dan ramah serverless
const pool = mysql.createPool({
  host: process.env.TIDB_HOST || 'localhost',
  port: parseInt(process.env.TIDB_PORT || '4000', 10),
  user: process.env.TIDB_USER || 'root',
  password: process.env.TIDB_PASSWORD || '',
  database: process.env.TIDB_DATABASE || 'jobconnect',
  waitForConnections: true,
  connectionLimit: 5,
  queueLimit: 0,
  ssl: buildSslConfig(),
});

module.exports = pool;
