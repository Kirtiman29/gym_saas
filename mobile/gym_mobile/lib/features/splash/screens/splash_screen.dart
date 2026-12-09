import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../shell/screens/main_shell_screen.dart';

/// Animated Obsidian Aurum Splash Screen for Ruvanta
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

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _progressController;
  late final Animation<double> _cardFade;
  late final Animation<double> _cardScale;
  late final Animation<double> _brandMarkProgress;
  late final Animation<double> _titleFade;
  late final Animation<Offset> _titleSlide;
  late final Animation<double> _taglineFade;
  late final Animation<double> _ctaFade;
  late final Animation<Offset> _ctaSlide;

  Timer? _autoNavigateTimer;
  bool _navigated = false;
  bool _hiveReady = false;

  @override
  void initState() {
    super.initState();

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();

    _progressController = AnimationController(
      vsync: this,
      duration: widget.autoAdvanceDelay,
    )..forward();

    _cardFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
    );
    _cardScale = Tween<double>(begin: 1.06, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.70, curve: Curves.easeOutCubic),
      ),
    );
    _brandMarkProgress = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.20, 0.85, curve: Curves.easeOutCubic),
    );
    _titleFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.25, 0.72, curve: Curves.easeOut),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.25, 0.75, curve: Curves.easeOutCubic),
      ),
    );
    _taglineFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.45, 0.88, curve: Curves.easeOut),
    );
    _ctaFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
    );
    _ctaSlide = Tween<Offset>(
      begin: const Offset(0, 0.20),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.55, 1.0, curve: Curves.easeOutCubic),
      ),
    );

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
    _introController.dispose();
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
              // 1. Top Status Label with subtle fade-in
              FadeTransition(
                opacity: _cardFade,
                child: Text(
                  'SYSTEM READY',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 1.4,
                  ),
                ),
              ),

              // 2. Centered Runner Visual, Animated Brand Mark & Wordmark
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FadeTransition(
                    opacity: _cardFade,
                    child: ScaleTransition(
                      scale: _cardScale,
                      child: AnimatedBuilder(
                        animation: _progressController,
                        builder: (context, child) {
                          final glowAlpha = 0.15 + 0.25 * math.sin(_progressController.value * math.pi);
                          return Container(
                            width: double.infinity,
                            height: cardHeight,
                            decoration: BoxDecoration(
                              color: AppColors.card,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: Color.lerp(
                                  AppColors.cardBorder,
                                  AppColors.gold.withValues(alpha: 0.65),
                                  glowAlpha,
                                )!,
                                width: 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.gold.withValues(alpha: glowAlpha * 0.35),
                                  blurRadius: 24,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: child,
                          );
                        },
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
                            // Bottom-Left Animated Brand Pulse Badge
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
                                child: AnimatedBuilder(
                                  animation: _brandMarkProgress,
                                  builder: (context, _) {
                                    return CustomPaint(
                                      painter: _RuvantaBrandMarkPainter(
                                        progress: _brandMarkProgress.value,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeTransition(
                    opacity: _titleFade,
                    child: SlideTransition(
                      position: _titleSlide,
                      child: Text(
                        'RUVANTA',
                        style: AppTypography.metricLg.copyWith(
                          fontSize: 28,
                          letterSpacing: 1.2,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  FadeTransition(
                    opacity: _taglineFade,
                    child: Text(
                      'STEPS • GPS RUN • STRENGTH',
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.textSecondary,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                ],
              ),

              // 3. Bottom Launch Progress & Entry
              FadeTransition(
                opacity: _ctaFade,
                child: SlideTransition(
                  position: _ctaSlide,
                  child: Column(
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
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuvantaBrandMarkPainter extends CustomPainter {
  final double progress;

  const _RuvantaBrandMarkPainter({this.progress = 1.0});

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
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
      math.pi * 1.45 * t,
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
    final fullPulse = Path()
      ..moveTo(w * 0.24, h * 0.52)
      ..lineTo(w * 0.36, h * 0.52)
      ..lineTo(w * 0.44, h * 0.35)
      ..lineTo(w * 0.54, h * 0.65)
      ..lineTo(w * 0.62, h * 0.52)
      ..lineTo(w * 0.76, h * 0.52);

    if (t >= 1.0) {
      canvas.drawPath(fullPulse, pulsePaint);
    } else if (t > 0.0) {
      for (final metric in fullPulse.computeMetrics()) {
        final partial = metric.extractPath(0.0, metric.length * t);
        canvas.drawPath(partial, pulsePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RuvantaBrandMarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
