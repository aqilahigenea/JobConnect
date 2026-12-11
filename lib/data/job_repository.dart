import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/job.dart';
import '../services/api_service.dart';
import 'user_session.dart';

/// Sumber data lowongan dari JobConnect API (dengan fallback data dummy untuk mode offline/test).
class JobRepository {
  static final List<Job> _cachedApiJobs = [];
  static List<Job> get _jobs => [
    Job(
      id: '1',
      title: 'UI/UX Designer Intern',
      company: 'Teknologi Ranah',
      location: 'Remote',
      type: 'Magang',
      description:
          'Membuat desain antarmuka aplikasi mobile bersama tim produk.',
      salary: 'Rp 2,5 - 3,5 jt / bulan',
      postedAgo: '1 hari lalu',
      match: 95,
      isVerified: true,
      teamName: 'Product Design Team',
      duration: '6 bulan',
      deadline: '30 Nov 2026',
      benefits: [
        Benefit(
          title: 'Uang saku bulanan',
          description: 'Dibayarkan setiap akhir bulan selama magang.',
        ),
        Benefit(
          title: 'Mentoring 1-on-1',
          description: 'Dibimbing langsung oleh senior designer.',
        ),
        Benefit(
          title: 'Sertifikat & konversi SKS',
          description: 'Sertifikat resmi dan dukungan konversi SKS.',
        ),
      ],
      responsibilities: [
        'Membuat wireframe dan prototype fitur baru aplikasi.',
        'Melakukan riset pengguna dan usability testing sederhana.',
        'Menjaga konsistensi desain sesuai design system.',
      ],
      requirements: [
        'Mahasiswa aktif jurusan SI, TI, DKV, atau terkait.',
        'Menguasai Figma dan dasar prinsip UI/UX.',
        'Memiliki portofolio desain (proyek kampus boleh).',
      ],
      officeName: 'Teknologi Ranah (Remote)',
      fullAddress: 'Pekerjaan dilakukan secara online dari mana saja.',
      contactName: 'Tim Rekrutmen Teknologi Ranah',
      contactEmail: 'karier@teknologiranah.id',
      contactPhone: '+62 812 1111 2222',
      latitude: -0.9165,
      longitude: 100.4572,
    ),
    Job(
      id: '2',
      title: 'Junior Frontend Developer',
      company: 'Nagari Digital',
      location: 'Padang',
      type: 'Freelance',
      description:
          'Membangun tampilan web responsif menggunakan HTML, CSS, dan JavaScript.',
      salary: 'Rp 4 - 6 jt / proyek',
      postedAgo: '2 hari lalu',
      match: 88,
      isVerified: true,
      teamName: 'Web Engineering Team',
      duration: '3 bulan',
      deadline: '15 Des 2026',
      benefits: [
        Benefit(
          title: 'Bayaran per proyek',
          description: 'Dibayar bertahap sesuai milestone.',
        ),
        Benefit(
          title: 'Jam kerja fleksibel',
          description: 'Atur jadwal sendiri selama target terpenuhi.',
        ),
      ],
      responsibilities: [
        'Mengubah desain menjadi halaman web responsif.',
        'Mengintegrasikan tampilan dengan REST API.',
        'Menulis kode yang rapi dan mudah dirawat.',
      ],
      requirements: [
        'Menguasai HTML, CSS, dan JavaScript.',
        'Memahami Git dan alur kerja branch.',
        'Memiliki minimal satu proyek web.',
      ],
      officeName: 'Kantor Nagari Digital',
      fullAddress: 'Jl. Khatib Sulaiman No. 10, Padang, Sumatera Barat',
      contactName: 'HRD Nagari Digital',
      contactEmail: 'hrd@nagaridigital.id',
      contactPhone: '+62 811 2222 3333',
      latitude: -0.9320,
      longitude: 100.3650,
    ),
    Job(
      id: '3',
      title: 'Barista Paruh Waktu',
      company: 'Fore Coffee',
      location: 'Padang',
      type: 'Paruh Waktu',
      description:
          'Menyiapkan minuman dan melayani pelanggan, jadwal fleksibel di luar jam kuliah.',
      salary: 'Rp 1,8 - 2,2 jt / bulan',
      postedAgo: '3 hari lalu',
      match: 82,
      isVerified: true,
      teamName: 'Store Operations',
      duration: '6 bulan',
      deadline: '10 Des 2026',
      benefits: [
        Benefit(
          title: 'Jadwal ramah kuliah',
          description: 'Maksimal 20 jam per minggu.',
        ),
        Benefit(
          title: 'Makan & minum gratis',
          description: 'Selama jam kerja.',
        ),
      ],
      responsibilities: [
        'Menyiapkan minuman sesuai standar resep.',
        'Melayani pelanggan dengan ramah.',
        'Menjaga kebersihan area bar.',
      ],
      requirements: [
        'Mahasiswa aktif atau lulusan SMA/SMK.',
        'Bersedia kerja shift, termasuk akhir pekan.',
        'Komunikatif dan teliti.',
      ],
      officeName: 'Fore Coffee Padang',
      fullAddress: 'Jl. Raden Saleh No. 5, Padang, Sumatera Barat',
      contactName: 'Store Manager',
      contactEmail: 'padang@forecoffee.id',
      contactPhone: '+62 813 3333 4444',
      latitude: -0.9275,
      longitude: 100.3582,
    ),
    Job(
      id: '4',
      title: 'Asisten Kasir',
      company: 'Kopi Tuku',
      location: 'Padang',
      type: 'Paruh Waktu',
      description: 'Membantu transaksi kasir dan pencatatan penjualan harian.',
      salary: 'Rp 1,5 - 2 jt / bulan',
      postedAgo: '4 hari lalu',
      match: 76,
      teamName: 'Store Operations',
      duration: '4 bulan',
      deadline: 'Besok, 18:00 (Sisa 18 Jam)',
      deadlineDate: DateTime.now().add(const Duration(hours: 18)),
      benefits: [
        Benefit(
          title: 'Gaji bulanan',
          description: 'Dibayar tepat waktu setiap tanggal 25.',
        ),
      ],
      responsibilities: [
        'Melayani transaksi pembayaran pelanggan.',
        'Mencatat penjualan harian.',
      ],
      requirements: [
        'Jujur dan teliti.',
        'Bisa mengoperasikan aplikasi kasir dasar.',
      ],
      officeName: 'Kopi Tuku Padang',
      fullAddress: 'Jl. Rasuna Said No. 8, Padang, Sumatera Barat',
      contactName: 'Manajer Toko',
      contactEmail: 'padang@kopituku.id',
      contactPhone: '+62 814 4444 5555',
      latitude: -0.9350,
      longitude: 100.3620,
    ),
    Job(
      id: '5',
      title: 'Tutor Matematika Online',
      company: 'Ruangguru',
      location: 'Remote',
      type: 'Freelance',
      description:
          'Mengajar siswa SMA secara daring dengan jadwal yang bisa diatur.',
      salary: 'Rp 75 rb / sesi',
      postedAgo: '5 hari lalu',
      match: 71,
      isVerified: true,
      teamName: 'Tutor Community',
      duration: 'Fleksibel',
      deadline: '31 Des 2026',
      benefits: [
        Benefit(
          title: 'Bayaran per sesi',
          description: 'Pencairan setiap dua minggu.',
        ),
        Benefit(
          title: 'Jadwal fleksibel',
          description: 'Pilih sendiri sesi yang ingin diambil.',
        ),
      ],
      responsibilities: [
        'Mengajar materi matematika SMA melalui kelas online.',
        'Menyiapkan latihan soal untuk siswa.',
      ],
      requirements: [
        'Menguasai materi matematika SMA.',
        'Memiliki laptop dan koneksi internet stabil.',
      ],
      officeName: 'Kelas Online Ruangguru',
      fullAddress: 'Pekerjaan online (HQ: Jl. Veteran No. 15, Padang)',
      contactName: 'Tim Tutor Ruangguru',
      contactEmail: 'tutor@ruangguru.example',
      contactPhone: '+62 815 5555 6666',
      latitude: -0.9250,
      longitude: 100.3670,
    ),
    Job(
      id: '6',
      title: 'Beauty Advisor Magang',
      company: 'Sociolla',
      location: 'Padang',
      type: 'Magang',
      description:
          'Membantu pelanggan memilih produk dan menjaga tampilan display toko.',
      salary: 'Rp 2 jt / bulan',
      postedAgo: '1 minggu lalu',
      match: 64,
      isVerified: true,
      teamName: 'Retail Beauty Team',
      duration: '3 bulan',
      deadline: '5 Jan 2027',
      benefits: [
        Benefit(
          title: 'Uang saku bulanan',
          description: 'Dibayarkan setiap akhir bulan.',
        ),
        Benefit(
          title: 'Pelatihan produk',
          description: 'Belajar pengetahuan produk skincare dan makeup.',
        ),
      ],
      responsibilities: [
        'Membantu pelanggan memilih produk yang sesuai.',
        'Menata display produk di toko.',
      ],
      requirements: [
        'Mahasiswa aktif.',
        'Ramah dan tertarik pada dunia kecantikan.',
      ],
      officeName: 'Sociolla Padang (Basko Grand Mall)',
      fullAddress: 'Jl. Prof. Dr. Hamka No. 12, Padang, Sumatera Barat',
      contactName: 'Store Supervisor',
      contactEmail: 'padang@sociolla.example',
      contactPhone: '+62 816 6666 7777',
      latitude: -0.9380,
      longitude: 100.3590,
    ),
  ];

  /// simulateError: true -> sengaja gagal untuk menguji error state.
  Future<List<Job>> fetchJobs({bool simulateError = false}) async {
    if (simulateError) {
      await Future.delayed(const Duration(seconds: 2));
      throw Exception('Gagal memuat data. Periksa koneksi internet.');
    }

    final token = UserSession().token;
    if (token != null && token.isNotEmpty) {
      try {
        final rawList = await ApiService().getJobs(token);
        final jobs = rawList.map(Job.fromApiJson).toList();
        _cachedApiJobs
          ..clear()
          ..addAll(jobs);
        lastLoadFromCache = false;
        await _simpanCache(rawList); // NFR-06: simpan untuk mode offline
        return jobs;
      } on ApiException catch (e) {
        // Server menolak (mis. 401): jangan tampilkan cache, teruskan error.
        if (e.statusCode != null) rethrow;
        final cached = await _bacaCache();
        if (cached == null) rethrow;
        _cachedApiJobs
          ..clear()
          ..addAll(cached);
        lastLoadFromCache = true;
        return cached;
      }
    }

    await Future.delayed(const Duration(seconds: 2));
    return _jobs;
  }

  // ---- NFR-06: cache offline daftar lowongan ----

  /// true jika daftar lowongan terakhir berasal dari cache (perangkat offline).
  static bool lastLoadFromCache = false;

  static const String _cacheKey = 'jobs_cache_v1';

  Future<void> _simpanCache(List<Map<String, dynamic>> rawList) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(rawList));
    } catch (_) {
      // Gagal menyimpan cache tidak boleh menggagalkan pemuatan data.
    }
  }

  Future<List<Job>?> _bacaCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Job.fromApiJson)
          .toList();
    } catch (_) {
      return null;
    }
  }

  /// Ambil detail lowongan lengkap dari API (deskripsi, syarat, kontak, koordinat).
  Future<Job?> fetchJobDetail(String id) async {
    final token = UserSession().token;
    if (token != null && token.isNotEmpty) {
      final raw = await ApiService().getJobDetail(token, id);
      final detailJob = Job.fromApiJson(raw);
      final idx = _cachedApiJobs.indexWhere((j) => j.id == id);
      if (idx >= 0) {
        _cachedApiJobs[idx] = detailJob;
      } else {
        _cachedApiJobs.add(detailJob);
      }
      return detailJob;
    }
    return findById(id);
  }

  /// FR-05: Ambil detail lowongan berdasarkan ID (digunakan saat notifikasi diketuk).
  Job? findById(String id) {
    for (final j in _cachedApiJobs) {
      if (j.id == id) return j;
    }
    for (final j in _jobs) {
      if (j.id == id) return j;
    }
    return null;
  }

  /// FR-01: Telusuri lowongan berdasarkan kata kunci pencarian dan filter jenis.
  List<Job> filterJobs({
    required List<Job> source,
    String query = '',
    String typeFilter = 'Semua',
    String fieldFilter = 'Semua', // FR-02: filter bidang
  }) {
    final q = query.trim().toLowerCase();
    final filterLower = typeFilter.toLowerCase();
    return source.where((job) {
      final jobTypeLower = job.type.toLowerCase();
      final matchesType = typeFilter == 'Semua' ||
          jobTypeLower == filterLower ||
          (filterLower == 'paruh waktu' && jobTypeLower == 'part-time');
      if (!matchesType) return false;
      final matchesField = fieldFilter == 'Semua' ||
          (job.field ?? '').toLowerCase() == fieldFilter.toLowerCase();
      if (!matchesField) return false;
      if (q.isEmpty) return true;

      final inTitle = job.title.toLowerCase().contains(q);
      final inCompany = job.company.toLowerCase().contains(q);
      final inLocation = job.location.toLowerCase().contains(q);
      final inType = job.type.toLowerCase().contains(q);
      final inDesc = job.description.toLowerCase().contains(q);
      final inRequirements =
          job.requirements.any((r) => r.toLowerCase().contains(q));
      final inResponsibilities =
          job.responsibilities.any((r) => r.toLowerCase().contains(q));

      return inTitle ||
          inCompany ||
          inLocation ||
          inType ||
          inDesc ||
          inRequirements ||
          inResponsibilities;
    }).toList();
  }
}