import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_icons.dart';
import '../../app/theme/wave_motion.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/cover/cover_palette.dart';
import '../../core/cover/cover_seed.dart';
import '../widgets/kit_samples.dart';
import 'ui.dart';

/// Colour roles on a cover palette, as `CoverTone` hands them to widgets.
WaveColors waveColorsOnCover(CoverPalette palette) => WaveColors(
  bg: palette.cover,
  surface: palette.coverSurface,
  surface2: palette.coverLine,
  line: palette.coverLine,
  waveLow: palette.coverLine,
  textHi: palette.coverHi,
  accent: palette.coverHi,
  textMid: palette.coverMid,
  wave: palette.coverWave,
);

/// The teal of the mockups' playing cover.
const _sampleSeed = CoverSeed(185 * math.pi / 180, 0.08);

/// Every element of the kit in every state. Debug builds only, at `/kit`.
class KitScreen extends StatefulWidget {
  const KitScreen({super.key, this.brightness = Brightness.dark});

  final Brightness brightness;

  @override
  State<KitScreen> createState() => _KitScreenState();
}

class _KitScreenState extends State<KitScreen> {
  late Brightness _brightness = widget.brightness;

  ThemeData _theme(WaveColors colors) => ThemeData(
    brightness: _brightness,
    fontFamily: WaveType.fontFamily,
    scaffoldBackgroundColor: colors.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [colors],
  );

  @override
  Widget build(BuildContext context) {
    final colors = _brightness == Brightness.dark
        ? WaveColors.dark
        : WaveColors.light;
    return AnimatedTheme(
      data: _theme(colors),
      duration: WaveMotion.fade(context, const Duration(milliseconds: 300)),
      child: Builder(
        builder: (context) => Material(
          color: context.colors.bg,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(WaveShape.pagePad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: WaveShape.sectionGap,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('UI kit', style: context.type.title)),
                    WaveChoice(
                      label: 'Theme',
                      options: const ['Dark', 'Light'],
                      selected: _brightness == Brightness.dark ? 0 : 1,
                      onSelect: (i) => setState(
                        () => _brightness = i == 0
                            ? Brightness.dark
                            : Brightness.light,
                      ),
                    ),
                  ],
                ),
                const _Buttons(),
                const _Controls(),
                _CoverSample(brightness: _brightness),
                const _Lists(),
                const TrackSamples(),
                const _Layers(),
                const _Loading(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: WaveShape.headerGap,
    children: [
      SectionHeader(title: title),
      ...children,
    ],
  );
}

/// A labelled line of samples.
class _Line extends StatelessWidget {
  const _Line(this.label, this.children);

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 92, child: Text(label, style: context.type.small)),
      Expanded(
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: children,
        ),
      ),
    ],
  );
}

/// The five states a pressable can show, one builder each.
List<Widget> _states(Widget Function(VoidCallback? onTap) build) => [
  build(() {}),
  WaveForceStates(hovered: true, child: build(() {})),
  WaveForceStates(pressed: true, child: build(() {})),
  WaveForceStates(focused: true, child: build(() {})),
  build(null),
];

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) => _Section('Buttons', [
    Text('Normal, hover, pressed, focus, disabled', style: context.type.small),
    for (final kind in WaveButtonKind.values)
      _Line(kind.name, [
        ..._states(
          (onTap) => WaveButton(
            label: 'Play',
            icon: WaveIcons.play,
            kind: kind,
            onTap: onTap,
          ),
        ),
        WaveButton(label: 'Loading', kind: kind, loading: true),
      ]),
    _Line('Icon', [
      ..._states(
        (onTap) => WaveIconButton(
          icon: WaveIcons.settings,
          label: 'Settings',
          onTap: onTap,
        ),
      ),
      WaveIconButton(
        icon: WaveIcons.shuffle,
        label: 'Shuffle',
        selected: true,
        onTap: () {},
      ),
    ]),
    const _Line('Play', [_Player(accent: true), _Player(accent: false)]),
    _Line('Play states', [
      ..._states(
        (onTap) => WavePlayButton(playing: false, accent: true, onTap: onTap),
      ),
      const WavePlayButton(playing: false, loading: true),
    ]),
    const _Line('Like', [_Like()]),
    _Line('Chip', [
      ..._states(
        (onTap) =>
            WaveChip(label: '2,914', icon: WaveIcons.heart, onTap: onTap),
      ),
      WaveChip(label: 'Selected', selected: true, onTap: () {}),
      WaveChip(
        label: 'Recently liked',
        trailingIcon: WaveIcons.chevronDown,
        onTap: () {},
      ),
    ]),
  ]);
}

class _Player extends StatefulWidget {
  const _Player({required this.accent});

  final bool accent;

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late bool _playing = !widget.accent;

  @override
  Widget build(BuildContext context) => WavePlayButton(
    playing: _playing,
    accent: widget.accent,
    size: widget.accent ? 60 : 42,
    onTap: () => setState(() => _playing = !_playing),
  );
}

class _Like extends StatefulWidget {
  const _Like();

  @override
  State<_Like> createState() => _LikeState();
}

class _LikeState extends State<_Like> {
  bool _liked = false;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 16,
    children: [
      WaveLikeButton(
        liked: _liked,
        onTap: () => setState(() => _liked = !_liked),
      ),
      WaveLikeButton(liked: true, onTap: () {}),
      WaveForceStates(
        hovered: true,
        child: WaveLikeButton(liked: false, onTap: () {}),
      ),
      const WaveLikeButton(liked: false),
    ],
  );
}

class _Controls extends StatefulWidget {
  const _Controls();

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  final _empty = TextEditingController();
  final _typed = TextEditingController(text: 'дом');
  int _tab = 0;
  int _choice = 0;
  double _slider = 0.65;
  bool _on = true;
  bool _off = false;

  @override
  void dispose() {
    _empty.dispose();
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const tabs = ['Likes', 'Playlists', 'Albums', 'Following', 'History'];
    return _Section('Controls', [
      WaveTabs(
        tabs: tabs,
        current: _tab,
        onSelect: (i) => setState(() => _tab = i),
        trailing: WaveIconButton(
          icon: WaveIcons.grid,
          label: 'Tiles',
          onTap: () {},
        ),
      ),
      WaveSwap(
        id: _tab,
        child: Text('${tabs[_tab]} content', style: context.type.small),
      ),
      _Line('Choice', [
        WaveChoice(
          options: const ['Tiles', 'List'],
          selected: _choice,
          onSelect: (i) => setState(() => _choice = i),
        ),
        const WaveChoice(
          options: ['Tiles', 'List'],
          selected: 1,
          onSelect: null,
        ),
      ]),
      _Line('Switch', [
        WaveSwitch(
          label: 'On',
          value: _on,
          onChanged: (v) => setState(() => _on = v),
        ),
        WaveSwitch(
          label: 'Off',
          value: _off,
          onChanged: (v) => setState(() => _off = v),
        ),
        WaveForceStates(
          focused: true,
          child: WaveSwitch(label: 'Focused', value: true, onChanged: (_) {}),
        ),
        const WaveSwitch(label: 'Disabled', value: false, onChanged: null),
      ]),
      _Line('Slider', [
        SizedBox(
          width: 190,
          child: WaveSlider(
            label: 'Crossfade',
            value: _slider,
            onChanged: (v) => setState(() => _slider = v),
          ),
        ),
        SizedBox(
          width: 190,
          child: WaveForceStates(
            focused: true,
            child: WaveSlider(label: 'Focused', value: 0.3, onChanged: (_) {}),
          ),
        ),
        const SizedBox(
          width: 190,
          child: WaveSlider(label: 'Disabled', value: 0.5, onChanged: null),
        ),
      ]),
      _Line('Field', [
        SizedBox(
          width: 260,
          child: WaveField(
            controller: _empty,
            hint: 'Filter likes',
            icon: WaveIcons.search,
          ),
        ),
        SizedBox(
          width: 260,
          child: WaveForceStates(
            focused: true,
            child: WaveField(
              controller: _typed,
              hint: 'Search',
              icon: WaveIcons.search,
            ),
          ),
        ),
        SizedBox(
          width: 160,
          child: WaveField(
            controller: _empty,
            hint: 'Disabled',
            enabled: false,
          ),
        ),
      ]),
      const _Line('Avatar', [
        WaveAvatar(name: 'Катя Лунь', size: 56),
        WaveAvatar(name: 'Marta Quill'),
        WaveAvatar(name: 'Jun Arai', size: 24),
      ]),
      const _Line('Key', [
        WaveKey(label: '⌘'),
        WaveKey(label: 'K'),
        WaveKey(label: 'Space'),
        WaveKey(label: '←'),
        WaveKey(label: '0–9'),
      ]),
    ]);
  }
}

/// The side column of the window: the same widgets on the colour of a cover.
class _CoverSample extends StatelessWidget {
  const _CoverSample({required this.brightness});

  final Brightness brightness;

  @override
  Widget build(BuildContext context) {
    final colors = waveColorsOnCover(coverPalette(_sampleSeed, brightness));
    return Theme(
      data: Theme.of(context).copyWith(extensions: [colors]),
      child: Builder(
        builder: (context) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.colors.bg,
            borderRadius: BorderRadius.circular(WaveShape.radiusPanel),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Text('On a cover', style: context.type.section),
              Wrap(
                spacing: 24,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: 240,
                    child: Column(
                      spacing: 4,
                      children: [
                        for (final (i, label) in [
                          'Home',
                          'Feed',
                          'Likes',
                        ].indexed)
                          HoverRow(
                            height: 28,
                            selected: i == 2,
                            onTap: () {},
                            child: Row(
                              spacing: 11,
                              children: [
                                Icon(
                                  [
                                    WaveIcons.home,
                                    WaveIcons.feed,
                                    WaveIcons.heart,
                                  ][i],
                                  size: 17,
                                  color: context.colors.textHi,
                                ),
                                Text(label, style: context.type.body),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 224,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Text('Ледоход', style: context.type.bodyStrong),
                        Text('Соня Верт', style: context.type.small),
                        WaveSlider(
                          label: 'Position',
                          value: 0.4,
                          onChanged: (_) {},
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            WaveIconButton(
                              icon: WaveIcons.shuffle,
                              label: 'Shuffle',
                              selected: true,
                              onTap: () {},
                            ),
                            WaveIconButton(
                              icon: WaveIcons.previous,
                              label: 'Previous',
                              onTap: () {},
                            ),
                            const _Player(accent: false),
                            WaveIconButton(
                              icon: WaveIcons.next,
                              label: 'Next',
                              onTap: () {},
                            ),
                            WaveLikeButton(liked: true, onTap: () {}),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      WaveButton(
                        label: 'Play',
                        kind: WaveButtonKind.primary,
                        onTap: () {},
                      ),
                      WaveButton(label: 'Follow', onTap: () {}),
                      WavePlayButton(
                        playing: false,
                        accent: true,
                        onTap: () {},
                      ),
                      WaveSwitch(label: 'On', value: true, onChanged: (_) {}),
                      WaveForceStates(
                        focused: true,
                        child: WaveChip(label: 'Focused', onTap: () {}),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lists extends StatelessWidget {
  const _Lists();

  Widget _row(BuildContext context, {required bool selected}) => HoverRow(
    selected: selected,
    onTap: () {},
    onSecondaryTap: (at) =>
        showWaveMenu<String>(context, position: at, entries: _menu),
    builder: (context, hovered) => Row(
      spacing: 12,
      children: [
        SizedBox(
          width: 24,
          child: hovered || selected
              ? Center(
                  child: WavePlayPauseIcon(
                    playing: selected,
                    size: 16,
                    color: selected
                        ? context.colors.accent
                        : context.colors.textHi,
                  ),
                )
              : Text('2', style: context.type.numbers),
        ),
        const WaveAvatar(name: 'Jun Arai', size: 36),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Очень длинное название трека, которое не помещается в строку',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyStrong.copyWith(height: 1.25),
              ),
              Text(
                'Jun Arai',
                style: context.type.small.copyWith(height: 1.25),
              ),
            ],
          ),
        ),
        WaveLikeButton(liked: selected, box: 30, size: 16, onTap: () {}),
        Text('4:12', style: context.type.numbers),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => _Section('Rows and tiles', [
    Column(
      children: [
        _row(context, selected: true),
        _row(context, selected: false),
        WaveForceStates(hovered: true, child: _row(context, selected: false)),
        WaveForceStates(focused: true, child: _row(context, selected: false)),
      ],
    ),
    CoverGrid(
      minTile: 200,
      children: [
        for (final (i, hovered) in [false, true, false].indexed)
          WaveForceStates(
            hovered: hovered,
            child: WaveCard(
              onTap: () {},
              semanticLabel: 'Tile ${i + 1}',
              builder: (context, hovered) => Row(
                children: [
                  Expanded(
                    child: Text(
                      hovered ? 'Hovered tile' : 'Tile',
                      style: context.type.bodyStrong,
                    ),
                  ),
                  WaveReveal(
                    visible: hovered,
                    child: WavePlayButton(
                      playing: false,
                      accent: true,
                      size: 36,
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
    SectionHeader(
      title: 'Recently played',
      actionLabel: 'See all',
      onAction: () {},
    ),
    EmptyState(
      icon: WaveIcons.heart,
      title: 'No likes yet',
      subtitle: 'Press the heart on a track and it lands here',
      actionLabel: 'Open Home',
      onAction: () {},
    ),
  ]);
}

const _menu = <WaveMenuEntry<String>>[
  WaveMenuItem(value: 'play', label: 'Play', icon: WaveIcons.play),
  WaveMenuItem(value: 'queue', label: 'Add to queue', icon: WaveIcons.queue),
  WaveMenuDivider(),
  WaveMenuItem(value: 'sort', label: 'Recently liked', checked: true),
  WaveMenuItem(value: 'off', label: 'Unavailable', enabled: false),
];

class _Layers extends StatelessWidget {
  const _Layers();

  @override
  Widget build(BuildContext context) => _Section('Layers', [
    Wrap(
      spacing: 16,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Builder(
          builder: (context) => WaveButton(
            label: 'Menu',
            onTap: () => showWaveMenu<String>(context, entries: _menu),
          ),
        ),
        WavePopover(
          anchor: (context, open) => WaveIconButton(
            icon: WaveIcons.volume,
            label: 'Volume',
            onTap: open,
          ),
          content: (context) => const _Volume(),
        ),
        const WaveTooltip(
          message: 'Says what a control does',
          child: WaveKey(label: 'Hover me'),
        ),
        WaveButton(
          label: 'Dialog',
          onTap: () => showWaveDialog<bool>(
            context,
            title: 'Clear downloaded covers?',
            message: 'Covers are downloaded again when they are needed.',
            actions: const [
              WaveDialogAction(label: 'Cancel', value: false),
              WaveDialogAction(
                label: 'Clear',
                value: true,
                kind: WaveButtonKind.primary,
              ),
            ],
          ),
        ),
        WaveButton(
          label: 'Toast',
          onTap: () => showToast(
            context,
            'Added to queue',
            action: (label: 'Undo', onTap: () {}),
          ),
        ),
      ],
    ),
    const Align(
      alignment: Alignment.centerLeft,
      child: WaveMenuPanel<String>(entries: _menu),
    ),
  ]);
}

class _Volume extends StatefulWidget {
  const _Volume();

  @override
  State<_Volume> createState() => _VolumeState();
}

class _VolumeState extends State<_Volume> {
  double _value = 0.8;

  @override
  Widget build(BuildContext context) => WaveSlider(
    label: 'Volume',
    value: _value,
    onChanged: (v) => setState(() => _value = v),
  );
}

class _Loading extends StatefulWidget {
  const _Loading();

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> {
  bool _loaded = false;
  bool _removed = false;

  @override
  Widget build(BuildContext context) => _Section('Loading and movement', [
    WaveSwap(
      id: _loaded,
      duration: WaveMotion.popover,
      child: _loaded
          ? Text('The content', style: context.type.body)
          : const Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 12,
              children: [
                WaveSkeleton(height: 40, circle: true),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    WaveSkeleton(width: 180, height: 14),
                    WaveSkeleton(width: 110, height: 12),
                  ],
                ),
              ],
            ),
    ),
    Wrap(
      spacing: 12,
      children: [
        WaveButton(
          label: 'Swap',
          onTap: () => setState(() => _loaded = !_loaded),
        ),
        WaveButton(
          label: _removed ? 'Restore row' : 'Remove row',
          onTap: () => setState(() => _removed = !_removed),
        ),
      ],
    ),
    WaveReveal(
      visible: !_removed,
      style: WaveRevealStyle.collapse,
      child: HoverRow(
        onTap: () {},
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('A row that folds away', style: context.type.body),
        ),
      ),
    ),
  ]);
}
