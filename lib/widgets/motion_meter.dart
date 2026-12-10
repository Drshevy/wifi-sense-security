import 'package:material_ui/material_ui.dart';

/// Live line chart of the motion level with the detection threshold marked.
class MotionMeter extends StatelessWidget {
  const MotionMeter({
    super.key,
    required this.history,
    required this.threshold,
    this.height = 120,
  });

  final List<double> history;
  final double threshold;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _MeterPainter(
          history: history,
          threshold: threshold,
          lineColor: scheme.primary,
          thresholdColor: scheme.error,
          gridColor: scheme.outlineVariant,
        ),
      ),
    );
  }
}

class _MeterPainter extends CustomPainter {
  _MeterPainter({
    required this.history,
    required this.threshold,
    required this.lineColor,
    required this.thresholdColor,
    required this.gridColor,
  });

  final List<double> history;
  final double threshold;
  final Color lineColor;
  final Color thresholdColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final peak = history.isEmpty
        ? 0.0
        : history.reduce((a, b) => a > b ? a : b);
    final maxY = (threshold * 2) > peak * 1.1 ? threshold * 2 : peak * 1.1;
    double y(double v) =>
        size.height - (v / maxY).clamp(0.0, 1.0) * size.height;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = gridColor
        ..style = PaintingStyle.stroke,
    );

    final ty = y(threshold);
    final dash = Paint()
      ..color = thresholdColor
      ..strokeWidth = 2;
    for (double x = 0; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, ty), Offset(x + 6, ty), dash);
    }

    if (history.length < 2) return;
    final path = Path();
    for (var i = 0; i < history.length; i++) {
      final x = i / (history.length - 1) * size.width;
      if (i == 0) {
        path.moveTo(x, y(history[i]));
      } else {
        path.lineTo(x, y(history[i]));
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MeterPainter old) => true;
}
