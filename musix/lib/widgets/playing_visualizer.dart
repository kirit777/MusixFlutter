import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class PlayingVisualizer extends StatefulWidget {
  final bool isPlaying;
  const PlayingVisualizer({super.key, required this.isPlaying});

  @override
  State<PlayingVisualizer> createState() => _PlayingVisualizerState();
}

class _PlayingVisualizerState extends State<PlayingVisualizer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PlayingVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) {
        final v = widget.isPlaying ? _controller.value : 0.35;
        return SizedBox(
          width: 18,
          height: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(6 + (10 * v)),
              _bar(16 - (9 * v)),
              _bar(8 + (8 * (1 - v))),
            ],
          ),
        );
      },
    );
  }

  Widget _bar(double height) {
    return Container(
      width: 3.5,
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.purpleGlow,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}