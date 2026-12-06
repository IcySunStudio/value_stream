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

class _DataStreamBuilderState<T> extends State<DataStreamBuilder<T>> {
  StreamSubscription<T>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(DataStreamBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stream != widget.stream) {
      _unsubscribe();
      _subscribe();
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.stream.value);

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  /// The value is read at each build, so it is always up to date: events are only used to know when to rebuild.
  void _subscribe() {
    _subscription = widget.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribe() {
    _subscription?.cancel();
    _subscription = null;
  }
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

class _EventStreamBuilderState<T> extends State<EventStreamBuilder<T>> {
  StreamSubscription<EventSnapshot<T>>? _subscription;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(EventStreamBuilder<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stream != widget.stream) {
      _unsubscribe();
      _subscribe();
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.stream.snapshot);

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  /// The snapshot is read at each build, so it is always up to date: events are only used to know when to rebuild.
  void _subscribe() {
    _subscription = widget.stream.snapshots.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribe() {
    _subscription?.cancel();
    _subscription = null;
  }
}
