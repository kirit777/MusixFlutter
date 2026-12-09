import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  late final AnimationController _orbitController;
  late final AnimationController _floatController;
  late final AnimationController _entranceController;

  @override
  void initState() {
    super.initState();
    _orbitController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 22),
    )..repeat();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
  }

  @override
  void dispose() {
    _orbitController.dispose();
    _floatController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _goToHome() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('musix_seen_intro', true);
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const HomeScreen(),
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: Stack(
        children: [
          // Top Radial Purple Glow
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.35),
                  radius: 1.15,
                  colors: [
                    Color(0xFF281254),
                    Color(0xFF100A24),
                    AppTheme.bgDark,
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),

          // Flowing Neon Purple Silk Wave Across Mid-Lower Stage
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _orbitController,
                builder: (_, __) {
                  return CustomPaint(
                    painter: NeonSilkWavePainter(
                      verticalCenterRatio: 0.49,
                      phase: _orbitController.value * 2 * pi,
                    ),
                  );
                },
              ),
            ),
          ),

          // Main Content
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Column(
                children: [
                  const SizedBox(height: 6),

                  // Top Brand Header: Waveform Logo + MUSIX + MUSIC • AUDIO • BEYOND
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildMiniEqualizerLogo(),
                      const SizedBox(width: 12),
                      const Text(
                        'MUSIX',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 3.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'MUSIC   •   AUDIO   •   BEYOND',
                    style: TextStyle(
                      color: Color(0xFF9F7AEA),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2.2,
                    ),
                  ),

                  const Spacer(),

                  // 3 Concentric Orbital Rings + 6 Glowing Purple Badges + Central Headphones
                  SizedBox(
                    height: 315,
                    width: 315,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _orbitController,
                        _floatController,
                      ]),
                      builder: (context, _) {
                        final orbitAngle = _orbitController.value * 2 * pi;
                        final floatWave = sin(_floatController.value * pi);

                        return Stack(
                          alignment: Alignment.center,
                          children: [
                            // Outer Orbit Ring
                            Container(
                              width: 286,
                              height: 286,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF8B3DFF).withOpacity(0.28),
                                  width: 1.2,
                                ),
                              ),
                            ),

                            // Middle Orbit Ring
                            Container(
                              width: 224,
                              height: 224,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFA855F7).withOpacity(0.32),
                                  width: 1.2,
                                ),
                              ),
                            ),

                            // Inner Orbit Ring
                            Container(
                              width: 168,
                              height: 168,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFC084FC).withOpacity(0.35),
                                  width: 1.2,
                                ),
                              ),
                            ),

                            // Central Glowing Purple Disc + White Headphones
                            Transform.translate(
                              offset: Offset(0, -6 * floatWave),
                              child: Container(
                                width: 122,
                                height: 122,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFFA855F7),
                                      Color(0xFF7C3AED),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF9333EA)
                                          .withOpacity(0.6 + 0.18 * floatWave),
                                      blurRadius: 34 + (10 * floatWave),
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.headphones_rounded,
                                  size: 58,
                                  color: Colors.white,
                                ),
                              ),
                            ),

                            // 6 Orbiting Dark-Purple Neon-Border Badges
                            _buildOrbitBadge(
                              baseAngle: -2 * pi / 3,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: floatWave,
                              icon: Icons.album_rounded,
                            ),
                            _buildOrbitBadge(
                              baseAngle: -pi / 3,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: 1 - floatWave,
                              icon: Icons.favorite_rounded,
                            ),
                            _buildOrbitBadge(
                              baseAngle: 0,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: floatWave,
                              icon: Icons.tune_rounded,
                            ),
                            _buildOrbitBadge(
                              baseAngle: pi / 3,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: 1 - floatWave,
                              icon: Icons.queue_music_rounded,
                            ),
                            _buildOrbitBadge(
                              baseAngle: 2 * pi / 3,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: floatWave,
                              icon: Icons.music_note_rounded,
                            ),
                            _buildOrbitBadge(
                              baseAngle: pi,
                              orbitAngle: orbitAngle,
                              radius: 132,
                              floatPhase: 1 - floatWave,
                              icon: Icons.graphic_eq_rounded,
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  const Spacer(),

                  // Headline, Subtitle, 3 Feature Highlights & Slide to Get Started
                  FadeTransition(
                    opacity: _entranceController,
                    child: Column(
                      children: [
                        RichText(
                          textAlign: TextAlign.center,
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 31,
                              height: 1.15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                            children: [
                              TextSpan(
                                text: 'Your Complete\n',
                                style: TextStyle(color: Colors.white),
                              ),
                              TextSpan(
                                text: 'Music Experience',
                                style: TextStyle(color: Color(0xFFC084FC)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Stream, play, and manage your music — online or offline — with powerful audio tools and a beautiful, simple player.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFFB8B0D0),
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 22),

                        // 3 Feature Highlights Row
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _featureColumn(
                              Icons.cloud_outlined,
                              'Stream\nMusic',
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: Colors.white.withOpacity(0.12),
                            ),
                            _featureColumn(
                              Icons.smartphone_rounded,
                              'Play\nLocal Files',
                            ),
                            Container(
                              width: 1,
                              height: 48,
                              color: Colors.white.withOpacity(0.12),
                            ),
                            _featureColumn(
                              Icons.tune_rounded,
                              'Powerful\nAudio Tools',
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // Interactive "Slide to Get Started" Pill Slider
                        _SlideToPlayButton(
                          label: 'Slide to Get Started',
                          onCompleted: _goToHome,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniEqualizerLogo() {
    const heights = [12.0, 22.0, 30.0, 20.0, 14.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(heights.length, (i) {
        return Container(
          width: 3.4,
          height: heights[i],
          margin: const EdgeInsets.symmetric(horizontal: 1.6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFC084FC), Color(0xFF7C3AED)],
            ),
          ),
        );
      }),
    );
  }

  Widget _featureColumn(IconData icon, String label) {
    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF191233),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: const Color(0xFF8B3DFF).withOpacity(0.35),
            ),
          ),
          child: Icon(
            icon,
            color: const Color(0xFFC084FC),
            size: 22,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFFD5CEE8),
            fontSize: 11.5,
            height: 1.25,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildOrbitBadge({
    required double baseAngle,
    required double orbitAngle,
    required double radius,
    required double floatPhase,
    required IconData icon,
  }) {
    final angle = baseAngle + orbitAngle;
    final dx = cos(angle) * radius;
    final dy = sin(angle) * radius + (floatPhase - 0.5) * 8;

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF120B24),
          shape: BoxShape.circle,
          border: Border.all(
            color: const Color(0xFFA855F7).withOpacity(0.75),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8B3DFF).withOpacity(0.45),
              blurRadius: 16,
            ),
          ],
        ),
        child: Icon(
          icon,
          color: const Color(0xFFE9D5FF),
          size: 22,
        ),
      ),
    );
  }
}

class _SlideToPlayButton extends StatefulWidget {
  final String label;
  final VoidCallback onCompleted;

  const _SlideToPlayButton({
    required this.label,
    required this.onCompleted,
  });

  @override
  State<_SlideToPlayButton> createState() => _SlideToPlayButtonState();
}

class _SlideToPlayButtonState extends State<_SlideToPlayButton>
    with TickerProviderStateMixin {
  double _dragProgress = 0.0;
  bool _completed = false;
  late final AnimationController _snapController;
  late final AnimationController _shimmerController;
  double _snapStart = 0.0;
  double _snapEnd = 0.0;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        setState(() {
          _dragProgress = _snapStart +
              (_snapEnd - _snapStart) *
                  Curves.easeOutCubic.transform(_snapController.value);
        });
      });

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat();
  }

  @override
  void dispose() {
    _snapController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  void _animateTo(double target, {bool triggerComplete = false}) {
    _snapStart = _dragProgress;
    _snapEnd = target;
    _snapController.forward(from: 0.0).whenComplete(() {
      if (triggerComplete && mounted) {
        widget.onCompleted();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const double height = 66.0;
    const double padding = 5.0;
    const double thumbSize = height - (padding * 2);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final maxTravel = (totalWidth - thumbSize - padding * 2).clamp(1.0, 9999.0);
        final thumbOffset = padding + (_dragProgress * maxTravel);
        final fillWidth = thumbOffset + thumbSize + padding;

        return Container(
          height: height,
          width: totalWidth,
          decoration: BoxDecoration(
            color: const Color(0xFF130B26),
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(
              color: const Color(0xFFA855F7).withOpacity(0.75),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF8B3DFF).withOpacity(0.35),
                blurRadius: 24,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              // Progressive Purple Gradient Fill Trail Behind Thumb
              Container(
                width: fillWidth.clamp(height, totalWidth),
                height: height,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF8B3DFF).withOpacity(0.85),
                      const Color(0xFF6D28D9).withOpacity(0.35),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),

              // Center Instruction Label + Animated Chevrons
              IgnorePointer(
                child: Padding(
                  padding: const EdgeInsets.only(left: thumbSize + 14, right: 18),
                  child: Opacity(
                    opacity: (1.0 - _dragProgress * 1.45).clamp(0.0, 1.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1,
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _shimmerController,
                          builder: (_, __) {
                            final t = _shimmerController.value;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List.generate(3, (i) {
                                final phase = ((t * 3) - i).clamp(0.0, 1.0);
                                final alpha = sin(phase * pi).clamp(0.28, 1.0);
                                return Icon(
                                  Icons.chevron_right_rounded,
                                  size: 19,
                                  color: const Color(0xFFC084FC).withOpacity(alpha),
                                );
                              }),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Draggable Circular Play Thumb
              Positioned(
                left: thumbOffset,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    if (_completed) return;
                    if (_snapController.isAnimating) {
                      _snapController.stop();
                    }
                    setState(() {
                      _dragProgress =
                          (_dragProgress + details.delta.dx / maxTravel)
                              .clamp(0.0, 1.0);
                    });
                  },
                  onHorizontalDragEnd: (_) {
                    if (_completed) return;
                    if (_dragProgress >= 0.78) {
                      _completed = true;
                      HapticFeedback.mediumImpact();
                      _animateTo(1.0, triggerComplete: true);
                    } else {
                      HapticFeedback.lightImpact();
                      _animateTo(0.0);
                    }
                  },
                  child: Container(
                    width: thumbSize,
                    height: thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [Color(0xFFA855F7), Color(0xFF7C3AED)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFC084FC).withOpacity(0.65),
                          blurRadius: 18,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Icon(
                      _completed
                          ? Icons.check_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}