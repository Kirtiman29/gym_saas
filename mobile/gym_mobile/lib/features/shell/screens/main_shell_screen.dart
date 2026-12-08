import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../today/screens/today_screen.dart';
import '../../running/screens/running_screen.dart';
import '../../exercises/screens/exercise_catalog_screen.dart';
import '../../analytics/screens/health_analytics_screen.dart';
import '../../workouts/screens/gym_logger_screen.dart';

class MainShellScreen extends StatefulWidget {
  final int initialIndex;

  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;

  static const List<Widget> _screens = [
    TodayScreen(),
    RunningScreen(),
    ExerciseCatalogScreen(),
    HealthAnalyticsScreen(),
    GymLoggerScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              backgroundColor: AppColors.surface,
              elevation: 0,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: AppColors.gold,
              unselectedItemColor: AppColors.textMuted,
              selectedLabelStyle: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.gold,
              ),
              unselectedLabelStyle: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.textMuted,
              ),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.activity, size: 20),
                  activeIcon: Icon(LucideIcons.activity, size: 20, color: AppColors.gold),
                  label: 'Today',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.navigation, size: 20),
                  activeIcon: Icon(LucideIcons.navigation, size: 20, color: AppColors.gold),
                  label: 'Run',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.activity, size: 20),
                  activeIcon: Icon(LucideIcons.activity, size: 20, color: AppColors.gold),
                  label: 'Exercises',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.lineChart, size: 20),
                  activeIcon: Icon(LucideIcons.lineChart, size: 20, color: AppColors.gold),
                  label: 'Analytics',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.trophy, size: 20),
                  activeIcon: Icon(LucideIcons.trophy, size: 20, color: AppColors.gold),
                  label: 'Gym Log',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
