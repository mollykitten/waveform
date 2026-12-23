import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the bundled font's OFL to the app's licence page. Icon licences come
/// with their pub package.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Geologica'], text);
  });
}
