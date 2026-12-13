import 'package:file_picker/file_picker.dart';

import '../models/cv_document.dart';

class CvPicker {
  CvPicker._();

  static Future<CvDocument?> pickCv() async {

    final file = await FilePicker.pickFile();
    if (file == null) return null;

    final bytes = await file.readAsBytes();
    return CvDocument(
      name: file.name,
      sizeInBytes: bytes.length,
      bytes: bytes,
    );
  }
}
