import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/audio_provider.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';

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
      duration: const Duration(seconds: 18),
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

  void _goToHome() {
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
                begin: const Offset(0, 0.05),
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
    final provider = context.watch<AudioProvider>();
    final songCount = provider.totalSongCount;

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.35),
            radius: 1.15,
            colors: [
              Color(0xFF361D7A),
              Color(0xFF151030),
              AppTheme.bgDark,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                // Top Brand Pill
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.bgCard.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: AppTheme.purplePrimary.withOpacity(0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppTheme.purpleGlow,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'MUSIX AUDIO ENGINE',
                            style: TextStyle(
                              color: AppTheme.purpleGlow,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const Spacer(),

                // Continuously Animated Top Orbital Icons Stage
                SizedBox(
                  height: 300,
                  width: 300,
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
                          Transform.rotate(
                            angle: orbitAngle * 0.5,
                            child: Container(
                              width: 268,
                              height: 268,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.purplePrimary.withOpacity(0.28),
                                  width: 1.5,
                                ),
                              ),
                            ),
                          ),
                          Transform.rotate(
                            angle: -orbitAngle * 0.8,
                            child: Container(
                              width: 190,
                              height: 190,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.purpleGlow.withOpacity(0.32),
                                  width: 1.2,
                                ),
                              ),
                            ),
                          ),

                          // Central Floating Hero Disc
                          Transform.translate(
                            offset: Offset(0, -8 * floatWave),
                            child: Container(
                              width: 118,
                              height: 118,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: AppTheme.primaryGradient,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.purplePrimary
                                        .withOpacity(0.45 + 0.2 * floatWave),
                                    blurRadius: 36 + (12 * floatWave),
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.headphones_rounded,
                                size: 56,
                                color: Colors.white,
                              ),
                            ),
                          ),

                          _buildOrbitBadge(
                            baseAngle: 0,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: floatWave,
                            icon: Icons.music_note_rounded,
                            size: 46,
                          ),
                          _buildOrbitBadge(
                            baseAngle: pi / 3,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: 1 - floatWave,
                            icon: Icons.graphic_eq_rounded,
                            size: 50,
                          ),
                          _buildOrbitBadge(
                            baseAngle: 2 * pi / 3,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: floatWave,
                            icon: Icons.album_rounded,
                            size: 45,
                          ),
                          _buildOrbitBadge(
                            baseAngle: pi,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: 1 - floatWave,
                            icon: Icons.favorite_rounded,
                            size: 46,
                          ),
                          _buildOrbitBadge(
                            baseAngle: 4 * pi / 3,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: floatWave,
                            icon: Icons.tune_rounded,
                            size: 48,
                          ),
                          _buildOrbitBadge(
                            baseAngle: 5 * pi / 3,
                            orbitAngle: orbitAngle,
                            radius: 128,
                            floatPhase: 1 - floatWave,
                            icon: Icons.queue_music_rounded,
                            size: 45,
                          ),
                        ],
                      );
                    },
                  ),
                ),

                const Spacer(),

                // Entrance Animated Headline & Slide-to-Play Control
                FadeTransition(
                  opacity: _entranceController,
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.bgElevated,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          songCount > 0
                              ? '$songCount Songs Ready on Your Device'
                              : 'Offline Music Player Ready',
                          style: const TextStyle(
                            color: AppTheme.purpleGlow,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Feel Every Beat\nWithout Limits',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 32,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Play all local songs with a custom 5-band equalizer, bass boost, synced lyrics, and lock-screen controls.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 14.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 28),

                      // Interactive Slide-to-Play Pill Slider
                      _SlideToPlayButton(
                        label: 'Slide to Start Playing',
                        onCompleted: _goToHome,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrbitBadge({
    required double baseAngle,
    required double orbitAngle,
    required double radius,
    required double floatPhase,
    required IconData icon,
    required double size,
  }) {
    final angle = baseAngle + orbitAngle;
    final dx = cos(angle) * radius;
    final dy = sin(angle) * radius + (floatPhase - 0.5) * 10;

    return Transform.translate(
      offset: Offset(dx, dy),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.bgCard.withOpacity(0.92),
          shape: BoxShape.circle,
          border: Border.all(
            color: AppTheme.purpleGlow.withOpacity(0.55),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: AppTheme.purpleVibrant.withOpacity(0.35),
              blurRadius: 14,
            ),
          ],
        ),
        child: Icon(
          icon,
          color: AppTheme.purpleGlow,
          size: size * 0.48,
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
    const double padding = 6.0;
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
            color: AppTheme.bgCard,
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(
              color: AppTheme.purplePrimary.withOpacity(0.55),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.purpleVibrant.withOpacity(0.32),
                blurRadius: 22,
                offset: const Offset(0, 8),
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
                      AppTheme.purpleVibrant.withOpacity(0.85),
                      AppTheme.purplePrimary.withOpacity(0.45),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),

              // Center Instruction Label + Animated Chevrons
              IgnorePointer(
                child: Center(
                  child: Opacity(
                    opacity: (1.0 - _dragProgress * 1.45).clamp(0.0, 1.0),
                    child: Padding(
                      padding: const EdgeInsets.only(left: thumbSize * 0.65),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.label,
                            style: const TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          AnimatedBuilder(
                            animation: _shimmerController,
                            builder: (_, __) {
                              final t = _shimmerController.value;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: List.generate(3, (i) {
                                  final phase = ((t * 3) - i).clamp(0.0, 1.0);
                                  final alpha = sin(phase * pi).clamp(0.25, 1.0);
                                  return Icon(
                                    Icons.chevron_right_rounded,
                                    size: 18,
                                    color: AppTheme.purpleGlow.withOpacity(alpha),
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
                      gradient: AppTheme.primaryGradient,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.purpleGlow.withOpacity(0.55),
                          blurRadius: 16,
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