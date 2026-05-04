import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// Brand base color
const Color kPrimaryNavy = Color(0xFF203A57);

/// Premium soft accents (allowed)
const Color kIndigo = Color.fromARGB(255, 91, 116, 255);
const Color kSky = Color(0xFF2FB7F7);
const Color kTeal = Color(0xFF2ED5B6);
const Color kCoral = Color(0xFFFF6B6B);

const LinearGradient kPremiumBg = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [
    Color(0xFFFFFFFF),
    Color(0xFFF7FAFF),
    Color(0xFFF2F6FF),
    Color(0xFFFFFFFF),
  ],
);

ThemeData safeBandTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: kPrimaryNavy,
        brightness: Brightness.light,
      ).copyWith(
        primary: kPrimaryNavy,
        onPrimary: Colors.white,
        surface: Colors.white,
        onSurface: const Color(0xFF0B1220),
      );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Colors.black.withOpacity(0.82),
      behavior: SnackBarBehavior.floating,
    ),
    dividerTheme: DividerThemeData(color: kPrimaryNavy.withOpacity(0.10)),
  );
}

/// ✅ Aurora Background (NO balls) + subtle animation
class SafeBandBackground extends StatefulWidget {
  final Widget child;
  const SafeBandBackground({super.key, required this.child});

  @override
  State<SafeBandBackground> createState() => _SafeBandBackgroundState();
}

class _SafeBandBackgroundState extends State<SafeBandBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: kPremiumBg),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _AuroraPainter(t: _c.value)),
              ),
              widget.child,
            ],
          );
        },
      ),
    );
  }
}

class _AuroraPainter extends CustomPainter {
  final double t;
  _AuroraPainter({required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Soft diagonal haze
    final haze = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          kIndigo.withOpacity(0.10),
          kSky.withOpacity(0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, haze);

    // Waves (top)
    _drawWave(
      canvas,
      size,
      yBase: size.height * 0.18,
      amp: 26,
      freq: 1.6,
      phase: (t * math.pi * 2) * 0.9,
      blurSigma: 26,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.centerRight,
        colors: [
          kIndigo.withOpacity(0.22),
          kSky.withOpacity(0.14),
          Colors.transparent,
        ],
        stops: const [0.0, 0.6, 1.0],
      ),
      toTop: true,
    );

    // Waves (middle ribbon)
    _drawWave(
      canvas,
      size,
      yBase: size.height * 0.52,
      amp: 34,
      freq: 1.2,
      phase: (t * math.pi * 2) * 1.2 + 1.4,
      blurSigma: 34,
      gradient: LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          kSky.withOpacity(0.10),
          kTeal.withOpacity(0.16),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ),
      toTop: false,
    );

    // Waves (bottom)
    _drawWave(
      canvas,
      size,
      yBase: size.height * 0.84,
      amp: 30,
      freq: 1.5,
      phase: (t * math.pi * 2) * 0.85 + 2.2,
      blurSigma: 30,
      gradient: LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.bottomRight,
        colors: [
          kTeal.withOpacity(0.18),
          kCoral.withOpacity(0.10),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ),
      toTop: false,
    );

    // Tiny soft sparkle dots (very subtle)
    final dotPaint = Paint()..color = kPrimaryNavy.withOpacity(0.04);
    for (int i = 0; i < 22; i++) {
      final dx = (i * 37.0 + size.width * (0.12 + t * 0.15)) % size.width;
      final dy = (i * 71.0 + size.height * (0.10 + t * 0.20)) % size.height;
      canvas.drawCircle(Offset(dx, dy), 1.2, dotPaint);
    }
  }

  void _drawWave(
    Canvas canvas,
    Size size, {
    required double yBase,
    required double amp,
    required double freq,
    required double phase,
    required double blurSigma,
    required Gradient gradient,
    required bool toTop,
  }) {
    final steps = 28;
    final path = Path();

    double yAt(double x) {
      final nx = x / size.width;
      return yBase + math.sin((nx * freq * math.pi * 2) + phase) * amp;
    }

    path.moveTo(0, yAt(0));
    for (int i = 1; i <= steps; i++) {
      final x = size.width * (i / steps);
      path.lineTo(x, yAt(x));
    }

    if (toTop) {
      path.lineTo(size.width, 0);
      path.lineTo(0, 0);
    } else {
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
    }
    path.close();

    final paint = Paint()
      ..shader = gradient.createShader(Offset.zero & size)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// ✅ Premium glass
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final BorderRadius borderRadius;
  final double blur;
  final double opacity;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.blur = 18,
    this.opacity = 0.88,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(opacity),
            borderRadius: borderRadius,
            border: Border.all(color: kPrimaryNavy.withOpacity(0.10)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.06),
                blurRadius: 24,
                spreadRadius: 1,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    );
  }
}

/// ✅ Soft premium outline (kept name to avoid breaking imports)
class NeonOutline extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;
  final double stroke;

  const NeonOutline({
    super.key,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(22)),
    this.stroke = 1.2,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            kPrimaryNavy.withOpacity(0.18),
            kIndigo.withOpacity(0.10),
            kTeal.withOpacity(0.10),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(stroke),
        child: ClipRRect(borderRadius: radius, child: child),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  const SectionTitle(this.title, {super.key, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: t.titleLarge?.copyWith(
            fontWeight: FontWeight.w900,
            letterSpacing: 0.2,
            fontSize: 20,
            color: onSurface.withOpacity(0.92),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: t.bodyMedium?.copyWith(
              color: onSurface.withOpacity(0.66),
              height: 1.25,
            ),
          ),
        ],
      ],
    );
  }
}

class EmptyTabCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const EmptyTabCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final onSurface = Theme.of(context).colorScheme.onSurface;

    return NeonOutline(
      radius: BorderRadius.circular(22),
      stroke: 1,
      child: GlassCard(
        opacity: 0.90,
        borderRadius: BorderRadius.circular(22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    kIndigo.withOpacity(0.18),
                    kSky.withOpacity(0.14),
                    kTeal.withOpacity(0.14),
                  ],
                ),
                border: Border.all(color: kPrimaryNavy.withOpacity(0.10)),
              ),
              child: Icon(icon, color: kPrimaryNavy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: onSurface.withOpacity(0.90),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      message,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: onSurface.withOpacity(0.65),
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nice transition helper
Widget switcherTransition(Widget child, Animation<double> anim) {
  final curve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
  final slide = Tween<Offset>(
    begin: const Offset(0.05, 0),
    end: Offset.zero,
  ).animate(curve);
  final scale = Tween<double>(begin: 0.985, end: 1.0).animate(curve);

  return FadeTransition(
    opacity: curve,
    child: SlideTransition(
      position: slide,
      child: ScaleTransition(scale: scale, child: child),
    ),
  );
}
