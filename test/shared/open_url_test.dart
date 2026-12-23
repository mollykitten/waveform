import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/shared/url_share.dart';

(String, List<String>)? _on(String os, String url) =>
    openUrlCommand(url, os: os, systemRoot: r'D:\Windows');

void main() {
  const evil = 'https://example.com/?a=1&calc.exe&b=%PATH%|x^y';

  test('Windows opens a link without a shell, as one argument', () {
    final (program, arguments) = _on('windows', evil)!;

    expect(program, r'D:\Windows\System32\rundll32.exe');
    expect(arguments, hasLength(2));
    expect(arguments.first, 'url.dll,FileProtocolHandler');
    expect(arguments.last, startsWith('https://example.com/?a=1&calc.exe&b='));
  });

  test('quotes and spaces cannot end the argument', () {
    final (_, arguments) = _on('windows', 'https://example.com/a" "b c')!;

    expect(arguments.last, isNot(matches(r'["\s]')));
  });

  test('macOS and Linux use their own openers', () {
    const url = 'http://example.com/a?b=c&d=e#f';

    expect(_on('macos', url), isA<(String, List<String>)>());
    expect(_on('macos', url)!.$1, 'open');
    expect(_on('macos', url)!.$2, [url]);
    expect(_on('linux', url)!.$1, 'xdg-open');
    expect(_on('linux', url)!.$2, [url]);
  });

  for (final url in [
    'file:///C:/Windows/System32/calc.exe',
    'javascript:alert(1)',
    'ms-settings:privacy',
    'mailto:a@example.com',
    r'C:\Windows\System32\calc.exe',
    r'\\server\share\x.exe',
    '-a Calculator',
    'soundcloud.com/a',
    'https:///nohost',
    'https://',
    'http://[bad',
    '',
  ]) {
    test('never opens "$url"', () {
      for (final os in ['windows', 'macos', 'linux']) {
        expect(_on(os, url), isNull);
      }
    });
  }

  test('takes a scheme in any case and spaces around the link', () {
    expect(_on('linux', ' HTTPS://Example.com/A ')!.$2, [
      'https://example.com/A',
    ]);
  });
}
