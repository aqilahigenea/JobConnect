import 'dart:typed_data';

class CvDocument {
  final String name;
  final int sizeInBytes;
  final Uint8List? bytes;

  const CvDocument({
    required this.name,
    required this.sizeInBytes,
    this.bytes,
  });

  String get extension {
    final dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  String get sizeLabel {
    if (sizeInBytes >= 1024 * 1024) {
      final mb = sizeInBytes / (1024 * 1024);
      return '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
    }
    return '${(sizeInBytes / 1024).round()} KB';
  }
}
