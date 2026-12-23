import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/api/listening_heatmap.dart';

const _shortDays = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
const _longDays = [
  'monday',
  'tuesday',
  'wednesday',
  'thursday',
  'friday',
  'saturday',
  'sunday',
];

const _dayLabelWidth = 34.0;
const _rowHeight = 22.0;
const _gridHeight = _rowHeight * ListeningHeatmap.days;
const _cellGap = 3.0;
const _tooltipHeight = 26.0;

/// Цвет ячейки: пустая — `surface2`, самая горячая — acid. Нижняя ступенька
/// приподнята, чтобы одно прослушивание отличалось от нуля.
Color heatColor(int count, int max, WaveColors colors) {
  if (count <= 0 || max <= 0) return colors.surface2;
  const floor = 0.22;
  final heat = floor + (1 - floor) * (count / max).clamp(0.0, 1.0);
  return Color.lerp(colors.surface2, colors.accent, heat)!;
}

String _hourLabel(int hour) => '${'$hour'.padLeft(2, '0')}:00';

String _plays(int count) => count == 1 ? '1 play' : '$count plays';

/// Карта «когда я слушаю»: 7 дней × 24 часа с подсказкой по наведению.
class ListeningHeatmapView extends StatelessWidget {
  const ListeningHeatmapView({
    super.key,
    required this.heatmap,
    required this.sampled,
  });

  final ListeningHeatmap heatmap;

  /// Сколько всего записей истории в выборке (со временем и без).
  final int sampled;

  @override
  Widget build(BuildContext context) {
    if (heatmap.total == 0) {
      return Text(
        'no timestamps in this sample, nothing to map',
        style: AppTheme.mono(size: 11, color: context.colors.textLow),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _note(),
          style: AppTheme.mono(size: 11, color: context.colors.textLow),
        ),
        const SizedBox(height: 12),
        Semantics(
          container: true,
          label: _description(),
          child: ExcludeSemantics(child: _Chart(heatmap: heatmap)),
        ),
      ],
    );
  }

  String _note() {
    final timed = heatmap.total;
    final base = timed == sampled
        ? '${_plays(timed)} from the same sample'
        : '$timed of $sampled sampled plays have a timestamp';
    return '$base · local time';
  }

  String _description() {
    final top = heatmap.busiest!;
    final perDay = [
      for (var day = 1; day <= ListeningHeatmap.days; day++)
        '${_longDays[day - 1]} ${heatmap.dayTotal(day)}',
    ].join(', ');
    return 'listening by day of week and hour, local time, '
        '${_plays(heatmap.total)}. busiest: ${_longDays[top.weekday - 1]} '
        '${_hourLabel(top.hour)}, ${_plays(top.count)}. $perDay.';
  }
}

typedef _Cell = ({int weekday, int hour});

class _Chart extends StatefulWidget {
  const _Chart({required this.heatmap});
  final ListeningHeatmap heatmap;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  _Cell? _hovered;

  void _hover(Offset position, double width) {
    final cell = (
      weekday: (position.dy ~/ _rowHeight).clamp(0, 6) + 1,
      hour: (position.dx * ListeningHeatmap.hours ~/ width).clamp(0, 23),
    );
    if (cell != _hovered) setState(() => _hovered = cell);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - _dayLabelWidth;
        final hovered = _hovered;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const _DayLabels(), _grid(width)],
                ),
                const SizedBox(height: 6),
                _HourLabels(width: width),
              ],
            ),
            if (hovered != null) _tooltip(hovered, width),
          ],
        );
      },
    );
  }

  Widget _grid(double width) => MouseRegion(
    onHover: (event) => _hover(event.localPosition, width),
    onExit: (_) => setState(() => _hovered = null),
    child: CustomPaint(
      key: const ValueKey('listening-heatmap-grid'),
      size: Size(width, _gridHeight),
      painter: _HeatmapPainter(widget.heatmap, _hovered, context.colors),
    ),
  );

  /// Над ячейкой, а для верхнего ряда — под ней; по краям прижимается внутрь.
  Widget _tooltip(_Cell cell, double width) {
    const tooltipWidth = 168.0;
    final slot = width / ListeningHeatmap.hours;
    final centre = _dayLabelWidth + (cell.hour + 0.5) * slot;
    final rowTop = (cell.weekday - 1) * _rowHeight;
    final count = widget.heatmap.countAt(cell.weekday, cell.hour);
    return Positioned(
      left: math.max(
        0,
        math.min(centre - tooltipWidth / 2, width + _dayLabelWidth - 168),
      ),
      top: cell.weekday == 1
          ? rowTop + _rowHeight + 2
          : rowTop - _tooltipHeight - 2,
      width: tooltipWidth,
      height: _tooltipHeight,
      child: IgnorePointer(
        child: _Tooltip(
          '${_shortDays[cell.weekday - 1]} ${_hourLabel(cell.hour)} · '
          '${_plays(count)}',
        ),
      ),
    );
  }
}

class _Tooltip extends StatelessWidget {
  const _Tooltip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: AppTheme.borderRadius,
          border: AppTheme.border(context.colors.line),
        ),
        child: Text(
          text,
          maxLines: 1,
          style: AppTheme.mono(size: 11, color: context.colors.textHi),
        ),
      ),
    );
  }
}

class _DayLabels extends StatelessWidget {
  const _DayLabels();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _dayLabelWidth,
      child: Column(
        children: [
          for (final day in _shortDays)
            SizedBox(
              height: _rowHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  day,
                  style: AppTheme.mono(color: context.colors.textMid, size: 10),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Подписи каждые три часа, выровнены по левому краю своей колонки.
class _HourLabels extends StatelessWidget {
  const _HourLabels({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: _dayLabelWidth),
        for (var hour = 0; hour < ListeningHeatmap.hours; hour += 3)
          SizedBox(
            width: width / 8,
            child: Text(
              '$hour'.padLeft(2, '0'),
              style: AppTheme.mono(color: context.colors.textMid, size: 10),
            ),
          ),
      ],
    );
  }
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter(this.heatmap, this.hovered, this.colors);

  final ListeningHeatmap heatmap;
  final _Cell? hovered;
  final WaveColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / ListeningHeatmap.hours;
    final max = heatmap.maxCount;
    final fill = Paint();
    for (var day = 1; day <= ListeningHeatmap.days; day++) {
      for (var hour = 0; hour < ListeningHeatmap.hours; hour++) {
        fill.color = heatColor(heatmap.countAt(day, hour), max, colors);
        canvas.drawRRect(_rect(day, hour, slot), fill);
      }
    }
    final cell = hovered;
    if (cell == null) return;
    canvas.drawRRect(
      _rect(cell.weekday, cell.hour, slot),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.textHi,
    );
  }

  RRect _rect(int day, int hour, double slot) => RRect.fromRectAndRadius(
    Rect.fromLTWH(
      hour * slot,
      (day - 1) * _rowHeight,
      slot - _cellGap,
      _rowHeight - _cellGap,
    ),
    const Radius.circular(AppTheme.radius),
  );

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.heatmap != heatmap || old.hovered != hovered || old.colors != colors;
}
