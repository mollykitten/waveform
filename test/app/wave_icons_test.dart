import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waveform_app/app/theme/wave_icons.dart';

import '../support/package_fonts.dart';

/// Names fixed by the redesign plan; other screens are written against them.
const _planned = <String, IconData>{
  'home': WaveIcons.home,
  'feed': WaveIcons.feed,
  'wave': WaveIcons.wave,
  'stats': WaveIcons.stats,
  'heart': WaveIcons.heart,
  'heartFill': WaveIcons.heartFill,
  'playlist': WaveIcons.playlist,
  'album': WaveIcons.album,
  'user': WaveIcons.user,
  'users': WaveIcons.users,
  'history': WaveIcons.history,
  'plus': WaveIcons.plus,
  'back': WaveIcons.back,
  'forward': WaveIcons.forward,
  'search': WaveIcons.search,
  'volume': WaveIcons.volume,
  'volumeMute': WaveIcons.volumeMute,
  'settings': WaveIcons.settings,
  'play': WaveIcons.play,
  'pause': WaveIcons.pause,
  'next': WaveIcons.next,
  'previous': WaveIcons.previous,
  'shuffle': WaveIcons.shuffle,
  'repeat': WaveIcons.repeat,
  'queue': WaveIcons.queue,
  'notForMe': WaveIcons.notForMe,
  'share': WaveIcons.share,
  'more': WaveIcons.more,
  'download': WaveIcons.download,
  'comment': WaveIcons.comment,
  'repost': WaveIcons.repost,
  'station': WaveIcons.station,
  'link': WaveIcons.link,
  'check': WaveIcons.check,
  'close': WaveIcons.close,
  'chevronDown': WaveIcons.chevronDown,
  'grid': WaveIcons.grid,
  'list': WaveIcons.list,
  'drag': WaveIcons.drag,
  'external': WaveIcons.external,
  'clock': WaveIcons.clock,
  'warning': WaveIcons.warning,
};

/// Material icons the app still uses that the plan's list has no name for.
const _extra = <String, IconData>{
  'chevronUp': WaveIcons.chevronUp,
  'refresh': WaveIcons.refresh,
  'verified': WaveIcons.verified,
  'airplay': WaveIcons.airplay,
  'speaker': WaveIcons.speaker,
  'bluetooth': WaveIcons.bluetooth,
  'usb': WaveIcons.usb,
  'logs': WaveIcons.logs,
  'logout': WaveIcons.logout,
  'lock': WaveIcons.lock,
  'music': WaveIcons.music,
  'offline': WaveIcons.offline,
};

const _icons = {..._planned, ..._extra};

const _filled = {'heartFill', 'play', 'pause', 'next', 'previous'};

const _capturePath = 'build/visual-review/wave-icons.png';

void main() {
  setUpAll(() async {
    await loadGeologica();
    await loadPhosphorFonts();
  });

  test('filled icons use the fill font and the rest the outline one', () {
    for (final MapEntry(:key, :value) in _icons.entries) {
      expect(
        value.fontFamily,
        _filled.contains(key) ? 'PhosphorFill' : 'PhosphorRegular',
        reason: key,
      );
      expect(value.fontPackage, 'phosphoricons_flutter', reason: key);
    }
  });

  test('glyphs are shared only where the mockups share them', () {
    final seen = <(int, String?), String>{};
    final shared = <String>[];
    for (final MapEntry(:key, :value) in _icons.entries) {
      final glyph = (value.codePoint, value.fontFamily);
      final other = seen[glyph];
      if (other != null) shared.add('$other=$key');
      seen[glyph] = key;
    }
    expect(shared, ['playlist=queue', 'repeat=repost']);
  });

  testWidgets('every icon draws; a sheet is saved for review', (tester) async {
    tester.view.physicalSize = const Size(960, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const key = Key('sheet');

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: ColoredBox(
            color: const Color(0xFF1B1D1F),
            child: Wrap(
              children: [
                for (final MapEntry(key: name, value: icon) in _icons.entries)
                  SizedBox(
                    width: 120,
                    height: 70,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final size in [15.0, 18.0, 21.0])
                              Padding(
                                padding: const EdgeInsets.all(3),
                                child: Icon(
                                  icon,
                                  size: size,
                                  color: const Color(0xFFF2F3F4),
                                ),
                              ),
                          ],
                        ),
                        Text(
                          name,
                          style: const TextStyle(
                            fontFamily: 'Geologica',
                            fontSize: 13,
                            color: Color(0xFFA9AFB5),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(key),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File(_capturePath);
      await file.parent.create(recursive: true);
      await file.writeAsBytes(png!.buffer.asUint8List());
    });
  });
}
