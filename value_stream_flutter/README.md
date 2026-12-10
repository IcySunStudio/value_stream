[![pub package](https://img.shields.io/pub/v/value_stream_flutter.svg)](https://pub.dev/packages/value_stream_flutter)
[![license](https://img.shields.io/badge/license-BSD--3-blue.svg)](LICENSE)

Flutter widgets for [value_stream](https://pub.dev/packages/value_stream): lightweight broadcast streams with direct access to the **latest emitted value**.

Provides builders that rebuild when a stream changes, without any `AsyncSnapshot` to unwrap:
- `DataStreamBuilder` for a `DataStream`.
- `EventStreamBuilder` for an `EventStream`.

Both also accept the read-only views of these streams (`DataStreamView` and `EventStreamView`), including the ones returned by `map()`.

## Getting started

```sh
flutter pub add value_stream_flutter
```

This package re-exports `value_stream`, so a single import is enough:

```dart
import 'package:value_stream_flutter/value_stream_flutter.dart';
```

See the [value_stream documentation](https://pub.dev/packages/value_stream) to learn how to create and use the streams
(`DataStream` or `EventStream`, read-only views, `map()`…).

## DataStreamBuilder

Builds itself with the latest value of a `DataStream`.

```dart
final counter = DataStream(0);

DataStreamBuilder<int>(
  stream: counter,
  builder: (context, value) => Text('$value'),
)
```

## EventStreamBuilder

Builds itself with the state of an `EventStream`: empty, a value, or an error.
The builder gets an `EventSnapshot`, to be handled with a `switch`.

```dart
final user = EventStream<User>.empty();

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

## Migrating from 1.x

- `EventStreamBuilder` takes an `EventStreamView` (so an `EventStream`, or a view returned by `map()`), and its builder gets an `EventSnapshot` instead of an `AsyncSnapshot`.
- `EventStreamBuilder`'s `stream` is no longer nullable, and `EventStreamBuilder.fromStream` is removed.
- This version requires `value_stream` ^2.0.0, which has breaking changes too: see its [changelog](https://pub.dev/packages/value_stream/changelog).

See this package's [changelog](CHANGELOG.md) for the full list.
