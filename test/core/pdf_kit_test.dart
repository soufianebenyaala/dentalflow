import 'package:dentalflow/core/documents/pdf_kit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Arabic text with short vowels can be printed', () async {
    final kit = await PdfKit.loadArabic(rootBundle);
    for (final text in [
      'أُعدّ يوم 11 جانفي',
      'مُؤَكَّد',
      'آخِرُ أَيَّام',
      'إِنْجَاز ئِ',
      'أُ',
      'سِنّ أَماميّة، Dr Mansouri',
    ]) {
      final document = pw.Document()
        ..addPage(
          pw.Page(
            theme: kit.theme,
            textDirection: pw.TextDirection.rtl,
            build: (_) => kit.textOf(text),
          ),
        );
      expect(await document.save(), isNotEmpty, reason: text);
    }
  });
}
