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

/// Widget that builds itself based on the latest value a [EventStream].
class EventStreamBuilder<T> extends StreamBuilder<T> {
  /// Widget that builds itself based on the latest value a [EventStream].
  EventStreamBuilder({
    super.key,
    EventStream<T>? stream,
    required super.builder,
  }) : initialError = stream?.error, super(initialData: stream?.valueOrNull, stream: stream?.stream);

  /// Same as default [EventStreamBuilder] constructor, but with a [Stream] instead of a [EventStream].
  const EventStreamBuilder.fromStream({
    super.key,
    super.stream,
    super.initialData,
    this.initialError,
    required super.builder,
  });

  /// The error that will be used to create the initial snapshot.
  final Object? initialError;

  @override
  AsyncSnapshot<T> initial() {
    if (initialError != null) return AsyncSnapshot<T>.withError(ConnectionState.none, initialError!);
    return initialData == null
      ? AsyncSnapshot<T>.nothing()
      : AsyncSnapshot<T>.withData(ConnectionState.none, initialData as T);
  }
}
