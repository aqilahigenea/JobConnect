import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/models/cv_document.dart';
import 'package:job_connect/utils/lamaran_validators.dart';

CvDocument _doc(String name, {int size = 1024}) =>
    CvDocument(name: name, sizeInBytes: size, bytes: Uint8List(0));

void main() {
  group('FR-06 LamaranValidators: data pribadi', () {
    test('nama wajib dan minimal 3 karakter', () {
      expect(LamaranValidators.nama(null), isNotNull);
      expect(LamaranValidators.nama('Al'), isNotNull);
      expect(LamaranValidators.nama('Aqila'), isNull);
    });

    test('No. HP menerima format Indonesia yang valid', () {
      expect(LamaranValidators.noHp('081234567890'), isNull);
      expect(LamaranValidators.noHp('+6281234567890'), isNull);
      expect(LamaranValidators.noHp('6281234567890'), isNull);
      expect(LamaranValidators.noHp('0812 3456-7890'), isNull);
    });

    test('No. HP menolak format yang salah atau kosong', () {
      expect(LamaranValidators.noHp(''), isNotNull);
      expect(LamaranValidators.noHp('0212345678'), isNotNull); // bukan 08
      expect(LamaranValidators.noHp('08123'), isNotNull); // terlalu pendek
      expect(LamaranValidators.noHp('08abc'), isNotNull);
    });
  });

  group('FR-06 LamaranValidators: pesan (opsional)', () {
    test('pesan boleh kosong', () {
      expect(LamaranValidators.pesan(null), isNull);
      expect(LamaranValidators.pesan('   '), isNull);
    });

    test('pesan yang diisi minimal 10 karakter', () {
      expect(LamaranValidators.pesan('Halo'), isNotNull);
      expect(LamaranValidators.pesan('Saya tertarik sekali'), isNull);
    });
  });

  group('FR-06 LamaranValidators: CV', () {
    test('CV wajib dilampirkan', () {
      expect(LamaranValidators.cv(null), 'CV wajib dilampirkan');
    });

    test('CV harus PDF atau DOCX', () {
      expect(LamaranValidators.cv(_doc('cv.pdf')), isNull);
      expect(LamaranValidators.cv(_doc('cv.DOCX')), isNull);
      expect(LamaranValidators.cv(_doc('cv.png')), isNotNull);
      expect(LamaranValidators.cv(_doc('cv')), isNotNull);
    });

    test('CV maksimal 5 MB', () {
      final tepatLimit = LamaranValidators.maxCvBytes;
      expect(LamaranValidators.cv(_doc('cv.pdf', size: tepatLimit)), isNull);
      expect(
        LamaranValidators.cv(_doc('cv.pdf', size: tepatLimit + 1)),
        isNotNull,
      );
    });

    test('dokumen tambahan opsional, tetapi aturan formatnya sama jika diisi', () {
      expect(LamaranValidators.dokumenTambahan(null), isNull);
      expect(LamaranValidators.dokumenTambahan(_doc('sertifikat.pdf')), isNull);
      expect(LamaranValidators.dokumenTambahan(_doc('foto.jpg')), isNotNull);
    });
  });

  group('FR-06 LamaranValidators: pernyataan', () {
    test('pernyataan wajib dicentang', () {
      expect(LamaranValidators.setuju(null), isNotNull);
      expect(LamaranValidators.setuju(false), isNotNull);
      expect(LamaranValidators.setuju(true), isNull);
    });
  });

  group('CvDocument', () {
    test('extension mengambil ekstensi huruf kecil', () {
      expect(_doc('CV_Aqila.PDF').extension, 'pdf');
      expect(_doc('tanpa_ekstensi').extension, '');
    });

    test('sizeLabel memakai KB dan MB dengan koma', () {
      expect(_doc('a.pdf', size: 512 * 1000).sizeLabel, '500 KB');
      expect(_doc('a.pdf', size: 1258291).sizeLabel, '1,2 MB');
    });
  });
}
