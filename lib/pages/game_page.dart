import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const Color primaryColor = Color(0xFFC47959);
const Color bgColor = Color(0xFFFAF2EA);
const Color darkBrown = Color(0xFF3B2418);

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  Timer? _timer;
  final List<Rect> _bricks = [];
  final Random _random = Random();

  double _ballX = 0.5;
  double _ballY = 0.72;
  double _ballDX = 0.005;
  double _ballDY = -0.008;

  static const double _paddleWidth = 0.22;
  static const double _ballRadius = 7;

  double _paddlePosition = 0.5;

  int _score = 0;
  int _lives = 3;

  bool _started = false;
  bool _gameOver = false;
  bool _won = false;

  static const int _columns = 6;
  static const int _rows = 5;

  @override
  void initState() {
    super.initState();
    _resetBricks();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _resetBricks() {
    _bricks.clear();

    for (int row = 0; row < _rows; row++) {
      for (int col = 0; col < _columns; col++) {
        _bricks.add(
          Rect.fromLTWH(
            0.035 + col * 0.155,
            0.10 + row * 0.055,
            0.135,
            0.042,
          ),
        );
      }
    }
  }

  void _startGame() {
    _timer?.cancel();

    setState(() {
      _score = 0;
      _lives = 3;

      _ballX = 0.5;
      _ballY = 0.72;

      _ballDX = _random.nextBool() ? 0.005 : -0.005;
      _ballDY = -0.008;

      _paddlePosition = 0.5;

      _started = true;
      _gameOver = false;
      _won = false;

      _resetBricks();
    });

    _timer = Timer.periodic(
      const Duration(milliseconds: 16),
      (_) => _updateGame(),
    );
  }

  void _updateGame() {
    if (!mounted || !_started || _gameOver) return;

    setState(() {
      _ballX += _ballDX;
      _ballY += _ballDY;

      if (_ballX <= 0.025 || _ballX >= 0.975) {
        _ballDX = -_ballDX;
        _ballX = _ballX.clamp(0.025, 0.975);
      }

      if (_ballY <= 0.035) {
        _ballDY = _ballDY.abs();
        _ballY = 0.035;
      }

      final paddleLeft = _paddlePosition - _paddleWidth / 2;
      final paddleRight = _paddlePosition + _paddleWidth / 2;

      if (_ballDY > 0 &&
          _ballY >= 0.88 &&
          _ballY <= 0.94 &&
          _ballX + 0.02 >= paddleLeft &&
          _ballX - 0.02 <= paddleRight) {
        _ballDY = -_ballDY.abs();

        final hitPosition =
            (_ballX - _paddlePosition) / (_paddleWidth / 2);

        _ballDX = hitPosition * 0.004;
        _ballY = 0.88;
      }

      if (_ballY > 1.02) {
        _lives--;

        if (_lives <= 0) {
          _finishGame(false);
        } else {
          _ballX = 0.5;
          _ballY = 0.72;

          _ballDX = _random.nextBool() ? 0.005 : -0.005;
          _ballDY = -0.008;

          _paddlePosition = 0.5;
        }
      }

      final ballRect = Rect.fromCircle(
        center: Offset(_ballX, _ballY),
        radius: 0.018,
      );

      for (int i = _bricks.length - 1; i >= 0; i--) {
        if (_bricks[i].overlaps(ballRect)) {
          _bricks.removeAt(i);
          _score += 10;
          _ballDY = -_ballDY;
          break;
        }
      }

      if (_bricks.isEmpty) {
        _finishGame(true);
      }
    });
  }

  void _finishGame(bool won) {
    _timer?.cancel();
    _gameOver = true;
    _won = won;
  }

  void _movePaddle(double localX, double width) {
    if (!_started || _gameOver) return;

    setState(() {
      _paddlePosition = (localX / width).clamp(
        _paddleWidth / 2,
        1 - _paddleWidth / 2,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back,
                      color: darkBrown,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Mini Game',
                      style: GoogleFonts.playfairDisplay(
                        color: darkBrown,
                        fontSize: 23,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'SKOR',
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: Colors.brown,
                        ),
                      ),
                      Text(
                        '$_score',
                        style: GoogleFonts.poppins(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 2),

              Text(
                'Brick Breaker',
                style: GoogleFonts.playfairDisplay(
                  color: darkBrown,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 2),

              Text(
                'Pantulkan bola dan hancurkan semua balok!',
                style: GoogleFonts.poppins(
                  color: Colors.brown.shade400,
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 8),

              Row(
                children: [
                  Text(
                    'Nyawa:',
                    style: GoogleFonts.poppins(
                      color: darkBrown,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  for (int i = 0; i < _lives; i++)
                    const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.favorite,
                        color: primaryColor,
                        size: 17,
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 8),

              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: 390,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final height = constraints.maxHeight;

                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragUpdate: (details) {
                              _movePaddle(
                                _paddlePosition * width +
                                    details.delta.dx,
                                width,
                              );
                            },
                            onTapDown: (details) {
                              if (!_started) {
                                _startGame();
                              } else {
                                _movePaddle(
                                  details.localPosition.dx,
                                  width,
                                );
                              }
                            },
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: Stack(
                                children: [
                                  Container(
                                    color: const Color(0xFF30251F),
                                  ),

                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    child: Container(
                                      height: 2,
                                      color: primaryColor,
                                    ),
                                  ),

                                  for (int i = 0;
                                      i < _bricks.length;
                                      i++)
                                    Positioned(
                                      left: _bricks[i].left * width,
                                      top: _bricks[i].top * height,
                                      width: _bricks[i].width * width,
                                      height: _bricks[i].height * height,
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: [
                                              const Color(0xFFE9A66A),
                                              const Color(0xFFC47959),
                                              const Color(0xFFE6C27A),
                                              const Color(0xFF8DAA91),
                                              const Color(0xFFD98975),
                                            ][i % 5],
                                            borderRadius:
                                                BorderRadius.circular(3),
                                          ),
                                        ),
                                      ),
                                    ),

                                  Positioned(
                                    left: _ballX * width - _ballRadius,
                                    top: _ballY * height - _ballRadius,
                                    child: Container(
                                      width: _ballRadius * 2,
                                      height: _ballRadius * 2,
                                      decoration: const BoxDecoration(
                                        color: Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.white38,
                                            blurRadius: 4,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  Positioned(
                                    left: (_paddlePosition -
                                            _paddleWidth / 2) *
                                        width,
                                    top: 0.91 * height,
                                    width: _paddleWidth * width,
                                    height: 9,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE9B17A),
                                        borderRadius:
                                            BorderRadius.circular(6),
                                      ),
                                    ),
                                  ),

                                  if (!_started)
                                    Positioned.fill(
                                      child: Container(
                                        color: Colors.black54,
                                        child: Center(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.sports_esports,
                                                color: Colors.white,
                                                size: 45,
                                              ),
                                              const SizedBox(height: 10),
                                              Text(
                                                'Siap Bermain?',
                                                style: GoogleFonts
                                                    .playfairDisplay(
                                                  color: Colors.white,
                                                  fontSize: 25,
                                                  fontWeight:
                                                      FontWeight.bold,
                                                ),
                                              ),
                                              const SizedBox(height: 8),
                                              Text(
                                                'Ketuk layar untuk mulai',
                                                style: GoogleFonts.poppins(
                                                  color: Colors.white70,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),

                                  if (_gameOver)
                                    Positioned.fill(
                                      child: Container(
                                        color: Colors.black87,
                                        child: Center(
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.all(20),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _won
                                                      ? Icons.emoji_events
                                                      : Icons.sports_esports,
                                                  color: const Color(
                                                    0xFFE9B17A,
                                                  ),
                                                  size: 48,
                                                ),
                                                const SizedBox(height: 10),
                                                Text(
                                                  _won
                                                      ? 'Kamu Menang!'
                                                      : 'Game Selesai!',
                                                  style: GoogleFonts
                                                      .playfairDisplay(
                                                    color: Colors.white,
                                                    fontSize: 25,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  'Skor akhir: $_score',
                                                  style: GoogleFonts.poppins(
                                                    color: Colors.white70,
                                                  ),
                                                ),
                                                const SizedBox(height: 18),
                                                ElevatedButton.icon(
                                                  onPressed: _startGame,
                                                  icon: const Icon(
                                                    Icons.replay,
                                                  ),
                                                  label: const Text(
                                                    'Main Lagi',
                                                  ),
                                                  style: ElevatedButton
                                                      .styleFrom(
                                                    backgroundColor:
                                                        primaryColor,
                                                    foregroundColor:
                                                        Colors.white,
                                                    padding:
                                                        const EdgeInsets
                                                            .symmetric(
                                                      horizontal: 22,
                                                      vertical: 12,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.touch_app,
                      color: primaryColor,
                      size: 25,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Geser jari ke kiri atau kanan untuk '
                        'menggerakkan papan pemukul.',
                        style: GoogleFonts.poppins(
                          color: darkBrown,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 5),
            ],
          ),
        ),
      ),
    );
  }
}
