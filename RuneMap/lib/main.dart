import 'package:flame_3d/graphics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:runemap/screens/main_screen.dart';
import 'package:runemap/services/profile_manager.dart';
import 'package:runemap/theme/runemap_theme.dart';
import 'package:runemap/theme/theme_controller.dart';


final profileManager = ProfileManager();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GpuBackend.initialize();
  await ThemeController.loadTheme();
  MapLibreMap.preWarm();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  await profileManager.loadProfile();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.themeMode,
      builder: (context, currentMode, _) {
        return MaterialApp(
          title: 'RuneMap',
          debugShowCheckedModeBanner: false,

          themeMode: currentMode,
          theme: RuneMapTheme.lightTheme,
          darkTheme: RuneMapTheme.darkTheme,
          home: MainScreen(profileManager: profileManager,),
        );
      },
    );
  }
}

