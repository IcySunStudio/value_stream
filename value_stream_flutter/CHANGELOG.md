## 2.0.0
* **BREAKING**: requires `value_stream` ^2.0.0.
* `DataStreamBuilder` accepts a `DataStreamView`, so a `DataStream` or a view returned by `map()`.
* Fix `DataStreamBuilder` keeping the value of the previous stream when rebuilt with another one.

## 1.0.0
* Initial release.
