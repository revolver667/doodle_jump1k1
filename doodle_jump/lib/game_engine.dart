import 'dart:math';
import 'package:flutter/material.dart';
import 'models.dart';

class GameEngine {
  final double screenWidth;
  final double screenHeight;
  final Random _rng = Random();

  late Player player;
  List<Platform> platforms = [];
  List<Bullet> bullets = [];
  List<Enemy> enemies = [];
  List<Particle> particles = [];

  double cameraY = 0;
  int score = 0;
  int highScore = 0;
  bool gameOver = false;
  bool started = false;

  double tiltInput = 0; // -1..1
  int _frameTick = 0;
  double _nextEnemyY = -800;

  static const double platformSpacingMin = 70;
  static const double platformSpacingMax = 130;

  GameEngine({required this.screenWidth, required this.screenHeight}) {
    _init();
  }

  void _init() {
    final cx = screenWidth / 2;
    player = Player(x: cx, y: screenHeight - 80);
    cameraY = 0;
    platforms.clear();
    bullets.clear();
    enemies.clear();
    particles.clear();
    score = 0;
    gameOver = false;
    _frameTick = 0;
    _nextEnemyY = -800;

    // Ground platform
    platforms.add(Platform(
      x: cx - 60,
      y: screenHeight - 50,
      width: 120,
      type: PlatformType.normal,
    ));

    // Initial platforms
    double y = screenHeight - 130;
    for (int i = 0; i < 20; i++) {
      _spawnPlatform(y);
      y -= platformSpacingMin + _rng.nextDouble() * 60;
    }
  }

  void reset() {
    _init();
  }

  void _spawnPlatform(double y) {
    final type = _choosePlatformType();
    final w = type == PlatformType.breakable ? 65.0 : 80.0;
    final x = _rng.nextDouble() * (screenWidth - w);
    final p = Platform(x: x, y: y, width: w, type: type);

    if (type == PlatformType.moving) {
      p.vx = (_rng.nextBool() ? 1.0 : -1.0) * (1.5 + _rng.nextDouble() * 1.5);
    }

    // Chance for spring on normal platforms
    if (type == PlatformType.normal && _rng.nextDouble() < 0.12) {
      p.hasSpring = true;
    }

    platforms.add(p);
  }

  PlatformType _choosePlatformType() {
    final d = score / 5000.0;
    final v = _rng.nextDouble();
    if (v < 0.1 + d * 0.1) return PlatformType.breakable;
    if (v < 0.2 + d * 0.12) return PlatformType.moving;
    if (v < 0.22) return PlatformType.spring;
    return PlatformType.normal;
  }

  void tap(Offset position) {
    if (gameOver) {
      reset();
      started = true;
      return;
    }
    if (!started) {
      started = true;
      player.vy = Player.jumpForce;
    }
    // Shoot bullet from player
    if (player.shootCooldown <= 0) {
      bullets.add(Bullet(x: player.x, y: player.y - Player.height));
      player.shootCooldown = 20;
    }
  }

  void update() {
    if (!started || gameOver) return;
    _frameTick++;

    _updatePlayer();
    _updatePlatforms();
    _updateBullets();
    _updateEnemies();
    _updateParticles();
    _checkCamera();
    _generateMore();
    _checkDeath();
  }

  void _updatePlayer() {
    if (player.shootCooldown > 0) player.shootCooldown--;

    // Horizontal movement via tilt
    player.vx = tiltInput * 7.0;
    player.x += player.vx;

    // Wrap horizontally
    if (player.x < -Player.width / 2) player.x = screenWidth + Player.width / 2;
    if (player.x > screenWidth + Player.width / 2) player.x = -Player.width / 2;

    // Gravity
    player.vy += Player.gravity;
    if (player.vy > Player.maxFallSpeed) player.vy = Player.maxFallSpeed;
    player.y += player.vy;

    // Update facing
    if (player.vx > 0.5) player.facingRight = true;
    if (player.vx < -0.5) player.facingRight = false;

    // Platform collision (only when falling)
    if (player.vy > 0) {
      for (final p in platforms) {
        if (p.broken) continue;
        final pRect = p.rect;
        final fRect = player.feetRect;
        if (fRect.overlaps(pRect)) {
          final playerBottom = player.y;
          final platformTop = p.y;
          if (playerBottom - player.vy <= platformTop + 4) {
            if (p.type == PlatformType.breakable) {
              p.broken = true;
              _spawnBreakParticles(p);
            } else if (p.type == PlatformType.spring || p.hasSpring) {
              player.vy = Player.jumpForce * 1.8;
              _spawnSpringParticles(p);
            } else {
              player.vy = Player.jumpForce;
              _spawnJumpParticles(p);
            }
            break;
          }
        }
      }
    }
  }

  void _updatePlatforms() {
    for (final p in platforms) {
      if (p.type == PlatformType.moving) {
        p.x += p.vx;
        if (p.x < 0 || p.x + p.width > screenWidth) p.vx = -p.vx;
      }
    }
    // Remove off-screen platforms
    final camBottom = cameraY + screenHeight + 100;
    platforms.removeWhere((p) => p.y > camBottom || (p.broken && p.y - cameraY > screenHeight));
  }

  void _updateBullets() {
    for (final b in bullets) {
      b.y += b.vy;
    }
    bullets.removeWhere((b) => b.y < cameraY - 50);

    // Bullet-enemy collision
    for (final b in bullets.toList()) {
      for (final e in enemies) {
        if (!e.alive) continue;
        if (b.rect.overlaps(e.rect)) {
          e.alive = false;
          bullets.remove(b);
          score += 200;
          _spawnEnemyDeathParticles(e);
          break;
        }
      }
    }
  }

  void _updateEnemies() {
    for (final e in enemies) {
      if (!e.alive) continue;
      e.x += e.vx;
      if (e.x < 20 || e.x > screenWidth - 20) e.vx = -e.vx;
      e.frameTick++;
      if (e.frameTick >= 8) {
        e.frameTick = 0;
        e.frame = (e.frame + 1) % 2;
      }
      // Player collision
      if (!player.isDead && e.rect.overlaps(player.rect)) {
        if (player.vy > 0 && player.y < e.y - Enemy.height / 2) {
          // Stomp
          e.alive = false;
          player.vy = Player.jumpForce * 0.8;
          score += 100;
          _spawnEnemyDeathParticles(e);
        } else {
          // Player dies
          _killPlayer();
        }
      }
    }
    enemies.removeWhere((e) => !e.alive && e.y - cameraY > screenHeight + 100);
  }

  void _updateParticles() {
    for (final p in particles) {
      p.x += p.vx;
      p.y += p.vy;
      p.vy += 0.3;
      p.life -= 1;
    }
    particles.removeWhere((p) => p.life <= 0);
  }

  void _checkCamera() {
    final targetY = player.y - screenHeight * 0.45;
    if (targetY < cameraY) {
      cameraY = targetY;
      score = max(score, (-cameraY / 4).toInt());
    }
  }

  void _generateMore() {
    // Find highest platform
    double highest = platforms.fold(double.infinity, (m, p) => min(m, p.y));
    while (highest > cameraY - 100) {
      highest -= platformSpacingMin + _rng.nextDouble() * (platformSpacingMax - platformSpacingMin);
      _spawnPlatform(highest);
    }

    // Enemy spawn
    if (score > 500 && _nextEnemyY > cameraY - screenHeight * 0.2) {
      // spawn enemy
      final ex = 30 + _rng.nextDouble() * (screenWidth - 60);
      final ey = cameraY - screenHeight * 0.15;
      enemies.add(Enemy(x: ex, y: ey, type: EnemyType.basic));
      _nextEnemyY = cameraY - screenHeight * 0.5 - _rng.nextDouble() * 300;
    }
  }

  void _checkDeath() {
    if (player.y - cameraY > screenHeight + 100) {
      gameOver = true;
      if (score > highScore) highScore = score;
    }
  }

  void _killPlayer() {
    if (player.isDead) return;
    player.isDead = true;
    for (int i = 0; i < 12; i++) {
      particles.add(Particle(
        x: player.x,
        y: player.y - Player.height / 2,
        vx: (_rng.nextDouble() - 0.5) * 10,
        vy: (_rng.nextDouble() - 0.5) * 10 - 3,
        color: const Color(0xFFFFD700),
        life: 30 + _rng.nextDouble() * 20,
        size: 8,
      ));
    }
    gameOver = true;
    if (score > highScore) highScore = score;
  }

  void _spawnJumpParticles(Platform p) {
    for (int i = 0; i < 4; i++) {
      particles.add(Particle(
        x: p.x + _rng.nextDouble() * p.width,
        y: p.y,
        vx: (_rng.nextDouble() - 0.5) * 3,
        vy: -2 - _rng.nextDouble() * 2,
        color: const Color(0xFFAAFFAA),
        life: 15,
        size: 4,
      ));
    }
  }

  void _spawnBreakParticles(Platform p) {
    for (int i = 0; i < 8; i++) {
      particles.add(Particle(
        x: p.x + _rng.nextDouble() * p.width,
        y: p.y,
        vx: (_rng.nextDouble() - 0.5) * 6,
        vy: -4 - _rng.nextDouble() * 3,
        color: const Color(0xFFFF6644),
        life: 25,
        size: 5,
      ));
    }
  }

  void _spawnSpringParticles(Platform p) {
    for (int i = 0; i < 6; i++) {
      particles.add(Particle(
        x: p.x + p.width / 2,
        y: p.y - 10,
        vx: (_rng.nextDouble() - 0.5) * 4,
        vy: -5 - _rng.nextDouble() * 4,
        color: const Color(0xFF44FFFF),
        life: 20,
        size: 5,
      ));
    }
  }

  void _spawnEnemyDeathParticles(Enemy e) {
    for (int i = 0; i < 10; i++) {
      particles.add(Particle(
        x: e.x,
        y: e.y - Enemy.height / 2,
        vx: (_rng.nextDouble() - 0.5) * 8,
        vy: (_rng.nextDouble() - 0.5) * 8 - 2,
        color: Color.fromARGB(255, 200, 50 + _rng.nextInt(100), 50),
        life: 25,
        size: 6,
      ));
    }
  }

  Rect get playerRect => player.rect;
}
