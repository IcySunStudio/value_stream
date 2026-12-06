## 2.0.0
* **BREAKING**: requires `value_stream` ^2.0.0.
* **BREAKING**: `EventStreamBuilder` now takes an `EventStreamView` (so an `EventStream`, or a view returned by `map()`), and its builder gets an `EventSnapshot` (empty, value or error) instead of an `AsyncSnapshot`.
  * The `stream` parameter is no longer nullable.
  * `EventStreamBuilder.fromStream` is removed.
  * A null value is no longer mistaken for an empty stream when the type is nullable.
* `DataStreamBuilder` accepts a `DataStreamView`, so a `DataStream` or a view returned by `map()`.
* Fix `DataStreamBuilder` keeping the value of the previous stream when rebuilt with another one.

## 1.0.0
* Initial release.
