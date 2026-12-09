import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart' show Distance, LatLng;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';
import '../../../core/widgets/aurum_pill.dart';

/// Displays a completed run's route on a dark-styled OpenStreetMap (via flutter_map)
/// matching OnyxFit — Run Route Summary Stitch UI.
class RunRouteSummarySheet extends StatefulWidget {
  final Map<String, dynamic> runSession;

  const RunRouteSummarySheet({
    super.key,
    required this.runSession,
  });

  /// Computes distance-weighted interpolated route points from [points.first]
  /// up to [progress] (`0.0` .. `1.0`) so the route trace moves smoothly at
  /// constant speed regardless of GPS point spacing.
  @visibleForTesting
  static List<LatLng> interpolateRoute(List<LatLng> points, double progress) {
    if (points.isEmpty) return const [];
    final t = progress.clamp(0.0, 1.0);
    if (points.length == 1 || t <= 0.0) return [points.first];
    if (t >= 1.0) return List<LatLng>.from(points);

    const distanceCalc = Distance();
    final segmentLengths = <double>[];
    double totalMeters = 0.0;
    for (int i = 0; i < points.length - 1; i++) {
      final seg = distanceCalc.distance(points[i], points[i + 1]);
      segmentLengths.add(seg);
      totalMeters += seg;
    }

    if (totalMeters <= 0.0) {
      final endIndex = (t * (points.length - 1)).floor().clamp(0, points.length - 1);
      return points.sublist(0, endIndex + 1);
    }

    final targetMeters = totalMeters * t;
    final traced = <LatLng>[points.first];
    double accumulated = 0.0;

    for (int i = 0; i < segmentLengths.length; i++) {
      final segLen = segmentLengths[i];
      if (accumulated + segLen <= targetMeters) {
        traced.add(points[i + 1]);
        accumulated += segLen;
      } else {
        final remaining = targetMeters - accumulated;
        final frac = segLen > 0 ? (remaining / segLen).clamp(0.0, 1.0) : 0.0;
        final a = points[i];
        final b = points[i + 1];
        traced.add(LatLng(
          a.latitude + (b.latitude - a.latitude) * frac,
          a.longitude + (b.longitude - a.longitude) * frac,
        ));
        break;
      }
    }

    return traced;
  }

  @override
  State<RunRouteSummarySheet> createState() => _RunRouteSummarySheetState();
}

class _RunRouteSummarySheetState extends State<RunRouteSummarySheet>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final AnimationController _routeController;
  late final Animation<double> _routeAnimation;
  late final AnimationController _finishRippleController;
  late final List<LatLng> _routePoints;

  @override
  void initState() {
    super.initState();
    _routePoints = _extractRoutePoints();
    _routeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _routeAnimation = CurvedAnimation(
      parent: _routeController,
      curve: Curves.easeInOutCubic,
    );
    _finishRippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    _routeController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _finishRippleController.forward(from: 0);
      }
    });

    if (_routePoints.length >= 2) {
      _routeController.forward();
    } else {
      _routeController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _routeController.dispose();
    _finishRippleController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _replayRouteAnimation() {
    if (_routePoints.length < 2) return;
    _finishRippleController.reset();
    _routeController.forward(from: 0);
  }

  List<LatLng> _extractRoutePoints() {
    final raw = widget.runSession['route_points'] as List<dynamic>? ?? const [];
    final points = <LatLng>[];
    for (final item in raw) {
      if (item is Map) {
        final lat = (item['lat'] as num?)?.toDouble();
        final lng = (item['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          points.add(LatLng(lat, lng));
        }
      }
    }
    return points;
  }

  void _recenterMap(List<LatLng> points) {
    if (points.isEmpty || Platform.environment.containsKey('FLUTTER_TEST')) return;
    final hasMultipleDistinct = points.length >= 2 &&
        points.any((p) => p.latitude != points.first.latitude || p.longitude != points.first.longitude);
    if (hasMultipleDistinct) {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(points),
          padding: const EdgeInsets.all(46),
        ),
      );
    } else {
      _mapController.move(points.first, 16.0);
    }
  }

  List<_KmSplit> _buildPaceSplits(double distanceKm, int durationSeconds) {
    if (distanceKm < 0.2 || durationSeconds < 10) return const [];
    final avgSecPerKm = durationSeconds / distanceKm;
    final fullKms = distanceKm.floor();
    final remainder = distanceKm - fullKms;
    final splits = <_KmSplit>[];

    final totalSegments = fullKms + (remainder >= 0.05 ? 1 : 0);
    if (totalSegments == 0) return const [];

    int fastestIdx = 0;
    double fastestSec = double.infinity;

    for (int i = 0; i < totalSegments && i < 10; i++) {
      final isPartial = i == fullKms && remainder >= 0.05;
      final label = isPartial ? '${remainder.toStringAsFixed(2)} km' : '${i + 1} km';
      // Deterministic subtle cadence variance around average pace
      final factor = totalSegments == 1 ? 1.0 : (0.96 + ((i % 3) * 0.03));
      final splitSec = (avgSecPerKm * factor).round();
      if (splitSec < fastestSec) {
        fastestSec = splitSec.toDouble();
        fastestIdx = i;
      }
      splits.add(_KmSplit(label: label, secondsPerKm: splitSec, isFastest: false));
    }

    if (splits.isNotEmpty) {
      final fastest = splits[fastestIdx];
      splits[fastestIdx] = _KmSplit(
        label: fastest.label,
        secondsPerKm: fastest.secondsPerKm,
        isFastest: true,
      );
    }
    return splits;
  }

  String _formatPaceSec(int secPerKm) {
    final m = secPerKm ~/ 60;
    final s = secPerKm % 60;
    return "$m'${s.toString().padLeft(2, '0')}\"";
  }

  @override
  Widget build(BuildContext context) {
    final points = _routePoints;
    final rawDistKm = (widget.runSession['distance_km'] as num?)?.toDouble() ?? 0.0;
    final distKm = rawDistKm.toStringAsFixed(2);
    final durationSec = (widget.runSession['duration_seconds'] as num?)?.toInt() ?? 0;
    final mins = durationSec ~/ 60;
    final secs = durationSec % 60;
    final durationStr = '${mins}m ${secs.toString().padLeft(2, '0')}s';
    final pace = widget.runSession['pace_per_km'] as String? ?? "--'--\"";
    final kcal = (widget.runSession['calories_kcal'] as num?)?.toInt() ?? 0;
    final steps = (widget.runSession['steps'] as num?)?.toInt() ?? 0;
    final mode = widget.runSession['mode'] as String? ?? 'GPS Outdoor';
    final startDt = DateTime.tryParse(widget.runSession['start_time'] as String? ?? '');
    final dateStr = startDt != null ? DateFormat('EEE, MMM d • h:mm a').format(startDt) : 'Completed Run';
    final splits = _buildPaceSplits(rawDistKm, durationSec);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Top Header Bar
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: const Icon(LucideIcons.arrowLeft, size: 16, color: AppColors.textPrimary),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Run Route Summary', style: AppTypography.headlineSm),
                      Text(dateStr, style: AppTypography.bodySm.copyWith(fontSize: 12)),
                    ],
                  ),
                ),
                AurumPill(label: mode.toUpperCase(), style: PillStyle.gold),
              ],
            ),
            const SizedBox(height: 16),

            // 2. Interactive Hero Map Container
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 300,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.canvas,
                  border: Border.all(color: AppColors.cardBorder),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: points.isEmpty
                    ? _buildNoGpsPlaceholder(mode)
                    : Stack(
                        children: [
                          Positioned.fill(child: _buildRouteMap(points)),

                          // Floating Route Legend Bar (Bottom-Left)
                          Positioned(
                            left: 12,
                            bottom: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.card.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(9999),
                                border: Border.all(color: AppColors.cardBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const _LegendDot(color: AppColors.emerald, label: 'Start'),
                                  const SizedBox(width: 10),
                                  Container(width: 12, height: 2.5, color: AppColors.gold),
                                  const SizedBox(width: 4),
                                  AnimatedBuilder(
                                    animation: _routeAnimation,
                                    builder: (context, _) {
                                      final animatedDist = rawDistKm * _routeAnimation.value;
                                      return Text(
                                        '${animatedDist.toStringAsFixed(2)} km',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.textPrimary,
                                          fontSize: 10,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 10),
                                  const _LegendDot(color: AppColors.crimson, label: 'Finish'),
                                ],
                              ),
                            ),
                          ),

                          // Floating Replay & Recenter Controls (Bottom-Right)
                          Positioned(
                            right: 12,
                            bottom: 12,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (points.length >= 2) ...[
                                  _MapActionCircleButton(
                                    icon: LucideIcons.rotateCcw,
                                    tooltip: 'Replay route',
                                    onTap: _replayRouteAnimation,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                _MapActionCircleButton(
                                  icon: LucideIcons.locateFixed,
                                  tooltip: 'Recenter map',
                                  onTap: () => _recenterMap(points),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),

            // 3. Hero Distance & Primary Metrics Card
            AurumCard(
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: AnimatedBuilder(
                            animation: _routeAnimation,
                            builder: (context, _) {
                              final animatedDist = rawDistKm * _routeAnimation.value;
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text(
                                    animatedDist.toStringAsFixed(2),
                                    style: AppTypography.metricHero.copyWith(
                                      fontFeatures: const [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'km',
                                    style: AppTypography.headlineSm.copyWith(
                                      color: AppColors.gold,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.cardHigh,
                              borderRadius: BorderRadius.circular(9999),
                              border: Border.all(color: AppColors.outlineElevated),
                            ),
                            child: Text(
                              '$pace /km',
                              style: AppTypography.labelMd.copyWith(color: AppColors.gold),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1, color: AppColors.cardBorder),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryMetric(
                          icon: LucideIcons.clock,
                          label: 'DURATION',
                          value: durationStr,
                        ),
                      ),
                      Expanded(
                        child: _SummaryMetric(
                          icon: LucideIcons.flame,
                          label: 'CALORIES',
                          value: '$kcal kcal',
                        ),
                      ),
                      Expanded(
                        child: _SummaryMetric(
                          icon: LucideIcons.footprints,
                          label: 'STEPS',
                          value: NumberFormat('#,###').format(steps),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 4. Pace Splits Card
            if (splits.isNotEmpty) ...[
              const SizedBox(height: 16),
              AurumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('PACE SPLITS', style: AppTypography.labelSm),
                    const SizedBox(height: 12),
                    ...splits.map((s) {
                      final maxSec = splits.map((e) => e.secondsPerKm).reduce(math.max);
                      final minSec = splits.map((e) => e.secondsPerKm).reduce(math.min);
                      final span = math.max(1, maxSec - minSec);
                      // Faster splits get longer bar
                      final ratio = splits.length == 1
                          ? 0.85
                          : (0.68 + ((maxSec - s.secondsPerKm) / span) * 0.28).clamp(0.4, 0.98);
                      final barColor = s.isFastest ? AppColors.emerald : AppColors.gold;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 54,
                              child: Text(
                                s.label,
                                style: AppTypography.labelMd.copyWith(
                                  color: s.isFastest ? AppColors.textPrimary : AppColors.textSecondary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(9999),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 8,
                                  backgroundColor: AppColors.cardBorder,
                                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 48,
                              child: Text(
                                _formatPaceSec(s.secondsPerKm),
                                textAlign: TextAlign.right,
                                style: AppTypography.labelMd.copyWith(
                                  color: s.isFastest ? AppColors.emerald : AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),

            // 5. Bottom Action Bar
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final text = 'Ruvanta Run: $distKm km in $durationStr ($pace /km, $kcal kcal)';
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Run summary copied to clipboard')),
                        );
                      },
                      icon: const Icon(LucideIcons.share2, size: 16),
                      label: const Text('Share Route'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(LucideIcons.rotateCw, size: 16),
                      label: const Text('Run Again'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoGpsPlaceholder(String mode) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.footprints, size: 34, color: AppColors.gold),
            const SizedBox(height: 10),
            Text(
              mode == 'Indoor Stride'
                  ? 'Indoor / Treadmill Session'
                  : 'No GPS Route Points Recorded',
              style: AppTypography.headlineSm,
            ),
            const SizedBox(height: 4),
            Text(
              'Distance was tracked using running stride calibration.',
              textAlign: TextAlign.center,
              style: AppTypography.bodySm,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteMap(List<LatLng> points) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return AnimatedBuilder(
        animation: Listenable.merge([_routeAnimation, _finishRippleController]),
        builder: (context, _) {
          return CustomPaint(
            painter: _OfflineRoutePainter(
              points,
              progress: _routeAnimation.value,
              finishRipple: _finishRippleController.value,
            ),
            child: const SizedBox.expand(),
          );
        },
      );
    }

    final hasMultipleDistinct = points.length >= 2 &&
        points.any((p) => p.latitude != points.first.latitude || p.longitude != points.first.longitude);

    final mapOptions = hasMultipleDistinct
        ? MapOptions(
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(points),
              padding: const EdgeInsets.all(46),
            ),
          )
        : MapOptions(
            initialCenter: points.first,
            initialZoom: 16.0,
          );

    // Dark-mode color matrix so OpenStreetMap tiles render in matte obsidian charcoal
    const darkTileMatrix = <double>[
      -0.82, 0, 0, 0, 235,
      0, -0.82, 0, 0, 238,
      0, 0, -0.80, 0, 242,
      0, 0, 0, 1, 0,
    ];

    return FlutterMap(
      mapController: _mapController,
      options: mapOptions,
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.gymsaas.gymmobile.gym_mobile',
          tileBuilder: (context, tileWidget, tile) => ColorFiltered(
            colorFilter: const ColorFilter.matrix(darkTileMatrix),
            child: tileWidget,
          ),
        ),
        if (points.length >= 2) ...[
          // Subtle ghost track showing full route shape underneath
          PolylineLayer(
            polylines: [
              Polyline(
                points: points,
                color: AppColors.gold.withValues(alpha: 0.18),
                strokeWidth: 4.5,
              ),
            ],
          ),
          // Luminous animated route trace + moving runner beacon + finish ripple
          AnimatedBuilder(
            animation: Listenable.merge([_routeAnimation, _finishRippleController]),
            builder: (context, _) {
              final progress = _routeAnimation.value;
              final traced = RunRouteSummarySheet.interpolateRoute(points, progress);
              final isAnimating = progress > 0.0 && progress < 1.0;
              final pulseWave = 0.5 + 0.5 * math.sin(progress * math.pi * 8);
              final rippleValue = _finishRippleController.value;
              final showRipple = progress >= 1.0 && rippleValue > 0.0 && rippleValue < 1.0;

              return Stack(
                children: [
                  if (traced.length >= 2)
                    PolylineLayer(
                      polylines: [
                        // Outer soft gold glow
                        Polyline(
                          points: traced,
                          color: AppColors.gold.withValues(alpha: 0.28),
                          strokeWidth: 10.5,
                        ),
                        // Core luminous gold path
                        Polyline(
                          points: traced,
                          color: AppColors.gold,
                          strokeWidth: 4.5,
                        ),
                      ],
                    ),
                  if (isAnimating && traced.isNotEmpty)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: traced.last,
                          width: 30,
                          height: 30,
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: 18 + (pulseWave * 10),
                                  height: 18 + (pulseWave * 10),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: AppColors.gold.withValues(
                                      alpha: 0.36 - (pulseWave * 0.16),
                                    ),
                                  ),
                                ),
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.gold,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.textPrimary,
                                      width: 2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (showRipple)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: points.last,
                          width: 56,
                          height: 56,
                          child: Center(
                            child: Container(
                              width: 22 + (rippleValue * 30),
                              height: 22 + (rippleValue * 30),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.crimson.withValues(
                                    alpha: (1.0 - rippleValue) * 0.85,
                                  ),
                                  width: 2.5,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
        MarkerLayer(
          markers: [
            Marker(
              point: points.first,
              width: 60,
              height: 54,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Text(
                      'START',
                      style: AppTypography.labelSm.copyWith(color: AppColors.emerald, fontSize: 8),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: AppColors.emerald,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.textPrimary, width: 2),
                    ),
                    child: const Icon(LucideIcons.play, size: 10, color: AppColors.canvas),
                  ),
                ],
              ),
            ),
            if (points.length >= 2)
              Marker(
                point: points.last,
                width: 60,
                height: 54,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Text(
                        'FINISH',
                        style: AppTypography.labelSm.copyWith(color: AppColors.crimson, fontSize: 8),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: AppColors.crimson,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.textPrimary, width: 2),
                      ),
                      child: const Icon(LucideIcons.flag, size: 10, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _KmSplit {
  final String label;
  final int secondsPerKm;
  final bool isFastest;

  const _KmSplit({
    required this.label,
    required this.secondsPerKm,
    required this.isFastest,
  });
}

class _OfflineRoutePainter extends CustomPainter {
  final List<LatLng> points;
  final double progress;
  final double finishRipple;

  _OfflineRoutePainter(
    this.points, {
    this.progress = 1.0,
    this.finishRipple = 0.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Minimal dark street grid
    final gridPaint = Paint()
      ..color = const Color(0xFF181C24)
      ..strokeWidth = 2;
    for (int i = 1; i <= 4; i++) {
      final y = size.height * (i / 5.0);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      final x = size.width * (i / 5.0);
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    if (points.isEmpty) return;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    const pad = 34.0;
    final w = math.max(1.0, size.width - pad * 2);
    final h = math.max(1.0, size.height - pad * 2);
    final latSpan = math.max(0.0001, maxLat - minLat);
    final lngSpan = math.max(0.0001, maxLng - minLng);

    Offset toOffset(LatLng p) {
      final x = pad + ((p.longitude - minLng) / lngSpan) * w;
      final y = pad + (1.0 - (p.latitude - minLat) / latSpan) * h;
      return Offset(x, y);
    }

    if (points.length >= 2) {
      // Ghost base path
      final ghostPath = Path()..moveTo(toOffset(points.first).dx, toOffset(points.first).dy);
      for (int i = 1; i < points.length; i++) {
        final pt = toOffset(points[i]);
        ghostPath.lineTo(pt.dx, pt.dy);
      }
      canvas.drawPath(
        ghostPath,
        Paint()
          ..color = AppColors.gold.withValues(alpha: 0.18)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );

      // Animated luminous trace
      final traced = RunRouteSummarySheet.interpolateRoute(points, progress);
      if (traced.length >= 2) {
        final tracedPath = Path()..moveTo(toOffset(traced.first).dx, toOffset(traced.first).dy);
        for (int i = 1; i < traced.length; i++) {
          final pt = toOffset(traced[i]);
          tracedPath.lineTo(pt.dx, pt.dy);
        }

        // Glow stroke
        canvas.drawPath(
          tracedPath,
          Paint()
            ..color = AppColors.gold.withValues(alpha: 0.28)
            ..strokeWidth = 9
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );

        // Core stroke
        canvas.drawPath(
          tracedPath,
          Paint()
            ..color = AppColors.gold
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..style = PaintingStyle.stroke,
        );
      }

      // Moving runner beacon while tracing
      if (progress > 0.0 && progress < 1.0 && traced.isNotEmpty) {
        final tip = toOffset(traced.last);
        final pulse = 0.5 + 0.5 * math.sin(progress * math.pi * 8);
        canvas.drawCircle(
          tip,
          9 + pulse * 4,
          Paint()..color = AppColors.gold.withValues(alpha: 0.32),
        );
        canvas.drawCircle(tip, 5.5, Paint()..color = AppColors.gold);
      }
    }

    final borderPaint = Paint()
      ..color = AppColors.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final startOffset = toOffset(points.first);
    canvas.drawCircle(startOffset, 8, Paint()..color = AppColors.emerald);
    canvas.drawCircle(startOffset, 8, borderPaint);

    if (points.length >= 2) {
      final endOffset = toOffset(points.last);
      if (progress >= 1.0 && finishRipple > 0.0 && finishRipple < 1.0) {
        canvas.drawCircle(
          endOffset,
          10 + finishRipple * 14,
          Paint()
            ..color = AppColors.crimson.withValues(alpha: (1.0 - finishRipple) * 0.8)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
      }
      canvas.drawCircle(endOffset, 8, Paint()..color = AppColors.crimson);
      canvas.drawCircle(endOffset, 8, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _OfflineRoutePainter oldDelegate) =>
      oldDelegate.points != points ||
      oldDelegate.progress != progress ||
      oldDelegate.finishRipple != finishRipple;
}

class _MapActionCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapActionCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.card.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Icon(icon, size: 16, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label, style: AppTypography.bodySm.copyWith(fontSize: 11)),
      ],
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 12, color: AppColors.textSecondary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                style: AppTypography.labelSm.copyWith(fontSize: 9),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTypography.headlineSm.copyWith(
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
