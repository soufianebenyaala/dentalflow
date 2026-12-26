import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Enforces the dependency rules of docs/architecture.md.
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart') && !f.path.contains('/generated/'))
      .toList();

  List<String> offenders(
    bool Function(String path) inScope,
    RegExp forbidden,
  ) => [
    for (final file in files)
      if (inScope(file.path))
        for (final line in file.readAsLinesSync())
          if (forbidden.hasMatch(line)) '${file.path}: $line',
  ];

  test('there are files to check', () => expect(files, isNotEmpty));

  test('the domain does not know any framework', () {
    expect(
      offenders(
        (p) => p.contains('/domain/'),
        RegExp(
          "import 'package:(flutter|material_ui|supabase|drift|sqlite3|get_it"
          '|go_router|dentalflow/(app|core/(database|sync|widgets)'
          '|features/[a-z_]+/(data|presentation)))',
        ),
      ),
      isEmpty,
    );
  });

  test('the presentation does not reach the data layer', () {
    expect(
      offenders(
        (p) => p.contains('/presentation/'),
        RegExp(
          "import 'package:(supabase|drift|sqlite3|get_it"
          '|dentalflow/(core/database|features/[a-z_]+/data))',
        ),
      ),
      isEmpty,
    );
  });

  test('GetIt stays in lib/app', () {
    expect(
      offenders(
        (p) => !p.startsWith('lib/app/') && p != 'lib/main.dart',
        RegExp('package:get_it|dentalflow/app/di/'),
      ),
      isEmpty,
    );
  });

  test('core does not depend on features', () {
    expect(
      offenders(
        (p) => p.startsWith('lib/core/'),
        RegExp('package:dentalflow/features/'),
      ),
      isEmpty,
    );
  });

  test('no other state management, no deprecated Material import', () {
    expect(
      offenders(
        (_) => true,
        RegExp(
          "import 'package:(provider|riverpod|flutter_riverpod|hooks_riverpod"
          '|get|mobx|flutter_mobx|signals|signals_flutter)/'
          "|import 'package:flutter/(material|cupertino)",
        ),
      ),
      isEmpty,
    );
  });

  test('features use theme colors only', () {
    expect(
      offenders(
        (p) => p.startsWith('lib/features/'),
        RegExp(r'Color\(0x|(?<!context\.dental)Colors\.(?!transparent)'),
      ),
      isEmpty,
    );
  });

  test('pages are never pushed, so that none stays over the lock', () {
    expect(offenders((_) => true, RegExp(r'context\.push')), isEmpty);
  });
}
