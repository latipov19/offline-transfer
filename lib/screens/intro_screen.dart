import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants/app_constants.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/glass.dart';
import 'home_screen.dart';

/// Launch sequence: two light particles (the two phones) spiral into the logo,
/// a flash and shock rings mark the "connection", a specular sweep crosses the
/// icon, the name tracks in, then the logo flies into the home header (Hero).
/// Tap to skip; skipped entirely when the system asks for reduced motion.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  static const logoHeroTag = 'app-logo';

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2100),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed && !_reducedMotion) _finish();
    });
  bool _started = false;
  bool _left = false;
  bool _reducedMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      // Show the final frame and leave after it; navigating while building is not allowed.
      _reducedMotion = true;
      _controller.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _skip() {
    if (_left || _controller.value > 0.9) return;
    HapticFeedback.selectionClick();
    _controller.animateTo(1, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  void _finish() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 650),
        pageBuilder: (_, _, _) => const HomeScreen(),
        transitionsBuilder: (context, animation, _, child) => FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    final l = context.l10n;
    return Scaffold(
      backgroundColor: c.base,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _skip,
        child: AuroraBackground(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              return Stack(
                children: [
                  Center(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: 220,
                            child: CustomPaint(
                              painter: _IntroEffects(t, c.brand),
                              child: Center(child: _AnimatedLogo(t: t)),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Reveal(
                            t: _interval(t, 0.48, 0.8, Curves.easeOutCubic),
                            offset: 18,
                            child: Text(
                              AppConstants.appName,
                              textAlign: TextAlign.center,
                              style: AppText.title1.copyWith(
                                color: c.label,
                                // Letters "track in" as they appear.
                                letterSpacing:
                                    ui.lerpDouble(9, -0.6, _interval(t, 0.48, 0.86, Curves.easeOutCubic)),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _Reveal(
                            t: _interval(t, 0.62, 0.92, Curves.easeOutCubic),
                            offset: 12,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 32),
                              child: Text(
                                l.introTagline,
                                textAlign: TextAlign.center,
                                style: AppText.subhead.copyWith(color: c.secondaryLabel),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.paddingOf(context).bottom + 22,
                    child: Opacity(
                      opacity: _interval(t, 0.72, 1, Curves.easeOut),
                      child: Text(
                        l.createdBy('Latipov'),
                        textAlign: TextAlign.center,
                        style: AppText.footnote.copyWith(color: c.tertiaryLabel),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

double _interval(double t, double begin, double end, [Curve curve = Curves.linear]) =>
    curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

class _Reveal extends StatelessWidget {
  const _Reveal({required this.t, required this.offset, required this.child});

  final double t;
  final double offset;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: t,
    child: Transform.translate(offset: Offset(0, offset * (1 - t)), child: child),
  );
}

class _AnimatedLogo extends StatelessWidget {
  const _AnimatedLogo({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    // Settles in from the system splash: slightly larger, tilted in 3D.
    final settle = _interval(t, 0, 0.3, Curves.easeOutBack);
    final tilt = 1 - _interval(t, 0, 0.42, Curves.easeOutCubic);
    // Bounce when the two particles merge into it.
    final merge = _interval(t, 0.6, 0.78);
    final scale = ui.lerpDouble(1.3, 1, settle)! * (1 + 0.09 * math.sin(math.pi * merge));
    final transform = Matrix4.identity()
      ..setEntry(3, 2, 0.0014)
      ..rotateY(0.85 * tilt)
      ..rotateX(-0.3 * tilt)
      ..scaleByDouble(scale, scale, 1, 1);
    Widget logo = const AppLogo(size: 112, heroTag: IntroScreen.logoHeroTag);
    final sweep = _interval(t, 0.66, 0.94, Curves.easeInOut);
    if (sweep > 0 && sweep < 1) {
      // Specular highlight crossing the glass icon.
      logo = ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment(-2.2 + 4.4 * sweep, -1),
          end: Alignment(-1.2 + 4.4 * sweep, 1),
          colors: [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0.3, 0.5, 0.7],
        ).createShader(bounds),
        child: logo,
      );
    }
    return Opacity(
      opacity: _interval(t, 0, 0.14),
      child: Transform(alignment: Alignment.center, transform: transform, child: logo),
    );
  }
}

/// Particles, flash and shock rings, all painted in one pass.
class _IntroEffects extends CustomPainter {
  const _IntroEffects(this.t, this.colors);

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);

    // Two "devices" spiralling into the logo, with fading comet trails.
    final orbit = _interval(t, 0.06, 0.64);
    if (orbit > 0 && orbit < 1) {
      for (var p = 0; p < 2; p++) {
        final color = p == 0 ? colors.first : colors.last;
        for (var trail = 7; trail >= 0; trail--) {
          final k = (orbit - trail * 0.018).clamp(0.0, 1.0);
          final angle = -math.pi / 2 + p * math.pi + k * math.pi * 2.4;
          final radius = ui.lerpDouble(150, 8, Curves.easeInCubic.transform(k))!;
          final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
          final fade = 1 - trail / 8;
          canvas.drawCircle(
            point,
            (trail == 0 ? 6.0 : 4.5) * fade,
            Paint()
              ..color = color.withValues(alpha: 0.85 * fade)
              ..maskFilter = trail == 0 ? const MaskFilter.blur(BlurStyle.normal, 5) : null,
          );
          if (trail == 0) {
            canvas.drawCircle(point, 2.6, Paint()..color = Colors.white.withValues(alpha: 0.95));
          }
        }
      }
    }

    // Flash at the moment of connection.
    final flash = _interval(t, 0.6, 0.86);
    if (flash > 0 && flash < 1) {
      final radius = ui.lerpDouble(30, 170, Curves.easeOut.transform(flash))!;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(center, radius, [
            Colors.white.withValues(alpha: 0.55 * (1 - flash)),
            colors[1].withValues(alpha: 0.25 * (1 - flash)),
            Colors.transparent,
          ], const [0, 0.45, 1]),
      );
    }

    // Shock rings travelling outwards.
    for (var i = 0; i < 3; i++) {
      final ring = _interval(t, 0.62 + i * 0.07, 0.97 + i * 0.03, Curves.easeOutCubic);
      if (ring <= 0 || ring >= 1) continue;
      final radius = ui.lerpDouble(62, 230, ring)!;
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ui.lerpDouble(3.2, 0.6, ring)!
          ..shader = SweepGradient(
            colors: [...colors, colors.first]
                .map((c) => c.withValues(alpha: 0.7 * (1 - ring)))
                .toList(),
            transform: GradientRotation(ring * math.pi),
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_IntroEffects old) => old.t != t || old.colors != colors;
}
