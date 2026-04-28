import '../../../core/constants/supabase_tables.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/services/file_system_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/utils/uuid_generator.dart';
import '../../library/data/scan_model.dart';
import 'folder_model.dart';
import 'package:path/path.dart' as p;
import 'dart:io';

/// Reads + mutates folders and routes scan queries through Supabase.
///
/// Folder display_name doubles as the FS directory name (plan D1), so any
/// rename here must also rename the directory.
class FinderRepository {
  FinderRepository({
    required SupabaseService supabase,
    required FileSystemService fileSystem,
  })  : _supabase = supabase,
        _fs = fileSystem;

  final SupabaseService _supabase;
  final FileSystemService _fs;

  Future<List<Folder>> listFolders() async {
    final user = _supabase.currentUser;
    if (user == null) return const [];
    try {
      final rows = await _supabase.client
          .from(SupabaseTables.folders)
          .select()
          .eq('user_id', user.id)
          .order('display_name', ascending: true);
      return rows.map<Folder>((r) => Folder.fromJson(r)).toList();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<List<Scan>> listScansAtRoot() async {
    final user = _supabase.currentUser;
    if (user == null) return const [];
    try {
      final rows = await _supabase.client
          .from(SupabaseTables.scans)
          .select()
          .eq('user_id', user.id)
          .filter('folder_id', 'is', null)
          .order('scan_last_updatetime', ascending: false);
      return rows.map<Scan>((r) => Scan.fromJson(r)).toList();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<List<Scan>> listScansInFolder(String folderId) async {
    final user = _supabase.currentUser;
    if (user == null) return const [];
    try {
      final rows = await _supabase.client
          .from(SupabaseTables.scans)
          .select()
          .eq('user_id', user.id)
          .eq('folder_id', folderId)
          .order('scan_last_updatetime', ascending: false);
      return rows.map<Scan>((r) => Scan.fromJson(r)).toList();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<Folder> createFolder(String displayName) async {
    final user = _supabase.currentUser;
    if (user == null) {
      throw const AuthException('Not signed in.');
    }
    try {
      final folderId = UuidGenerator.v4();
      final row = await _supabase.client
          .from(SupabaseTables.folders)
          .insert({
            'folder_id': folderId,
            'user_id': user.id,
            'display_name': displayName,
          })
          .select()
          .single();
      // Create the matching FS directory eagerly.
      final root = await _fs.fileSystemRoot();
      final dir = Directory(p.join(root.path, displayName));
      if (!await dir.exists()) await dir.create(recursive: true);
      return Folder.fromJson(row);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<void> deleteFolder(Folder folder) async {
    try {
      await _supabase.client
          .from(SupabaseTables.folders)
          .delete()
          .eq('folder_id', folder.folderId);
      final root = await _fs.fileSystemRoot();
      await _fs.deleteDirectory(p.join(root.path, folder.displayName));
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }
}
