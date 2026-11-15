import 'idempotency_key.dart';

/// Pure helper that manages the lifecycle of an idempotency key associated
/// with a normalized request body fingerprint.
///
/// After a network failure, the key is reused ONLY if the request body
/// fingerprint is identical. Any change to the request parameters causes the
/// slot to discard the cached key and generate a fresh UUIDv4.
/// Successful operations and non-network errors also discard the key.
class IdempotencySlot {
  final String Function() _keyGenerator;

  String? _key;
  String? _fingerprint;
  bool _failedOnNetwork = false;

  /// Creates an [IdempotencySlot], optionally with a custom [keyGenerator] for testing.
  IdempotencySlot({String Function()? keyGenerator})
    : _keyGenerator = keyGenerator ?? generateIdempotencyKey;

  /// The currently retained idempotency key, if any.
  String? get key => _key;

  /// The currently retained fingerprint, if any.
  String? get fingerprint => _fingerprint;

  /// Whether the previous attempt failed due to a network error.
  bool get hasFailedNetwork => _failedOnNetwork;

  /// Returns the idempotency key for [fingerprint].
  ///
  /// If the previous attempt failed with a network error AND [fingerprint]
  /// matches the previous fingerprint, the existing key is reused.
  /// Otherwise, a fresh key is generated and stored with [fingerprint],
  /// and the network failure flag is cleared.
  String getOrCreateKey(String fingerprint) {
    if (_failedOnNetwork && _key != null && _fingerprint == fingerprint) {
      return _key!;
    }
    _key = _keyGenerator();
    _fingerprint = fingerprint;
    _failedOnNetwork = false;
    return _key!;
  }

  /// Records that the operation failed with a transport/network error.
  ///
  /// Keeps the key and fingerprint so that a subsequent attempt with an
  /// identical fingerprint will reuse the key.
  void onNetworkError() {
    _failedOnNetwork = true;
  }

  /// Discards the key, fingerprint, and network failure flag.
  ///
  /// Call this on successful completion or upon encountering a non-network error.
  void reset() {
    _key = null;
    _fingerprint = null;
    _failedOnNetwork = false;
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

  /// Marks a network error for the slot keyed by [id].
  void onNetworkError(String id) => _slotFor(id).onNetworkError();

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
