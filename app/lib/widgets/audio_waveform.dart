import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/raaga_theme.dart';

/// Animated cinematic waveform visualizer for RAAGA's full-screen player.
class RaagaAudioWaveform extends StatefulWidget {
  final bool isPlaying;
  final double progress; // 0..1
  final Color accentColor;
  final int barCount;

  const RaagaAudioWaveform({
    super.key,
    required this.isPlaying,
    required this.progress,
    this.accentColor = RaagaColors.saffron,
    this.barCount = 42,
  });

  @override
  State<RaagaAudioWaveform> createState() => _RaagaAudioWaveformState();
}

class _RaagaAudioWaveformState extends State<RaagaAudioWaveform> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: List.generate(widget.barCount, (index) {
              final ratio = index / widget.barCount;
              final baseShape = 0.25 + 0.7 * math.sin(ratio * math.pi).abs();
              final wave = widget.isPlaying
                  ? 0.55 + 0.45 * math.sin(_controller.value * 2 * math.pi + index * 0.45)
                  : 0.45;
              final height = (8 + 42 * baseShape * wave).clamp(6.0, 52.0);
              final isPlayed = ratio <= widget.progress;

              return Container(
                width: 3.5,
                height: height,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: isPlayed
                      ? LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [widget.accentColor, RaagaColors.amberGlow],
                        )
                      : null,
                  color: isPlayed ? null : Colors.white.withValues(alpha: 0.20),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
