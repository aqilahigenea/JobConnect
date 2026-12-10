'use strict';

require('dotenv').config();

const PORT = process.env.PORT || 3000;
const BASE_URL = process.env.BASE_URL || `http://localhost:${PORT}`;
const EMPLOYER_KEY = process.env.EMPLOYER_KEY || '';
const EMAIL_SUFFIX = process.env.EMAIL_SUFFIX || '.ac.id';

let passed = 0;
let failed = 0;

function report(ok, label, detail = '') {
  if (ok) {
    passed++;
    console.log(`PASS: ${label}${detail ? ` (${detail})` : ''}`);
  } else {
    failed++;
    console.error(`FAIL: ${label}${detail ? ` (${detail})` : ''}`);
  }
}

async function requestJson(path, options = {}) {
  const res = await fetch(`${BASE_URL}${path}`, options);
  const text = await res.text();
  let data = null;
  try {
    data = text ? JSON.parse(text) : null;
  } catch (_) {
    data = text;
  }
  return { status: res.status, data };
}

function createPdfBlob(content = '%PDF-1.4\n1 0 obj\n<<>>\nendobj\ntrailer\n<<>>\n%%EOF\n') {
  return new Blob([content], { type: 'application/pdf' });
}

async function run() {
  console.log(`Menjalankan smoke test terhadap ${BASE_URL}\n`);

  if (!EMPLOYER_KEY) {
    console.error('FAIL: EMPLOYER_KEY belum diatur di .env');
    process.exit(1);
  }

  const uniqueTag = `${Date.now()}_${Math.floor(Math.random() * 10000)}`;
  const email1 = `smoke1_${uniqueTag}@student.unand${EMAIL_SUFFIX.startsWith('.') ? '' : '.'}${EMAIL_SUFFIX}`.replace('..', '.');
  const email2 = `smoke2_${uniqueTag}@student.unand${EMAIL_SUFFIX.startsWith('.') ? '' : '.'}${EMAIL_SUFFIX}`.replace('..', '.');
  const password = 'password123';

  let token1 = '';
  let token2 = '';
  let targetJobId = null;
  let applicationId = null;

  try {
    // 1. Register pengguna 1
    const reg1 = await requestJson('/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ nama: 'Mahasiswa Uji 1', email: email1, password }),
    });
    token1 = reg1.data?.token || '';
    report(
      reg1.status === 201 && Boolean(token1),
      'Register pengguna 1',
      `HTTP ${reg1.status}${reg1.data?.error ? ` - ${reg1.data.error}` : ''}`
    );

    // 2. Login pengguna 1
    const login1 = await requestJson('/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: email1, password }),
    });
    if (login1.data?.token) token1 = login1.data.token;
    report(login1.status === 200 && Boolean(login1.data?.token), 'Login pengguna 1', `HTTP ${login1.status}`);

    const authHeaders1 = { Authorization: `Bearer ${token1}` };

    // 3. Ambil daftar lowongan
    const jobsRes = await requestJson('/jobs', { headers: authHeaders1 });
    const jobsList = jobsRes.data?.jobs || [];
    targetJobId = jobsList.length > 0 ? jobsList[0].id : null;
    report(
      jobsRes.status === 200 && Array.isArray(jobsList) && Boolean(targetJobId),
      'Ambil daftar lowongan',
      `HTTP ${jobsRes.status}, jumlah=${jobsList.length}`
    );

    if (!targetJobId) {
      throw new Error('Tidak ada lowongan berstatus dibuka untuk melanjutkan uji');
    }

    // 4. Buka detail lowongan (efek samping viewed_jobs)
    const detailRes = await requestJson(`/jobs/${targetJobId}`, { headers: authHeaders1 });
    report(detailRes.status === 200 && detailRes.data?.job?.id === targetJobId, 'Buka detail lowongan', `HTTP ${detailRes.status}`);

    // 5. Buat preferensi
    const catRes = await requestJson('/categories', { headers: authHeaders1 });
    const typeId = catRes.data?.job_types?.[0]?.id || 1;
    const fieldId = catRes.data?.fields?.[0]?.id || 1;

    const prefRes = await requestJson('/preferences', {
      method: 'POST',
      headers: { ...authHeaders1, 'Content-Type': 'application/json' },
      body: JSON.stringify({ job_type_ids: [typeId], field_ids: [fieldId] }),
    });
    report(prefRes.status === 201, 'Buat preferensi pengguna', `HTTP ${prefRes.status}`);

    // 6. Lamar dengan PDF kecil buatan skrip
    const formValid = new FormData();
    formValid.append('job_id', String(targetJobId));
    formValid.append('catatan', 'Lamaran uji smoke test');
    formValid.append('nama_pelamar', 'Peserta Smoke');
    formValid.append('email_pelamar', 'smoke@student.unand.ac.id');
    formValid.append('no_hp', '081234567890');
    formValid.append('cv', createPdfBlob(), 'cv_uji.pdf');

    const applyRes = await requestJson('/applications', {
      method: 'POST',
      headers: authHeaders1,
      body: formValid,
    });
    applicationId = applyRes.data?.application?.id || null;
    report(applyRes.status === 201 && Boolean(applicationId), 'Lamar lowongan dengan PDF valid', `HTTP ${applyRes.status}`);

    // 7. Tolak file non-PDF (bukan PDF asli)
    const formInvalid = new FormData();
    formInvalid.append('job_id', String(targetJobId));
    formInvalid.append('nama_pelamar', 'Peserta Smoke');
    formInvalid.append('email_pelamar', 'smoke@student.unand.ac.id');
    formInvalid.append('no_hp', '081234567890');
    formInvalid.append('cv', new Blob(['bukan pdf'], { type: 'text/plain' }), 'catatan.txt');

    const nonPdfRes = await requestJson('/applications', {
      method: 'POST',
      headers: authHeaders1,
      body: formInvalid,
    });
    report(nonPdfRes.status === 400, 'Tolak file non-PDF', `HTTP ${nonPdfRes.status}`);

    // 8. Tolak lamaran ganda ke lowongan yang sama
    const formDup = new FormData();
    formDup.append('job_id', String(targetJobId));
    formDup.append('nama_pelamar', 'Peserta Smoke');
    formDup.append('email_pelamar', 'smoke@student.unand.ac.id');
    formDup.append('no_hp', '081234567890');
    formDup.append('cv', createPdfBlob(), 'cv_dup.pdf');

    const dupRes = await requestJson('/applications', {
      method: 'POST',
      headers: authHeaders1,
      body: formDup,
    });
    report(dupRes.status === 409, 'Tolak lamaran ganda', `HTTP ${dupRes.status}`);

    // 9. Ubah status lewat endpoint employer
    const empRes = await requestJson(`/employer/applications/${applicationId}/status`, {
      method: 'PATCH',
      headers: {
        'Content-Type': 'application/json',
        'X-Employer-Key': EMPLOYER_KEY,
      },
      body: JSON.stringify({ status: 'diproses' }),
    });
    report(
      empRes.status === 200 && empRes.data?.application?.status === 'diproses',
      'Ubah status lewat endpoint employer',
      `HTTP ${empRes.status}${empRes.data?.error ? ` - ${empRes.data.error}` : ''}`
    );

    // 10. Sync notifikasi pertama
    const sync1 = await requestJson('/notifications/sync', {
      method: 'POST',
      headers: authHeaders1,
    });
    const hasStatusNotif = (sync1.data?.notifications || []).some(
      (n) => n.kind === 'status_lamaran' && n.target_id === applicationId && n.dedupe_key === 'diproses'
    );
    report(
      sync1.status === 200 && hasStatusNotif,
      'Sync notifikasi pertama menghasilkan notif status_lamaran',
      `HTTP ${sync1.status}, jumlah=${(sync1.data?.notifications || []).length}${sync1.data?.error ? ` - ${sync1.data.error}` : ''}`
    );

    // 11. Sync notifikasi kedua (cek dedupe)
    const sync2 = await requestJson('/notifications/sync', {
      method: 'POST',
      headers: authHeaders1,
    });
    const dupNotif = (sync2.data?.notifications || []).some(
      (n) => n.kind === 'status_lamaran' && n.target_id === applicationId && n.dedupe_key === 'diproses'
    );
    report(sync2.status === 200 && !dupNotif, 'Sync notifikasi kedua tidak menghasilkan duplikat', `HTTP ${sync2.status}`);

    // 12. Register pengguna 2 & cek tidak bisa akses CV pengguna 1
    const reg2 = await requestJson('/auth/register', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ nama: 'Mahasiswa Uji 2', email: email2, password }),
    });
    token2 = reg2.data?.token || '';
    const cvOtherRes = await fetch(`${BASE_URL}/applications/${applicationId}/cv`, {
      headers: { Authorization: `Bearer ${token2}` },
    });
    report(reg2.status === 201 && cvOtherRes.status === 403, 'Pengguna lain ditolak mengakses CV pengguna pertama', `HTTP ${cvOtherRes.status}`);
  } finally {
    // Bersihkan data uji yang bisa dihapus lewat API
    if (token1 && applicationId) {
      const delApp = await requestJson(`/applications/${applicationId}`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${token1}` },
      });
      report(delApp.status === 200, 'Bersihkan lamaran uji', `HTTP ${delApp.status}`);
    }
    if (token1) {
      const delPref = await requestJson('/preferences', {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${token1}` },
      });
      report(delPref.status === 200 || delPref.status === 404, 'Bersihkan preferensi uji', `HTTP ${delPref.status}`);
    }
  }

  console.log(`\nRingkasan: ${passed} PASS, ${failed} FAIL`);
  process.exit(failed > 0 ? 1 : 0);
}

run().catch((err) => {
  console.error('FAIL: Terjadi error tak terduga:', err.message);
  process.exit(1);
});
