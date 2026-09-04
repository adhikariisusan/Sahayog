import 'package:flutter/material.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';

/// Sahayog's mark: a shield (trust) around a handyman glyph on a gold base
/// (service, warmth). Built from shapes rather than an image asset since
/// the repo doesn't ship a brand asset yet — swap `_ShieldMark` for
/// `Image.asset(...)` here if one is added later; call sites don't change.
class SahayogLogo extends StatelessWidget {
  const SahayogLogo({super.key, this.size = 96, this.showWordmark = true});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ShieldMarkPainter()),
    );

    if (!showWordmark) return mark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(height: size * 0.12),
        Text(
          'Sahayog',
          style: TextStyle(
            fontSize: size * 0.34,
            fontWeight: FontWeight.w800,
            color: AppColors.primaryBlue,
            letterSpacing: 0.2,
          ),
        ),
        SizedBox(height: size * 0.04),
        Text(
          'Your Services, Our Priority',
          style: TextStyle(fontSize: size * 0.12, color: AppColors.textMuted, letterSpacing: 0.3),
        ),
      ],
    );
  }
}

class _ShieldMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final shieldPath = Path()
      ..moveTo(w * 0.5, h * 0.02)
      ..lineTo(w * 0.92, h * 0.18)
      ..lineTo(w * 0.92, h * 0.52)
      ..cubicTo(w * 0.92, h * 0.78, w * 0.74, h * 0.94, w * 0.5, h * 0.99)
      ..cubicTo(w * 0.26, h * 0.94, w * 0.08, h * 0.78, w * 0.08, h * 0.52)
      ..lineTo(w * 0.08, h * 0.18)
      ..close();

    canvas.drawPath(shieldPath, Paint()..color = Colors.white);
    canvas.drawPath(
      shieldPath,
      Paint()
        ..color = AppColors.primaryBlue
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.06,
    );

    canvas.save();
    canvas.clipPath(shieldPath);

    final basePath = Path()
      ..moveTo(w * 0.08, h * 0.62)
      ..quadraticBezierTo(w * 0.5, h * 0.46, w * 0.92, h * 0.62)
      ..lineTo(w * 0.92, h * 1.0)
      ..lineTo(w * 0.08, h * 1.0)
      ..close();
    canvas.drawPath(basePath, Paint()..color = AppColors.gold);
    canvas.restore();

    final iconPainter = TextPainter(textDirection: TextDirection.ltr)
      ..text = TextSpan(
        text: String.fromCharCode(Icons.handyman.codePoint),
        style: TextStyle(
          fontSize: w * 0.34,
          fontFamily: Icons.handyman.fontFamily,
          package: Icons.handyman.fontPackage,
          color: AppColors.primaryBlue,
        ),
      )
      ..layout();
    iconPainter.paint(canvas, Offset((w - iconPainter.width) / 2, h * 0.28));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
