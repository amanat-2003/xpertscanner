import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../models/folder_model.dart';

/// CRUD for the `folders` Supabase table. Folders are pure metadata —
/// they have no on-disk representation since scans live flat at
/// `file_system/{scan_id}/`. The Finder UI is a projection over this
/// table plus LibraryProvider.scans.
class FinderRepository {
  final SupabaseClient _client;

  FinderRepository(this._client);

  String? get _currentUserId => _client.auth.currentUser?.id;

  /// Fetch all folders for the current user, ordered by creation time.
  Future<List<FolderModel>> fetchFolders() async {
    if (_currentUserId == null) return [];

    final data = await _client
        .from(AppConstants.foldersTable)
        .select()
        .eq('user_id', _currentUserId!)
        .order('created_at', ascending: true);

    return data.map((row) => FolderModel.fromJson(row)).toList();
  }

  /// Create a folder; returns the inserted row so the caller can use the
  /// generated id immediately (e.g. the folder picker pre-selects it).
  Future<FolderModel> createFolder(String folderName) async {
    final row = await _client
        .from(AppConstants.foldersTable)
        .insert({
          'folder_name': folderName,
          'user_id': _currentUserId,
        })
        .select()
        .single();

    return FolderModel.fromJson(row);
  }

  /// Delete a folder.
  ///
  /// - [moveContentsToRoot] = true → just delete the folder. The FK is
  ///   ON DELETE SET NULL, so all scans inside are silently re-parented
  ///   to root by Postgres.
  /// - [moveContentsToRoot] = false → delete the scans first (app-level,
  ///   non-atomic; if we crash between the two queries the worst case is
  ///   surviving root-orphans the user can re-delete).
  Future<void> deleteFolder(
    String folderId, {
    bool moveContentsToRoot = false,
  }) async {
    if (!moveContentsToRoot) {
      await _client
          .from(AppConstants.scansTable)
          .delete()
          .eq('user_id', _currentUserId!)
          .eq('folder_id', folderId);
    }

    await _client
        .from(AppConstants.foldersTable)
        .delete()
        .eq('user_id', _currentUserId!)
        .eq('id', folderId);
  }

  /// Rename a folder. Single UPDATE — scans don't store the name anymore,
  /// so they automatically reflect the new label everywhere it's resolved.
  Future<FolderModel> renameFolder(String folderId, String newName) async {
    final row = await _client
        .from(AppConstants.foldersTable)
        .update({'folder_name': newName})
        .eq('user_id', _currentUserId!)
        .eq('id', folderId)
        .select()
        .single();

    return FolderModel.fromJson(row);
  }
}
