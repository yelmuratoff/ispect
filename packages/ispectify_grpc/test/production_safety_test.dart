import 'package:grpc/grpc.dart';
import 'package:ispectify/ispectify.dart';
import 'package:ispectify_grpc/ispectify_grpc.dart';
import 'package:test/test.dart';

import 'support/echo.dart';

class _Spy extends ClientInterceptor {
  final results = <Object>[];

  @override
  ResponseFuture<R> interceptUnary<Q, R>(
    ClientMethod<Q, R> method,
    Q request,
    CallOptions options,
    ClientUnaryInvoker<Q, R> invoker,
  ) {
    final response = invoker(method, request, options);
    results.add(response);
    return response;
  }

  @override
  ResponseStream<R> interceptStreaming<Q, R>(
    ClientMethod<Q, R> method,
    Stream<Q> requests,
    CallOptions options,
    ClientStreamingInvoker<Q, R> invoker,
  ) {
    final response = invoker(method, requests, options);
    results.add(response);
    return response;
  }
}

void main() {
  test(
    'omitted flag returns the invoker result and logs nothing',
    () async {
      final server = await EchoServer.start();
      addTearDown(server.stop);
      final logger = ISpectLogger(
        options: ISpectLoggerOptions(useConsoleLogs: false),
      );
      final outer = _Spy();
      final inner = _Spy();
      final client = EchoClient(
        server.channel,
        interceptors: [
          outer,
          ISpectGrpcInterceptor(logger: logger),
          inner,
        ],
      );

      final unary = client.unary('Unary', struct({}));
      final stream = client.stream('Down', Stream.value(struct({})));
      await unary;
      await stream.toList();

      expect(outer.results, hasLength(2));
      expect(outer.results.first, same(inner.results.first));
      expect(outer.results.last, same(inner.results.last));
      expect(logger.history, isEmpty);
    },
    skip: kISpectEnabled
        ? 'This regression test must run without ISPECT_ENABLED.'
        : false,
  );
}
