import 'dart:async';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'game_engine.dart';
import 'game_painter.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with SingleTickerProviderStateMixin {
  GameEngine? _engine;
  late AnimationController _controller;
  StreamSubscription? _accelSub;
  int _tick = 0;
  int _highScore = 0;

  @override
  void initState() {
    super.initState();
    _loadHighScore();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
    _controller.addListener(_gameLoop);
    _setupAccelerometer();
  }

  Future<void> _loadHighScore() async {
    final prefs = await SharedPreferences.getInstance();
    _highScore = prefs.getInt('high_score') ?? 0;
  }

  Future<void> _saveHighScore(int score) async {
    final prefs = await SharedPreferences.getInstance();
    if (score > _highScore) {
      _highScore = score;
      await prefs.setInt('high_score', score);
    }
  }

  void _setupAccelerometer() {
    _accelSub = accelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen((event) {
      if (_engine != null) {
        // event.x: negative = tilt right, positive = tilt left
        _engine!.tiltInput = (-event.x / 7.0).clamp(-1.0, 1.0);
      }
    }, onError: (_) {
      // Sensor not available — fall back to touch controls
    });
  }

  void _gameLoop() {
    if (_engine == null) return;
    _tick++;
    _engine!.update();
    if (_engine!.gameOver) {
      _saveHighScore(_engine!.score);
    }
    setState(() {});
  }

  void _onTap(TapDownDetails details) {
    _engine?.tap(details.localPosition);
  }

  void _onHorizontalDrag(DragUpdateDetails details) {
    // Fallback for devices without gyroscope
    if (_engine != null) {
      final size = MediaQuery.of(context).size;
      _engine!.tiltInput = ((details.globalPosition.dx - size.width / 2) / (size.width / 2))
          .clamp(-1.0, 1.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        if (_engine == null || _engine!.screenWidth != w || _engine!.screenHeight != h) {
          _engine = GameEngine(screenWidth: w, screenHeight: h);
          _engine!.highScore = _highScore;
        }

        return GestureDetector(
          onTapDown: _onTap,
          onHorizontalDragUpdate: _onHorizontalDrag,
          child: CustomPaint(
            painter: GamePainter(engine: _engine!, tick: _tick),
            size: Size(w, h),
            child: const SizedBox.expand(),
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_gameLoop);
    _controller.dispose();
    _accelSub?.cancel();
    super.dispose();
  }
}
