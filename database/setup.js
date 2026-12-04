#!/usr/bin/env node
/**
 * JobConnect – Skrip Setup Database
 *
 * Membaca konfigurasi dari file .env, lalu:
 *   1. Menghubungkan ke TiDB Cloud (dengan SSL) atau MySQL lokal (tanpa SSL)
 *   2. Menjalankan sql/schema.sql  → membuat tabel
 *   3. Menjalankan sql/seed.sql    → mengisi data awal
 *
 * Penggunaan:
 *   node setup.js           → setup normal (schema + seed)
 *   node setup.js --reset   → DROP DATABASE lalu setup ulang (HAPUS SEMUA DATA!)
 *
 * Dependensi: mysql2, dotenv
 */

'use strict';

const fs      = require('fs');
const path    = require('path');
const mysql   = require('mysql2/promise');
require('dotenv').config();

// ---------------------------------------------------------------
// Baca konfigurasi dari .env
// ---------------------------------------------------------------
const {
  TIDB_HOST     = 'localhost',
  TIDB_PORT     = '4000',
  TIDB_USER     = 'root',
  TIDB_PASSWORD = '',
  TIDB_DATABASE = 'jobconnect',
  DB_SSL        = 'true',
} = process.env;

const useSSL    = DB_SSL.toLowerCase() === 'true';
const isReset   = process.argv.includes('--reset');
const SQL_DIR   = path.join(__dirname, 'sql');

// ---------------------------------------------------------------
// Helper: baca file SQL
// ---------------------------------------------------------------
function readSQL(filename) {
  const filePath = path.join(SQL_DIR, filename);
  if (!fs.existsSync(filePath)) {
    throw new Error(`File SQL tidak ditemukan: ${filePath}`);
  }
  return fs.readFileSync(filePath, 'utf8');
}

// ---------------------------------------------------------------
// Helper: jalankan seluruh file SQL sekaligus.
// Kita pakai multipleStatements: true di koneksi (lihat bawah)
// agar mysql2 yang mem-parsing SQL — bukan kita split manual.
// Ini menghindari masalah titik koma di dalam string literal
// (mis. COMMENT='...; ...') yang akan memotong statement di tengah.
// ---------------------------------------------------------------
async function runMultiSQL(connection, sql) {
  // Hapus komentar satu baris (-- ...) agar tidak ada token aneh
  const stripped = sql.replace(/--[^\n]*/g, '');

  try {
    // query() dengan multipleStatements=true mengembalikan array hasil
    // satu elemen per statement yang berhasil dieksekusi
    const result = await connection.query(stripped);
    // Jika hasilnya array-of-array, panjangnya = jumlah statement
    const count = Array.isArray(result[0]) ? result[0].length : 1;
    return count;
  } catch (err) {
    console.error('\n❌ Gagal menjalankan SQL:');
    console.error('─'.repeat(60));
    // Tampilkan sekitar area error untuk debugging
    const lines = stripped.split('\n');
    const errLine = err.sql ? err.sql.substring(0, 200) : '(lihat pesan error di atas)';
    console.error(errLine);
    console.error('─'.repeat(60));
    throw err;
  }
}

// ---------------------------------------------------------------
// Fungsi utama
// ---------------------------------------------------------------
async function main() {
  console.log('═'.repeat(60));
  console.log('  JobConnect – Setup Database');
  console.log('═'.repeat(60));
  console.log(`  Host     : ${TIDB_HOST}:${TIDB_PORT}`);
  console.log(`  Database : ${TIDB_DATABASE}`);
  console.log(`  User     : ${TIDB_USER}`);
  console.log(`  SSL      : ${useSSL ? 'Ya (TiDB Cloud)' : 'Tidak (MySQL lokal)'}`);
  console.log(`  Mode     : ${isReset ? '⚠️  RESET (semua data akan dihapus!)' : 'Normal'}`);
  console.log('─'.repeat(60));

  // Konfigurasi koneksi
  const connectionConfig = {
    host    : TIDB_HOST,
    port    : parseInt(TIDB_PORT, 10),
    user    : TIDB_USER,
    password: TIDB_PASSWORD,
    // Koneksi awal tanpa memilih database
    // agar bisa DROP/CREATE DATABASE saat --reset
    multipleStatements: true, // wajib agar seluruh file SQL bisa dikirim sekaligus
  };

  // SSL wajib untuk TiDB Cloud; nonaktifkan untuk MySQL lokal
  if (useSSL) {
    connectionConfig.ssl = {
      // TiDB Cloud memakai sertifikat publik yang sudah dipercaya
      // oleh Node.js secara default; rejectUnauthorized true = aman
      rejectUnauthorized: true,
    };
    console.log('  🔒 Koneksi SSL diaktifkan');
  } else {
    console.log('  ⚠️  Koneksi SSL dinonaktifkan (hanya untuk testing lokal)');
  }

  let connection;
  try {
    // ── 1. Buka koneksi ──────────────────────────────────────
    console.log('\n[1/4] Menghubungkan ke database...');
    connection = await mysql.createConnection(connectionConfig);
    console.log('      ✓ Terhubung');

    // ── 2. Buat database dan pilih (CREATE DATABASE + USE) ───
    if (isReset) {
      console.log('\n[2/4] ⚠️  Menghapus database lama...');
      await connection.query(`DROP DATABASE IF EXISTS \`${TIDB_DATABASE}\``);
      console.log(`      ✓ Database '${TIDB_DATABASE}' dihapus`);
    } else {
      console.log('\n[2/4] Mode normal (lewati reset)');
    }

    // CREATE DATABASE dan USE dijalankan langsung di sini (bukan dari SQL file)
    // supaya urutan eksekusi terjamin dan kompatibel dengan TiDB Cloud
    console.log(`      Membuat database '${TIDB_DATABASE}' jika belum ada...`);
    await connection.query(
      `CREATE DATABASE IF NOT EXISTS \`${TIDB_DATABASE}\`
       CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci`
    );
    await connection.query(`USE \`${TIDB_DATABASE}\``);
    console.log(`      ✓ Database '${TIDB_DATABASE}' siap digunakan`);

    // ── 3. Jalankan schema.sql ───────────────────────────────
    console.log('\n[3/4] Menjalankan schema.sql...');
    const schemaSQL   = readSQL('schema.sql');
    const schemaCount = await runMultiSQL(connection, schemaSQL);
    console.log(`      ✓ ${schemaCount} pernyataan SQL dijalankan`);

    // ── 4. Jalankan seed.sql ─────────────────────────────────
    console.log('\n[4/4] Menjalankan seed.sql...');
    const seedSQL   = readSQL('seed.sql');
    const seedCount = await runMultiSQL(connection, seedSQL);
    console.log(`      ✓ ${seedCount} pernyataan SQL dijalankan`);

    // ── Ringkasan ────────────────────────────────────────────
    // Pindah ke database jobconnect untuk query ringkasan
    await connection.query(`USE \`${TIDB_DATABASE}\``);

    console.log('\n' + '═'.repeat(60));
    console.log('  ✅ Setup Berhasil! Ringkasan data:');
    console.log('─'.repeat(60));

    const tables = [
      'job_types', 'fields', 'jobs',
      'viewed_jobs', 'applications', 'preferences',
      'preference_types', 'preference_fields', 'notifications', 'users',
    ];

    for (const tbl of tables) {
      const [rows] = await connection.query(`SELECT COUNT(*) AS n FROM \`${tbl}\``);
      const count  = rows[0].n;
      console.log(`  ${tbl.padEnd(20)}: ${count} baris`);
    }

    // Tampilkan lowongan dengan deadline < 24 jam
    const [deadlineSoon] = await connection.query(`
      SELECT id, judul, deadline_at,
             TIMESTAMPDIFF(HOUR, NOW(), deadline_at) AS sisa_jam
      FROM jobs
      WHERE deadline_at > NOW()
        AND deadline_at < NOW() + INTERVAL 24 HOUR
    `);

    console.log('\n  ⏰ Lowongan deadline < 24 jam (untuk demo pengingat):');
    if (deadlineSoon.length === 0) {
      console.log('     Tidak ada (jalankan seed ulang jika > 24 jam sejak seed pertama)');
    } else {
      deadlineSoon.forEach(r => {
        console.log(`     [${r.id}] "${r.judul}" – sisa ${r.sisa_jam} jam`);
      });
    }

    console.log('\n  💡 Jalankan sql/verify.sql di editor SQL untuk cek lebih detail.');
    console.log('═'.repeat(60) + '\n');

  } catch (err) {
    console.error('\n❌ Setup gagal:', err.message);
    if (err.code === 'ECONNREFUSED') {
      console.error('   → Pastikan host/port benar dan database server berjalan.');
    } else if (err.code === 'ER_ACCESS_DENIED_ERROR') {
      console.error('   → Periksa TIDB_USER dan TIDB_PASSWORD di file .env');
    } else if (err.code === 'DEPTH_ZERO_SELF_SIGNED_CERT' || err.code === 'UNABLE_TO_VERIFY_LEAF_SIGNATURE') {
      console.error('   → Kesalahan SSL. Jika pakai MySQL lokal, set DB_SSL=false di .env');
    }
    process.exit(1);
  } finally {
    if (connection) {
      await connection.end();
    }
  }
}

main();
