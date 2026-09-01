import 'dart:math' as math;

import 'package:flutter/material.dart';

class DudivoProfileBadge extends StatelessWidget {
  final String style;
  final double size;

  const DudivoProfileBadge({
    super.key,
    this.style = 'orbit',
    this.size = 30,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DudivoBadgePainter(style),
      ),
    );
  }
}

class _DudivoBadgePainter extends CustomPainter {
  final String style;

  const _DudivoBadgePainter(this.style);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2,
      size.height / 2,
    );

    final radius = size.width * 0.39;

    final background = Paint()
      ..shader = const LinearGradient(
        colors: [
          Color(0xFF6750A4),
          Color(0xFF00A6A6),
        ],
      ).createShader(
        Rect.fromCircle(
          center: center,
          radius: radius,
        ),
      );

    canvas.drawCircle(
      center,
      radius,
      background,
    );

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.075
      ..color = Colors.white;

    canvas.drawCircle(
      center,
      radius * 0.78,
      ring,
    );

    if (style == 'halo') {
      final halo = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.045
        ..color = Colors.white70;

      canvas.drawCircle(
        center,
        radius * 1.08,
        halo,
      );
    }

    if (style == 'founder') {
      final founderRing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.060
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFFFC107),
            Color(0xFFFF8F00),
          ],
        ).createShader(
          Rect.fromCircle(
            center: center,
            radius: radius * 1.15,
          ),
        );

      canvas.drawCircle(
        center,
        radius * 1.12,
        founderRing,
      );

      final crown = Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFFFFD54F);

      final crownPath = Path()
        ..moveTo(
          center.dx - radius * 0.50,
          center.dy + radius * 0.12,
        )
        ..lineTo(
          center.dx - radius * 0.42,
          center.dy - radius * 0.42,
        )
        ..lineTo(
          center.dx,
          center.dy - radius * 0.08,
        )
        ..lineTo(
          center.dx + radius * 0.42,
          center.dy - radius * 0.42,
        )
        ..lineTo(
          center.dx + radius * 0.50,
          center.dy + radius * 0.12,
        )
        ..close();

      canvas.drawPath(crownPath, crown);
    }



    if (style == 'pulse') {
      final pulse = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.035
        ..color = Colors.white54;

      canvas.drawCircle(
        center,
        radius * 1.16,
        pulse,
      );
    }

    if (style == 'spark') {
      final spark = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;

      for (var i = 0; i < 4; i++) {
        final angle =
            i * math.pi / 2 + math.pi / 4;

        final point = Offset(
          center.dx +
              math.cos(angle) * radius * 0.70,
          center.dy +
              math.sin(angle) * radius * 0.70,
        );

        canvas.drawCircle(
          point,
          size.width * 0.055,
          spark,
        );
      }
    }

    final star = Path();

    for (var i = 0; i < 8; i++) {
      final angle =
          -math.pi / 2 + i * math.pi / 4;

      final r = i.isEven
          ? radius * 0.43
          : radius * 0.18;

      final point = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );

      if (i == 0) {
        star.moveTo(point.dx, point.dy);
      } else {
        star.lineTo(point.dx, point.dy);
      }
    }

    star.close();

    canvas.drawPath(
      star,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(
    covariant _DudivoBadgePainter oldDelegate,
  ) {
    return oldDelegate.style != style;
  }
}
