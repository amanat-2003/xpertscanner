import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Result wrapper for cancellable isolate work.
class IsolateResult<T> {
  final T? data;
  final String? error;

  const IsolateResult.success(this.data) : error = null;
  const IsolateResult.failure(this.error) : data = null;

  bool get isSuccess => error == null;
}

/// A handle to a running isolate that can be killed.
class CancellableIsolate<T> {
  final Isolate? _isolate;
  final Completer<IsolateResult<T>> _completer;

  CancellableIsolate._(this._isolate, this._completer);

  /// Test-only handle that wraps a [Completer] without spawning a real isolate.
  /// Used by widget tests to control completion/cancellation timing.
  @visibleForTesting
  CancellableIsolate.forTesting(Completer<IsolateResult<T>> completer)
      : _isolate = null,
        _completer = completer;

  /// Await the isolate's result.
  Future<IsolateResult<T>> get result => _completer.future;

  /// Kill the isolate immediately. The future completes with a failure.
  void cancel() {
    _isolate?.kill(priority: Isolate.immediate);
    if (!_completer.isCompleted) {
      _completer.complete(const IsolateResult.failure('Cancelled by user'));
    }
  }

  /// Spawn a cancellable isolate that runs [work].
  ///
  /// [work] receives a [SendPort] and must send exactly one
  /// [IsolateResult<T>] back before returning.
  static Future<CancellableIsolate<T>> spawn<T>(
    void Function(SendPort sendPort) work,
  ) async {
    final completer = Completer<IsolateResult<T>>();
    final receivePort = ReceivePort();

    // Listen for the single result message.
    receivePort.listen((message) {
      if (!completer.isCompleted) {
        completer.complete(message as IsolateResult<T>);
      }
      receivePort.close();
    });

    final isolate = await Isolate.spawn(work, receivePort.sendPort);

    // If the isolate errors out before sending a result.
    isolate.addErrorListener(receivePort.sendPort);

    return CancellableIsolate._(isolate, completer);
  }
}
