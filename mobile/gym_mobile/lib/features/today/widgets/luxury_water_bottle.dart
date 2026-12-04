import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Luxury Obsidian Water Bottle / Shaker with real-time fluid physics,
/// sine wave undulation, falling droplet pouring animation, and floating XP text.
class LuxuryWaterBottle extends StatefulWidget {
  final double fillPercentage; // 0.0 to 1.0
  final int currentMl;
  final int goalMl;
  final VoidCallback? onTap;

  const LuxuryWaterBottle({
    super.key,
    required this.fillPercentage,
    required this.currentMl,
    required this.goalMl,
    this.onTap,
  });

  @override
  State<LuxuryWaterBottle> createState() => LuxuryWaterBottleState();
}

class LuxuryWaterBottleState extends State<LuxuryWaterBottle>
    with TickerProviderStateMixin {
  // Continuous ambient wave animation
  late AnimationController _waveController;

  // Smooth fill level transition when ml changes
  late AnimationController _fillController;
  late Animation<double> _fillAnimation;
  double _previousPercentage = 0.0;

  // Pouring droplet animation
  late AnimationController _dropletController;
  late Animation<double> _dropletY;
  late Animation<double> _dropletOpacity;
  late Animation<double> _dropletScale;

  // Floating text (+250ml) animation
  late AnimationController _floatingTextController;
  late Animation<double> _floatingY;
  late Animation<double> _floatingOpacity;
  String _floatingText = '+250ml';

  // Splash ripple expansion
  late AnimationController _splashController;
  late Animation<double> _splashRadius;
  late Animation<double> _splashOpacity;

  @override
  void initState() {
    super.initState();
    _previousPercentage = widget.fillPercentage.clamp(0.0, 1.0);

    // 1. Dynamic wave animation (triggers on pour / fill change and settles)
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    // 2. Smooth fill transition
    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fillAnimation = Tween<double>(
      begin: _previousPercentage,
      end: _previousPercentage,
    ).animate(CurvedAnimation(
      parent: _fillController,
      curve: Curves.easeOutCubic,
    ));

    // 3. Falling droplet pouring into the bottle
    _dropletController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _dropletY = Tween<double>(begin: -30.0, end: 14.0).animate(
      CurvedAnimation(parent: _dropletController, curve: Curves.easeInQuad),
    );
    _dropletOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _dropletController, curve: const Interval(0.65, 1.0)),
    );
    _dropletScale = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _dropletController, curve: Curves.easeOut),
    );

    _dropletController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _splashController.forward(from: 0.0);
      }
    });

    // 4. Splash ripple on liquid surface
    _splashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _splashRadius = Tween<double>(begin: 2.0, end: 14.0).animate(
      CurvedAnimation(parent: _splashController, curve: Curves.easeOut),
    );
    _splashOpacity = Tween<double>(begin: 0.9, end: 0.0).animate(
      CurvedAnimation(parent: _splashController, curve: Curves.easeOut),
    );

    // 5. Floating text popup (+250ml)
    _floatingTextController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _floatingY = Tween<double>(begin: 10.0, end: -35.0).animate(
      CurvedAnimation(parent: _floatingTextController, curve: Curves.easeOutCubic),
    );
    _floatingOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _floatingTextController,
        curve: const Interval(0.5, 1.0, curve: Curves.easeIn),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant LuxuryWaterBottle oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fillPercentage != widget.fillPercentage) {
      final newPercentage = widget.fillPercentage.clamp(0.0, 1.0);
      _fillAnimation = Tween<double>(
        begin: _fillAnimation.value,
        end: newPercentage,
      ).animate(CurvedAnimation(
        parent: _fillController,
        curve: Curves.easeOutCubic,
      ));
      _fillController.forward(from: 0.0);
      _waveController.forward(from: 0.0);
      _previousPercentage = newPercentage;
    }
  }

  /// Triggers pouring water droplet and XP text animation
  void triggerPourAnimation(int addedMl) {
    setState(() {
      _floatingText = '+$addedMl ml';
    });
    _waveController.forward(from: 0.0);
    _dropletController.forward(from: 0.0);
    _floatingTextController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _waveController.dispose();
    _fillController.dispose();
    _dropletController.dispose();
    _splashController.dispose();
    _floatingTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double bottleWidth = 56.0;
    const double bottleHeight = 116.0;

    return GestureDetector(
      onTap: widget.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 1. Main Water Bottle Container
          SizedBox(
            width: bottleWidth,
            height: bottleHeight,
            child: AnimatedBuilder(
              animation: Listenable.merge([_waveController, _fillAnimation]),
              builder: (context, child) {
                final currentFill = _fillAnimation.value;
                final wavePhase = _waveController.value * 2 * math.pi;

                return CustomPaint(
                  painter: _BottleCustomPainter(
                    fillPercentage: currentFill,
                    wavePhase: wavePhase,
                    waterColor: AppColors.cyanWater,
                  ),
                );
              },
            ),
          ),

          // 2. Pouring Droplet Stream
          AnimatedBuilder(
            animation: _dropletController,
            builder: (context, child) {
              if (!_dropletController.isAnimating) {
                return const SizedBox.shrink();
              }
              return Positioned(
                top: _dropletY.value,
                child: Opacity(
                  opacity: _dropletOpacity.value.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: _dropletScale.value,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.cyanWater.withValues(alpha: 0.6),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(
                        LucideIcons.droplet,
                        color: AppColors.cyanWater,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // 3. Surface Splash Ripple
          AnimatedBuilder(
            animation: _splashController,
            builder: (context, child) {
              if (!_splashController.isAnimating) {
                return const SizedBox.shrink();
              }
              // Calculate dynamic water surface position inside the bottle
              final surfaceY = 24.0 + (1.0 - _fillAnimation.value) * (bottleHeight - 32.0);
              return Positioned(
                top: surfaceY.clamp(20.0, bottleHeight - 12.0),
                child: Opacity(
                  opacity: _splashOpacity.value.clamp(0.0, 1.0),
                  child: Container(
                    width: _splashRadius.value * 2,
                    height: _splashRadius.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.9),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),

          // 4. Floating XP text (+250ml) rising into the air
          AnimatedBuilder(
            animation: _floatingTextController,
            builder: (context, child) {
              if (!_floatingTextController.isAnimating) {
                return const SizedBox.shrink();
              }
              return Positioned(
                top: _floatingY.value,
                child: Opacity(
                  opacity: _floatingOpacity.value.clamp(0.0, 1.0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.cyanWater,
                      borderRadius: BorderRadius.circular(9999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.cyanWater.withValues(alpha: 0.5),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      _floatingText,
                      style: AppTypography.labelSm.copyWith(
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// CustomPainter that renders:
/// 1. Bottle interior clipping with animated sinusoidal liquid waves
/// 2. Glossy glass specular reflections
/// 3. Etched volume tick marks (25%, 50%, 75%)
/// 4. Obsidian Aurum cap & metallic collar
class _BottleCustomPainter extends CustomPainter {
  final double fillPercentage;
  final double wavePhase;
  final Color waterColor;

  _BottleCustomPainter({
    required this.fillPercentage,
    required this.wavePhase,
    required this.waterColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    // Dimensions:
    // Cap: Top rect from Y=0 to Y=12, centered width 22
    // Collar ring: Y=12 to Y=16, width 24
    // Shoulder: from Y=16 sloping out to body width (w - 12) at Y=28
    // Body: from Y=28 to Y=h-4, width (w - 12), with bottom corner radius 10
    final capRect = Rect.fromCenter(
      center: Offset(w / 2, 6),
      width: 22,
      height: 12,
    );

    final collarRect = Rect.fromCenter(
      center: Offset(w / 2, 14),
      width: 26,
      height: 4,
    );

    // Build the outer bottle body path
    final bodyPath = Path();
    const double bodyLeft = 6.0;
    final double bodyRight = w - 6.0;
    const double bodyTop = 26.0;
    final double bodyBottom = h - 4.0;
    const double cornerR = 10.0;

    // Start at neck
    bodyPath.moveTo(w / 2 - 11, 16);
    // Slope down to left shoulder
    bodyPath.quadraticBezierTo(bodyLeft + 3, 20, bodyLeft, bodyTop);
    // Down to bottom-left corner
    bodyPath.lineTo(bodyLeft, bodyBottom - cornerR);
    // Bottom-left curve
    bodyPath.arcToPoint(
      Offset(bodyLeft + cornerR, bodyBottom),
      radius: const Radius.circular(cornerR),
    );
    // Bottom edge
    bodyPath.lineTo(bodyRight - cornerR, bodyBottom);
    // Bottom-right curve
    bodyPath.arcToPoint(
      Offset(bodyRight, bodyBottom - cornerR),
      radius: const Radius.circular(cornerR),
    );
    // Up to right shoulder
    bodyPath.lineTo(bodyRight, bodyTop);
    // Slope up to right neck
    bodyPath.quadraticBezierTo(bodyRight - 3, 20, w / 2 + 11, 16);
    bodyPath.close();

    // 1. Draw Glass Bottle Interior Background
    final glassBgPaint = Paint()
      ..color = AppColors.surface.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;
    canvas.drawPath(bodyPath, glassBgPaint);

    // 2. Draw Animated Water Waves (Clipped to body)
    if (fillPercentage > 0.001) {
      canvas.save();
      canvas.clipPath(bodyPath);

      final totalUsableHeight = bodyBottom - bodyTop;
      final waterSurfaceY = bodyBottom - (totalUsableHeight * fillPercentage.clamp(0.0, 1.0));
      final waveAmp = (fillPercentage > 0.03 && fillPercentage < 0.97) ? 2.8 : 0.8;

      final wavePath = Path();
      wavePath.moveTo(0, h);
      wavePath.lineTo(0, waterSurfaceY);

      for (double x = 0; x <= w; x += 1.5) {
        final y = waterSurfaceY + math.sin((x / w * 2 * math.pi) + wavePhase) * waveAmp;
        wavePath.lineTo(x, y);
      }

      wavePath.lineTo(w, h);
      wavePath.close();

      // Fluid gradient: bright cyan at wave crest, deep luxury aqua at bottom
      final waterPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF67E8F9), // Luminous aqua highlight at surface
            waterColor,              // Cyan water
            const Color(0xFF0284C7), // Deep ocean cyan base
          ],
          stops: const [0.0, 0.35, 1.0],
        ).createShader(Rect.fromLTWH(0, waterSurfaceY - 4, w, h - waterSurfaceY + 4));

      canvas.drawPath(wavePath, waterPaint);

      // Soft water foam/crest highlight line
      final foamPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;

      final foamPath = Path();
      foamPath.moveTo(0, waterSurfaceY);
      for (double x = 0; x <= w; x += 1.5) {
        final y = waterSurfaceY + math.sin((x / w * 2 * math.pi) + wavePhase) * waveAmp;
        foamPath.lineTo(x, y);
      }
      canvas.drawPath(foamPath, foamPaint);

      canvas.restore();
    }

    // 3. Etched Volume Tick Marks on Left Wall (25%, 50%, 75%)
    final tickPaint = Paint()
      ..color = AppColors.cardBorder.withValues(alpha: 0.9)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    final usableSpan = bodyBottom - bodyTop;
    for (int t = 1; t <= 3; t++) {
      final tickY = bodyBottom - (usableSpan * (t * 0.25));
      final tickLen = t == 2 ? 8.0 : 5.0; // 50% tick is longer
      canvas.drawLine(
        Offset(bodyLeft + 2, tickY),
        Offset(bodyLeft + 2 + tickLen, tickY),
        tickPaint,
      );
    }

    // 4. Sleek Specular Glass Reflection (Gloss highlight along right edge)
    final glassShinePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.05),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(bodyRight - 8, bodyTop + 4, 4, usableSpan * 0.7));

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(bodyRight - 8, bodyTop + 4, 3, usableSpan * 0.65),
        const Radius.circular(2),
      ),
      glassShinePaint,
    );

    // 5. Bottle Outline Stroke
    final outlinePaint = Paint()
      ..color = fillPercentage >= 1.0
          ? AppColors.gold.withValues(alpha: 0.8)
          : AppColors.cardBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawPath(bodyPath, outlinePaint);

    // 6. Draw Metallic Collar Ring
    final collarPaint = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.75)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(collarRect, const Radius.circular(2)),
      collarPaint,
    );

    // 7. Draw Luxury Shaker Cap
    final capPaint = Paint()
      ..color = AppColors.cardHigh
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(capRect, const Radius.circular(4)),
      capPaint,
    );

    final capBorderPaint = Paint()
      ..color = AppColors.cardBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(capRect, const Radius.circular(4)),
      capBorderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _BottleCustomPainter oldDelegate) {
    return oldDelegate.fillPercentage != fillPercentage ||
        oldDelegate.wavePhase != wavePhase ||
        oldDelegate.waterColor != waterColor;
  }
}
