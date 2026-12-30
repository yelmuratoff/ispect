# Integration Walkthroughs

ISpect is a diagnostics dependency, not a new application architecture. Keep
business logic independent from it and add diagnostics at the boundaries where
events cross layers.

## Clean Architecture

Keep `ispectify` in the data and application composition layers. Domain
entities and use cases should not import Flutter or interceptor packages.

| Layer | Recommended integration |
| --- | --- |
| Presentation | `ispect` for the panel, `ISpectNavigatorObserver` for routes, and BLoC/Riverpod observers at app composition. |
| Application/domain | `ispectify` trace extensions around use cases when a duration/outcome is useful. Project results to counts, IDs, and statuses. |
| Data | `ispectify_dio`, `ispectify_http`, `ispectify_ws`, and `ispectify_db` at client/repository boundaries. |

```dart
final user = await logger.traceAsync<User>(
  category: authCategory,
  source: 'sign_in_use_case',
  operation: 'execute',
  run: () => repository.signIn(email, password),
  projectResult: (user) => {'user-id': user.id},
);
```

Do not project credentials, tokens, email addresses, raw response bodies, or
database rows. The default redactor is a safety net, not a reason to collect
unnecessary data.

## Network rules and trace headers

The logging interceptors only observe. Changing behavior takes a separate
adapter. For Dio, the order is trace context, logging, rules:

```dart
if (kISpectEnabled) {
  dio.interceptors.addAll([
    ISpectDioTraceContextInterceptor(
      const TraceContextPolicy(hosts: ['api.example.com']),
    ),
    ISpectDioInterceptor(logger: ISpect.logger),
    ISpectDioRulesInterceptor(),
  ]);
}
```

For `http`, the rules client is the inner client of the `InterceptedClient`:

```dart
final client = http_interceptor.InterceptedClient.build(
  client: kISpectEnabled ? ISpectHttpRulesClient(http.Client()) : null,
  interceptors: [
    if (kISpectEnabled) ...[
      ISpectHttpTraceContextInterceptor(
        const TraceContextPolicy(hosts: ['api.example.com']),
      ),
      ISpectHttpInterceptor(logger: ISpect.logger),
    ],
  ],
);
```

Both trace interceptors are optional. Rules do not survive a restart unless
pinned, and do not reach WebSocket, gRPC or native clients.

## `dart:io` `HttpClient`

`ispectify_io` records clients that take no interceptor. Install it before those
clients are created:

```dart
ISpectHttpOverrides.install(logger: ISpect.logger);
```

It is not available on web and does not see native clients.

## BLoC

Install one observer where the application configures global BLoC state. The
observer captures lifecycle and transition events without changing individual
blocs.

```dart
ISpect.run(
  () => runApp(const App()),
  onInit: () {
    Bloc.observer = ISpectBlocObserver(logger: ISpect.logger);
  },
);
```

For high-volume cubits, use `ISpectBlocSettings.minimal` or a filter. Enable
full event/state values only for the investigation that needs them.

## Riverpod

Add the observer at `ProviderScope`, rather than in providers themselves.
Provider code remains independent of diagnostics.

```dart
ISpect.run(
  () => runApp(
    ProviderScope(
      observers: [ISpectRiverpodObserver(logger: ISpect.logger)],
      child: const App(),
    ),
  ),
);
```

Use `ISpectRiverpodSettings.compact` when provider values could contain
sensitive or unusually large data while lifecycle visibility is still useful.

## Navigator-based routing

Create one observer that survives rebuilds, pass it to `MaterialApp`, and use
the same instance in `ISpectOptions`. The panel can then correlate route
changes with diagnostics from the rest of the app.

```dart
final observer = ISpectNavigatorObserver();

MaterialApp(
  navigatorObservers: ISpectNavigatorObserver.observers(observer: observer),
  builder: (_, child) => ISpectBuilder.wrap(
    child: child!,
    options: ISpectOptions(observer: observer),
  ),
);
```

The showcase target at `packages/ispect/example/lib/routing/main.dart` is the
smallest runnable version of this setup.

One observer instance can serve only one navigator: Flutter asserts when a
second navigator gets it. `ISpectNavigatorObserver.nested()` returns a new
observer on each call, which reports to your observer. A navigator does not
report tab switches, so record them with `recordTab(name: ..., previous: ...)`.

## Adapters to copy

The sections from here to "gRPC" describe files in
[`integrations_example/lib`](../integrations_example/lib). Copy the file you
need into your app, add the packages it imports, and keep its test. They are not
published packages. Entries go through `ISpectLogger`, so redaction stays on,
and nothing is captured without `ISPECT_ENABLED`.

The tests use fakes for Sentry, Crashlytics, MQTT, Firebase Auth and push
messages, and a local server for Supabase. Nothing was tested against a live
Firebase, Sentry or Supabase project, a public MQTT broker, a real push message
or a background task started by the system.

## GoRouter

Use it for an app that routes with `go_router`. Pass one
`ISpectNavigatorObserver` to `GoRouter(observers:)`. It already gets the routes
of `ShellRoute` and `StatefulShellRoute`, because `notifyRootObserver` is on by
default. Use `nested()` only for a navigator with `notifyRootObserver: false`.

Returning to a tab that is already open gives no navigator event, so
`ISpectTabObserver` from `go_router.dart` records the switch:

```dart
final observer = ISpectNavigatorObserver();

final router = GoRouter(
  observers: ISpectNavigatorObserver.observers(observer: observer),
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => ISpectTabObserver(
        currentIndex: shell.currentIndex,
        names: const ['Home', 'Profile'],
        child: shell,
      ),
      branches: [...],
    ),
  ],
);
```

Logged: pushes, pops, replacements and tab switches, with the key `route`. A tab
switch is a `replace` transition. A shell without a page name shows as
"Unnamed Page".

## AutoRoute

Use it for an app that routes with `auto_route`. AutoRoute asks for observers
once per navigator, so return a new `ISpectAutoRouteObserver` from
`auto_route.dart` each time:

```dart
final observer = ISpectNavigatorObserver();
ISpectNavigatorObserver.observers(observer: observer);

MaterialApp.router(
  routerConfig: appRouter.config(
    navigatorObservers: () => [ISpectAutoRouteObserver(parent: observer)],
  ),
  builder: (_, child) => ISpectBuilder.wrap(
    options: ISpectOptions(observer: observer),
    child: child!,
  ),
);
```

Without tabs, `ISpectNavigatorObserver.nested(parent: observer)` is enough.

Logged: the routes of every navigator and the switches of `AutoTabsRouter`, with
the key `route`.

## Sentry breadcrumbs

Use it when Sentry reports your crashes and you want the ISpect log next to
them. Add the observer from `sentry.dart` after Sentry is initialized:

```dart
await SentryFlutter.init((options) => options.dsn = dsn);
ISpect.logger.addObserver(ISpectSentryObserver());
```

Logged: a breadcrumb for each entry at `minLevel` (default `info`) or above,
with the log key, the level and the redacted message, and no payload. Errors and
exceptions are sent as events only with `reportErrors: true`. Leave it off when
Sentry already receives those errors, or they are reported twice.

## Crashlytics

Use it when Crashlytics reports your crashes. Add the observer from
`crashlytics.dart` after Firebase is initialized:

```dart
await Firebase.initializeApp();
ISpect.logger.addObserver(ISpectCrashlyticsObserver());
```

Logged: a line for the next crash report for each entry at `minLevel` (default
`info`) or above, with the log key, the level and the redacted message.
`reportErrors: true` also records errors as non-fatal, with the same warning
about duplicates as for Sentry. It was tested with a fake only.

## Supabase

Use it to see database, auth, storage and realtime traffic of Supabase. Pass the
two functions of `supabase.dart` to the client, or to `Supabase.initialize` of
`supabase_flutter`:

```dart
final supabase = SupabaseClient(
  url,
  key,
  httpClient: ispectSupabaseHttpClient(ISpect.logger),
  realtimeClientOptions: RealtimeClientOptions(
    transport: ispectSupabaseTransport(ISpect.logger),
  ),
);
```

Logged: requests and responses as in `ispectify_http`, and realtime frames and
connection states as WebSocket entries with the source `supabase`. A binary
frame is logged as its size. The default transport uses `dart:io`; a web app
passes `inner: (url, headers) => WebSocketChannel.connect(Uri.parse(url))`.

## MQTT

Use it with an `MqttClient` of `mqtt_client`. Set your own callbacks first, then
attach `ISpectMqttDiagnostics` from `mqtt.dart`: it keeps calling them, and a
callback set later replaces the one that logs.

```dart
client.onDisconnected = handleDisconnect;
ISpectMqttDiagnostics(logger: ISpect.logger).attach(client);
await client.connect();
```

Logged: published and received messages and connection changes, as WebSocket
entries with the source `mqtt` and the topic in the URL. A binary payload is
logged as its size. A publish with QoS 0 is not logged, because the client
reports only publishes that the broker confirmed.

## Firebase Auth

Use it to see when the signed-in user changes. `firebase_auth.dart`:

```dart
ISpectAuthObserver(logger: ISpect.logger)
    .observe(FirebaseAuth.instance.userChanges());
```

Logged: sign in, sign out and user changes with the sign-in provider, and the
error code when the stream fails. The user id, email and token are never logged.
Requests of Firebase SDKs are made by native code and do not appear in the
network log.

## Push notifications

Use it with `firebase_messaging`. `firebase_messaging.dart`:

```dart
final push = ISpectPushDiagnostics(logger: ISpect.logger)
  ..observe(
    received: FirebaseMessaging.onMessage,
    opened: FirebaseMessaging.onMessageOpenedApp,
  );
final initial = await FirebaseMessaging.instance.getInitialMessage();
if (initial != null) push.logOpened(initial);
```

Logged: received and opened messages with the message id, topic and data keys.
The title, body and data values are logged only with `logContent: true`, after
redaction. A message handled in a background isolate needs the background log
below.

## Background tasks

Use it for work in a background isolate, such as a `workmanager` task. Run the
task through `ISpectBackgroundLog` from `background.dart`, and collect the logs
when the app starts:

```dart
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    await ISpectBackgroundLog.run(task, (logger) => sync(logger));
    return true;
  });
}

await ISpectBackgroundLog.collect(ISpect.logger);
```

Logged: the start and end of the task, its error, and what the task writes to
the logger it gets. The entries appear at the next `collect`, with their
original time. A task that the system stopped is collected after an hour without
changes.

Each run writes to its own directory, because two isolates must not share one
file history. The default directory is under the system temporary directory,
which the system can clear before `collect`; pass `directory` to both calls to
choose another. A background isolate does not see the redaction settings of the
app, so call `ISpectRedaction.configure` in the task entry point too.

## Firestore, Storage and Remote Config

Firestore has an adapter to copy in the
[`ispectify_db` example](../packages/ispectify_db/example/lib/interceptors).
Firebase Storage and Remote Config have none.

## gRPC

Add `ispectify_grpc` and pass the interceptor to your generated client:

```dart
final client = GreeterClient(
  channel,
  interceptors: [ISpectGrpcInterceptor(logger: ISpect.logger)],
);
```

Logged: unary and streaming calls with method, metadata, messages, status and
duration, with the keys `grpc-request`, `grpc-response` and `grpc-error`. A
protobuf message is logged as proto3 JSON, so redaction sees field names; any
other message is logged as its type. A call that the app cancels is not an
error. gRPC on web is not tested, calls that skip interceptors are not logged,
and HAR export, replay and network rules do not include gRPC. See the
[package README](../packages/ispectify_grpc/README.md).

## GraphQL

GraphQL needs no adapter: read the operation from the requests that
`ispectify_dio` or `ispectify_http` already capture.
