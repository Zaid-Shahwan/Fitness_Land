import 'dart:math' as math;
import 'package:flutter/material.dart';

typedef ProgressPoint = ({DateTime date, double value});

String progressNumber(num n) => n == n.roundToDouble()
    ? n.toInt().toString()
    : n.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

class ProgressChart extends StatelessWidget {
  const ProgressChart({
    super.key,
    required this.title,
    required this.points,
    required this.unit,
    required this.empty,
    this.bars = false,
  });
  final String title, unit, empty;
  final List<ProgressPoint> points;
  final bool bars;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dates = MaterialLocalizations.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (points.isEmpty)
              Text(empty)
            else ...[
              Text(
                '${progressNumber(points.last.value)} $unit',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Semantics(
                label: points
                    .map(
                      (p) =>
                          '${dates.formatShortDate(p.date)}: ${progressNumber(p.value)} $unit',
                    )
                    .join(', '),
                child: Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    SizedBox(
                      height: 84,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            progressNumber(
                              points.map((p) => p.value).reduce(math.max),
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                          Text(
                            progressNumber(
                              bars
                                  ? 0
                                  : points.map((p) => p.value).reduce(math.min),
                            ),
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: CustomPaint(
                        size: const Size(double.infinity, 84),
                        painter: _Plot(
                          points,
                          theme.colorScheme.primary,
                          theme.dividerColor,
                          bars,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(dates.formatShortDate(points.first.date)),
                    if (points.length > 1)
                      Text(dates.formatShortDate(points.last.date)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Plot extends CustomPainter {
  const _Plot(this.points, this.color, this.grid, this.bars);
  final List<ProgressPoint> points;
  final Color color, grid;
  final bool bars;
  @override
  void paint(Canvas canvas, Size size) {
    final low = bars ? 0.0 : points.map((p) => p.value).reduce(math.min);
    final high = points.map((p) => p.value).reduce(math.max);
    final start = points.first.date.millisecondsSinceEpoch;
    final span = points.last.date.millisecondsSinceEpoch - start;
    final step = size.width / points.length;
    final pen = Paint()
      ..color = color
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final base = size.height - 4;
    final axis = Paint()..color = grid;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), axis);
    Offset? previous;
    for (final (i, p) in points.indexed) {
      final x = bars
          ? (i + 0.5) * step
          : span == 0
          ? size.width / 2
          : 4 +
                (size.width - 8) *
                    (p.date.millisecondsSinceEpoch - start) /
                    span;
      final fraction = high == low
          ? (bars ? 0.0 : 0.5)
          : (p.value - low) / (high - low);
      final pos = Offset(x, base - fraction * (size.height - 8));
      if (bars) {
        canvas.drawRect(
          Rect.fromLTRB(x - step * 0.3, pos.dy, x + step * 0.3, base),
          pen,
        );
      } else {
        if (previous != null) canvas.drawLine(previous, pos, pen);
        canvas.drawCircle(pos, 2.7, pen);
      }
      previous = pos;
    }
  }

  @override
  bool shouldRepaint(_Plot old) =>
      old.points != points ||
      old.color != color ||
      old.grid != grid ||
      old.bars != bars;
}
