Flutter widgets for [value_stream](https://pub.dev/packages/value_stream).

Provides builders that rebuild when a stream changes
- `DataStreamBuilder` for a `DataStream`.
- `EventStreamBuilder` for an `EventStream`.

Both also accept the read-only views of these streams (`DataStreamView` and `EventStreamView`), including the ones returned by `map()`.

## DataStreamBuilder

Builds itself with the latest value of a `DataStream`.

```dart
DataStreamBuilder<int>(
  stream: counter,
  builder: (context, value) => Text('$value'),
)
```

## EventStreamBuilder

Builds itself with the state of an `EventStream`: empty, a value, or an error.
The builder gets an `EventSnapshot`, to be handled with a `switch`.

```dart
EventStreamBuilder<User>(
  stream: user,
  builder: (context, snapshot) => switch (snapshot) {
    EventEmpty() => const CircularProgressIndicator(),
    EventValue(:final value) => Text(value.name),
    EventError(:final error) => Text('$error'),
  },
)
```

A null value is a value: with an `EventStream<User?>`, `EventValue(null)` is not `EventEmpty`.

## Good to know

- When the builder is rebuilt with another stream, it immediately shows the value (or the state) of the new one.
- Streams are compared with `==`. A view created at each build with a tear-off is equal to the previous one, so it is not listened to again:

  ```dart
  String format(int value) => '$value items';

  DataStreamBuilder<String>(
    stream: counter.map(format),   // Listened to once
    builder: (context, value) => Text(value),
  )
  ```

  A function written inline is never equal to another one: `counter.map((value) => '$value items')` is listened to again at each build.
- When the stream is closed, the builder keeps the last value (or state) it displayed.
