import 'package:flutter_doc_scanner/flutter_doc_scanner.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/utils/logger.dart';
import '../services/temp_image_service.dart';
import '../utils/scanner_constants.dart';

/// Bridges flutter_doc_scanner with our temp-buffer convention.
///
/// Returns absolute paths in `temporary_scanned_images/`. Callers should treat
/// these as ephemeral until Edit Scan saves them.
class ScannerRepository {
  ScannerRepository(this._tempImages);
  final TempImageService _tempImages;

  Future<List<String>> scan() async {
    try {
      final scanner = FlutterDocScanner();
      final dynamic result = await scanner.getScannedDocumentAsImages(
        page: ScannerConstants.maxPages,
      );

      final raw = _normaliseResult(result);
      if (raw.isEmpty) return const [];
      return _tempImages.intake(raw);
    } on AppException {
      rethrow;
    } catch (e, st) {
      AppLogger.e('Scanner failed', e, st);
      throw FailureMapper.map(e, st);
    }
  }

  /// flutter_doc_scanner returns a `Map` keyed 'Uri' on Android
  /// (a delimited string of paths) and 'pdfUri' on iOS.
  /// On both platforms when called via getScannedDocumentAsImages we expect
  /// a list of file URIs / paths. Be tolerant of API quirks.
  List<String> _normaliseResult(dynamic raw) {
    if (raw == null) return const [];
    if (raw is List) {
      return raw.whereType<String>().map(_stripFileScheme).toList();
    }
    if (raw is Map) {
      // Common shape on Android: { 'Uri': 'a.jpg,b.jpg' } or 'pdfUri'
      final value = raw['Uri'] ?? raw['uri'] ?? raw['images'] ?? raw['pdfUri'];
      if (value is String) {
        return value.split(',').map(_stripFileScheme).where((s) => s.isNotEmpty).toList();
      }
      if (value is List) {
        return value.whereType<String>().map(_stripFileScheme).toList();
      }
    }
    if (raw is String) {
      return raw.split(',').map(_stripFileScheme).where((s) => s.isNotEmpty).toList();
    }
    return const [];
  }

  String _stripFileScheme(String path) {
    final trimmed = path.trim();
    if (trimmed.startsWith('file://')) return trimmed.substring(7);
    return trimmed;
  }
}
