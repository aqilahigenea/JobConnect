import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/data/lamaran_repository.dart';
import 'package:job_connect/models/cv_document.dart';
import 'package:job_connect/models/lamaran.dart';

Lamaran _lamaran(LamaranStatus status) => Lamaran(
      id: '1',
      jobId: '10',
      jobTitle: 'Barista & Kasir',
      company: 'Cafe Unit Biologi',
      jobType: 'Paruh Waktu',
      jobLocation: 'Limau Manis, Padang',
      namaPelamar: 'Aqila Higenea',
      email: 'aqila@student.unand.ac.id',
      noHp: '081234567890',
      pesan: '',
      cv: const CvDocument(name: 'cv.pdf', sizeInBytes: 1000),
      status: status,
      tanggalPengajuan: DateTime(2026, 12, 12),
    );

void main() {
  group('FR-08 (Update): ubah lamaran', () {
    test('lamaran berstatus diproses boleh diubah', () {
      expect(_lamaran(LamaranStatus.diproses).bisaDiubah, isTrue);
    });

    test('lamaran diterima atau ditolak tidak boleh diubah', () {
      expect(_lamaran(LamaranStatus.diterima).bisaDiubah, isFalse);
      expect(_lamaran(LamaranStatus.ditolak).bisaDiubah, isFalse);
    });

    test('update melempar error jika koneksi gagal (simulasi)', () {
      expect(
        () => LamaranRepository().update(
          id: '1',
          namaPelamar: 'Aqila Higenea',
          email: 'aqila@student.unand.ac.id',
          noHp: '081234567890',
          pesan: '',
          cv: const CvDocument(name: 'cv.pdf', sizeInBytes: 1000),
          simulateError: true,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('update lamaran yang tidak ada di cache ditolak', () {
      expect(
        () => LamaranRepository().update(
          id: 'tidak-ada',
          namaPelamar: 'Aqila Higenea',
          email: 'aqila@student.unand.ac.id',
          noHp: '081234567890',
          pesan: '',
          cv: const CvDocument(name: 'cv.pdf', sizeInBytes: 1000),
        ),
        throwsA(
          isA<LamaranException>().having(
            (e) => e.message,
            'message',
            'Lamaran tidak ditemukan.',
          ),
        ),
      );
    });
  });
}
