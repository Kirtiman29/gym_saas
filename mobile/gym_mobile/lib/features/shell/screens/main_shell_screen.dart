import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../today/screens/today_screen.dart';
import '../../workouts/screens/workout_programs_screen.dart';
import '../../exercises/screens/exercise_catalog_screen.dart';
import '../../analytics/screens/health_analytics_screen.dart';
import '../../profile/screens/athlete_profile_screen.dart';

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
    WorkoutProgramsScreen(),
    ExerciseCatalogScreen(),
    HealthAnalyticsScreen(),
    AthleteProfileScreen(),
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
          color: AppColors.canvas,
          border: Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: (index) => setState(() => _currentIndex = index),
              backgroundColor: AppColors.canvas,
              elevation: 0,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: AppColors.gold,
              unselectedItemColor: AppColors.textSecondary,
              selectedLabelStyle: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.gold,
              ),
              unselectedLabelStyle: AppTypography.labelSm.copyWith(
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.calendar, size: 20),
                  activeIcon: Icon(LucideIcons.calendar, size: 20, color: AppColors.gold),
                  label: 'Today',
                ),
                BottomNavigationBarItem(
                  icon: Icon(LucideIcons.dumbbell, size: 20),
                  activeIcon: Icon(LucideIcons.dumbbell, size: 20, color: AppColors.gold),
                  label: 'Workouts',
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
                  icon: Icon(LucideIcons.user, size: 20),
                  activeIcon: Icon(LucideIcons.user, size: 20, color: AppColors.gold),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
