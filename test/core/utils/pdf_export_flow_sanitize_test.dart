import 'package:flutter_test/flutter_test.dart';
import 'package:xpertscanner/core/utils/pdf_export_flow.dart';

/// Unit tests for [PdfExportFlow.sanitizeFilenameForSave] — the pure helper
/// that turns a user-facing Scan name into a filesystem-safe basename for
/// the "Save PDF to device" system save dialog.
///
/// Pure function, no platform or async dependencies — runs as a plain
/// flutter unit test.
void main() {
  group('sanitizeFilenameForSave', () {
    test('clean input passes through unchanged', () {
      expect(PdfExportFlow.sanitizeFilenameForSave('My Scan'), 'My Scan');
      expect(
        PdfExportFlow.sanitizeFilenameForSave('Invoice 2026-01'),
        'Invoice 2026-01',
      );
      expect(
        PdfExportFlow.sanitizeFilenameForSave('hello_world.draft'),
        'hello_world.draft',
      );
    });

    test('replaces each illegal-character class with a single underscore', () {
      expect(PdfExportFlow.sanitizeFilenameForSave('a/b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a:b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a*b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a?b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a"b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a<b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a>b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a|b'), 'a_b');
    });

    test('replaces control characters', () {
      expect(PdfExportFlow.sanitizeFilenameForSave('a\u0000b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a\u0009b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a\u000Ab'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a\u001Fb'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a\u007Fb'), 'a_b');
    });

    test('collapses runs of illegal characters into a single underscore', () {
      expect(PdfExportFlow.sanitizeFilenameForSave('a///b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('a/:*?b'), 'a_b');
      expect(PdfExportFlow.sanitizeFilenameForSave('foo<>|bar'), 'foo_bar');
    });

    test('trims leading and trailing spaces and dots', () {
      expect(PdfExportFlow.sanitizeFilenameForSave('  hello  '), 'hello');
      expect(PdfExportFlow.sanitizeFilenameForSave('...hello...'), 'hello');
      expect(PdfExportFlow.sanitizeFilenameForSave(' . hello . '), 'hello');
      expect(
        PdfExportFlow.sanitizeFilenameForSave(' Invoice. '),
        'Invoice',
      );
    });

    test('preserves spaces in the middle of the name', () {
      expect(
        PdfExportFlow.sanitizeFilenameForSave('Hello World'),
        'Hello World',
      );
    });

    test('preserves dots in the middle of the name', () {
      expect(
        PdfExportFlow.sanitizeFilenameForSave('hello.world.draft'),
        'hello.world.draft',
      );
    });

    test('returns "Scan" for empty input', () {
      expect(PdfExportFlow.sanitizeFilenameForSave(''), 'Scan');
    });

    test('returns "Scan" when input sanitises to empty (all dots or spaces)',
        () {
      expect(PdfExportFlow.sanitizeFilenameForSave('   '), 'Scan');
      expect(PdfExportFlow.sanitizeFilenameForSave('....'), 'Scan');
      expect(PdfExportFlow.sanitizeFilenameForSave(' . . . '), 'Scan');
    });

    test('enforces the 200-character cap', () {
      final longInput = 'a' * 250;
      final result = PdfExportFlow.sanitizeFilenameForSave(longInput);
      expect(result.length, 200);
      expect(result, 'a' * 200);
    });

    test('preserves Unicode: accents, CJK and emoji', () {
      expect(
        PdfExportFlow.sanitizeFilenameForSave('Résumé'),
        'Résumé',
      );
      expect(
        PdfExportFlow.sanitizeFilenameForSave('文档扫描'),
        '文档扫描',
      );
      expect(
        PdfExportFlow.sanitizeFilenameForSave('Scan 📄'),
        'Scan 📄',
      );
      expect(
        PdfExportFlow.sanitizeFilenameForSave('Café/Menu'),
        'Café_Menu',
      );
    });

    test('Unicode 200-codepoint cap does not split a surrogate pair', () {
      // Emoji at position 200 is a non-BMP codepoint (surrogate pair in
      // UTF-16). Capping by code units would split it; capping by runes
      // should drop it cleanly.
      final input = 'a' * 199 + '📄' + 'b';
      final result = PdfExportFlow.sanitizeFilenameForSave(input);
      // Result is 199 'a's + emoji (which fits within the 200-codepoint
      // cap), then 'b' is dropped.
      expect(result.runes.length, 200);
      expect(result.endsWith('📄'), isTrue);
    });
  });
}
