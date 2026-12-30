import 'dart:async';

import 'package:grpc/grpc.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_grpc/ispectify_grpc.dart';
import 'package:protobuf/well_known_types/google/protobuf/struct.pb.dart';
import 'package:test/test.dart';

import 'support/echo.dart';

class _ThrowingLogger extends ISpectLogger {
  _ThrowingLogger()
    : super(options: ISpectLoggerOptions(useConsoleLogs: false));

  @override
  void logData(ISpectLogData log, {bool redact = true}) =>
      throw StateError('logger');
}

class _Replacing extends ClientInterceptor {
  _Replacing({required this.unary, required this.stream});

  final ResponseFuture<Struct> Function() unary;
  final ResponseStream<Struct> Function() stream;

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) => unary() as ResponseFuture<R>;

  @override
  ResponseStream<R> interceptStreaming<Q, R>(
    ClientMethod<Q, R> method,
    Stream<Q> requests,
    CallOptions options,
    ClientStreamingInvoker<Q, R> invoker,
  ) => stream() as ResponseStream<R>;
}

class _BareFuture implements ResponseFuture<Struct> {
  _BareFuture(this._value);

  final Struct _value;

  @override
  Future<S> then<S>(
    FutureOr<S> Function(Struct value) onValue, {
    Function? onError,
  }) => Future.value(_value).then(onValue, onError: onError);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _BareStream implements ResponseStream<Struct> {
  _BareStream(this._stream);

  final Stream<Struct> _stream;

  @override
  StreamSubscription<Struct> listen(
    void Function(Struct value)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => _stream.listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late EchoServer server;
  late ISpectLogger logger;
  late EchoClient client;

  setUp(() async {
    server = await EchoServer.start();
    logger = ISpectLogger(options: ISpectLoggerOptions(useConsoleLogs: false));
    client = EchoClient(
      server.channel,
      interceptors: [ISpectGrpcInterceptor(logger: logger)],
    );
  });

  tearDown(() => server.stop());

  Map<Object?, Object?> meta(ISpectLogData entry) =>
      entry.additionalData![TraceKeys.meta]! as Map<Object?, Object?>;

  List<ISpectLogData> entries(String method) => logger.history
      .where((e) => e.additionalData?[TraceKeys.target] == 'demo.Echo/$method')
      .toList();

  List<ISpectLogData> ends(String method) =>
      entries(method).where((e) => meta(e).containsKey('grpcStatus')).toList();

  List<ISpectLogData> messages(String method) =>
      entries(method).where((e) => meta(e).containsKey('direction')).toList();

  String dump() => logger.history
      .map((e) => '${e.message} ${e.additionalData} ${e.exception} ${e.error}')
      .join('\n');

  Stream<Struct> values(List<String> names) => Stream.fromIterable([
    for (final name in names) struct({'name': name}),
  ]);

  test('logs a unary call as a request and a response with one id', () async {
    final response = await client.unary('Unary', struct({'name': 'a'}));

    expect(json(response), {'name': 'a'});
    final [start, end] = entries('Unary');
    expect(start.key, ISpectLogType.grpcRequest.key);
    expect(end.key, ISpectLogType.grpcResponse.key);
    expect(meta(start)[NetworkJsonKeys.requestId], isNotNull);
    expect(
      meta(start)[NetworkJsonKeys.requestId],
      meta(end)[NetworkJsonKeys.requestId],
    );
    expect(meta(start)['service'], 'demo.Echo');
    expect(meta(start)['method'], 'Unary');
    expect(meta(start)['kind'], 'unary');
    expect(meta(start)['data'], {'name': 'a'});
    expect(meta(end)['data'], {'name': 'a'});
    expect(meta(end)['grpcStatus'], 'OK');
    expect(meta(end)['headers'], containsPair('x-header', 'head'));
    expect(meta(end)['trailers'], containsPair('x-trailer', 'tail'));
    expect(meta(end)['sentCount'], 1);
    expect(meta(end)['receivedCount'], 1);
    expect(end.additionalData![TraceKeys.durationMs], isA<int>());
  });

  test('logs PERMISSION_DENIED as an error with its message', () async {
    await expectLater(
      client.unary('Fail', struct({})),
      throwsA(isA<GrpcError>()),
    );

    final [end] = ends('Fail');
    expect(end.key, ISpectLogType.grpcError.key);
    expect(meta(end)['grpcStatus'], 'PERMISSION_DENIED');
    expect(end.additionalData![TraceKeys.error], startsWith('rejected'));
  });

  test('logs DEADLINE_EXCEEDED as an error', () async {
    await expectLater(
      client.unary(
        'Slow',
        struct({}),
        options: CallOptions(timeout: const Duration(milliseconds: 100)),
      ),
      throwsA(isA<GrpcError>()),
    );

    final [end] = ends('Slow');
    expect(end.key, ISpectLogType.grpcError.key);
    expect(meta(end)['grpcStatus'], 'DEADLINE_EXCEEDED');
  });

  test(
    'a call cancelled by the app is not an error and has the status CANCELLED',
    () async {
      final call = client.unary('Slow', struct({}));
      final failed = expectLater(call, throwsA(isA<GrpcError>()));
      await server.gate.received.future;
      await call.cancel();
      await failed;

      final [end] = ends('Slow');
      expect(end.key, ISpectLogType.grpcResponse.key);
      expect(meta(end)['grpcStatus'], 'CANCELLED');
      expect(end.additionalData![TraceKeys.success], isTrue);
    },
  );

  test('logs each message of a bidirectional stream and one end entry with '
      'counts 2 and 2', () async {
    final received = await client.stream('Bidi', values(['a', 'b'])).toList();

    expect(received, hasLength(2));
    final logged = messages('Bidi');
    expect(logged, hasLength(4));
    expect(
      logged.where((e) => meta(e)['direction'] == 'sent'),
      everyElement(predicate<ISpectLogData>((e) => e.key == 'grpc-request')),
    );
    final [end] = ends('Bidi');
    expect(end.key, ISpectLogType.grpcResponse.key);
    expect(meta(end)['sentCount'], 2);
    expect(meta(end)['receivedCount'], 2);
    final id = meta(end)[NetworkJsonKeys.requestId];
    expect(id, isNotNull);
    for (final message in logged) {
      expect(message.additionalData![TraceKeys.transactionId], id);
      expect(meta(message), isNot(contains(NetworkJsonKeys.requestId)));
    }
  });

  test(
    'take(1) on a server stream writes one end entry with CANCELLED',
    () async {
      final received = await client
          .stream('Down', values(['a']))
          .take(1)
          .toList();

      expect(received, hasLength(1));
      final [end] = ends('Down');
      expect(end.key, ISpectLogType.grpcResponse.key);
      expect(meta(end)['grpcStatus'], 'CANCELLED');
    },
  );

  test('single on a client streaming call returns the value and writes one end '
      'entry', () async {
    final response = await client.stream('Up', values(['a', 'b'])).single;

    expect(json(response), {'name': 'b'});
    final [end] = ends('Up');
    expect(meta(end)['grpcStatus'], 'OK');
    expect(meta(end)['sentCount'], 2);
    expect(meta(end)['receivedCount'], 1);
  });

  test('a paused stream stays paused with the interceptor', () async {
    final received = <Struct>[];
    final done = Completer<void>();
    final subscription = client
        .stream('Down', values(['a']))
        .listen(received.add, onDone: done.complete);
    final unary = client.unary('Unary', struct({}));
    subscription.pause();

    await unary;
    expect(subscription.isPaused, isTrue);
    expect(received, isEmpty);
    expect(ends('Down'), isEmpty);

    subscription.resume();
    await done.future;
    await subscription.cancel();
    expect(received, hasLength(3));
    expect(ends('Down'), hasLength(1));
  });

  test('a stream nobody listens to leaves the call as it was', () async {
    final call = client.stream('Down', values(['a']));

    await client.unary('Unary', struct({}));
    expect(ends('Down'), isEmpty);

    expect(await call.toList(), hasLength(3));
    expect(ends('Down'), hasLength(1));
  });

  test('metadata from a provider is logged', () async {
    await client.unary(
      'Unary',
      struct({}),
      options: CallOptions(
        providers: [(metadata, _) => metadata['x-provided'] = 'late'],
      ),
    );

    final [end] = ends('Unary');
    expect(meta(end)['grpcMetadata'], containsPair('x-provided', 'late'));
  });

  test('authorization, a token field and a secret in an error message are '
      'redacted', () async {
    final options = CallOptions(
      metadata: {'authorization': 'Bearer synthetic-secret-header'},
    );
    final request = struct({'token': 'synthetic-secret-field'});

    await client.unary('Unary', request, options: options);
    await expectLater(
      client.unary('Fail', request, options: options),
      throwsA(isA<GrpcError>()),
    );
    await client.stream('Bidi', Stream.value(request)).toList();

    expect(entries('Fail'), isNotEmpty);
    expect(dump(), isNot(contains('synthetic-secret-header')));
    expect(dump(), isNot(contains('synthetic-secret-field')));
    expect(dump(), isNot(contains('synthetic-secret-message')));
  });

  test('a request that is not protobuf is logged as its type', () async {
    expect(await client.text('plain value'), 'plain value');

    final [start, end] = entries('Text');
    expect(meta(start)['data'], 'String');
    expect(meta(end)['data'], 'String');
  });

  test('a logger that throws does not change the call', () async {
    final throwing = EchoClient(
      server.channel,
      interceptors: [ISpectGrpcInterceptor(logger: _ThrowingLogger())],
    );

    final unary = await throwing.unary('Unary', struct({'name': 'a'}));
    final stream = await throwing.stream('Bidi', values(['a', 'b'])).toList();

    expect(json(unary), {'name': 'a'});
    expect(stream, hasLength(2));
    await expectLater(
      throwing.unary('Fail', struct({})),
      throwsA(isA<GrpcError>()),
    );
  });

  for (final (name, method, call) in [
    (
      'unary call',
      'Fail',
      (EchoClient client) => client.unary('Fail', struct({})),
    ),
    (
      'client streaming call',
      'Missing',
      (EchoClient client) => client.stream('Missing', values(['a'])).single,
    ),
  ]) {
    test('the error of a $name that the app ignores stays unhandled', () async {
      Future<Object> unhandled(EchoClient client) {
        final error = Completer<Object>();
        runZonedGuarded(
          () => unawaited(call(client)),
          (failure, _) => error.complete(failure),
        );
        return error.future.timeout(
          const Duration(seconds: 5),
          onTimeout: () => 'no unhandled error',
        );
      }

      expect(await unhandled(EchoClient(server.channel)), isA<GrpcError>());
      expect(await unhandled(client), isA<GrpcError>());
      expect(ends(method), hasLength(1));
    });
  }

  test(
    'an interceptor that throws after this one ends the call once',
    () async {
      final failing = EchoClient(
        server.channel,
        interceptors: [
          ISpectGrpcInterceptor(logger: logger),
          _Replacing(
            unary: () => throw StateError('signed out'),
            stream: () => throw StateError('signed out'),
          ),
        ],
      );

      expect(() => failing.unary('Unary', struct({})), throwsStateError);
      expect(() => failing.stream('Down', values(['a'])), throwsStateError);
      for (final method in ['Unary', 'Down']) {
        final [end] = ends(method);
        expect(end.key, ISpectLogType.grpcError.key);
      }
    },
  );

  test(
    'a response without headers and trailers still gives its value',
    () async {
      final faked = EchoClient(
        server.channel,
        interceptors: [
          ISpectGrpcInterceptor(logger: logger),
          _Replacing(
            unary: () => _BareFuture(struct({'name': 'fake'})),
            stream: () => _BareStream(values(['fake'])),
          ),
        ],
      );

      expect(json(await faked.unary('Unary', struct({}))), {'name': 'fake'});
      expect(await faked.stream('Down', values(['a'])).toList(), hasLength(1));
      expect(ends('Unary'), hasLength(1));
      expect(ends('Down'), hasLength(1));
    },
  );

  test(
    'a stream read twice throws as it does without the interceptor',
    () async {
      for (final client in [EchoClient(server.channel), client]) {
        final call = client.stream('Up', values(['a']));
        expect(json(await call.single), {'name': 'a'});
        expect(() => call.listen(null), throwsStateError);
      }
      expect(ends('Up'), hasLength(1));
    },
  );

  test('the app gets the same value, error and trailers with and without the '
      'interceptor', () async {
    Future<List<Object?>> observe(EchoClient client) async {
      final call = client.unary('Unary', struct({'name': 'a'}));
      final value = json(await call);
      final trailers = await call.trailers;
      final headers = await call.headers;
      Object? failure;
      try {
        await client.unary('Fail', struct({}));
      } on GrpcError catch (error) {
        failure = [error.code, error.message];
      }
      final stream = client.stream('Down', values(['b']));
      final streamed = (await stream.toList()).map(json).toList();
      return [
        value,
        headers['x-header'],
        trailers['x-trailer'],
        failure,
        streamed,
        (await stream.trailers)['grpc-status'],
      ];
    }

    expect(await observe(client), await observe(EchoClient(server.channel)));
  });
}
