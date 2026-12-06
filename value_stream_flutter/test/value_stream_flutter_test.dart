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
    /// Because [EventStreamBuilder] is based on [StreamBuilder], deep testing is not needed
    testWidgets('Widget is rebuilt with new stream value when it is updated', (WidgetTester tester) async {
      final vs = EventStream(1);

      await tester.pumpWidget(MaterialApp(
        home: EventStreamBuilder<int>(
          stream: vs,
          builder: (context, snapshot) => Text('${snapshot.data}'),
        ),
      ));
      expect(find.text('1'), findsOneWidget);

      vs.add(2);
      await tester.pump();
      expect(find.text('2'), findsOneWidget);

      vs.close();
    });
  });
}

int _triple(int value) => value * 3;

/// A [DataStream] that counts the subscriptions to its [stream].
/// Meant to have a single listener at a time, as it only tracks the first and the last one.
class _SpyDataStream<T> extends DataStream<T> {
  _SpyDataStream(super.initialValue);

  /// Number of times [stream] has been listened to.
  int totalListens = 0;

  /// Number of currently active subscriptions to [stream].
  int activeListeners = 0;

  StreamController<T>? _spy;
  StreamSubscription<T>? _source;

  @override
  Stream<T> get stream => (_spy ??= StreamController<T>.broadcast(onListen: _onListen, onCancel: _onCancel)).stream;

  void _onListen() {
    totalListens++;
    activeListeners++;
    _source = super.stream.listen(_spy!.add);
  }

  void _onCancel() {
    activeListeners--;
    _source?.cancel();
    _source = null;
  }
}
