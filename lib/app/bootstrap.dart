import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../core/api/api_config.dart';
import '../features/authentication/data/auth_gateway.dart';
import '../features/authentication/data/firebase_auth_gateway.dart';
import '../features/authentication/presentation/providers/auth_providers.dart';
import '../shared/widgets/app_primary_button.dart';
import 'app.dart';
import 'theme/app_spacing.dart';
import 'theme/app_theme.dart';

/// Initializes core bindings, configures error diagnostics, and starts the app.
Future<void> bootstrap({
  ApiConfig? config,
  Future<void> Function()? initializeFirebase,
  AuthGateway Function()? gatewayBuilder,
  List<Override>? containerOverrides,
  void Function(Widget app)? runner,
}) async {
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

  final effectiveConfig = config ?? ApiConfig.fromEnvironment();
  final effectiveRunner = runner ?? runApp;

  if (effectiveConfig.isEnabled) {
    // API mode: initialize Firebase and wire the real gateway + warm-up.
    Object? firebaseError;
    try {
      if (initializeFirebase != null) {
        await initializeFirebase();
      } else {
        await Firebase.initializeApp();
      }
    } catch (e) {
      firebaseError = e;
    }

    if (firebaseError != null) {
      // Firebase init failed — show a themed error screen with in-place retry.
      effectiveRunner(
        FirebaseErrorApp(
          initializeFirebase: initializeFirebase,
          gatewayBuilder: gatewayBuilder,
          containerOverrides: containerOverrides,
        ),
      );
      return;
    }

    final gateway = gatewayBuilder != null
        ? gatewayBuilder()
        : FirebaseAuthGateway(firebaseAuth: FirebaseAuth.instance);

    final container = ProviderContainer(
      overrides: [
        authGatewayProvider.overrideWithValue(gateway),
        ...?containerOverrides,
      ],
    );

    // Warm-up: fire a background GET /v1/health unawaited at launch.
    container.read(apiClientProvider).warmUp();

    effectiveRunner(
      UncontrolledProviderScope(
        container: container,
        child: const BrokeTravelersApp(),
      ),
    );
  } else {
    // Mock/offline mode: no Firebase, no API client.
    if (containerOverrides != null && containerOverrides.isNotEmpty) {
      effectiveRunner(
        ProviderScope(
          overrides: containerOverrides,
          child: const BrokeTravelersApp(),
        ),
      );
    } else {
      effectiveRunner(const ProviderScope(child: BrokeTravelersApp()));
    }
  }
}

/// Themed error application shown when Firebase initialization fails.
///
/// Follows AGENTS.md UI guidelines: Material 3 themed with [AppTheme],
/// colors derived strictly from [Theme.of(context)], dimensions from [AppSpacing],
/// tap target >= 48dp, and friendly static message without raw error text.
///
/// Retries initialization in place without recursion that stacks [runApp] calls.
class FirebaseErrorApp extends StatefulWidget {
  final Future<void> Function()? initializeFirebase;
  final AuthGateway Function()? gatewayBuilder;
  final List<Override>? containerOverrides;
  final WidgetBuilder? appBuilder;
  final ThemeMode themeMode;

  const FirebaseErrorApp({
    super.key,
    this.initializeFirebase,
    this.gatewayBuilder,
    this.containerOverrides,
    this.appBuilder,
    this.themeMode = ThemeMode.system,
  });

  @override
  State<FirebaseErrorApp> createState() => FirebaseErrorAppState();
}

class FirebaseErrorAppState extends State<FirebaseErrorApp> {
  bool _isRetrying = false;
  bool _isSuccess = false;
  ProviderContainer? _container;

  @override
  void dispose() {
    _container?.dispose();
    super.dispose();
  }

  /// Retries initialization in place.
  Future<void> retry() async {
    if (_isRetrying) return;
    setState(() {
      _isRetrying = true;
    });

    try {
      if (widget.initializeFirebase != null) {
        await widget.initializeFirebase!();
      } else {
        await Firebase.initializeApp();
      }

      // Success
      if (widget.appBuilder != null) {
        if (mounted) {
          setState(() {
            _isRetrying = false;
            _isSuccess = true;
          });
        }
        return;
      }

      final gateway = widget.gatewayBuilder != null
          ? widget.gatewayBuilder!()
          : FirebaseAuthGateway(firebaseAuth: FirebaseAuth.instance);

      final container = ProviderContainer(
        overrides: [
          authGatewayProvider.overrideWithValue(gateway),
          ...?widget.containerOverrides,
        ],
      );

      container.read(apiClientProvider).warmUp();

      if (mounted) {
        setState(() {
          _isRetrying = false;
          _isSuccess = true;
          _container = container;
        });
      }
    } catch (_) {
      // Retry failed again: stay on error screen with message and retry button.
      // Do NOT fall back to mocks.
      if (mounted) {
        setState(() {
          _isRetrying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isSuccess) {
      if (widget.appBuilder != null) {
        return widget.appBuilder!(context);
      }
      if (_container != null) {
        return UncontrolledProviderScope(
          container: _container!,
          child: const BrokeTravelersApp(),
        );
      }
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: widget.themeMode,
      home: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: AppSpacing.screenPadding,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.authContentMaxWidth,
                ),
                child: Builder(
                  builder: (context) {
                    final theme = Theme.of(context);
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: AppSpacing.s48,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        Text(
                          'Configuration Error',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          'The app is not configured correctly. Please reinstall or contact support.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.s24),
                        SizedBox(
                          height: AppSpacing.minTapTarget,
                          child: AppPrimaryButton(
                            label: 'Retry',
                            isLoading: _isRetrying,
                            onPressed: _isRetrying ? null : retry,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
