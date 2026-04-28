import 'dart:io';

import 'package:saver_gallery/saver_gallery.dart';

import '../utils/timestamp_utils.dart';

/// Saves files into the OS Photos / Gallery. permission_handler must have
/// already secured photosAddOnly access before calling these.
class GalleryService {
  GalleryService._();
  static final GalleryService instance = GalleryService._();

  Future<bool> saveImage(File file, {String albumName = 'XpertScanner'}) async {
    final bytes = await file.readAsBytes();
    final result = await SaverGallery.saveImage(
      bytes,
      fileName: 'XpertScanner_${TimestampUtils.fileSafe()}.jpg',
      androidRelativePath: 'Pictures/XpertScanner',
      skipIfExists: false,
    );
    return result.isSuccess;
  }

  Future<int> saveAll(List<File> files) async {
    var ok = 0;
    for (final f in files) {
      if (await saveImage(f)) ok++;
    }
    return ok;
  }
}
