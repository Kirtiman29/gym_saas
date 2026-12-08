import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../shell/screens/main_shell_screen.dart';

/// Minimalist Volt Graphite Splash Screen matching Stitch OnyxFit — Splash UI
class SplashScreen extends StatefulWidget {
  final Duration autoAdvanceDelay;
  final bool enableAutoAdvance;

  const SplashScreen({
    super.key,
    this.autoAdvanceDelay = const Duration(milliseconds: 2200),
    this.enableAutoAdvance = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _progressController;
  Timer? _autoNavigateTimer;
  bool _navigated = false;
  bool _hiveReady = false;

  @override
  void initState() {
    super.initState();
    _progressController = AnimationController(
      vsync: this,
      duration: widget.autoAdvanceDelay,
    )..forward();

    _bootstrapApp();
  }

  Future<void> _bootstrapApp() async {
    try {
      await HiveService.init();
    } catch (e) {
      debugPrint('[SplashScreen] Hive init error: $e');
    }
    _hiveReady = true;

    if (!mounted || !widget.enableAutoAdvance) return;

    // Wait for the progress animation to finish after first frame so splash is clearly visible
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _navigated) return;
      final remaining = widget.autoAdvanceDelay * (1.0 - _progressController.value);
      final waitDuration = remaining > const Duration(milliseconds: 600)
          ? remaining
          : const Duration(milliseconds: 600);
      _autoNavigateTimer = Timer(waitDuration, _enterApp);
    });
  }

  @override
  void dispose() {
    _autoNavigateTimer?.cancel();
    _progressController.dispose();
    super.dispose();
  }

  Future<void> _enterApp() async {
    if (!mounted || _navigated) return;
    _navigated = true;
    _autoNavigateTimer?.cancel();

    if (!_hiveReady) {
      await HiveService.init();
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const MainShellScreen(),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 220),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final cardHeight = (screenHeight * 0.36).clamp(210.0, 320.0);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. Top Status Label
              Text(
                'SYSTEM READY',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.textSecondary,
                  letterSpacing: 1.4,
                ),
              ),

              // 2. Centered Runner Visual, Brand Mark & Wordmark
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: double.infinity,
                    height: cardHeight,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.cardBorder, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/splash_runner.png',
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                        // Bottom Gradient Fade
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                AppColors.canvas,
                                AppColors.canvas.withValues(alpha: 0.25),
                                Colors.transparent,
                              ],
                              stops: const [0.0, 0.45, 1.0],
                            ),
                          ),
                        ),
                        // Bottom-Left Brand Pulse Badge
                        Positioned(
                          left: 12,
                          bottom: 12,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            padding: const EdgeInsets.all(8),
                            child: CustomPaint(
                              painter: _OnyxBrandMarkPainter(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'ONYXFIT',
                    style: AppTypography.metricLg.copyWith(
                      fontSize: 28,
                      letterSpacing: -0.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'STEPS • GPS RUN • STRENGTH',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.textSecondary,
                      letterSpacing: 1.4,
                    ),
                  ),
                ],
              ),

              // 3. Bottom Launch Progress & Entry
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 144,
                    child: Column(
                      children: [
                        AnimatedBuilder(
                          animation: _progressController,
                          builder: (context, _) {
                            final value = 0.2 + (_progressController.value * 0.8);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(9999),
                              child: LinearProgressIndicator(
                                value: value.clamp(0.0, 1.0),
                                minHeight: 4,
                                backgroundColor: AppColors.cardBorder,
                                valueColor: const AlwaysStoppedAnimation<Color>(AppColors.gold),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'INITIALIZING',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.textSecondary,
                            letterSpacing: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: _enterApp,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.card,
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.cardBorder, width: 1),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9999),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Enter Today',
                          style: AppTypography.labelMd.copyWith(color: AppColors.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        const Icon(LucideIcons.arrowRight, size: 14, color: AppColors.textSecondary),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnyxBrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 2;

    final trackPaint = Paint()
      ..color = AppColors.cardBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = AppColors.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 1.45,
      false,
      arcPaint,
    );

    final pulsePaint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;
    final pulse = Path()
      ..moveTo(w * 0.24, h * 0.52)
      ..lineTo(w * 0.36, h * 0.52)
      ..lineTo(w * 0.44, h * 0.35)
      ..lineTo(w * 0.54, h * 0.65)
      ..lineTo(w * 0.62, h * 0.52)
      ..lineTo(w * 0.76, h * 0.52);
    canvas.drawPath(pulse, pulsePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
