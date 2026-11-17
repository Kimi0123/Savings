import 'api_exception.dart';
import 'idempotency_key.dart';

/// Pure helper that determines whether an error indicates an unknown write outcome.
///
/// Write outcomes are unknown on network errors, invalid/unparseable responses,
/// unknown client errors, or any HTTP 5xx server status (e.g. 500, 502, 503, 504).
///
/// On definitive rejections (HTTP 4xx such as 400, 403, 404, 409, 422, 429) or
/// non-ApiException errors, the outcome is known and the idempotency key must not
/// be reused.
bool isUnknownOutcome(Object? error) {
  if (error is! ApiException) return false;
  if (error.code == 'network_error' ||
      error.code == 'invalid_response' ||
      error.code == 'unknown_error') {
    return true;
  }
  final status = error.httpStatus;
  if (status != null && status >= 500) {
    return true;
  }
  return false;
}

/// Pure helper that manages the lifecycle of an idempotency key associated
/// with a normalized request body fingerprint.
///
/// When the outcome of an attempt is unknown (network error, invalid response,
/// unknown error, or HTTP status >= 500), the key is reused ONLY if the request
/// body fingerprint is identical. Any change to the request parameters causes the
/// slot to discard the cached key and generate a fresh UUIDv4.
/// Successful operations and definitive rejections (HTTP 400, 403, 404, 409, 422,
/// 429, idempotency_conflict) also discard the key.
class IdempotencySlot {
  final String Function() _keyGenerator;

  String? _key;
  String? _fingerprint;
  bool _failedWithUnknownOutcome = false;

  /// Creates an [IdempotencySlot], optionally with a custom [keyGenerator] for testing.
  IdempotencySlot({String Function()? keyGenerator})
    : _keyGenerator = keyGenerator ?? generateIdempotencyKey;

  /// The currently retained idempotency key, if any.
  String? get key => _key;

  /// The currently retained fingerprint, if any.
  String? get fingerprint => _fingerprint;

  /// Whether the previous attempt failed due to an unknown outcome.
  bool get hasUnknownOutcome => _failedWithUnknownOutcome;

  /// Backward-compatible alias for [hasUnknownOutcome].
  bool get hasFailedNetwork => _failedWithUnknownOutcome;

  /// Returns the idempotency key for [fingerprint].
  ///
  /// If the previous attempt failed with an unknown outcome AND [fingerprint]
  /// matches the previous fingerprint, the existing key is reused.
  /// Otherwise, a fresh key is generated and stored with [fingerprint],
  /// and the unknown outcome flag is cleared.
  String getOrCreateKey(String fingerprint) {
    if (_failedWithUnknownOutcome &&
        _key != null &&
        _fingerprint == fingerprint) {
      return _key!;
    }
    _key = _keyGenerator();
    _fingerprint = fingerprint;
    _failedWithUnknownOutcome = false;
    return _key!;
  }

  /// Records that the operation failed with an unknown outcome.
  ///
  /// Keeps the key and fingerprint so that a subsequent attempt with an
  /// identical fingerprint will reuse the key.
  void onUnknownOutcome() {
    _failedWithUnknownOutcome = true;
  }

  /// Backward-compatible alias for [onUnknownOutcome].
  void onNetworkError() => onUnknownOutcome();

  /// Records a failure.
  ///
  /// If [error] has an unknown outcome ([isUnknownOutcome] returns true),
  /// the key and fingerprint are kept. Otherwise, the slot is reset.
  void onError(Object? error) {
    if (isUnknownOutcome(error)) {
      onUnknownOutcome();
    } else {
      reset();
    }
  }

  /// Discards the key, fingerprint, and unknown outcome flag.
  ///
  /// Call this on successful completion or upon encountering a definitive error.
  void reset() {
    _key = null;
    _fingerprint = null;
    _failedWithUnknownOutcome = false;
  }
}

/// Manages multiple [IdempotencySlot] instances keyed by an entity identifier
/// (e.g. transaction ID or payment submission ID).
class IdempotencySlotMap {
  final String Function() _keyGenerator;
  final Map<String, IdempotencySlot> _slots = {};

  /// Creates an [IdempotencySlotMap], optionally with a custom [keyGenerator] for testing.
  IdempotencySlotMap({String Function()? keyGenerator})
    : _keyGenerator = keyGenerator ?? generateIdempotencyKey;

  IdempotencySlot _slotFor(String id) => _slots.putIfAbsent(
    id,
    () => IdempotencySlot(keyGenerator: _keyGenerator),
  );

  /// Returns the key for [fingerprint] associated with [id].
  String getOrCreateKey(String id, String fingerprint) =>
      _slotFor(id).getOrCreateKey(fingerprint);

  /// Marks an unknown outcome error for the slot keyed by [id].
  void onUnknownOutcome(String id) => _slotFor(id).onUnknownOutcome();

  /// Backward-compatible alias for [onUnknownOutcome].
  void onNetworkError(String id) => onUnknownOutcome(id);

  /// Records a failure for the slot keyed by [id].
  void onError(String id, Object? error) => _slotFor(id).onError(error);

  /// Discards and removes the slot keyed by [id].
  void reset(String id) {
    _slots[id]?.reset();
    _slots.remove(id);
  }

  /// Clears all slots.
  void resetAll() {
    _slots.clear();
  }

  /// Returns the retained key for [id], if any.
  String? keyFor(String id) => _slots[id]?.key;

  /// Whether a slot exists and has a retained key for [id].
  bool hasKey(String id) => _slots[id]?.key != null;
}
