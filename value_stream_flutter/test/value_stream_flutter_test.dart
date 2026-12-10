import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:value_stream_flutter/value_stream_flutter.dart';

void main() {
  group('DataStreamBuilder', () {
    Widget app(DataStreamView<int> stream) => MaterialApp(
      home: DataStreamBuilder<int>(
        stream: stream,
        builder: (context, value) => Text('$value'),
      ),
    );

    testWidgets('Widget is rebuilt with new stream value when it is updated', (WidgetTester tester) async {
      final vs = DataStream(1);

      await tester.pumpWidget(app(vs));
      expect(find.text('1'), findsOneWidget);

      vs.add(2);
      await tester.pump();
      expect(find.text('2'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget shows the value of the new stream when it is rebuilt with another one', (WidgetTester tester) async {
      final a = _SpyDataStream(1);
      final b = _SpyDataStream(10);

      await tester.pumpWidget(app(a));
      expect(find.text('1'), findsOneWidget);

      // Value of the new stream is displayed right away, without waiting for it to emit
      await tester.pumpWidget(app(b));
      expect(find.text('10'), findsOneWidget);
      expect(a.activeListeners, 0);
      expect(b.activeListeners, 1);

      // The old stream is ignored, the new one is followed
      a.add(2);
      b.add(11);
      await tester.pumpAndSettle();   // After the widget has been rebuilt, the event is delivered after the frame of the first pump
      expect(find.text('11'), findsOneWidget);

      a.close();
      b.close();
    });

    testWidgets('Widget follows a mapped view', (WidgetTester tester) async {
      final vs = DataStream(1);

      await tester.pumpWidget(app(vs.map((value) => value * 10)));
      expect(find.text('10'), findsOneWidget);

      vs.add(2);
      await tester.pump();
      expect(find.text('20'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget keeps the last value when the stream is closed', (WidgetTester tester) async {
      final vs = DataStream(1);

      await tester.pumpWidget(app(vs));
      vs.add(2);
      await tester.pump();

      await vs.close();
      await tester.pump();
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('Widget does not fail when the stream emits after it is disposed', (WidgetTester tester) async {
      final vs = _SpyDataStream(1);

      await tester.pumpWidget(app(vs));
      expect(vs.activeListeners, 1);

      await tester.pumpWidget(const SizedBox());
      expect(vs.activeListeners, 0);

      vs.add(2);
      await tester.pump();
      expect(tester.takeException(), isNull);

      vs.close();
    });

    testWidgets('Widget does not listen again when rebuilt with an equal view', (WidgetTester tester) async {
      final vs = _SpyDataStream(1);

      await tester.pumpWidget(app(vs.map(_triple)));
      expect(find.text('3'), findsOneWidget);

      // A new view instance, but equal to the previous one (same source, same function)
      await tester.pumpWidget(app(vs.map(_triple)));
      expect(vs.totalListens, 1);

      vs.add(2);
      await tester.pumpAndSettle();
      expect(find.text('6'), findsOneWidget);

      vs.close();
    });
  });

  group('EventStreamBuilder', () {
    // pumpAndSettle rather than pump after an event: when it follows another pump, the event can be delivered after its frame (same with Flutter's StreamBuilder).
    Widget app<T>(EventStreamView<T> stream, {void Function(EventSnapshot<T> snapshot)? onBuild}) => MaterialApp(
      home: EventStreamBuilder<T>(
        stream: stream,
        builder: (context, snapshot) {
          onBuild?.call(snapshot);
          return Text(_describe(snapshot));
        },
      ),
    );

    testWidgets('Widget shows an empty stream', (WidgetTester tester) async {
      final vs = EventStream<int>.empty();

      await tester.pumpWidget(app(vs));
      expect(find.text('empty'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget shows the value a stream already has', (WidgetTester tester) async {
      final vs = EventStream(1);

      await tester.pumpWidget(app(vs));
      expect(find.text('value: 1'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget tells a null value from an empty stream', (WidgetTester tester) async {
      final vs = EventStream<int?>(null);

      await tester.pumpWidget(app(vs));
      expect(find.text('value: null'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget shows the error a stream already has, with its stack trace', (WidgetTester tester) async {
      final stackTrace = StackTrace.current;
      final vs = EventStream<int>.empty()..addError('boom', stackTrace);
      EventSnapshot<int>? snapshot;

      await tester.pumpWidget(app(vs, onBuild: (s) => snapshot = s));
      expect(find.text('error: boom'), findsOneWidget);
      expect((snapshot! as EventError<int>).stackTrace, stackTrace);

      vs.close();
    });

    testWidgets('Widget is rebuilt each time the state of the stream changes', (WidgetTester tester) async {
      final vs = EventStream<int>.empty();

      await tester.pumpWidget(app(vs));
      expect(find.text('empty'), findsOneWidget);

      vs.add(1);
      await tester.pumpAndSettle();
      expect(find.text('value: 1'), findsOneWidget);

      vs.add(2);
      await tester.pumpAndSettle();
      expect(find.text('value: 2'), findsOneWidget);

      vs.addError('boom');
      await tester.pumpAndSettle();
      expect(find.text('error: boom'), findsOneWidget);

      vs.clear();
      await tester.pumpAndSettle();
      expect(find.text('empty'), findsOneWidget);

      vs.add(3);
      await tester.pumpAndSettle();
      expect(find.text('value: 3'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget shows the state of the new stream when it is rebuilt with another one', (WidgetTester tester) async {
      final a = _SpyEventStream(1);
      final b = _SpyEventStream<int>.empty();

      await tester.pumpWidget(app(a));
      expect(find.text('value: 1'), findsOneWidget);

      // State of the new stream is displayed right away, without waiting for it to emit
      await tester.pumpWidget(app(b));
      expect(find.text('empty'), findsOneWidget);
      expect(a.activeListeners, 0);
      expect(b.activeListeners, 1);

      // The old stream is ignored, the new one is followed
      a.add(2);
      b.add(11);
      await tester.pumpAndSettle();
      expect(find.text('value: 11'), findsOneWidget);

      a.close();
      b.close();
    });

    testWidgets('Widget follows a mapped view', (WidgetTester tester) async {
      final vs = EventStream(1);

      await tester.pumpWidget(app(vs.map((value) => value * 10)));
      expect(find.text('value: 10'), findsOneWidget);

      vs.add(2);
      await tester.pumpAndSettle();
      expect(find.text('value: 20'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget shows an error when the conversion of a mapped view throws', (WidgetTester tester) async {
      int convert(int value) => value == 2 ? throw StateError('bad') : value;
      final vs = EventStream(2);
      EventSnapshot<int>? snapshot;

      // Already the case on the first build
      await tester.pumpWidget(app(vs.map(convert), onBuild: (s) => snapshot = s));
      expect(find.text('error: Bad state: bad'), findsOneWidget);
      expect((snapshot! as EventError<int>).stackTrace, isNotNull);

      // And when it is the next event
      vs.add(1);
      await tester.pumpAndSettle();
      expect(find.text('value: 1'), findsOneWidget);

      vs.add(2);
      await tester.pumpAndSettle();
      expect(find.text('error: Bad state: bad'), findsOneWidget);

      vs.close();
    });

    testWidgets('Widget keeps the last state when the stream is closed', (WidgetTester tester) async {
      final vs = EventStream(1);

      await tester.pumpWidget(app(vs));
      vs.add(2);
      await tester.pumpAndSettle();

      await vs.close();
      await tester.pumpAndSettle();
      expect(find.text('value: 2'), findsOneWidget);
    });

    testWidgets('Widget does not fail when the stream emits after it is disposed', (WidgetTester tester) async {
      final vs = _SpyEventStream(1);

      await tester.pumpWidget(app(vs));
      expect(vs.activeListeners, 1);

      await tester.pumpWidget(const SizedBox());
      expect(vs.activeListeners, 0);

      vs.add(2);
      vs.clear();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      vs.close();
    });

    testWidgets('Widget does not listen again when rebuilt with an equal view', (WidgetTester tester) async {
      final vs = _SpyEventStream(1);

      await tester.pumpWidget(app(vs.map(_triple)));
      expect(find.text('value: 3'), findsOneWidget);

      // A new view instance, but equal to the previous one (same source, same function)
      await tester.pumpWidget(app(vs.map(_triple)));
      expect(vs.totalListens, 1);

      vs.add(2);
      await tester.pumpAndSettle();
      expect(find.text('value: 6'), findsOneWidget);

      vs.close();
    });
  });
}

int _triple(int value) => value * 3;

String _describe<T>(EventSnapshot<T> snapshot) => switch (snapshot) {
  EventEmpty() => 'empty',
  EventValue(:final value) => 'value: $value',
  EventError(:final error) => 'error: $error',
};

/// A [DataStream] that counts the subscriptions to its [stream].
/// Meant to have a single listener at a time, as it only tracks the first and the last one.
class _SpyDataStream<T> extends DataStream<T> {
  _SpyDataStream(super.initialValue);

  _StreamSpy<T>? _spy;

  /// Number of times [stream] has been listened to.
  int get totalListens => _spy?.totalListens ?? 0;

  /// Number of currently active subscriptions to [stream].
  int get activeListeners => _spy?.activeListeners ?? 0;

  @override
  Stream<T> get stream => (_spy ??= _StreamSpy(super.stream)).stream;
}

/// An [EventStream] that counts the subscriptions to its [snapshots].
/// Meant to have a single listener at a time, as it only tracks the first and the last one.
class _SpyEventStream<T> extends EventStream<T> {
  _SpyEventStream(super.initialValue);

  _SpyEventStream.empty() : super.empty();

  _StreamSpy<EventSnapshot<T>>? _spy;

  /// Number of times [snapshots] has been listened to.
  int get totalListens => _spy?.totalListens ?? 0;

  /// Number of currently active subscriptions to [snapshots].
  int get activeListeners => _spy?.activeListeners ?? 0;

  @override
  Stream<EventSnapshot<T>> get snapshots => (_spy ??= _StreamSpy(super.snapshots)).stream;
}

/// Forwards a broadcast [_source] stream, counting the subscriptions to it.
class _StreamSpy<T> {
  _StreamSpy(this._source) {
    _controller = StreamController<T>.broadcast(onListen: _onListen, onCancel: _onCancel);
  }

  final Stream<T> _source;
  late final StreamController<T> _controller;
  StreamSubscription<T>? _subscription;

  Stream<T> get stream => _controller.stream;

  int totalListens = 0;
  int activeListeners = 0;

  void _onListen() {
    totalListens++;
    activeListeners++;
    _subscription = _source.listen(_controller.add);
  }

  void _onCancel() {
    activeListeners--;
    _subscription?.cancel();
    _subscription = null;
  }
}
