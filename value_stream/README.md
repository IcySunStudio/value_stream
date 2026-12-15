[![pub package](https://img.shields.io/pub/v/value_stream.svg)](https://pub.dev/packages/value_stream)
[![license](https://img.shields.io/badge/license-BSD--3-blue.svg)](LICENSE)

Lightweight set of broadcast streams with direct access to the **latest emitted value**.

Using Flutter? See [value_stream_flutter](https://pub.dev/packages/value_stream_flutter) for the widgets that rebuild when these streams change.

## Motivation

Reactive programming in Flutter often means a `StreamBuilder`, an `AsyncSnapshot` to unwrap, and a separate field to remember the latest value.
This package gives you streams that already hold their latest value, so you can read it directly, and keeps error handling opt-in:
you only deal with errors and empty states when you actually need them.

## Features

- 🚀 Very lightweight and simple code
- 🧩 Pure Dart, no dependencies
- 📡 Broadcast streams, with direct access to the latest value
- 🎯 Two streams, for two needs: `DataStream` (no errors) and `EventStream` (errors and empty state)
- 🔒 Read-only views, to expose a stream without letting consumers write to it
- ✍️ Short ways to write: `value = x`, `update()` and `notify()`
- 🔁 `map()`, `asDistinct()` and `asData()` to derive a view from a stream, with no state of its own

## Getting started

```sh
dart pub add value_stream
```

Or, in a Flutter project, `flutter pub add value_stream` (and `value_stream_flutter` for the widgets).
See the [installation instructions](https://pub.dev/packages/value_stream/install) for more details.

```dart
import 'package:value_stream/value_stream.dart';
```

## Usage

### DataStream

A stream that always has a value, and does not handle errors.
Use it for state that is always valid: a counter, a setting, a selected tab…

```dart
final counter = DataStream(0);

print(counter.value); // 0

counter.listen((value) => print('Counter is $value'));
counter.add(1);       // Prints "Counter is 1"
print(counter.value); // 1

counter.close();
```

`add` returns whether the value was added. It is ignored once the stream is closed.

Listeners are not given the current value when they subscribe (unlike a `BehaviorSubject`): read `value` first, then listen.

`value` can also be set, and `update` computes the new value from the current one. Both do what `add` does.

```dart
counter.value = 5;
counter.value++;                       // Handy with compound assignments
counter.update((value) => value * 2);  // Returns what add returns

filters.update((filters) => filters.copyWith(search: text)); // Handy with immutable objects
```

With `distinct: true`, a value equal (`==`) to the current one is ignored.
Beware that adding the same instance again after mutating it is then ignored too.

```dart
final counter = DataStream(0, distinct: true);
counter.add(0); // Ignored, returns false
```

If you do mutate the current value in place, call `notify()` to emit it again, even with `distinct`. Listeners are told, and views computed from the stream are updated.

```dart
final items = DataStream(<String>[], distinct: true);
items.value.add('apple'); // Mutates the list: items.add(items.value) would be ignored
items.notify();
```

A `DataStream` can also follow another stream. Values can still be added manually.

```dart
final position = DataStream.fromStream(positionStream, initialPosition);
```

The stream is not closed when the source is done: the subscription to the source is cancelled when you `close()` the `DataStream`.

### EventStream

A stream that can be empty, hold a value, or hold an error.
Use it for state that has to be loaded, and can fail: a user fetched from a server, a search result…

```dart
final user = EventStream<User>.empty(); // No value yet, use EventStream(value) to start with one

user.add(User('Alice'));
print(user.valueOrNull?.name); // Alice

user.addError(Exception('Network error'));
print(user.hasError);   // true
print(user.valueOrNull); // null: an error replaces the value, and vice versa

user.clear();           // Back to empty, e.g. to show a loader again before refreshing
print(user.hasValue);   // false
```

The current state is available as an `EventSnapshot`, which is either `EventEmpty`, `EventValue` or `EventError`.
It is meant to be handled with a `switch`:

```dart
final label = switch (user.snapshot) {
  EventEmpty() => 'Loading…',
  EventValue(:final value) => value.name,
  EventError(:final error) => 'Error: $error',
};
```

A null value is a value: with an `EventStream<User?>`, `EventStream(null)` has a value (`hasValue` is true), unlike `EventStream.empty()`.

When the initial value may not be available, e.g. read from a cache, use `EventStream.orEmpty(value)`:
the stream has the value if there is one (displayed right away), and is empty otherwise (a loader can be displayed until it is loaded).

```dart
final cached = readUserFromCache(); // User?
final user = EventStream<User>.orEmpty(cached);
if (cached == null) loadUser();
```

It is meant for a non-nullable type: with an `EventStream<User?>`, a null would be ambiguous. Use `EventStream(value)` or `EventStream.empty()` there.

`stream` emits the values, and the errors. Because `clear()` is not an event of the stream, use `snapshots` to be notified of every change of state:

```dart
user.snapshots.listen((snapshot) => print(snapshot));
```

`snapshots` does not emit the current state when subscribing: read `snapshot` first, then listen.

### Read-only views

`DataStream` and `EventStream` extend `DataStreamView` and `EventStreamView`, which have everything but the methods to write.
Expose the views, and keep the streams private:

```dart
class UserRepository {
  final _user = EventStream<User>.empty();

  EventStreamView<User> get user => _user.asView;

  Future<void> refresh() async {
    _user.clear();
    try {
      _user.add(await api.fetchUser());
    } catch (error, stackTrace) {
      _user.addError(error, stackTrace);
    }
  }
}
```

`ValueStream` can be used as a type to accept any writable stream.

The `*View` classes are sealed: they can't be extended or implemented outside of this package.

To give a fixed value where a `DataStreamView` is expected (the default value of a parameter, a test…), use `const DataStreamView.constant(value)`.
It is a view that never changes, and is already closed.

```dart
const DataStreamView<bool> enabled = DataStreamView.constant(true);
```

### Mapping

`map()` returns a view with each value converted. It has no state of its own: its value is always computed from the source (and cached until the source changes),
it only listens to the source while it has listeners, and it is closed with the source.

```dart
final counter = DataStream(1);
final label = counter.map((value) => '$value items'); // DataStreamView<String>

print(label.value); // 1 items
counter.add(2);
print(label.value); // 2 items
```

`convert` must be pure and cheap, as it may be called several times for the same value.

On an `EventStreamView`, errors are forwarded as is, and an exception thrown by `convert` is emitted as an error by the returned view.
On a `DataStreamView`, `convert` should not throw, as there is no error handling: use an `EventStream` if the conversion can fail.

### Ignoring repeated values

`asDistinct()` returns a `DataStreamView` that does not emit a value equal to the previous one (`==`, or the function you give).
It is the read side of the `distinct` option, which ignores equal values when adding them: use it when you don't own the stream.

```dart
final seconds = player.position.map((position) => position.inSeconds).asDistinct();

print(seconds.value); // Always available
DataStreamBuilder(stream: seconds, builder: (context, seconds) => Text('$seconds s')); // Builds once per second
```

A custom comparison is handy to listen to a part of an object only:

```dart
final theme = settings.asDistinct((previous, next) => previous.theme == next.theme); // settings is a DataStream<Settings>
```

What differs from `stream.map(…).distinct()` on a plain `Stream`:

- The result is still a view: it has a `value`, can be given to a builder, chained with `map()`, etc.
- A first event equal to the value read before listening is ignored too, where `Stream.distinct` always lets the first event through.

Like `map()`, the view has no state of its own. Only its events are filtered: `value` is always the current value of the source, even when your comparison considers it equal to the previous one.
Give a tear-off or a static function rather than a function written inline, so that a view created again at each build is equal to the previous one (and is not listened to again).

### From EventStream to DataStream

`asData(fallback: x)` returns a `DataStreamView` for an `EventStreamView`, where `x` stands for the absence of a value: when the stream is empty or in error.
Errors are not forwarded, as a `DataStreamView` has none.

```dart
final user = EventStream<User?>.empty();
final currentUser = user.asData(fallback: null); // DataStreamView<User?>

DataStreamBuilder(stream: currentUser, builder: (context, user) => Text(user?.name ?? 'Guest'));
```

Its `stream` emits `x` when the source gets an error or is cleared, so that the displayed value does not stay out of date.
The type of `fallback` is the one of the stream. To use null with a non-nullable stream, use `asDataOrNull()`:

```dart
final user = EventStream<User>.empty();
final currentUser = user.asDataOrNull(); // DataStreamView<User?>
```

For another supertype, convert the stream first with `map`: `stream.map<num>((value) => value).asData(fallback: 0.5)`.

### Other operators

`stream` is a regular broadcast `Stream`: use it for any operator that this package does not provide.

```dart
isOnline.stream.where((isOnline) => isOnline).listen((_) => syncEngine.request());
```

Unlike a view, the `Stream` you get has no current value.

### Awaiting values

- `first` returns the latest value if there is one, or waits for the first one.
- `next` waits for the next value emitted. It throws a `StateError` if the stream is closed before.

```dart
final user = EventStream<User>.empty();

final firstUser = await user.first; // Waits for a value
final nextUser = await user.next;   // Waits for the following one
```

On an `EventStream`, both throw the error if one is emitted instead of a value.

### With Flutter

[value_stream_flutter](https://pub.dev/packages/value_stream_flutter) provides builders for both streams (and their views, including the ones returned by `map()`).
It re-exports this package, so a single import is enough: `import 'package:value_stream_flutter/value_stream_flutter.dart';`

```dart
DataStreamBuilder<int>(
  stream: counter,
  builder: (context, value) => Text('$value'),
)

EventStreamBuilder<User>(
  stream: user,
  builder: (context, snapshot) => switch (snapshot) {
    EventEmpty() => const CircularProgressIndicator(),
    EventValue(:final value) => Text(value.name),
    EventError(:final error) => Text('$error'),
  },
)
```

## DataStream or EventStream?

|                    | `DataStream`           | `EventStream`                                      |
|--------------------|------------------------|----------------------------------------------------|
| Initial state      | A value, always        | A value, or empty (`EventStream.empty()`)          |
| Read the state     | `value`                | `snapshot`, `valueOrNull`, `hasValue`, `error`     |
| Errors             | Not handled            | `addError`, `hasError`                             |
| Back to empty      | No                     | `clear()`                                          |
| Notified of change | `stream`               | `stream` (values and errors), `snapshots` (state)  |

## Migrating from 1.x

Version 2.0.0 has several breaking changes, among them:

- `innerStream` is renamed `stream`.
- `add(skipSame: true)` is replaced by the `distinct` option of the constructors. `skipIfClosed` and `skipNull` are removed: adding to a closed stream is now always ignored.
- `EventStream<T>()` is replaced by `EventStream(value)` or `EventStream.empty()`. If the initial value may be null (no value), use `EventStream.orEmpty(value)`.
- `EventSnapshot` is now a sealed class (`EventEmpty`, `EventValue`, `EventError`).
- `ValueStream` is now a mixin: it can no longer be extended.

See the [changelog](CHANGELOG.md) for the full list.

## Alternatives and inspirations

These packages solve a similar problem, and some of them inspired this one. They may better match your needs.

- [rxdart](https://pub.dev/packages/rxdart), where the `value` / `hasValue` come from: its `BehaviorSubject` also keeps the latest value (`value`, `valueOrNull`, `hasValue`, `hasError`), and replays it to new listeners.
  It is a full ReactiveX implementation, with dozens of operators and around 80 source files, where this package is just two: a good choice if you need those operators, but far heavier if all you want is the latest value.
  Its value and its error are tracked separately: `hasValue` and `hasError` mean "has emitted one at some point", so a new value does not clear a previous error
  (see [rxdart#603](https://github.com/ReactiveX/rxdart/issues/603)), and `isLastEventValue` / `isLastEventError` tell which one is the latest.
  Here, the latest event is the state: an error replaces the value, and a value replaces the error.
- [rxdart_ext](https://pub.dev/packages/rxdart_ext): its `StateStream` is built on rxdart, with synchronous access to the latest value, and no errors (like `DataStream`).
- [behavior_streamer](https://pub.dev/packages/behavior_streamer): a stream that always sends the latest value to new listeners.
- [sstream](https://pub.dev/packages/sstream): a simplified `StreamController` that holds the latest value broadcasted.
- [stream_with_value](https://pub.dev/packages/stream_with_value): a stream bundled with its value and a `loaded` flag, with builders. Reading `value` before it is loaded throws. Errors are forwarded by the stream, but are not part of its state.
- [signal](https://pub.dev/packages/signal): its value is read and written directly (`counter.value++`), which inspired the `value` setter.
- Flutter's own `ValueNotifier`, with `ValueListenableBuilder`: simplest when you don't need a `Stream` at all.
