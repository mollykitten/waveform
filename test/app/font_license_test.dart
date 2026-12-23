import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/font_license.dart';

void main() {
  testWidgets('the bundled font ships its licence', (tester) async {
    registerFontLicenses();

    final entries = await tester.runAsync(
      () => LicenseRegistry.licenses
          .where((e) => e.packages.contains('Geologica'))
          .toList(),
    );

    expect(entries, hasLength(1));
    final text = entries!.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL OPEN FONT LICENSE'));
    expect(text, contains('Geologisk'));
  });
}
