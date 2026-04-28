import 'dart:async';
import 'dart:isolate';

/// Thin handle returned by [IsolateManager.spawn].
///
/// Encapsulates the [Isolate], its [ReceivePort], and a broadcast stream of
/// messages so callers can listen multiple times. Always call [dispose] when
/// the consumer no longer cares (e.g. provider's dispose()).
class IsolateHandle {
  IsolateHandle._({
    required Isolate isolate,
    required ReceivePort receivePort,
    required Stream<dynamic> stream,
  })  : _isolate = isolate,
        _receivePort = receivePort,
        _stream = stream;

  final Isolate _isolate;
  final ReceivePort _receivePort;
  final Stream<dynamic> _stream;
  bool _killed = false;

  Stream<dynamic> get messages => _stream;
  bool get isKilled => _killed;

  /// Hard-kills the isolate. Safe to call multiple times.
  void kill() {
    if (_killed) return;
    _killed = true;
    _isolate.kill(priority: Isolate.immediate);
    _receivePort.close();
  }

  /// Closes only the receive port; useful when the isolate exits normally
  /// and we want to release the port without hard-killing.
  void dispose() {
    if (_killed) return;
    _killed = true;
    _receivePort.close();
  }

  static IsolateHandle build({
    required Isolate isolate,
    required ReceivePort receivePort,
  }) {
    return IsolateHandle._(
      isolate: isolate,
      receivePort: receivePort,
      stream: receivePort.asBroadcastStream(),
    );
  }
}
