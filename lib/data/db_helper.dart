import 'dart:async';
import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/job.dart';
import '../models/lamaran.dart';
import '../models/preferensi.dart';

/// Pengelola database SQLite lokal (pola Singleton).
///
/// Tabel:
/// - `jobs`    : salinan daftar lowongan terakhir dari server (mode offline).
/// - `lamaran` : salinan lamaran milik pengguna, dipisah per `user_id`.
///
/// Sumber kebenaran tetap server; database ini hanya penyimpanan lokal.
class DbHelper {
  DbHelper._internal();

  /// Satu-satunya instance DbHelper di seluruh aplikasi.
  static final DbHelper db = DbHelper._internal();

  static const String _dbName = 'jobconnect.db';
  static const int _dbVersion = 2;

  static const String tableJobs = 'jobs';
  static const String tableLamaran = 'lamaran';
  static const String tablePreferensi = 'preferensi';

  // Future disimpan (bukan hanya Database) agar pemanggilan bersamaan
  // tidak membuka koneksi dua kali.
  Future<Database>? _opening;

  Future<Database> get database => _opening ??= _initDB();

  Future<Database> _initDB() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final path = p.join(dir.path, _dbName);
      return await openDatabase(
        path,
        version: _dbVersion,
        onCreate: _createDb,
        onUpgrade: _onUpgrade,
      );
    } catch (_) {
      _opening = null; // izinkan percobaan ulang pada pemanggilan berikutnya
      rethrow;
    }
  }

  Future<void> _createDb(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableJobs (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        company TEXT NOT NULL,
        location TEXT NOT NULL,
        type TEXT NOT NULL,
        description TEXT NOT NULL,
        salary TEXT NOT NULL,
        posted_ago TEXT NOT NULL,
        match_percent INTEGER NOT NULL,
        is_verified INTEGER NOT NULL,
        team_name TEXT,
        duration TEXT NOT NULL,
        deadline TEXT NOT NULL,
        benefits TEXT NOT NULL,
        responsibilities TEXT NOT NULL,
        requirements TEXT NOT NULL,
        office_name TEXT,
        full_address TEXT,
        contact_name TEXT NOT NULL,
        contact_email TEXT NOT NULL,
        contact_phone TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        deadline_date INTEGER,
        field TEXT,
        position INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE $tableLamaran (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        job_id TEXT NOT NULL,
        job_title TEXT NOT NULL,
        company TEXT NOT NULL,
        job_type TEXT NOT NULL,
        job_location TEXT NOT NULL,
        nama_pelamar TEXT NOT NULL,
        email TEXT NOT NULL,
        no_hp TEXT NOT NULL,
        pesan TEXT NOT NULL,
        cv_name TEXT NOT NULL,
        cv_size INTEGER NOT NULL,
        dok_name TEXT,
        dok_size INTEGER,
        status TEXT NOT NULL,
        tanggal_pengajuan INTEGER NOT NULL
      )
    ''');
    await _createPreferensiTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createPreferensiTable(db);
    }
  }

  Future<void> _createPreferensiTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $tablePreferensi (
        user_id TEXT PRIMARY KEY,
        nama_pengguna TEXT NOT NULL,
        program_studi TEXT NOT NULL,
        jenis_pekerjaan TEXT NOT NULL,
        bidang_minat TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // Lowongan (jobs)
  // ---------------------------------------------------------------------------

  /// Ganti seluruh isi tabel lowongan dengan [jobs] (urutan dipertahankan).
  Future<void> replaceJobs(List<Job> jobs) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableJobs);
      final batch = txn.batch();
      for (var i = 0; i < jobs.length; i++) {
        batch.insert(
          tableJobs,
          {...jobs[i].toMap(), 'position': i},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Baca semua lowongan tersimpan, urut seperti saat disimpan.
  Future<List<Job>> getJobs() async {
    final db = await database;
    final rows = await db.query(tableJobs, orderBy: 'position ASC');
    return rows.map(Job.fromMap).toList();
  }

  // ---------------------------------------------------------------------------
  // Lamaran
  // ---------------------------------------------------------------------------

  /// Create/Update satu lamaran milik [userId].
  Future<void> upsertLamaran(String userId, Lamaran lamaran) async {
    final db = await database;
    await db.insert(
      tableLamaran,
      {...lamaran.toMap(), 'user_id': userId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Ganti seluruh lamaran milik [userId] dengan hasil terbaru dari server.
  Future<void> replaceLamaran(String userId, List<Lamaran> daftar) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableLamaran, where: 'user_id = ?', whereArgs: [userId]);
      final batch = txn.batch();
      for (final l in daftar) {
        batch.insert(
          tableLamaran,
          {...l.toMap(), 'user_id': userId},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  /// Read: semua lamaran milik [userId], yang terbaru di atas.
  Future<List<Lamaran>> getLamaran(String userId) async {
    final db = await database;
    final rows = await db.query(
      tableLamaran,
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'tanggal_pengajuan DESC',
    );
    return rows.map(Lamaran.fromMap).toList();
  }

  /// Delete satu lamaran berdasarkan id.
  Future<void> deleteLamaran(String id) async {
    final db = await database;
    await db.delete(tableLamaran, where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Preferensi
  // ---------------------------------------------------------------------------

  /// Simpan atau perbarui preferensi pengguna di SQLite.
  Future<void> savePreferensi(Preferensi preferensi) async {
    final db = await database;
    await db.insert(
      tablePreferensi,
      {
        'user_id': preferensi.userId,
        'nama_pengguna': preferensi.namaPengguna,
        'program_studi': preferensi.programStudi,
        'jenis_pekerjaan': jsonEncode(preferensi.jenisPekerjaan),
        'bidang_minat': jsonEncode(preferensi.bidangMinat),
        'updated_at': preferensi.updatedAt.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Baca preferensi milik [userId] dari SQLite.
  Future<Preferensi?> getPreferensi(String userId) async {
    final db = await database;
    final rows = await db.query(
      tablePreferensi,
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return Preferensi(
      userId: r['user_id'] as String,
      namaPengguna: r['nama_pengguna'] as String,
      programStudi: r['program_studi'] as String,
      jenisPekerjaan: List<String>.from(
        jsonDecode(r['jenis_pekerjaan'] as String) as List,
      ),
      bidangMinat: List<String>.from(
        jsonDecode(r['bidang_minat'] as String) as List,
      ),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(r['updated_at'] as int),
    );
  }

  /// Hapus preferensi milik [userId] dari SQLite.
  Future<void> deletePreferensi(String userId) async {
    final db = await database;
    await db.delete(
      tablePreferensi,
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  // ---------------------------------------------------------------------------
  // Umum
  // ---------------------------------------------------------------------------

  /// Hapus seluruh data lokal (dipanggil saat logout).
  Future<void> clearAll() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(tableJobs);
      await txn.delete(tableLamaran);
      await txn.delete(tablePreferensi);
    });
  }
}
