'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

// Mock ../src/db sebelum me-require notify.js agar test berjalan tanpa TiDB/MySQL
const dbPath = require.resolve('../src/db');
const queries = [];
let mockAffectedRows = 1;

require.cache[dbPath] = {
  id: dbPath,
  filename: dbPath,
  loaded: true,
  exports: {
    query: async (sql, params) => {
      queries.push({ sql, params });
      return [{ affectedRows: mockAffectedRows }];
    },
  },
};

const { notifyUser } = require('../src/utils/notify');

async function run() {
  // 1. Pastikan INSERT ke notifications dijalankan dan mengembalikan true jika baru
  mockAffectedRows = 1;
  const sent = await notifyUser(
    42,
    'status_lamaran',
    101,
    'status-101-diterima',
    'Lamaran Diterima',
    'Selamat, lamaran Anda diterima.'
  );
  assert.equal(sent, true);
  assert.equal(queries.length, 1);
  assert.match(queries[0].sql, /INSERT IGNORE INTO notifications/i);
  assert.deepEqual(queries[0].params, [
    42,
    'status_lamaran',
    101,
    'status-101-diterima',
    'Lamaran Diterima',
    'Selamat, lamaran Anda diterima.',
  ]);

  // 2. Jika affectedRows === 0 (duplikat), mengembalikan false
  mockAffectedRows = 0;
  const duplicate = await notifyUser(
    42,
    'status_lamaran',
    101,
    'status-101-diterima',
    'Lamaran Diterima',
    'Selamat, lamaran Anda diterima.'
  );
  assert.equal(duplicate, false);

  // 3. Pastikan tidak ada pemanggilan atau dependensi layanan FCM di notify.js
  const notifySource = fs.readFileSync(
    path.join(__dirname, '../src/utils/notify.js'),
    'utf8'
  );
  assert.equal(/push|sendToUser|firebase|fcm/i.test(notifySource), false);

  console.log('PASS: server/test/notify.test.js (INSERT notifications ok, tanpa FCM)');
}

run().catch((err) => {
  console.error('FAIL:', err);
  process.exit(1);
});
