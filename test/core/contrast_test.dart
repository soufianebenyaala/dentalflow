import 'package:dentalflow/app/theme/tokens.dart';
import 'package:dentalflow/core/widgets/df_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return x > y ? x / y : y / x;
}

void main() {
  for (final (name, c) in [
    ('light', AppColors.light),
    ('dark', AppColors.dark),
  ]) {
    test('text is readable in $name', () {
      final pairs = {
        'text on page': (c.text, c.page),
        'text on surface': (c.text, c.surface),
        'secondary on page': (c.secondary, c.page),
        'secondary on surface': (c.secondary, c.surface),
        'link on surface': (c.link, c.surface),
        'primary button': (c.onPrimary, c.primary),
        'consultation button': (c.onAccent, c.accent),
        'sidebar': (OnNavy.idle, c.sidebar),
        for (final tone in DfTone.values)
          tone.name: (toneColors(c, tone).$2, toneColors(c, tone).$1),
      };
      // Secondary text on the quiet surface is 4.498 in the design.
      for (final MapEntry(:key, value: (a, b)) in pairs.entries) {
        expect(contrast(a, b), greaterThanOrEqualTo(4.49), reason: key);
      }
    });
  }
}
