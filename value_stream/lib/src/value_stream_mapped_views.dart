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
