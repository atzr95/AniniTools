import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../models/text_style_config.dart';

class NeonGlowText extends StatefulWidget {
  final String text;
  final Color primaryColor;
  final Color glowColor;
  final List<Color>? gradientColors;
  final double fontSize;
  final double intensity;
  final NeonFlickerMode flickerMode;
  final bool pulseGlow;

  const NeonGlowText({
    super.key,
    required this.text,
    required this.primaryColor,
    required this.glowColor,
    this.gradientColors,
    this.fontSize = 48.0,
    this.intensity = 2.0,
    this.flickerMode = NeonFlickerMode.none,
    this.pulseGlow = false,
  });

  @override
  State<NeonGlowText> createState() => _NeonGlowTextState();
}

class _NeonGlowTextState extends State<NeonGlowText>
    with TickerProviderStateMixin {
  late AnimationController _flickerController;
  late AnimationController _pulseController;
  final math.Random _random = math.Random();
  Timer? _flickerTimer;

  @override
  void initState() {
    super.initState();

    _flickerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );

    _startAnimations();
  }

  void _startAnimations() {
    _restartFlicker();

    if (widget.pulseGlow) {
      _pulseController.repeat(reverse: true);
    }
  }

  void _restartFlicker() {
    _flickerTimer?.cancel();
    // Also ends a flicker that runs: its future then never completes.
    _flickerController.value = 0;
    if (widget.flickerMode != NeonFlickerMode.none) _flickerLater();
  }

  void _flickerLater() {
    final delay = Duration(
      milliseconds: widget.flickerMode == NeonFlickerMode.subtle
          ? _random.nextInt(3000) + 2000
          : _random.nextInt(1000) + 500,
    );
    _flickerTimer = Timer(delay, () => _flicker(again: _random.nextBool()));
  }

  void _flicker({required bool again}) {
    _flickerController.forward().then((_) {
      _flickerController.reverse().then((_) {
        if (again) {
          _flickerTimer = Timer(
            const Duration(milliseconds: 50),
            () => _flicker(again: false),
          );
        } else {
          _flickerLater();
        }
      });
    });
  }

  @override
  void didUpdateWidget(NeonGlowText oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.flickerMode != oldWidget.flickerMode) _restartFlicker();

    if (widget.pulseGlow != oldWidget.pulseGlow) {
      if (widget.pulseGlow) {
        _pulseController.repeat(reverse: true);
      } else {
        _pulseController.stop();
        _pulseController.value = 0;
      }
    }
  }

  @override
  void dispose() {
    _flickerTimer?.cancel();
    _flickerController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_flickerController, _pulseController]),
      builder: (context, child) {
        double flickerOpacity = 1.0;
        if (widget.flickerMode != NeonFlickerMode.none) {
          final flickerAmount = widget.flickerMode == NeonFlickerMode.subtle
              ? 0.3
              : 0.6;
          flickerOpacity = 1.0 - (_flickerController.value * flickerAmount);
        }

        double pulseMultiplier = 1.0;
        if (widget.pulseGlow) {
          pulseMultiplier = 0.7 + (_pulseController.value * 0.6);
        }

        return _buildNeonLayers(flickerOpacity, pulseMultiplier);
      },
    );
  }

  Widget _buildNeonLayers(double flickerOpacity, double pulseMultiplier) {
    final effectiveIntensity = widget.intensity * pulseMultiplier;

    final baseStyle = TextStyle(
      fontSize: widget.fontSize,
      fontWeight: FontWeight.bold,
      letterSpacing: 2.0,
    );

    final layers = <Widget>[];

    final glowLevels = [
      (sigma: 25.0 * effectiveIntensity, opacity: 0.15),
      (sigma: 15.0 * effectiveIntensity, opacity: 0.25),
      (sigma: 8.0 * effectiveIntensity, opacity: 0.35),
      (sigma: 4.0 * effectiveIntensity, opacity: 0.5),
    ];

    for (final level in glowLevels) {
      layers.add(
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: level.sigma,
            sigmaY: level.sigma,
          ),
          child: _buildTextWidget(
            baseStyle.copyWith(
              color: widget.glowColor.withValues(
                alpha: level.opacity * flickerOpacity,
              ),
            ),
          ),
        ),
      );
    }

    layers.add(
      ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
        child: _buildTextWidget(
          baseStyle.copyWith(
            color: _getLightenedColor(
              widget.glowColor,
              0.3,
            ).withValues(alpha: 0.8 * flickerOpacity),
          ),
        ),
      ),
    );

    layers.add(
      _buildTextWidget(
        baseStyle.copyWith(
          color: _getLightenedColor(
            widget.primaryColor,
            0.8,
          ).withValues(alpha: flickerOpacity),
        ),
      ),
    );

    return Stack(alignment: Alignment.center, children: layers);
  }

  Widget _buildTextWidget(TextStyle style) {
    final text = Text(widget.text, style: style, textAlign: TextAlign.center);

    if (widget.gradientColors != null && widget.gradientColors!.length >= 2) {
      return ShaderMask(
        shaderCallback: (bounds) {
          return LinearGradient(
            colors: widget.gradientColors!,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds);
        },
        blendMode: BlendMode.srcIn,
        child: text,
      );
    }

    return text;
  }

  Color _getLightenedColor(Color color, double amount) {
    return Color.lerp(color, Colors.white, amount)!;
  }
}
