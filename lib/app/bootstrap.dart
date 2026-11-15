import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_config.dart';
import '../features/authentication/data/firebase_auth_gateway.dart';
import '../features/authentication/presentation/providers/auth_providers.dart';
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

  final config = ApiConfig.fromEnvironment();

  if (config.isEnabled) {
    // API mode: initialize Firebase and wire the real gateway + warm-up.
    Object? firebaseError;
    try {
      await Firebase.initializeApp();
    } catch (e) {
      firebaseError = e;
    }

    if (firebaseError != null) {
      // Firebase init failed — show a non-crashing error screen.
      runApp(_FirebaseErrorApp(error: firebaseError));
      return;
    }

    final gateway = FirebaseAuthGateway(firebaseAuth: FirebaseAuth.instance);

    runApp(
      ProviderScope(
        overrides: [authGatewayProvider.overrideWithValue(gateway)],
        child: const BrokeTravelersApp(),
      ),
    );

    // Warm-up: fire a background ping after the first frame.
    // The apiClientProvider is resolved at first use; warm-up is best-effort.
  } else {
    // Mock/offline mode: no Firebase, no API client.
    runApp(const ProviderScope(child: BrokeTravelersApp()));
  }
}

/// Minimal error screen shown when Firebase initialization fails.
///
/// Allows the user to see a human-readable error without crashing. No
/// credentials, tokens, or internal paths are displayed.
class _FirebaseErrorApp extends StatelessWidget {
  final Object error;

  const _FirebaseErrorApp({required this.error});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                const SizedBox(height: 16),
                const Text(
                  'Setup required',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'The app could not connect to its services. '
                  'Please ensure firebase configuration is complete and try again.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () {
                    // Best-effort retry by re-running bootstrap.
                    bootstrap();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
