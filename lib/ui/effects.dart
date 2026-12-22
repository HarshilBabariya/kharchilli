import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_state.dart';
import '../core/catalogs.dart';
import '../core/l10n.dart';
import '../core/models.dart';
import '../core/notifier.dart';
import 'avatar.dart';
import 'glyphs.dart';
import 'theme.dart';
import 'widgets.dart';

enum Burst { confetti, fireworks, colours, snow, petals, kites, lights }

Burst burstFor(FestivalPack pack) => switch (pack) {
      FestivalPack.diwali || FestivalPack.newYear => Burst.fireworks,
      FestivalPack.holi => Burst.colours,
      FestivalPack.christmas => Burst.snow,
      FestivalPack.uttarayan => Burst.kites,
      FestivalPack.tiranga => Burst.confetti,
      FestivalPack.ganesh || FestivalPack.rakhi => Burst.petals,
      FestivalPack.navratri => Burst.lights,
    };

List<Color> coloursFor(FestivalPack pack) {
  if (pack == FestivalPack.tiranga) return const [Color(0xFFFF9933), Colors.white, Color(0xFF138808)];
  if (pack == FestivalPack.christmas) return const [Colors.white, Color(0xFFE3F2FD)];
  final p = paletteOf(pack.themeId);
  return [Color(p.primary), Color(p.secondary), Color(p.tertiary)];
}

const partyColours = [Color(0xFFE8203F), Color(0xFFFFB627), Color(0xFF2EC4B6), Color(0xFF7C4DFF), Color(0xFFFF6FB5), Color(0xFF3B82F6)];

/// A particle show driven purely by time, so it needs no per-frame state.
class ParticleField extends StatefulWidget {
  const ParticleField({super.key, required this.kind, this.colours = partyColours, this.loop = false, this.duration = const Duration(milliseconds: 3200), this.onDone});
  final Burst kind;
  final List<Color> colours;
  final bool loop;
  final Duration duration;
  final VoidCallback? onDone;

  @override
  State<ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<ParticleField> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void initState() {
    super.initState();
    if (widget.loop) {
      _c.repeat();
    } else {
      _c.forward().whenComplete(() => widget.onDone?.call());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(size: Size.infinite, painter: _ParticlePainter(widget.kind, widget.colours, _c.value, widget.loop))),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.kind, this.colours, this.t, this.loop);
  final Burst kind;
  final List<Color> colours;
  final double t;
  final bool loop;

  static double _r(int seed, int salt) {
    final x = sin(seed * 127.1 + salt * 311.7) * 43758.5453;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (kind) {
      case Burst.confetti:
        _falling(canvas, size, 90, confetti: true);
      case Burst.snow:
        _falling(canvas, size, 70, round: true);
      case Burst.petals || Burst.lights:
        _falling(canvas, size, 60, glow: kind == Burst.lights);
      case Burst.fireworks:
        _fireworks(canvas, size);
      case Burst.colours:
        _colours(canvas, size);
      case Burst.kites:
        _kites(canvas, size);
    }
  }

  void _falling(Canvas canvas, Size size, int count, {bool confetti = false, bool round = false, bool glow = false}) {
    final fade = loop ? 1.0 : (1 - (t - 0.75).clamp(0.0, 0.25) * 4).toDouble();
    for (var i = 0; i < count; i++) {
      final delay = _r(i, 1) * (loop ? 1 : 0.35);
      final speed = 0.8 + _r(i, 2) * 0.9;
      var life = (t - delay) * speed * (loop ? 1 : 1.5);
      if (loop) life = (life % 1 + 1) % 1;
      if (life < 0) continue;
      final x = _r(i, 3) * size.width + sin(life * 6 + i) * 22;
      final y = -30 + life * (size.height + 60);
      final colour = colours[i % colours.length].withValues(alpha: fade * (round ? 0.9 : 1));
      final s = 5 + _r(i, 4) * 7;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(life * 9 * (_r(i, 5) - 0.5) * 2);
      if (confetti) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 1.5, height: s * 0.8 * cos(life * 14 + i).abs() + 1.5), const Radius.circular(1.5)), Paint()..color = colour);
      } else if (round) {
        canvas.drawCircle(Offset.zero, s * 0.38, Paint()..color = colour);
      } else {
        if (glow) canvas.drawCircle(Offset.zero, s, Paint()..color = colour.withValues(alpha: 0.22 * fade));
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: glow ? s * 0.8 : s * 1.3, height: s * 0.8), Paint()..color = colour);
      }
      canvas.restore();
    }
  }

  void _fireworks(Canvas canvas, Size size) {
    for (var b = 0; b < 4; b++) {
      final start = b * 0.2;
      final local = ((t - start) / 0.42).clamp(0.0, 1.0).toDouble();
      if (local <= 0 || local >= 1) continue;
      final centre = Offset(size.width * (0.2 + _r(b, 7) * 0.6), size.height * (0.18 + _r(b, 8) * 0.3));
      if (local < 0.3) {
        final rise = local / 0.3;
        final from = Offset(centre.dx, size.height);
        final head = Offset.lerp(from, centre, Curves.easeOut.transform(rise))!;
        canvas.drawLine(Offset.lerp(from, centre, max(rise - 0.25, 0.0))!, head, Paint()
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFD27A));
        continue;
      }
      final burst = Curves.easeOutCubic.transform((local - 0.3) / 0.7);
      final fade = 1 - (local - 0.3) / 0.7;
      for (var i = 0; i < 46; i++) {
        final angle = i / 46 * 2 * pi + _r(i, b) * 0.3;
        final reach = size.width * (0.16 + _r(i, b + 11) * 0.2) * burst;
        final p = centre + Offset(cos(angle) * reach, sin(angle) * reach + burst * burst * 46);
        final colour = colours[(i + b) % colours.length].withValues(alpha: fade);
        canvas.drawCircle(p, 2.4 + 2.2 * fade, Paint()..color = colour);
        canvas.drawLine(p, Offset.lerp(p, centre, 0.12)!, Paint()
          ..strokeWidth = 1.6
          ..color = colour.withValues(alpha: fade * 0.5));
      }
    }
  }

  void _colours(Canvas canvas, Size size) {
    for (var i = 0; i < 12; i++) {
      final start = _r(i, 1) * 0.5;
      final local = ((t - start) / 0.5).clamp(0.0, 1.0).toDouble();
      if (local <= 0) continue;
      final centre = Offset(_r(i, 2) * size.width, size.height * (0.15 + _r(i, 3) * 0.7));
      final grow = Curves.easeOutCubic.transform(local);
      final colour = colours[i % colours.length];
      canvas.drawCircle(centre, size.width * (0.08 + _r(i, 4) * 0.14) * grow, Paint()..color = colour.withValues(alpha: 0.42 * (1 - local)));
      for (var d = 0; d < 9; d++) {
        final angle = d / 9 * 2 * pi + i;
        final reach = size.width * 0.22 * grow * (0.5 + _r(d, i) * 0.5);
        canvas.drawCircle(centre + Offset(cos(angle) * reach, sin(angle) * reach + grow * 30), 4 * (1 - local) + 1.5, Paint()..color = colour.withValues(alpha: 1 - local));
      }
    }
  }

  void _kites(Canvas canvas, Size size) {
    for (var i = 0; i < 4; i++) {
      final local = ((t - i * 0.1) / 0.75).clamp(0.0, 1.0).toDouble();
      if (local <= 0 || local >= 1) continue;
      final x = size.width * (0.1 + 0.8 * _r(i, 2)) + sin(local * 6 + i) * 30;
      final y = size.height * (1.05 - local * 1.2);
      const s = 26.0;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(sin(local * 9 + i) * 0.25);
      final a = colours[i % colours.length], b = colours[(i + 1) % colours.length];
      canvas.drawPath(Path()..moveTo(0, -s)..lineTo(s * 0.8, 0)..lineTo(0, s)..close(), Paint()..color = a);
      canvas.drawPath(Path()..moveTo(0, -s)..lineTo(-s * 0.8, 0)..lineTo(0, s)..close(), Paint()..color = b);
      final tail = Path()..moveTo(0, s);
      for (var k = 1; k <= 5; k++) {
        tail.lineTo(sin(local * 12 + k) * 8, s + k * 12);
      }
      canvas.drawPath(tail, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = a);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => true;
}

class Flame extends StatefulWidget {
  const Flame({super.key, this.size = 44, this.lit = true, this.pack, this.animate = true});
  final double size;
  final bool lit;
  final FestivalPack? pack;
  final bool animate;

  @override
  State<Flame> createState() => _FlameState();
}

class _FlameState extends State<Flame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant Flame old) {
    super.didUpdateWidget(old);
    if (widget.animate != old.animate) {
      if (widget.animate) {
        _c.repeat();
      } else {
        _c.stop();
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activePack = widget.pack ?? AppScope.of(context).activeFestivalPack;
    if (activePack != null) {
      return AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Opacity(
          opacity: widget.lit ? 1.0 : 0.36,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _FestiveStreakPainter(activePack, widget.animate ? _c.value : 0.0, widget.lit),
          ),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(
        size: Size.square(widget.size),
        painter: _FlamePainter(widget.animate ? _c.value : 0.0, widget.lit, context.cs.onSurfaceVariant),
      ),
    );
  }
}

/// Fallback icon metadata for small monochrome badges (export/share cards).
(IconData, List<Color>, bool) festiveStreakStyle(FestivalPack pack) => switch (pack) {
      FestivalPack.christmas => (Icons.ac_unit_rounded, const [Color(0xFF80DEEA), Color(0xFFFFFFFF)], false),
      FestivalPack.diwali => (Icons.local_fire_department_rounded, const [Color(0xFFFFD54F), Color(0xFFFF6D00)], false),
      FestivalPack.holi => (Icons.palette_rounded, const [Color(0xFFFF4081), Color(0xFFFFD740), Color(0xFF00E5FF)], false),
      FestivalPack.uttarayan => (Icons.change_history_rounded, const [Color(0xFF29B6F6), Color(0xFFFFCA28)], false),
      FestivalPack.tiranga => (Icons.flag_rounded, const [Color(0xFFFF9933), Color(0xFFFFFFFF), Color(0xFF138808)], false),
      FestivalPack.rakhi => (Icons.auto_awesome_rounded, const [Color(0xFFF06292), Color(0xFFFFD54F)], false),
      FestivalPack.ganesh => (Icons.temple_hindu_rounded, const [Color(0xFFFF7043), Color(0xFFFFCA28)], false),
      FestivalPack.navratri => (Icons.music_note_rounded, const [Color(0xFFEF5350), Color(0xFFFFB300)], false),
      FestivalPack.newYear => (Icons.auto_awesome_rounded, const [Color(0xFFB388FF), Color(0xFFFFD54F)], false),
    };

IconData streakIconFor(FestivalPack? pack) => pack == null ? Icons.local_fire_department_rounded : festiveStreakStyle(pack).$1;

class _FestiveStreakPainter extends CustomPainter {
  _FestiveStreakPainter(this.pack, this.t, this.lit);
  final FestivalPack pack;
  final double t;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final phase = sin(t * 2 * pi);
    switch (pack) {
      case FestivalPack.uttarayan:
        _paintKite(canvas, w, h, phase);
      case FestivalPack.tiranga:
        _paintTiranga(canvas, w, h, phase);
      case FestivalPack.holi:
        _paintHoli(canvas, w, h, phase);
      case FestivalPack.rakhi:
        _paintRakhi(canvas, w, h, phase);
      case FestivalPack.ganesh:
        _paintModak(canvas, w, h, phase);
      case FestivalPack.navratri:
        _paintDandiya(canvas, w, h, phase);
      case FestivalPack.diwali:
        _paintDiya(canvas, w, h, phase);
      case FestivalPack.christmas:
        _paintSnowflake(canvas, w, h, phase);
      case FestivalPack.newYear:
        _paintFirework(canvas, w, h, phase);
    }
  }

  void _paintKite(Canvas canvas, double w, double h, double phase) {
    canvas.save();
    canvas.translate(w * 0.5, h * 0.44);
    canvas.rotate(lit ? phase * 0.07 : 0);
    final r = w * 0.36;
    final top = Offset(0, -r);
    final right = Offset(r * 0.86, 0);
    final bottom = Offset(0, r);
    final left = Offset(-r * 0.86, 0);

    // Left panel (sky blue)
    canvas.drawPath(
      Path()..moveTo(top.dx, top.dy)..lineTo(left.dx, left.dy)..lineTo(bottom.dx, bottom.dy)..close(),
      Paint()..color = const Color(0xFF29B6F6),
    );
    // Right panel (marigold gold)
    canvas.drawPath(
      Path()..moveTo(top.dx, top.dy)..lineTo(right.dx, right.dy)..lineTo(bottom.dx, bottom.dy)..close(),
      Paint()..color = const Color(0xFFFFB300),
    );
    // Bottom triangular tail fin (coral red)
    canvas.drawPath(
      Path()
        ..moveTo(0, r * 0.92)
        ..lineTo(-r * 0.34, r * 1.38)
        ..lineTo(r * 0.34, r * 1.38)
        ..close(),
      Paint()..color = const Color(0xFFFF5252),
    );
    // Wooden cross-frame spine & curved bow
    final spar = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = w * 0.045
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(top, bottom, spar);
    canvas.drawPath(
      Path()..moveTo(left.dx, left.dy)..quadraticBezierTo(0, -r * 0.35, right.dx, right.dy),
      spar,
    );
    // Outer outline
    canvas.drawPath(
      Path()..moveTo(top.dx, top.dy)..lineTo(right.dx, right.dy)..lineTo(bottom.dx, bottom.dy)..lineTo(left.dx, left.dy)..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.7)..style = PaintingStyle.stroke..strokeWidth = w * 0.03,
    );
    // Gentle waving string
    final tail = Path()
      ..moveTo(0, r * 1.36)
      ..quadraticBezierTo(w * 0.12 * phase, r * 1.62, -w * 0.08 * phase, r * 1.85);
    canvas.drawPath(tail, Paint()..color = const Color(0xFFFFE082)..style = PaintingStyle.stroke..strokeWidth = w * 0.035..strokeCap = StrokeCap.round);
    canvas.restore();
  }

  void _paintTiranga(Canvas canvas, double w, double h, double phase) {
    final poleX = w * 0.2;
    final topY = h * 0.16;
    final flagW = w * 0.66;
    final bandH = h * 0.19;
    final wave = lit ? h * 0.035 * phase : 0.0;

    Path band(double y0) => Path()
      ..moveTo(poleX, y0)
      ..cubicTo(poleX + flagW * 0.35, y0 - wave, poleX + flagW * 0.65, y0 + wave, poleX + flagW, y0)
      ..lineTo(poleX + flagW, y0 + bandH)
      ..cubicTo(poleX + flagW * 0.65, y0 + bandH + wave, poleX + flagW * 0.35, y0 + bandH - wave, poleX, y0 + bandH)
      ..close();

    canvas.drawPath(band(topY), Paint()..color = const Color(0xFFFF9933));
    canvas.drawPath(band(topY + bandH), Paint()..color = Colors.white);
    canvas.drawPath(band(topY + bandH * 2), Paint()..color = const Color(0xFF138808));

    // Ashoka Chakra
    final center = Offset(poleX + flagW * 0.5, topY + bandH * 1.5);
    final cr = bandH * 0.38;
    final chakraPaint = Paint()..color = const Color(0xFF1A237E)..style = PaintingStyle.stroke..strokeWidth = w * 0.025;
    canvas.drawCircle(center, cr, chakraPaint);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      canvas.drawLine(center, center + Offset(cos(a) * cr, sin(a) * cr), chakraPaint..strokeWidth = w * 0.018);
    }

    // Gold flagpole & finial
    canvas.drawLine(
      Offset(poleX, h * 0.14),
      Offset(poleX, h * 0.88),
      Paint()..color = const Color(0xFFFFD54F)..strokeWidth = w * 0.06..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(poleX, h * 0.13), w * 0.055, Paint()..color = const Color(0xFFFFB300));
  }

  void _paintHoli(Canvas canvas, double w, double h, double phase) {
    final c = Offset(w * 0.5, h * 0.5);
    final scale = lit ? 1.0 + phase * 0.045 : 1.0;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);
    final blobs = [
      (Offset(-w * 0.16, -h * 0.12), w * 0.22, const Color(0xFFFF2E93)),
      (Offset(w * 0.18, -h * 0.08), w * 0.20, const Color(0xFFFFD600)),
      (Offset(-w * 0.10, h * 0.16), w * 0.21, const Color(0xFF00E5FF)),
      (Offset(w * 0.15, h * 0.15), w * 0.18, const Color(0xFFAB47BC)),
      (Offset(0, 0), w * 0.17, const Color(0xFFFF6D00)),
    ];
    for (final (o, r, col) in blobs) {
      canvas.drawCircle(o, r, Paint()..color = col.withValues(alpha: 0.92));
    }
    // Bright droplets
    final drops = [
      (Offset(-w * 0.34, -h * 0.26), w * 0.055, const Color(0xFFFF4081)),
      (Offset(w * 0.35, -h * 0.24), w * 0.05, const Color(0xFFFFEA00)),
      (Offset(w * 0.34, h * 0.26), w * 0.055, const Color(0xFF00E5FF)),
      (Offset(-w * 0.32, h * 0.28), w * 0.048, const Color(0xFFCE93D8)),
    ];
    for (final (o, r, col) in drops) {
      canvas.drawCircle(o, r, Paint()..color = col);
    }
    // Glossy center highlight
    canvas.drawCircle(Offset(-w * 0.06, -h * 0.06), w * 0.055, Paint()..color = Colors.white.withValues(alpha: 0.55));
    canvas.restore();
  }

  void _paintRakhi(Canvas canvas, double w, double h, double phase) {
    final cy = h * 0.5;
    // Silk braided threads
    final thread = Paint()..color = const Color(0xFFE53935)..strokeWidth = h * 0.07..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.06, cy), Offset(w * 0.94, cy), thread);
    canvas.drawLine(Offset(w * 0.08, cy), Offset(w * 0.92, cy), Paint()..color = const Color(0xFFFFD54F)..strokeWidth = h * 0.025..strokeCap = StrokeCap.round);

    // Side golden beads
    for (final dx in [w * 0.20, w * 0.80]) {
      canvas.drawCircle(Offset(dx, cy), w * 0.065, Paint()..color = const Color(0xFFFFCA28));
      canvas.drawCircle(Offset(dx - w * 0.015, cy - h * 0.015), w * 0.02, Paint()..color = Colors.white.withValues(alpha: 0.7));
    }

    // Scalloped golden petals
    final center = Offset(w * 0.5, cy);
    final pulse = lit ? 1.0 + phase * 0.04 : 1.0;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(pulse);
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4;
      canvas.drawCircle(Offset(cos(a) * w * 0.17, sin(a) * w * 0.17), w * 0.085, Paint()..color = const Color(0xFFFFB300));
    }
    canvas.drawCircle(Offset.zero, w * 0.18, Paint()..color = const Color(0xFFD81B60));
    canvas.drawCircle(Offset.zero, w * 0.11, Paint()..color = const Color(0xFFFFE082));
    canvas.drawCircle(Offset.zero, w * 0.055, Paint()..color = Colors.white);
    canvas.restore();
  }

  void _paintModak(Canvas canvas, double w, double h, double phase) {
    final cx = w * 0.5;
    final glowR = w * (0.42 + (lit ? phase * 0.04 : 0));
    // Warm saffron aura
    canvas.drawCircle(
      Offset(cx, h * 0.55),
      glowR,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFCA28).withValues(alpha: 0.42), const Color(0xFFFF7043).withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: Offset(cx, h * 0.55), radius: glowR)),
    );
    // Modak body
    final modak = Path()
      ..moveTo(cx, h * 0.14)
      ..cubicTo(cx + w * 0.12, h * 0.30, w * 0.86, h * 0.48, w * 0.82, h * 0.70)
      ..quadraticBezierTo(w * 0.78, h * 0.86, cx, h * 0.86)
      ..quadraticBezierTo(w * 0.22, h * 0.86, w * 0.18, h * 0.70)
      ..cubicTo(w * 0.14, h * 0.48, cx - w * 0.12, h * 0.30, cx, h * 0.14)
      ..close();
    canvas.drawPath(
      modak,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF3C4), Color(0xFFFFCA28), Color(0xFFF59E0B)]).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // Pleat lines
    final pleat = Paint()..color = const Color(0xFFD97706).withValues(alpha: 0.55)..style = PaintingStyle.stroke..strokeWidth = w * 0.03..strokeCap = StrokeCap.round;
    canvas.drawPath(Path()..moveTo(cx, h * 0.24)..quadraticBezierTo(cx - w * 0.16, h * 0.54, cx - w * 0.12, h * 0.82), pleat);
    canvas.drawPath(Path()..moveTo(cx, h * 0.24)..quadraticBezierTo(cx + w * 0.16, h * 0.54, cx + w * 0.12, h * 0.82), pleat);
    // Saffron tilak dot
    canvas.drawCircle(Offset(cx, h * 0.42), w * 0.045, Paint()..color = const Color(0xFFE53935));
  }

  void _paintDandiya(Canvas canvas, double w, double h, double phase) {
    final tilt = lit ? phase * 0.055 : 0.0;
    void stick(double angle, Color base, Color stripe, Color tassel) {
      canvas.save();
      canvas.translate(w * 0.5, h * 0.52);
      canvas.rotate(angle);
      final rect = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w * 0.14, height: h * 0.78), Radius.circular(w * 0.07));
      canvas.drawRRect(rect, Paint()..color = base);
      // Decorative gold bands
      for (final dy in [-h * 0.20, 0.0, h * 0.20]) {
        canvas.drawRect(Rect.fromCenter(center: Offset(0, dy), width: w * 0.14, height: h * 0.065), Paint()..color = stripe);
      }
      // Small tassel at top
      canvas.drawCircle(Offset(0, -h * 0.40), w * 0.06, Paint()..color = tassel);
      canvas.restore();
    }

    stick(-0.62 - tilt, const Color(0xFF00ACC1), const Color(0xFFFFD54F), const Color(0xFFFF4081));
    stick(0.62 + tilt, const Color(0xFFE53935), const Color(0xFFFFD54F), const Color(0xFFFFCA28));
  }

  void _paintDiya(Canvas canvas, double w, double h, double phase) {
    final cx = w * 0.5;
    final flick = lit ? phase * w * 0.03 : 0.0;

    // Warm halo behind flame
    final haloR = w * (0.34 + (lit ? phase * 0.04 : 0));
    canvas.drawCircle(
      Offset(cx, h * 0.36),
      haloR,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: 0.48), const Color(0xFFFF6D00).withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: Offset(cx, h * 0.36), radius: haloR)),
    );

    // Outer flame
    final outer = Path()
      ..moveTo(cx + flick, h * 0.10)
      ..cubicTo(cx + w * 0.24, h * 0.32, cx + w * 0.18, h * 0.56, cx, h * 0.58)
      ..cubicTo(cx - w * 0.18, h * 0.56, cx - w * 0.24, h * 0.32, cx + flick, h * 0.10)
      ..close();
    canvas.drawPath(
      outer,
      Paint()..shader = const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFFFF5722), Color(0xFFFFB300), Color(0xFFFFF59D)]).createShader(Rect.fromLTWH(0, h * 0.08, w, h * 0.52)),
    );

    // Inner bright flame core
    final inner = Path()
      ..moveTo(cx + flick * 0.5, h * 0.26)
      ..cubicTo(cx + w * 0.11, h * 0.40, cx + w * 0.09, h * 0.54, cx, h * 0.56)
      ..cubicTo(cx - w * 0.09, h * 0.54, cx - w * 0.11, h * 0.40, cx + flick * 0.5, h * 0.26)
      ..close();
    canvas.drawPath(inner, Paint()..color = const Color(0xFFFFFDE7));

    // Terracotta clay bowl
    final bowl = Path()
      ..moveTo(w * 0.14, h * 0.58)
      ..quadraticBezierTo(cx, h * 0.65, w * 0.86, h * 0.58)
      ..cubicTo(w * 0.82, h * 0.82, w * 0.66, h * 0.88, cx, h * 0.88)
      ..cubicTo(w * 0.34, h * 0.88, w * 0.18, h * 0.82, w * 0.14, h * 0.58)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD86B38), Color(0xFF9E3A14)]).createShader(Rect.fromLTWH(0, h * 0.56, w, h * 0.34)),
    );
    // Golden decorative rim
    canvas.drawPath(
      Path()..moveTo(w * 0.17, h * 0.61)..quadraticBezierTo(cx, h * 0.68, w * 0.83, h * 0.61),
      Paint()..color = const Color(0xFFFFD54F)..style = PaintingStyle.stroke..strokeWidth = w * 0.04..strokeCap = StrokeCap.round,
    );
  }

  void _paintSnowflake(Canvas canvas, double w, double h, double phase) {
    final c = Offset(w * 0.5, h * 0.5);
    final floatY = lit ? phase * h * 0.03 : 0.0;
    final r = w * 0.38;

    // Soft icy frosted glow (no spinning!)
    canvas.drawCircle(
      c + Offset(0, floatY),
      r * 1.12,
      Paint()..shader = RadialGradient(colors: [const Color(0xFF80DEEA).withValues(alpha: 0.34), const Color(0xFF80DEEA).withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: c + Offset(0, floatY), radius: r * 1.12)),
    );

    canvas.save();
    canvas.translate(c.dx, c.dy + floatY);
    final armPaint = Paint()
      ..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFFFF), Color(0xFF80DEEA)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r))
      ..strokeWidth = w * 0.065
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < 6; i++) {
      canvas.save();
      canvas.rotate(i * pi / 3);
      // Main arm
      canvas.drawLine(Offset.zero, Offset(0, -r), armPaint);
      // V-branches
      final b1 = Offset(0, -r * 0.58);
      canvas.drawLine(b1, Offset(-r * 0.24, -r * 0.78), armPaint..strokeWidth = w * 0.048);
      canvas.drawLine(b1, Offset(r * 0.24, -r * 0.78), armPaint);
      canvas.restore();
    }
    // Crisp crystal center
    canvas.drawCircle(Offset.zero, w * 0.09, Paint()..color = Colors.white);
    canvas.drawCircle(Offset.zero, w * 0.045, Paint()..color = const Color(0xFF4DD0E1));
    canvas.restore();
  }

  void _paintFirework(Canvas canvas, double w, double h, double phase) {
    final c = Offset(w * 0.5, h * 0.5);
    final scale = lit ? 0.96 + phase * 0.06 : 1.0;
    final r = w * 0.38;

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(scale);

    // Glow core
    canvas.drawCircle(
      Offset.zero,
      r * 0.9,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: 0.4), const Color(0xFF7C4DFF).withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.9)),
    );

    const cols = [Color(0xFFFFD54F), Color(0xFFB388FF), Color(0xFFFF80AB), Color(0xFF80D8FF)];
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      final len = i.isEven ? r : r * 0.72;
      final col = cols[i % cols.length];
      canvas.drawLine(
        Offset(cos(a) * r * 0.18, sin(a) * r * 0.18),
        Offset(cos(a) * len, sin(a) * len),
        Paint()..color = col..strokeWidth = w * (i.isEven ? 0.055 : 0.04)..strokeCap = StrokeCap.round,
      );
      if (i.isEven) {
        canvas.drawCircle(Offset(cos(a) * (len + w * 0.05), sin(a) * (len + w * 0.05)), w * 0.04, Paint()..color = Colors.white);
      }
    }
    canvas.drawCircle(Offset.zero, w * 0.085, Paint()..color = const Color(0xFFFFFDE7));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FestiveStreakPainter old) => old.pack != pack || old.t != t || old.lit != lit;
}

class _FlamePainter extends CustomPainter {
  _FlamePainter(this.t, this.lit, this.off);
  final double t;
  final bool lit;
  final Color off;

  Path _flame(Size s, double scale, double sway) {
    final w = s.width, h = s.height;
    final cx = w / 2 + sway;
    return Path()
      ..moveTo(cx, h * (1 - scale))
      ..cubicTo(w * (0.5 + 0.42 * scale), h * (1 - 0.55 * scale), w * (0.5 + 0.4 * scale), h * 0.98, w / 2, h * 0.98)
      ..cubicTo(w * (0.5 - 0.4 * scale), h * 0.98, w * (0.5 - 0.42 * scale), h * (1 - 0.55 * scale), cx, h * (1 - scale))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (!lit) {
      canvas.drawPath(_flame(size, 0.9, 0), Paint()..color = off.withValues(alpha: 0.35));
      return;
    }
    final flick = sin(t * 2 * pi), flick2 = sin(t * 4 * pi + 1);
    final rect = Offset.zero & size;
    canvas.drawPath(_flame(size, 0.94 + flick * 0.05, flick2 * 1.6), Paint()..shader = const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFFFF3D2E), Color(0xFFFF8A1F)]).createShader(rect));
    canvas.drawPath(_flame(size, 0.66 + flick2 * 0.05, -flick * 1.2), Paint()..shader = const LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [Color(0xFFFFB627), Color(0xFFFFE58A)]).createShader(rect));
    canvas.drawPath(_flame(size, 0.36 + flick * 0.03, 0), Paint()..color = const Color(0xFFFFF7D6));
  }

  @override
  bool shouldRepaint(_FlamePainter old) => true;
}

/// Shows queued level, badge, streak and festival celebrations one at a time, plus the points toast and festive moments.
class CelebrationHost extends StatefulWidget {
  const CelebrationHost({super.key, required this.child});
  final Widget child;

  @override
  State<CelebrationHost> createState() => _CelebrationHostState();
}

class _CelebrationHostState extends State<CelebrationHost> {
  bool _showing = false;
  int _toastKey = 0;
  int _momentKey = 0;
  bool _moment = false;
  AppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    if (!identical(app, _app)) {
      _app?.pointsToast.removeListener(_onToast);
      _app?.festiveMoment.removeListener(_onMoment);
      _app = app
        ..pointsToast.addListener(_onToast)
        ..festiveMoment.addListener(_onMoment);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _next());
  }

  @override
  void dispose() {
    _app?.pointsToast.removeListener(_onToast);
    _app?.festiveMoment.removeListener(_onMoment);
    super.dispose();
  }

  void _onToast() {
    if (mounted && _app!.pointsToast.value > 0) setState(() => _toastKey++);
  }

  void _onMoment() {
    if (mounted) {
      setState(() {
        _moment = true;
        _momentKey++;
      });
    }
  }

  Future<void> _next() async {
    final app = _app;
    if (!mounted || _showing || app == null || app.locked || app.celebrations.isEmpty) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      Future.delayed(const Duration(milliseconds: 350), _next);
      return;
    }
    _showing = true;
    final c = app.celebrations.removeAt(0);
    HapticFeedback.heavyImpact();
    Sfx.play(c.sound);
    await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black.withValues(alpha: 0.78),
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (_, __, ___) => _CelebrationScreen(c),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
    if (c.kind == CelebrationKind.festival) await app.markFestivalSeen();
    _showing = false;
    _next();
  }

  @override
  Widget build(BuildContext context) {
    final app = _app!;
    final f = app.festival;
    return Stack(children: [
      widget.child,
      if (_moment && f != null)
        Positioned.fill(
          child: ParticleField(key: ValueKey('moment$_momentKey'), kind: burstFor(f.festival.pack), colours: coloursFor(f.festival.pack), onDone: () {
            if (mounted) setState(() => _moment = false);
          }),
        ),
      if (_toastKey > 0)
        Positioned(
          top: MediaQuery.of(context).padding.top + 70,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('toast$_toastKey'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1900),
                builder: (_, v, child) => Opacity(
                  opacity: v < 0.15 ? v / 0.15 : (v > 0.75 ? (1 - v) / 0.25 : 1),
                  child: Transform.translate(offset: Offset(0, 24 - 46 * Curves.easeOutCubic.transform(v)), child: Transform.scale(scale: 0.8 + 0.2 * Curves.elasticOut.transform(min(v * 2.5, 1.0)), child: child)),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(color: const Color(0xFF1D1517), borderRadius: BorderRadius.circular(999), boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8))]),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [const Coin(size: 22), const SizedBox(width: 8), Text(tr('toast_points', [app.pointsToast.value]), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15))]),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _CelebrationScreen extends StatefulWidget {
  const _CelebrationScreen(this.c);
  final Celebration c;

  @override
  State<_CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<_CelebrationScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final c = widget.c;
    final cs = context.cs;
    final pack = c.festival?.festival.pack;
    final glow = switch (c.kind) {
      CelebrationKind.badge => const Color(0xFFFFB627),
      CelebrationKind.streak => const Color(0xFFFF8A1F),
      CelebrationKind.level => const Color(0xFFFFB627),
      CelebrationKind.festival => cs.primary,
    };
    final Widget art = switch (c.kind) {
      CelebrationKind.badge => Medal(c.badgeId ?? 'badge_first_step', size: 140),
      CelebrationKind.streak => const Flame(size: 128),
      CelebrationKind.level => const Medal('badge_level_5', size: 140),
      CelebrationKind.festival => AvatarView(pack == null ? app.myLook : RewardCatalog.dressFor(pack, app.myLook), size: 84, animate: true, action: AvatarAction.cheer, full: true),
    };
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Positioned.fill(child: ParticleField(kind: pack == null ? Burst.confetti : burstFor(pack), colours: pack == null ? partyColours : coloursFor(pack), loop: true, duration: const Duration(milliseconds: 4200))),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: 0.7 + 0.3 * v, child: Opacity(opacity: v.clamp(0.0, 1.0).toDouble(), child: child)),
              child: Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [
                Container(
                  margin: const EdgeInsets.only(top: 84),
                  padding: const EdgeInsets.fromLTRB(24, 96, 24, 24),
                  constraints: const BoxConstraints(maxWidth: 380),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(36),
                    border: Border.all(color: glow.withValues(alpha: 0.5), width: 1.5),
                    boxShadow: [BoxShadow(color: glow.withValues(alpha: 0.45), blurRadius: 60, spreadRadius: 2)],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (pack != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Pressable(
                          scale: 0.9,
                          onTap: () => Sfx.play(pack.sound),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.volume_up_rounded, size: 16, color: cs.primary),
                              const SizedBox(width: 4),
                              Text(tr('sound'), style: context.tt.labelSmall!.copyWith(color: cs.primary, fontWeight: FontWeight.w700)),
                            ]),
                          ),
                        ),
                      ),
                    Text(c.title, textAlign: TextAlign.center, style: context.tt.headlineSmall),
                    const SizedBox(height: 10),
                    Text(c.body, textAlign: TextAlign.center, style: context.tt.bodyLarge!.copyWith(color: cs.onSurfaceVariant)),
                    if (pack != null) ...[
                      const SizedBox(height: 10),
                      Text(tr('fest_gift_hint', [RewardCatalog.find(pack.themeId)?.name ?? '', PointsRules.festivalGift]), textAlign: TextAlign.center, style: context.tt.bodySmall),
                    ],
                    const SizedBox(height: 22),
                    if (pack != null && !app.festivalClaimed) ...[
                      KButton(tr('fest_claim', [PointsRules.festivalGift]), onTap: () async {
                        final nav = Navigator.of(context);
                        await app.claimFestival();
                        nav.pop();
                      }),
                      const SizedBox(height: 8),
                      KButton(tr('later'), tonal: true, onTap: () => Navigator.of(context).pop()),
                    ] else
                      KButton(tr('celebrate_keep_going'), onTap: () => Navigator.of(context).pop()),
                  ]),
                ),
                SizedBox(
                  width: 190,
                  height: 170,
                  child: Stack(alignment: Alignment.center, children: [
                    AnimatedBuilder(animation: _spin, builder: (_, __) => CustomPaint(size: const Size.square(190), painter: _RaysPainter(_spin.value, glow))),
                    art,
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The slowly turning sunburst behind a celebration's artwork.
class _RaysPainter extends CustomPainter {
  _RaysPainter(this.turn, this.color);
  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    final ray = Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.5), Colors.white.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r));
    for (var i = 0; i < 12; i++) {
      final a = turn * 2 * pi + i * pi / 6;
      canvas.drawPath(Path()..moveTo(c.dx, c.dy)..lineTo(c.dx + cos(a - 0.09) * r, c.dy + sin(a - 0.09) * r)..lineTo(c.dx + cos(a + 0.09) * r, c.dy + sin(a + 0.09) * r)..close(), ray);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.turn != turn;
}


/// Rich, eye-catching animated banner backdrop tailored for every festival.
/// Keeps a subtle left-side readability scrim so titles and text stay crisp
/// while the right side and sky showcase smooth, layered festive animations.
class FestivalBannerScene extends StatefulWidget {
  const FestivalBannerScene({super.key, required this.pack});
  final FestivalPack pack;

  @override
  State<FestivalBannerScene> createState() => _FestivalBannerSceneState();
}

class _FestivalBannerSceneState extends State<FestivalBannerScene> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 10))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _FestivalBannerPainter(widget.pack, _c.value),
          child: const SizedBox.expand(),
        ),
      );
}

class _FestivalBannerPainter extends CustomPainter {
  _FestivalBannerPainter(this.pack, this.t);
  final FestivalPack pack;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    switch (pack) {
      case FestivalPack.christmas:
        _paintChristmas(canvas, size);
      case FestivalPack.diwali:
        _paintDiwali(canvas, size);
      case FestivalPack.uttarayan:
        _paintUttarayan(canvas, size);
      case FestivalPack.holi:
        _paintHoli(canvas, size);
      case FestivalPack.tiranga:
        _paintTiranga(canvas, size);
      case FestivalPack.rakhi:
        _paintRakhi(canvas, size);
      case FestivalPack.ganesh:
        _paintGanesh(canvas, size);
      case FestivalPack.navratri:
        _paintNavratri(canvas, size);
      case FestivalPack.newYear:
        _paintNewYear(canvas, size);
    }

    // Left-to-right subtle dark scrim so banner text is always effortlessly readable
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: const [0.0, 0.52, 1.0],
          colors: [
            Colors.black.withValues(alpha: 0.36),
            Colors.black.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );

    // Delicate golden filigree inner border
    final borderRect = RRect.fromRectAndRadius(Rect.fromLTWH(6, 6, size.width - 12, size.height - 12), const Radius.circular(21));
    canvas.drawRRect(
      borderRect,
      Paint()
        ..color = const Color(0xFFFFE082).withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  // ---- 1. CHRISTMAS: Emerald sky, glowing moon, hanging bells, leaping reindeer + Santa sleigh, snow & decorated pines
  void _paintChristmas(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF052A20), Color(0xFF0B4736), Color(0xFF041D16)],
        ).createShader(Offset.zero & size),
    );

    _paintTwinklingStars(canvas, w, h, const [
      (0.14, 0.16, 2.0), (0.34, 0.12, 1.6), (0.54, 0.17, 2.3),
      (0.86, 0.14, 2.5), (0.93, 0.30, 1.8), (0.64, 0.42, 1.5),
    ]);

    // Glowing full moon
    final moonCenter = Offset(w * 0.75, h * 0.37);
    final moonR = (h * 0.21).clamp(24.0, 38.0);
    canvas.drawCircle(
      moonCenter,
      moonR * 2.2,
      Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFF3C4).withValues(alpha: 0.38),
          const Color(0xFFFFD54F).withValues(alpha: 0.08),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: moonCenter, radius: moonR * 2.2)),
    );
    canvas.drawCircle(
      moonCenter,
      moonR,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.25),
          colors: [Color(0xFFFFFDE7), Color(0xFFFFECB3), Color(0xFFFFD54F)],
        ).createShader(Rect.fromCircle(center: moonCenter, radius: moonR)),
    );

    // Subtle hanging golden bells on top-center-right
    final bellSway = sin(t * 2 * pi * 2) * 0.12;
    _paintBell(canvas, Offset(w * 0.62, 0), 22, bellSway);
    _paintBell(canvas, Offset(w * 0.68, 0), 15, -bellSway * 0.8);

    // Smoothly gliding Santa sleigh + leaping reindeer
    final glideX = -w * 0.26 + t * (w * 1.52);
    final glideY = h * 0.35 + sin(t * 2 * pi * 2) * 5.0;
    _paintSantaAndReindeer(canvas, Offset(glideX, glideY), (h / 165.0).clamp(0.78, 1.15));

    // Snowy hills
    final hill = Path()
      ..moveTo(0, h * 0.92)
      ..quadraticBezierTo(w * 0.35, h * 0.85, w * 0.68, h * 0.89)
      ..quadraticBezierTo(w * 0.88, h * 0.82, w, h * 0.87)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      hill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.24), Colors.white.withValues(alpha: 0.08)],
        ).createShader(Rect.fromLTWH(0, h * 0.82, w, h * 0.18)),
    );

    _paintTree(canvas, Offset(w * 0.89, h * 0.95), h * 0.36, true);
    _paintTree(canvas, Offset(w * 0.77, h * 0.96), h * 0.24, false);
    _paintTree(canvas, Offset(w * 0.97, h * 0.96), h * 0.23, false);

    // Soft falling snow
    for (var i = 0; i < 16; i++) {
      final seed = (i * 0.37) % 1.0;
      final fx = (w * ((i * 0.19 + 0.07) % 1.0) + sin(t * 2 * pi + i) * 9.0) % w;
      final fy = ((seed + t) % 1.0) * h;
      canvas.drawCircle(Offset(fx, fy), 1.2 + (i % 3) * 0.55, Paint()..color = Colors.white.withValues(alpha: 0.28 + (i % 3) * 0.14));
    }
  }

  void _paintBell(Canvas canvas, Offset top, double len, double angle) {
    canvas.save();
    canvas.translate(top.dx, top.dy);
    canvas.rotate(angle);
    canvas.drawLine(Offset.zero, Offset(0, len), Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.7)..strokeWidth = 1.2);
    final bell = Path()
      ..moveTo(-4, len)
      ..quadraticBezierTo(-7, len + 7, -8, len + 10)
      ..lineTo(8, len + 10)
      ..quadraticBezierTo(7, len + 7, 4, len)
      ..close();
    canvas.drawPath(bell, Paint()..color = const Color(0xFFFFCA28));
    canvas.drawCircle(Offset(0, len + 11), 2.0, Paint()..color = const Color(0xFFFF8F00));
    canvas.restore();
  }

  void _paintSantaAndReindeer(Canvas canvas, Offset origin, double s) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(s);

    // Golden stardust trail
    for (var i = 1; i <= 8; i++) {
      final alpha = (0.6 - i * 0.07).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(-i * 9.0, sin(t * 10 + i) * 3.0 + 4), 2.8 - i * 0.25, Paint()..color = const Color(0xFFFFE082).withValues(alpha: alpha));
    }

    // Golden reins
    canvas.drawPath(
      Path()..moveTo(14, 0)..quadraticBezierTo(34, 6, 52, -2)..quadraticBezierTo(68, 4, 86, -4),
      Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.85)..strokeWidth = 1.1..style = PaintingStyle.stroke,
    );

    // Sleigh runner & crimson body
    canvas.drawPath(
      Path()..moveTo(-16, 12)..lineTo(14, 12)..quadraticBezierTo(21, 12, 22, 6),
      Paint()..color = const Color(0xFFFFD54F)..strokeWidth = 2.0..style = PaintingStyle.stroke..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()..moveTo(-15, 2)..lineTo(12, 2)..quadraticBezierTo(18, 2, 16, 10)..lineTo(-13, 10)..quadraticBezierTo(-18, 10, -15, 2)..close(),
      Paint()..color = const Color(0xFFC62828),
    );
    canvas.drawLine(const Offset(-14, 3), const Offset(13, 3), Paint()..color = const Color(0xFFFFD54F)..strokeWidth = 1.6);

    // Gift sack + Santa
    canvas.drawCircle(const Offset(-9, -1), 5.5, Paint()..color = const Color(0xFF8D6E63));
    canvas.drawCircle(const Offset(3, 0), 5.2, Paint()..color = const Color(0xFFD32F2F));
    canvas.drawCircle(const Offset(4, -6), 3.6, Paint()..color = const Color(0xFFFFCCBC));
    canvas.drawCircle(const Offset(5.5, -4.2), 2.4, Paint()..color = Colors.white);
    canvas.drawPath(Path()..moveTo(0.5, -8)..lineTo(7.5, -8)..lineTo(2, -14)..close(), Paint()..color = const Color(0xFFD32F2F));
    canvas.drawCircle(const Offset(1.5, -14), 1.6, Paint()..color = Colors.white);

    // Two leaping reindeer with animated stride
    final stride1 = sin(t * 2 * pi * 5);
    final stride2 = sin(t * 2 * pi * 5 + 1.4);
    _paintReindeer(canvas, Offset(46, stride1 * 2.5), stride1, false);
    _paintReindeer(canvas, Offset(80, stride2 * 2.5 - 2), stride2, true);
    canvas.restore();
  }

  void _paintReindeer(Canvas canvas, Offset pos, double stride, bool rudolph) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    final body = Paint()..color = const Color(0xFFBC7E4A);
    final dark = Paint()..color = const Color(0xFF8D5B32)..strokeWidth = 1.6..strokeCap = StrokeCap.round;
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 1), width: 16, height: 7.5), body);
    canvas.drawLine(const Offset(6, -1), const Offset(10, -7), Paint()..color = const Color(0xFFBC7E4A)..strokeWidth = 3.2..strokeCap = StrokeCap.round);
    canvas.drawOval(Rect.fromCenter(center: const Offset(12, -8), width: 7.5, height: 4.5), body);
    canvas.drawLine(const Offset(10, -10), const Offset(8, -15), dark..strokeWidth = 1.2);
    canvas.drawLine(const Offset(11, -10), const Offset(12, -15), dark);
    canvas.drawLine(const Offset(-5, 3), Offset(-11 - stride * 2, 9 - stride * 1.5), dark..strokeWidth = 1.6);
    canvas.drawLine(const Offset(4, 3), Offset(11 + stride * 2, 8 + stride * 1.5), dark);
    if (rudolph) {
      canvas.drawCircle(const Offset(16, -8), 2.1, Paint()..color = const Color(0xFFFF1744));
    }
    canvas.restore();
  }

  void _paintTree(Canvas canvas, Offset base, double height, bool decorated) {
    final w = height * 0.62;
    canvas.drawRect(Rect.fromCenter(center: Offset(base.dx, base.dy), width: w * 0.16, height: height * 0.18), Paint()..color = const Color(0xFF4E342E));
    const colors = [Color(0xFF145A32), Color(0xFF1E7E46), Color(0xFF279B57)];
    for (var i = 0; i < 3; i++) {
      final tierTop = base.dy - height * (0.48 + i * 0.24);
      final tierBot = base.dy - height * (0.08 + i * 0.22);
      final tierHalfW = w * (0.52 - i * 0.12);
      canvas.drawPath(
        Path()..moveTo(base.dx, tierTop)..lineTo(base.dx - tierHalfW, tierBot)..lineTo(base.dx + tierHalfW, tierBot)..close(),
        Paint()..color = colors[i].withValues(alpha: decorated ? 0.95 : 0.65),
      );
      canvas.drawPath(
        Path()..moveTo(base.dx - tierHalfW * 0.85, tierBot - 1)..lineTo(base.dx + tierHalfW * 0.85, tierBot - 1),
        Paint()..color = Colors.white.withValues(alpha: 0.28)..strokeWidth = 1.8..strokeCap = StrokeCap.round,
      );
    }
    if (decorated) {
      final starY = base.dy - height * 0.98;
      canvas.drawCircle(Offset(base.dx, starY), 3.8, Paint()..color = const Color(0xFFFFD54F));
      final glow = 0.55 + 0.45 * sin(t * 2 * pi * 3);
      canvas.drawCircle(Offset(base.dx - w * 0.16, base.dy - height * 0.34), 2.3, Paint()..color = const Color(0xFFFF5252).withValues(alpha: glow));
      canvas.drawCircle(Offset(base.dx + w * 0.14, base.dy - height * 0.28), 2.3, Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 1.1 - glow * 0.5));
      canvas.drawCircle(Offset(base.dx - w * 0.06, base.dy - height * 0.56), 2.1, Paint()..color = const Color(0xFF80DEEA).withValues(alpha: glow));
    }
  }

  // ---- 2. DIWALI: Midnight royal sky, rising golden sky lanterns, bursting sparkler & flickering clay diyas
  void _paintDiwali(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B1055), Color(0xFF5D1D4C), Color(0xFF8E2A1E)],
        ).createShader(Offset.zero & size),
    );

    _paintTwinklingStars(canvas, w, h, const [
      (0.16, 0.18, 1.8), (0.48, 0.15, 2.0), (0.64, 0.20, 1.6), (0.91, 0.18, 2.2),
    ]);

    // Soft firework burst on upper-right
    _paintFireworkBurst(canvas, Offset(w * 0.80, h * 0.32), h * 0.28, (t * 2.0) % 1.0, const Color(0xFFFFD54F), const Color(0xFFFF8A65));

    // Gently rising sky lanterns
    for (var i = 0; i < 3; i++) {
      final prog = (t + i * 0.34) % 1.0;
      final lx = w * (0.65 + i * 0.12) + sin(t * 2 * pi + i * 2) * 8;
      final ly = h * (1.05 - prog * 1.15);
      final lr = 7.5 + (i % 2) * 2.5;
      canvas.drawCircle(
        Offset(lx, ly),
        lr * 2.2,
        Paint()..shader = RadialGradient(colors: [const Color(0xFFFFCA28).withValues(alpha: 0.45), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(lx, ly), radius: lr * 2.2)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(lx, ly), width: lr * 1.3, height: lr * 1.7), Radius.circular(lr * 0.5)),
        Paint()..color = const Color(0xFFFFB300).withValues(alpha: 0.9),
      );
      canvas.drawCircle(Offset(lx, ly + lr * 0.45), lr * 0.35, Paint()..color = const Color(0xFFFFF9C4));
    }

    // Row of 3 glowing flickering clay diyas along bottom-right
    for (var i = 0; i < 3; i++) {
      final dx = w * (0.64 + i * 0.13);
      final dy = h * 0.86;
      final flick = sin(t * 2 * pi * 4 + i * 1.7) * 1.6;
      canvas.drawCircle(
        Offset(dx, dy - 10),
        18,
        Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: 0.42), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(dx, dy - 10), radius: 18)),
      );
      // Flame
      final flame = Path()
        ..moveTo(dx + flick, dy - 22)
        ..quadraticBezierTo(dx + 6, dy - 11, dx, dy - 7)
        ..quadraticBezierTo(dx - 6, dy - 11, dx + flick, dy - 22)
        ..close();
      canvas.drawPath(flame, Paint()..color = const Color(0xFFFFCA28));
      canvas.drawCircle(Offset(dx, dy - 11), 2.5, Paint()..color = const Color(0xFFFFFDE7));
      // Terracotta bowl
      final bowl = Path()
        ..moveTo(dx - 13, dy - 6)
        ..quadraticBezierTo(dx, dy - 3, dx + 13, dy - 6)
        ..quadraticBezierTo(dx + 10, dy + 6, dx, dy + 6)
        ..quadraticBezierTo(dx - 10, dy + 6, dx - 13, dy - 6)
        ..close();
      canvas.drawPath(bowl, Paint()..color = const Color(0xFFD86B38));
      canvas.drawLine(Offset(dx - 11, dy - 4), Offset(dx + 11, dy - 4), Paint()..color = const Color(0xFFFFD54F)..strokeWidth = 1.4);
    }
  }

  // ---- 3. UTTARAYAN: Clear sky-blue gradient, warm golden sun, drifting clouds & soaring colorful kites
  void _paintUttarayan(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0277BD), Color(0xFF0288D1), Color(0xFF26A69A)],
        ).createShader(Offset.zero & size),
    );

    // Warm sun with soft rays on upper-right
    final sun = Offset(w * 0.84, h * 0.24);
    canvas.drawCircle(
      sun,
      48,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFF59D).withValues(alpha: 0.45), Colors.transparent]).createShader(Rect.fromCircle(center: sun, radius: 48)),
    );
    canvas.drawCircle(sun, 18, Paint()..color = const Color(0xFFFFE082));

    // Soft drifting clouds
    final cloudShift = (t * w * 0.35) % (w * 0.5);
    _paintCloud(canvas, Offset(w * 0.55 + cloudShift * 0.4, h * 0.22), 26, 0.20);
    _paintCloud(canvas, Offset(w * 0.72 - cloudShift * 0.3, h * 0.74), 32, 0.16);

    // 3 soaring diamond kites with swaying motion & manja tails
    final sway1 = sin(t * 2 * pi * 2);
    final sway2 = sin(t * 2 * pi * 2 + 2.1);
    final sway3 = sin(t * 2 * pi * 2 + 4.2);
    _paintBannerKite(canvas, Offset(w * 0.76 + sway1 * 6, h * 0.50 + cos(t * 2 * pi) * 5), 22, sway1 * 0.12, const Color(0xFFFF5252), const Color(0xFFFFD54F));
    _paintBannerKite(canvas, Offset(w * 0.90 + sway2 * 5, h * 0.66 + sin(t * 2 * pi) * 4), 16, sway2 * 0.14, const Color(0xFFAB47BC), const Color(0xFF80DEEA));
    _paintBannerKite(canvas, Offset(w * 0.64 + sway3 * 4, h * 0.76 + cos(t * 2 * pi) * 4), 14, sway3 * 0.1, const Color(0xFFFF7043), const Color(0xFFFFF176));
  }

  void _paintCloud(Canvas canvas, Offset c, double r, double alpha) {
    final p = Paint()..color = Colors.white.withValues(alpha: alpha);
    canvas.drawCircle(c, r * 0.65, p);
    canvas.drawCircle(c + Offset(-r * 0.55, r * 0.12), r * 0.48, p);
    canvas.drawCircle(c + Offset(r * 0.55, r * 0.12), r * 0.48, p);
  }

  void _paintBannerKite(Canvas canvas, Offset c, double r, double angle, Color c1, Color c2) {
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    // Manja tail
    canvas.drawPath(
      Path()..moveTo(0, r)..quadraticBezierTo(r * 0.6, r * 1.8, -r * 0.4, r * 2.7),
      Paint()..color = Colors.white.withValues(alpha: 0.45)..style = PaintingStyle.stroke..strokeWidth = 1.1,
    );
    // Split panels
    canvas.drawPath(Path()..moveTo(0, -r)..lineTo(-r * 0.85, 0)..lineTo(0, r)..close(), Paint()..color = c1);
    canvas.drawPath(Path()..moveTo(0, -r)..lineTo(r * 0.85, 0)..lineTo(0, r)..close(), Paint()..color = c2);
    // Tail fin
    canvas.drawPath(Path()..moveTo(0, r * 0.9)..lineTo(-r * 0.3, r * 1.35)..lineTo(r * 0.3, r * 1.35)..close(), Paint()..color = c1);
    // Cross spars
    final spar = Paint()..color = Colors.white.withValues(alpha: 0.85)..strokeWidth = 1.2..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, -r), Offset(0, r), spar);
    canvas.drawPath(Path()..moveTo(-r * 0.85, 0)..quadraticBezierTo(0, -r * 0.35, r * 0.85, 0), spar);
    canvas.restore();
  }

  // ---- 4. HOLI: Deep festive plum backdrop with pulsing gulal powder clouds & floating color droplets
  void _paintHoli(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF4A148C), Color(0xFF880E4F), Color(0xFFAD1457)],
        ).createShader(Offset.zero & size),
    );

    final pulse1 = 1.0 + sin(t * 2 * pi * 2) * 0.08;
    final pulse2 = 1.0 + cos(t * 2 * pi * 2) * 0.08;
    final clouds = [
      (Offset(w * 0.78, h * 0.34), 44.0 * pulse1, const Color(0xFFFF4081)),
      (Offset(w * 0.90, h * 0.56), 40.0 * pulse2, const Color(0xFFFFD740)),
      (Offset(w * 0.72, h * 0.74), 38.0 * pulse1, const Color(0xFF00E5FF)),
      (Offset(w * 0.86, h * 0.82), 34.0 * pulse2, const Color(0xFF69F0AE)),
    ];
    for (final (o, r, col) in clouds) {
      canvas.drawCircle(
        o,
        r * 1.4,
        Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.52), col.withValues(alpha: 0.0)]).createShader(Rect.fromCircle(center: o, radius: r * 1.4)),
      );
    }

    // Floating colorful gulal droplets
    const dropCols = [Color(0xFFFF4081), Color(0xFFFFEA00), Color(0xFF00E5FF), Color(0xFF69F0AE), Color(0xFFFF9100)];
    for (var i = 0; i < 14; i++) {
      final dx = w * (0.56 + (i * 0.07) % 0.42) + sin(t * 2 * pi + i) * 6;
      final dy = ((i * 0.23 + t * 0.6) % 1.0) * h;
      canvas.drawCircle(Offset(dx, dy), 2.2 + (i % 3) * 1.3, Paint()..color = dropCols[i % dropCols.length].withValues(alpha: 0.72));
    }
  }

  // ---- 5. TIRANGA: Deep ceremonial navy with flowing tricolor ribbons & gently rotating Ashoka Chakra
  void _paintTiranga(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0D1B4C), Color(0xFF1A237E), Color(0xFF0E3A2F)],
        ).createShader(Offset.zero & size),
    );

    final wave = sin(t * 2 * pi * 2) * 10.0;
    void ribbon(double yOff, Color col, double alpha) {
      final p = Path()
        ..moveTo(w * 0.42, yOff + h * 0.14)
        ..cubicTo(w * 0.62, yOff - wave, w * 0.80, yOff + wave + 16, w * 1.04, yOff - 6)
        ..lineTo(w * 1.04, yOff + 20)
        ..cubicTo(w * 0.80, yOff + wave + 38, w * 0.62, yOff - wave + 22, w * 0.42, yOff + h * 0.14 + 18)
        ..close();
      canvas.drawPath(p, Paint()..color = col.withValues(alpha: alpha));
    }

    ribbon(h * 0.22, const Color(0xFFFF9933), 0.72);
    ribbon(h * 0.36, Colors.white, 0.58);
    ribbon(h * 0.50, const Color(0xFF138808), 0.72);

    // Gently rotating Ashoka Chakra emblem on the right
    final center = Offset(w * 0.82, h * 0.52);
    final r = (h * 0.22).clamp(24.0, 36.0);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * 2 * pi * 0.5);
    final chakra = Paint()..color = Colors.white.withValues(alpha: 0.38)..style = PaintingStyle.stroke..strokeWidth = 1.6;
    canvas.drawCircle(Offset.zero, r, chakra);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      canvas.drawLine(Offset.zero, Offset(cos(a) * r, sin(a) * r), chakra..strokeWidth = 1.1);
    }
    canvas.restore();
  }

  // ---- 6. RAKHI: Royal maroon-gold backdrop, ornate silk thread & shimmering rakhi medallion
  void _paintRakhi(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6A1B4D), Color(0xFF9C1F4B), Color(0xFFBF360C)],
        ).createShader(Offset.zero & size),
    );

    final sway = sin(t * 2 * pi * 2) * 5.0;
    // Draped golden silk thread across the right side
    canvas.drawPath(
      Path()..moveTo(w * 0.48, h * 0.56)..quadraticBezierTo(w * 0.76, h * 0.52 + sway, w * 1.02, h * 0.46),
      Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.75)..strokeWidth = 3.0..style = PaintingStyle.stroke,
    );

    // Shimmering ornate Rakhi medallion
    final c = Offset(w * 0.80, h * 0.52 + sway * 0.5);
    final pulse = 1.0 + sin(t * 2 * pi * 2) * 0.05;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.scale(pulse);
    canvas.drawCircle(
      Offset.zero,
      46,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFD54F).withValues(alpha: 0.35), Colors.transparent]).createShader(Rect.fromCircle(center: Offset.zero, radius: 46)),
    );
    for (var i = 0; i < 10; i++) {
      final a = i * pi / 5;
      canvas.drawCircle(Offset(cos(a) * 20, sin(a) * 20), 8.5, Paint()..color = const Color(0xFFFFCA28).withValues(alpha: 0.9));
    }
    canvas.drawCircle(Offset.zero, 18, Paint()..color = const Color(0xFFD81B60));
    canvas.drawCircle(Offset.zero, 10, Paint()..color = const Color(0xFFFFE082));
    canvas.drawCircle(Offset.zero, 4.5, Paint()..color = Colors.white);
    canvas.restore();

    _paintTwinklingStars(canvas, w, h, const [(0.62, 0.24, 2.0), (0.92, 0.24, 2.2), (0.68, 0.80, 1.8)]);
  }

  // ---- 7. GANESH CHATURTHI: Warm temple saffron-crimson, glowing mandala aura & gently drifting marigold petals
  void _paintGanesh(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9E2A2B), Color(0xFFD84315), Color(0xFFE65100)],
        ).createShader(Offset.zero & size),
    );

    // Glowing temple mandala on the right
    final c = Offset(w * 0.82, h * 0.54);
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(t * 2 * pi * 0.25);
    canvas.drawCircle(
      Offset.zero,
      54,
      Paint()..shader = RadialGradient(colors: [const Color(0xFFFFE082).withValues(alpha: 0.42), Colors.transparent]).createShader(Rect.fromCircle(center: Offset.zero, radius: 54)),
    );
    final ring = Paint()..color = const Color(0xFFFFE082).withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = 1.4;
    canvas.drawCircle(Offset.zero, 32, ring);
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      canvas.drawCircle(Offset(cos(a) * 32, sin(a) * 32), 4.5, Paint()..color = const Color(0xFFFFCA28).withValues(alpha: 0.55));
    }
    canvas.restore();

    // Drifting golden marigold petals
    for (var i = 0; i < 12; i++) {
      final px = w * (0.55 + (i * 0.08) % 0.43) + sin(t * 2 * pi + i) * 10;
      final py = ((i * 0.19 + t) % 1.0) * h;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(px, py), width: 6.5, height: 3.5),
        Paint()..color = (i.isEven ? const Color(0xFFFFD54F) : const Color(0xFFFFAB40)).withValues(alpha: 0.72),
      );
    }
  }

  // ---- 8. NAVRATRI: Royal garba night sky, warm draped fairy lights & rhythmic glowing dandiya
  void _paintNavratri(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1042), Color(0xFF5B1248), Color(0xFFA31637)],
        ).createShader(Offset.zero & size),
    );

    // Draped warm fairy lights along top-right
    final wire = Path()..moveTo(w * 0.44, 0)..quadraticBezierTo(w * 0.72, h * 0.24, w, h * 0.06);
    canvas.drawPath(wire, Paint()..color = Colors.white.withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = 1.1);
    const bulbCols = [Color(0xFFFFD54F), Color(0xFFFF5252), Color(0xFF40C4FF), Color(0xFFFFAB40)];
    for (var i = 0; i < 7; i++) {
      final frac = (i + 0.5) / 7;
      final bx = w * (0.44 + frac * 0.56);
      final by = sin(frac * pi) * h * 0.14 + 4;
      final glow = 0.5 + 0.5 * sin(t * 2 * pi * 3 + i);
      final col = bulbCols[i % bulbCols.length];
      canvas.drawCircle(Offset(bx, by), 7, Paint()..color = col.withValues(alpha: 0.25 * glow));
      canvas.drawCircle(Offset(bx, by), 3.0, Paint()..color = col.withValues(alpha: 0.65 + 0.35 * glow));
    }

    // Rhythmic crossed dandiya sticks on the right
    final tilt = sin(t * 2 * pi * 3) * 0.08;
    void stick(double angle, Color base, Color tassel) {
      canvas.save();
      canvas.translate(w * 0.82, h * 0.60);
      canvas.rotate(angle);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 9, height: 58), const Radius.circular(4.5)), Paint()..color = base);
      for (final dy in [-15.0, 0.0, 15.0]) {
        canvas.drawRect(Rect.fromCenter(center: Offset(0, dy), width: 9, height: 4.5), Paint()..color = const Color(0xFFFFD54F));
      }
      canvas.drawCircle(const Offset(0, -30), 4.2, Paint()..color = tassel);
      canvas.restore();
    }

    stick(-0.58 - tilt, const Color(0xFF00ACC1), const Color(0xFFFF4081));
    stick(0.58 + tilt, const Color(0xFFE53935), const Color(0xFFFFCA28));
  }

  // ---- 9. NEW YEAR: Midnight violet-indigo sky with staggered blooming fireworks & shimmering stars
  void _paintNewYear(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F1035), Color(0xFF2E1A6B), Color(0xFF4A148C)],
        ).createShader(Offset.zero & size),
    );

    _paintTwinklingStars(canvas, w, h, const [
      (0.18, 0.18, 1.8), (0.42, 0.14, 2.1), (0.62, 0.22, 1.6), (0.92, 0.20, 2.2), (0.72, 0.80, 1.8),
    ]);

    // 3 staggered blooming fireworks on the right half
    _paintFireworkBurst(canvas, Offset(w * 0.78, h * 0.36), h * 0.30, (t * 2.0) % 1.0, const Color(0xFFFFD54F), const Color(0xFFFF80AB));
    _paintFireworkBurst(canvas, Offset(w * 0.90, h * 0.64), h * 0.24, (t * 2.0 + 0.35) % 1.0, const Color(0xFF80D8FF), const Color(0xFFB388FF));
    _paintFireworkBurst(canvas, Offset(w * 0.66, h * 0.66), h * 0.22, (t * 2.0 + 0.68) % 1.0, const Color(0xFF69F0AE), const Color(0xFFFFE082));
  }

  void _paintFireworkBurst(Canvas canvas, Offset center, double maxR, double prog, Color c1, Color c2) {
    final alpha = prog < 0.7 ? (prog / 0.25).clamp(0.0, 1.0) : ((1.0 - prog) / 0.3).clamp(0.0, 1.0);
    if (alpha <= 0.02) return;
    final r = maxR * (0.25 + 0.75 * Curves.easeOut.transform(prog));
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6;
      final col = i.isEven ? c1 : c2;
      final p0 = center + Offset(cos(a) * r * 0.35, sin(a) * r * 0.35);
      final p1 = center + Offset(cos(a) * r, sin(a) * r);
      canvas.drawLine(p0, p1, Paint()..color = col.withValues(alpha: alpha * 0.85)..strokeWidth = 1.8..strokeCap = StrokeCap.round);
      canvas.drawCircle(p1, 2.0, Paint()..color = Colors.white.withValues(alpha: alpha * 0.9));
    }
  }

  void _paintTwinklingStars(Canvas canvas, double w, double h, List<(double, double, double)> stars) {
    for (var i = 0; i < stars.length; i++) {
      final (sx, sy, sr) = stars[i];
      final twinkle = 0.35 + 0.55 * (0.5 + 0.5 * sin(t * 2 * pi * 2 + i * 1.4));
      final cx = w * sx, cy = h * sy;
      canvas.drawCircle(Offset(cx, cy), sr, Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: twinkle));
      if (sr >= 2.1) {
        final cross = Paint()..color = const Color(0xFFFFE082).withValues(alpha: twinkle * 0.75)..strokeWidth = 1.0..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - sr * 2.2, cy), Offset(cx + sr * 2.2, cy), cross);
        canvas.drawLine(Offset(cx, cy - sr * 2.2), Offset(cx, cy + sr * 2.2), cross);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FestivalBannerPainter old) => old.pack != pack || old.t != t;
}
