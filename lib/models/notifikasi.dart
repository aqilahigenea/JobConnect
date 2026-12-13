
enum JenisNotifikasi {

  pengingatBatasAkhir,

  statusLamaran,

  lowonganPreferensi,
}

class NotifikasiItem {
  final String id;
  final String userId;
  final JenisNotifikasi jenis;
  final String judul;
  final String pesan;
  final DateTime waktu;
  final String idTujuan;
  final bool isRead;
  final String? extraData;

  const NotifikasiItem({
    required this.id,
    required this.userId,
    required this.jenis,
    required this.judul,
    required this.pesan,
    required this.waktu,
    required this.idTujuan,
    this.isRead = false,
    this.extraData,
  });

  NotifikasiItem copyWith({
    String? id,
    String? userId,
    JenisNotifikasi? jenis,
    String? judul,
    String? pesan,
    DateTime? waktu,
    String? idTujuan,
    bool? isRead,
    String? extraData,
  }) {
    return NotifikasiItem(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      jenis: jenis ?? this.jenis,
      judul: judul ?? this.judul,
      pesan: pesan ?? this.pesan,
      waktu: waktu ?? this.waktu,
      idTujuan: idTujuan ?? this.idTujuan,
      isRead: isRead ?? this.isRead,
      extraData: extraData ?? this.extraData,
    );
  }
}
