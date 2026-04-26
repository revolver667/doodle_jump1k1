import 'dart:math';
import 'package:flutter/material.dart';
import 'game_engine.dart';
import 'models.dart';

class GamePainter extends CustomPainter {
  final GameEngine engine;
  final int tick;

  GamePainter({required this.engine, required this.tick});

  @override
  void paint(Canvas canvas, Size size) {
    _drawBackground(canvas, size);
    _drawPlatforms(canvas);
    _drawBullets(canvas);
    _drawEnemies(canvas);
    _drawParticles(canvas);
    if (!engine.gameOver) {
      _drawPlayer(canvas);
    }
    _drawHUD(canvas, size);
    if (!engine.started && !engine.gameOver) {
      _drawStartScreen(canvas, size);
    }
    if (engine.gameOver) {
      _drawGameOver(canvas, size);
    }
  }

  void _drawBackground(Canvas canvas, Size size) {
    final t = (engine.cameraY / 3000).clamp(-1.0, 0.0).abs();
    final top = Color.lerp(const Color(0xFFB8E4FF), const Color(0xFF1A1040), t)!;
    final bot = Color.lerp(const Color(0xFFDFF5FF), const Color(0xFF2D0E6A), t)!;

    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bot],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    // Stars at height
    if (t > 0.3) {
      final starPaint = Paint()..color = Colors.white.withOpacity((t - 0.3) * 1.4);
      final rng = Random(42);
      for (int i = 0; i < 60; i++) {
        final sx = rng.nextDouble() * size.width;
        final sy = rng.nextDouble() * size.height;
        final r = 1.0 + rng.nextDouble() * 1.5;
        canvas.drawCircle(Offset(sx, sy), r, starPaint);
      }
    }

    // Clouds
    _drawClouds(canvas, size);
  }

  void _drawClouds(Canvas canvas, Size size) {
    final cloudPaint = Paint()..color = Colors.white.withOpacity(0.6);
    final offsets = [
      Offset(size.width * 0.15, 80),
      Offset(size.width * 0.65, 160),
      Offset(size.width * 0.35, 260),
    ];
    for (final o in offsets) {
      for (final dx in [-18.0, 0.0, 18.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(o.dx + dx, o.dy), width: 44, height: 26),
          cloudPaint,
        );
      }
    }
  }

  void _drawPlatforms(Canvas canvas) {
    for (final p in engine.platforms) {
      final screenY = p.y - engine.cameraY;
      if (screenY < -50 || screenY > engine.screenHeight + 50) continue;

      Color color;
      switch (p.type) {
        case PlatformType.normal:
          color = const Color(0xFF4CDE60);
          break;
        case PlatformType.moving:
          color = const Color(0xFF4CC8FF);
          break;
        case PlatformType.breakable:
          color = p.broken ? const Color(0xFF884422) : const Color(0xFFFF7744);
          break;
        case PlatformType.spring:
          color = const Color(0xFFFFDD44);
          break;
      }

      final rect = Rect.fromLTWH(p.x, screenY, p.width, Platform.height);

      // Shadow
      final shadowPaint = Paint()
        ..color = Colors.black.withOpacity(0.3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.translate(0, 3), const Radius.circular(7)),
        shadowPaint,
      );

      // Platform body
      final platPaint = Paint()..color = color;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(7)),
        platPaint,
      );

      // Top highlight
      final hlPaint = Paint()..color = Colors.white.withOpacity(0.35);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(rect.left + 6, rect.top + 2, rect.width - 12, 4),
          const Radius.circular(3),
        ),
        hlPaint,
      );

      // Spring on platform
      if (p.hasSpring && !p.broken) {
        _drawSpring(canvas, p.x + p.width / 2, screenY - 2);
      }

      // Breakable crack marks
      if (p.type == PlatformType.breakable && !p.broken) {
        final crackPaint = Paint()
          ..color = Colors.brown.withOpacity(0.5)
          ..strokeWidth = 1.5
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(p.x + p.width * 0.3, screenY + 2),
          Offset(p.x + p.width * 0.5, screenY + 10),
          crackPaint,
        );
      }
    }
  }

  void _drawSpring(Canvas canvas, double cx, double ty) {
    final springPaint = Paint()
      ..color = const Color(0xFFFF4488)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    path.moveTo(cx - 6, ty);
    path.lineTo(cx - 6, ty - 8);
    path.lineTo(cx + 6, ty - 14);
    path.lineTo(cx - 6, ty - 20);
    path.lineTo(cx + 4, ty - 26);
    canvas.drawPath(path, springPaint);

    final topPaint = Paint()..color = const Color(0xFFFF4488);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, ty - 28), width: 14, height: 5),
      topPaint,
    );
  }

  void _drawPlayer(Canvas canvas) {
    final p = engine.player;
    final screenY = p.y - engine.cameraY;
    final flip = !p.facingRight;

    canvas.save();
    if (flip) {
      canvas.translate(p.x * 2, 0);
      canvas.scale(-1, 1);
    }

    final cx = flip ? engine.screenWidth - p.x : p.x;

    // Body (bean shape)
    final bodyPaint = Paint()..color = const Color(0xFFFFE066);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, screenY - 18), width: 36, height: 28),
      bodyPaint,
    );

    // Spots
    final spotPaint = Paint()..color = const Color(0xFFFFAA00).withOpacity(0.6);
    canvas.drawCircle(Offset(cx - 6, screenY - 20), 4, spotPaint);
    canvas.drawCircle(Offset(cx + 6, screenY - 14), 3, spotPaint);

    // Eyes
    final eyeWhite = Paint()..color = Colors.white;
    final eyePupil = Paint()..color = const Color(0xFF222244);
    canvas.drawCircle(Offset(cx + 9, screenY - 22), 7, eyeWhite);
    canvas.drawCircle(Offset(cx + 11, screenY - 22), 4, eyePupil);
    canvas.drawCircle(Offset(cx + 12, screenY - 23), 1.5, Paint()..color = Colors.white);

    // Mouth (open if jumping)
    final mouthPaint = Paint()
      ..color = const Color(0xFF994422)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    if (p.vy < -3) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx + 6, screenY - 15), width: 10, height: 8),
        0, 3.14, false, mouthPaint,
      );
    } else {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(cx + 6, screenY - 15), width: 10, height: 6),
        3.14, 3.14, false, mouthPaint,
      );
    }

    // Ear/propeller hat
    final hatPaint = Paint()..color = const Color(0xFFFF5577);
    canvas.drawRect(Rect.fromLTWH(cx - 8, screenY - 36, 16, 7), hatPaint);
    // Propeller
    final propPaint = Paint()..color = const Color(0xFF66DDFF);
    final angle = tick * 0.15;
    final bladeLen = 10.0;
    canvas.drawLine(
      Offset(cx, screenY - 40),
      Offset(cx + cos(angle) * bladeLen, screenY - 40 + sin(angle) * bladeLen),
      propPaint..strokeWidth = 3,
    );
    canvas.drawLine(
      Offset(cx, screenY - 40),
      Offset(cx - cos(angle) * bladeLen, screenY - 40 - sin(angle) * bladeLen),
      propPaint,
    );

    // Legs
    final legPaint = Paint()..color = const Color(0xFFFFE066);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 8, screenY - 4), width: 14, height: 10),
      legPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 8, screenY - 4), width: 14, height: 10),
      legPaint,
    );

    canvas.restore();
  }

  void _drawBullets(Canvas canvas) {
    final bPaint = Paint()..color = const Color(0xFFFFFF44);
    final glowPaint = Paint()
      ..color = const Color(0xFFFFFF00).withOpacity(0.4)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    for (final b in engine.bullets) {
      final by = b.y - engine.cameraY;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(b.x, by), width: 10, height: 16),
        glowPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(b.x, by), width: 6, height: 12),
        bPaint,
      );
    }
  }

  void _drawEnemies(Canvas canvas) {
    for (final e in engine.enemies) {
      if (!e.alive) continue;
      final sy = e.y - engine.cameraY;
      if (sy < -60 || sy > engine.screenHeight + 60) continue;

      // Body
      final bodyPaint = Paint()..color = const Color(0xFFCC3355);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(e.x, sy - 18), width: 38, height: 30),
        bodyPaint,
      );

      // Eyes (angry)
      final eyeW = Paint()..color = Colors.white;
      final eyeP = Paint()..color = Colors.black;
      canvas.drawCircle(Offset(e.x - 8, sy - 22), 6, eyeW);
      canvas.drawCircle(Offset(e.x + 8, sy - 22), 6, eyeW);
      canvas.drawCircle(Offset(e.x - 7, sy - 22), 3, eyeP);
      canvas.drawCircle(Offset(e.x + 9, sy - 22), 3, eyeP);

      // Angry brows
      final browPaint = Paint()
        ..color = const Color(0xFF880022)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(e.x - 13, sy - 30), Offset(e.x - 3, sy - 27), browPaint);
      canvas.drawLine(Offset(e.x + 3, sy - 27), Offset(e.x + 13, sy - 30), browPaint);

      // Teeth
      final toothPaint = Paint()..color = Colors.white;
      for (int i = -1; i <= 1; i++) {
        canvas.drawRect(
          Rect.fromLTWH(e.x + i * 7 - 3, sy - 10, 6, 7),
          toothPaint,
        );
      }

      // Horns
      final hornPaint = Paint()..color = const Color(0xFFFF6600);
      canvas.drawPath(
        Path()
          ..moveTo(e.x - 14, sy - 30)
          ..lineTo(e.x - 8, sy - 42)
          ..lineTo(e.x - 2, sy - 30)
          ..close(),
        hornPaint,
      );
      canvas.drawPath(
        Path()
          ..moveTo(e.x + 2, sy - 30)
          ..lineTo(e.x + 8, sy - 42)
          ..lineTo(e.x + 14, sy - 30)
          ..close(),
        hornPaint,
      );
    }
  }

  void _drawParticles(Canvas canvas) {
    for (final p in engine.particles) {
      final alpha = (p.life / p.maxLife).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withOpacity(alpha);
      final sy = p.y - engine.cameraY;
      canvas.drawCircle(Offset(p.x, sy), p.size * alpha, paint);
    }
  }

  void _drawHUD(Canvas canvas, Size size) {
    // Score panel
    final hudBg = Paint()..color = Colors.black.withOpacity(0.35);
    final rrect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(10, 10, 160, 56),
      const Radius.circular(16),
    );
    canvas.drawRRect(rrect, hudBg);

    final scoreTxt = _makeText('SCORE', 11, Colors.white70);
    scoreTxt.layout();
    scoreTxt.paint(canvas, const Offset(22, 16));

    final scoreVal = _makeText('${engine.score}', 22, Colors.white, bold: true);
    scoreVal.layout();
    scoreVal.paint(canvas, const Offset(22, 30));

    // High score
    if (engine.highScore > 0) {
      final hsBg = Paint()..color = Colors.black.withOpacity(0.35);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width - 140, 10, 130, 56),
          const Radius.circular(16),
        ),
        hsBg,
      );
      final hsTxt = _makeText('BEST', 11, Colors.amber.withOpacity(0.8));
      hsTxt.layout();
      hsTxt.paint(canvas, Offset(size.width - 128, 16));

      final hsVal = _makeText('${engine.highScore}', 22, Colors.amber, bold: true);
      hsVal.layout();
      hsVal.paint(canvas, Offset(size.width - 128, 30));
    }

    // Tap to shoot hint (early game)
    if (engine.started && engine.score < 200) {
      final hint = _makeText('TAP = SHOOT', 12, Colors.white.withOpacity(0.5));
      hint.layout();
      hint.paint(canvas, Offset((size.width - hint.width) / 2, size.height - 40));
    }
  }

  void _drawStartScreen(Canvas canvas, Size size) {
    // Dimmed overlay
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.black26,
    );

    final titlePaint = Paint()
      ..color = Colors.white.withOpacity(0.15)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(size.width / 2, size.height * 0.4), width: 260, height: 120),
      titlePaint,
    );

    final t1 = _makeText('DOODLE', 42, Colors.white, bold: true);
    t1.layout();
    t1.paint(canvas, Offset((size.width - t1.width) / 2, size.height * 0.32));

    final t2 = _makeText('JUMP!', 42, const Color(0xFF44FF88), bold: true);
    t2.layout();
    t2.paint(canvas, Offset((size.width - t2.width) / 2, size.height * 0.40));

    final blink = (DateTime.now().millisecondsSinceEpoch ~/ 600) % 2 == 0;
    if (blink) {
      final tap = _makeText('TAP TO START', 18, Colors.white70);
      tap.layout();
      tap.paint(canvas, Offset((size.width - tap.width) / 2, size.height * 0.58));
    }

    final tip = _makeText('TILT to move  •  TAP to shoot', 13, Colors.white54);
    tip.layout();
    tip.paint(canvas, Offset((size.width - tip.width) / 2, size.height * 0.66));
  }

  void _drawGameOver(Canvas canvas, Size size) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.black.withOpacity(0.65),
    );

    final t1 = _makeText('GAME OVER', 38, const Color(0xFFFF4455), bold: true);
    t1.layout();
    t1.paint(canvas, Offset((size.width - t1.width) / 2, size.height * 0.28));

    final t2 = _makeText('Score: ${engine.score}', 26, Colors.white, bold: true);
    t2.layout();
    t2.paint(canvas, Offset((size.width - t2.width) / 2, size.height * 0.42));

    if (engine.score >= engine.highScore && engine.score > 0) {
      final t3 = _makeText('🏆 NEW RECORD!', 20, const Color(0xFFFFDD00));
      t3.layout();
      t3.paint(canvas, Offset((size.width - t3.width) / 2, size.height * 0.51));
    } else if (engine.highScore > 0) {
      final t3 = _makeText('Best: ${engine.highScore}', 18, Colors.amber);
      t3.layout();
      t3.paint(canvas, Offset((size.width - t3.width) / 2, size.height * 0.51));
    }

    final blink = (DateTime.now().millisecondsSinceEpoch ~/ 600) % 2 == 0;
    if (blink) {
      final restart = _makeText('TAP TO PLAY AGAIN', 18, Colors.white70);
      restart.layout();
      restart.paint(canvas, Offset((size.width - restart.width) / 2, size.height * 0.63));
    }
  }

  TextPainter _makeText(String text, double size, Color color, {bool bold = false}) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          letterSpacing: 1.2,
          shadows: bold
              ? [Shadow(color: Colors.black54, blurRadius: 6, offset: const Offset(1, 2))]
              : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
  }

  @override
  bool shouldRepaint(GamePainter oldDelegate) => true;
}
