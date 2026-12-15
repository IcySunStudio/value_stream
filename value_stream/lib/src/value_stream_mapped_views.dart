part of 'value_stream.dart';

/// A [DataStreamView] returned by [DataStreamView.map].
/// It has no state of its own, only a cache of the value computed from [_source], which is invalidated when [_source] changes.
class _MappedDataStreamView<S, T> extends DataStreamView<T> {
  _MappedDataStreamView(this._source, this._convert);

  final DataStreamView<S> _source;
  final T Function(S value) _convert;

  /// Version of [_source] for which [_cachedValue] was computed.
  int? _cachedVersion;
  late T _cachedValue;

  @override
  T get value {
    final version = _source._version;
    if (_cachedVersion != version) {
      _cachedValue = _convert(_source.value);
      _cachedVersion = version;
    }
    return _cachedValue;
  }

  /// Late final, to always return the same [Stream] instance, as widgets compare them.
  @override
  late final Stream<T> stream = _source.stream.map(_convert);

  @override
  bool get isClosed => _source.isClosed;

  @override
  int get _version => _source._version;

  @override
  bool operator ==(Object other) => other is _MappedDataStreamView<S, T> && other.runtimeType == runtimeType && other._source == _source && other._convert == _convert;

  @override
  int get hashCode => Object.hash(_source, _convert);
}

/// An [EventStreamView] returned by [EventStreamView.map].
/// It has no state of its own, only a cache of the snapshot computed from [_source], which is invalidated when [_source] changes.
class _MappedEventStreamView<S, T> extends EventStreamView<T> {
  _MappedEventStreamView(this._source, this._convert);

  final EventStreamView<S> _source;
  final T Function(S value) _convert;

  /// Version of [_source] for which [_cachedSnapshot] was computed.
  int? _cachedVersion;
  late EventSnapshot<T> _cachedSnapshot;

  @override
  EventSnapshot<T> get snapshot {
    final version = _source._version;
    if (_cachedVersion != version) {
      _cachedSnapshot = _convertSnapshot(_source.snapshot);
      _cachedVersion = version;
    }
    return _cachedSnapshot;
  }

  EventSnapshot<T> _convertSnapshot(EventSnapshot<S> snapshot) {
    switch (snapshot) {
      case EventEmpty():
        return const EventEmpty();
      case EventError(:final error, :final stackTrace):
        return EventError(error, stackTrace);
      case EventValue(:final value):
        try {
          return EventValue(_convert(value));
        } catch (error, stackTrace) {
          return EventError(error, stackTrace);
        }
    }
  }

  /// Late final, to always return the same [Stream] instance, as widgets compare them.
  @override
  late final Stream<T> stream = _source.stream.map(_convert);

  @override
  late final Stream<EventSnapshot<T>> snapshots = _source.snapshots.map(_convertSnapshot);

  @override
  bool get isClosed => _source.isClosed;

  @override
  int get _version => _source._version;

  @override
  bool operator ==(Object other) => other is _MappedEventStreamView<S, T> && other.runtimeType == runtimeType && other._source == _source && other._convert == _convert;

  @override
  int get hashCode => Object.hash(_source, _convert);
}

/// A [DataStreamView] returned by [EventStreamView.asData].
/// It has no state of its own: its value is read from [_source], where [_fallback] stands for the absence of a value.
class _FallbackDataStreamView<T> extends DataStreamView<T> {
  _FallbackDataStreamView(this._source, this._fallback);

  final EventStreamView<T> _source;
  final T _fallback;

  @override
  T get value => _valueOf(_source.snapshot);

  T _valueOf(EventSnapshot<T> snapshot) => switch (snapshot) {
    EventValue(:final value) => value,
    _ => _fallback,
  };

  /// Late final, to always return the same [Stream] instance, as widgets compare them.
  /// Derived from the snapshots, which also tell when the source gets an error or is cleared.
  @override
  late final Stream<T> stream = _source.snapshots.map(_valueOf);

  @override
  bool get isClosed => _source.isClosed;

  @override
  int get _version => _source._version;

  @override
  bool operator ==(Object other) => other is _FallbackDataStreamView<T> && other.runtimeType == runtimeType && other._source == _source && other._fallback == _fallback;

  @override
  int get hashCode => Object.hash(_source, _fallback);
}

/// A [DataStreamView] returned by [DataStreamView.constant].
class _ConstantDataStreamView<T> extends DataStreamView<T> {
  const _ConstantDataStreamView(this.value);

  @override
  final T value;

  /// A single broadcast instance, as widgets compare streams. A `Stream<Never>` is a `Stream<T>` for any [T].
  static const Stream<Never> _noEvents = Stream<Never>.empty();

  @override
  Stream<T> get stream => _noEvents;

  @override
  bool get isClosed => true;

  @override
  int get _version => 0;

  @override
  bool operator ==(Object other) => other is _ConstantDataStreamView<T> && other.runtimeType == runtimeType && other.value == value;

  @override
  int get hashCode => value.hashCode;
}

/// A [DataStreamView] returned by [DataStreamView.asDistinct].
/// It has no state of its own: its value is the one of [_source], and only its events are filtered.
class _DistinctDataStreamView<T> extends DataStreamView<T> {
  _DistinctDataStreamView(this._source, this._equals);

  final DataStreamView<T> _source;
  final bool Function(T previous, T next)? _equals;

  @override
  T get value => _source.value;

  /// Late final, to always return the same [Stream] instance, as widgets compare them.
  @override
  late final Stream<T> stream = Stream<T>.multi((controller) {
    // [Stream.multi] runs this callback once for each listener, and [controller] is the output of this listener only.
    // So [previous] is the state of one listener: the others have their own.
    // Unlike `_source.stream.distinct()`, it starts from the current value of the source, so a first event equal to it is ignored too.

    // When the listener subscribes, note the current value of the source: this is what makes a first event equal to it ignored
    var previous = _source.value;

    final subscription = _source.stream.listen(
      (value) {
        // Only forward a value that differs from the previous one
        final bool isSame;
        try {
          isSame = _isSame(previous, value);
        } catch (error, stackTrace) {
          // Like Stream.distinct, emit the error of the comparison instead of letting it escape to the zone, and ignore the value
          controller.addError(error, stackTrace);
          return;
        }
        if (isSame) return;
        previous = value;
        controller.add(value);
      },
      // Errors and the end of the source are forwarded as is
      onError: controller.addError,
      onDone: controller.close,
    );

    // When this listener cancels, stop listening to the source too
    controller.onCancel = subscription.cancel;
  }, isBroadcast: true);

  bool _isSame(T previous, T next) => _equals?.call(previous, next) ?? previous == next;

  @override
  bool get isClosed => _source.isClosed;

  @override
  int get _version => _source._version;

  @override
  bool operator ==(Object other) => other is _DistinctDataStreamView<T> && other.runtimeType == runtimeType && other._source == _source && other._equals == _equals;

  @override
  int get hashCode => Object.hash(_source, _equals);
}
