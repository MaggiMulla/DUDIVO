import 'dart:math' as math;

import 'package:flutter/material.dart';

class DudivoIntroPage extends StatefulWidget {
  final VoidCallback onFinished;

  const DudivoIntroPage({
    super.key,
    required this.onFinished,
  });

  @override
  State<DudivoIntroPage> createState() => _DudivoIntroPageState();
}

class _DudivoIntroPageState extends State<DudivoIntroPage>
    with TickerProviderStateMixin {
  late final AnimationController _controller;

  late final Animation<double> _flight;
  late final Animation<double> _wing;
  late final Animation<double> _letters;
  late final Animation<double> _settle;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );

    _flight = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.0,
        0.40,
        curve: Curves.easeInOutCubic,
      ),
    );

    _wing = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.30,
        0.62,
        curve: Curves.easeInOutBack,
      ),
    );

    _letters = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.52,
        0.86,
        curve: Curves.easeOutCubic,
      ),
    );

    _settle = CurvedAnimation(
      parent: _controller,
      curve: const Interval(
        0.82,
        1.0,
        curve: Curves.easeOutBack,
      ),
    );

    _start();
  }

  Future<void> _start() async {
    await _controller.forward();

    if (!mounted) return;

    await Future<void>.delayed(
      const Duration(milliseconds: 350),
    );

    if (mounted) {
      widget.onFinished();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final flight = _flight.value;
            final wing = _wing.value;
            final letters = _letters.value;
            final settle = _settle.value;

            final birdX = math.sin(
                  flight * math.pi * 1.15,
                ) *
                115;

            final birdY = 85 -
                (flight * 170) +
                math.sin(flight * math.pi * 2) * 16;

            final birdScale =
                0.72 + (flight * 0.28);

            final birdOpacity =
                1.0 - (math.max(0.0, letters - 0.25) / 0.75);

            final logoScale =
                0.96 + (0.04 * settle);

            return Transform.scale(
              scale: logoScale,
              child: SizedBox(
                height: 150,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    _FlyingBird(
                      x: birdX,
                      y: birdY,
                      scale: birdScale,
                      opacity: birdOpacity,
                    ),

                    _DudivoLogo(
                      wingProgress: wing,
                      lettersProgress: letters,
                      color: scheme.primary,
                      textColor: scheme.onSurface,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FlyingBird extends StatelessWidget {
  final double x;
  final double y;
  final double scale;
  final double opacity;

  const _FlyingBird({
    required this.x,
    required this.y,
    required this.scale,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      top: 75 + y,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(x, 0),
            child: Transform.scale(
              scale: scale,
              child: const Text(
                '🐥',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 62,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DudivoLogo extends StatelessWidget {
  final double wingProgress;
  final double lettersProgress;
  final Color color;
  final Color textColor;

  const _DudivoLogo({
    required this.wingProgress,
    required this.lettersProgress,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final wing = Curves.easeInOutBack.transform(
      wingProgress.clamp(0.0, 1.0),
    );

    return SizedBox(
      height: 80,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _Letters(
            text: 'DUDI',
            progress: lettersProgress,
            color: textColor,
          ),

          const SizedBox(width: 2),

          SizedBox(
            width: 48,
            height: 65,
            child: CustomPaint(
              painter: _WingVPainter(
                progress: wing,
                color: color,
              ),
            ),
          ),

          const SizedBox(width: 2),

          _Letters(
            text: 'O',
            progress: (lettersProgress - 0.22)
                .clamp(0.0, 1.0),
            color: textColor,
          ),
        ],
      ),
    );
  }
}

class _Letters extends StatelessWidget {
  final String text;
  final double progress;
  final Color color;

  const _Letters({
    required this.text,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final characters = text.split('');

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        characters.length,
        (index) {
          final start = index * 0.12;

          final local = ((progress - start) / 0.55)
              .clamp(0.0, 1.0);

          final curved = Curves.easeOutBack.transform(
            local,
          );

          return Opacity(
            opacity: local,
            child: Transform.translate(
              offset: Offset(
                0,
                20 * (1 - curved),
              ),
              child: Transform.scale(
                scale: 0.65 + (0.35 * curved),
                child: Text(
                  characters[index],
                  style: TextStyle(
                    fontSize: 35,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                    color: color,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WingVPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _WingVPainter({
    required this.progress,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final center = Offset(
      size.width / 2,
      size.height * 0.28,
    );

    final startLeft = Offset(
      size.width * 0.10,
      size.height * 0.12,
    );

    final startRight = Offset(
      size.width * 0.90,
      size.height * 0.12,
    );

    final leftEnd = Offset(
      size.width * 0.50,
      size.height * 0.82,
    );

    final rightEnd = Offset(
      size.width * 0.50,
      size.height * 0.82,
    );

    final left = Offset.lerp(
      startLeft,
      leftEnd,
      progress,
    )!;

    final right = Offset.lerp(
      startRight,
      rightEnd,
      progress,
    )!;

    final leftStart = Offset.lerp(
      center,
      startLeft,
      progress,
    )!;

    final rightStart = Offset.lerp(
      center,
      startRight,
      progress,
    )!;

    canvas.drawLine(
      leftStart,
      left,
      paint,
    );

    canvas.drawLine(
      rightStart,
      right,
      paint,
    );
  }

  @override
  bool shouldRepaint(
    covariant _WingVPainter oldDelegate,
  ) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color;
  }
}
