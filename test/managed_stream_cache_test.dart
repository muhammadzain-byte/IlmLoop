import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ilm_loop/services/managed_stream_cache.dart';

void main() {
  test('cache keys isolate otherwise identical streams by account', () {
    final firstUserKey = buildFirestoreStreamCacheKey(
      kind: 'skills',
      streamId: 'marketplace',
      authUserId: 'user-a',
      parameters: const <String, Object?>{'excludeCurrentUser': true},
    );
    final sameUserKey = buildFirestoreStreamCacheKey(
      kind: 'skills',
      streamId: 'marketplace',
      authUserId: 'user-a',
      parameters: const <String, Object?>{'excludeCurrentUser': true},
    );
    final secondUserKey = buildFirestoreStreamCacheKey(
      kind: 'skills',
      streamId: 'marketplace',
      authUserId: 'user-b',
      parameters: const <String, Object?>{'excludeCurrentUser': true},
    );

    expect(firstUserKey, sameUserKey);
    expect(firstUserKey, isNot(secondUserKey));
    expect(firstUserKey, contains('authUserId=user-a'));
  });

  test(
    'reuses stream identity and cancels it when auth scope clears',
    () async {
      var sourceListenCount = 0;
      var sourceCancelCount = 0;
      final source = StreamController<int>.broadcast(
        onListen: () => sourceListenCount++,
        onCancel: () => sourceCancelCount++,
      );
      final cache = ManagedStreamCache<int>();
      const key = 'stable-key';

      Stream<int> getStream() => cache.getOrCreate(
        key: key,
        kind: 'skills',
        streamId: 'marketplace',
        authUserId: 'user-a',
        userScoped: true,
        sourceFactory: () => source.stream,
      );

      final first = getStream();
      final second = getStream();
      expect(identical(first, second), isTrue);

      final values = <int>[];
      final subscription = first.listen(values.add);
      await Future<void>.delayed(Duration.zero);
      source.add(7);
      await Future<void>.delayed(Duration.zero);

      expect(values, <int>[7]);
      expect(sourceListenCount, 1);

      await cache.disposeUserScoped();
      await Future<void>.delayed(Duration.zero);

      expect(cache.entryCount, 0);
      expect(sourceCancelCount, 1);
      await subscription.cancel();
      await source.close();
    },
  );

  test('disposing one stream id leaves unrelated entries cached', () async {
    final cache = ManagedStreamCache<int>();
    final source = StreamController<int>.broadcast();

    cache.getOrCreate(
      key: 'one',
      kind: 'skills',
      streamId: 'screen-one',
      authUserId: 'user-a',
      userScoped: true,
      sourceFactory: () => source.stream,
    );
    cache.getOrCreate(
      key: 'two',
      kind: 'skills',
      streamId: 'screen-two',
      authUserId: 'user-a',
      userScoped: true,
      sourceFactory: () => source.stream,
    );

    await cache.disposeStream('screen-one');

    expect(cache.containsKey('one'), isFalse);
    expect(cache.containsKey('two'), isTrue);
    await cache.disposeAll();
    await source.close();
  });
}
