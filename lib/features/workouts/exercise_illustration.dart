import 'package:flutter/material.dart';

// Original side/front-view line illustrations. Each pose lists head, shoulder,
// elbow, hand, hip, knee and foot positions on a 100-unit square.
const _standing = [48, 14, 48, 30, 48, 47, 49, 59, 48, 56, 48, 74, 51, 94];
const _poses = <String, List<List<int>>>{
  'pushup': [
    [23, 36, 32, 44, 33, 59, 32, 76, 54, 54, 73, 63, 90, 75],
    [21, 56, 31, 61, 45, 63, 32, 76, 53, 65, 72, 69, 90, 75],
  ],
  'row': [
    [34, 16, 34, 30, 52, 35, 73, 37, 33, 58, 58, 63, 73, 84],
    [34, 16, 34, 30, 20, 48, 43, 48, 33, 58, 58, 63, 73, 84],
  ],
  'raise': [
    _standing,
    [48, 14, 48, 30, 68, 31, 89, 34, 48, 56, 48, 74, 51, 94],
  ],
  'curl': [
    _standing,
    [48, 14, 48, 30, 48, 47, 62, 31, 48, 56, 48, 74, 51, 94],
  ],
  'pressdown': [
    [48, 14, 48, 30, 48, 47, 66, 40, 48, 56, 48, 74, 51, 94],
    _standing,
  ],
  'squat': [
    _standing,
    [49, 37, 45, 49, 59, 49, 77, 49, 29, 67, 55, 68, 48, 94],
  ],
  'bridge': [
    [67, 39, 58, 49, 58, 64, 60, 79, 29, 49, 28, 75, 10, 76],
    [67, 39, 58, 49, 76, 46, 96, 45, 29, 49, 16, 48, 2, 46],
  ],
  'thruster': [
    [50, 34, 46, 47, 56, 55, 55, 40, 31, 66, 56, 68, 50, 94],
    [48, 18, 48, 32, 55, 17, 55, 2, 48, 57, 48, 75, 50, 94],
  ],
  'march': [
    _standing,
    [48, 14, 48, 30, 59, 43, 67, 38, 48, 56, 70, 54, 71, 75],
  ],
};

class ExerciseIllustration extends StatelessWidget {
  const ExerciseIllustration({
    super.key,
    required this.id,
    required this.label,
  });
  final String id, label;
  @override
  Widget build(BuildContext context) {
    final poses = _poses[id];
    if (poses == null) return const SizedBox.shrink();
    final color = Theme.of(context).colorScheme.primary;
    return Semantics(
      image: true,
      label: label,
      child: SizedBox(
        height: 105,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          textDirection: TextDirection.ltr,
          children: [
            CustomPaint(
              size: const Size(96, 96),
              painter: _Pose(poses.first, color),
            ),
            const Icon(Icons.arrow_forward, textDirection: TextDirection.ltr),
            CustomPaint(
              size: const Size(96, 96),
              painter: _Pose(poses.last, color),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pose extends CustomPainter {
  const _Pose(this.points, this.color);
  final List<int> points;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    Offset point(int i) =>
        Offset(points[i * 2].toDouble(), points[i * 2 + 1].toDouble());
    final pen = Paint()
      ..color = color
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(point(0), 6, pen);
    for (final (a, b) in [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5), (5, 6)]) {
      canvas.drawLine(point(a), point(b), pen);
    }
  }

  @override
  bool shouldRepaint(_Pose old) => old.points != points || old.color != color;
}
