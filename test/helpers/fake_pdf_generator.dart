import 'dart:async';

import 'package:xpertscanner/core/utils/isolate_helper.dart';
import 'package:xpertscanner/core/utils/pdf_export_flow.dart';
import 'package:xpertscanner/core/utils/pdf_generator.dart';

/// A controllable stand-in for [PdfGenerator.generate]. Matches the
/// [PdfGenerateFn] typedef, records each call's arguments, exposes the
/// captured [onCompressionProgress] / [isCancelled] callbacks for
/// test-driven invocation, and lets tests resolve or fail the isolate
/// future at the moment of their choosing.
///
/// The fake suspends inside `generate` on a [Completer] called [_proceed]
/// — tests advance the flow phase-by-phase by calling
/// [emitCompressionProgress] (zero or more times) then [proceedToAssembly].
/// This lets a test pump frames between phases to assert the overlay's
/// status text at each step without races.
class FakePdfGenerator {
  final List<GenerateCall> calls = [];
  Completer<IsolateResult<String>>? _pending;
  Completer<void>? _proceed;

  Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required PdfQuality quality,
    required String outputDir,
    void Function(int done, int total)? onCompressionProgress,
    bool Function()? isCancelled,
  }) async {
    final call = GenerateCall(
      imagePaths: imagePaths,
      quality: quality,
      outputDir: outputDir,
      onCompressionProgress: onCompressionProgress,
      isCancelled: isCancelled,
    );
    calls.add(call);

    _proceed = Completer<void>();
    await _proceed!.future;

    // Mirror PdfGenerator's behavior: throw StateError if cancelled during
    // compression (before spawning the isolate).
    if (isCancelled?.call() == true) {
      throw StateError('PDF generation cancelled');
    }

    _pending = Completer<IsolateResult<String>>();
    return CancellableIsolate<String>.forTesting(_pending!);
  }

  /// Test-controlled compression progress emission. Call from inside
  /// `tester.runAsync` so the listening overlay rebuilds.
  void emitCompressionProgress(int done, int total) {
    lastCall.onCompressionProgress?.call(done, total);
  }

  /// Release the suspended `generate` so it returns its [CancellableIsolate]
  /// handle. After this the helper transitions to the assembly phase
  /// (`"Generating PDF…"`) and awaits [completeWithSuccess] /
  /// [completeWithFailure].
  void proceedToAssembly() {
    _proceed!.complete();
  }

  bool get hasPending => _pending != null && !_pending!.isCompleted;

  /// Manually resolve the isolate's `result` future with success.
  void completeWithSuccess(String path) {
    _pending!.complete(IsolateResult<String>.success(path));
  }

  /// Manually resolve the isolate's `result` future with failure (error path).
  void completeWithFailure(String error) {
    _pending!.complete(IsolateResult<String>.failure(error));
  }

  GenerateCall get lastCall => calls.last;
}

class GenerateCall {
  final List<String> imagePaths;
  final PdfQuality quality;
  final String outputDir;
  final void Function(int done, int total)? onCompressionProgress;
  final bool Function()? isCancelled;

  GenerateCall({
    required this.imagePaths,
    required this.quality,
    required this.outputDir,
    required this.onCompressionProgress,
    required this.isCancelled,
  });
}
