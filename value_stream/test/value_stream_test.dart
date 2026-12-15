import 'dart:async';

import 'package:test/test.dart';

import 'package:value_stream/value_stream.dart';

void main() {
  group('ValueStream', () {
    test('takes initialValue', () {
      final vs = DataStream(42);
      expect(vs.value, 42);
      vs.close();
    });

    test('updates value on add()', () {
      final vs = DataStream(42);
      expect(vs.value, 42);

      vs.add(43);
      expect(vs.value, 43);

      vs.close();
    });

    test('only latest value', () {
      final vs = DataStream(1);

      vs.add(2);
      vs.add(3);
      vs.add(4);
      expect(vs.value, 4);

      vs.close();
    });

    test('works with nullables', () {
      final vs = DataStream<int?>(null);
      expect(vs.value, isNull);

      vs.add(45);
      expect(vs.value, 45);

      vs.add(null);
      expect(vs.value, isNull);

      vs.add(48);
      expect(vs.value, 48);

      vs.close();
    });

    test('isClosed set after close()', () {
      final vs = DataStream(42);
      expect(vs.isClosed, isFalse);

      vs.close();
      expect(vs.isClosed, isTrue);
    });

    test('listen() push updates', () async {
      final vs = DataStream(0);
      expect(vs.value, 0);

      final values = <int>[];
      final ss = vs.listen(values.add);

      vs.add(1);
      vs.add(2);
      vs.add(3);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2, 3]);
      expect(vs.value, 3);

      ss.cancel();
      vs.close();
    });

    test('stream emits the same events as listen()', () async {
      final vs = DataStream(0);

      final values = <int>[];
      final ss = vs.stream.listen(values.add);

      vs.add(1);
      vs.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2]);
      expect(vs.stream.isBroadcast, isTrue);

      ss.cancel();
      vs.close();
    });

    test('add() is ignored when closed', () async {
      final vs = DataStream<int?>(0);
      expect(vs.value, 0);

      final values = <int?>[];
      final ss = vs.listen(values.add);

      vs.add(1);
      vs.add(1);
      vs.add(null);
      vs.add(null);
      vs.add(3);

      vs.close();
      expect(vs.add(4), isFalse);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 1, null, null, 3]);
      expect(vs.value, 3);

      ss.cancel();
    });

    test('distinct ignores values equal to the current one', () async {
      final vs = DataStream<int?>(0, distinct: true);
      expect(vs.distinct, isTrue);

      final values = <int?>[];
      final ss = vs.listen(values.add);

      expect(vs.add(0), isFalse);
      expect(vs.add(1), isTrue);
      expect(vs.add(1), isFalse);
      expect(vs.add(null), isTrue);
      expect(vs.add(null), isFalse);
      expect(vs.add(1), isTrue);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, null, 1]);
      expect(vs.value, 1);

      ss.cancel();
      vs.close();
    });

    test('values are not distinct by default', () async {
      final vs = DataStream(0);
      expect(vs.distinct, isFalse);
      expect(vs.add(0), isTrue);
      expect(vs.add(0), isTrue);
      vs.close();
    });

    test('value setter adds like add()', () async {
      final vs = DataStream(1);
      final values = <int>[];
      final ss = vs.listen(values.add);

      vs.value = 2;
      vs.value++;
      vs.value += 10;
      expect(vs.value, 13);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [2, 3, 13]);

      ss.cancel();
      vs.close();
    });

    test('value setter is ignored when closed or by distinct', () async {
      final vs = DataStream(1, distinct: true);
      final values = <int>[];
      final ss = vs.listen(values.add);

      vs.value = 1;
      vs.value = 2;
      vs.value = 2;
      vs.close();
      vs.value = 3;

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [2]);
      expect(vs.value, 2);

      ss.cancel();
    });

    test('update() pushes a value computed from the current one', () async {
      final vs = DataStream(2);
      final values = <int>[];
      final ss = vs.listen(values.add);

      expect(vs.update((value) => value * 2), isTrue);
      expect(vs.update((value) => value + 1), isTrue);
      expect(vs.value, 5);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [4, 5]);

      ss.cancel();
      vs.close();
    });

    test('update() returns false when ignored by distinct or when closed', () {
      final vs = DataStream(2, distinct: true);
      expect(vs.update((value) => value), isFalse);
      expect(vs.update((value) => value + 1), isTrue);

      vs.close();
      expect(vs.update((value) => value + 1), isFalse);
      expect(vs.value, 3);
    });

    test('update() does not call compute when closed', () {
      final list = [1];
      final vs = DataStream(list);
      vs.close();

      var calls = 0;
      expect(vs.update((l) {
        calls++;
        return l..add(2);
      }), isFalse);
      expect(calls, 0);
      expect(list, [1]);
    });

    test('update() on a distinct stream ignores a value mutated in place', () {
      final vs = DataStream(<int>[], distinct: true);
      expect(vs.update((list) => list..add(1)), isFalse);
      expect(vs.value, [1]);
      vs.close();
    });

    test('notify() emits the current value again, even if distinct', () async {
      final vs = DataStream(1, distinct: true);
      final values = <int>[];
      final ss = vs.listen(values.add);

      expect(vs.notify(), isTrue);
      expect(vs.add(1), isFalse);
      vs.value = 2;
      expect(vs.notify(), isTrue);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2, 2]);
      expect(vs.value, 2);

      ss.cancel();
      vs.close();
    });

    test('notify() works with a nullable value, and is ignored when closed', () async {
      final vs = DataStream<int?>(null);
      final values = <int?>[];
      final ss = vs.listen(values.add);

      expect(vs.notify(), isTrue);
      vs.close();
      expect(vs.notify(), isFalse);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [null]);

      ss.cancel();
    });

    test('first getter', () async {
      final vs = DataStream(42);
      final first = await vs.first;
      expect(first, 42);

      vs.close();
    });

    test('first getter returns null immediately for DataStream<int?> with null value', () async {
      final vs = DataStream<int?>(null);
      expect(vs.value, isNull);

      // Must resolve immediately without waiting for the next emission
      final first = await vs.first.timeout(const Duration(milliseconds: 100));
      expect(first, isNull);

      vs.close();
    });

    test('first getter returns null immediately for DataStream<int?> after emitting null', () async {
      final vs = DataStream<int?>(42);
      vs.add(null);

      final first = await vs.first.timeout(const Duration(milliseconds: 100));
      expect(first, isNull);

      vs.close();
    });

    test('next getter', () async {
      final vs = DataStream(42);
      var nextFuture = vs.next;
      vs.add(50);
      var next = await nextFuture;
      expect(next, 50);

      nextFuture = vs.next;
      vs.add(51);
      next = await nextFuture;
      expect(next, 51);

      vs.close();
    });

    test('fromStream', () async {
      final sc = StreamController<int>();
      final s = sc.stream;
      sc.add(0);

      final ds = DataStream.fromStream(s, 42);
      expect(ds.value, 42);

      sc.add(1);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(ds.value, 1);

      ds.add(2);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(ds.value, 2);

      sc.addError(Error());
      await Future.delayed(const Duration(milliseconds: 1));
      expect(ds.value, 2);

      ds.close();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(ds.isClosed, isTrue);
      expect(sc.isClosed, isFalse);
    });

    test('fromStream with distinct', () async {
      final sc = StreamController<int>();
      final ds = DataStream.fromStream(sc.stream, 42, distinct: true);

      final values = <int>[];
      final ss = ds.listen(values.add);

      sc.add(42);
      sc.add(1);
      sc.add(1);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1]);

      ss.cancel();
      ds.close();
    });
  });

  group('EventStream', () {
    test('takes initialValue', () {
      final es = EventStream(42);
      expect(es.valueOrNull, 42);
      es.close();
    });

    test('updates value on add()', () {
      final es = EventStream(42);
      expect(es.valueOrNull, 42);

      es.add(43);
      expect(es.valueOrNull, 43);

      es.close();
    });

    test('only latest value', () {
      final es = EventStream(1);

      es.add(2);
      es.add(3);
      es.add(4);
      expect(es.valueOrNull, 4);

      es.close();
    });

    test('works with nullables', () {
      final es = EventStream<int?>(null);
      expect(es.valueOrNull, isNull);

      es.add(45);
      expect(es.valueOrNull, 45);

      es.add(null);
      expect(es.valueOrNull, isNull);

      es.add(48);
      expect(es.valueOrNull, 48);

      es.close();
    });

    test('isClosed set after close()', () {
      final es = EventStream(42);
      expect(es.isClosed, isFalse);

      es.close();
      expect(es.isClosed, isTrue);
    });

    test('listen() push updates', () async {
      final es = EventStream(0);
      expect(es.valueOrNull, 0);

      final values = <int>[];
      final ss = es.listen(values.add);

      es.add(1);
      es.add(2);
      es.add(3);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2, 3]);
      expect(es.valueOrNull, 3);

      ss.cancel();
      es.close();
    });

    test('stream emits the same events as listen()', () async {
      final es = EventStream(0);

      final values = <int>[];
      final errors = <Object>[];
      final ss = es.stream.listen(values.add, onError: errors.add);

      es.add(1);
      final error = Error();
      es.addError(error);
      es.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2]);
      expect(errors, [error]);
      expect(es.stream.isBroadcast, isTrue);

      ss.cancel();
      es.close();
    });

    test('add() is ignored when closed', () async {
      final es = EventStream<int?>(0);
      expect(es.valueOrNull, 0);

      final values = <int?>[];
      final ss = es.listen(values.add);

      es.add(1);
      es.add(1);
      es.add(null);
      es.add(null);
      es.add(3);

      es.close();
      expect(es.add(4), isFalse);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 1, null, null, 3]);
      expect(es.valueOrNull, 3);

      ss.cancel();
    });

    test('distinct ignores values equal to the current one', () async {
      final es = EventStream<int?>(0, distinct: true);
      expect(es.distinct, isTrue);

      final values = <int?>[];
      final ss = es.listen(values.add);

      expect(es.add(0), isFalse);
      expect(es.add(1), isTrue);
      expect(es.add(1), isFalse);
      expect(es.add(null), isTrue);
      expect(es.add(null), isFalse);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, null]);

      ss.cancel();
      es.close();
    });

    test('distinct does not ignore null when stream is empty or in error', () {
      final es = EventStream<int?>.empty(distinct: true);
      expect(es.hasValue, isFalse);
      expect(es.add(null), isTrue);
      expect(es.add(null), isFalse);

      es.addError(Error());
      expect(es.hasValue, isFalse);
      expect(es.add(null), isTrue);
      expect(es.hasValue, isTrue);
      expect(es.hasError, isFalse);

      es.close();
    });

    test('orEmpty has the value if available, and no value otherwise', () {
      const List<int>? missing = null;
      final empty = EventStream<List<int>>.orEmpty(missing);
      expect(empty.hasValue, isFalse);
      expect(empty.snapshot, isA<EventEmpty<List<int>>>());

      final withValue = EventStream<List<int>>.orEmpty([1, 2]);
      expect(withValue.hasValue, isTrue);
      expect(withValue.valueOrNull, [1, 2]);

      empty.add([3]);
      expect(empty.valueOrNull, [3]);

      empty.close();
      withValue.close();
    });

    test('orEmpty applies distinct', () {
      final es = EventStream<int>.orEmpty(1, distinct: true);
      expect(es.distinct, isTrue);
      expect(es.add(1), isFalse);
      expect(es.add(2), isTrue);
      es.close();
    });

    test('orEmpty is rejected for a nullable type, where null would be ambiguous', () {
      expect(() => EventStream<int?>.orEmpty(null), throwsA(isA<AssertionError>()));
    });

    test('empty has no value, unlike a nullable stream initialized with null', () {
      final empty = EventStream<int?>.empty();
      expect(empty.hasValue, isFalse);

      final withNull = EventStream<int?>(null);
      expect(withNull.hasValue, isTrue);
      expect(withNull.valueOrNull, isNull);

      empty.close();
      withNull.close();
    });

    test('add() and addError() are ignored on a closed stream', () {
      final es = EventStream(1);
      es.close();

      expect(es.add(2), isFalse);
      expect(es.valueOrNull, 1);

      es.addError(Error());
      expect(es.hasError, isFalse);
      expect(es.valueOrNull, 1);
    });

    test('updates error & value on addError() & add()', () {
      final es = EventStream(42);
      expect(es.valueOrNull, 42);

      es.addError(Error());
      expect(es.valueOrNull, isNull);
      expect(es.error, isA<Error>());

      es.add(100);
      expect(es.valueOrNull, 100);
      expect(es.error, isNull);

      es.close();
    });

    test('first getter waits for first emission when no initial value', () async {
      final es = EventStream<int>.empty();
      expect(es.valueOrNull, isNull);
      final firstFuture = es.first;
      es.add(42);
      final first = await firstFuture;
      expect(first, 42);

      es.add(50);
      expect(es.valueOrNull, 50);

      es.close();
    });

    test('first getter returns null immediately for EventStream<int?> with null initial value', () async {
      final es = EventStream<int?>(null);
      expect(es.valueOrNull, isNull);

      final first = await es.first.timeout(const Duration(milliseconds: 100));
      expect(first, isNull);

      es.close();
    });

    test('first getter returns null immediately for EventStream<int?> after emitting null', () async {
      final es = EventStream<int?>(42);
      es.add(null);

      final first = await es.first.timeout(const Duration(milliseconds: 100));
      expect(first, isNull);

      es.close();
    });

    test('next getter', () async {
      final es = EventStream<int>.empty();
      expect(es.valueOrNull, isNull);
      var nextFuture = es.next;
      es.add(42);
      var next = await nextFuture;
      expect(next, 42);

      nextFuture = es.next;
      es.add(50);
      next = await nextFuture;
      expect(next, 50);

      nextFuture = es.next;
      es.addError(Error());
      expect(() => nextFuture, throwsA(isA<Error>()));

      es.close();
    });

    test('fromStream', () async {
      final sc = StreamController<int>();
      final s = sc.stream;
      sc.add(0);

      final es = EventStream.fromStream(s);
      expect(es.valueOrNull, isNull);

      sc.add(1);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(es.valueOrNull, 1);

      es.add(2);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(es.valueOrNull, 2);

      sc.addError(Error());
      await Future.delayed(const Duration(milliseconds: 1));
      expect(es.valueOrNull, isNull);
      expect(es.error, isA<Error>());

      es.close();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(es.isClosed, isTrue);
      expect(sc.isClosed, isFalse);
    });

    test('fromStream distinguishes an omitted initialValue from null', () {
      final omitted = EventStream<int?>.fromStream(const Stream.empty());
      expect(omitted.hasValue, isFalse);

      final withNull = EventStream<int?>.fromStream(const Stream.empty(), initialValue: null);
      expect(withNull.hasValue, isTrue);
      expect(withNull.valueOrNull, isNull);

      final withValue = EventStream<int>.fromStream(const Stream.empty(), initialValue: 3);
      expect(withValue.valueOrNull, 3);

      final nullOnNonNullable = EventStream<int>.fromStream(const Stream.empty(), initialValue: null);
      expect(nullOnNonNullable.hasValue, isFalse);

      omitted.close();
      withNull.close();
      withValue.close();
      nullOnNonNullable.close();
    });

    test('fromStream with distinct', () async {
      final sc = StreamController<int>();
      final es = EventStream.fromStream(sc.stream, initialValue: 42, distinct: true);
      expect(es.distinct, isTrue);

      final values = <int>[];
      final ss = es.listen(values.add);

      sc.add(42);
      sc.add(1);
      sc.add(1);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1]);

      ss.cancel();
      es.close();
    });
  });

  group('close() of fromStream streams', () {
    for (final kind in ['DataStream', 'EventStream']) {
      ValueStream<int> create(Stream<int> source) => kind == 'DataStream' ? DataStream.fromStream(source, 0) : EventStream.fromStream(source);

      test('$kind waits for the cancellation of the source', () async {
        final cleanup = Completer<void>();
        final source = StreamController<int>(onCancel: () => cleanup.future);
        final stream = create(source.stream);

        var closed = false;
        final closing = () async {
          await stream.close();
          closed = true;
        }();
        await Future.delayed(const Duration(milliseconds: 1));
        expect(stream.isClosed, isTrue);
        expect(closed, isFalse);

        cleanup.complete();
        await closing;
        expect(closed, isTrue);
      });

      test('$kind propagates an error of the cancellation of the source', () async {
        final error = StateError('cleanup failed');
        final source = StreamController<int>(onCancel: () => Future<void>.error(error));
        final stream = create(source.stream);

        await expectLater(stream.close(), throwsA(same(error)));
        expect(stream.isClosed, isTrue);
      });
    }
  });

  group('views', () {
    test('DataStream is readable through DataStreamView', () async {
      final ds = DataStream(1);
      final DataStreamView<int> view = ds;
      expect(view.value, 1);
      expect(view.valueOrNull, 1);
      expect(view.hasValue, isTrue);
      expect(await view.first, 1);
      expect(view.isClosed, isFalse);

      final values = <int>[];
      final ss = view.listen(values.add);
      final nextFuture = view.next;
      ds.add(2);
      expect(await nextFuture, 2);
      expect(view.value, 2);
      expect(values, [2]);

      ss.cancel();
      ds.close();
      expect(view.isClosed, isTrue);
    });

    test('EventStream is readable through EventStreamView', () async {
      final es = EventStream<int>.empty();
      final EventStreamView<int> view = es;
      expect(view.hasValue, isFalse);
      expect(view.valueOrNull, isNull);
      expect(view.hasError, isFalse);
      expect(view.isClosed, isFalse);

      final values = <int>[];
      final errors = <Object>[];
      final ss = view.listen(values.add, onError: errors.add);

      es.add(1);
      expect(view.hasValue, isTrue);
      expect(view.valueOrNull, 1);
      expect(await view.first, 1);

      final error = Error();
      es.addError(error);
      expect(view.hasValue, isFalse);
      expect(view.error, error);
      expect(view.hasError, isTrue);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1]);
      expect(errors, [error]);

      ss.cancel();
      es.close();
      expect(view.isClosed, isTrue);
    });

    test('streams are usable as ValueStream and ValueStreamView', () {
      final ValueStream<int> writable = DataStream(1);
      expect(writable.add(2), isTrue);
      expect(writable.valueOrNull, 2);

      final ValueStreamView<int> readOnly = writable;
      expect(readOnly.valueOrNull, 2);

      writable.close();
    });

    test('asView returns the stream itself, typed as a read-only view', () {
      final ds = DataStream(1);
      final DataStreamView<int> dataView = ds.asView;
      expect(identical(dataView, ds), isTrue);
      ds.add(2);
      expect(dataView.value, 2);

      final es = EventStream(1);
      final EventStreamView<int> eventView = es.asView;
      expect(identical(eventView, es), isTrue);
      es.addError(Error());
      expect(eventView.hasError, isTrue);

      ds.close();
      es.close();
    });
  });

  group('DataStreamView.map()', () {
    test('value is computed from the source, even without listener', () {
      final ds = DataStream(1);
      final mapped = ds.map((v) => 'v$v');
      expect(mapped.value, 'v1');
      expect(mapped.valueOrNull, 'v1');
      expect(mapped.hasValue, isTrue);

      ds.add(2);
      ds.add(3);
      expect(mapped.value, 'v3');

      ds.close();
    });

    test('stream emits mapped values', () async {
      final ds = DataStream(1);
      final mapped = ds.map((v) => 'v$v');
      expect(await mapped.first, 'v1');

      final values = <String>[];
      final ss = mapped.listen(values.add);
      final nextFuture = mapped.next;
      ds.add(2);
      ds.add(3);

      expect(await nextFuture, 'v2');
      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, ['v2', 'v3']);

      ss.cancel();
      ds.close();
    });

    test('convert is lazy and called once per version', () {
      var calls = 0;
      final ds = DataStream(1);
      final mapped = ds.map((v) {
        calls++;
        return v * 2;
      });
      expect(calls, 0);

      expect(mapped.value, 2);
      expect(mapped.value, 2);
      expect(calls, 1);

      ds.add(2);
      ds.add(3);
      expect(calls, 1);
      expect(mapped.value, 6);
      expect(mapped.value, 6);
      expect(calls, 2);

      ds.close();
    });

    test('adding the same mutated instance recomputes the value', () {
      final list = [1];
      final ds = DataStream(list);
      final mapped = ds.map((l) => l.length);
      expect(mapped.value, 1);

      list.add(2);
      ds.add(list);
      expect(mapped.value, 2);

      ds.close();
    });

    test('notify() recomputes the value of a stream mutated in place, even if distinct', () {
      final list = [1];
      final ds = DataStream(list, distinct: true);
      final mapped = ds.map((l) => l.length);
      expect(mapped.value, 1);

      list.add(2);
      expect(ds.add(list), isFalse);
      expect(mapped.value, 1);

      expect(ds.notify(), isTrue);
      expect(mapped.value, 2);

      ds.close();
    });

    test('a value ignored by distinct does not recompute the value', () {
      var calls = 0;
      final ds = DataStream(1, distinct: true);
      final mapped = ds.map((v) {
        calls++;
        return v;
      });
      expect(mapped.value, 1);

      expect(ds.add(1), isFalse);
      expect(mapped.value, 1);
      expect(calls, 1);

      ds.close();
    });

    test('is closed when the source is closed', () async {
      final ds = DataStream(1);
      final mapped = ds.map((v) => v);
      expect(mapped.isClosed, isFalse);

      var done = false;
      mapped.listen((_) {}, onDone: () => done = true);

      ds.close();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(mapped.isClosed, isTrue);
      expect(done, isTrue);
    });

    test('can be chained', () async {
      var calls1 = 0, calls2 = 0;
      final ds = DataStream(1);
      final chained = ds.map((v) {
        calls1++;
        return v + 1;
      }).map((v) {
        calls2++;
        return v * 10;
      });
      expect(chained.value, 20);
      expect(chained.value, 20);
      expect((calls1, calls2), (1, 1));

      final values = <int>[];
      final ss = chained.listen(values.add);
      ds.add(2);
      expect(chained.value, 30);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [30]);

      ss.cancel();
      ds.close();
      expect(chained.isClosed, isTrue);
    });

    test('stream is the same instance on each access', () {
      final ds = DataStream(1);
      final mapped = ds.map((v) => v);
      expect(identical(mapped.stream, mapped.stream), isTrue);
      ds.close();
    });

    test('views are equal if they have the same source and convert function', () {
      final ds = DataStream(1);
      final other = DataStream(1);

      expect(ds.map(_describe), ds.map(_describe));
      expect(ds.map(_describe).hashCode, ds.map(_describe).hashCode);
      expect(ds.map(_describe), isNot(other.map(_describe)));
      expect(ds.map(_describe), isNot(ds.map((v) => 'v$v')));

      ds.close();
      other.close();
    });

    test('equality is symmetric between views of different result types', () {
      final ds = DataStream(1);
      final narrow = ds.map<int>(_identity);
      final wide = ds.map<num>(_identity);

      expect(narrow == wide, isFalse);
      expect(wide == narrow, isFalse);

      ds.close();
    });
  });

  group('EventStreamView.map()', () {
    test('state is computed from the source, even without listener', () {
      final es = EventStream<int>.empty();
      final mapped = es.map((v) => 'v$v');
      expect(mapped.hasValue, isFalse);
      expect(mapped.valueOrNull, isNull);
      expect(mapped.hasError, isFalse);

      es.add(1);
      expect(mapped.hasValue, isTrue);
      expect(mapped.valueOrNull, 'v1');

      es.add(2);
      expect(mapped.valueOrNull, 'v2');

      es.close();
    });

    test('errors are forwarded, and replaced by the next value', () async {
      final es = EventStream(1);
      final mapped = es.map((v) => 'v$v');

      final values = <String>[];
      final errors = <Object>[];
      final ss = mapped.listen(values.add, onError: errors.add);

      final error = Error();
      es.addError(error);
      expect(mapped.hasError, isTrue);
      expect(mapped.error, same(error));
      expect(mapped.hasValue, isFalse);

      es.add(2);
      expect(mapped.hasError, isFalse);
      expect(mapped.valueOrNull, 'v2');

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, ['v2']);
      expect(errors, [error]);

      ss.cancel();
      es.close();
    });

    test('an exception thrown by convert becomes an error', () async {
      final es = EventStream(1);
      final mapped = es.map((v) {
        if (v == 2) throw StateError('invalid');
        return v;
      });
      expect(mapped.valueOrNull, 1);

      final values = <int>[];
      final errors = <Object>[];
      final ss = mapped.listen(values.add, onError: errors.add);

      es.add(2);
      expect(mapped.hasError, isTrue);
      expect(mapped.error, isA<StateError>());
      expect(mapped.hasValue, isFalse);

      es.add(3);
      expect(mapped.hasError, isFalse);
      expect(mapped.valueOrNull, 3);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [3]);
      expect(errors, [isA<StateError>()]);

      ss.cancel();
      es.close();
    });

    test('convert is lazy and called once per version', () {
      var calls = 0;
      final es = EventStream(1);
      final mapped = es.map((v) {
        calls++;
        return v * 2;
      });
      expect(calls, 0);

      expect(mapped.valueOrNull, 2);
      expect(mapped.hasValue, isTrue);
      expect(calls, 1);

      es.add(2);
      es.addError(Error());
      es.add(3);
      expect(calls, 1);
      expect(mapped.valueOrNull, 6);
      expect(calls, 2);

      es.close();
    });

    test('is closed when the source is closed, and can be chained', () async {
      final es = EventStream(1);
      final chained = es.map((v) => v + 1).map((v) => v * 10);
      expect(chained.valueOrNull, 20);

      es.add(2);
      expect(chained.valueOrNull, 30);

      var done = false;
      chained.listen((_) {}, onDone: () => done = true);
      es.close();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(chained.isClosed, isTrue);
      expect(done, isTrue);
    });

    test('views are equal if they have the same source and convert function', () {
      final es = EventStream(1);

      expect(es.map(_describe), es.map(_describe));
      expect(es.map(_describe).hashCode, es.map(_describe).hashCode);
      expect(es.map(_describe), isNot(es.map((v) => 'v$v')));

      es.close();
    });

    test('equality is symmetric between views of different result types', () {
      final es = EventStream(1);
      final narrow = es.map<int>(_identity);
      final wide = es.map<num>(_identity);

      expect(narrow == wide, isFalse);
      expect(wide == narrow, isFalse);

      es.close();
    });

    test('snapshot and snapshots are converted, and follow clear()', () async {
      final es = EventStream(1);
      final mapped = es.map((v) {
        if (v == 3) throw StateError('invalid');
        return 'v$v';
      });
      expect(mapped.snapshot, isA<EventValue<String>>().having((s) => s.value, 'value', 'v1'));

      final snapshots = <EventSnapshot<String>>[];
      final ss = mapped.snapshots.listen(snapshots.add);

      es.add(2);
      es.add(3);
      es.clear();
      es.addError(Error());

      expect(mapped.snapshot, isA<EventError<String>>());

      await Future.delayed(const Duration(milliseconds: 1));
      expect(snapshots, [
        isA<EventValue<String>>().having((s) => s.value, 'value', 'v2'),
        isA<EventError<String>>().having((s) => s.error, 'error', isA<StateError>()),
        isA<EventEmpty<String>>(),
        isA<EventError<String>>(),
      ]);

      es.clear();
      expect(mapped.snapshot, isA<EventEmpty<String>>());
      expect(mapped.hasValue, isFalse);
      expect(mapped.hasError, isFalse);

      ss.cancel();
      es.close();
    });
  });

  group('EventStreamView.asData()', () {
    test('value is the value of the source, or the fallback when it is empty or in error', () {
      final es = EventStream<int>.empty();
      final data = es.asData(fallback: -1);
      expect(data.value, -1);
      expect(data.hasValue, isTrue);

      es.add(1);
      expect(data.value, 1);

      es.addError(Error());
      expect(data.value, -1);

      es.add(2);
      expect(data.value, 2);

      es.clear();
      expect(data.value, -1);

      es.close();
    });

    test('stream emits values, and the fallback on errors and clear()', () async {
      final es = EventStream<int>.empty();
      final data = es.asData(fallback: -1);
      final values = <int>[];
      final errors = <Object>[];
      final ss = data.stream.listen(values.add, onError: errors.add);

      es.add(1);
      es.addError(Error());
      es.add(2);
      es.clear();

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, -1, 2, -1]);
      expect(errors, isEmpty);

      ss.cancel();
      es.close();
    });

    test('a null fallback gives a nullable view', () {
      final es = EventStream<int?>.empty();
      final DataStreamView<int?> data = es.asData(fallback: null);
      expect(data.value, isNull);

      es.add(3);
      expect(data.value, 3);

      es.add(null);
      expect(data.value, isNull);

      es.close();
    });

    test('a fallback of a supertype is used by converting the stream with map first', () {
      final es = EventStream<int>.empty();
      final DataStreamView<num> data = es.map<num>((v) => v).asData(fallback: 0.5);
      expect(data.value, 0.5);

      es.add(3);
      expect(data.value, 3);

      es.clear();
      expect(data.value, 0.5);

      es.close();
    });

    test('asDataOrNull has null instead of a missing value, for a non-nullable stream', () async {
      final es = EventStream<int>.empty();
      final DataStreamView<int?> data = es.asDataOrNull();
      expect(data.value, isNull);

      final values = <int?>[];
      final ss = data.stream.listen(values.add);

      es.add(3);
      expect(data.value, 3);
      es.addError(Error());
      expect(data.value, isNull);
      es.add(4);
      es.clear();

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [3, null, 4, null]);

      ss.cancel();
      es.close();
    });

    test('asDataOrNull works on a stream typed as nullable, and views are equal for the same source', () {
      final es = EventStream<int>.empty();
      final EventStreamView<int?> nullable = es;
      expect(nullable.asDataOrNull().value, isNull);

      es.add(1);
      expect(nullable.asDataOrNull().value, 1);
      expect(es.asDataOrNull(), es.asDataOrNull());
      expect(es.asDataOrNull().hashCode, es.asDataOrNull().hashCode);

      es.close();
    });

    test('is closed when the source is closed, and can be chained', () async {
      final es = EventStream<int>.empty();
      final label = es.asData(fallback: 0).map((v) => 'v$v');
      expect(label.value, 'v0');
      expect(label.isClosed, isFalse);

      es.add(5);
      expect(label.value, 'v5');

      await es.close();
      expect(label.isClosed, isTrue);
    });

    test('stream is the same instance on each access', () {
      final es = EventStream<int>.empty();
      final data = es.asData(fallback: 0);
      expect(data.stream, same(data.stream));
      es.close();
    });

    test('views are equal if they have the same source and fallback', () {
      final es = EventStream<int>.empty();

      expect(es.asData(fallback: 0), es.asData(fallback: 0));
      expect(es.asData(fallback: 0).hashCode, es.asData(fallback: 0).hashCode);
      expect(es.asData(fallback: 0), isNot(es.asData(fallback: 1)));
      expect(es.asData(fallback: 0), isNot(EventStream<int>.empty().asData(fallback: 0)));

      es.close();
    });
  });

  group('DataStreamView.asDistinct()', () {
    test('value is the one of the source, even without listener', () {
      final ds = DataStream(1);
      final distinct = ds.asDistinct();
      expect(distinct.value, 1);
      expect(distinct.hasValue, isTrue);

      ds.add(2);
      expect(distinct.value, 2);

      ds.close();
    });

    test('stream ignores a value equal to the previous one', () async {
      final ds = DataStream(0);
      final values = <int>[];
      final ss = ds.asDistinct().stream.listen(values.add);

      ds.add(1);
      ds.add(1);
      ds.add(2);
      ds.add(1);
      ds.add(1);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 2, 1]);

      ss.cancel();
      ds.close();
    });

    test('stream ignores a first value equal to the value read before listening', () async {
      final ds = DataStream(5);
      final distinct = ds.asDistinct();

      final values = <int>[];
      final ss = distinct.listen(values.add);

      ds.add(5);
      ds.add(6);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [6]);

      ss.cancel();
      ds.close();
    });

    test('each listener starts from the value of the source when it subscribes', () async {
      final ds = DataStream(0);
      final distinct = ds.asDistinct();

      final first = <int>[];
      final ss1 = distinct.listen(first.add);

      ds.add(1);
      final second = <int>[];
      final ss2 = distinct.listen(second.add);

      ds.add(1);
      ds.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(first, [1, 2]);
      expect(second, [2]);

      ss1.cancel();
      ss2.cancel();
      ds.close();
    });

    test('a custom equals filters the events, but value stays the one of the source', () async {
      final ds = DataStream((name: 'a', age: 1));
      final byName = ds.asDistinct((previous, next) => previous.name == next.name);

      final values = <String>[];
      final ss = byName.listen((user) => values.add('${user.name}${user.age}'));

      ds.add((name: 'a', age: 2));
      expect(byName.value.age, 2);
      ds.add((name: 'b', age: 2));
      ds.add((name: 'b', age: 3));

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, ['b2']);
      expect(byName.value.age, 3);

      ss.cancel();
      ds.close();
    });

    test('an exception thrown by equals is emitted as an error, and the value is ignored', () async {
      final ds = DataStream(0);
      final distinct = ds.asDistinct((previous, next) {
        if (next == 2) throw StateError('invalid');
        return previous == next;
      });

      final values = <int>[];
      final errors = <Object>[];
      final ss = distinct.stream.listen(values.add, onError: errors.add);

      ds.add(1);
      ds.add(2);
      ds.add(1);
      ds.add(3);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1, 3]);   // The second 1 is ignored: the value that threw did not replace the previous one
      expect(errors, [isA<StateError>()]);

      ss.cancel();
      ds.close();
    });

    test('works with a mapped view, and with nullables', () async {
      final ds = DataStream<int?>(null);
      final parity = ds.map((v) => v?.isEven).asDistinct();

      final values = <bool?>[];
      final ss = parity.listen(values.add);

      ds.add(null);
      ds.add(2);
      ds.add(4);
      ds.add(5);
      ds.add(null);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [true, false, null]);

      ss.cancel();
      ds.close();
    });

    test('cancelling a listener stops its events', () async {
      final ds = DataStream(0);
      final values = <int>[];
      final ss = ds.asDistinct().listen(values.add);

      ds.add(1);
      await Future.delayed(const Duration(milliseconds: 1));
      await ss.cancel();
      ds.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [1]);

      ds.close();
    });

    test('is closed when the source is closed', () async {
      final ds = DataStream(0);
      final distinct = ds.asDistinct();
      expect(distinct.isClosed, isFalse);

      var done = false;
      distinct.listen((_) {}, onDone: () => done = true);

      await ds.close();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(distinct.isClosed, isTrue);
      expect(done, isTrue);
    });

    test('stream is a broadcast stream, always the same instance', () {
      final ds = DataStream(0);
      final distinct = ds.asDistinct();
      expect(distinct.stream.isBroadcast, isTrue);
      expect(distinct.stream, same(distinct.stream));
      ds.close();
    });

    test('views are equal if they have the same source and equals function', () {
      final ds = DataStream(0);
      bool sameParity(int a, int b) => a.isEven == b.isEven;

      expect(ds.asDistinct(), ds.asDistinct());
      expect(ds.asDistinct().hashCode, ds.asDistinct().hashCode);
      expect(ds.asDistinct(sameParity), ds.asDistinct(sameParity));
      expect(ds.asDistinct(sameParity), isNot(ds.asDistinct()));
      expect(ds.asDistinct(), isNot(DataStream(0).asDistinct()));

      ds.close();
    });
  });

  group('DataStreamView.constant()', () {
    test('has a value that never changes, and is closed', () async {
      const view = DataStreamView.constant(42);
      expect(view.value, 42);
      expect(view.valueOrNull, 42);
      expect(view.hasValue, isTrue);
      expect(view.isClosed, isTrue);
      expect(await view.first, 42);
    });

    test('works with nullables', () {
      const view = DataStreamView<int?>.constant(null);
      expect(view.value, isNull);
      expect(view.hasValue, isTrue);
    });

    test('is a constant, so it can be the default value of a parameter', () {
      int read([DataStreamView<int> view = const DataStreamView.constant(1)]) => view.value;
      expect(read(), 1);
      expect(identical(const DataStreamView.constant(1), const DataStreamView.constant(1)), isTrue);
    });

    test('stream is a broadcast stream that never emits and is done at once, always the same instance', () async {
      const view = DataStreamView.constant(1);
      expect(view.stream.isBroadcast, isTrue);
      expect(view.stream, same(view.stream));

      final values = <int>[];
      var done = 0;
      view.listen(values.add, onDone: () => done++);
      view.listen(values.add, onDone: () => done++);
      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, isEmpty);
      expect(done, 2);
    });

    test('next fails right away instead of waiting', () async {
      const view = DataStreamView.constant(1);
      await expectLater(view.next, throwsStateError);
    });

    test('can be mapped', () async {
      const view = DataStreamView.constant(2);
      final mapped = view.map((v) => v * 10);
      expect(mapped.value, 20);
      expect(mapped.isClosed, isTrue);
    });

    test('views are equal if they have the same value', () {
      final a = DataStreamView.constant(1);
      expect(a, DataStreamView.constant(1));
      expect(a.hashCode, DataStreamView.constant(1).hashCode);
      expect(a, isNot(DataStreamView.constant(2)));
    });

    test('equality is symmetric between views of different types', () {
      final narrow = DataStreamView<int>.constant(1);
      final wide = DataStreamView<num>.constant(1);

      expect(narrow == wide, isFalse);
      expect(wide == narrow, isFalse);
    });
  });

  group('EventSnapshot', () {
    test('each state only exposes its own data', () {
      const nullValue = EventValue<int?>(null);
      expect(nullValue.value, isNull);
      expect(const EventValue(1).value, 1);

      final error = Error();
      final stackTrace = StackTrace.current;
      final failure = EventError<int>(error, stackTrace);
      expect(failure.error, same(error));
      expect(failure.stackTrace, same(stackTrace));
      expect(EventError<int>(error).stackTrace, isNull);
    });

    test('a null value is not the empty state', () {
      const EventSnapshot<int?> nullValue = EventValue(null);
      const EventSnapshot<int?> empty = EventEmpty();
      expect(nullValue, isA<EventValue<int?>>());
      expect(nullValue, isNot(isA<EventEmpty<int?>>()));
      expect(empty, isNot(isA<EventValue<int?>>()));
    });

    test('toString tells the state and its data, without the stack trace', () {
      expect(const EventEmpty<int>().toString(), 'EventEmpty()');
      expect(const EventValue(1).toString(), 'EventValue(1)');
      expect(const EventValue<int?>(null).toString(), 'EventValue(null)');
      expect(EventError<int>('boom', StackTrace.current).toString(), 'EventError(boom)');
      expect(EventError<int>(StateError('x')).toString(), 'EventError(Bad state: x)');
    });

    test('a switch over the states is exhaustive', () {
      String describe(EventSnapshot<int> snapshot) => switch (snapshot) {
        EventEmpty() => 'empty',
        EventValue(:final value) => 'value $value',
        EventError(:final error) => 'error ${error.runtimeType}',
      };

      expect(describe(const EventEmpty()), 'empty');
      expect(describe(const EventValue(1)), 'value 1');
      expect(describe(EventError(StateError('x'))), 'error StateError');
    });
  });

  group('EventStream clear() and snapshots', () {
    test('snapshot reflects the current state', () {
      final es = EventStream<int?>.empty();
      expect(es.snapshot, isA<EventEmpty<int?>>());

      es.add(null);
      expect(es.snapshot, isA<EventValue<int?>>().having((s) => s.value, 'value', isNull));
      expect(es.hasValue, isTrue);

      es.addError(Error());
      expect(es.snapshot, isA<EventError<int?>>());

      es.clear();
      expect(es.snapshot, isA<EventEmpty<int?>>());

      es.close();
    });

    test('clear() resets to the empty state, from a value or an error', () async {
      final es = EventStream(1);
      es.clear();
      expect(es.hasValue, isFalse);
      expect(es.valueOrNull, isNull);

      es.addError(Error());
      expect(es.hasError, isTrue);
      es.clear();
      expect(es.hasError, isFalse);
      expect(es.error, isNull);

      final firstFuture = es.first;
      es.add(2);
      expect(await firstFuture, 2);

      es.close();
    });

    test('clear() is ignored when closed or already empty', () async {
      final empty = EventStream<int>.empty();
      final snapshots = <EventSnapshot<int>>[];
      final ss = empty.snapshots.listen(snapshots.add);
      empty.clear();
      await Future.delayed(const Duration(milliseconds: 1));
      expect(snapshots, isEmpty);
      ss.cancel();
      empty.close();

      final closed = EventStream(1);
      closed.close();
      closed.clear();
      expect(closed.valueOrNull, 1);
    });

    test('stream does not see clear()', () async {
      final es = EventStream(1);
      final values = <int>[];
      final errors = <Object>[];
      final ss = es.stream.listen(values.add, onError: errors.add);

      es.clear();
      es.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(values, [2]);
      expect(errors, isEmpty);

      ss.cancel();
      es.close();
    });

    test('snapshots emits the state after each change', () async {
      final es = EventStream<int>.empty(distinct: true);
      final snapshots = <EventSnapshot<int>>[];
      final ss = es.snapshots.listen(snapshots.add);

      final error = Error();
      es.add(1);
      es.add(1);
      es.addError(error);
      es.clear();
      es.clear();
      es.add(2);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(snapshots, [
        isA<EventValue<int>>().having((s) => s.value, 'value', 1),
        isA<EventError<int>>().having((s) => s.error, 'error', same(error)),
        isA<EventEmpty<int>>(),
        isA<EventValue<int>>().having((s) => s.value, 'value', 2),
      ]);

      ss.cancel();
      es.close();
    });

    test('snapshots does not emit the current state when subscribing', () async {
      final es = EventStream(1);
      final snapshots = <EventSnapshot<int>>[];
      final ss = es.snapshots.listen(snapshots.add);

      await Future.delayed(const Duration(milliseconds: 1));
      expect(snapshots, isEmpty);

      ss.cancel();
      es.close();
    });

    test('snapshots is done when the stream is closed, and nothing is emitted after', () async {
      final es = EventStream(1);
      var done = false;
      final snapshots = <EventSnapshot<int>>[];
      es.snapshots.listen(snapshots.add, onDone: () => done = true);

      await es.close();
      es.add(2);
      es.addError(Error());
      es.clear();

      await Future.delayed(const Duration(milliseconds: 1));
      expect(done, isTrue);
      expect(snapshots, isEmpty);
      expect(es.snapshot, isA<EventValue<int>>());
    });
  });
}

String _describe(int value) => 'v$value';

int _identity(int value) => value;
