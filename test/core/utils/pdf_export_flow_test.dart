import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:xpertscanner/core/utils/file_utils.dart';
import 'package:xpertscanner/core/utils/pdf_export_flow.dart';
import 'package:xpertscanner/core/utils/pdf_generator.dart';
import 'package:xpertscanner/features/library/models/scan_model.dart';
import 'package:xpertscanner/features/library/providers/library_provider.dart';

import '../../helpers/fake_library_provider.dart';
import '../../helpers/fake_pdf_generator.dart';
import '../../helpers/path_provider_mock.dart';
import '../../helpers/scan_model_factory.dart';

/// Tests the user-facing contract of [PdfExportFlow.prepare] — the shared
/// rich PDF-export pipeline. Each test exercises one branch of the public
/// behavior end-to-end through the picker / overlay / persistence boundary
/// while mocking [PdfGenerator] so no real isolate is spawned.
///
/// Note: `path_provider`'s mock platform returns Futures that only resolve
/// in the real async zone, not in the FakeAsync zone used by `testWidgets`.
/// Tests therefore drive the helper through [tester.runAsync] for the
/// awaits that touch the filesystem.
void main() {
  late FakeLibraryProvider library;
  late FakePdfGenerator generator;
  late BuildContext capturedContext;

  setUp(() {
    setUpPathProviderMock();
    FileUtils.debugResetAppDocDir();
    library = FakeLibraryProvider();
    generator = FakePdfGenerator();
  });

  tearDown(() {
    tearDownPathProviderMock();
    FileUtils.debugResetAppDocDir();
  });

  /// Pumps a tiny host widget that captures a [BuildContext] for the test
  /// to feed to `PdfExportFlow.prepare` directly.
  Future<void> pumpHost(WidgetTester tester, {required ScanModel scan}) async {
    library.seed([scan]);
    await tester.pumpWidget(
      ChangeNotifierProvider<LibraryProvider>.value(
        value: library,
        child: MaterialApp(
          home: Builder(
            builder: (ctx) {
              capturedContext = ctx;
              return const Scaffold(body: SizedBox.expand());
            },
          ),
        ),
      ),
    );
  }

  /// Starts `PdfExportFlow.prepare` in the real-async zone (so path_provider
  /// awaits resolve) and returns a future the test can await once the flow
  /// has fully completed. Pumps the widget tree until the picker is visible.
  Future<Future<String?>> startFlow(
    WidgetTester tester,
    ScanModel scan,
  ) async {
    late Future<String?> resultFuture;
    await tester.runAsync(() async {
      resultFuture = PdfExportFlow.prepare(
        capturedContext,
        scan,
        pdfGenerator: generator.generate,
      );
      // Yield to let prepare reach `showModalBottomSheet`.
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pumpAndSettle();
    return resultFuture;
  }

  testWidgets('dismissed picker returns null and never invokes generator',
      (tester) async {
    await pumpHost(tester, scan: makeScan());
    final result = await startFlow(tester, makeScan());

    expect(find.text('Save PDF quality as'), findsOneWidget);

    // Tap the modal barrier outside the sheet.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    final path = await tester.runAsync(() => result);
    expect(path, isNull);
    expect(generator.calls, isEmpty);
  });

  testWidgets(
      'fast path: existing PDF at chosen quality shares immediately without overlay',
      (tester) async {
    const pdfFilename = '1234_compressed_high.pdf';
    final scan = makeScan(pdfFilename: pdfFilename);

    // Pre-create the scan dir + pdf file so the existsSync check passes.
    late String scanDirPath;
    await tester.runAsync(() async {
      scanDirPath = await FileUtils.scanDirPath(scan.id);
      Directory('$scanDirPath/pdf').createSync(recursive: true);
      File('$scanDirPath/pdf/$pdfFilename').writeAsBytesSync(
        [0x25, 0x50, 0x44, 0x46], // "%PDF"
      );
    });
    final expectedPath = '$scanDirPath/pdf/$pdfFilename';

    await pumpHost(tester, scan: scan);
    final result = await startFlow(tester, scan);

    // Picker is visible; High should be pre-selected (current quality).
    expect(find.text('Save PDF quality as'), findsOneWidget);
    expect(find.widgetWithText(Container, 'High'), findsWidgets);

    // Tap the Share confirm button to accept the default selection.
    await tester.tap(find.widgetWithText(InkWell, 'Share').first);
    await tester.pumpAndSettle();

    final path = await tester.runAsync(() => result);

    expect(path, expectedPath);
    expect(generator.calls, isEmpty,
        reason: 'fast path must not invoke generator');
    expect(library.updateScanCalls, isEmpty,
        reason: 'no regeneration => no DB update');
    // Overlay should never have appeared.
    expect(find.text('Generating PDF...'), findsNothing);
    expect(find.text('Generating PDF…'), findsNothing);
  });

  testWidgets('generation path: overlay shows compression status then assembly, then persists',
      (tester) async {
    final scan = makeScan();

    await pumpHost(tester, scan: scan);
    final result = await startFlow(tester, scan);

    // Tap Share to accept default quality. The helper invokes generator,
    // which suspends inside its `_proceed` completer.
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(InkWell, 'Share').first);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    // Use timed pump rather than pumpAndSettle — the overlay's pulsing
    // icon animation repeats forever and would deadlock pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 300));

    expect(generator.calls, hasLength(1));
    expect(generator.lastCall.quality, PdfQuality.high);
    expect(generator.lastCall.imagePaths, hasLength(2));

    // Emit a compression tick, pump, and assert the overlay text.
    await tester.runAsync(() async {
      generator.emitCompressionProgress(1, 2);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(find.text('Compressing images (1 / 2)'), findsOneWidget);

    // Release generate() so the helper transitions to assembly phase.
    await tester.runAsync(() async {
      generator.proceedToAssembly();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();
    expect(find.text('Generating PDF…'), findsOneWidget);

    // Complete the isolate with a fake success path.
    const newPath = '/tmp/whatever/pdf/9999_compressed_high.pdf';
    await tester.runAsync(() async {
      generator.completeWithSuccess(newPath);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump(const Duration(milliseconds: 300));

    final path = await tester.runAsync(() => result);
    expect(path, newPath);

    // Overlay torn down.
    expect(find.text('Compressing images (1 / 2)'), findsNothing);
    expect(find.text('Generating PDF…'), findsNothing);

    // updateScan called once with the new filename.
    expect(library.updateScanCalls, hasLength(1));
    expect(
      library.updateScanCalls.single.pdfFilename,
      '9999_compressed_high.pdf',
    );
  });

  testWidgets('cancel during compression returns null without DB update or share',
      (tester) async {
    final scan = makeScan();

    await pumpHost(tester, scan: scan);
    final result = await startFlow(tester, scan);

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(InkWell, 'Share').first);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    // Overlay is visible. Emit a progress tick so we're "mid-compression".
    await tester.runAsync(() async {
      generator.emitCompressionProgress(1, 2);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(find.text('Compressing images (1 / 2)'), findsOneWidget);

    // Tap Cancel on the overlay. This flips cancelled=true. Generator is
    // still suspended on _proceed; release it so it observes isCancelled.
    await tester.tap(find.text('Cancel'));
    await tester.pump();

    await tester.runAsync(() async {
      generator.proceedToAssembly();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    final path = await tester.runAsync(() => result);
    expect(path, isNull);

    // No persistence and no overlay leakage.
    expect(library.updateScanCalls, isEmpty);
    expect(find.text('Generating PDF…'), findsNothing);
    expect(find.text('Compressing images (1 / 2)'), findsNothing);
    // No error snackbar — plain cancel is silent.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('cancel during assembly kills isolate and returns null',
      (tester) async {
    final scan = makeScan();

    await pumpHost(tester, scan: scan);
    final result = await startFlow(tester, scan);

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(InkWell, 'Share').first);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    // Proceed past compression to the assembly phase.
    await tester.runAsync(() async {
      generator.proceedToAssembly();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();
    expect(find.text('Generating PDF…'), findsOneWidget);

    // Tap Cancel — helper calls isolate.cancel() which completes the result
    // future with failure 'Cancelled by user'. Helper should treat that as
    // a silent cancellation.
    await tester.tap(find.text('Cancel'));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    final path = await tester.runAsync(() => result);
    expect(path, isNull);

    expect(library.updateScanCalls, isEmpty);
    expect(find.text('Generating PDF…'), findsNothing);
    // Cancel is silent — no error snackbar.
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('generator failure surfaces via ErrorHandler snackbar and returns null',
      (tester) async {
    final scan = makeScan();

    await pumpHost(tester, scan: scan);
    final result = await startFlow(tester, scan);

    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(InkWell, 'Share').first);
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      generator.proceedToAssembly();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump();

    await tester.runAsync(() async {
      generator.completeWithFailure('Disk full');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    });
    await tester.pump(const Duration(milliseconds: 300));

    final path = await tester.runAsync(() => result);
    expect(path, isNull);

    expect(library.updateScanCalls, isEmpty);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Disk full'), findsOneWidget);
  });
}
