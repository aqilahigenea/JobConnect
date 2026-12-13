import '../models/cv_document.dart';
import 'validators.dart';

class LamaranValidators {
  LamaranValidators._();

  static const int maxCvBytes = 5 * 1024 * 1024;
  static const List<String> allowedCvExtensions = ['pdf', 'docx'];

  static final RegExp _namaRegex = RegExp(r"^\p{L}[\p{L} .'\-]*$", unicode: true);

  static String? nama(String? value) {
    final lengthError = Validators.minLength(value, 3, fieldName: 'Nama lengkap');
    if (lengthError != null) return lengthError;
    if (!_namaRegex.hasMatch(value!.trim())) {
      return 'Nama lengkap hanya boleh berisi huruf, spasi, titik, apostrof, atau tanda hubung';
    }
    return null;
  }

  static String? noHp(String? value) {
    final requiredError = Validators.requiredField(value, fieldName: 'No. HP');
    if (requiredError != null) return requiredError;
    final cleaned = value!.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp(r'^(\+62|62|0)8\d{8,11}$').hasMatch(cleaned)) {
      return 'Format No. HP tidak valid (contoh: 081234567890)';
    }
    return null;
  }

  static String? pesan(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return Validators.minLength(value, 10, fieldName: 'Pesan');
  }

  static String? cv(CvDocument? doc) {
    if (doc == null) return 'CV wajib dilampirkan';
    return _checkFile(doc, 'CV');
  }

  static String? dokumenTambahan(CvDocument? doc) {
    if (doc == null) return null;
    return _checkFile(doc, 'Dokumen tambahan');
  }

  static String? _checkFile(CvDocument doc, String label) {
    if (!allowedCvExtensions.contains(doc.extension)) {
      return 'Format $label harus PDF atau DOCX';
    }
    if (doc.sizeInBytes > maxCvBytes) {
      return 'Ukuran $label maksimal 5 MB';
    }
    return null;
  }

  static String? setuju(bool? value) =>
      value == true ? null : 'Centang pernyataan ini untuk melanjutkan';
}
