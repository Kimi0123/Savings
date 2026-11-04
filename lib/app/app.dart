import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import 'shell_screen.dart';

/// Root application widget for Broke Travelers.
///
/// Inherits from [ConsumerWidget] to integrate seamlessly with Riverpod,
/// allowing reactive access to theme, auth, and feature providers.
class BrokeTravelersApp extends ConsumerWidget {
  const BrokeTravelersApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,

      // Material Design 3 configuration
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: AppColors.lightBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
          primary: AppColors.primary,
          surface: AppColors.lightSurface,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme),
      ),

      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: AppColors.darkBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
          primary: AppColors.primary,
          surface: AppColors.darkSurface,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      ),

      // Defaults to system mode; will be hooked to ThemeNotifier in Milestone 2
      themeMode: ThemeMode.system,

      home: const ShellScreen(),
    );
  }
}
