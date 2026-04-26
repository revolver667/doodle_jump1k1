import 'dart:math';
import 'package:flutter/material.dart';

enum PlatformType { normal, moving, breakable, spring }
enum EnemyType { basic, flying }

class Player {
  double x;
  double y;
  double vx;
  double vy;
  bool isJumping;
  bool facingRight;
  bool isDead;
  int shootCooldown;

  static const double width = 44;
  static const double height = 44;
  static const double jumpForce = -18.0;
  static const double gravity = 0.45;
  static const double maxFallSpeed = 20.0;

  Player({required this.x, required this.y})
      : vx = 0,
        vy = 0,
        isJumping = false,
        facingRight = true,
        isDead = false,
        shootCooldown = 0;

  Rect get rect => Rect.fromLTWH(x - width / 2, y - height, width, height);
  Rect get feetRect => Rect.fromLTWH(x - width / 2 + 8, y - 8, width - 16, 10);
}

class Platform {
  double x;
  double y;
  double width;
  PlatformType type;
  bool broken;
  double vx;
  int hp;
  bool hasSpring;

  static const double height = 14.0;

  Platform({
    required this.x,
    required this.y,
    this.width = 80,
    this.type = PlatformType.normal,
    this.broken = false,
    this.vx = 0,
    this.hp = 1,
    this.hasSpring = false,
  });

  Rect get rect => Rect.fromLTWH(x, y, width, height);
}

class Bullet {
  double x;
  double y;
  double vy;

  static const double width = 8;
  static const double height = 14;

  Bullet({required this.x, required this.y}) : vy = -14;

  Rect get rect => Rect.fromLTWH(x - width / 2, y - height, width, height);
}

class Enemy {
  double x;
  double y;
  double vx;
  EnemyType type;
  bool alive;
  int frame;
  int frameTick;

  static const double width = 40;
  static const double height = 36;

  Enemy({required this.x, required this.y, required this.type})
      : vx = (Random().nextBool() ? 1.5 : -1.5),
        alive = true,
        frame = 0,
        frameTick = 0;

  Rect get rect => Rect.fromLTWH(x - width / 2, y - height, width, height);
}

class Particle {
  double x;
  double y;
  double vx;
  double vy;
  Color color;
  double life;
  double maxLife;
  double size;

  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.color,
    required this.life,
    this.size = 6,
  }) : maxLife = life;
}
