import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Fonts, colors and logo of the printed documents.
class PdfKit {
  const PdfKit._(this.theme, this.logo);

  static const navy = PdfColor.fromInt(0xFF12304A);
  static const text = PdfColor.fromInt(0xFF1D2939);
  static const secondary = PdfColor.fromInt(0xFF667085);
  static const line = PdfColor.fromInt(0xFFDFE6EC);

  static const _logoRatio = 400 / 2383;

  final pw.ThemeData theme;
  final String logo;

  static Future<PdfKit> load(AssetBundle bundle) async {
    Future<pw.Font> font(String file) async =>
        pw.Font.ttf(await bundle.load('assets/fonts/$file.ttf'));
    return PdfKit._(
      pw.ThemeData.withFont(
        base: await font('PlusJakartaSans_400Regular'),
        bold: await font('PlusJakartaSans_700Bold'),
        fontFallback: [await font('IBMPlexSansArabic_400Regular')],
      ).copyWith(defaultTextStyle: const pw.TextStyle(color: text)),
      await bundle.loadString('assets/brand/logo.svg'),
    );
  }

  /// Arabic first, so that its digits and punctuation match its letters.
  static Future<PdfKit> loadArabic(AssetBundle bundle) async {
    Future<pw.Font> font(String file) async =>
        pw.Font.ttf(await bundle.load('assets/fonts/$file.ttf'));
    return PdfKit._(
      pw.ThemeData.withFont(
        base: await font('IBMPlexSansArabic_400Regular'),
        bold: await font('IBMPlexSansArabic_700Bold'),
        fontFallback: [await font('PlusJakartaSans_400Regular')],
      ),
      await bundle.loadString('assets/brand/logo.svg'),
    );
  }

  /// Short vowels after a letter with a hamza or a madda make the package that
  /// orders Arabic text fail, and the whole document with it. The word reads
  /// the same without them.
  static String _printable(String text) => text.replaceAllMapped(
    RegExp('([\u0622-\u0626])[\u064B-\u065F]+'),
    (match) => match[1]!,
  );

  /// Every text goes through here, above all one that a person wrote.
  ///
  /// A sentence whose isolated parts (see `isolate`) each keep their own order.
  /// The package only guesses one direction for a whole text, so every part is
  /// given to it apart.
  pw.Widget textOf(
    String text, {
    pw.TextStyle? style,
    pw.TextAlign? textAlign,
  }) => pw.RichText(
    textAlign: textAlign,
    text: pw.TextSpan(
      style: style,
      children: [
        for (final part in _printable(text).split(RegExp('[\u2066-\u2069]')))
          if (part.isNotEmpty) pw.TextSpan(text: part),
      ],
    ),
  );

  pw.Widget logoOf(double width) =>
      pw.SvgImage(svg: logo, width: width, height: width * _logoRatio);
}
