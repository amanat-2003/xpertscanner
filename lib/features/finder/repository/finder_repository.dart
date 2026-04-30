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

  /// Delete a folder. If [moveContentsToRoot] is true, all scans inside are
  /// moved to root (Supabase rows updated) before the folder itself is
  /// removed. Otherwise the folder must be empty.
  Future<void> deleteFolder(
    String folderName, {
    bool moveContentsToRoot = false,
  }) async {
    final fsDir = await FileUtils.fileSystemDir;
    final folderPath = '${fsDir.path}/$folderName';
    final dir = Directory(folderPath);

    if (dir.existsSync()) {
      final scanDirs = dir
          .listSync()
          .whereType<Directory>()
          .toList();

      if (scanDirs.isNotEmpty && !moveContentsToRoot) {
        throw Exception(
          'Folder is not empty. Move or delete its scans first.',
        );
      }

      if (moveContentsToRoot) {
        for (final scanDir in scanDirs) {
          final scanUuid = scanDir.path.split('/').last;
          final newDir = '${fsDir.path}/$scanUuid';

          await FileUtils.ensureDir(newDir);
          // Move every entity (images + pdf/ + thumbnail/ subdirs).
          for (final e in scanDir.listSync()) {
            final name = e.path.split('/').last;
            if (e is Directory) {
              await FileUtils.ensureDir('$newDir/$name');
              for (final f in e.listSync().whereType<File>()) {
                await FileUtils.moveFile(
                  f.path,
                  '$newDir/$name/${f.path.split('/').last}',
                );
              }
              await e.delete(recursive: true);
            } else if (e is File) {
              await FileUtils.moveFile(e.path, '$newDir/$name');
            }
          }
          await scanDir.delete(recursive: true);

          // Update Supabase scan row to root path.
          await _client
              .from(AppConstants.scansTable)
              .update({
                'scan_path': '${AppConstants.fileSystemDir}/$scanUuid',
                'folder_name': null,
                'updated_at': DateTime.now().toIso8601String(),
              })
              .eq('user_id', _currentUserId!)
              .eq('scan_path',
                  '${AppConstants.fileSystemDir}/$folderName/$scanUuid');
        }
      }

      if (dir.existsSync()) await dir.delete(recursive: true);
    }

    // Delete from Supabase.
    await _client
        .from(AppConstants.foldersTable)
        .delete()
        .eq('user_id', _currentUserId!)
        .eq('folder_name', folderName);
  }

  /// Rename a folder on disk + update all scan rows that point to it.
  Future<void> renameFolder(String oldName, String newName) async {
    if (oldName == newName) return;

    final fsDir = await FileUtils.fileSystemDir;
    final oldPath = '${fsDir.path}/$oldName';
    final newPath = '${fsDir.path}/$newName';

    final oldDir = Directory(oldPath);
    if (!oldDir.existsSync()) {
      throw Exception('Folder not found.');
    }
    if (Directory(newPath).existsSync()) {
      throw Exception('A folder with that name already exists.');
    }
    await oldDir.rename(newPath);

    // Update folders row.
    await _client
        .from(AppConstants.foldersTable)
        .update({'folder_name': newName})
        .eq('user_id', _currentUserId!)
        .eq('folder_name', oldName);

    // Update every scan row that lived under that folder.
    final scans = await _client
        .from(AppConstants.scansTable)
        .select('id, scan_path')
        .eq('user_id', _currentUserId!)
        .eq('folder_name', oldName);

    for (final row in scans) {
      final scanUuid = (row['scan_path'] as String).split('/').last;
      await _client
          .from(AppConstants.scansTable)
          .update({
            'folder_name': newName,
            'scan_path':
                '${AppConstants.fileSystemDir}/$newName/$scanUuid',
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', row['id'] as String);
    }
  }
}
