import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// Initializes core bindings, configures error diagnostics, and starts the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Global Flutter framework error handler
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    if (kDebugMode) {
      debugPrint('[FlutterError] ${details.exceptionAsString()}');
      if (details.stack != null) {
        debugPrint('[FlutterError Stack] ${details.stack}');
      }
    }
  };

  // Asynchronous and platform-level unhandled error handler
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    if (kDebugMode) {
      debugPrint('[PlatformDispatcher Error] $error');
      debugPrint('[PlatformDispatcher Stack] $stack');
    }
    return true;
  };

  runApp(const ProviderScope(child: BrokeTravelersApp()));
}
