import 'dart:async';

/// Builds deterministic cache keys without allowing values to collide on
/// separators. The authenticated user is always part of the key.
String buildFirestoreStreamCacheKey({
  required String kind,
  required String streamId,
  required String? authUserId,
  Map<String, Object?> parameters = const <String, Object?>{},
}) {
  final components = <String, String>{
    'kind': kind,
    'streamId': streamId,
    'authUserId': authUserId ?? '<signed-out>',
    for (final entry in parameters.entries)
      if (entry.value != null) entry.key: entry.value.toString(),
  };
  final sortedKeys = components.keys.toList(growable: false)..sort();

  return sortedKeys
      .map(
        (key) =>
            '${Uri.encodeComponent(key)}=${Uri.encodeComponent(components[key]!)}',
      )
      .join('&');
}

/// Keeps stream identities stable while there are widget rebuilds and owns
/// the source subscriptions so an authentication change can cancel them.
class ManagedStreamCache<T> {
  final Map<String, _ManagedStreamEntry<T>> _entries = {};

  int get entryCount => _entries.length;

  bool containsKey(String key) => _entries.containsKey(key);

  Stream<T> getOrCreate({
    required String key,
    required String kind,
    required String streamId,
    required String? authUserId,
    required bool userScoped,
    required Stream<T> Function() sourceFactory,
  }) {
    final existing = _entries[key];
    if (existing != null) {
      return existing.stream;
    }

    final entry = _ManagedStreamEntry<T>(
      kind: kind,
      streamId: streamId,
      authUserId: authUserId,
      userScoped: userScoped,
      sourceFactory: sourceFactory,
    );
    _entries[key] = entry;
    return entry.stream;
  }

  Future<void> disposeStream(String streamId) {
    return _disposeWhere((entry) => entry.streamId == streamId);
  }

  Future<void> disposeKind(String kind) {
    return _disposeWhere((entry) => entry.kind == kind);
  }

  Future<void> disposeUserScoped() {
    return _disposeWhere((entry) => entry.userScoped);
  }

  Future<void> disposeAll() {
    return _disposeWhere((_) => true);
  }

  Future<void> _disposeWhere(
    bool Function(_ManagedStreamEntry<T>) matches,
  ) async {
    final keys = _entries.entries
        .where((entry) => matches(entry.value))
        .map((entry) => entry.key)
        .toList(growable: false);
    final removed = <_ManagedStreamEntry<T>>[];

    for (final key in keys) {
      final entry = _entries.remove(key);
      if (entry != null) {
        removed.add(entry);
      }
    }

    await Future.wait<void>(removed.map((entry) => entry.dispose()));
  }
}

class _ManagedStreamEntry<T> {
  _ManagedStreamEntry({
    required this.kind,
    required this.streamId,
    required this.authUserId,
    required this.userScoped,
    required Stream<T> Function() sourceFactory,
  }) : _sourceFactory = sourceFactory;

  final String kind;
  final String streamId;
  final String? authUserId;
  final bool userScoped;
  final Stream<T> Function() _sourceFactory;

  StreamSubscription<T>? _sourceSubscription;
  bool _disposed = false;

  late final StreamController<T> _controller = StreamController<T>.broadcast(
    onListen: _startSource,
    onCancel: _stopSource,
  );
  late final Stream<T> stream = _controller.stream;

  void _startSource() {
    if (_disposed || _sourceSubscription != null) {
      return;
    }

    _sourceSubscription = _sourceFactory().listen(
      (event) {
        if (!_controller.isClosed) {
          _controller.add(event);
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!_controller.isClosed) {
          _controller.addError(error, stackTrace);
        }
      },
      onDone: () {
        _sourceSubscription = null;
      },
    );
  }

  void _stopSource() {
    final subscription = _sourceSubscription;
    _sourceSubscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;

    final subscription = _sourceSubscription;
    _sourceSubscription = null;
    await subscription?.cancel();
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}
