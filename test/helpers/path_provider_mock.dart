import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// Replace [PathProviderPlatform.instance] with a handler that hands out a
/// fresh per-test temp directory. Call from `setUp` and pair with
/// [tearDownPathProviderMock] for cleanup.
late Directory _tempRoot;
PathProviderPlatform? _originalInstance;

void setUpPathProviderMock() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _tempRoot = Directory.systemTemp.createTempSync('xs_test_');
  _originalInstance = PathProviderPlatform.instance;
  PathProviderPlatform.instance = _FakePathProviderPlatform(_tempRoot.path);
}

Directory get pathProviderTempRoot => _tempRoot;

void tearDownPathProviderMock() {
  if (_originalInstance != null) {
    PathProviderPlatform.instance = _originalInstance!;
    _originalInstance = null;
  }
  if (_tempRoot.existsSync()) {
    _tempRoot.deleteSync(recursive: true);
  }
}

class _FakePathProviderPlatform extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String _root;
  _FakePathProviderPlatform(this._root);

  @override
  Future<String?> getApplicationDocumentsPath() async => _root;

  @override
  Future<String?> getApplicationSupportPath() async => _root;

  @override
  Future<String?> getTemporaryPath() async => _root;

  @override
  Future<String?> getApplicationCachePath() async => _root;

  @override
  Future<String?> getDownloadsPath() async => _root;

  @override
  Future<String?> getLibraryPath() async => _root;

  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async =>
      <String>[_root];

  @override
  Future<List<String>?> getExternalCachePaths() async => <String>[_root];

  @override
  Future<String?> getExternalStoragePath() async => _root;
}
