import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

/// Sends a finished PDF out of the application.
abstract interface class DocumentOutput {
  /// Opens the print dialog of the system. False when it cannot.
  Future<bool> printPdf(Uint8List bytes, String name);

  /// Lets the person keep or send the file. False when it cannot.
  Future<bool> sharePdf(Uint8List bytes, String name);

  /// Prints a picture alone on its page.
  Future<bool> printImage(Uint8List bytes, String name);

  /// Lets the person keep or send any file. [name] has its extension.
  Future<bool> shareFile(Uint8List bytes, String name, String mimeType);

  /// The pages of a PDF as pictures, one after the other. Fails on a file that
  /// cannot be read.
  Stream<Uint8List> pagesOf(Uint8List pdf);
}

class SystemDocumentOutput implements DocumentOutput {
  const SystemDocumentOutput();

  /// Sharp enough to read a page zoomed twice.
  static const _screenDpi = 144.0;

  @override
  Future<bool> printPdf(Uint8List bytes, String name) async {
    try {
      // Closing the dialog without printing is not a failure.
      await Printing.layoutPdf(onLayout: (_) => bytes, name: name);
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> sharePdf(Uint8List bytes, String name) async {
    try {
      return await Printing.sharePdf(bytes: bytes, filename: '$name.pdf');
    } on Exception {
      return false;
    }
  }

  @override
  Future<bool> printImage(Uint8List bytes, String name) async {
    try {
      final image = pw.MemoryImage(bytes);
      final isWide = (image.width ?? 0) > (image.height ?? 0);
      final document = pw.Document(title: name)
        ..addPage(
          pw.Page(
            pageFormat: isWide ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(PdfPageFormat.cm),
            build: (_) => pw.Center(child: pw.Image(image)),
          ),
        );
      return await printPdf(await document.save(), name);
    } catch (_) {
      // The picture decoder reports a damaged file with errors too.
      return false;
    }
  }

  @override
  Future<bool> shareFile(Uint8List bytes, String name, String mimeType) async {
    try {
      final file = XFile.fromData(bytes, name: name, mimeType: mimeType);
      if (Platform.isAndroid || Platform.isIOS) {
        await SharePlus.instance.share(
          ShareParams(files: [file], fileNameOverrides: [name]),
        );
        return true;
      }
      final place = await getSaveLocation(suggestedName: name);
      // Closing the dialog is not a failure.
      if (place != null) await File(place.path).writeAsBytes(bytes);
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  Stream<Uint8List> pagesOf(Uint8List pdf) =>
      Printing.raster(pdf, dpi: _screenDpi).asyncMap((page) => page.toPng());
}
