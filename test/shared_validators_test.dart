import 'package:flutter_test/flutter_test.dart';
import 'package:job_connect/utils/validators.dart';

void main() {
  group('Validators (umum)', () {
    test('requiredField menolak null dan string kosong/spasi', () {
      expect(Validators.requiredField(null), isNotNull);
      expect(Validators.requiredField('   '), isNotNull);
      expect(Validators.requiredField('Budi'), isNull);
    });

    test('email menerima format valid dan menolak yang salah', () {
      expect(Validators.email('budi@student.unand.ac.id'), isNull);
      expect(Validators.email('budi@'), isNotNull);
      expect(Validators.email('budi.unand.ac.id'), isNotNull);
      expect(Validators.email(''), isNotNull);
    });

    test('password minimal 8 karakter', () {
      expect(Validators.password('1234567'), isNotNull);
      expect(Validators.password('12345678'), isNull);
    });

    test('minLength memakai panjang setelah trim', () {
      expect(Validators.minLength('ab', 3, fieldName: 'Nama'), isNotNull);
      expect(Validators.minLength('  ab  ', 3, fieldName: 'Nama'), isNotNull);
      expect(Validators.minLength('abc', 3, fieldName: 'Nama'), isNull);
    });

    test('rating hanya menerima angka 1 sampai 5', () {
      expect(Validators.rating('0'), isNotNull);
      expect(Validators.rating('6'), isNotNull);
      expect(Validators.rating('abc'), isNotNull);
      expect(Validators.rating('4'), isNull);
    });
  });
}
