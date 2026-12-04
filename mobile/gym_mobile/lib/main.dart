import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/database/hive_service.dart';
import 'core/services/pedometer_service.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/screens/main_shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize 100% Offline Local Hive Database
  await HiveService.init();

  // Initialize Hardware Pedometer & Foreground Movement Tracker 24/7
  await PedometerService.initialize();

  // Lock status bar to dark luxury style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runApp(const OnyxFitApp());
}

class OnyxFitApp extends StatelessWidget {
  const OnyxFitApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OnyxFit',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainShellScreen(),
    );
  }
}
