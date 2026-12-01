import 'dart:async';

/// Whether the specified type is nullable.
bool isNullable<T>() => null is T;

/// Abstract base class for a broadcast [Stream] with access to the latest emitted value.
abstract class ValueStream<T> implements Sink<T> {
  ValueStream({this.distinct = false});

  final _controller = StreamController<T>.broadcast();

  /// Whether a value equal (==) to the current one is ignored by [add].
  /// Note that adding the same instance again after mutating it is ignored too.
  final bool distinct;

  /// Push [data] to the stream.
  /// Ignored if the stream is closed.
  /// Ignored if [distinct] is true and [data] == [valueOrNull].
  /// Return true if [data] was added.
  @override
  bool add(T data) {
    if (_controller.isClosed) return false;
    if (distinct && hasValue && data == valueOrNull) return false;

    _setValue(data);
    _controller.add(data);
    return true;
  }

  /// Set value
  void _setValue(T data);

  /// Latest emitted value, or null if no value is available.
  T? get valueOrNull;

  /// Whether a value is currently available.
  /// Distinguishes "no value yet" from "current value is null".
  bool get hasValue;

  /// Adds a subscription to this stream.
  ///
  /// Returns a [StreamSubscription] which handles events from this stream using the provided [onData] and [onDone] handlers.
  /// The handlers can be changed on the subscription, but they start out as the provided functions.
  StreamSubscription<T> listen(void Function(T data)? onData, {void Function()? onDone});

  /// The underlying broadcast [Stream].
  Stream<T> get stream => _controller.stream;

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
  bool get isClosed => _controller.isClosed;

  /// Close the stream. After that, calls to [add] are no longer allowed.
  @override
  Future<void> close() => _controller.close();
}

/// A broadcast [Stream] with access to the latest emitted value.
/// Does explicitly NOT handle errors to provide a direct and simple access to the [value].
class DataStream<T> extends ValueStream<T> {
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  DataStream(T initialValue, {super.distinct}) {
    _setValue(initialValue);
  }

  /// Creates a [DataStream] from a [Stream].
  /// Data emitted by [stream] will also be emitted by this [DataStream].
  /// Values can also be emitted 'manually' to this [DataStream] using regular methods.
  /// This [DataStream] will NOT be closed if [stream] is done: only the internal subscription will be cancelled when this [DataStream] is closed.
  /// If [onError] is provided, it will be called when an error is emitted by [stream]. Otherwise error events will be ignored.
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  DataStream.fromStream(Stream<T> stream, T initialValue, {Function? onError, super.distinct}) {
    _setValue(initialValue);
    _fromStreamSubscription = stream.listen(add, onError: onError ?? (e) {});
  }

  StreamSubscription<T>? _fromStreamSubscription;

  late T _latestValue;

  @override
  void _setValue(T data) => _latestValue = data;

  @override
  T get valueOrNull => _latestValue;

  @override
  bool get hasValue => true;

  @override
  Future<T> get first => Future.value(_latestValue);

  /// Latest emitted value.
  T get value => _latestValue;

  @override
  StreamSubscription<T> listen(void Function(T data)? onData, {void Function()? onDone}) => _controller.stream.listen(onData, onDone: onDone);

  @override
  Future<void> close() {
    _fromStreamSubscription?.cancel();
    _fromStreamSubscription = null;
    return super.close();
  }
}

/// A broadcast [Stream] with access to the latest emitted value, with error handling.
class EventStream<T> extends ValueStream<T> {
  /// Creates an [EventStream] that already has a value, even if [initialValue] is null (for a nullable [T]).
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  EventStream(T initialValue, {super.distinct}) {
    _setValue(initialValue);
  }

  /// Creates an [EventStream] with no value, until the first value or error is emitted.
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  EventStream.empty({super.distinct});

  /// Creates a [EventStream] from a [Stream].
  /// Data emitted by [stream] will also be emitted by this [EventStream].
  /// Values can also be emitted 'manually' to this [EventStream] using regular methods.
  /// This [EventStream] will NOT be closed if [stream] is done: only the internal subscription will be cancelled when this [EventStream] is closed.
  /// The stream has no value until [stream] emits, unless [initialValue] is provided (even if null, for a nullable [T]).
  /// If [distinct] is true, values equal (==) to the current one are ignored.
  factory EventStream.fromStream(Stream<T> stream, {T? initialValue, bool distinct}) = EventStream<T>._fromStream;

  EventStream._fromStream(Stream<T> stream, {Object? initialValue = _unset, bool? distinct}) : super(distinct: distinct ?? false) {
    if (!identical(initialValue, _unset) && (initialValue != null || isNullable<T>())) {
      _setValue(initialValue as T);
    }
    _fromStreamSubscription = stream.listen(add, onError: addError);
  }

  StreamSubscription<T>? _fromStreamSubscription;

  EventSnapshot<T> _latestSnapshot = const EventSnapshot.nothing();

  @override
  void _setValue(T data) => _latestSnapshot = EventSnapshot.withData(data);

  /// May be null if no value has been emitted yet, or if last emitted value is an error
  @override
  T? get valueOrNull => _latestSnapshot.value;

  @override
  bool get hasValue => _latestSnapshot.hasValue;

  /// Latest emitted error, or null if last emitted value is not an error.
  Object? get error => _latestSnapshot.error;

  /// Whether last emitted value is an error.
  /// In which case [error] is not null.
  bool get hasError => _latestSnapshot.hasError;

  /// Sends or enqueues an error event.
  /// Ignored if the stream is closed.
  void addError(Object error, [StackTrace? stackTrace]) {
    if (_controller.isClosed) return;

    _latestSnapshot = EventSnapshot.withError(error, stackTrace);
    _controller.addError(error, stackTrace);
  }

  /// Adds a subscription to this stream.
  ///
  /// Returns a [StreamSubscription] which handles events from this stream using the provided [onData], [onError] and [onDone] handlers.
  /// The handlers can be changed on the subscription, but they start out as the provided functions.
  @override
  StreamSubscription<T> listen(void Function(T data)? onData, {Function? onError, void Function()? onDone}) => _controller.stream.listen(onData, onError: onError, onDone: onDone);

  @override
  Future<void> close() {
    _fromStreamSubscription?.cancel();
    _fromStreamSubscription = null;
    return super.close();
  }
}

class EventSnapshot<T> {
  const EventSnapshot._(this.value, this.hasValue, this.error, this.stackTrace);
  const EventSnapshot.nothing(): this._(null, false, null, null);
  const EventSnapshot.withData(T data): this._(data, true, null, null);
  const EventSnapshot.withError(Object error, [StackTrace? stackTrace]): this._(null, false, error, stackTrace);

  final T? value;
  final bool hasValue;

  final Object? error;
  final StackTrace? stackTrace;
  bool get hasError => error != null;
}

/// Marks an omitted argument, to distinguish it from an explicit null.
const _unset = _Unset();

class _Unset {
  const _Unset();
}
