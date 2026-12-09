import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../models/exercise_detail.dart';

/// Luxury Obsidian 60 FPS Vector Kinetic Biomechanics Form Visualizer
/// Shows lifter & equipment in continuous rep loop with glowing muscle activation,
/// joint telemetry, phase detection, scrub slider, and 0.5x slow-mo analysis.
class ExerciseMotionVisualizer extends StatefulWidget {
  final ExerciseDetail exercise;

  const ExerciseMotionVisualizer({super.key, required this.exercise});

  @override
  State<ExerciseMotionVisualizer> createState() => _ExerciseMotionVisualizerState();
}

class _ExerciseMotionVisualizerState extends State<ExerciseMotionVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  bool _isPlaying = true;
  double _playbackSpeed = 1.0; // 0.5x, 1.0x, 1.5x
  bool _isScrubbing = false;
  late bool _show3DAnatomy;

  @override
  void initState() {
    super.initState();
    _show3DAnatomy = widget.exercise.gifUrl != null;
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 30),
    )..repeat();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      if (_isPlaying) {
        _animController.stop();
        _isPlaying = false;
      } else {
        _animController.repeat();
        _isPlaying = true;
      }
    });
  }

  void _cycleSpeed() {
    setState(() {
      if (_playbackSpeed == 1.0) {
        _playbackSpeed = 0.5;
        _animController.duration = const Duration(seconds: 60);
      } else if (_playbackSpeed == 0.5) {
        _playbackSpeed = 1.5;
        _animController.duration = const Duration(seconds: 20);
      } else {
        _playbackSpeed = 1.0;
        _animController.duration = const Duration(seconds: 30);
      }
      if (_isPlaying) _animController.repeat();
    });
  }

  String _getPhaseText(double progress) {
    if (progress < 0.45) {
      return '⬇️ ECCENTRIC DESCENT • Inhale & Controlled Lowering';
    } else if (progress < 0.55) {
      return '⏸️ BOTTOM STRETCH • Peak Contraction Pause';
    } else {
      return '🔥 CONCENTRIC DRIVE • Exhale & Powerful Extension';
    }
  }

  Color _getPhaseColor(double progress) {
    if (progress < 0.45) {
      return AppColors.cyanWater;
    } else if (progress < 0.55) {
      return AppColors.gold;
    } else {
      return AppColors.emeraldBright;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0C1017),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          children: [
            // 1. Top Telemetry Header Bar & Mode Toggle
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              color: AppColors.surface.withValues(alpha: 0.8),
              child: Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: _isPlaying ? AppColors.emeraldBright : AppColors.gold,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_isPlaying ? AppColors.emeraldBright : AppColors.gold).withValues(alpha: 0.6),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (widget.exercise.gifUrl != null) ...[
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: () => setState(() => _show3DAnatomy = true),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: _show3DAnatomy ? AppColors.gold.withValues(alpha: 0.2) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: _show3DAnatomy ? AppColors.gold : Colors.transparent,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(LucideIcons.sparkles, size: 9, color: _show3DAnatomy ? AppColors.gold : AppColors.textMuted),
                                    const SizedBox(width: 3),
                                    Text(
                                      '3D ANATOMY',
                                      style: AppTypography.labelSm.copyWith(
                                        color: _show3DAnatomy ? AppColors.gold : AppColors.textMuted,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 9,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            GestureDetector(
                              onTap: () => setState(() => _show3DAnatomy = false),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: !_show3DAnatomy ? AppColors.cyanWater.withValues(alpha: 0.2) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: !_show3DAnatomy ? AppColors.cyanWater : Colors.transparent,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(LucideIcons.activity, size: 9, color: !_show3DAnatomy ? AppColors.cyanWater : AppColors.textMuted),
                                    const SizedBox(width: 3),
                                    Text(
                                      'KINEMATICS',
                                      style: AppTypography.labelSm.copyWith(
                                        color: !_show3DAnatomy ? AppColors.cyanWater : AppColors.textMuted,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 9,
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
                    const SizedBox(width: 6),
                  ] else ...[
                    Expanded(
                      child: Text(
                        'BIOMECHANICAL MOTION HUD',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.gold,
                          fontWeight: FontWeight.w800,
                          fontSize: 9.5,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.cardHigh,
                      borderRadius: BorderRadius.circular(9999),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Text(
                      '${_playbackSpeed}x SPEED',
                      style: const TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. Main Visual Canvas: 3D Anatomical Realistic Motion or Vector Kinematics
            if (_show3DAnatomy && widget.exercise.gifUrl != null)
              SizedBox(
                height: 230,
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Persistent 3D Anatomy GIF (Decoupled from 60 FPS builder -> ZERO FLICKER/BLINK)
                    Positioned.fill(
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFF090D14),
                          gradient: RadialGradient(
                            colors: [Color(0xFF141A24), Color(0xFF070A0F)],
                            radius: 0.85,
                          ),
                        ),
                        child: Center(
                          child: Image.network(
                            widget.exercise.gifUrl!,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation(AppColors.gold),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Loading 3D Anatomy Model...',
                                      style: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              );
                            },
                            errorBuilder: (context, error, stackTrace) {
                              return CustomPaint(
                                size: const Size(double.infinity, 230),
                                painter: _BiomechanicalPainter(
                                  exerciseId: widget.exercise.id,
                                  category: widget.exercise.category,
                                  progress: 0.5,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),

                    // Floating Live Telemetry HUD Overlays (Only overlays rebuild smoothly on tick)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _animController,
                        builder: (context, _) {
                          final double t = _animController.value;
                          final double motionProgress = t <= 0.5 ? (t / 0.5) : (1.0 - (t - 0.5) / 0.5);
                          final int currentSec = (t * 30).toInt();

                          return Stack(
                            children: [
                              // Activation Beacon (Top Left)
                              Positioned(
                                top: 10,
                                left: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppColors.emerald.withValues(alpha: 0.6)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(LucideIcons.flame, size: 11, color: AppColors.emeraldBright),
                                      const SizedBox(width: 4),
                                      Text(
                                        'ACTIVATION: ${(motionProgress * 50 + 45).toInt()}%',
                                        style: const TextStyle(
                                          color: AppColors.emeraldBright,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Real-Time 30s Loop Timer (Top Right)
                              Positioned(
                                top: 10,
                                right: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(LucideIcons.timer, size: 11, color: AppColors.gold),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${currentSec.toString().padLeft(2, '0')}s / 30s',
                                        style: const TextStyle(
                                          color: AppColors.gold,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Current Rep Phase HUD Pill (Bottom)
                              Positioned(
                                bottom: 10,
                                left: 14,
                                right: 14,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(9999),
                                      border: Border.all(color: _getPhaseColor(t).withValues(alpha: 0.7)),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.8),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    child: Text(
                                      _getPhaseText(t),
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: _getPhaseColor(t),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              )
            else
              // Option B: Vector Kinematic Apparatus & Lifter Motion
              AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  final double t = _animController.value;
                  final double motionProgress = t <= 0.5 ? (t / 0.5) : (1.0 - (t - 0.5) / 0.5);
                return SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      // Vector kinematic apparatus & lifter motion
                      CustomPaint(
                        size: const Size(double.infinity, 180),
                        painter: _BiomechanicalPainter(
                          exerciseId: widget.exercise.id,
                          category: widget.exercise.category,
                          progress: motionProgress,
                        ),
                      ),

                      // Joint Angle & Force Telemetry Callout Overlay
                      Positioned(
                        top: 10,
                        right: 12,
                        child: _TelemetryAngleBadge(
                          exerciseId: widget.exercise.id,
                          progress: motionProgress,
                        ),
                      ),

                      // Primary Muscle Activation Beacon
                      Positioned(
                        top: 10,
                        left: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.emerald.withValues(alpha: 0.5)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.activity, size: 11, color: AppColors.emeraldBright),
                              const SizedBox(width: 4),
                              Text(
                                'ACTIVATION: ${(motionProgress * 100).toInt()}%',
                                style: const TextStyle(
                                  color: AppColors.emeraldBright,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Current Rep Phase HUD Pill
                      Positioned(
                        bottom: 8,
                        left: 12,
                        right: 12,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(color: _getPhaseColor(_animController.value).withValues(alpha: 0.6)),
                            ),
                            child: Text(
                              _getPhaseText(_animController.value),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                color: _getPhaseColor(_animController.value),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),

            // 3. Playback Scrubbing & Control Dock
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: AppColors.surface,
              child: Column(
                children: [
                  // Rep Scrub Slider
                  SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 3,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      activeTrackColor: AppColors.gold,
                      inactiveTrackColor: AppColors.cardHigh,
                      thumbColor: AppColors.goldLight,
                      overlayColor: AppColors.gold.withValues(alpha: 0.2),
                    ),
                    child: AnimatedBuilder(
                      animation: _animController,
                      builder: (context, _) {
                        return Slider(
                          value: _animController.value,
                          onChanged: (val) {
                            if (!_isScrubbing) {
                              _animController.stop();
                              _isScrubbing = true;
                            }
                            _animController.value = val;
                          },
                          onChangeEnd: (val) {
                            _isScrubbing = false;
                            if (_isPlaying) _animController.repeat();
                          },
                        );
                      },
                    ),
                  ),

                  // Control Buttons Row (Responsive across narrow screens)
                  SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Speed Toggle Button
                          InkWell(
                            onTap: _cycleSpeed,
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.cardHigh,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppColors.cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(LucideIcons.gauge, size: 12, color: AppColors.textSecondary),
                                  const SizedBox(width: 4),
                                  Text(
                                    _playbackSpeed == 0.5
                                        ? '0.5x Slow'
                                        : (_playbackSpeed == 1.5 ? '1.5x Fast' : '1.0x Speed'),
                                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Play / Pause Button
                          InkWell(
                            onTap: _togglePlayPause,
                            borderRadius: BorderRadius.circular(9999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.gold,
                                borderRadius: BorderRadius.circular(9999),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.gold.withValues(alpha: 0.3),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _isPlaying ? LucideIcons.pause : LucideIcons.play,
                                    size: 13,
                                    color: Colors.black,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _isPlaying ? 'Pause Motion' : 'Play Motion',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.black,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Rep Indicator
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.repeat, size: 12, color: AppColors.emeraldBright),
                              SizedBox(width: 4),
                              Text('60 FPS Loop', style: TextStyle(fontSize: 10, color: AppColors.emeraldBright, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Telemetry Badge showing real-time joint angle and position
class _TelemetryAngleBadge extends StatelessWidget {
  final String exerciseId;
  final double progress;

  const _TelemetryAngleBadge({required this.exerciseId, required this.progress});

  @override
  Widget build(BuildContext context) {
    String label = 'KNEE ANGLE';
    int angle = 90;

    if (exerciseId.contains('leg_press')) {
      label = 'KNEE ANGLE';
      // 90° (bottom stretch) to 165° (top lockout)
      angle = (90 + (1.0 - progress) * 75).toInt();
    } else if (exerciseId.contains('squat')) {
      label = 'KNEE DEPTH';
      angle = (85 + (1.0 - progress) * 95).toInt();
    } else if (exerciseId.contains('bench') || exerciseId.contains('press')) {
      label = 'ELBOW ANGLE';
      angle = (75 + (1.0 - progress) * 90).toInt();
    } else if (exerciseId.contains('deadlift')) {
      label = 'HIP HINGE';
      angle = (70 + (1.0 - progress) * 105).toInt();
    } else if (exerciseId.contains('curl')) {
      label = 'BICEP FLEX';
      angle = (45 + (1.0 - progress) * 115).toInt();
    } else {
      label = 'JOINT ARC';
      angle = (90 + (1.0 - progress) * 60).toInt();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(LucideIcons.compass, size: 11, color: AppColors.gold),
          const SizedBox(width: 4),
          Text(
            '$label: $angle°',
            style: const TextStyle(
              color: AppColors.gold,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dynamic 60 FPS Biomechanical Vector Kinematic Painter
/// Renders apparatus, lifter skeleton, and glowing muscle activation
class _BiomechanicalPainter extends CustomPainter {
  final String exerciseId;
  final String category;
  final double progress; // 0.0 (top/start) to 1.0 (bottom/max stretch)

  _BiomechanicalPainter({
    required this.exerciseId,
    required this.category,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Draw dark grid floor & background lasers
    _drawBackgroundGrid(canvas, w, h);

    if (exerciseId.contains('leg_press')) {
      _drawLegPress(canvas, w, h, progress);
    } else if (exerciseId.contains('bench') || (category == 'Chest' && exerciseId.contains('press'))) {
      _drawBenchPress(canvas, w, h, progress);
    } else if (exerciseId.contains('squat')) {
      _drawSquat(canvas, w, h, progress);
    } else if (exerciseId.contains('deadlift') || exerciseId.contains('rdl')) {
      _drawDeadlift(canvas, w, h, progress);
    } else if (exerciseId.contains('pulldown') || (category == 'Back' && exerciseId.contains('cable'))) {
      _drawLatPulldown(canvas, w, h, progress);
    } else if (exerciseId.contains('curl')) {
      _drawBicepCurl(canvas, w, h, progress);
    } else if (exerciseId.contains('pushdown') || exerciseId.contains('skull')) {
      _drawTricepsPushdown(canvas, w, h, progress);
    } else {
      // Default: 45° Leg Press kinematics
      _drawLegPress(canvas, w, h, progress);
    }
  }

  void _drawBackgroundGrid(Canvas canvas, double w, double h) {
    final gridPaint = Paint()
      ..color = const Color(0xFF1E293B).withValues(alpha: 0.3)
      ..strokeWidth = 1;

    for (double x = 0; x < w; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), gridPaint);
    }
    for (double y = 0; y < h; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    // Ground line
    final groundPaint = Paint()
      ..color = AppColors.gold.withValues(alpha: 0.3)
      ..strokeWidth = 2;
    canvas.drawLine(Offset(10, h - 14), Offset(w - 10, h - 14), groundPaint);
  }

  // ----------------------------------------------------
  // 1. 45° INCLINE LEG PRESS KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawLegPress(Canvas canvas, double w, double h, double p) {
    // Machine Frame: 45 degree guide rails
    final railPaint = Paint()
      ..color = const Color(0xFF475569)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    final railStart = Offset(w * 0.22, h * 0.82);
    final railEnd = Offset(w * 0.78, h * 0.22);
    canvas.drawLine(railStart, railEnd, railPaint);

    // Seat & Backrest (fixed at base of sled)
    final seatPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    // Backrest at 45°
    canvas.drawLine(Offset(w * 0.16, h * 0.72), Offset(w * 0.28, h * 0.84), seatPaint);
    // Seat base
    canvas.drawLine(Offset(w * 0.28, h * 0.84), Offset(w * 0.36, h * 0.84), seatPaint);

    // Sliding Sled Footplate position along rail (p = 0 is extended top, p = 1 is compressed bottom)
    // Travel along 45 degree vector
    final sledTravel = (1.0 - p) * 0.28; // moves between 0.42 and 0.70 along rail
    final sledT = 0.42 + sledTravel;
    final sledPos = Offset(
      railStart.dx + (railEnd.dx - railStart.dx) * sledT,
      railStart.dy + (railEnd.dy - railStart.dy) * sledT,
    );

    // Sled Footplate perpendicular to rail
    final platePaint = Paint()
      ..color = AppColors.gold
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.square;
    final normal = Offset(-0.707, 0.707); // perpendicular to 45°
    canvas.drawLine(
      sledPos - normal * 20,
      sledPos + normal * 20,
      platePaint,
    );

    // Weight Plates on Sled Carriage
    final bumperPaint = Paint()..color = const Color(0xFFEF4444); // Red 25kg
    canvas.drawCircle(sledPos + Offset(6, -6), 14, bumperPaint);
    final bumper2 = Paint()..color = const Color(0xFF3B82F6); // Blue 20kg
    canvas.drawCircle(sledPos + Offset(12, -12), 11, bumper2);

    // Lifter Torso (resting against seat backrest)
    final bodyPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    final hip = Offset(w * 0.28, h * 0.80);
    final shoulder = Offset(w * 0.19, h * 0.68);
    final head = Offset(w * 0.15, h * 0.62);

    // Draw Head & Torso
    canvas.drawCircle(head, 8, Paint()..color = AppColors.textPrimary);
    canvas.drawLine(shoulder, hip, bodyPaint);

    // Lifter Legs: Hip -> Knee -> Foot on sled plate
    // Foot is on sledPos
    final foot = sledPos - normal * 4;

    // Calculate Knee joint using inverse kinematics for 2 segments: thigh (hip->knee) and shin (knee->foot)
    // Thigh length = 38, Shin length = 38
    final legDist = (foot - hip).distance;
    final clampedDist = legDist.clamp(30.0, 72.0);
    // Knee bends upward perpendicular to hip-foot line
    final mid = (hip + foot) / 2;
    final legDir = (foot - hip) / legDist;
    final perp = Offset(-legDir.dy, legDir.dx);
    final kneeHeight = math.sqrt(math.max(0, 38 * 38 - (clampedDist / 2) * (clampedDist / 2)));
    final knee = mid - perp * kneeHeight;

    // Muscle Activation Aura on Quadriceps (Thigh)
    final quadAuraPaint = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.35 + p * 0.55)
      ..strokeWidth = 14 + p * 4
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(hip, knee, quadAuraPaint);

    // Thigh Bone (Femur)
    final thighPaint = Paint()
      ..color = AppColors.emeraldBright
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(hip, knee, thighPaint);

    // Shin Bone (Tibia)
    final shinPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(knee, foot, shinPaint);

    // Knee joint pivot dot
    canvas.drawCircle(knee, 4, Paint()..color = AppColors.gold);
    canvas.drawCircle(hip, 3.5, Paint()..color = Colors.white);
  }

  // ----------------------------------------------------
  // 2. FLAT BENCH PRESS KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawBenchPress(Canvas canvas, double w, double h, double p) {
    // Bench Pad & Legs
    final benchPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.25, h * 0.72), Offset(w * 0.75, h * 0.72), benchPaint);
    // Bench stand
    final standPaint = Paint()..color = const Color(0xFF475569)..strokeWidth = 5;
    canvas.drawLine(Offset(w * 0.35, h * 0.72), Offset(w * 0.35, h * 0.88), standPaint);
    canvas.drawLine(Offset(w * 0.65, h * 0.72), Offset(w * 0.65, h * 0.88), standPaint);

    // Supine Lifter: Head on left, Torso flat, Legs bent to floor
    final head = Offset(w * 0.30, h * 0.67);
    final shoulder = Offset(w * 0.38, h * 0.68);
    final hip = Offset(w * 0.60, h * 0.68);
    final knee = Offset(w * 0.72, h * 0.76);
    final foot = Offset(w * 0.72, h * 0.88);

    canvas.drawCircle(head, 8, Paint()..color = AppColors.textPrimary);
    canvas.drawLine(shoulder, hip, Paint()..color = Colors.white..strokeWidth = 5);
    canvas.drawLine(hip, knee, Paint()..color = Colors.white..strokeWidth = 4.5);
    canvas.drawLine(knee, foot, Paint()..color = Colors.white..strokeWidth = 4.5);

    // Barbell Position: p = 0 is lockout overhead (y = h * 0.35), p = 1 is on chest (y = h * 0.64)
    final barY = h * 0.35 + p * (h * 0.29);
    final barX = w * 0.44;

    // Barbell & Bumper Plates
    final barPaint = Paint()..color = const Color(0xFF94A3B8)..strokeWidth = 4;
    canvas.drawLine(Offset(barX - 45, barY), Offset(barX + 45, barY), barPaint);
    // Left & Right Red Bumper Plates
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(barX - 42, barY), width: 8, height: 32), const Radius.circular(2)), Paint()..color = const Color(0xFFEF4444));
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(barX + 42, barY), width: 8, height: 32), const Radius.circular(2)), Paint()..color = const Color(0xFFEF4444));

    // Arms: Shoulder -> Elbow -> Hands gripping bar
    final hand = Offset(barX - 10, barY);
    // When bar is down (p=1), elbow drops down and flares at 50°
    final elbowX = shoulder.dx + (hand.dx - shoulder.dx) * 0.5 - (1.0 - p) * 6;
    final elbowY = shoulder.dy + (p * 18.0) - (1.0 - p) * 6;
    final elbow = Offset(elbowX, elbowY);

    // Pectoral Muscle Activation Aura (Chest)
    final chestAura = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.3 + (1.0 - p) * 0.6)
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(shoulder, Offset(shoulder.dx + 16, shoulder.dy), chestAura);

    // Upper Arm & Forearm
    canvas.drawLine(shoulder, elbow, Paint()..color = AppColors.emeraldBright..strokeWidth = 4.5);
    canvas.drawLine(elbow, hand, Paint()..color = Colors.white..strokeWidth = 4);
    canvas.drawCircle(elbow, 3.5, Paint()..color = AppColors.gold);
  }

  // ----------------------------------------------------
  // 3. BARBELL BACK SQUAT KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawSquat(Canvas canvas, double w, double h, double p) {
    // p = 0 is standing tall, p = 1 is deep parallel squat
    final groundY = h * 0.88;

    // Feet fixed on floor
    final foot = Offset(w * 0.52, groundY);

    // Hip drops down and hinges backward
    final hipStartY = groundY - 52;
    final hipEndY = groundY - 26; // deep squat
    final hipY = hipStartY + p * (hipEndY - hipStartY);
    final hipX = w * 0.52 - (p * 18); // hinges back
    final hip = Offset(hipX, hipY);

    // Knee drives forward and down
    final kneeStartX = w * 0.52;
    final kneeEndX = w * 0.58; // pushes forward
    final kneeX = kneeStartX + p * (kneeEndX - kneeStartX);
    final kneeY = groundY - 25;
    final knee = Offset(kneeX, kneeY);

    // Torso leans forward slightly to maintain balance over mid-foot
    final torsoAngle = 0.1 + p * 0.38; // radians
    final torsoLen = 42.0;
    final shoulder = Offset(
      hip.dx + math.sin(torsoAngle) * torsoLen,
      hip.dy - math.cos(torsoAngle) * torsoLen,
    );
    final head = Offset(shoulder.dx + 4, shoulder.dy - 12);

    // Barbell on upper traps
    final bar = shoulder;
    final barPaint = Paint()..color = const Color(0xFF94A3B8)..strokeWidth = 4.5;
    canvas.drawLine(Offset(bar.dx - 40, bar.dy), Offset(bar.dx + 40, bar.dy), barPaint);
    canvas.drawCircle(Offset(bar.dx - 38, bar.dy), 12, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(Offset(bar.dx + 38, bar.dy), 12, Paint()..color = const Color(0xFFEF4444));

    // Lifter Body
    canvas.drawCircle(head, 8, Paint()..color = AppColors.textPrimary);
    canvas.drawLine(shoulder, hip, Paint()..color = Colors.white..strokeWidth = 5);

    // Glowing Quad & Glute Aura
    final quadAura = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.35 + (1.0 - p) * 0.55)
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(hip, knee, quadAura);

    // Thigh & Shin
    canvas.drawLine(hip, knee, Paint()..color = AppColors.emeraldBright..strokeWidth = 5);
    canvas.drawLine(knee, foot, Paint()..color = Colors.white..strokeWidth = 4.5);
    canvas.drawCircle(knee, 4, Paint()..color = AppColors.gold);
  }

  // ----------------------------------------------------
  // 4. BARBELL DEADLIFT KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawDeadlift(Canvas canvas, double w, double h, double p) {
    // p = 0 is standing tall lockout, p = 1 is floor start
    final groundY = h * 0.88;
    final foot = Offset(w * 0.50, groundY);

    // Hip hinges back
    final hipY = (groundY - 54) + p * 26;
    final hipX = w * 0.50 - p * 22;
    final hip = Offset(hipX, hipY);

    final kneeY = groundY - 24;
    final kneeX = w * 0.50 + p * 6;
    final knee = Offset(kneeX, kneeY);

    // Torso hinges forward
    final shoulderY = hip.dy - 38 + p * 24;
    final shoulderX = hip.dx + 26 + p * 8;
    final shoulder = Offset(shoulderX, shoulderY);
    final head = Offset(shoulder.dx + 6, shoulder.dy - 10);

    // Barbell position
    final barY = (groundY - 38) + p * 30;
    final barX = foot.dx + 4;
    final bar = Offset(barX, barY);

    // Draw Barbell
    canvas.drawLine(Offset(bar.dx - 36, bar.dy), Offset(bar.dx + 36, bar.dy), Paint()..color = const Color(0xFF94A3B8)..strokeWidth = 4);
    canvas.drawCircle(Offset(bar.dx - 34, bar.dy), 13, Paint()..color = const Color(0xFFEF4444));
    canvas.drawCircle(Offset(bar.dx + 34, bar.dy), 13, Paint()..color = const Color(0xFFEF4444));

    // Lifter Body
    canvas.drawCircle(head, 8, Paint()..color = AppColors.textPrimary);
    canvas.drawLine(shoulder, hip, Paint()..color = Colors.white..strokeWidth = 5);
    canvas.drawLine(shoulder, bar, Paint()..color = Colors.white..strokeWidth = 4); // Arms
    canvas.drawLine(hip, knee, Paint()..color = AppColors.emeraldBright..strokeWidth = 5);
    canvas.drawLine(knee, foot, Paint()..color = Colors.white..strokeWidth = 4.5);
    canvas.drawCircle(knee, 3.5, Paint()..color = AppColors.gold);
  }

  // ----------------------------------------------------
  // 5. LAT PULLDOWN KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawLatPulldown(Canvas canvas, double w, double h, double p) {
    // Overhead cable bar: p = 0 is high overhead, p = 1 is pulled down to chest
    final barY = (h * 0.28) + (1.0 - p) * 36;
    final barX = w * 0.50;

    // Cable line from top pulley
    canvas.drawLine(Offset(barX, 0), Offset(barX, barY), Paint()..color = const Color(0xFF64748B)..strokeWidth = 2);

    // Lat pulldown bar
    final barPaint = Paint()..color = AppColors.gold..strokeWidth = 4.5..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(barX - 44, barY - 4), Offset(barX + 44, barY - 4), barPaint);

    // Seated lifter
    final seatY = h * 0.82;
    final hip = Offset(w * 0.50, seatY);
    final shoulder = Offset(w * 0.50, seatY - 40);
    final head = Offset(w * 0.50, shoulder.dy - 12);

    canvas.drawCircle(head, 8, Paint()..color = AppColors.textPrimary);
    canvas.drawLine(shoulder, hip, Paint()..color = Colors.white..strokeWidth = 5);

    // Latissimus flare aura
    final latAura = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.35 + (1.0 - p) * 0.55)
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(shoulder, Offset(shoulder.dx - 12, shoulder.dy + 16), latAura);
    canvas.drawLine(shoulder, Offset(shoulder.dx + 12, shoulder.dy + 16), latAura);

    // Arms to bar
    canvas.drawLine(shoulder, Offset(barX - 38, barY), Paint()..color = Colors.white..strokeWidth = 4);
    canvas.drawLine(shoulder, Offset(barX + 38, barY), Paint()..color = Colors.white..strokeWidth = 4);
  }

  // ----------------------------------------------------
  // 6. BICEP CURL KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawBicepCurl(Canvas canvas, double w, double h, double p) {
    // p = 0 is arms hanging straight, p = 1 is full bicep flexion
    final shoulder = Offset(w * 0.45, h * 0.45);
    final elbow = Offset(shoulder.dx, shoulder.dy + 34); // pinned to ribs

    // Forearm rotates upward around elbow
    final armAngle = (math.pi / 2) - (1.0 - p) * (math.pi * 0.75);
    final hand = Offset(
      elbow.dx + math.cos(armAngle) * 32,
      elbow.dy - math.sin(armAngle) * 32,
    );

    // Dumbbell in hand
    canvas.drawCircle(hand, 8, Paint()..color = AppColors.gold);

    // Bicep Peak Aura
    final bicepAura = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.35 + (1.0 - p) * 0.6)
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(shoulder, elbow, bicepAura);

    // Upper arm & forearm
    canvas.drawLine(shoulder, elbow, Paint()..color = AppColors.emeraldBright..strokeWidth = 5);
    canvas.drawLine(elbow, hand, Paint()..color = Colors.white..strokeWidth = 4);
    canvas.drawCircle(elbow, 3.5, Paint()..color = AppColors.gold);
  }

  // ----------------------------------------------------
  // 7. TRICEPS PUSHDOWN KINEMATIC MODEL
  // ----------------------------------------------------
  void _drawTricepsPushdown(Canvas canvas, double w, double h, double p) {
    // p = 0 is forearms at 90°, p = 1 is locked out at bottom
    final shoulder = Offset(w * 0.45, h * 0.45);
    final elbow = Offset(shoulder.dx, shoulder.dy + 30);

    // Hand moves from elbow height down to hip lockout
    final handY = (elbow.dy) + (1.0 - p) * 34;
    final hand = Offset(elbow.dx + 6, handY);

    // Tricep Lateral Horseshoe Aura
    final tricepAura = Paint()
      ..color = AppColors.emeraldBright.withValues(alpha: 0.35 + (1.0 - p) * 0.6)
      ..strokeWidth = 14
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawLine(shoulder, elbow, tricepAura);

    canvas.drawLine(shoulder, elbow, Paint()..color = AppColors.emeraldBright..strokeWidth = 5);
    canvas.drawLine(elbow, hand, Paint()..color = Colors.white..strokeWidth = 4);
    canvas.drawCircle(hand, 6, Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(covariant _BiomechanicalPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.exerciseId != exerciseId;
  }
}
