import 'dart:convert';

class Benefit {
  final String title;
  final String description;
  const Benefit({required this.title, required this.description});
}

/// Model data lowongan JobConnect.
class Job {
  // ---- Field asli (dipakai Home) ----
  final String id;
  final String title;
  final String company;
  final String location;
  final String type; // Magang / Paruh Waktu / Freelance
  final String description;
  final String salary;
  final String postedAgo;
  final int match; // persen kecocokan dengan preferensi

  // ---- Field tambahan untuk Detail (opsional) ----
  final bool isVerified;
  final String? teamName;
  final String duration;
  final String deadline;
  final List<Benefit> benefits;
  final List<String> responsibilities;
  final List<String> requirements;
  final String? officeName;
  final String? fullAddress;
  final String contactName;
  final String contactEmail;
  final String contactPhone;
  final double latitude;
  final double longitude;
  final DateTime? deadlineDate; // Tanggal batas akhir untuk evaluasi FR-05
  final String? field; // Bidang pekerjaan (IT, Desain, F&B, ...) untuk filter FR-02

  const Job({
    required this.id,
    required this.title,
    required this.company,
    required this.location,
    required this.type,
    required this.description,
    required this.salary,
    required this.postedAgo,
    required this.match,
    this.isVerified = false,
    this.teamName,
    this.duration = '-',
    this.deadline = '-',
    this.benefits = const [],
    this.responsibilities = const [],
    this.requirements = const [],
    this.officeName,
    this.fullAddress,
    this.contactName = '-',
    this.contactEmail = '-',
    this.contactPhone = '-',
    this.latitude = -0.9471,
    this.longitude = 100.4172,
    this.deadlineDate,
    this.field,
  });

  // ---- Serialisasi SQLite (Dart object <-> Map) ----

  /// Object -> Map untuk disimpan ke SQLite. List dikodekan sebagai JSON text.
  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'company': company,
        'location': location,
        'type': type,
        'description': description,
        'salary': salary,
        'posted_ago': postedAgo,
        'match_percent': match,
        'is_verified': isVerified ? 1 : 0,
        'team_name': teamName,
        'duration': duration,
        'deadline': deadline,
        'benefits': jsonEncode([
          for (final b in benefits)
            {'title': b.title, 'description': b.description},
        ]),
        'responsibilities': jsonEncode(responsibilities),
        'requirements': jsonEncode(requirements),
        'office_name': officeName,
        'full_address': fullAddress,
        'contact_name': contactName,
        'contact_email': contactEmail,
        'contact_phone': contactPhone,
        'latitude': latitude,
        'longitude': longitude,
        'deadline_date': deadlineDate?.millisecondsSinceEpoch,
        'field': field,
      };

  /// Map (baris SQLite) -> Object.
  factory Job.fromMap(Map<String, dynamic> m) {
    final deadlineMs = m['deadline_date'];
    return Job(
      id: m['id'] as String,
      title: m['title'] as String,
      company: m['company'] as String,
      location: m['location'] as String,
      type: m['type'] as String,
      description: m['description'] as String,
      salary: m['salary'] as String,
      postedAgo: m['posted_ago'] as String,
      match: (m['match_percent'] as num).toInt(),
      isVerified: m['is_verified'] == 1,
      teamName: m['team_name'] as String?,
      duration: m['duration'] as String,
      deadline: m['deadline'] as String,
      benefits: _decodeBenefits(m['benefits']),
      responsibilities: _decodeStringList(m['responsibilities']),
      requirements: _decodeStringList(m['requirements']),
      officeName: m['office_name'] as String?,
      fullAddress: m['full_address'] as String?,
      contactName: m['contact_name'] as String,
      contactEmail: m['contact_email'] as String,
      contactPhone: m['contact_phone'] as String,
      latitude: (m['latitude'] as num).toDouble(),
      longitude: (m['longitude'] as num).toDouble(),
      deadlineDate: deadlineMs is int
          ? DateTime.fromMillisecondsSinceEpoch(deadlineMs)
          : null,
      field: m['field'] as String?,
    );
  }

  static List<String> _decodeStringList(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded.map((e) => e.toString()).toList();
  }

  static List<Benefit> _decodeBenefits(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map((e) => Benefit(
              title: e['title']?.toString() ?? '',
              description: e['description']?.toString() ?? '',
            ))
        .toList();
  }

  String get subtitle => '$company • $location';

  // ---- Getter yang dipakai detail_screen.dart ----
  String get allowance => salary;
  String get workType => type;
  String get team => teamName ?? company;
  String get locationName => officeName ?? location;
  String get address => fullAddress ?? location;
  List<String> get tags => [type, location];

  /// Menentukan apakah pekerjaan dilakukan secara remote/online.
  bool get isRemote {
    final loc = location.toLowerCase();
    final addr = (fullAddress ?? '').toLowerCase();
    final office = (officeName ?? '').toLowerCase();
    final desc = description.toLowerCase();
    return loc.contains('remote') ||
        addr.contains('remote') ||
        office.contains('remote') ||
        desc.contains('kerja remote');
  }

  /// Factory untuk memetakan respons JSON dari JobConnect REST API.
  factory Job.fromApiJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final title = json['judul']?.toString() ?? '-';
    final company = json['nama_pemberi_kerja']?.toString() ?? '-';
    final salary = json['kompensasi']?.toString() ?? '-';
    final rawType = json['job_type_nama']?.toString() ?? 'Magang';
    final type = rawType.toLowerCase() == 'part-time' ? 'Paruh Waktu' : rawType;
    final fieldName = json['field_nama']?.toString();
    final alamat = json['alamat']?.toString().trim() ?? '';
    final isRemoteAlamat = alamat.toLowerCase().contains('remote');

    String shortLocation;
    if (isRemoteAlamat) {
      shortLocation = 'Remote';
    } else if (alamat.toLowerCase().contains('padang')) {
      shortLocation = 'Padang';
    } else if (alamat.isNotEmpty) {
      final parts = alamat.split(',');
      shortLocation = parts.last.trim();
    } else {
      shortLocation = '-';
    }

    final rawDesc = json['deskripsi']?.toString().trim() ?? '';
    final description = rawDesc.isNotEmpty
        ? rawDesc
        : '$title di $company${fieldName != null ? ' (Bidang $fieldName)' : ''}.';

    final rawSyarat = json['syarat']?.toString().trim() ?? '';
    final requirements = rawSyarat.isEmpty
        ? const <String>[]
        : rawSyarat
            .split(RegExp(r'\n+|(?<=[.!?])\s+'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList();

    final rawKontak = json['kontak']?.toString().trim() ?? '';
    var contactName = 'HRD $company';
    var contactPhone = '-';
    if (rawKontak.isNotEmpty) {
      final parenMatch = RegExp(r'\(([^)]+)\)').firstMatch(rawKontak);
      if (parenMatch != null) {
        contactName = parenMatch.group(1)?.trim() ?? contactName;
        contactPhone = rawKontak.replaceAll(parenMatch.group(0)!, '').trim();
      } else {
        contactPhone = rawKontak;
      }
    }

    final lat =
        double.tryParse(json['latitude']?.toString() ?? '') ?? -0.9471;
    final lng =
        double.tryParse(json['longitude']?.toString() ?? '') ?? 100.4172;

    final publishedAt = DateTime.tryParse(
      json['published_at']?.toString() ?? '',
    )?.toLocal();
    final deadlineDate = DateTime.tryParse(
      json['deadline_at']?.toString() ?? '',
    )?.toLocal();

    final postedAgo = _formatPostedAgo(publishedAt);
    final deadlineText = _formatIndonesianDate(deadlineDate);
    final numericId = int.tryParse(id) ?? 0;

    return Job(
      id: id,
      title: title,
      company: company,
      location: shortLocation,
      type: type,
      description: description,
      salary: salary,
      postedAgo: postedAgo,
      match: 82 + (numericId * 3) % 16,
      isVerified: true,
      teamName: fieldName != null && fieldName.isNotEmpty
          ? 'Bidang $fieldName'
          : company,
      duration: json['status']?.toString() == 'dibuka' ? 'Dibuka' : '-',
      deadline: deadlineText,
      requirements: requirements,
      officeName: isRemoteAlamat ? '$company (Remote)' : company,
      fullAddress: alamat.isNotEmpty ? alamat : shortLocation,
      contactName: contactName,
      contactEmail: '-',
      contactPhone: contactPhone,
      latitude: lat,
      longitude: lng,
      deadlineDate: deadlineDate,
      field: (fieldName != null && fieldName.isNotEmpty) ? fieldName : null,
    );
  }

  static String _formatPostedAgo(DateTime? date) {
    if (date == null) return 'Baru saja';
    final diff = DateTime.now().difference(date);
    if (diff.inDays <= 0) return 'Hari ini';
    if (diff.inDays == 1) return '1 hari lalu';
    if (diff.inDays < 30) return '${diff.inDays} hari lalu';
    return _formatIndonesianDate(date);
  }

  static String _formatIndonesianDate(DateTime? date) {
    if (date == null) return '-';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // ---- FR-05 Helper Batas Akhir Lowongan ----

  /// Mengambil tanggal penutupan lowongan (dari deadlineDate atau parsing string deadline)
  DateTime? get closingDate {
    if (deadlineDate != null) return deadlineDate;
    return _parseDeadlineString(deadline);
  }

  /// Menghitung sisa durasi hingga lowongan ditutup (null jika batas akhir tidak valid)
  Duration? get timeRemaining {
    final close = closingDate;
    if (close == null) return null;
    return close.difference(DateTime.now());
  }

  /// Cek apakah lowongan akan ditutup dalam kurun waktu 24 jam ke depan (FR-05)
  bool get isClosingWithin24Hours {
    final diff = timeRemaining;
    if (diff == null) return false;
    return !diff.isNegative && diff <= const Duration(hours: 24);
  }

  /// Teks ringkas sisa waktu penutupan
  String get remainingTimeString {
    final diff = timeRemaining;
    if (diff == null) return deadline;
    if (diff.isNegative) return 'Sudah Ditutup';
    final hours = diff.inHours;
    if (hours < 1) {
      final mins = diff.inMinutes;
      return mins <= 1 ? '1 menit lagi' : '$mins menit lagi';
    }
    if (hours < 24) {
      return '$hours jam lagi';
    }
    final days = diff.inDays;
    return '$days hari lagi';
  }

  /// Helper untuk mem-parsing format tanggal bahasa Indonesia seperti '30 Nov 2026'
  static DateTime? _parseDeadlineString(String text) {
    try {
      final parts = text.trim().split(RegExp(r'\s+'));
      if (parts.length >= 3) {
        final day = int.tryParse(parts[0]);
        final monthStr = parts[1].toLowerCase();
        final year = int.tryParse(parts[2]);
        if (day != null && year != null) {
          final month = switch (monthStr) {
            'jan' || 'januari' => 1,
            'feb' || 'februari' => 2,
            'mar' || 'maret' => 3,
            'apr' || 'april' => 4,
            'mei' => 5,
            'jun' || 'juni' => 6,
            'jul' || 'juli' => 7,
            'agu' || 'agustus' => 8,
            'sep' || 'september' => 9,
            'okt' || 'oktober' => 10,
            'nov' || 'november' => 11,
            'des' || 'desember' => 12,
            _ => 0,
          };
          if (month > 0) {
            return DateTime(year, month, day, 23, 59, 59);
          }
        }
      }
      return DateTime.tryParse(text);
    } catch (_) {
      return null;
    }
  }
}