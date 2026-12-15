## 2.1.0
* New: `DataStream.value` setter, as a shorthand for `add()`: `counter.value++`, `enabled.value = !enabled.value`. Like `add()`, it is ignored if the stream is closed or if the value is ignored by `distinct`. `EventStream` has no setter, as it has no `value` getter.
* New: `DataStream.update()` pushes a value computed from the current one: `counter.update((value) => value * 2)`. Returns what `add()` returns.
* New: `DataStream.notify()` emits the current value again, even if `distinct` is true, and makes views returned by `map()` compute their value again. Use it after mutating the current value in place, which `add()` ignores on a `distinct` stream.
* New: `asData(fallback: x)` on `EventStreamView`, to get a `DataStreamView` where `x` stands for the absence of a value (empty stream or error). Errors are not forwarded. Like `map()`, the view has no state of its own, and it emits `x` when the source gets an error or is cleared. `asDataOrNull()` does the same with null, for a non-nullable stream.
* New: `const DataStreamView.constant(x)`, a view whose value never changes, as a stream that is already closed. Handy as the default value of a parameter, or in tests.
* New: `asDistinct([equals])` on `DataStreamView`, to get a view that does not emit a value equal to the previous one (`==`, or `equals`). It is the read side of the `distinct` option, for a consumer that does not own the stream: `position.map((p) => p.inSeconds).asDistinct()`. Unlike `stream.distinct()` of a plain `Stream`, it is still a view (with a `value`, usable by builders), and it ignores a first event equal to the value read before listening. Like `map()`, it has no state of its own.
* New: `toString()` on `EventSnapshot` (`EventEmpty()`, `EventValue(1)`, `EventError(error)`), for logs and test failure messages.

## 2.0.0
* BREAKING: `innerStream` is renamed `stream`.
* BREAKING: `ValueStream` is now a mixin, applied to `DataStream` and `EventStream`: it can no longer be extended. It is still usable as a type to accept any writable stream.
* BREAKING: `add()` no longer has `skipIfClosed` and `skipNull` parameters. Adding to a closed stream is now always ignored (`add()` returns false, `addError()` does nothing) instead of throwing. Replace `skipNull: true` with a null check on the caller side.
* BREAKING: `add()` no longer has a `skipSame` parameter. Pass `distinct: true` to the stream constructor instead, so that values equal (`==`) to the current one are always ignored. Beware that adding the same instance again after mutating it is then ignored too.
* BREAKING: `EventStream`'s initial value is no longer optional. Use `EventStream(value)` for a stream with a value (even `null`), and the new `EventStream.empty()` for a stream with no value yet. If the initial value may be null, meaning no value (e.g. read from a cache), use the new `EventStream.orEmpty(value)`. Previously, `EventStream<T?>()` started with a `null` value.
* BREAKING: `EventStream.fromStream`'s initial value is now the named `initialValue` parameter. If omitted, the stream has no value until `stream` emits, even for a nullable type.
* BREAKING: `EventSnapshot` is now a sealed class, with the `EventEmpty`, `EventValue` and `EventError` subclasses. Its `nothing`, `withData` and `withError` constructors are removed.
* New: read-only `ValueStreamView`, `DataStreamView` and `EventStreamView`, which `DataStream` and `EventStream` extend. Use them to expose a stream without allowing to add values. They are sealed: they cannot be extended or implemented outside of this package.
* New: `asView` getter on `DataStream` and `EventStream`, to expose a stream as a read-only view with the right type inferred.
* New: `map()` on `DataStreamView` and `EventStreamView`, to get a view of a stream with converted values. The view has no state of its own: its value is never stale, it subscribes to the source only when listened, and it is closed with the source. `convert` must be pure and cheap.
* New: `distinct` option on the stream constructors, also applied to values coming from the stream given to `fromStream` constructors.
* New: `EventStream.empty()` constructor, for a stream with no value yet.
* New: `EventStream.orEmpty(value)` constructor, which has the value if it is not null and no value otherwise, for a non-nullable type. Handy to start from a cache: the data is displayed right away if already known, otherwise a loader can be displayed.
* New: `EventStream.clear()` resets the stream to its empty state (no value and no error), e.g. to display a loader again before refreshing.
* New: `EventStreamView.snapshot` is the current state, and `EventStreamView.snapshots` emits it each time it changes, including on `clear()`, which `stream` does not notify.
* Fix `EventStream.addError()` updating its state after emitting the error, unlike `add()`.
* Fix `close()` not waiting for the cancellation of the source subscription of the `fromStream` constructors. It now completes after it, and fails if it fails.

## 1.1.1
* New: `hasValue` getter on `ValueStream`, `DataStream`, and `EventStream` to distinguish "no value yet" from "current value is null".
* Fix `first` hanging for nullable streams when the current value is `null`. The check now uses `hasValue` semantics instead of `valueOrNull != null`, correctly distinguishing "no value yet" from "current value is null".

## 1.1.0
* New `next` getter to await the next event in the stream.

## 1.0.0
* BREAKING: split package in 2, to remove flutter dependency. Widgets of this package are now in the `value_stream_flutter` package.

## 0.2.0
* Add `DataStream.fromStream` constructor

## 0.1.0
* `EventStreamBuilder` now handle `initialError`
* Add `EventStreamBuilder.fromStream` constructor

## 0.0.5
* Add `EventStream.fromStream` constructor

## 0.0.4
* Add `ValueStream.first` getter

## 0.0.3
* Allow `null` stream on `EventStreamBuilder`

## 0.0.2
* Finish first implementation

## 0.0.1
* Initial release.
