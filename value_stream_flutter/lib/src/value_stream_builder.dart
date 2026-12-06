import 'dart:async';

import 'package:flutter/material.dart';
import 'package:value_stream/value_stream.dart';

/// Signature for strategies that build widgets based on provided data
typedef DataWidgetBuilder<T> = Widget Function(BuildContext context, T value);

/// Widget that builds itself based on the latest value of a [DataStreamView] (so a [DataStream], or a view returned by [DataStreamView.map]).
///
/// When the widget is rebuilt with another [stream], the builder immediately shows the value of the new one.
/// Streams are compared with `==`: a view created at each build with a tear-off (`stream.map(convert)`) is equal to the previous one,
/// and is not listened to again. A function written inline is never equal to another one, so it's listened to again at each build.
class DataStreamBuilder<T> extends StatefulWidget {
  /// Widget that builds itself based on the latest value of a [DataStreamView].
  const DataStreamBuilder({
    super.key,
    required this.stream,
    required this.builder,
  });

  /// The stream to listen to.
  final DataStreamView<T> stream;

  /// The build strategy currently used by this builder.
  /// This builder must only return a widget and should not have any side effects as it may be called multiple times.
  final DataWidgetBuilder<T> builder;

  @override
  State<DataStreamBuilder<T>> createState() => _DataStreamBuilderState<T>();
}

class _DataStreamBuilderState<T> extends _StreamViewState<DataStreamBuilder<T>> {
  @override
  ValueStreamView<T> get view => widget.stream;

  @override
  Stream<T> get events => widget.stream.stream;

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.stream.value);
}

/// Signature for strategies that build widgets based on the state of an [EventStreamView]
typedef EventWidgetBuilder<T> = Widget Function(BuildContext context, EventSnapshot<T> snapshot);

/// Widget that builds itself based on the state of an [EventStreamView] (so an [EventStream], or a view returned by [EventStreamView.map]):
/// empty, a value (which may be null if [T] is nullable) or an error.
///
/// When the widget is rebuilt with another [stream], the builder immediately shows the state of the new one.
/// Streams are compared with `==`: a view created at each build with a tear-off (`stream.map(convert)`) is equal to the previous one,
/// and is not listened to again. A function written inline is never equal to another one, so it's listened to again at each build.
///
/// When the stream is closed, the builder keeps the last state.
class EventStreamBuilder<T> extends StatefulWidget {
  /// Widget that builds itself based on the state of an [EventStreamView].
  const EventStreamBuilder({
    super.key,
    required this.stream,
    required this.builder,
  });

  /// The stream to listen to.
  final EventStreamView<T> stream;

  /// The build strategy currently used by this builder.
  /// This builder must only return a widget and should not have any side effects as it may be called multiple times.
  final EventWidgetBuilder<T> builder;

  @override
  State<EventStreamBuilder<T>> createState() => _EventStreamBuilderState<T>();
}

class _EventStreamBuilderState<T> extends _StreamViewState<EventStreamBuilder<T>> {
  @override
  ValueStreamView<T> get view => widget.stream;

  @override
  Stream<EventSnapshot<T>> get events => widget.stream.snapshots;

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.stream.snapshot);
}

/// State of a widget that displays a [ValueStreamView] and rebuilds each time its state changes.
///
/// What to display is read from the [view] at each build, so it is always up to date: events are only used to know when to rebuild.
/// The [view] is listened to again when it changes (compared with `==`).
abstract class _StreamViewState<W extends StatefulWidget> extends State<W> {
  /// The view displayed by [widget].
  ValueStreamView<Object?> get view;

  /// The events of [view] that mean that its state may have changed.
  Stream<Object?> get events;

  late ValueStreamView<Object?> _listenedView;
  StreamSubscription<Object?>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(W oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (view != _listenedView) {
      _unsubscribe();
      _subscribe();
    }
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  void _subscribe() {
    _listenedView = view;
    _subscription = events.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribe() {
    _subscription?.cancel();
    _subscription = null;
  }
}
