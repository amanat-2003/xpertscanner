import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/error/app_exception.dart';
import '../../../core/isolates/isolate_handle.dart';
import '../data/pdf_repository.dart';
import '../isolate/pdf_isolate_payload.dart';

/// Drives a single PDF generation lifecycle. One instance is short-lived —
/// it is created at Edit Scan save time and disposed when the dialog closes.
class PdfGenerationProvider extends ChangeNotifier {
  PdfGenerationProvider({required PdfRepository repository})
      : _repository = repository;

  final PdfRepository _repository;
  IsolateHandle? _handle;
  StreamSubscription<dynamic>? _sub;

  PdfProgress? _progress;
  String? _resultPath;
  Object? _error;
  bool _running = false;
  bool _cancelled = false;

  PdfProgress? get progress => _progress;
  String? get resultPath => _resultPath;
  Object? get error => _error;
  bool get running => _running;
  bool get cancelled => _cancelled;

  /// Generates a PDF and resolves to the absolute path on success.
  /// Throws [CancelledException] if `cancel()` is invoked, [PdfException]
  /// on isolate failure.
  Future<String> generate(PdfIsolatePayload payload) async {
    if (_running) {
      throw const PdfException('PDF generation already in progress.');
    }
    _reset();
    _running = true;
    notifyListeners();

    final completer = Completer<String>();
    final handle = await _repository.spawnPdfGeneration(payload);
    _handle = handle;

    _sub = handle.messages.listen((event) async {
      if (event is PdfProgress) {
        _progress = event;
        notifyListeners();
      } else if (event is PdfDone) {
        _resultPath = event.filePath;
        _running = false;
        notifyListeners();
        if (!completer.isCompleted) completer.complete(event.filePath);
        await _cleanupHandle();
      } else if (event is PdfError) {
        _error = PdfException(event.message);
        _running = false;
        notifyListeners();
        if (!completer.isCompleted) {
          completer.completeError(_error!);
        }
        await _cleanupHandle();
      }
    });

    return completer.future;
  }

  /// Kills the isolate. The active `generate()` Future completes with
  /// [CancelledException]. Also deletes a partial output file if present.
  Future<void> cancel() async {
    if (!_running) return;
    _cancelled = true;
    _running = false;
    _handle?.kill();
    if (_resultPath != null) {
      try {
        final f = File(_resultPath!);
        if (await f.exists()) await f.delete();
      } catch (_) {/* best-effort cleanup */}
    }
    notifyListeners();
    await _cleanupHandle();
  }

  Future<void> _cleanupHandle() async {
    await _sub?.cancel();
    _sub = null;
    _handle?.dispose();
    _handle = null;
  }

  void _reset() {
    _progress = null;
    _resultPath = null;
    _error = null;
    _cancelled = false;
  }

  @override
  void dispose() {
    _handle?.kill();
    _sub?.cancel();
    super.dispose();
  }
}
