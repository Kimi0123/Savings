import 'package:broke_travelers/app/bootstrap.dart';
import 'package:broke_travelers/core/api/api_client.dart';
import 'package:broke_travelers/core/api/api_config.dart';
import 'package:broke_travelers/features/authentication/data/repositories/unimplemented_auth_gateway.dart';
import 'package:broke_travelers/features/authentication/presentation/providers/auth_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingApiClient extends ApiClient {
  int warmUpCalls = 0;

  _RecordingApiClient()
    : super(
        config: ApiConfig.forTest('https://api.example.com'),
        tokenProvider: const UnimplementedAuthGateway(),
      );

  @override
  void warmUp() {
    warmUpCalls++;
  }
}

void main() {
  group('bootstrap warmUp', () {
    testWidgets('calls warmUp once in API mode on the shared ApiClient', (
      tester,
    ) async {
      final client = _RecordingApiClient();
      var firebaseInitialized = false;
      Widget? rootWidget;

      await bootstrap(
        config: ApiConfig.forTest('https://api.example.com'),
        initializeFirebase: () async {
          firebaseInitialized = true;
        },
        gatewayBuilder: () => const UnimplementedAuthGateway(),
        containerOverrides: [apiClientProvider.overrideWithValue(client)],
        runner: (widget) {
          rootWidget = widget;
        },
      );

      expect(firebaseInitialized, isTrue);
      expect(client.warmUpCalls, 1);
      expect(rootWidget, isA<UncontrolledProviderScope>());

      // Verifies the widget tree receives the exact same container and ApiClient.
      final scope = rootWidget! as UncontrolledProviderScope;
      expect(scope.container.read(apiClientProvider), same(client));
    });

    testWidgets('never calls warmUp or touches Firebase in mock mode', (
      tester,
    ) async {
      final client = _RecordingApiClient();
      var firebaseInitialized = false;
      var clientConstructed = false;
      Widget? rootWidget;

      await bootstrap(
        config: ApiConfig.forTest(''),
        initializeFirebase: () async {
          firebaseInitialized = true;
        },
        containerOverrides: [
          apiClientProvider.overrideWith((ref) {
            clientConstructed = true;
            return client;
          }),
        ],
        runner: (widget) {
          rootWidget = widget;
        },
      );

      expect(
        firebaseInitialized,
        isFalse,
        reason: 'Firebase must never be initialized in mock mode',
      );
      expect(
        client.warmUpCalls,
        0,
        reason: 'warmUp must never be called in mock mode',
      );
      expect(
        clientConstructed,
        isFalse,
        reason: 'ApiClient must never be constructed in mock mode',
      );
      expect(rootWidget, isA<ProviderScope>());
    });

    testWidgets('mock mode with default settings never touches Firebase', (
      tester,
    ) async {
      var firebaseInitialized = false;
      Widget? rootWidget;

      await bootstrap(
        config: ApiConfig.forTest(''),
        initializeFirebase: () async {
          firebaseInitialized = true;
        },
        runner: (widget) {
          rootWidget = widget;
        },
      );

      expect(firebaseInitialized, isFalse);
      expect(rootWidget, isA<ProviderScope>());
    });
  });
}
