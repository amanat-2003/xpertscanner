import 'dart:isolate';

import 'isolate_handle.dart';

/// Generic spawner for cancellable background work.
///
/// Per AI_GUIDELINES, we cannot use `compute` / `Isolate.run` because we need
/// to kill the isolate when the user dismisses the loading dialog.
class IsolateManager {
  IsolateManager._();

  /// Spawns [entryPoint], which must accept an [IsolateBootstrap] payload.
  ///
  /// Use the returned [IsolateHandle] to listen to messages (typically the
  /// isolate's first message will be its own SendPort, followed by progress
  /// and result messages).
  static Future<IsolateHandle> spawn<T>({
    required void Function(IsolateBootstrap<T> payload) entryPoint,
    required T payload,
  }) async {
    final receivePort = ReceivePort();
    final bootstrap = IsolateBootstrap<T>(
      sendPort: receivePort.sendPort,
      payload: payload,
    );
    final isolate = await Isolate.spawn<IsolateBootstrap<T>>(
      entryPoint,
      bootstrap,
      errorsAreFatal: true,
    );
    return IsolateHandle.build(isolate: isolate, receivePort: receivePort);
  }
}

/// Bootstrap payload sent to the isolate entry point. Contains the SendPort
/// the isolate writes back through plus the typed payload it needs to work.
class IsolateBootstrap<T> {
  const IsolateBootstrap({required this.sendPort, required this.payload});
  final SendPort sendPort;
  final T payload;
}
