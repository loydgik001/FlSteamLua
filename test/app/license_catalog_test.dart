import 'package:fl_steam_lua/app/presentation/license_catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups notices by package and removes duplicate text', () {
    final packages = groupLicenseEntries([
      LicenseEntryWithLineBreaks([
        'skia',
        'angle',
      ], 'Copyright 2024 Example Authors.\nLicensed under MIT.'),
      LicenseEntryWithLineBreaks([
        'angle',
      ], 'Copyright 2024 Example Authors. Licensed under MIT.'),
      LicenseEntryWithLineBreaks([
        'angle',
      ], 'Copyright 2025 Another Author.\n\nLicensed under Apache-2.0.'),
      LicenseEntryWithLineBreaks(['Beta'], 'Copyright 2026 Beta Authors.'),
      LicenseEntryWithLineBreaks(const [], 'Orphan notice'),
    ]);

    expect(packages.map((package) => package.name), [
      'angle',
      'Beta',
      'skia',
      '',
    ]);
    final angle = packages.first;
    expect(angle.notices, hasLength(2));
    expect(
      angle.notices.first.title,
      'Copyright 2024 Example Authors. Licensed under MIT.',
    );
    expect(angle.notices.last.text, contains('\n\nLicensed under Apache-2.0.'));
    expect(packages[2].notices.single.text, contains('Licensed under MIT.'));
    expect(packages.last.notices.single.text, 'Orphan notice');
  });
}
