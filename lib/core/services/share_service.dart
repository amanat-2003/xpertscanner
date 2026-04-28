import 'dart:io';

import 'package:share_plus/share_plus.dart';

/// Wraps share_plus for typed sharing actions used by the Library tab.
class ShareService {
  ShareService._();
  static final ShareService instance = ShareService._();

  Future<void> sharePdf(File pdf, {String? subject}) async {
    await Share.shareXFiles(
      [XFile(pdf.path, mimeType: 'application/pdf')],
      subject: subject,
    );
  }

  Future<void> shareImages(List<File> images, {String? subject}) async {
    await Share.shareXFiles(
      images.map((f) => XFile(f.path, mimeType: 'image/jpeg')).toList(),
      subject: subject,
    );
  }
}
