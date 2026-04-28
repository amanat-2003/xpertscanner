import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';

/// Manages local file-system browsing and custom folder CRUD in Supabase.
class FinderRepository {
  final SupabaseClient _client;

  FinderRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  // ── Local file-system operations ──

  /// List the immediate contents of file_system/ directory.
  /// Returns a map with 'folders' (Directory list) and 'scanDirs' (Directory list).
  Future<Map<String, List<Directory>>> listFileSystemRoot() async {
    final fsDir = await FileUtils.fileSystemDir;
    final entities = fsDir.listSync();

    final folders = <Directory>[];
    final scanDirs = <Directory>[];

    for (final entity in entities) {
      if (entity is Directory) {
        // A custom folder contains sub-directories (scan UUID dirs).
        // A scan UUID dir contains image files directly.
        final subItems = entity.listSync();
        final hasImages = subItems.any(
          (e) =>
              e is File &&
              (e.path.endsWith('.jpeg') ||
                  e.path.endsWith('.jpg') ||
                  e.path.endsWith('.png')),
        );

        if (hasImages) {
          scanDirs.add(entity);
        } else {
          folders.add(entity);
        }
      }
    }

    return {'folders': folders, 'scanDirs': scanDirs};
  }

  /// List scan directories inside a custom folder.
  Future<List<Directory>> listFolderContents(String folderPath) async {
    return FileUtils.listSubDirs(folderPath);
  }

  // ── Supabase folder operations ──

  /// Fetch all folder names for the current user.
  Future<List<String>> fetchFolderNames() async {
    if (_currentUserId == null) return [];

    final data = await _client
        .from(AppConstants.foldersTable)
        .select('folder_name')
        .eq('user_id', _currentUserId!)
        .order('created_at', ascending: true);

    return data.map((row) => row['folder_name'] as String).toList();
  }

  /// Create a custom folder in both file system and Supabase.
  Future<void> createFolder(String folderName) async {
    // Create on disk.
    final fsDir = await FileUtils.fileSystemDir;
    await FileUtils.ensureDir('${fsDir.path}/$folderName');

    // Create in Supabase.
    await _client.from(AppConstants.foldersTable).insert({
      'folder_name': folderName,
      'user_id': _currentUserId,
    });
  }

  /// Delete a custom folder (must be empty).
  Future<void> deleteFolder(String folderName) async {
    final fsDir = await FileUtils.fileSystemDir;
    final folderPath = '${fsDir.path}/$folderName';
    final dir = Directory(folderPath);

    if (dir.existsSync()) {
      final contents = dir.listSync();
      if (contents.isNotEmpty) {
        throw Exception('Folder is not empty. Move or delete its scans first.');
      }
      await dir.delete();
    }

    // Delete from Supabase.
    await _client
        .from(AppConstants.foldersTable)
        .delete()
        .eq('user_id', _currentUserId!)
        .eq('folder_name', folderName);
  }
}
