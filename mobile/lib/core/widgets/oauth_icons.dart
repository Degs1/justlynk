import 'package:material_ui/material_ui.dart';

/// Monochrome Google "G" mark matching `docs/stitch/sign_in_oauth/code.html`.
class GoogleMarkIcon extends StatelessWidget {
  const GoogleMarkIcon({
    super.key,
    this.size = 18,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.onPrimary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GoogleMarkPainter(color: effectiveColor),
      ),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    double tx(double x) => (2.0 + x * (20.0 / 24.0)) * s;
    double ty(double y) => (2.0 + y * (20.0 / 24.0)) * s;

    final path = Path()
      ..moveTo(tx(12.48), ty(10.92))
      ..lineTo(tx(12.48), ty(14.20))
      ..lineTo(tx(20.32), ty(14.20))
      ..cubicTo(tx(20.08), ty(16.04), tx(19.467), ty(17.387), tx(18.533), ty(18.333))
      ..cubicTo(tx(17.386), ty(19.48), tx(15.60), ty(20.733), tx(12.48), ty(20.733))
      ..cubicTo(tx(7.653), ty(20.733), tx(3.88), ty(16.84), tx(3.88), ty(12.013))
      ..cubicTo(tx(3.88), ty(7.186), tx(7.653), ty(3.293), tx(12.48), ty(3.293))
      ..cubicTo(tx(15.08), ty(3.293), tx(16.987), ty(4.32), tx(18.387), ty(5.64))
      ..lineTo(tx(20.694), ty(3.333))
      ..cubicTo(tx(18.747), ty(1.44), tx(16.133), ty(0.0), tx(12.48), ty(0.0))
      ..cubicTo(tx(5.867), ty(0.0), tx(0.307), ty(5.387), tx(0.307), ty(12.0))
      ..cubicTo(tx(0.307), ty(18.613), tx(5.867), ty(24.0), tx(12.48), ty(24.0))
      ..cubicTo(tx(16.053), ty(24.0), tx(18.747), ty(22.827), tx(20.853), ty(20.64))
      ..cubicTo(tx(23.013), ty(18.48), tx(23.693), ty(15.427), tx(23.693), ty(12.973))
      ..cubicTo(tx(23.693), ty(12.213), tx(23.64), ty(11.506), tx(23.52), ty(10.92))
      ..close();

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

/// Monochrome GitHub mark matching `docs/stitch/sign_in_oauth/code.html`.
class GitHubMarkIcon extends StatelessWidget {
  const GitHubMarkIcon({
    super.key,
    this.size = 18,
    this.color,
  });

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.onSurface;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _GitHubMarkPainter(color: effectiveColor),
      ),
    );
  }
}

class _GitHubMarkPainter extends CustomPainter {
  const _GitHubMarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Outer circular mark with clean silhouette matching the Stitch Octocat badge.
    final path = Path()
      ..addOval(Rect.fromLTWH(2 * s, 2 * s, 20 * s, 20 * s));

    final cutout = Path()
      ..moveTo(9.8 * s, 22 * s)
      ..lineTo(9.8 * s, 18.8 * s)
      ..cubicTo(9.8 * s, 18.0 * s, 10.1 * s, 17.4 * s, 10.5 * s, 17.0 * s)
      ..cubicTo(7.4 * s, 16.6 * s, 5.8 * s, 15.1 * s, 5.8 * s, 12.1 * s)
      ..cubicTo(5.8 * s, 11.0 * s, 6.2 * s, 10.0 * s, 6.9 * s, 9.2 * s)
      ..cubicTo(6.7 * s, 8.4 * s, 6.7 * s, 7.5 * s, 7.0 * s, 6.6 * s)
      ..cubicTo(7.8 * s, 6.6 * s, 8.8 * s, 7.0 * s, 9.6 * s, 7.6 * s)
      ..cubicTo(11.1 * s, 7.2 * s, 12.9 * s, 7.2 * s, 14.4 * s, 7.6 * s)
      ..cubicTo(15.2 * s, 7.0 * s, 16.2 * s, 6.6 * s, 17.0 * s, 6.6 * s)
      ..cubicTo(17.3 * s, 7.5 * s, 17.3 * s, 8.4 * s, 17.1 * s, 9.2 * s)
      ..cubicTo(17.8 * s, 10.0 * s, 18.2 * s, 11.0 * s, 18.2 * s, 12.1 * s)
      ..cubicTo(18.2 * s, 15.1 * s, 16.6 * s, 16.6 * s, 13.5 * s, 17.0 * s)
      ..cubicTo(13.9 * s, 17.4 * s, 14.2 * s, 18.1 * s, 14.2 * s, 18.9 * s)
      ..lineTo(14.2 * s, 22 * s)
      ..lineTo(9.8 * s, 22 * s)
      ..close();

    final combined = Path.combine(PathOperation.difference, path, cutout);
    canvas.drawPath(combined, paint);
  }

  @override
  bool shouldRepaint(covariant _GitHubMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
