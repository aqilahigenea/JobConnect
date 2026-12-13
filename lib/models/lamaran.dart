import 'cv_document.dart';

enum LamaranStatus {
  diproses('Diproses'),
  diterima('Diterima'),
  ditolak('Ditolak');

  final String label;
  const LamaranStatus(this.label);
}

class Lamaran {
  final String id;

  final String jobId;
  final String jobTitle;
  final String company;
  final String jobType;
  final String jobLocation;

  final String namaPelamar;
  final String email;
  final String noHp;
  final String pesan;

  final CvDocument cv;
  final CvDocument? dokumenTambahan;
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

  bool get bisaDiubah => status == LamaranStatus.diproses;

  static const _bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];

  String get tanggalLabel {
    final t = tanggalPengajuan;
    return '${t.day} ${_bulan[t.month - 1]} ${t.year}';
  }
}