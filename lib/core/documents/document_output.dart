import 'dart:typed_data';

import 'package:printing/printing.dart';

/// Sends a finished PDF out of the application.
abstract interface class DocumentOutput {
  /// Opens the print dialog of the system. False when it cannot.
  Future<bool> printPdf(Uint8List bytes, String name);

  /// Lets the person keep or send the file. False when it cannot.
  Future<bool> sharePdf(Uint8List bytes, String name);
}

class SystemDocumentOutput implements DocumentOutput {
  const SystemDocumentOutput();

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
}
