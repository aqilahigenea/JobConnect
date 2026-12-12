import 'cv_document.dart';

/// Status lamaran sesuai PRD: diproses / diterima / ditolak.
enum LamaranStatus {
  diproses('Diproses'),
  diterima('Diterima'),
  ditolak('Ditolak');

  final String label;
  const LamaranStatus(this.label);
}

/// Model data lamaran (entity "Lamaran" di PRD bagian 2.5):
/// data pelamar, lowongan yang dilamar, dokumen/CV, status, tanggal pengajuan.
class Lamaran {
  final String id;

  // lowongan yang dilamar
  final String jobId;
  final String jobTitle;
  final String company;
  final String jobType; // Magang / Paruh Waktu / Freelance
  final String jobLocation;

  // data pelamar
  final String namaPelamar;
  final String email;
  final String noHp;
  final String pesan; // pesan untuk recruiter (opsional, boleh kosong)

  // dokumen + status + tanggal
  final CvDocument cv;
  final CvDocument? dokumenTambahan; // opsional
  final LamaranStatus status;
  final DateTime tanggalPengajuan;

  const Lamaran({
    required this.id,
    required this.jobId,
    required this.jobTitle,
    required this.company,
    required this.jobType,
    required this.jobLocation,
    required this.namaPelamar,
    required this.email,
    required this.noHp,
    required this.pesan,
    required this.cv,
    this.dokumenTambahan,
    required this.status,
    required this.tanggalPengajuan,
  });

  /// Object -> Map untuk disimpan ke SQLite (isi berkas [CvDocument.bytes]
  /// tidak disimpan, hanya nama dan ukuran).
  Map<String, dynamic> toMap() => {
        'id': id,
        'job_id': jobId,
        'job_title': jobTitle,
        'company': company,
        'job_type': jobType,
        'job_location': jobLocation,
        'nama_pelamar': namaPelamar,
        'email': email,
        'no_hp': noHp,
        'pesan': pesan,
        'cv_name': cv.name,
        'cv_size': cv.sizeInBytes,
        'dok_name': dokumenTambahan?.name,
        'dok_size': dokumenTambahan?.sizeInBytes,
        'status': status.name,
        'tanggal_pengajuan': tanggalPengajuan.millisecondsSinceEpoch,
      };

  /// Map (baris SQLite) -> Object.
  factory Lamaran.fromMap(Map<String, dynamic> m) {
    final dokName = m['dok_name'] as String?;
    return Lamaran(
      id: m['id'] as String,
      jobId: m['job_id'] as String,
      jobTitle: m['job_title'] as String,
      company: m['company'] as String,
      jobType: m['job_type'] as String,
      jobLocation: m['job_location'] as String,
      namaPelamar: m['nama_pelamar'] as String,
      email: m['email'] as String,
      noHp: m['no_hp'] as String,
      pesan: m['pesan'] as String,
      cv: CvDocument(
        name: m['cv_name'] as String,
        sizeInBytes: (m['cv_size'] as num).toInt(),
      ),
      dokumenTambahan: dokName == null || dokName.isEmpty
          ? null
          : CvDocument(
              name: dokName,
              sizeInBytes: (m['dok_size'] as num?)?.toInt() ?? 0,
            ),
      status: LamaranStatus.values.firstWhere(
        (s) => s.name == m['status'],
        orElse: () => LamaranStatus.diproses,
      ),
      tanggalPengajuan:
          DateTime.fromMillisecondsSinceEpoch((m['tanggal_pengajuan'] as num).toInt()),
    );
  }

  /// Aturan bisnis PRD (FR-08 & FR-09): lamaran hanya boleh diedit atau
  /// dibatalkan selama statusnya masih "diproses".
  bool get bisaDiubah => status == LamaranStatus.diproses;

  static const _bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  /// 5 Okt 2026
  String get tanggalLabel {
    final t = tanggalPengajuan;
    return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
  }
}