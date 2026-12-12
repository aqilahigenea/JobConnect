'use strict';

// Mode demo deadline: menggeser deadline lowongan seed (13-15 Des 2026) agar
// selalu relatif terhadap jam sekarang. Database TIDAK diubah.
//
// Aktifkan dengan DEMO_DEADLINE=true di .env. Server harus berjalan dengan
// zona waktu WIB (TZ=Asia/Jakarta) karena seed disimpan sebagai jam WIB.
//
// Aturan: deadline seed paling awal (13 Des 20:00 WIB) digeser menjadi
// "sekarang + DEMO_FIRST_DEADLINE_HOURS" (default 3 jam). Lowongan seed lain
// di rentang yang sama ikut bergeser dengan selisih yang sama, sehingga
// urutannya tetap dan semuanya jatuh dalam 24 jam.

const DEMO_FROM = Date.parse('2026-12-13T00:00:00+07:00');
const DEMO_TO = Date.parse('2026-12-16T00:00:00+07:00');
const SEED_ANCHOR = Date.parse('2026-12-13T20:00:00+07:00');
const FIRST_HOURS = parseFloat(process.env.DEMO_FIRST_DEADLINE_HOURS || '3');

function isDemoEnabled() {
  return (process.env.DEMO_DEADLINE || '').toLowerCase() === 'true';
}

function shiftDeadline(deadline, now = Date.now()) {
  if (!isDemoEnabled() || !deadline) return deadline;
  const t = new Date(deadline).getTime();
  if (Number.isNaN(t) || t < DEMO_FROM || t >= DEMO_TO) return deadline;
  const shift = now + FIRST_HOURS * 3600e3 - SEED_ANCHOR;
  return new Date(t + shift);
}

function applyDemoDeadline(rows) {
  return rows.map((r) =>
    r.deadline_at ? { ...r, deadline_at: shiftDeadline(r.deadline_at) } : r
  );
}

module.exports = { applyDemoDeadline, shiftDeadline, isDemoEnabled };
