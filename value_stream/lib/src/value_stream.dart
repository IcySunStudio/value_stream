import 'dart:async';

part 'value_stream_mapped_views.dart';

/// Whether the specified type is nullable.
bool isNullable<T>() => null is T;

/// Abstract read-only base class for a broadcast [Stream] with access to the latest emitted value.
sealed class ValueStreamView<T> {
  const ValueStreamView();

  /// The underlying broadcast [Stream].
  /// Use it for any operator that this package does not provide, e.g. `isOnline.stream.where((isOnline) => isOnline)`.
  /// Unlike a view, the [Stream] you get has no current value.
  Stream<T> get stream;

  /// Latest emitted value, or null if no value is available.
  T? get valueOrNull;

  /// Whether a value is currently available.
  /// Distinguishes "no value yet" from "current value is null".
  bool get hasValue;

  /// Changes each time the state of the stream changes. Allows views to cache what they compute from it.
  int get _version;

  /// Adds a subscription to this stream.
  ///
  /// Returns a [StreamSubscription] which handles events from this stream using the provided [onData] and [onDone] handlers.
  /// The handlers can be changed on the subscription, but they start out as the provided functions.
  StreamSubscription<T> listen(void Function(T data)? onData, {void Function()? onDone}) => stream.listen(onData, onDone: onDone);

  /// The first element of this stream.
  /// Returns last emitted value if available, or waits for the first element to come.
  /// May throw, if first value is an error.
  Future<T> get first => hasValue ? Future.value(valueOrNull) : stream.first;

  /// Waits for the next element emitted by this stream, and returns it.
  /// If the stream emits an error, it will be propagated to the returned future.
  /// If the stream is closed before any data is emitted, it will throw a [StateError].
  Future<T> get next {
    final completer = Completer<T>();
    StreamSubscription? subscription;
    subscription = stream.listen((data) {
      subscription?.cancel();
      completer.complete(data);
    }, onError: (e, s) {
      subscription?.cancel();
      completer.completeError(e, s);
    }, onDone: () {
      subscription?.cancel();
      completer.completeError(StateError('Stream closed before any data was emitted'));
    });
    return completer.future;
  }

  /// Whether the stream is closed for adding more events.
  bool get isClosed;
}

/// Write side of a [ValueStreamView]: adds the ability to push values to the stream.
mixin ValueStream<T> on ValueStreamView<T> implements Sink<T> {
  final _controller = StreamController<T>.broadcast();

  StreamSubscription<T>? _fromStreamSubscription;

  @override
  int _version = 0;

  /// Whether a value equal (==) to the current one is ignored by [add].
  /// Note that adding the same instance again after mutating it is ignored too.
  bool get distinct;

  /// Push [data] to the stream.
  /// Ignored if the stream is closed.
  /// Ignored if [distinct] is true and [data] == [valueOrNull].
  /// Return true if [data] was added.
  @override
  bool add(T data) {
    if (_controller.isClosed) return false;
    if (distinct && hasValue && data == valueOrNull) return false;

    _setValue(data);
    _version++;
    _controller.add(data);
    return true;
  }

  /// Set value
  void _setValue(T data);

  @override
  Stream<T> get stream => _controller.stream;

  @override
  bool get isClosed => _controller.isClosed;

  /// Close the stream. After that, calls to [add] are ignored.
  /// Completes once the source subscription of the `fromStream` constructors is cancelled, and fails if that cancellation fails.
  @override
  Future<void> close() async {
    final subscription = _fromStreamSubscription;
    _fromStreamSubscription = null;
    final closed = _controller.close();
    await subscription?.cancel();
    await closed;
  }
}

/// A read-only broadcast [Stream] with access to the latest emitted value.
/// Does explicitly NOT handle errors to provide a direct and simple access to the [value].
sealed class DataStreamView<T> extends ValueStreamView<T> {
  const DataStreamView();

  /// Creates a view whose [value] never changes, as a stream that is already closed.
  /// Handy to give a fixed value where a [DataStreamView] is expected, e.g. as the default value of a parameter, or in tests.
  ///
  /// [stream] never emits and is done as soon as it is listened to, so [next] fails right away instead of waiting forever.
  const factory DataStreamView.constant(T value) = _ConstantDataStreamView<T>;

  /// Latest emitted value.
  T get value;

  @override
  T get valueOrNull => value;

  @override
  bool get hasValue => true;

  @override
  Future<T> get first => Future.value(value);

  /// Returns a view of this stream with each value transformed by [convert].
  ///
  /// The returned view has no state of its own: [DataStreamView.value] is always computed from the current value of this stream
  /// (and cached until it changes), and the stream subscribes to this stream only while it has listeners.
  /// It is closed when this stream is closed.
  ///
  /// [convert] must be pure and cheap, as it may be called several times for the same value (once per listener and per event, and when [value] is read).
  /// It should not throw, as this stream does not handle errors: use [EventStreamView.map] if the conversion can fail.
  DataStreamView<R> map<R>(R Function(T value) convert) => _MappedDataStreamView<T, R>(this, convert);

  /// Returns a view of this stream that does not emit a value equal to the previous one: [equals], or `==` if omitted.
  /// Handy to listen to a part of a value only, and to not rebuild a widget when the rest changes.
  ///
  /// ```dart
  /// final seconds = player.position.map((position) => position.inSeconds).asDistinct();
  /// seconds.value; // Always available
  /// DataStreamBuilder(stream: seconds, builder: (context, seconds) => Text('$seconds s')); // Builds once per second
  /// ```
  ///
  /// This is the read side of the `distinct` option of the stream constructors, which ignores equal values when adding them:
  /// use it when you don't own the stream.
  /// Unlike `stream.map(…).distinct()` on a plain [Stream], the result is still a view: it has a [value], can be given to a builder, chained, etc.
  /// It also ignores the first event if it equals the value read before listening: the previous value is the current value of this stream
  /// when a listener subscribes, and each listener has its own.
  ///
  /// The returned view has no state of its own, and is closed when this stream is closed.
  /// Only the events are filtered: [DataStreamView.value] is always the current value of this stream, even if [equals] considers it equal to the previous one.
  /// [equals] should not throw, as this stream does not handle errors. If it does, the exception is emitted as an error by the returned stream, like [Stream.distinct] does, and the value is ignored.
  ///
  /// Like [map], pass a tear-off or a static function rather than a function written inline, so that views are equal when they are created again at each build.
  DataStreamView<T> asDistinct([bool Function(T previous, T next)? equals]) => _DistinctDataStreamView<T>(this, equals);
}

/// A broadcast [Stream] with access to the latest emitted value.
/// Does explicitly NOT handle errors to provide a direct and simple access to the [value].
class DataStream<T> extends DataStreamView<T> with ValueStream<T> {
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  DataStream(T initialValue, {this.distinct = false}) {
    _setValue(initialValue);
  }

  /// Creates a [DataStream] from a [Stream].
  /// Data emitted by [stream] will also be emitted by this [DataStream].
  /// Values can also be emitted 'manually' to this [DataStream] using regular methods.
  /// This [DataStream] will NOT be closed if [stream] is done: only the internal subscription will be cancelled when this [DataStream] is closed.
  /// If [onError] is provided, it will be called when an error is emitted by [stream]. Otherwise error events will be ignored.
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  DataStream.fromStream(Stream<T> stream, T initialValue, {Function? onError, this.distinct = false}) {
    _setValue(initialValue);
    _fromStreamSubscription = stream.listen(add, onError: onError ?? (e) {});
  }

  @override
  final bool distinct;

  late T _latestValue;

  @override
  void _setValue(T data) => _latestValue = data;

  @override
  T get value => _latestValue;

  /// Pushes [value] to the stream, like [add]: ignored if the stream is closed, or if [distinct] is true and [value] == the current one.
  /// Beware that when ignored, [value] keeps returning the current value.
  ///
  /// Handy with compound assignments: `counter.value++`, `enabled.value = !enabled.value`.
  set value(T value) => add(value);

  /// Pushes the value returned by [compute] from the current value, like [add].
  /// Returns true if the new value was added. [compute] is not called if the stream is closed.
  ///
  /// ```dart
  /// counter.update((value) => value * 2);
  /// filters.update((filters) => filters.copyWith(search: search));
  /// ```
  ///
  /// Mutating the current value in place and returning it is ignored if [distinct] is true, as it is equal to itself: use [notify] instead.
  bool update(T Function(T value) compute) {
    if (isClosed) return false;
    return add(compute(value));
  }

  /// Emits the current value again, even if [distinct] is true.
  /// Ignored if the stream is closed. Returns true if the value was emitted.
  ///
  /// Use it after mutating the current value in place (`list.value.add(item); list.notify();`): listeners are told, and views
  /// returned by [map] compute their value again. [add] can't do it when [distinct] is true, as the value is equal to itself.
  bool notify() {
    if (_controller.isClosed) return false;

    _version++;
    _controller.add(value);
    return true;
  }

  /// This stream as a read-only [DataStreamView].
  /// Useful to expose a stream without letting consumers write to it, with the right type inferred.
  DataStreamView<T> get asView => this;
}

/// A read-only broadcast [Stream] with access to the latest emitted value, with error handling.
sealed class EventStreamView<T> extends ValueStreamView<T> {
  /// Current state of the stream: empty, a value or an error.
  EventSnapshot<T> get snapshot;

  /// Emits the new [snapshot] each time the state of the stream changes.
  ///
  /// While [stream] tells what happens (values and errors), [snapshots] tells where the stream stands:
  /// it also notifies when the stream is cleared (see [EventStream.clear]), which [stream] cannot do.
  /// The current state is not emitted when subscribing: read [snapshot] first, then listen.
  Stream<EventSnapshot<T>> get snapshots;

  /// May be null if no value has been emitted yet, or if last emitted value is an error
  @override
  T? get valueOrNull => switch (snapshot) {
    EventValue(:final value) => value,
    _ => null,
  };

  @override
  bool get hasValue => snapshot is EventValue<T>;

  /// Latest emitted error, or null if last emitted value is not an error.
  Object? get error => switch (snapshot) {
    EventError(:final error) => error,
    _ => null,
  };

  /// Whether last emitted value is an error.
  /// In which case [error] is not null.
  bool get hasError => snapshot is EventError<T>;

  /// Adds a subscription to this stream.
  ///
  /// Returns a [StreamSubscription] which handles events from this stream using the provided [onData], [onError] and [onDone] handlers.
  /// The handlers can be changed on the subscription, but they start out as the provided functions.
  @override
  StreamSubscription<T> listen(void Function(T data)? onData, {Function? onError, void Function()? onDone}) => stream.listen(onData, onError: onError, onDone: onDone);

  /// Returns a view of this stream with each value transformed by [convert]. Errors are forwarded as is.
  ///
  /// The returned view has no state of its own: it is always computed from the current state of this stream
  /// (and cached until it changes), and the stream subscribes to this stream only while it has listeners.
  /// It is closed when this stream is closed.
  ///
  /// [convert] must be pure and cheap, as it may be called several times for the same value (once per listener and per event, and when the state is read).
  /// If [convert] throws, the exception is emitted as an error by the returned view (see [error]).
  EventStreamView<R> map<R>(R Function(T value) convert) => _MappedEventStreamView<T, R>(this, convert);

  /// Returns a [DataStreamView] of this stream, where [fallback] stands for the absence of a value: when this stream is empty or in error.
  /// Errors are not forwarded, as a [DataStreamView] has none.
  ///
  /// Like [map], the returned view has no state of its own: [DataStreamView.value] is always computed from the current state of this stream,
  /// and the stream subscribes to [snapshots] only while it has listeners. It emits [fallback] when this stream gets an error or is cleared
  /// (see [EventStream.clear]). It is closed when this stream is closed.
  ///
  /// ```dart
  /// final user = EventStream<User?>.empty();
  /// final DataStreamView<User?> currentUser = user.asData(fallback: null);
  /// ```
  ///
  /// [fallback] has the type of this stream. To use null with a non-nullable stream, see [asDataOrNull].
  /// For another supertype, convert the stream first with [map]: `stream.map<num>((value) => value).asData(fallback: 0.5)`.
  DataStreamView<T> asData({required T fallback}) => _FallbackDataStreamView<T>(this, fallback);

  /// Returns a [DataStreamView] of this stream where null stands for the absence of a value: when this stream is empty or in error.
  /// It is [asData] with a null fallback, for a stream of a non-nullable type.
  ///
  /// ```dart
  /// final user = EventStream<User>.empty();
  /// final DataStreamView<User?> currentUser = user.asDataOrNull();
  /// ```
  DataStreamView<T?> asDataOrNull() => _FallbackDataStreamView<T?>(this, null);
}

/// A broadcast [Stream] with access to the latest emitted value, with error handling.
class EventStream<T> extends EventStreamView<T> with ValueStream<T> {
  /// Creates an [EventStream] that already has a value, even if [initialValue] is null (for a nullable [T]).
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  EventStream(T initialValue, {this.distinct = false}) {
    _setValue(initialValue);
  }

  /// Creates an [EventStream] with no value, until the first value or error is emitted.
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  EventStream.empty({this.distinct = false});

  /// Creates an [EventStream] from a value that may not be available: the stream has no value if [value] is null.
  /// Handy to start from a cache for instance: the data is available right away if already known, otherwise a loader can be displayed.
  ///
  /// Only for a non-nullable [T]: with a nullable type, a null [value] can't be told apart from a real null value.
  /// Use [EventStream.new] or [EventStream.empty] instead.
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  EventStream.orEmpty(T? value, {this.distinct = false})
      : assert(!isNullable<T>(), 'EventStream.orEmpty is meant for a non-nullable type: use EventStream(value) or EventStream.empty() instead.') {
    if (value != null) _setValue(value);
  }

  /// Creates a [EventStream] from a [Stream].
  /// Data emitted by [stream] will also be emitted by this [EventStream].
  /// Values can also be emitted 'manually' to this [EventStream] using regular methods.
  /// This [EventStream] will NOT be closed if [stream] is done: only the internal subscription will be cancelled when this [EventStream] is closed.
  /// The stream has no value until [stream] emits, unless [initialValue] is provided (even if null, for a nullable [T]).
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  factory EventStream.fromStream(Stream<T> stream, {T? initialValue, bool distinct}) = EventStream<T>._fromStream;

  /// Target of the [EventStream.fromStream] factory.
  /// An omitted [initialValue] (empty stream) must be told apart from an explicit null (null value, for a nullable [T]),
  /// which a `T?` parameter cannot do. So here it defaults to the private [_unset] marker, and is typed [Object?].
  /// The factory keeps the precise `T?` type in the public signature. [distinct] is nullable because the factory
  /// declares no default value: it is up to this constructor to apply the default.
  EventStream._fromStream(Stream<T> stream, {Object? initialValue = _unset, bool? distinct}) : distinct = distinct ?? false {
    if (!identical(initialValue, _unset) && (initialValue != null || isNullable<T>())) {
      _setValue(initialValue as T);
    }
    _fromStreamSubscription = stream.listen(add, onError: addError);
  }

  @override
  final bool distinct;

  EventSnapshot<T> _snapshot = const EventEmpty();

  final _snapshotsController = StreamController<EventSnapshot<T>>.broadcast();

  @override
  EventSnapshot<T> get snapshot => _snapshot;

  @override
  Stream<EventSnapshot<T>> get snapshots => _snapshotsController.stream;

  @override
  void _setValue(T data) => _snapshot = EventValue(data);

  @override
  bool add(T data) {
    final added = super.add(data);
    if (added) _snapshotsController.add(_snapshot);
    return added;
  }

  /// Sends or enqueues an error event.
  /// Ignored if the stream is closed.
  void addError(Object error, [StackTrace? stackTrace]) {
    if (_controller.isClosed) return;

    _snapshot = EventError(error, stackTrace);
    _version++;
    _controller.addError(error, stackTrace);
    _snapshotsController.add(_snapshot);
  }

  /// Resets the stream to its empty state: no value and no error, as just after [EventStream.empty].
  /// Ignored if the stream is closed or already empty.
  ///
  /// [stream] does not emit anything for it: listen to [snapshots] to be notified.
  void clear() {
    if (_controller.isClosed || _snapshot is EventEmpty) return;

    _snapshot = const EventEmpty();
    _version++;
    _snapshotsController.add(_snapshot);
  }

  @override
  Future<void> close() async {
    await Future.wait([super.close(), _snapshotsController.close()]);
  }

  /// This stream as a read-only [EventStreamView].
  /// Useful to expose a stream without letting consumers write to it, with the right type inferred.
  EventStreamView<T> get asView => this;
}

/// State of an [EventStreamView]: either [EventEmpty], an [EventValue] or an [EventError].
sealed class EventSnapshot<T> {
  const EventSnapshot();
}

/// No value and no error yet (or anymore).
final class EventEmpty<T> extends EventSnapshot<T> {
  const EventEmpty();

  @override
  String toString() => 'EventEmpty()';
}

/// A value is available. It may be null if [T] is nullable.
final class EventValue<T> extends EventSnapshot<T> {
  const EventValue(this.value);

  final T value;

  @override
  String toString() => 'EventValue($value)';
}

/// The last event is an error.
final class EventError<T> extends EventSnapshot<T> {
  const EventError(this.error, [this.stackTrace]);

  final Object error;
  final StackTrace? stackTrace;

  /// Does not include the [stackTrace], which is too long for a log or a failure message.
  @override
  String toString() => 'EventError($error)';
}

/// Marks an omitted argument, to distinguish it from an explicit null.
const _unset = _Unset();

class _Unset {
  const _Unset();
}
