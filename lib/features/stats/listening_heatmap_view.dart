import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_shape.dart';
import '../../app/theme/wave_type.dart';
import '../../core/api/listening_heatmap.dart';

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _labelWidth = 40.0;
const _gap = 3.0;

/// Width of a cell to its height.
const _aspect = 1.25;

/// An empty cell is a surface, the busiest one the accent. The first step is
/// raised, so that a single play differs from none.
Color heatColor(int count, int max, WaveColors colors) {
  if (count <= 0 || max <= 0) return colors.surface;
  const floor = 0.22;
  final heat = floor + (1 - floor) * (count / max).clamp(0.0, 1.0);
  return Color.lerp(colors.surface, colors.accent, heat)!;
}

String _shortDay(int weekday) => _days[weekday - 1].substring(0, 3);

String _time(int hour) => '${'$hour'.padLeft(2, '0')}:00';

String _plays(int count) => count == 1 ? '1 play' : '$count plays';

/// The map of listening: 7 days by 24 hours, with the numbers under the
/// pointer.
class ListeningHeatmapView extends StatelessWidget {
  const ListeningHeatmapView({
    super.key,
    required this.heatmap,
    required this.sampled,
  });

  final ListeningHeatmap heatmap;

  /// How many plays there are, with a time or without.
  final int sampled;

  @override
  Widget build(BuildContext context) {
    if (heatmap.total == 0) {
      return Text(
        'SoundCloud gave no times for these plays.',
        style: context.type.small,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Semantics(
          container: true,
          label: _description(),
          child: ExcludeSemantics(child: _Chart(heatmap: heatmap)),
        ),
        Text(_note(), style: context.type.small),
      ],
    );
  }

  String _note() {
    const local = 'Shown in your local time.';
    return heatmap.total == sampled
        ? local
        : '${heatmap.total} of these $sampled plays have a time. $local';
  }

  String _description() {
    final top = heatmap.busiest!;
    final perDay = [
      for (var day = 1; day <= ListeningHeatmap.days; day++)
        '${_days[day - 1]} ${heatmap.dayTotal(day)}',
    ].join(', ');
    return 'Listening by day of week and hour, local time, '
        '${_plays(heatmap.total)}. Busiest: ${_days[top.weekday - 1]} '
        '${_time(top.hour)}, ${_plays(top.count)}. $perDay.';
  }
}

typedef _Cell = ({int weekday, int hour});

/// Where the cells are, for a grid of this width. The gap after the last cell
/// is left out.
class _Grid {
  _Grid(double width)
    : column = (width + _gap) / ListeningHeatmap.hours,
      row = ((width + _gap) / ListeningHeatmap.hours - _gap) / _aspect + _gap;

  final double column;
  final double row;

  double get height => row * ListeningHeatmap.days - _gap;

  Rect rect(int weekday, int hour) => Rect.fromLTWH(
    hour * column,
    (weekday - 1) * row,
    column - _gap,
    row - _gap,
  );

  _Cell at(Offset position) => (
    weekday: (position.dy ~/ row).clamp(0, ListeningHeatmap.days - 1) + 1,
    hour: (position.dx ~/ column).clamp(0, ListeningHeatmap.hours - 1),
  );
}

class _Chart extends StatefulWidget {
  const _Chart({required this.heatmap});

  final ListeningHeatmap heatmap;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  _Cell? _hovered;

  void _hover(_Cell? cell) {
    if (cell != _hovered) setState(() => _hovered = cell);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth - _labelWidth;
      final grid = _Grid(width);
      final hovered = _hovered;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  _DayLabels(row: grid.row, height: grid.height),
                  MouseRegion(
                    onHover: (event) => _hover(grid.at(event.localPosition)),
                    onExit: (_) => _hover(null),
                    child: CustomPaint(
                      key: const ValueKey('listening-heatmap-grid'),
                      size: Size(width, grid.height),
                      painter: _HeatmapPainter(
                        widget.heatmap,
                        hovered,
                        context.colors,
                        grid,
                      ),
                    ),
                  ),
                ],
              ),
              if (hovered != null) _label(hovered, grid, constraints.maxWidth),
            ],
          ),
          _HourLabels(column: grid.column),
        ],
      );
    },
  );

  /// Above the cell, below it in the first row, and never past the sides.
  Widget _label(_Cell cell, _Grid grid, double width) {
    const labelWidth = 170.0;
    final rect = grid.rect(cell.weekday, cell.hour);
    final left = _labelWidth + rect.center.dx - labelWidth / 2;
    final below = cell.weekday == 1;
    final count = widget.heatmap.countAt(cell.weekday, cell.hour);
    return Positioned(
      left: left.clamp(0, width - labelWidth),
      top: below ? rect.bottom + 4 : null,
      bottom: below ? null : grid.height - rect.top + 4,
      width: labelWidth,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: context.colors.surface2,
              borderRadius: BorderRadius.circular(WaveShape.radiusThumb),
            ),
            child: Text(
              '${_shortDay(cell.weekday)} ${_time(cell.hour)}, '
              '${_plays(count)}',
              maxLines: 1,
              style: context.type.numbers.copyWith(
                color: context.colors.textHi,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DayLabels extends StatelessWidget {
  const _DayLabels({required this.row, required this.height});

  final double row;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: _labelWidth,
    height: height,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        for (var day = 1; day <= ListeningHeatmap.days; day++)
          // Centred on its row, which may be lower than the text.
          Positioned(
            top: (day - 1) * row + (row - _gap) / 2,
            child: FractionalTranslation(
              translation: const Offset(0, -0.5),
              child: Text(_shortDay(day), style: context.type.small),
            ),
          ),
      ],
    ),
  );
}

/// Every third hour, each at the left edge of its column.
class _HourLabels extends StatelessWidget {
  const _HourLabels({required this.column});

  static const _step = 3;

  final double column;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: _labelWidth),
    child: Row(
      children: [
        for (var hour = 0; hour < ListeningHeatmap.hours; hour += _step)
          SizedBox(
            // The last column has no gap after it.
            width: column * _step - (hour == 21 ? _gap : 0),
            child: Text('$hour', maxLines: 1, style: context.type.numbers),
          ),
      ],
    ),
  );
}

class _HeatmapPainter extends CustomPainter {
  const _HeatmapPainter(this.heatmap, this.hovered, this.colors, this.grid);

  final ListeningHeatmap heatmap;
  final _Cell? hovered;
  final WaveColors colors;
  final _Grid grid;

  @override
  void paint(Canvas canvas, Size size) {
    final max = heatmap.maxCount;
    final fill = Paint();
    for (var day = 1; day <= ListeningHeatmap.days; day++) {
      for (var hour = 0; hour < ListeningHeatmap.hours; hour++) {
        fill.color = heatColor(heatmap.countAt(day, hour), max, colors);
        canvas.drawRRect(_cell(day, hour), fill);
      }
    }
    final cell = hovered;
    if (cell == null) return;
    canvas.drawRRect(
      _cell(cell.weekday, cell.hour),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.textHi,
    );
  }

  RRect _cell(int day, int hour) =>
      RRect.fromRectAndRadius(grid.rect(day, hour), const Radius.circular(3));

  @override
  bool shouldRepaint(_HeatmapPainter old) =>
      old.heatmap != heatmap || old.hovered != hovered || old.colors != colors;
}
