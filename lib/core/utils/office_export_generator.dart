import 'dart:io';
import 'package:docx_creator/docx_creator.dart';
import 'package:image/image.dart' as img;
import 'package:open_xml/open_xml.dart';
import 'package:file/local.dart';
import '../constants/app_constants.dart';
import 'isolate_helper.dart';

enum OfficeExportFormat {
  word('Word Document', '.docx'),
  powerpoint('PowerPoint', '.pptx');

  final String label;
  final String extension;
  const OfficeExportFormat(this.label, this.extension);
}

class OfficeExportGenerator {
  OfficeExportGenerator._();

  static Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required OfficeExportFormat format,
    required String outputDir,
    required String baseFilename,
    bool Function()? isCancelled,
  }) async {
    return CancellableIsolate.spawn<String>((sendPort) async {
      try {
        final outputPath = '$outputDir/$baseFilename${format.extension}';

        if (format == OfficeExportFormat.word) {
          var builder = docx();
          for (var i = 0; i < imagePaths.length; i++) {
            final path = imagePaths[i];
            final bytes = await File(path).readAsBytes();
            
            // Calculate proper dimensions to maintain aspect ratio and fit A4 page
            final image = img.decodeImage(bytes);
            double width = AppConstants.wordExportPageWidth;
            double height = AppConstants.wordExportPageHeight;
            if (image != null) {
              final aspect = image.width / image.height;
              height = width / aspect;
              if (height > AppConstants.wordExportPageHeight) {
                height = AppConstants.wordExportPageHeight;
                width = height * aspect;
              }
            }

            builder = builder.image(DocxImage(
              bytes: bytes,
              extension: path.split('.').last,
              width: width,
              height: height,
            ));
            // Add a page break after every image except the last one.
            if (i < imagePaths.length - 1) {
              builder = builder.pageBreak();
            }
          }
          final doc = builder.build();
          await DocxExporter().exportToFile(doc, outputPath);
        } else if (format == OfficeExportFormat.powerpoint) {
          const fs = LocalFileSystem();
          final pres = await Presentation.create(fs);
          for (var i = 0; i < imagePaths.length; i++) {
            final slide = pres.addSlide();
            slide.setBackground(
              ImageBackground(
                imagePaths[i],
                mode: ImageStretchMode(), // stretches to fill the slide
              ),
            );
          }
          await pres.save(fs.file(outputPath));
        }

        sendPort.send(IsolateResult.success(outputPath));
      } catch (e) {
        sendPort.send(IsolateResult.failure(e.toString()));
      }
    });
  }
}
