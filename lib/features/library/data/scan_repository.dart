import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/constants/storage_paths.dart';
import '../../../core/constants/supabase_tables.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/failure_mapper.dart';
import '../../../core/services/file_system_service.dart';
import '../../../core/services/supabase_service.dart';
import 'scan_model.dart';

/// CRUD on public.scans plus the matching filesystem operations. The repo is
/// the only layer that knows both Supabase and the local filesystem are
/// involved — providers and views see one atomic API.
class ScanRepository {
  ScanRepository({
    required SupabaseService supabase,
    required FileSystemService fileSystem,
  })  : _supabase = supabase,
        _fs = fileSystem;

  final SupabaseService _supabase;
  final FileSystemService _fs;

  Future<List<Scan>> listForCurrentUser() async {
    final user = _supabase.currentUser;
    if (user == null) return const [];
    try {
      final rows = await _supabase.client
          .from(SupabaseTables.scans)
          .select()
          .eq('user_id', user.id)
          .order('scan_last_updatetime', ascending: false);
      return rows.map<Scan>((r) => Scan.fromJson(r)).toList();
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<Scan> insert({
    required String scanId,
    required String scanName,
    required String relativeScanPath,
    String? folderId,
    required int noOfPages,
    required List<String> pageNamesInOrder,
  }) async {
    final user = _supabase.currentUser;
    if (user == null) {
      throw const AuthException('Not signed in.');
    }
    try {
      final row = await _supabase.client.from(SupabaseTables.scans).insert({
        'scan_id': scanId,
        'user_id': user.id,
        'scan_name': scanName,
        'scan_path': relativeScanPath,
        'folder_id': folderId,
        'no_of_pages': noOfPages,
        'page_names_in_order': pageNamesInOrder,
      }).select().single();
      return Scan.fromJson(row);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<Scan> rename(String scanId, String newName) async {
    try {
      final row = await _supabase.client
          .from(SupabaseTables.scans)
          .update({'scan_name': newName})
          .eq('scan_id', scanId)
          .select()
          .single();
      return Scan.fromJson(row);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  /// Updates folder_id + scan_path together, then moves the FS directory.
  Future<Scan> moveScan({
    required Scan scan,
    String? newFolderId,
    String? newFolderDisplayName,
  }) async {
    try {
      final newRelative = _fs.buildRelativeScanPath(
        scanUuid: scan.scanId,
        folderDisplayName: newFolderDisplayName,
      );
      final oldAbs = await _fs.resolveAbsolute(scan.scanPath);
      final newAbs = await _fs.resolveAbsolute(newRelative);
      if (oldAbs != newAbs) {
        final oldDir = Directory(oldAbs);
        if (await oldDir.exists()) {
          await Directory(p.dirname(newAbs)).create(recursive: true);
          await oldDir.rename(newAbs);
        }
      }
      final row = await _supabase.client
          .from(SupabaseTables.scans)
          .update({
            'folder_id': newFolderId,
            'scan_path': newRelative,
          })
          .eq('scan_id', scan.scanId)
          .select()
          .single();
      return Scan.fromJson(row);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<void> delete(Scan scan) async {
    try {
      await _supabase.client
          .from(SupabaseTables.scans)
          .delete()
          .eq('scan_id', scan.scanId);
      final abs = await _fs.resolveAbsolute(scan.scanPath);
      await _fs.deleteDirectory(abs);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  Future<void> updatePages({
    required String scanId,
    required List<String> pageNamesInOrder,
  }) async {
    try {
      await _supabase.client.from(SupabaseTables.scans).update({
        'no_of_pages': pageNamesInOrder.length,
        'page_names_in_order': pageNamesInOrder,
      }).eq('scan_id', scanId);
    } catch (e, st) {
      throw FailureMapper.map(e, st);
    }
  }

  /// Returns absolute paths for every page file in [scan], in stored order.
  Future<List<File>> resolvePageFiles(Scan scan) async {
    final abs = await _fs.resolveAbsolute(scan.scanPath);
    return scan.pageNamesInOrder
        .map((name) => File(p.join(abs, name)))
        .toList();
  }

  /// Returns the most recent PDF file for [scan], or null if none.
  Future<File?> findLatestPdf(Scan scan) async {
    final abs = await _fs.resolveAbsolute(scan.scanPath);
    final pdfDir = Directory(p.join(abs, StoragePaths.pdfSubdir));
    if (!await pdfDir.exists()) return null;
    final pdfs = (await pdfDir.list().toList())
        .whereType<File>()
        .where((f) => f.path.toLowerCase().endsWith('.pdf'))
        .toList();
    if (pdfs.isEmpty) return null;
    pdfs.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
    return pdfs.first;
  }
}
